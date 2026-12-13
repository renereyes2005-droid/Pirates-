-- Step 9 of 12: ServerScriptService/Server/Services/ShopService (ModuleScript)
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
	local old = parent:FindFirstChild("ShopService")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "ShopService"
	s.Source = [===[
--!nonstrict
-- Robux shop: game passes and developer products.
-- Receipts are recorded in the player's save and only reported as granted
-- after the save succeeds, so a crash can't eat a purchase or grant it twice.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)
local PlayerState = require(script.Parent.PlayerState)

local ShopService = {}

local MAX_RECEIPTS = 100

local productById: { [number]: string } = {}
for key, product in Config.DevProducts do
	if product.Id ~= 0 then
		productById[product.Id] = key
	end
end

local passById: { [number]: string } = {}
for key, pass in Config.GamePasses do
	if pass.Id ~= 0 then
		passById[pass.Id] = key
	end
end

local function grantProduct(player: Player, key: string): boolean
	local profile = DataService.Get(player)
	if not profile then
		return false
	end
	local product = Config.DevProducts[key]
	if product.Seconds then
		local perSec = PlayerState.PassivePerSec(player, profile)
		local gold = math.max(product.MinGold, perSec * product.Seconds)
		PlayerState.AddGold(player, gold)
		PlayerState.Notify(player, "Thanks, Captain! +" .. Format.Short(gold) .. " gold", "reward")
	elseif product.BoostMinutes then
		PlayerState.AddBoost(player, product.BoostMinutes)
		PlayerState.Notify(player, "2x Gold active for " .. product.BoostMinutes .. " more minutes!", "reward")
	elseif product.GrowFraction then
		if profile.Tier >= Config.MaxTier then
			-- Max tier: give gold instead so the purchase is never wasted.
			PlayerState.AddGold(player, PlayerState.PassivePerSec(player, profile) * 3600)
			PlayerState.Notify(player, "Your ship is maxed, so you got 1 hour of gold instead!", "reward")
		else
			PlayerState.AddShipXP(player, Config.TierXP(profile.Tier) * product.GrowFraction)
			PlayerState.Notify(player, "Your ship drank the Grow Potion!", "reward")
		end
	else
		return false
	end
	return true
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService.Get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local receiptId = tostring(receipt.PurchaseId)
	if profile.Receipts[receiptId] then
		-- Already granted. Confirm only once it's safely saved.
		if DataService.Save(player) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = productById[receipt.ProductId]
	if not key then
		warn("[Shop] Unknown product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not grantProduct(player, key) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	profile.Receipts[receiptId] = true
	table.insert(profile.ReceiptOrder, receiptId)
	while #profile.ReceiptOrder > MAX_RECEIPTS do
		local old = table.remove(profile.ReceiptOrder, 1)
		if old then
			profile.Receipts[old] = nil
		end
	end
	if not DataService.Save(player) then
		-- Keep the marker in memory so Roblox's retry won't grant twice; the
		-- retry returns PurchaseGranted once the next save goes through.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function ShopService.Start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local key = passById[passId]
		if key then
			PlayerState.SetPass(player, key, true)
			PlayerState.Notify(player, "You got " .. Config.GamePasses[key].Name .. "! Thank you!", "reward")
			if key == "PetSlots" then
				PlayerState.Remotes.FX:FireClient(player, "PassBought", { Pass = key })
			end
			PlayerState.MarkDirty(player)
		end
	end)
end

return ShopService
]===]
	s.Parent = parent
	print("Created ServerScriptService/Server/Services/ShopService")
end
