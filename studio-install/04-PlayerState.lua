-- Step 4 of 12: ServerScriptService/Server/Services/PlayerState (ModuleScript)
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
	local old = parent:FindFirstChild("PlayerState")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "PlayerState"
	s.Source = [===[
--!nonstrict
-- Shared server helpers: remotes, game pass cache, multipliers, gold & XP,
-- and pushing state to the client. Every other service goes through here.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)

local PlayerState = {}

----------------------------------------------------------------------
-- Remotes
----------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
PlayerState.Remotes = {
	Action = remote("Action"), -- client -> server: (actionName, ...)
	State = remote("State"), -- server -> client: full state snapshot
	Notify = remote("Notify"), -- server -> client: (text, kind)
	FX = remote("FX"), -- server -> client: (fxName, data)
}
remotes.Parent = ReplicatedStorage

----------------------------------------------------------------------
-- Game passes
----------------------------------------------------------------------
local passCache: { [Player]: { [string]: boolean } } = {}

function PlayerState.LoadPasses(player: Player)
	local owned = {}
	for key, pass in Config.GamePasses do
		if pass.Id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.Id)
			owned[key] = ok and has or false
		end
	end
	passCache[player] = owned
end

function PlayerState.SetPass(player: Player, key: string, value: boolean)
	local cache = passCache[player]
	if cache then
		cache[key] = value
	end
end

function PlayerState.HasPass(player: Player, key: string): boolean
	local cache = passCache[player]
	return cache ~= nil and cache[key] == true
end

----------------------------------------------------------------------
-- Multipliers
----------------------------------------------------------------------
local function modLevel(profile, id: string): number
	return profile.Mods[id] or 0
end
PlayerState.ModLevel = modLevel

function PlayerState.ModBonus(profile, id: string): number
	local mod = Config.GetMod(id)
	return mod and modLevel(profile, id) * mod.Per or 0
end

function PlayerState.BoostRemaining(profile): number
	return math.max(0, (profile.Boosts.Gold2x or 0) - os.time())
end

-- +10% per Roblox friend in the same server (set by ReferralService).
function PlayerState.FriendBoost(player: Player): number
	local n = (player:GetAttribute("FriendsInServer") :: number?) or 0
	return math.min(Config.Referral.FriendBoostMax, n * Config.Referral.FriendBoostPer)
end

-- Applies to every gold source.
function PlayerState.GoldMultiplier(player: Player, profile): number
	local m = 1 + profile.Rebirths * Config.RebirthBonus
	if PlayerState.HasPass(player, "DoubleGold") then
		m *= 2
	end
	if PlayerState.HasPass(player, "VIP") then
		m *= 1 + Config.VIPGoldBonus
	end
	if PlayerState.BoostRemaining(profile) > 0 then
		m *= 2
	end
	m *= 1 + PlayerState.FriendBoost(player)
	return m
end

function PlayerState.PetMultiplier(profile): number
	local bonus = 0
	for _, uid in profile.Equipped do
		for _, pet in profile.Pets do
			if pet.Uid == uid then
				local def = Config.Pets[pet.Pet]
				if def then
					bonus += def.Mult - 1
				end
				break
			end
		end
	end
	return 1 + bonus
end

function PlayerState.EquipSlots(player: Player, profile): number
	local slots = Config.BaseEquipSlots + profile.ExtraSlots
	if PlayerState.HasPass(player, "PetSlots") then
		slots += 2
	end
	return slots
end

function PlayerState.DigValue(player: Player, profile, islandIndex: number): number
	local shovelDef = Config.Shovels[profile.Shovel] or Config.Shovels[1]
	local shovel = shovelDef.Power * (1 + 0.25 * profile.Upgrades.ShovelPower)
	local cannons = 1 + PlayerState.ModBonus(profile, "Cannons")
	return Config.DigValue(islandIndex) * shovel * cannons * PlayerState.PetMultiplier(profile) * PlayerState.GoldMultiplier(player, profile)
end

-- Passive gold per second from the ship (before the global gold multiplier).
function PlayerState.BasePassive(profile): number
	local sails = 1 + PlayerState.ModBonus(profile, "Sails")
	return Config.TierGoldPerSec(profile.Tier) * sails * PlayerState.PetMultiplier(profile)
end

function PlayerState.PassivePerSec(player: Player, profile): number
	return PlayerState.BasePassive(profile) * PlayerState.GoldMultiplier(player, profile)
end

function PlayerState.HighestIsland(profile): number
	local best = 1
	for i, island in Config.Islands do
		if profile.Tier >= island.Tier then
			best = i
		end
	end
	return best
end

----------------------------------------------------------------------
-- Signals (very small callback lists)
----------------------------------------------------------------------
local shipChangedCallbacks: { (Player) -> () } = {}
function PlayerState.OnShipChanged(cb: (Player) -> ())
	table.insert(shipChangedCallbacks, cb)
end
function PlayerState.FireShipChanged(player: Player)
	for _, cb in shipChangedCallbacks do
		task.spawn(cb, player)
	end
end

local progressCallbacks: { (Player, string, number) -> () } = {}
function PlayerState.OnProgress(cb: (Player, string, number) -> ())
	table.insert(progressCallbacks, cb)
end
-- Quest progress events: "Dig", "Feed", "Hatch", "Chest", "Upgrade"
function PlayerState.Progress(player: Player, kind: string, amount: number)
	for _, cb in progressCallbacks do
		cb(player, kind, amount)
	end
end

----------------------------------------------------------------------
-- Currency & growth
----------------------------------------------------------------------
function PlayerState.Notify(player: Player, text: string, kind: string?)
	PlayerState.Remotes.Notify:FireClient(player, text, kind or "info")
end

function PlayerState.AddGold(player: Player, amount: number)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	amount = math.floor(amount)
	profile.Gold += amount
	if amount > 0 then
		profile.Stats.TotalGold += amount
	end
	PlayerState.MarkDirty(player)
end

function PlayerState.AddGems(player: Player, amount: number)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	profile.Gems += math.floor(amount)
	PlayerState.MarkDirty(player)
end

function PlayerState.AddBoost(player: Player, minutes: number)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local now = os.time()
	profile.Boosts.Gold2x = math.max(profile.Boosts.Gold2x or 0, now) + minutes * 60
	PlayerState.MarkDirty(player)
end

-- Adds XP and grows through as many tiers as it covers.
function PlayerState.AddShipXP(player: Player, xp: number)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local oldTier = profile.Tier
	local oldIsland = PlayerState.HighestIsland(profile)
	profile.ShipXP += xp
	while profile.Tier < Config.MaxTier and profile.ShipXP >= Config.TierXP(profile.Tier) do
		profile.ShipXP -= Config.TierXP(profile.Tier)
		profile.Tier += 1
	end
	if profile.Tier >= Config.MaxTier then
		profile.ShipXP = 0
	end
	if profile.Tier ~= oldTier then
		-- Milestone skins unlock automatically.
		for _, skin in Config.Skins do
			if skin.Unlock.Type == "Tier" and profile.Tier >= skin.Unlock.Value and not profile.OwnedSkins[skin.Id] then
				profile.OwnedSkins[skin.Id] = true
				PlayerState.Notify(player, "New ship skin unlocked: " .. skin.Name .. "!", "skin")
			end
		end
		PlayerState.Remotes.FX:FireClient(player, "TierUp", { Tier = profile.Tier, Name = Config.TierName(profile.Tier) })
		local newIsland = PlayerState.HighestIsland(profile)
		if newIsland > oldIsland then
			PlayerState.Notify(player, "New island unlocked: " .. Config.Islands[newIsland].Name .. "! Open the map to sail there.", "island")
		end
		PlayerState.UpdateLeaderstats(player)
		PlayerState.FireShipChanged(player)
	end
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Leaderstats
----------------------------------------------------------------------
function PlayerState.SetupLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local tier = Instance.new("IntValue")
	tier.Name = "Ship Tier"
	tier.Parent = ls
	local reb = Instance.new("IntValue")
	reb.Name = "Rebirths"
	reb.Parent = ls
	ls.Parent = player
	PlayerState.UpdateLeaderstats(player)
end

function PlayerState.UpdateLeaderstats(player: Player)
	local profile = DataService.Get(player)
	local ls = player:FindFirstChild("leaderstats")
	if not profile or not ls then
		return
	end
	(ls:FindFirstChild("Ship Tier") :: IntValue).Value = profile.Tier;
	(ls:FindFirstChild("Rebirths") :: IntValue).Value = profile.Rebirths
end

----------------------------------------------------------------------
-- Sync state to client (batched)
----------------------------------------------------------------------
local dirty: { [Player]: boolean } = {}
local extraSyncers: { (Player, any, any) -> () } = {}

function PlayerState.AddSyncer(fn: (Player, any, any) -> ())
	table.insert(extraSyncers, fn)
end

function PlayerState.MarkDirty(player: Player)
	dirty[player] = true
end

function PlayerState.Snapshot(player: Player)
	local profile = DataService.Get(player)
	if not profile then
		return nil
	end
	local passes = {}
	for key in Config.GamePasses do
		passes[key] = PlayerState.HasPass(player, key)
	end
	local snap = {
		Gold = profile.Gold,
		Gems = profile.Gems,
		Tier = profile.Tier,
		ShipXP = profile.ShipXP,
		Island = profile.Island,
		HighestIsland = PlayerState.HighestIsland(profile),
		Upgrades = profile.Upgrades,
		Mods = profile.Mods,
		Skin = profile.Skin,
		OwnedSkins = profile.OwnedSkins,
		Rebirths = profile.Rebirths,
		Pets = profile.Pets,
		Equipped = profile.Equipped,
		ExtraSlots = profile.ExtraSlots,
		EquipSlots = PlayerState.EquipSlots(player, profile),
		Passes = passes,
		BoostRemaining = PlayerState.BoostRemaining(profile),
		GoldMultiplier = PlayerState.GoldMultiplier(player, profile),
		PetMultiplier = PlayerState.PetMultiplier(profile),
		PassivePerSec = PlayerState.PassivePerSec(player, profile),
		DigValue = PlayerState.DigValue(player, profile, profile.Island),
		DigCooldown = Config.DigCooldown(profile.Upgrades.ShovelSpeed, profile.Shovel),
		Shovel = profile.Shovel,
		Stats = profile.Stats,
		FriendBoost = PlayerState.FriendBoost(player),
	}
	for _, fn in extraSyncers do
		fn(player, profile, snap)
	end
	return snap
end

function PlayerState.Flush(player: Player)
	dirty[player] = nil
	local snap = PlayerState.Snapshot(player)
	if snap then
		PlayerState.Remotes.State:FireClient(player, snap)
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		for player in dirty do
			if player.Parent then
				PlayerState.Flush(player)
			else
				dirty[player] = nil
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	passCache[player] = nil
	dirty[player] = nil
end)

return PlayerState
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/PlayerState")
end
