-- Step 11 of 12: StarterPlayerScripts/Client/Main (LocalScript)
do
	local parent = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
	for _, folderName in { "Client" } do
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
	local s = Instance.new("LocalScript")
	s.Name = "Main"
	s.Source = [===[
--!nonstrict
-- Client: HUD, menus, shop, effects. All game logic is on the server; this
-- script only shows state and sends requests through the Action remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Format = require(ReplicatedStorage.Shared:WaitForChild("Format"))
local UI = require(script.Parent:WaitForChild("UI"))
local C = UI.Colors

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Action = Remotes:WaitForChild("Action") :: RemoteEvent
local StateRemote = Remotes:WaitForChild("State") :: RemoteEvent
local NotifyRemote = Remotes:WaitForChild("Notify") :: RemoteEvent
local FXRemote = Remotes:WaitForChild("FX") :: RemoteEvent

local state: any = nil

local function send(action: string, ...: any)
	Action:FireServer(action, ...)
end

----------------------------------------------------------------------
-- Root GUI
----------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PirateUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function scaleFor(frame: GuiObject)
	local s = Instance.new("UIScale")
	s.Parent = frame
	local cam = workspace.CurrentCamera
	local function update()
		local vp = cam.ViewportSize
		s.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
	end
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
end

----------------------------------------------------------------------
-- HUD: currencies, ship tier + XP bar, boost timer
----------------------------------------------------------------------
local hud = UI.Frame(gui, {
	Size = UDim2.fromOffset(320, 170),
	Position = UDim2.fromOffset(12, 12),
	BackgroundTransparency = 1,
})
scaleFor(hud)
UI.List(hud, 6)

local function pill(color: Color3, order: number): TextLabel
	local f = UI.Frame(hud, { Size = UDim2.fromOffset(240, 38), BackgroundColor3 = C.Bg, LayoutOrder = order })
	UI.Round(f, 19)
	UI.Stroke(f, 2, color)
	return UI.Label(f, "", { TextColor3 = color, Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), TextXAlignment = Enum.TextXAlignment.Left })
end
local goldLabel = pill(C.Gold, 1)
local gemLabel = pill(C.Gem, 2)

local shipBox = UI.Frame(hud, { Size = UDim2.fromOffset(310, 56), BackgroundColor3 = C.Bg, LayoutOrder = 3 })
UI.Round(shipBox, 10)
UI.Stroke(shipBox, 2)
local shipName = UI.Label(shipBox, "", { Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 3), TextXAlignment = Enum.TextXAlignment.Left })
local barBack = UI.Frame(shipBox, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 31), BackgroundColor3 = Color3.fromRGB(20, 25, 40) })
UI.Round(barBack, 9)
local barFill = UI.Frame(barBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Green })
UI.Round(barFill, 9)
local barText = UI.Label(barBack, "", { Size = UDim2.fromScale(1, 1), ZIndex = 2 })

local boostLabel = pill(C.Green, 4)
boostLabel.Parent.Visible = false

----------------------------------------------------------------------
-- Feed buttons (bottom center)
----------------------------------------------------------------------
local feedBar = UI.Frame(gui, {
	Size = UDim2.fromOffset(440, 76),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	BackgroundTransparency = 1,
})
scaleFor(feedBar)
UI.List(feedBar, 10, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
local feedAll = UI.Button(feedBar, "FEED SHIP", C.Green, function()
	send("Feed", 1)
end, { Size = UDim2.fromOffset(240, 70) })
local autoFeedOn = false
local autoFeedBtn: TextButton
autoFeedBtn = UI.Button(feedBar, "Auto Feed: OFF", C.Disabled, function()
	autoFeedOn = not autoFeedOn
	send("ToggleAutoFeed", autoFeedOn)
	autoFeedBtn.Text = if autoFeedOn then "Auto Feed: ON" else "Auto Feed: OFF"
	autoFeedBtn.BackgroundColor3 = if autoFeedOn then C.Blue else C.Disabled
end, { Size = UDim2.fromOffset(160, 56) })

----------------------------------------------------------------------
-- Toasts
----------------------------------------------------------------------
local toastHolder = UI.Frame(gui, {
	Size = UDim2.fromOffset(460, 300),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	BackgroundTransparency = 1,
})
scaleFor(toastHolder)
UI.List(toastHolder, 6).HorizontalAlignment = Enum.HorizontalAlignment.Center

local KIND_COLOR = {
	error = C.Red,
	reward = C.Green,
	skin = C.Purple,
	island = C.Blue,
	rebirth = C.Gold,
	info = C.Panel,
}

local function toast(text: string, kind: string?)
	local f = UI.Frame(toastHolder, {
		Size = UDim2.fromOffset(440, 40),
		BackgroundColor3 = KIND_COLOR[kind or "info"] or C.Panel,
	})
	UI.Round(f, 10)
	UI.Stroke(f, 2)
	UI.Label(f, text, { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4) })
	task.delay(3.5, function()
		TweenService:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.wait(0.3)
		f:Destroy()
	end)
end
NotifyRemote.OnClientEvent:Connect(toast)

----------------------------------------------------------------------
-- Modal panel
----------------------------------------------------------------------
local panel = UI.Frame(gui, {
	Size = UDim2.fromOffset(560, 440),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = C.Bg,
	Visible = false,
	ZIndex = 5,
})
scaleFor(panel)
UI.Round(panel, 14)
UI.Stroke(panel, 3)
local panelTitle = UI.Label(panel, "", { Size = UDim2.new(1, -80, 0, 44), Position = UDim2.fromOffset(16, 8), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Gold })
local panelSubtitle = UI.Label(panel, "", { Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 50), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Muted })
local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -24, 1, -92)
scroll.Position = UDim2.fromOffset(12, 80)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 8
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.new()
scroll.Parent = panel
UI.List(scroll, 6)

local openPanel: string? = nil
local lastSig = ""
local panelArg: any = nil

UI.Button(panel, "X", C.Red, function()
	panel.Visible = false
	openPanel = nil
end, { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -56, 0, 10) })

-- A standard row: title, description, and up to one button on the right.
local function row(title: string, desc: string, buttonText: string?, buttonColor: Color3?, onClick: (() -> ())?, titleColor: Color3?, cost: { any }?)
	local r = UI.Frame(scroll, { Size = UDim2.new(1, -12, 0, 62), BackgroundColor3 = C.Row })
	UI.Round(r, 10)
	UI.Label(r, title, { Size = UDim2.new(1, -170, 0, 28), Position = UDim2.fromOffset(10, 4), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = titleColor or C.Text })
	UI.Label(r, desc, { Size = UDim2.new(1, -170, 0, 22), Position = UDim2.fromOffset(10, 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Muted })
	if buttonText then
		local b = UI.Button(r, buttonText, buttonColor or C.Green, onClick or function() end, {
			Size = UDim2.fromOffset(150, 46),
			Position = UDim2.new(1, -158, 0, 8),
		})
		if cost then
			-- Recolored live (green = affordable) without rebuilding the panel.
			b:SetAttribute("Cost", cost[1])
			b:SetAttribute("Currency", cost[2])
		end
	end
	return r
end

local function refreshAfford()
	if not state then
		return
	end
	for _, d in scroll:GetDescendants() do
		if d:IsA("TextButton") and d:GetAttribute("Cost") then
			local have = if d:GetAttribute("Currency") == "Gems" then state.Gems else state.Gold
			d.BackgroundColor3 = if have >= (d:GetAttribute("Cost") :: number) then C.Green else C.Disabled
		end
	end
end

local renderers: { [string]: (any) -> (string, string) } = {}

local function render(force: boolean?)
	if not openPanel or not state then
		return
	end
	local renderer = renderers[openPanel]
	-- Only rebuild when the data shown changed, so buttons don't flicker.
	local sig = openPanel .. HttpService:JSONEncode({ state.Tier, state.Shovel or 1, state.EquipSlots or 0, state.Upgrades, state.Mods, state.Skin, state.OwnedSkins, state.Pets, state.Equipped, state.Quests, state.Daily and state.Daily.CanClaim, state.Playtime and state.Playtime.Claimed, math.floor((state.Playtime and state.Playtime.Played or 0) / 5), state.Passes, state.GemItemBuys, panelArg or 0, state.HighestIsland, state.Island, state.Rebirths, if openPanel == "Shop" then math.floor(state.PassivePerSec) else 0 })
	if sig == lastSig and not force then
		refreshAfford()
		return
	end
	lastSig = sig
	UI.Clear(scroll)
	local title, subtitle = renderer(state)
	panelTitle.Text = title
	panelSubtitle.Text = subtitle
	refreshAfford()
end

local function open(name: string, arg: any?)
	openPanel = name
	panelArg = arg
	panel.Visible = true
	scroll.CanvasPosition = Vector2.zero
	render(true)
end

----------------------------------------------------------------------
-- Panels
----------------------------------------------------------------------
renderers.Shovels = function(s)
	local current = Config.Shovels[s.Shovel] or Config.Shovels[1]
	row("Your shovel: " .. current.Name, "x" .. current.Power .. " treasure, " .. string.format("%.2f", s.DigCooldown) .. "s per dig", nil, nil, nil, current.Color)
	local nextShovel = Config.Shovels[(s.Shovel or 1) + 1]
	if nextShovel then
		row("Next: " .. nextShovel.Name, "x" .. nextShovel.Power .. " treasure and faster swings", Format.Short(nextShovel.Cost) .. " gold", C.Green, function()
			send("BuyShovel")
		end, nextShovel.Color, { nextShovel.Cost, "Gold" })
		local after = Config.Shovels[(s.Shovel or 1) + 2]
		if after then
			row("Coming up: " .. after.Name, "x" .. after.Power .. " treasure  (" .. Format.Short(after.Cost) .. " gold)", nil, nil, nil, C.Muted)
		end
	else
		row("Best shovel owned!", "You have the Celestial Shovel", nil, nil, nil, C.Gold)
	end
	for key, u in Config.Upgrades do
		local level = s.Upgrades[key] or 0
		if level >= u.Max then
			row(u.Display .. "  (MAX)", u.Desc, nil)
		else
			local cost = Config.UpgradeCost(key, level)
			row(u.Display .. "  Lv " .. level .. "/" .. u.Max, u.Desc, Format.Short(cost) .. " gold", C.Green, function()
				send("BuyUpgrade", key)
			end, nil, { cost, "Gold" })
		end
	end
	return "Shovels", "Equip your shovel (press 1), then click near a red X to dig."
end

renderers.Mods = function(s)
	for _, mod in Config.Mods do
		local level = s.Mods[mod.Id] or 0
		if level >= mod.Max then
			row(mod.Display .. "  (MAX)", mod.Desc, nil)
		else
			local cost = Config.ModCost(mod, level)
			local desc = mod.Desc .. (if mod.KeepOnRebirth then "  (kept on rebirth)" else "")
			row(mod.Display .. "  Lv " .. level .. "/" .. mod.Max, desc, Format.Short(cost) .. " gold", C.Green, function()
				send("BuyMod", mod.Id)
			end, nil, { cost, "Gold" })
		end
	end
	return "Ship Mods", "Permanent ship upgrades. Stack them up!"
end

renderers.Skins = function(s)
	for _, skin in Config.Skins do
		local owned = s.OwnedSkins[skin.Id] or skin.Unlock.Type == "Free"
			or (skin.Unlock.Type == "Tier" and s.Tier >= skin.Unlock.Value)
			or (skin.Unlock.Type == "Pass" and s.Passes[skin.Unlock.Value])
		local how = ""
		if skin.Unlock.Type == "Tier" then
			how = "Reach ship tier " .. skin.Unlock.Value
		elseif skin.Unlock.Type == "Gems" then
			how = skin.Unlock.Value .. " gems"
		elseif skin.Unlock.Type == "Pass" then
			how = "Legendary Skin Pack"
		else
			how = "Free"
		end
		if s.Skin == skin.Id then
			row(skin.Name, "Equipped", "EQUIPPED", C.Disabled, nil, skin.Hull)
		elseif owned then
			row(skin.Name, how, "Equip", C.Blue, function()
				send("EquipSkin", skin.Id)
			end, skin.Hull)
		elseif skin.Unlock.Type == "Gems" then
			row(skin.Name, how, skin.Unlock.Value .. " gems", C.Green, function()
				send("BuySkin", skin.Id)
			end, skin.Hull, { skin.Unlock.Value, "Gems" })
		elseif skin.Unlock.Type == "Pass" then
			local pass = Config.GamePasses[skin.Unlock.Value]
			row(skin.Name, how, if pass.Id ~= 0 then "R$ " .. pass.Price else "Soon", C.Purple, function()
				if pass.Id ~= 0 then
					MarketplaceService:PromptGamePassPurchase(player, pass.Id)
				end
			end, skin.Hull)
		else
			row(skin.Name, how, "Locked", C.Disabled, nil, skin.Hull)
		end
	end
	return "Ship Skins", "Make your ship stand out in the harbor."
end

renderers.Pets = function(s)
	row("Equipped " .. #s.Equipped .. "/" .. s.EquipSlots, "Pet boost: x" .. string.format("%.2f", s.PetMultiplier), "Equip Best", C.Blue, function()
		send("EquipBest")
	end)
	local sorted = table.clone(s.Pets)
	table.sort(sorted, function(a, b)
		return Config.Pets[a.Pet].Mult > Config.Pets[b.Pet].Mult
	end)
	for _, pet in sorted do
		local def = Config.Pets[pet.Pet]
		local equipped = table.find(s.Equipped, pet.Uid) ~= nil
		local full = #s.Equipped >= s.EquipSlots
		local r = row(pet.Pet, def.Rarity .. "  x" .. def.Mult, if equipped then "Unequip" elseif full then "Swap In" else "Equip", if equipped then C.Red else C.Green, function()
			send(if equipped then "UnequipPet" else "EquipPet", pet.Uid)
		end, Config.RarityColors[def.Rarity])
		if not equipped then
			UI.Button(r, "Delete", C.Red, function()
				send("DeletePet", pet.Uid)
			end, { Size = UDim2.fromOffset(70, 30), Position = UDim2.new(1, -236, 0, 16) })
		end
	end
	return "Pets (" .. #s.Pets .. "/" .. Config.MaxPetInventory .. ")", "Pets boost all treasure and ship gold. Swap In replaces your weakest pet."
end

renderers.Egg = function(s)
	local egg = Config.Eggs[panelArg]
	if not egg then
		return "Egg", ""
	end
	local cost = Config.EggCost(egg)
	row("Hatch 1 egg", "Costs " .. Format.Short(cost) .. " gold", "Hatch", C.Green, function()
		send("HatchEgg", panelArg)
	end, nil, { cost, "Gold" })
	for _, entry in egg.Odds do
		local def = Config.Pets[entry[1]]
		row(entry[1], def.Rarity .. "  x" .. def.Mult .. " boost", tostring(entry[2]) .. "%", C.Panel, nil, Config.RarityColors[def.Rarity])
	end
	return egg.Name, "Chances are shown for every pet. Eggs cost gold only."
end

renderers.Map = function(s)
	for i, island in Config.Islands do
		local unlocked = s.HighestIsland >= i
		local desc = "Treasure x" .. Format.Short(Config.DigValue(i))
		if s.Island == i then
			row(island.Name, desc, "You're here", C.Disabled, nil, C.Gold)
		elseif unlocked then
			row(island.Name, desc, "Sail", C.Blue, function()
				send("Sail", i)
				panel.Visible = false
				openPanel = nil
			end)
		else
			row(island.Name, "Needs ship tier " .. island.Tier, "Locked", C.Disabled, nil, C.Muted)
		end
	end
	return "Sea Map", "Grow your ship to reach richer islands."
end

renderers.Quests = function(s)
	for i, q in s.Quests or {} do
		local done = q.Progress >= q.Goal
		local progress = Format.Short(q.Progress) .. " / " .. Format.Short(q.Goal) .. "   Reward: " .. q.Gems .. " gems"
		if q.Claimed then
			row(q.Text, progress, "Claimed", C.Disabled)
		else
			row(q.Text, progress, if done then "Claim" else "In progress", if done then C.Green else C.Disabled, function()
				send("ClaimQuest", i)
			end)
		end
	end
	return "Daily Quests", "New quests every day (UTC)."
end

renderers.Daily = function(s)
	local d = s.Daily
	for i, reward in Config.DailyRewards do
		local parts = {}
		if reward.Gems then
			table.insert(parts, reward.Gems .. " gems")
		end
		if reward.GoldMinutes then
			table.insert(parts, reward.GoldMinutes .. " min of gold")
		end
		if reward.BoostMinutes then
			table.insert(parts, reward.BoostMinutes .. " min 2x Gold")
		end
		local text = table.concat(parts, " + ")
		if i == d.Day and d.CanClaim then
			row("Day " .. i, text, "Claim!", C.Green, function()
				send("ClaimDaily")
			end, C.Gold)
		elseif i < d.Day then
			row("Day " .. i, text, "Collected", C.Disabled)
		else
			row("Day " .. i, text, nil)
		end
	end
	local sub = if d.CanClaim then "Your reward is ready!" else "Next reward in " .. Format.Time(d.Wait)
	return "Daily Login Streak", sub .. "  (miss 2 days and it resets)"
end

renderers.Gifts = function(s)
	local played = s.Playtime.Played
	for i, gift in Config.PlaytimeGifts do
		local parts = {}
		if gift.Gems then
			table.insert(parts, gift.Gems .. " gems")
		end
		if gift.GoldMinutes then
			table.insert(parts, gift.GoldMinutes .. " min of gold")
		end
		if gift.BoostMinutes then
			table.insert(parts, gift.BoostMinutes .. " min 2x Gold")
		end
		local ready = played >= gift.Minutes * 60
		if s.Playtime.Claimed[i] then
			row("Gift " .. i, table.concat(parts, " + "), "Opened", C.Disabled)
		elseif ready then
			row("Gift " .. i, table.concat(parts, " + "), "Open!", C.Green, function()
				send("ClaimPlaytime", i)
			end, C.Gold)
		else
			row("Gift " .. i, table.concat(parts, " + "), Format.Time(gift.Minutes * 60 - played), C.Disabled)
		end
	end
	return "Free Gifts", "Keep playing to open more gifts!"
end

renderers.Shop = function(s)
	row("GEM SHOP", "Gems come from quests, daily rewards and digging", nil, nil, nil, C.Gem)
	for _, item in Config.GemShop do
		local bought = s.GemItemBuys and s.GemItemBuys[item.Id] or 0
		if item.MaxBuys and bought >= item.MaxBuys then
			row(item.Name, "Owned " .. bought .. "/" .. item.MaxBuys, "MAX", C.Disabled)
		else
			row(item.Name, item.Cost .. " gems", item.Cost .. " gems", C.Green, function()
				send("BuyGemItem", item.Id)
			end, nil, { item.Cost, "Gems" })
		end
	end
	row("GAME PASSES", "Permanent perks", nil, nil, nil, C.Gold)
	for key, pass in Config.GamePasses do
		if s.Passes[key] then
			if key == "AutoDig" then
				local on = player:GetAttribute("AutoDigClient") ~= false
				row(pass.Name, "Owned. Stand near treasure and it digs itself.", if on then "Turn Off" else "Turn On", if on then C.Red else C.Green, function()
					player:SetAttribute("AutoDigClient", not on)
					send("ToggleAutoDig", not on)
					render(true)
				end)
			else
				row(pass.Name, pass.Desc, "OWNED", C.Disabled)
			end
		else
			row(pass.Name, pass.Desc, if pass.Id ~= 0 then "R$ " .. pass.Price else "Soon", C.Purple, function()
				if pass.Id ~= 0 then
					MarketplaceService:PromptGamePassPurchase(player, pass.Id)
				end
			end)
		end
	end
	row("TREASURE", "One-time boosts", nil, nil, nil, C.Gold)
	for _, key in { "GoldSmall", "GoldMedium", "GoldLarge", "Boost15", "GrowPotion" } do
		local p = Config.DevProducts[key]
		local desc = p.Desc
		if p.Seconds then
			desc = "+" .. Format.Short(math.max(p.MinGold, s.PassivePerSec * p.Seconds)) .. " gold right now"
		elseif p.BoostMinutes then
			desc = "Double all gold for " .. p.BoostMinutes .. " minutes"
		end
		row(p.Name, desc or "", if p.Id ~= 0 then "R$ " .. p.Price else "Soon", C.Purple, function()
			if p.Id ~= 0 then
				MarketplaceService:PromptProductPurchase(player, p.Id)
			end
		end)
	end
	return "Shop", "Everything here is optional. Thanks for supporting the game!"
end

renderers.Rebirth = function(s)
	local can = s.Tier >= Config.RebirthTier
	row("Rebirths: " .. s.Rebirths, "Current bonus: +" .. math.floor(s.Rebirths * Config.RebirthBonus * 100) .. "% gold", nil)
	row("Next rebirth", "+" .. math.floor((s.Rebirths + 1) * Config.RebirthBonus * 100) .. "% gold forever", if can then "REBIRTH" else "Tier " .. Config.RebirthTier, if can then C.Gold else C.Disabled, function()
		if can then
			send("Rebirth")
		end
	end)
	row("You keep", "Pets, gems, skins, Iron Hull and Crow's Nest mods", nil)
	row("You reset", "Gold, ship tier, shovel upgrades and other mods", nil)
	return "Rebirth", "Restart your ship for a permanent gold bonus."
end

renderers.Invite = function(s)
	local R = Config.Referral
	row("Invite friends", "You get " .. R.ReferrerJoinGems .. " gems when a new friend joins", "Invite", C.Green, function()
		local ok, canSend = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and canSend then
			local options = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = "Grow your pirate ship with me!"
			pcall(SocialService.PromptGameInvite, SocialService, player, options)
		else
			toast("Invites aren't available on this account.", "error")
		end
	end)
	row("They come back tomorrow", "+" .. R.ReferrerReturnGems .. " more gems for you", nil)
	row("Your friend gets", R.InviteeJoinGems .. " gems as a welcome gift", nil)
	row("Play together", "+10% gold per friend in your server (max +50%). Now: +" .. math.floor((s.FriendBoost or 0) * 100) .. "%", nil)
	row("Friends rewarded", (s.Referral and s.Referral.Rewarded or 0) .. " / " .. (s.Referral and s.Referral.Max or 0), nil)
	return "Invite Friends", "Sail together, earn together."
end

----------------------------------------------------------------------
-- Left menu
----------------------------------------------------------------------
local menu = UI.Frame(gui, {
	Size = UDim2.fromOffset(130, 520),
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 70),
	BackgroundTransparency = 1,
})
scaleFor(menu)
UI.List(menu, 5)
local menuButtons: { [string]: TextButton } = {}
for _, entry in {
	{ "Shop", C.Purple },
	{ "Shovels", C.Blue },
	{ "Mods", C.Blue },
	{ "Pets", C.Green },
	{ "Map", C.Blue },
	{ "Skins", C.Purple },
	{ "Quests", C.Gold },
	{ "Daily", C.Gold },
	{ "Gifts", C.Gold },
	{ "Invite", C.Green },
	{ "Rebirth", C.Red },
} do
	local name, color = entry[1], entry[2]
	menuButtons[name] = UI.Button(menu, name, color, function()
		if openPanel == name then
			panel.Visible = false
			openPanel = nil
		else
			open(name)
		end
	end, { Size = UDim2.fromOffset(124, 40) })
end

-- Small red dot on menu buttons with something to claim.
local function badge(name: string, on: boolean)
	local b = menuButtons[name]
	local dot = b:FindFirstChild("Dot") :: Frame?
	if on and not dot then
		local d = UI.Frame(b, { Name = "Dot", Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -8, 0, -6), BackgroundColor3 = C.Red })
		UI.Round(d, 7)
	elseif not on and dot then
		dot:Destroy()
	end
end

----------------------------------------------------------------------
-- State updates
----------------------------------------------------------------------
local lastCooldown = -1
local targetGold, shownGold, passiveText = 0, 0, ""
local lastTierSeen = 0
local function updateHud(s)
	targetGold = s.Gold
	passiveText = "   (+" .. Format.Short(s.PassivePerSec) .. "/s)"
	gemLabel.Text = "Gems: " .. Format.Short(s.Gems)
	shipName.Text = string.format("Tier %d: %s", s.Tier, Config.TierName(s.Tier))
	if s.Tier >= Config.MaxTier then
		barFill.Size = UDim2.fromScale(1, 1)
		barText.Text = "FULLY GROWN"
	else
		local need = Config.TierXP(s.Tier)
		local goal = UDim2.fromScale(math.clamp(s.ShipXP / need, 0, 1), 1)
		if s.Tier ~= lastTierSeen then
			barFill.Size = UDim2.fromScale(0, 1)
		end
		TweenService:Create(barFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = goal }):Play()
		barText.Text = Format.Short(s.ShipXP) .. " / " .. Format.Short(need)
	end
	boostLabel.Parent.Visible = s.BoostRemaining > 0
	boostLabel.Text = "2x GOLD  " .. Format.Time(s.BoostRemaining)

	badge("Daily", s.Daily and s.Daily.CanClaim)
	local questReady = false
	for _, q in s.Quests or {} do
		if not q.Claimed and q.Progress >= q.Goal then
			questReady = true
		end
	end
	badge("Quests", questReady)
	local giftReady = false
	for i, gift in Config.PlaytimeGifts do
		if not s.Playtime.Claimed[i] and s.Playtime.Played >= gift.Minutes * 60 then
			giftReady = true
		end
	end
	badge("Gifts", giftReady)
	badge("Rebirth", s.Tier >= Config.RebirthTier)

	-- Match dig prompt hold time to shovel speed (local only).
	if s.DigCooldown ~= lastCooldown then
		lastCooldown = s.DigCooldown
		local world = workspace:FindFirstChild("World")
		if world then
			for _, prompt in world:GetDescendants() do
				if prompt:IsA("ProximityPrompt") and prompt.ActionText == "Dig" then
					prompt.HoldDuration = 0
				end
			end
		end
	end
end

StateRemote.OnClientEvent:Connect(function(s)
	state = s
	updateHud(s)
	lastTierSeen = s.Tier
	render(false)
end)

----------------------------------------------------------------------
-- Effects
----------------------------------------------------------------------
local function floatText(worldPos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(worldPos + Vector3.new(0, 3, 0))
	anchor.Parent = workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 50)
	bb.AlwaysOnTop = true
	bb.Parent = anchor
	local l = UI.Label(bb, text, { TextColor3 = color })
	TweenService:Create(anchor, TweenInfo.new(1.2), { CFrame = anchor.CFrame + Vector3.new(0, 7, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(1.2), { TextTransparency = 1 }):Play()
	task.delay(1.3, function()
		anchor:Destroy()
	end)
end

local function banner(text: string, color: Color3, seconds: number?)
	local f = UI.Frame(gui, {
		Size = UDim2.fromOffset(600, 90),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		BackgroundColor3 = color,
		ZIndex = 10,
	})
	scaleFor(f)
	UI.Round(f, 16)
	UI.Stroke(f, 3)
	UI.Label(f, text, { Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 6), ZIndex = 11 })
	local scale = f:FindFirstChildOfClass("UIScale") :: UIScale
	local base = scale.Scale
	scale.Scale = base * 0.3
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = base }):Play()
	task.delay(seconds or 2.5, function()
		f:Destroy()
	end)
end

local function sound(id: string, volume: number?)
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.Parent = gui
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

-- Paste uploaded sound asset ids here (e.g. "rbxassetid://123").
local SFX = {
	Dig = "",
	Chest = "",
	TierUp = "",
	Hatch = "",
}

----------------------------------------------------------------------
-- Juice: counting gold, coin bursts, screen shake, combo meter, confetti
----------------------------------------------------------------------
local RunService = game:GetService("RunService")

RunService.RenderStepped:Connect(function(dt)
	if shownGold ~= targetGold then
		local diff = targetGold - shownGold
		if math.abs(diff) < 1 or targetGold < shownGold then
			shownGold = targetGold
		else
			shownGold += diff * math.clamp(dt * 10, 0, 1)
		end
	end
	goldLabel.Text = "Gold: " .. Format.Short(shownGold) .. passiveText
end)

local function pulse(gui: GuiObject, amount: number?)
	local sc = gui:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = gui
	sc.Scale = 1 + (amount or 0.15)
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function shake(strength: number, duration: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < duration do
			local k = 1 - (os.clock() - t0) / duration
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * strength * k, (math.random() - 0.5) * strength * k, 0)
			RunService.RenderStepped:Wait()
		end
		hum.CameraOffset = Vector3.zero
	end)
end

-- Coins pop out of the sand and fly into the player.
local function coinBurst(from: Vector3, count: number, color: Color3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	for i = 1, count do
		local coin = Instance.new("Part")
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.25, 1.1, 1.1)
		coin.Color = color
		coin.Material = Enum.Material.Neon
		coin.Anchored = true
		coin.CanCollide = false
		coin.CanQuery = false
		coin.CanTouch = false
		coin.CFrame = CFrame.new(from + Vector3.new(0, 1, 0))
		coin.Parent = workspace
		local up = from + Vector3.new((math.random() - 0.5) * 8, 5 + math.random() * 4, (math.random() - 0.5) * 8)
		local t1 = TweenService:Create(coin, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(up) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
		})
		t1:Play()
		task.delay(0.3 + i * 0.02, function()
			local target = if root then root.Position else up + Vector3.new(0, 3, 0)
			local t2 = TweenService:Create(coin, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(target),
				Size = Vector3.new(0.1, 0.4, 0.4),
			})
			t2:Play()
			t2.Completed:Wait()
			coin:Destroy()
		end)
	end
end

-- Combo meter just above the feed buttons.
local comboLabel = UI.Label(gui, "", {
	Size = UDim2.fromOffset(420, 54),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -100),
	TextColor3 = C.Gold,
	Visible = false,
})
local comboScale = Instance.new("UIScale")
comboScale.Parent = comboLabel
local comboToken = 0
local function showCombo(count: number, mult: number)
	if count < 2 then
		comboLabel.Visible = false
		return
	end
	comboToken += 1
	local my = comboToken
	comboLabel.Visible = true
	comboLabel.Text = string.format("COMBO x%d   +%d%%", count, math.floor((mult - 1) * 100 + 0.5))
	comboLabel.TextColor3 = Color3.fromHSV(math.clamp(0.14 - count * 0.005, 0, 0.14), 0.9, 1)
	comboScale.Scale = 1.35 + math.min(count, 30) * 0.01
	TweenService:Create(comboScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(Config.ComboWindow, function()
		if my == comboToken then
			comboLabel.Visible = false
		end
	end)
end

local function confetti(n: number)
	for _ = 1, n do
		local f = UI.Frame(gui, {
			Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 20)),
			Position = UDim2.new(math.random(), 0, 0, -20),
			BackgroundColor3 = Color3.fromHSV(math.random(), 0.8, 1),
			Rotation = math.random(0, 360),
			ZIndex = 20,
		})
		local tw = TweenService:Create(f, TweenInfo.new(1.2 + math.random() * 1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(f.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0),
			Rotation = f.Rotation + math.random(-360, 360),
		})
		tw:Play()
		tw.Completed:Connect(function()
			f:Destroy()
		end)
	end
end

-- Big egg wobbles before the reveal.
local function eggReveal(color: Color3, text: string, rare: boolean)
	local egg = UI.Frame(gui, {
		Size = UDim2.fromOffset(140, 180),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		BackgroundColor3 = Color3.fromRGB(250, 240, 220),
		ZIndex = 15,
	})
	UI.Round(egg, 70)
	UI.Stroke(egg, 4)
	for i = 1, 6 do
		TweenService:Create(egg, TweenInfo.new(0.08), { Rotation = if i % 2 == 0 then -15 else 15 }):Play()
		task.wait(0.09 + i * 0.015)
	end
	egg:Destroy()
	confetti(if rare then 80 else 25)
	if rare then
		shake(1.2, 0.5)
	end
	banner(text, color, 2.5)
end

FXRemote.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "Dig" then
		local label = "+" .. Format.Short(data.Gold) .. " gold"
		local color = C.Gold
		if data.Crit then
			label = "CRIT! " .. label
			color = Color3.fromRGB(255, 80, 60)
		end
		floatText(data.Position, label, color)
		coinBurst(data.Position, if data.Chest then 22 elseif data.Crit then 10 else 5, C.Gold)
		if data.Gems > 0 then
			coinBurst(data.Position, data.Gems * 2, C.Gem)
		end
		pulse(goldLabel.Parent :: GuiObject, if data.Chest then 0.35 else 0.12)
		showCombo(data.Combo or 1, data.ComboMult or 1)
		if data.Chest then
			shake(1.5, 0.4)
			confetti(40)
		elseif data.Crit then
			shake(0.5, 0.15)
		end
		if data.Gems > 0 then
			task.delay(0.25, function()
				floatText(data.Position + Vector3.new(2, 0, 0), "+" .. data.Gems .. " gems", C.Gem)
			end)
		end
		if data.Chest then
			banner("TREASURE CHEST!  x10", C.Gold, 1.5)
			sound(SFX.Chest)
		else
			sound(SFX.Dig, 0.4)
		end
	elseif kind == "TierUp" then
		banner("SHIP GREW!  Tier " .. data.Tier .. ": " .. data.Name, C.Green)
		confetti(if data.Tier % 10 == 1 then 120 else 50)
		shake(if data.Tier % 10 == 1 then 1.6 else 0.7, 0.45)
		pulse(shipBox, 0.25)
		sound(SFX.TierUp)
	elseif kind == "Hatch" then
		local def = Config.Pets[data.Pet]
		local rare = def.Rarity ~= "Common" and def.Rarity ~= "Uncommon"
		task.spawn(eggReveal, Config.RarityColors[def.Rarity], "You hatched a " .. def.Rarity .. " " .. data.Pet .. "!", rare)
		sound(SFX.Hatch)
	elseif kind == "OpenEgg" then
		open("Egg", data.Egg)
	elseif kind == "OpenDaily" then
		task.delay(2, function()
			open("Daily")
		end)
	elseif kind == "Offline" then
		local note = if data.Rate < 1 then "  (VIP earns 2x offline)" else ""
		banner("Welcome back! Your ship earned " .. Format.Short(data.Gold) .. " gold while you were away" .. note, C.Blue, 5)
	elseif kind == "Sail" then
		banner("Sailing to " .. data.Island .. "...", C.Blue, 1.5)
	elseif kind == "Rebirth" then
		banner("REBIRTH " .. data.Rebirths .. "!", C.Gold, 3)
		confetti(150)
		shake(2, 0.6)
	elseif kind == "Feed" then
		pulse(shipBox, 0.08)
		if data.Quiet then
			return
		end
		pulse(feedAll, 0.12)
		feedAll.Text = "FED " .. Format.Short(data.Amount) .. "!"
		task.delay(0.8, function()
			feedAll.Text = "FEED SHIP"
		end)
	end
end)

-- Pop-up hint for new players
task.delay(4, function()
	if state and state.Tier == 1 and state.Stats.Digs < 3 then
		toast("Press 1 to equip your shovel, then click a red X on the sand to dig!", "island")
		task.wait(4)
		toast("Then press FEED SHIP to grow your ship!", "island")
	end
end)

-- Hide prompts for treasure you can't dig yet (locked islands).
ProximityPromptService.PromptShown:Connect(function(prompt)
	if state and prompt.ActionText == "Dig" and prompt.Parent then
		local island = prompt.Parent:GetAttribute("Island")
		if island and island > state.HighestIsland then
			prompt.ObjectText = "Locked island"
		end
	end
end)
]===]
	s.Parent = parent
	print("Created StarterPlayerScripts/Client/Main")
end
