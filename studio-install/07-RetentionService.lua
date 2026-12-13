-- Step 7 of 12: ServerScriptService/Server/Services/RetentionService (ModuleScript)
do
	local parent = game:GetService("ServerScriptService")
	for _, folderName in { "Server", "Services" } do
		local f = parent:FindFirstChild(folderName)
		if not f then
			f = Instance.new("Folder")
			f.Name = folderName
			f.Parent = parent
		end
		parent = f
	end
	local old = parent:FindFirstChild("RetentionService")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "RetentionService"
	s.Source = [===[
--!nonstrict
-- Reasons to come back: 7-day login streak, daily quests, session playtime
-- gifts, offline earnings, and the gem shop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)
local PlayerState = require(script.Parent.PlayerState)

local RetentionService = {}

local joinedAt: { [Player]: number } = {}
local claimedGifts: { [Player]: { [number]: boolean } } = {}

local function utcDay(): number
	return os.time() // 86400
end

-- Grants a reward table like { Gems = 10, GoldMinutes = 5, BoostMinutes = 30 }.
function RetentionService.Grant(player: Player, reward): string
	local profile = DataService.Get(player)
	if not profile then
		return ""
	end
	local parts = {}
	if reward.Gems then
		PlayerState.AddGems(player, reward.Gems)
		table.insert(parts, reward.Gems .. " gems")
	end
	if reward.GoldMinutes then
		-- Gold rewards scale with progress: N minutes of your ship's income.
		local gold = math.max(100, PlayerState.PassivePerSec(player, profile) * 60 * reward.GoldMinutes)
		PlayerState.AddGold(player, gold)
		table.insert(parts, Format.Short(gold) .. " gold")
	end
	if reward.BoostMinutes then
		PlayerState.AddBoost(player, reward.BoostMinutes)
		table.insert(parts, reward.BoostMinutes .. " min 2x Gold")
	end
	return table.concat(parts, " + ")
end

----------------------------------------------------------------------
-- Daily streak
----------------------------------------------------------------------
local function dailyStatus(profile): (boolean, number, number)
	-- returns canClaim, dayIndex (1-7) to claim, seconds until claimable
	local now = os.time()
	local since = now - profile.Daily.LastClaim
	local streak = profile.Daily.Streak
	if since > Config.DailyResetHours * 3600 then
		streak = 0
	end
	local day = streak % #Config.DailyRewards + 1
	local wait = Config.DailyCooldownHours * 3600 - since
	return wait <= 0, day, math.max(0, wait)
end

local function claimDaily(player: Player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local can, day = dailyStatus(profile)
	if not can then
		return
	end
	if os.time() - profile.Daily.LastClaim > Config.DailyResetHours * 3600 then
		profile.Daily.Streak = 0
	end
	profile.Daily.Streak += 1
	profile.Daily.LastClaim = os.time()
	local text = RetentionService.Grant(player, Config.DailyRewards[day])
	PlayerState.Notify(player, "Day " .. day .. " reward: " .. text, "reward")
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Daily quests
----------------------------------------------------------------------
local function ensureQuests(player: Player, profile)
	local today = utcDay()
	if profile.Quests.Day == today then
		return
	end
	local pool = table.clone(Config.QuestPool)
	local rng = Random.new(today * 7919 + player.UserId)
	local list = {}
	for i = 1, 3 do
		local pick = table.remove(pool, rng:NextInteger(1, #pool))
		local difficulty = i -- one easy, one medium, one hard
		local goal = pick.Goals[difficulty]
		if pick.ScaleWithTier then
			goal = math.max(goal, math.floor(goal * Config.TierGoldPerSec(profile.Tier)))
		end
		table.insert(list, {
			Id = pick.Id,
			Text = string.format(pick.Text, if pick.ScaleWithTier then Format.Short(goal) else goal),
			Goal = goal,
			Progress = 0,
			Gems = pick.Gems[difficulty],
			Claimed = false,
		})
	end
	profile.Quests = { Day = today, List = list }
end

local function claimQuest(player: Player, index)
	local profile = DataService.Get(player)
	if not profile or typeof(index) ~= "number" then
		return
	end
	local q = profile.Quests.List[index]
	if not q or q.Claimed or q.Progress < q.Goal then
		return
	end
	q.Claimed = true
	PlayerState.AddGems(player, q.Gems)
	PlayerState.Notify(player, "Quest complete! +" .. q.Gems .. " gems", "reward")
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Playtime gifts (reset each session)
----------------------------------------------------------------------
local function claimPlaytime(player: Player, index)
	if typeof(index) ~= "number" then
		return
	end
	local gift = Config.PlaytimeGifts[index]
	local claimed = claimedGifts[player]
	if not gift or not claimed or claimed[index] then
		return
	end
	if os.time() - (joinedAt[player] or os.time()) < gift.Minutes * 60 then
		return
	end
	claimed[index] = true
	local text = RetentionService.Grant(player, gift)
	PlayerState.Notify(player, "Gift opened: " .. text, "reward")
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Gem shop (gems are earned in-game only)
----------------------------------------------------------------------
local function buyGemItem(player: Player, id)
	local profile = DataService.Get(player)
	if not profile or typeof(id) ~= "string" then
		return
	end
	for _, item in Config.GemShop do
		if item.Id == id then
			local bought = profile.GemItemBuys[id] or 0
			if item.MaxBuys and bought >= item.MaxBuys then
				PlayerState.Notify(player, "You already own the max of this.", "error")
				return
			end
			if profile.Gems < item.Cost then
				PlayerState.Notify(player, "Not enough gems!", "error")
				return
			end
			profile.Gems -= item.Cost
			profile.GemItemBuys[id] = bought + 1
			if item.BoostMinutes then
				PlayerState.AddBoost(player, item.BoostMinutes)
			end
			if item.ExtraSlot then
				profile.ExtraSlots += 1
			end
			PlayerState.Notify(player, "Bought " .. item.Name .. "!", "reward")
			PlayerState.MarkDirty(player)
			return
		end
	end
end

----------------------------------------------------------------------
-- Offline earnings
----------------------------------------------------------------------
function RetentionService.GrantOffline(player: Player)
	local profile = DataService.Get(player)
	if not profile or profile.LastOnline == 0 then
		return
	end
	local away = os.time() - profile.LastOnline
	if away < 120 then
		return
	end
	local capHours = Config.OfflineMaxHours + PlayerState.ModBonus(profile, "Hull")
	local seconds = math.min(away, capHours * 3600)
	local rate = if PlayerState.HasPass(player, "VIP") then 1 else Config.OfflineRate
	local gold = PlayerState.PassivePerSec(player, profile) * seconds * rate
	if gold >= 1 then
		PlayerState.AddGold(player, gold)
		PlayerState.Remotes.FX:FireClient(player, "Offline", {
			Gold = math.floor(gold),
			Seconds = seconds,
			Capped = away > capHours * 3600,
			Rate = rate,
		})
	end
end

----------------------------------------------------------------------
-- Start
----------------------------------------------------------------------
function RetentionService.OnPlayerLoaded(player: Player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	joinedAt[player] = os.time()
	claimedGifts[player] = {}
	ensureQuests(player, profile)
	RetentionService.GrantOffline(player)
	local can = dailyStatus(profile)
	if can then
		PlayerState.Remotes.FX:FireClient(player, "OpenDaily", {})
	end
end

function RetentionService.Start(handlers)
	handlers.ClaimDaily = claimDaily
	handlers.ClaimQuest = claimQuest
	handlers.ClaimPlaytime = claimPlaytime
	handlers.BuyGemItem = buyGemItem

	PlayerState.OnProgress(function(player, kind, amount)
		local profile = DataService.Get(player)
		if not profile then
			return
		end
		ensureQuests(player, profile)
		for _, q in profile.Quests.List do
			if q.Id == kind and not q.Claimed then
				q.Progress = math.min(q.Goal, q.Progress + amount)
			end
		end
	end)

	PlayerState.AddSyncer(function(player, profile, snap)
		local can, day, wait = dailyStatus(profile)
		snap.Daily = { CanClaim = can, Day = day, Wait = wait, Streak = profile.Daily.Streak }
		snap.Quests = profile.Quests.List
		local played = os.time() - (joinedAt[player] or os.time())
		local claimedList = {}
		local claimed = claimedGifts[player] or {}
		for i in Config.PlaytimeGifts do
			claimedList[i] = claimed[i] == true
		end
		snap.Playtime = { Played = played, Claimed = claimedList }
		snap.GemItemBuys = profile.GemItemBuys
	end)

	-- Keep timers on the client fresh about once a second.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				PlayerState.MarkDirty(player)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player] = nil
		claimedGifts[player] = nil
	end)
end

return RetentionService
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/RetentionService")
end
