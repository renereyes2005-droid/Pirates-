-- Step 12 of 12: ServerScriptService/Server/Main (Script)
do
	local parent = game:GetService("ServerScriptService")
	for _, folderName in { "Server" } do
		local f = parent:FindFirstChild(folderName)
		if not f then
			f = Instance.new("Folder")
			f.Name = folderName
			f.Parent = parent
		end
		parent = f
	end
	local old = parent:FindFirstChild("Main")
	if old then old:Destroy() end
	local s = Instance.new("Script")
	s.Name = "Main"
	s.Source = [===[
--!nonstrict
-- Server entry point: build the world, start services, handle joins.

local Players = game:GetService("Players")

local Services = script.Parent:WaitForChild("Services")
local DataService = require(Services.DataService)
local PlayerState = require(Services.PlayerState)
local WorldBuilder = require(Services.WorldBuilder)
local GameService = require(Services.GameService)
local RetentionService = require(Services.RetentionService)
local ReferralService = require(Services.ReferralService)
local ShopService = require(Services.ShopService)

WorldBuilder.Build()
DataService.Start()
GameService.Start()
RetentionService.Start(GameService.Handlers)
ReferralService.Start()
ShopService.Start()

local function onPlayerAdded(player: Player)
	local profile = DataService.Load(player)
	if not profile or not player.Parent then
		return
	end
	PlayerState.LoadPasses(player)
	PlayerState.SetupLeaderstats(player)
	WorldBuilder.AssignSlot(player)
	GameService.RefreshShip(player)

	local function onCharacter(char: Model)
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1)
		local p = DataService.Get(player)
		if p then
			GameService.TeleportToIsland(player, p.Island)
			GameService.RefreshPets(player)
			GameService.GiveShovel(player)
			local head = char:FindFirstChild("Head")
			if head and PlayerState.HasPass(player, "VIP") then
				local tag = Instance.new("BillboardGui")
				tag.Name = "VIPTag"
				tag.Size = UDim2.fromOffset(120, 30)
				tag.StudsOffset = Vector3.new(0, 2.6, 0)
				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 1
				label.Font = Enum.Font.FredokaOne
				label.TextScaled = true
				label.Text = "VIP CAPTAIN"
				label.TextColor3 = Color3.fromRGB(255, 205, 60)
				label.TextStrokeTransparency = 0.3
				label.Parent = tag
				tag.Parent = head
			end
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	RetentionService.OnPlayerLoaded(player)
	ReferralService.OnPlayerLoaded(player)
	player:SetAttribute("Loaded", true)
	PlayerState.Flush(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	DataService.Release(player)
end)
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Main")
end
