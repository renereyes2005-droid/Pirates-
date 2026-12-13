-- Step 5 of 12: ServerScriptService/Server/Services/WorldBuilder (ModuleScript)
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
	local old = parent:FindFirstChild("WorldBuilder")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "WorldBuilder"
	s.Source = [===[
--!nonstrict
-- Builds the whole map from code so the game runs in an empty Baseplate:
-- ocean, islands, dig spots, egg stands, docks, and each player's ship.
-- Swap the generated parts for real models later; gameplay reads only
-- attributes and names, not looks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)

local WorldBuilder = {}

local ISLAND_RADIUS = 140
local ISLAND_TOP = 6
local DOCK_SLOTS = 8

local world: Folder
local shipsFolder: Folder
local slotOwners: { [number]: Player? } = {}
local playerSlot: { [Player]: number } = {}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function billboard(parent: Instance, text: string, offsetY: number, size: number, color: Color3?)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(size * 10, size * 2)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 400
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = bb
	bb.Parent = parent
	return bb
end

function WorldBuilder.IslandCenter(index: number): Vector3
	return Vector3.new((index - 1) * Config.IslandSpacing, ISLAND_TOP, 0)
end

-- A spawn point on top of an island, a little inland from the docks.
function WorldBuilder.IslandSpawn(index: number): CFrame
	return CFrame.new(WorldBuilder.IslandCenter(index) + Vector3.new(0, 5, 40))
end

local function randomIslandPoint(index: number): Vector3
	local c = WorldBuilder.IslandCenter(index)
	local r = math.sqrt(math.random()) * (ISLAND_RADIUS - 25)
	local a = math.random() * math.pi * 2
	return c + Vector3.new(math.cos(a) * r, 0.1, math.sin(a) * r)
end

----------------------------------------------------------------------
-- Dig spots
----------------------------------------------------------------------
local digCallback: ((Player, BasePart) -> ())? = nil
function WorldBuilder.OnDig(cb: (Player, BasePart) -> ())
	digCallback = cb
end

local allSpots: { BasePart } = {}
function WorldBuilder.AllDigSpots(): { BasePart }
	return allSpots
end

local function makeDigSpot(islandIndex: number, parent: Instance)
	local spot = part({
		Name = "DigSpot",
		Size = Vector3.new(7, 0.4, 7),
		Color = Config.Islands[islandIndex].Sand:Lerp(Color3.new(0, 0, 0), 0.25),
		Material = Enum.Material.Sand,
		CFrame = CFrame.new(randomIslandPoint(islandIndex)),
		CanCollide = false,
	})
	spot:SetAttribute("Island", islandIndex)
	-- Red X
	for _, rot in { 45, -45 } do
		local bar = part({
			Name = "X",
			Size = Vector3.new(6, 0.2, 1),
			Color = Color3.fromRGB(220, 30, 30),
			Material = Enum.Material.SmoothPlastic,
			CFrame = spot.CFrame * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, math.rad(rot), 0),
			CanCollide = false,
		})
		bar.Parent = spot
	end
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = Color3.fromRGB(255, 220, 80)
	sparkle.Parent = spot

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Dig"
	prompt.ObjectText = "Buried Treasure"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player)
		if digCallback then
			digCallback(player, spot)
		end
	end)
	spot.Parent = parent
	table.insert(allSpots, spot)
end

-- Hide a dug spot, then pop it back up somewhere else on the island.
function WorldBuilder.ConsumeDigSpot(spot: BasePart)
	if spot:GetAttribute("Dug") then
		return false
	end
	spot:SetAttribute("Dug", true)
	local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
	end
	for _, d in spot:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
		elseif d:IsA("Sparkles") then
			d.Enabled = false
		end
	end
	spot.Transparency = 1
	task.delay(Config.DigSpotRespawn, function()
		local island = spot:GetAttribute("Island") :: number
		local newPos = randomIslandPoint(island)
		local offset = CFrame.new(newPos) * spot.CFrame:Inverse()
		for _, d in spot:GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame = offset * d.CFrame
				d.Transparency = 0
			elseif d:IsA("Sparkles") then
				d.Enabled = true
			end
		end
		spot.CFrame = CFrame.new(newPos)
		spot.Transparency = 0
		if prompt then
			prompt.Enabled = true
		end
		spot:SetAttribute("Dug", nil)
	end)
	return true
end

----------------------------------------------------------------------
-- Islands
----------------------------------------------------------------------
local eggCallback: ((Player, number) -> ())? = nil
function WorldBuilder.OnEggPrompt(cb: (Player, number) -> ())
	eggCallback = cb
end

local function palm(pos: Vector3, parent: Instance)
	local h = math.random(14, 22)
	local trunk = part({
		Name = "PalmTrunk",
		Size = Vector3.new(1.6, h, 1.6),
		Color = Color3.fromRGB(120, 85, 50),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(math.rad(math.random(-8, 8)), 0, math.rad(math.random(-8, 8))),
	})
	trunk.Parent = parent
	for i = 1, 5 do
		local leaf = part({
			Name = "Leaf",
			Size = Vector3.new(1, 0.4, 9),
			Color = Color3.fromRGB(60, 160, 60),
			Material = Enum.Material.Grass,
			CFrame = CFrame.new(pos + Vector3.new(0, h, 0)) * CFrame.Angles(0, math.rad(i * 72), 0) * CFrame.Angles(math.rad(-20), 0, 0) * CFrame.new(0, 0, -4),
			CanCollide = false,
		})
		leaf.Parent = parent
	end
end

local function buildIsland(index: number)
	local info = Config.Islands[index]
	local folder = Instance.new("Folder")
	folder.Name = info.Name
	local c = WorldBuilder.IslandCenter(index)

	local ground = part({
		Name = "Ground",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(12, ISLAND_RADIUS * 2, ISLAND_RADIUS * 2),
		CFrame = CFrame.new(c - Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = info.Sand,
		Material = Enum.Material.Sand,
	})
	ground.Parent = folder

	for _ = 1, 8 do
		palm(randomIslandPoint(index), folder)
	end

	-- Sign
	local sign = part({
		Name = "Sign",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CanCollide = false,
		CFrame = CFrame.new(c + Vector3.new(0, 30, 0)),
	})
	billboard(sign, info.Name, 0, 40, Color3.fromRGB(255, 230, 120))
	local req = billboard(sign, "Ship Tier " .. info.Tier .. "+", -8, 20, Color3.fromRGB(220, 220, 220))
	req.Name = "Req"
	sign.Parent = folder

	local spots = Instance.new("Folder")
	spots.Name = "DigSpots"
	spots.Parent = folder
	for _ = 1, Config.DigSpotsPerIsland do
		makeDigSpot(index, spots)
	end

	-- Egg stand (if this island sells an egg)
	for eggIndex, egg in Config.Eggs do
		if egg.Island == index then
			local stand = part({
				Name = "EggStand",
				Size = Vector3.new(10, 2, 10),
				Color = Color3.fromRGB(90, 60, 40),
				Material = Enum.Material.WoodPlanks,
				CFrame = CFrame.new(c + Vector3.new(-50, 1, 30)),
			})
			local eggPart = part({
				Name = "Egg",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(6, 8, 6),
				Color = Config.RarityColors.Rare,
				Material = Enum.Material.SmoothPlastic,
				CFrame = stand.CFrame * CFrame.new(0, 5, 0),
			})
			eggPart.Parent = stand
			billboard(stand, egg.Name .. "\n" .. Format.Short(Config.EggCost(egg)) .. " gold", 11, 24)
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "View Egg"
			prompt.ObjectText = egg.Name
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 14
			prompt.Parent = stand
			prompt.Triggered:Connect(function(player)
				if eggCallback then
					eggCallback(player, eggIndex)
				end
			end)
			stand.Parent = folder
		end
	end

	local spawnPad = part({
		Name = "IslandSpawn",
		Size = Vector3.new(8, 1, 8),
		Transparency = 1,
		CanCollide = false,
		CFrame = WorldBuilder.IslandSpawn(index),
	})
	spawnPad.Parent = folder

	folder.Parent = world
end

----------------------------------------------------------------------
-- Ships
----------------------------------------------------------------------
local function dockPosition(slot: number): CFrame
	local c = WorldBuilder.IslandCenter(1)
	local x = c.X + (slot - (DOCK_SLOTS + 1) / 2) * 85
	-- Ships sit in the water south of Starter Cove, bow pointing out to sea.
	return CFrame.new(x, 0, c.Z - ISLAND_RADIUS - 10) * CFrame.Angles(0, math.rad(180), 0)
end

local function buildShipModel(player: Player, tier: number, skinId: string): Model
	local skin = Config.GetSkin(skinId)
	local classIndex, mark = Config.TierClass(tier)
	local s = Config.TierScale(tier)
	local model = Instance.new("Model")
	model.Name = player.Name .. "_Ship"
	local origin = CFrame.new()

	local hullLen, hullW, hullH = 14 * s, 6 * s, 3 * s
	local hull = part({
		Name = "Hull",
		Size = Vector3.new(hullW, hullH, hullLen),
		CFrame = origin * CFrame.new(0, hullH / 2 - 1, -hullLen / 2),
		Color = skin.Hull,
		Material = skin.Material,
	})
	hull.Parent = model
	model.PrimaryPart = hull

	local bow = Instance.new("WedgePart")
	bow.Anchored = true
	bow.Size = Vector3.new(hullW, hullH, hullW)
	bow.CFrame = hull.CFrame * CFrame.new(0, 0, -hullLen / 2 - hullW / 2)
	bow.Color = skin.Hull
	bow.Material = skin.Material
	bow.Name = "Bow"
	bow.Parent = model

	local trimColor = skin.Trim or Color3.fromRGB(230, 190, 60)
	local trim = part({
		Name = "Trim",
		Size = Vector3.new(hullW + 0.3, 0.5 * s, hullLen + 0.2),
		CFrame = hull.CFrame * CFrame.new(0, hullH / 2, 0),
		Color = trimColor,
		Material = if skin.TrimNeon then Enum.Material.Neon else Enum.Material.Metal,
		CanCollide = false,
	})
	trim.Parent = model

	-- Extra decks for bigger classes
	local decks = math.min(3, classIndex // 3)
	for d = 1, decks do
		local deck = part({
			Name = "Deck" .. d,
			Size = Vector3.new(hullW * (1 - d * 0.15), hullH * 0.6, hullLen * (0.45 - d * 0.08)),
			CFrame = hull.CFrame * CFrame.new(0, hullH / 2 + hullH * 0.3 + (d - 1) * hullH * 0.6, hullLen * 0.3),
			Color = skin.Hull,
			Material = skin.Material,
		})
		deck.Parent = model
	end

	-- Masts: 1 at class 1-2, up to 4 at the top classes
	local masts = math.clamp(1 + classIndex // 3, 1, 4)
	for m = 1, masts do
		local z = -hullLen / 2 + (m / (masts + 1)) * hullLen
		local mastH = (10 + mark) * s * 0.8
		local mast = part({
			Name = "Mast",
			Size = Vector3.new(0.8 * s, mastH, 0.8 * s),
			CFrame = hull.CFrame * CFrame.new(0, hullH / 2 + mastH / 2, z + hullLen / 2 - hullLen / 2),
			Color = Color3.fromRGB(90, 60, 35),
			Material = Enum.Material.Wood,
		})
		mast.CFrame = hull.CFrame * CFrame.new(0, hullH / 2 + mastH / 2, z)
		mast.Parent = model
		local sail = part({
			Name = "Sail",
			Size = Vector3.new(hullW * 1.3, mastH * 0.55, 0.3),
			CFrame = mast.CFrame * CFrame.new(0, mastH * 0.12, -0.6 * s),
			Color = skin.Sail,
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		sail.Parent = model
	end

	-- Cannons: one pair per mark
	for i = 1, math.min(mark, 8) do
		for _, side in { -1, 1 } do
			local cannon = part({
				Name = "Cannon",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.6 * s, 0.7 * s, 0.7 * s),
				CFrame = hull.CFrame * CFrame.new(side * (hullW / 2 + 0.4 * s), hullH * 0.15, -hullLen / 2 + i * hullLen / 9),
				Color = Color3.fromRGB(40, 40, 45),
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
			cannon.Parent = model
		end
	end

	if classIndex >= 7 then
		local glow = Instance.new("PointLight")
		glow.Color = skin.Sail
		glow.Range = 30
		glow.Brightness = 2
		glow.Parent = hull
	end

	local tag = part({
		Name = "Tag",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CanCollide = false,
		CFrame = hull.CFrame * CFrame.new(0, hullH + 18 * s, 0),
	})
	billboard(tag, player.DisplayName .. "'s " .. Config.TierName(tier), 0, 30, Color3.fromRGB(255, 240, 200))
	tag.Parent = model

	if skin.Rainbow then
		model:SetAttribute("Rainbow", true)
	end
	return model
end

local feedCallback: ((Player) -> ())? = nil
function WorldBuilder.OnFeedPrompt(cb: (Player) -> ())
	feedCallback = cb
end

function WorldBuilder.RefreshShip(player: Player, tier: number, skinId: string)
	local slot = playerSlot[player]
	if not slot then
		return
	end
	local old = shipsFolder:FindFirstChild(player.Name .. "_Ship")
	if old then
		old:Destroy()
	end
	local model = buildShipModel(player, tier, skinId)
	model:PivotTo(dockPosition(slot))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Feed Ship"
	prompt.ObjectText = "Your ship"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 20 * Config.TierScale(tier)
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart
	prompt.Triggered:Connect(function(who)
		if who == player and feedCallback then
			feedCallback(player)
		end
	end)
	model.Parent = shipsFolder
end

function WorldBuilder.AssignSlot(player: Player)
	for i = 1, DOCK_SLOTS do
		if not slotOwners[i] then
			slotOwners[i] = player
			playerSlot[player] = i
			return
		end
	end
end

function WorldBuilder.ReleaseSlot(player: Player)
	local slot = playerSlot[player]
	if slot then
		slotOwners[slot] = nil
		playerSlot[player] = nil
	end
	local ship = shipsFolder:FindFirstChild(player.Name .. "_Ship")
	if ship then
		ship:Destroy()
	end
end

----------------------------------------------------------------------
-- Pets that follow the player. Anchored parts moved every frame on the
-- server, so everyone sees them and physics can't drop them.
----------------------------------------------------------------------
local RunService = game:GetService("RunService")
local petRigs: { [Player]: { Parts: { BasePart }, Folder: Folder } } = {}

function WorldBuilder.RefreshPets(player: Player, petNames: { string })
	local folderName = player.Name .. "_Pets"
	local old = workspace:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	petRigs[player] = nil
	if #petNames == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName
	local parts = {}
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, petName in petNames do
		local def = Config.Pets[petName]
		local pet = Instance.new("Part")
		pet.Name = petName
		pet.Shape = Enum.PartType.Ball
		pet.Size = Vector3.new(2.2, 2.2, 2.2)
		pet.Color = def and Config.RarityColors[def.Rarity] or Color3.new(1, 1, 1)
		pet.Material = if def and (def.Rarity == "Mythic" or def.Rarity == "Celestial") then Enum.Material.Neon else Enum.Material.SmoothPlastic
		pet.Anchored = true
		pet.CanCollide = false
		pet.CanQuery = false
		pet.CanTouch = false
		pet.CFrame = if root then root.CFrame else CFrame.new()
		-- Simple face so it reads as a creature
		for _, x in { -0.45, 0.45 } do
			local eye = Instance.new("Part")
			eye.Shape = Enum.PartType.Ball
			eye.Size = Vector3.new(0.45, 0.45, 0.45)
			eye.Color = Color3.new(0, 0, 0)
			eye.Anchored = false
			eye.CanCollide = false
			eye.CanQuery = false
			eye.CanTouch = false
			eye.Massless = true
			eye.CFrame = pet.CFrame * CFrame.new(x, 0.35, -0.95)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = pet
			weld.Part1 = eye
			weld.Parent = eye
			eye.Parent = pet
		end
		billboard(pet, petName, 2.2, 10, pet.Color)
		pet.Parent = folder
		table.insert(parts, pet)
	end
	folder.Parent = workspace
	petRigs[player] = { Parts = parts, Folder = folder }
end

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()
	for player, rig in petRigs do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and rig.Folder.Parent then
			local n = #rig.Parts
			for i, pet in rig.Parts do
				-- Fan the pets out in an arc behind the player.
				local spread = if n == 1 then 0 else (i - 1) / (n - 1) - 0.5
				local offset = Vector3.new(spread * 2 * math.min(n, 5) * 1.6, 0.5 + math.sin(t * 3 + i) * 0.4, 5 + (i % 2) * 2)
				local target = root.CFrame * CFrame.new(offset)
				local pos = pet.Position:Lerp(target.Position, math.clamp(dt * 8, 0, 1))
				pet.CFrame = CFrame.lookAt(pos, pos + root.CFrame.LookVector)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	petRigs[player] = nil
end)

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
function WorldBuilder.Build()
	world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace

	shipsFolder = Instance.new("Folder")
	shipsFolder.Name = "Ships"
	shipsFolder.Parent = workspace

	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	-- Ocean tiles (parts max out at 2048 studs)
	local totalLen = (#Config.Islands - 1) * Config.IslandSpacing + 1400
	local startX = -700
	local x = startX
	while x < startX + totalLen do
		local w = math.min(2048, startX + totalLen - x)
		local ocean = part({
			Name = "Ocean",
			Size = Vector3.new(w, 2, 1600),
			CFrame = CFrame.new(x + w / 2, -1, 0),
			Color = Color3.fromRGB(30, 120, 200),
			Material = Enum.Material.Glass,
			Transparency = 0.25,
			CanCollide = false,
		})
		ocean.Parent = world
		x += w
	end

	-- Anyone who falls into the sea gets fished out back to their island.
	local seaFloor = part({
		Name = "SeaFloor",
		Size = Vector3.new(2048, 2, 2048),
		CFrame = CFrame.new((#Config.Islands - 1) * Config.IslandSpacing / 2, -18, 0),
		Transparency = 1,
	})
	seaFloor.Parent = world
	if totalLen > 2048 then
		local extra = seaFloor:Clone()
		extra.CFrame = seaFloor.CFrame * CFrame.new(2048, 0, 0)
		extra.Parent = world
		local extra2 = seaFloor:Clone()
		extra2.CFrame = seaFloor.CFrame * CFrame.new(-2048, 0, 0)
		extra2.Parent = world
	end

	for i in Config.Islands do
		buildIsland(i)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = WorldBuilder.IslandSpawn(1) - Vector3.new(0, 4.5, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = world

	-- Sunny tropical lighting
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Haze = 1
	atmosphere.Color = Color3.fromRGB(200, 230, 255)
	atmosphere.Parent = Lighting

	-- Rainbow skins cycle color
	task.spawn(function()
		local hue = 0
		while true do
			task.wait(0.1)
			hue = (hue + 0.01) % 1
			local color = Color3.fromHSV(hue, 0.8, 1)
			for _, ship in shipsFolder:GetChildren() do
				if ship:GetAttribute("Rainbow") then
					for _, p in ship:GetChildren() do
						if p:IsA("BasePart") and (p.Name == "Hull" or p.Name == "Bow" or string.sub(p.Name, 1, 4) == "Deck") then
							p.Color = color
						end
					end
				end
			end
		end
	end)

	return seaFloor
end

function WorldBuilder.SeaFloors(): { BasePart }
	local list = {}
	for _, p in world:GetChildren() do
		if p.Name == "SeaFloor" and p:IsA("BasePart") then
			table.insert(list, p)
		end
	end
	return list
end

Players.PlayerRemoving:Connect(function(player)
	WorldBuilder.ReleaseSlot(player)
	local pets = workspace:FindFirstChild(player.Name .. "_Pets")
	if pets then
		pets:Destroy()
	end
end)

return WorldBuilder
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/WorldBuilder")
end
