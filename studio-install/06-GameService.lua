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
local combo: { [Player]: { Count: number, Last: number } } = {}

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
local function equippedShovel(player: Player): Tool?
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("IsShovel") then
		return tool
	end
	return nil
end

local lastHint: { [Player]: number } = {}

function GameService.Dig(player: Player, spot: BasePart, isAuto: boolean?)
	local profile = DataService.Get(player)
	local root = rootOf(player)
	if not profile or not root then
		return
	end
	local tool = equippedShovel(player)
	if not tool and not isAuto then
		if os.clock() - (lastHint[player] or 0) > 2 then
			lastHint[player] = os.clock()
			PlayerState.Notify(player, "Equip your shovel first! Press 1 or tap it in your backpack.", "error")
		end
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
	if now - (lastDig[player] or 0) < Config.DigCooldown(profile.Upgrades.ShovelSpeed, profile.Shovel) - 0.05 then
		return
	end
	if not WorldBuilder.ConsumeDigSpot(spot) then
		return
	end
	lastDig[player] = now
	profile.Island = island

	-- Combo: keep digging within the window to stack a bonus.
	local c = combo[player]
	if c and now - c.Last <= Config.ComboWindow then
		c.Count = math.min(c.Count + 1, Config.ComboMax + 1)
	else
		c = { Count = 1, Last = now }
		combo[player] = c
	end
	c.Last = now
	local comboMult = 1 + (c.Count - 1) * Config.ComboPerDig

	local value = PlayerState.DigValue(player, profile, island) * comboMult
	local isCrit = math.random() < Config.CritChance
	if isCrit then
		value *= Config.CritMult
	end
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

	if tool then
		-- Plays the classic tool swing animation.
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
		task.delay(0.5, function()
			anim:Destroy()
		end)
	end
	PlayerState.Remotes.FX:FireClient(player, "Dig", {
		Position = spot.Position,
		Gold = math.floor(value),
		Gems = gems,
		Chest = isChest,
		Crit = isCrit,
		Combo = c.Count,
		ComboMult = comboMult,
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
				if os.clock() - (lastDig[player] or 0) >= Config.DigCooldown(profile.Upgrades.ShovelSpeed, profile.Shovel) then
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
						GameService.Dig(player, best, true)
					end
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Shovel tool
----------------------------------------------------------------------
local function nearestSpot(root: BasePart, range: number): BasePart?
	local best, bestDist = nil, range
	for _, spot in WorldBuilder.AllDigSpots() do
		if not spot:GetAttribute("Dug") then
			local d = (spot.Position - root.Position).Magnitude
			if d < bestDist then
				best, bestDist = spot, d
			end
		end
	end
	return best
end

local function buildShovelTool(index: number): Tool
	local def = Config.Shovels[index] or Config.Shovels[1]
	local tool = Instance.new("Tool")
	tool.Name = "Shovel"
	tool.ToolTip = def.Name
	tool.CanBeDropped = false
	tool:SetAttribute("IsShovel", true)
	tool:SetAttribute("Tier", index)
	-- Same grip as the classic sword: handle runs along Z.
	tool.GripForward = Vector3.new(-1, 0, 0)
	tool.GripPos = Vector3.new(0, 0, -1.6)
	tool.GripRight = Vector3.new(0, 1, 0)
	tool.GripUp = Vector3.new(0, 0, 1)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.35, 0.35, 4.6)
	handle.Color = Color3.fromRGB(110, 75, 45)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local scale = 1 + (index - 1) * 0.06
	local blade = Instance.new("Part")
	blade.Name = "Blade"
	blade.Size = Vector3.new(1.5 * scale, 0.2, 1.8 * scale)
	blade.Color = def.Color
	blade.Material = def.Material
	blade.CanCollide = false
	blade.Massless = true
	blade.CFrame = handle.CFrame * CFrame.new(0, 0, 2.3 + 0.9 * scale)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = blade
	weld.Parent = blade
	blade.Parent = tool

	local grip = Instance.new("Part")
	grip.Name = "GripBar"
	grip.Size = Vector3.new(1.1, 0.3, 0.3)
	grip.Color = def.Color
	grip.Material = def.Material
	grip.CanCollide = false
	grip.Massless = true
	grip.CFrame = handle.CFrame * CFrame.new(0, 0, -2.3)
	local weld2 = Instance.new("WeldConstraint")
	weld2.Part0 = handle
	weld2.Part1 = grip
	weld2.Parent = grip
	grip.Parent = tool

	if index >= 7 then
		local glow = Instance.new("PointLight")
		glow.Color = def.Color
		glow.Range = 8
		glow.Parent = blade
	end
	if index >= 4 then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = def.Color
		sp.Parent = blade
	end
	return tool
end

-- Gives (or replaces) the player's shovel. Keeps it in hand if it was equipped.
function GameService.GiveShovel(player: Player)
	local profile = DataService.Get(player)
	local char = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
	if not profile or not backpack then
		return
	end
	local wasEquipped = false
	for _, container in { backpack, char } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("IsShovel") then
					if container == char then
						wasEquipped = true
					end
					t:Destroy()
				end
			end
		end
	end
	local tool = buildShovelTool(profile.Shovel)
	tool.Activated:Connect(function()
		local root = rootOf(player)
		if not root then
			return
		end
		local spot = nearestSpot(root, Config.ShovelDigRange)
		if spot then
			GameService.Dig(player, spot)
		else
			local now = os.clock()
			if now - (lastHint[player] or 0) > 2 then
				lastHint[player] = now
				PlayerState.Notify(player, "Walk up to a red X on the sand to dig!", "info")
			end
		end
	end)
	tool.Parent = backpack
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if wasEquipped and humanoid then
		humanoid:EquipTool(tool)
	end
end

H.BuyShovel = function(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local nextIndex = profile.Shovel + 1
	local def = Config.Shovels[nextIndex]
	if not def then
		PlayerState.Notify(player, "You have the best shovel!", "info")
		return
	end
	if profile.Gold < def.Cost then
		PlayerState.Notify(player, "Not enough gold!", "error")
		return
	end
	profile.Gold -= def.Cost
	profile.Shovel = nextIndex
	PlayerState.Progress(player, "Upgrade", 1)
	PlayerState.Notify(player, "New shovel: " .. def.Name .. "! (x" .. def.Power .. " treasure)", "reward")
	GameService.GiveShovel(player)
	PlayerState.MarkDirty(player)
end

----------------------------------------------------------------------
-- Feeding the ship ("Grow a")
----------------------------------------------------------------------
H.Feed = function(player, fraction, quiet)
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
		if not quiet then
			PlayerState.Notify(player, "Dig up some gold to feed your ship!", "error")
		end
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
	PlayerState.Remotes.FX:FireClient(player, "Feed", { Amount = amount, Quiet = quiet == true })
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
		-- Slots full: swap out the weakest equipped pet.
		local weakestIndex, weakestMult = nil, math.huge
		for i, eq in profile.Equipped do
			for _, p in profile.Pets do
				if p.Uid == eq then
					local m = Config.Pets[p.Pet] and Config.Pets[p.Pet].Mult or 0
					if m < weakestMult then
						weakestIndex, weakestMult = i, m
					end
				end
			end
		end
		if not weakestIndex then
			-- Equipped list points at deleted pets; clean it up.
			profile.Equipped = {}
		else
			table.remove(profile.Equipped, weakestIndex)
		end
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

H.ToggleAutoFeed = function(player, on)
	player:SetAttribute("AutoFeed", on == true)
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

	-- Auto Feed (free toggle): keeps the ship growing while you dig.
	task.spawn(function()
		while true do
			task.wait(Config.AutoFeedInterval)
			for _, player in Players:GetPlayers() do
				local profile = DataService.Get(player)
				if profile and player:GetAttribute("AutoFeed") and profile.Gold >= 2 and profile.Tier < Config.MaxTier then
					H.Feed(player, 0.5, true)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastDig[player] = nil
		lastHint[player] = nil
		combo[player] = nil
		budget[player] = nil
	end)
end

return GameService
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/GameService")
end
