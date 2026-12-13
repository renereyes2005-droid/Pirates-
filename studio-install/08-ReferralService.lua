-- Step 8 of 12: ServerScriptService/Server/Services/ReferralService (ModuleScript)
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
	local old = parent:FindFirstChild("ReferralService")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "ReferralService"
	s.Source = [===[
--!nonstrict
-- Friend referrals and playing together.
--  * Invite button uses Roblox's own invite prompt (SocialService, on the client).
--  * A NEW player who joins from an invite gets gems; so does the inviter.
--  * When that friend comes back on a later day, the inviter gets a bigger reward.
--  * Every Roblox friend in your server gives +10% gold (max +50%).
-- Rewards are in-game currency only. Rewards to an inviter who is offline or in
-- another server wait in a DataStore inbox until they next join.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local PlayerState = require(script.Parent.PlayerState)

local ReferralService = {}

local inboxOk, inbox = pcall(function()
	return DataStoreService:GetDataStore(Config.DataStoreName .. "_ReferralInbox")
end)
if not inboxOk then
	inbox = nil -- unpublished place: referral rewards to other servers are skipped
end
local R = Config.Referral

local function sendToInbox(referrerId: number, entry)
	if not inbox then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			inbox:UpdateAsync("ref_" .. referrerId, function(old)
				old = old or {}
				if #old < 100 then
					table.insert(old, entry)
				end
				return old
			end)
		end)
		if not ok then
			warn("[Referral] inbox write failed:", err)
		end
		-- If the inviter is in this server, hand it over right away.
		local referrer = Players:GetPlayerByUserId(referrerId)
		if referrer then
			ReferralService.ClaimInbox(referrer)
		end
	end)
end

function ReferralService.ClaimInbox(player: Player)
	local profile = DataService.Get(player)
	if not profile or not inbox then
		return
	end
	local entries = {}
	local ok, err = pcall(function()
		inbox:UpdateAsync("ref_" .. player.UserId, function(old)
			entries = old or {}
			if #entries == 0 then
				return nil -- nothing to change
			end
			return {}
		end)
	end)
	if not ok then
		warn("[Referral] inbox read failed:", err)
		return
	end
	for _, entry in entries do
		if profile.Referral.Rewarded >= R.MaxRewardedReferrals then
			break
		end
		if entry.Kind == "Join" then
			profile.Referral.Rewarded += 1
			PlayerState.AddGems(player, R.ReferrerJoinGems)
			PlayerState.Notify(player, (entry.Name or "A friend") .. " joined from your invite! +" .. R.ReferrerJoinGems .. " gems", "reward")
		elseif entry.Kind == "Return" then
			PlayerState.AddGems(player, R.ReferrerReturnGems)
			PlayerState.Notify(player, (entry.Name or "Your friend") .. " came back to sail again! +" .. R.ReferrerReturnGems .. " gems", "reward")
		end
	end
end

----------------------------------------------------------------------
-- Friends in server boost
----------------------------------------------------------------------
local friendCache: { [string]: boolean } = {}

local function areFriends(a: Player, b: Player): boolean
	local key = math.min(a.UserId, b.UserId) .. "_" .. math.max(a.UserId, b.UserId)
	local cached = friendCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(a.IsFriendsWithAsync, a, b.UserId)
	local value = ok and result == true
	friendCache[key] = value
	return value
end

local function recountFriends()
	local list = Players:GetPlayers()
	for _, p in list do
		local n = 0
		for _, other in list do
			if other ~= p and areFriends(p, other) then
				n += 1
			end
		end
		if p:GetAttribute("FriendsInServer") ~= n then
			p:SetAttribute("FriendsInServer", n)
			if n > 0 then
				PlayerState.Notify(p, string.format("Sailing with %d friend%s: +%d%% gold!", n, n == 1 and "" or "s", math.floor(math.min(R.FriendBoostMax, n * R.FriendBoostPer) * 100)), "reward")
			end
			PlayerState.MarkDirty(p)
		end
	end
end

----------------------------------------------------------------------
-- Join handling
----------------------------------------------------------------------
function ReferralService.OnPlayerLoaded(player: Player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local ref = profile.Referral
	local isNew = ref.FirstJoin == 0
	if isNew then
		ref.FirstJoin = os.time()
		local joinData = player:GetJoinData()
		local referrerId = joinData and joinData.ReferredByPlayerId or 0
		if typeof(referrerId) == "number" and referrerId > 0 and referrerId ~= player.UserId then
			ref.ReferredBy = referrerId
			PlayerState.AddGems(player, R.InviteeJoinGems)
			PlayerState.Notify(player, "Welcome aboard! Your friend's invite gave you +" .. R.InviteeJoinGems .. " gems.", "reward")
			sendToInbox(referrerId, { Kind = "Join", From = player.UserId, Name = player.DisplayName, At = os.time() })
		end
	elseif ref.ReferredBy ~= 0 and not ref.ReturnPaid and os.time() - ref.FirstJoin >= R.ReturnMinHours * 3600 then
		ref.ReturnPaid = true
		sendToInbox(ref.ReferredBy, { Kind = "Return", From = player.UserId, Name = player.DisplayName, At = os.time() })
	end

	task.spawn(ReferralService.ClaimInbox, player)
	task.spawn(recountFriends)
end

function ReferralService.Start()
	PlayerState.AddSyncer(function(_player, profile, snap)
		snap.Referral = {
			Rewarded = profile.Referral.Rewarded,
			Max = R.MaxRewardedReferrals,
		}
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(recountFriends)
	end)
	-- Pick up rewards from friends who joined while we're in another server.
	task.spawn(function()
		while true do
			task.wait(120)
			for _, player in Players:GetPlayers() do
				task.spawn(ReferralService.ClaimInbox, player)
			end
		end
	end)
end

return ReferralService
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/ReferralService")
end
