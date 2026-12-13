-- Step 3 of 12: ServerScriptService/Server/Services/DataService (ModuleScript)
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
	local old = parent:FindFirstChild("DataService")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "DataService"
	s.Source = [===[
--!nonstrict
-- Loads, autosaves and saves player data with DataStoreService.
-- For a big launch, consider swapping this for ProfileStore (session locking).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local DataService = {}

-- GetDataStore errors in places that were never published, so don't let
-- that stop the whole server. Without a store, saves are skipped (Studio only).
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(Config.DataStoreName)
end)
if not storeOk then
	warn("[DataService] DataStores unavailable (publish the place and enable API access to save):", store)
	store = nil
end
local profiles: { [Player]: any } = {}
local loadFailed: { [Player]: boolean } = {}

local function template()
	return {
		Gold = 0,
		Gems = 0,
		Tier = 1,
		ShipXP = 0,
		Island = 1, -- island the player is standing on
		Shovel = 1, -- index into Config.Shovels (best owned)
		Upgrades = { ShovelPower = 0, ShovelSpeed = 0 },
		Mods = {} :: { [string]: number },
		Skin = "Classic",
		OwnedSkins = { Classic = true } :: { [string]: boolean },
		Rebirths = 0,
		Pets = {} :: { { Uid: number, Pet: string } },
		Equipped = {} :: { number },
		NextPetUid = 1,
		ExtraSlots = 0, -- bought with gems
		Daily = { Streak = 0, LastClaim = 0 },
		Quests = { Day = -1, List = {} },
		Boosts = { Gold2x = 0 }, -- unix expiry
		LastOnline = 0,
		Receipts = {} :: { [string]: boolean },
		ReceiptOrder = {} :: { string },
		Stats = { Digs = 0, Hatched = 0, TotalGold = 0, Chests = 0 },
		GemItemBuys = {} :: { [string]: number },
		Referral = {
			ReferredBy = 0, -- UserId of the friend who invited this player
			FirstJoin = 0,
			ReturnPaid = false,
			Rewarded = 0, -- how many invited friends paid out to this player
		},
	}
end

-- Adds any keys missing from saved data (so updates don't break old saves).
local function reconcile(data, tmpl)
	for k, v in tmpl do
		if data[k] == nil then
			if typeof(v) == "table" then
				data[k] = table.clone(v)
			else
				data[k] = v
			end
		elseif typeof(v) == "table" and typeof(data[k]) == "table" and next(v) ~= nil then
			reconcile(data[k], v)
		end
	end
	return data
end

local function retry<T>(fn: () -> T, attempts: number): (boolean, T?)
	for i = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn("[DataService] attempt", i, "failed:", result)
		task.wait(1.5 * i)
	end
	return false, nil
end

function DataService.Load(player: Player)
	local key = "u_" .. player.UserId
	local ok, data = false, nil
	if store then
		ok, data = retry(function()
			return store:GetAsync(key)
		end, if RunService:IsStudio() then 1 else 4)
	end
	if not ok then
		-- Don't let them play on a blank save that would overwrite real data.
		loadFailed[player] = true
		if RunService:IsStudio() then
			warn("[DataService] DataStore unavailable in Studio (turn on API access to test saving). Using a temporary save.")
			local profile = template()
			profiles[player] = profile
			return profile
		end
		player:Kick("Couldn't load your save. Please rejoin in a moment.")
		return nil
	end
	local profile = reconcile(data or {}, template())
	profiles[player] = profile
	return profile
end

function DataService.Get(player: Player)
	return profiles[player]
end

function DataService.Save(player: Player): boolean
	local profile = profiles[player]
	if not profile or loadFailed[player] or not store then
		return false
	end
	profile.LastOnline = os.time()
	local key = "u_" .. player.UserId
	local ok = retry(function()
		store:SetAsync(key, profile, { player.UserId })
		return true
	end, 3)
	return ok
end

function DataService.Release(player: Player)
	DataService.Save(player)
	profiles[player] = nil
	loadFailed[player] = nil
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveSeconds)
			for _, player in Players:GetPlayers() do
				task.spawn(DataService.Save, player)
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() then
			-- Still save in Studio if API access is on, but don't hang forever.
			task.wait(1)
		end
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				DataService.Save(player)
				pending -= 1
			end)
		end
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.2)
		end
	end)
end

return DataService
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/DataService")
end
