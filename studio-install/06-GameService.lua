-- Step 6 of 12: ServerScriptService/Server/Services/GameService (ModuleScript)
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
	local old = parent:FindFirstChild("GameService")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "GameService"
	s.Source = [===[
--!nonstrict
-- Core loop: dig treasure -> feed the ship -> ship grows -> new islands,
-- plus shovel upgrades, ship mods, skins, eggs/pets, sailing and rebirth.
-- Every action is validated here on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)
local PlayerState = require(script.Parent.PlayerState)
local WorldBuilder = require(script.Parent.WorldBuilder)

local GameService = {}
GameService.Handlers = {} :: { [string]: (Player, ...any) -> () }
local H = GameService.Handlers

local lastDig: { [Player]: number } = {}

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function equippedPetNames(profile): { string }
	local names = {}
	for _, uid in profile.Equipped do
		for _, pet in profile.Pets do
			if pet.Uid == uid then
				table.insert(names, pet.Pet)
			end
		end
	end
	return names
end

function GameService.RefreshPets(player: Player)
	local profile = DataService.Get(player)
	if profile then
		WorldBuilder.RefreshPets(player, equippedPetNames(profile))
	end
end

function GameService.RefreshShip(player: Player)
	local profile = DataService.Get(player)
	if profile then
		WorldBuilder.RefreshShip(player, profile.Tier, profile.Skin)
	end
end

function GameService.TeleportToIsland(player: Player, index: number)
	local char = player.Character
	if char then
		char:PivotTo(WorldBuilder.IslandSpawn(index))
	end
end

----------------------------------------------------------------------
-- Digging
----------------------------------------------------------------------
function GameService.Dig(player: Player, spot: BasePart)
	local profile = DataService.Get(player)
	local root = rootOf(player)
	if not profile or not root then
		return
	end
	local island = spot:GetAttribute("Island") :: number
	if PlayerState.HighestIsland(profile) < island then
		PlayerState.Notify(player, "Grow your ship to Tier " .. Config.Islands[island].Tier .. " to dig here!", "error")
		return
	end
	if (root.Position - spot.Position).Magnitude > 20 then
		return
	end
	local now = os.clock()
	if now - (lastDig[player] or 0) < Config.DigCooldown(profile.Upgrades.ShovelSpeed) - 0.05 then
		return
	end
	if not WorldBuilder.ConsumeDigSpot(spot) then
		return
	end
	lastDig[player] = now
	profile.Island = island

	local value = PlayerState.DigValue(player, profile, island)
	local chestChance = Config.JackpotChance * (1 + PlayerState.ModBonus(profile, "Figurehead"))
	local isChest = math.random() < chestChance
	if isChest then
		value *= 10
		profile.Stats.Chests += 1
		PlayerState.Progress(player, "Chest", 1)
	end
	PlayerState.AddGold(player, value)
	profile.Stats.Digs += 1
	PlayerState.Progress(player, "Dig", 1)

	local gems = 0
	local gemChance = Config.GemChance + PlayerState.ModBonus(profile, "Crow") / 10
	if math.random() < gemChance then
		gems = math.random(1, 3)
		PlayerState.AddGems(player, gems)
	end

	PlayerState.Remotes.FX:FireClient(player, "Dig", {
		Position = spot.Position,
		Gold = math.floor(value),
		Gems = gems,
		Chest = isChest,
	})
end

-- Auto Dig pass: digs the nearest treasure in range on a timer.
local function autoDigLoop()
	while true do
		task.wait(0.25)
		for _, player in Players:GetPlayers() do
			local profile = DataService.Get(player)
			local root = rootOf(player)
			if profile and root and PlayerState.HasPass(player, "AutoDig") and player:GetAttribute("AutoDigOn") ~= false then
				if os.clock() - (lastDig[player] or 0) >= Config.DigCooldown(profile.Upgrades.ShovelSpeed) then
					local best, bestDist = nil, 18
					for _, spot in WorldBuilder.AllDigSpots() do
						if not spot:GetAttribute("Dug") then
							local d = (spot.Position - root.Position).Magnitude
							if d < bestDist then
								best, bestDist = spot, d
							end
						end
					end
					if best then
						GameService.Dig(player, best)
					end
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Feeding the ship ("Grow a")
----------------------------------------------------------------------
H.Feed = function(player, fraction)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	if typeof(fraction) ~= "number" then
		fraction = 1
	end
	fraction = math.clamp(fraction, 0.01, 1)
	if profile.Tier >= Config.MaxTier then
		PlayerState.Notify(player, "Your ship is fully grown! Rebirth for a permanent bonus.", "info")
		return
	end
	local amount = math.floor(profile.Gold * fraction)
	if amount <= 0 then
		PlayerState.Notify(player, "Dig up some gold to feed your ship!", "error")
		return
	end
	-- Don't overfeed past max tier: cap to what's needed to hit tier 100.
	local barrels = 1 + PlayerState.ModBonus(profile, "Barrels")
	local need = Config.TierXP(profile.Tier) - profile.ShipXP
	for t = profile.Tier + 1, Config.MaxTier - 1 do
		need += Config.TierXP(t)
		if need * 1 > amount * barrels then
			break
		end
	end
	amount = math.min(amount, math.ceil(need / barrels))
	profile.Gold -= amount
	PlayerState.Progress(player, "Feed", amount)
	PlayerState.Remotes.FX:FireClient(player, "Feed", { Amount = amount })
	PlayerState.AddShipXP(player, amount * barrels)
end

----------------------------------------------------------------------
-- Shovel upgrades and ship mods
----------------------------------------------------------------------
H.BuyUpgrade = function(player, key)
	local profile = DataService.Get(player)
	if not profile or typeof(key) ~= "string" or not Config.Upgrades[key] then
		return
	end
	local level = profile.Upgrades[key] or 0
	if level >= Config.Upgrades[key].Max then
		return
	end
	local cost = Config.UpgradeCost(key, level)
	if profile.Gold < cost then
		PlayerState.Notify(player, "Not enough gold!", "error")
		return
	end
	profile.Gold -= cost
	profile.Upgrades[key] = level + 1
	PlayerState.Progress(player, "Upgrade", 1)
	PlayerState.MarkDirty(player)
end

H.BuyMod = function(player, id)
	local profile = DataService.Get(player)
	local mod = typeof(id) == "string" and Config.GetMod(id) or nil
	if not profile or not mod then
		return
	end
	local level = profile.Mods[mod.Id] or 0
	if level >= mod.Max then
		return
	end
	local cost = Config.ModCost(mod, level)
	if profile.Gold < cost then
		PlayerState.Notify(player, "Not enough gold!", "error")
		return
	end
	profile.Gold -= cost
	profile.Mods[mod.Id] = level + 1
	PlayerState.Progress(player, "Upgrade", 1)
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Skins
----------------------------------------------------------------------
H.BuySkin = function(player, id)
	local profile = DataService.Get(player)
	if not profile or typeof(id) ~= "string" then
		return
	end
	local skin = Config.GetSkin(id)
	if skin.Id ~= id or profile.OwnedSkins[id] or skin.Unlock.Type ~= "Gems" then
		return
	end
	if profile.Gems < skin.Unlock.Value then
		PlayerState.Notify(player, "Not enough gems!", "error")
		return
	end
	profile.Gems -= skin.Unlock.Value
	profile.OwnedSkins[id] = true
	PlayerState.Notify(player, "Unlocked " .. skin.Name .. "!", "skin")
	PlayerState.MarkDirty(player)
end

local function ownsSkin(player: Player, profile, skin): boolean
	if profile.OwnedSkins[skin.Id] or skin.Unlock.Type == "Free" then
		return true
	end
	if skin.Unlock.Type == "Pass" then
		return PlayerState.HasPass(player, skin.Unlock.Value)
	end
	if skin.Unlock.Type == "Tier" then
		return profile.Tier >= skin.Unlock.Value
	end
	return false
end

H.EquipSkin = function(player, id)
	local profile = DataService.Get(player)
	if not profile or typeof(id) ~= "string" then
		return
	end
	local skin = Config.GetSkin(id)
	if skin.Id ~= id or not ownsSkin(player, profile, skin) then
		return
	end
	profile.Skin = id
	GameService.RefreshShip(player)
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Eggs & pets (gold only; odds shown in the egg panel)
----------------------------------------------------------------------
local function rollPet(egg): string
	local total = 0
	for _, entry in egg.Odds do
		total += entry[2]
	end
	local r = math.random() * total
	for _, entry in egg.Odds do
		r -= entry[2]
		if r <= 0 then
			return entry[1]
		end
	end
	return egg.Odds[1][1]
end

H.HatchEgg = function(player, eggIndex)
	local profile = DataService.Get(player)
	local egg = typeof(eggIndex) == "number" and Config.Eggs[eggIndex] or nil
	if not profile or not egg then
		return
	end
	if PlayerState.HighestIsland(profile) < egg.Island then
		PlayerState.Notify(player, "Unlock " .. Config.Islands[egg.Island].Name .. " first!", "error")
		return
	end
	if #profile.Pets >= Config.MaxPetInventory then
		PlayerState.Notify(player, "Pet inventory full! Delete some pets.", "error")
		return
	end
	local cost = Config.EggCost(egg)
	if profile.Gold < cost then
		PlayerState.Notify(player, "Not enough gold!", "error")
		return
	end
	profile.Gold -= cost
	local petName = rollPet(egg)
	local uid = profile.NextPetUid
	profile.NextPetUid += 1
	table.insert(profile.Pets, { Uid = uid, Pet = petName })
	profile.Stats.Hatched += 1
	-- Auto-equip if there's a free slot
	if #profile.Equipped < PlayerState.EquipSlots(player, profile) then
		table.insert(profile.Equipped, uid)
		GameService.RefreshPets(player)
	end
	PlayerState.Progress(player, "Hatch", 1)
	PlayerState.Remotes.FX:FireClient(player, "Hatch", { Pet = petName, Egg = egg.Name })
	PlayerState.MarkDirty(player)
end

H.EquipPet = function(player, uid)
	local profile = DataService.Get(player)
	if not profile or typeof(uid) ~= "number" then
		return
	end
	if table.find(profile.Equipped, uid) then
		return
	end
	local found = false
	for _, p in profile.Pets do
		if p.Uid == uid then
			found = true
		end
	end
	if not found then
		return
	end
	if #profile.Equipped >= PlayerState.EquipSlots(player, profile) then
		PlayerState.Notify(player, "All pet slots are full.", "error")
		return
	end
	table.insert(profile.Equipped, uid)
	GameService.RefreshPets(player)
	PlayerState.MarkDirty(player)
end

H.UnequipPet = function(player, uid)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local i = table.find(profile.Equipped, uid)
	if i then
		table.remove(profile.Equipped, i)
		GameService.RefreshPets(player)
		PlayerState.MarkDirty(player)
	end
end

H.EquipBest = function(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local sorted = table.clone(profile.Pets)
	table.sort(sorted, function(a, b)
		return (Config.Pets[a.Pet] and Config.Pets[a.Pet].Mult or 0) > (Config.Pets[b.Pet] and Config.Pets[b.Pet].Mult or 0)
	end)
	profile.Equipped = {}
	for i = 1, math.min(#sorted, PlayerState.EquipSlots(player, profile)) do
		table.insert(profile.Equipped, sorted[i].Uid)
	end
	GameService.RefreshPets(player)
	PlayerState.MarkDirty(player)
end

H.DeletePet = function(player, uid)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	for i, p in profile.Pets do
		if p.Uid == uid then
			table.remove(profile.Pets, i)
			local e = table.find(profile.Equipped, uid)
			if e then
				table.remove(profile.Equipped, e)
				GameService.RefreshPets(player)
			end
			PlayerState.MarkDirty(player)
			return
		end
	end
end

----------------------------------------------------------------------
-- Sailing & rebirth
----------------------------------------------------------------------
H.Sail = function(player, index)
	local profile = DataService.Get(player)
	if not profile or typeof(index) ~= "number" or not Config.Islands[index] then
		return
	end
	if PlayerState.HighestIsland(profile) < index then
		PlayerState.Notify(player, "Your ship needs Tier " .. Config.Islands[index].Tier .. " to sail there.", "error")
		return
	end
	profile.Island = index
	GameService.TeleportToIsland(player, index)
	PlayerState.Remotes.FX:FireClient(player, "Sail", { Island = Config.Islands[index].Name })
	PlayerState.MarkDirty(player)
end

H.Rebirth = function(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	if profile.Tier < Config.RebirthTier then
		PlayerState.Notify(player, "Reach Tier " .. Config.RebirthTier .. " to rebirth.", "error")
		return
	end
	profile.Rebirths += 1
	profile.Gold = 0
	profile.Tier = 1
	profile.ShipXP = 0
	profile.Island = 1
	profile.Upgrades = { ShovelPower = 0, ShovelSpeed = 0 }
	local kept = {}
	for _, mod in Config.Mods do
		if mod.KeepOnRebirth and profile.Mods[mod.Id] then
			kept[mod.Id] = profile.Mods[mod.Id]
		end
	end
	profile.Mods = kept
	GameService.TeleportToIsland(player, 1)
	GameService.RefreshShip(player)
	PlayerState.UpdateLeaderstats(player)
	PlayerState.Remotes.FX:FireClient(player, "Rebirth", { Rebirths = profile.Rebirths })
	PlayerState.Notify(
		player,
		string.format("Rebirth %d! You now earn %s%% more gold forever.", profile.Rebirths, Format.Short(profile.Rebirths * Config.RebirthBonus * 100)),
		"rebirth"
	)
	PlayerState.MarkDirty(player)
end

H.ToggleAutoDig = function(player, on)
	player:SetAttribute("AutoDigOn", on == true)
end

----------------------------------------------------------------------
-- Start
----------------------------------------------------------------------
function GameService.Start()
	WorldBuilder.OnDig(GameService.Dig)
	WorldBuilder.OnFeedPrompt(function(player)
		H.Feed(player, 1)
	end)
	WorldBuilder.OnEggPrompt(function(player, eggIndex)
		PlayerState.Remotes.FX:FireClient(player, "OpenEgg", { Egg = eggIndex })
	end)
	PlayerState.OnShipChanged(GameService.RefreshShip)

	-- Sea floor: fish players out of the water back to their island.
	for _, floor in WorldBuilder.SeaFloors() do
		floor.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			local profile = player and DataService.Get(player)
			if player and profile then
				GameService.TeleportToIsland(player, profile.Island)
			end
		end)
	end

	-- Action remote with a simple rate limit.
	local budget: { [Player]: number } = {}
	PlayerState.Remotes.Action.OnServerEvent:Connect(function(player, action, ...)
		budget[player] = (budget[player] or 0) + 1
		if budget[player] > 30 then
			return
		end
		local handler = typeof(action) == "string" and H[action] or nil
		if handler then
			local ok, err = pcall(handler, player, ...)
			if not ok then
				warn("[Action]", action, err)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			table.clear(budget)
		end
	end)

	-- Passive income from the ship, every second.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local profile = DataService.Get(player)
				if profile then
					PlayerState.AddGold(player, PlayerState.PassivePerSec(player, profile))
				end
			end
		end
	end)

	task.spawn(autoDigLoop)

	Players.PlayerRemoving:Connect(function(player)
		lastDig[player] = nil
		budget[player] = nil
	end)
end

return GameService
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/GameService")
end
