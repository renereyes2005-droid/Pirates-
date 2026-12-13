-- Grow a Pirate Ship: full install. Paste into View > Command Bar and press Enter.
workspace.StreamingEnabled = false
-- Step 1 of 12: ReplicatedStorage/Shared/Config (ModuleScript)
do
	local parent = game:GetService("ReplicatedStorage")
	for _, folderName in { "Shared" } do
		local f = parent:FindFirstChild(folderName)
		if not f then
			f = Instance.new("Folder")
			f.Name = folderName
			f.Parent = parent
		end
		parent = f
	end
	local old = parent:FindFirstChild("Config")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "Config"
	s.Source = [===[
--!nonstrict
-- Grow a Pirate Ship: every tunable number lives here so you can balance
-- the game without touching gameplay code.

local Config = {}

Config.DataStoreName = "GrowAPirateShip_v1"
Config.AutosaveSeconds = 60

----------------------------------------------------------------------
-- SHIP GROWTH ("Grow a" loop): 100 tiers.
-- Feed gold to your ship; XP fills the bar and the ship grows one tier.
-- 10 ship classes x 10 marks (Mk I..X) = 100 tiers. Every tier earns more
-- passive gold and looks bigger; every new class adds masts and decks.
----------------------------------------------------------------------
Config.MaxTier = 100

Config.ShipClasses = {
	"Driftwood Raft",
	"Rowboat",
	"Sloop",
	"Brigantine",
	"Galleon",
	"Man-o'-War",
	"Ghost Ship",
	"Kraken Galleon",
	"Storm Dreadnought",
	"Celestial Ark",
}

local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }

-- Tier 1..100 -> class index 1..10 and mark 1..10
function Config.TierClass(tier: number): (number, number)
	local classIndex = (tier - 1) // 10 + 1
	local mark = (tier - 1) % 10 + 1
	return classIndex, mark
end

function Config.TierName(tier: number): string
	local c, m = Config.TierClass(tier)
	return string.format("%s %s", Config.ShipClasses[c], ROMAN[m])
end

-- XP needed to grow from `tier` to `tier + 1`.
function Config.TierXP(tier: number): number
	return math.floor(50 * 1.23 ^ (tier - 1))
end

-- Passive gold per second at a tier (before multipliers).
function Config.TierGoldPerSec(tier: number): number
	return math.floor(1.2 ^ (tier - 1) * 10) / 10
end

-- Visual size multiplier for the ship model.
function Config.TierScale(tier: number): number
	return 1 + (tier - 1) * 0.055
end

----------------------------------------------------------------------
-- ISLANDS ("Dig" loop). Islands sit along +X. Grow your ship to sail on.
----------------------------------------------------------------------
Config.IslandSpacing = 700
Config.Islands = {
	{ Name = "Starter Cove", Tier = 1, Sand = Color3.fromRGB(236, 214, 160) },
	{ Name = "Shark Reef", Tier = 8, Sand = Color3.fromRGB(230, 200, 150) },
	{ Name = "Skull Isle", Tier = 16, Sand = Color3.fromRGB(200, 190, 170) },
	{ Name = "Volcano Key", Tier = 25, Sand = Color3.fromRGB(90, 70, 70) },
	{ Name = "Frost Fjord", Tier = 35, Sand = Color3.fromRGB(225, 240, 255) },
	{ Name = "Sunken City", Tier = 46, Sand = Color3.fromRGB(120, 200, 190) },
	{ Name = "Ghostlight Bay", Tier = 58, Sand = Color3.fromRGB(150, 160, 175) },
	{ Name = "Kraken's Maw", Tier = 70, Sand = Color3.fromRGB(90, 60, 110) },
	{ Name = "Thunderhead Atoll", Tier = 83, Sand = Color3.fromRGB(70, 80, 110) },
	{ Name = "Sky Harbor", Tier = 95, Sand = Color3.fromRGB(250, 245, 220) },
}

-- Base treasure per dig on an island.
function Config.DigValue(islandIndex: number): number
	local tier = Config.Islands[islandIndex].Tier
	return math.floor(8 * 1.2 ^ (tier - 1))
end

Config.DigSpotsPerIsland = 24
Config.DigSpotRespawn = 1.5 -- seconds
Config.GemChance = 0.08 -- chance a dig also finds 1-3 gems
Config.JackpotChance = 0.04 -- "Treasure Chest!" pays 10x

----------------------------------------------------------------------
-- SHOVELS: the Shovel tool must be equipped to dig. Buy better shovels with
-- gold; each one digs more treasure per swing and swings faster. Shovels are
-- kept through rebirth.
----------------------------------------------------------------------
Config.Shovels = {
	{ Name = "Wooden Shovel", Cost = 0, Power = 1, Speed = 1.0, Color = Color3.fromRGB(150, 105, 60), Material = Enum.Material.Wood },
	{ Name = "Stone Shovel", Cost = 400, Power = 1.6, Speed = 0.95, Color = Color3.fromRGB(130, 130, 135), Material = Enum.Material.Slate },
	{ Name = "Iron Shovel", Cost = 5_000, Power = 2.5, Speed = 0.9, Color = Color3.fromRGB(175, 180, 190), Material = Enum.Material.Metal },
	{ Name = "Golden Shovel", Cost = 60_000, Power = 4, Speed = 0.85, Color = Color3.fromRGB(255, 200, 50), Material = Enum.Material.Foil },
	{ Name = "Pirate Spade", Cost = 800_000, Power = 6.5, Speed = 0.8, Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal },
	{ Name = "Coral Shovel", Cost = 12_000_000, Power = 10, Speed = 0.76, Color = Color3.fromRGB(255, 120, 140), Material = Enum.Material.SmoothPlastic },
	{ Name = "Volcanic Shovel", Cost = 200_000_000, Power = 17, Speed = 0.72, Color = Color3.fromRGB(255, 90, 20), Material = Enum.Material.Neon },
	{ Name = "Frost Shovel", Cost = 4_000_000_000, Power = 28, Speed = 0.68, Color = Color3.fromRGB(170, 230, 255), Material = Enum.Material.Ice },
	{ Name = "Ghost Shovel", Cost = 100_000_000_000, Power = 48, Speed = 0.64, Color = Color3.fromRGB(100, 255, 220), Material = Enum.Material.ForceField },
	{ Name = "Kraken Shovel", Cost = 3_000_000_000_000, Power = 85, Speed = 0.6, Color = Color3.fromRGB(150, 40, 180), Material = Enum.Material.Neon },
	{ Name = "Celestial Shovel", Cost = 100_000_000_000_000, Power = 160, Speed = 0.55, Color = Color3.fromRGB(255, 255, 200), Material = Enum.Material.Neon },
}
Config.ShovelDigRange = 16 -- studs from a dig spot when you swing

-- Juice: chain digs quickly for a combo bonus, and some digs crit.
Config.ComboWindow = 2.5 -- seconds between digs to keep the combo
Config.ComboPerDig = 0.05 -- +5% per combo step
Config.ComboMax = 30 -- up to +150%
Config.CritChance = 0.12
Config.CritMult = 3
Config.AutoFeedInterval = 2 -- seconds; Auto Feed puts 50% of your gold into the ship

----------------------------------------------------------------------
-- SHOVEL ENCHANTS (gold sink, stack on top of any shovel; reset on rebirth)
----------------------------------------------------------------------
Config.Upgrades = {
	ShovelPower = {
		Display = "Sharpness Enchant",
		Desc = "+25% treasure per dig",
		BaseCost = 40,
		Growth = 1.5,
		Max = 60,
	},
	ShovelSpeed = {
		Display = "Swiftness Enchant",
		Desc = "Dig faster",
		BaseCost = 80,
		Growth = 1.7,
		Max = 20,
	},
}

function Config.UpgradeCost(key: string, level: number): number
	local u = Config.Upgrades[key]
	return math.floor(u.BaseCost * u.Growth ^ level)
end

function Config.DigCooldown(speedLevel: number, shovelIndex: number?): number
	local shovel = Config.Shovels[shovelIndex or 1] or Config.Shovels[1]
	return math.max(0.18, (0.8 - 0.03 * speedLevel) * shovel.Speed)
end

----------------------------------------------------------------------
-- PETS / EGGS. Eggs are bought with in-game gold only (never directly
-- with Robux). Odds are shown in-game, per Roblox's paid-random-item rules.
----------------------------------------------------------------------
Config.Pets = {
	Crab = { Rarity = "Common", Mult = 1.10 },
	Seagull = { Rarity = "Common", Mult = 1.15 },
	Parrot = { Rarity = "Uncommon", Mult = 1.30 },
	Turtle = { Rarity = "Uncommon", Mult = 1.40 },
	Octopus = { Rarity = "Rare", Mult = 1.75 },
	Shark = { Rarity = "Rare", Mult = 2.00 },
	Narwhal = { Rarity = "Epic", Mult = 3.00 },
	GhostParrot = { Rarity = "Epic", Mult = 3.50 },
	BabyKraken = { Rarity = "Legendary", Mult = 6.00 },
	GoldenWhale = { Rarity = "Mythic", Mult = 12.00 },
	StarWhale = { Rarity = "Celestial", Mult = 30.00 },
}

Config.RarityColors = {
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(110, 220, 110),
	Rare = Color3.fromRGB(80, 160, 255),
	Epic = Color3.fromRGB(190, 100, 255),
	Legendary = Color3.fromRGB(255, 180, 40),
	Mythic = Color3.fromRGB(255, 70, 120),
	Celestial = Color3.fromRGB(120, 255, 250),
}

-- Weights are percentages and each egg's weights add up to 100.
-- Egg price = that island's dig value * CostDigs (about that many digs).
Config.Eggs = {
	{ Name = "Driftwood Egg", Island = 1, CostDigs = 30, Odds = { { "Crab", 60 }, { "Seagull", 30 }, { "Parrot", 9 }, { "Octopus", 1 } } },
	{ Name = "Reef Egg", Island = 2, CostDigs = 40, Odds = { { "Seagull", 45 }, { "Parrot", 30 }, { "Turtle", 20 }, { "Shark", 5 } } },
	{ Name = "Skull Egg", Island = 3, CostDigs = 50, Odds = { { "Turtle", 50 }, { "Octopus", 35 }, { "Shark", 13 }, { "GhostParrot", 2 } } },
	{ Name = "Lava Egg", Island = 4, CostDigs = 60, Odds = { { "Octopus", 50 }, { "Shark", 38 }, { "Narwhal", 11 }, { "BabyKraken", 1 } } },
	{ Name = "Frost Egg", Island = 5, CostDigs = 70, Odds = { { "Shark", 50 }, { "Narwhal", 38 }, { "GhostParrot", 11 }, { "BabyKraken", 1 } } },
	{ Name = "Abyss Egg", Island = 6, CostDigs = 80, Odds = { { "Shark", 45 }, { "Narwhal", 35 }, { "GhostParrot", 17 }, { "BabyKraken", 2.5 }, { "GoldenWhale", 0.5 } } },
	{ Name = "Kraken Egg", Island = 8, CostDigs = 90, Odds = { { "Narwhal", 50 }, { "GhostParrot", 35 }, { "BabyKraken", 12 }, { "GoldenWhale", 3 } } },
	{ Name = "Celestial Egg", Island = 10, CostDigs = 100, Odds = { { "GhostParrot", 45 }, { "BabyKraken", 40 }, { "GoldenWhale", 14 }, { "StarWhale", 1 } } },
}

function Config.EggCost(egg): number
	return Config.DigValue(egg.Island) * egg.CostDigs
end

Config.BaseEquipSlots = 3
Config.MaxPetInventory = 60

----------------------------------------------------------------------
-- SHIP MODS: permanent ship upgrades bought with gold. Each mod has levels.
-- Mods are kept through rebirth only if KeepOnRebirth is true.
----------------------------------------------------------------------
Config.Mods = {
	{ Id = "Sails", Display = "Golden Sails", Desc = "+10% passive ship gold per level", Per = 0.10, BaseCost = 250, Growth = 1.6, Max = 40 },
	{ Id = "Cannons", Display = "Treasure Cannons", Desc = "+8% dig treasure per level", Per = 0.08, BaseCost = 400, Growth = 1.6, Max = 40 },
	{ Id = "Barrels", Display = "Growth Barrels", Desc = "+6% ship XP when feeding per level", Per = 0.06, BaseCost = 600, Growth = 1.65, Max = 40 },
	{ Id = "Figurehead", Display = "Lucky Figurehead", Desc = "+5% more treasure chests per level", Per = 0.05, BaseCost = 1_000, Growth = 1.7, Max = 25 },
	{ Id = "Hull", Display = "Iron Hull", Desc = "+30 min offline earnings cap per level", Per = 0.5, BaseCost = 2_000, Growth = 1.8, Max = 16, KeepOnRebirth = true },
	{ Id = "Crow", Display = "Crow's Nest", Desc = "+1 gem chance per 10 digs per level", Per = 0.01, BaseCost = 5_000, Growth = 1.9, Max = 10, KeepOnRebirth = true },
}

function Config.ModCost(mod, level: number): number
	return math.floor(mod.BaseCost * mod.Growth ^ level)
end

function Config.GetMod(id: string)
	for _, m in Config.Mods do
		if m.Id == id then
			return m
		end
	end
	return nil
end

----------------------------------------------------------------------
-- SHIP SKINS: cosmetic only. Unlock by tier milestones, gems, or a pass.
----------------------------------------------------------------------
Config.Skins = {
	{ Id = "Classic", Name = "Classic Oak", Hull = Color3.fromRGB(120, 72, 40), Sail = Color3.fromRGB(245, 240, 225), Material = Enum.Material.WoodPlanks, Unlock = { Type = "Free" } },
	{ Id = "Navy", Name = "Royal Navy", Hull = Color3.fromRGB(30, 45, 90), Sail = Color3.fromRGB(255, 255, 255), Trim = Color3.fromRGB(230, 190, 60), Material = Enum.Material.WoodPlanks, Unlock = { Type = "Tier", Value = 10 } },
	{ Id = "Coral", Name = "Coral Reef", Hull = Color3.fromRGB(255, 120, 130), Sail = Color3.fromRGB(80, 220, 210), Material = Enum.Material.SmoothPlastic, Unlock = { Type = "Gems", Value = 150 } },
	{ Id = "Midnight", Name = "Midnight Raider", Hull = Color3.fromRGB(25, 20, 35), Sail = Color3.fromRGB(110, 50, 160), Material = Enum.Material.WoodPlanks, Unlock = { Type = "Tier", Value = 25 } },
	{ Id = "Candy", Name = "Candy Cane", Hull = Color3.fromRGB(235, 40, 50), Sail = Color3.fromRGB(255, 255, 255), Trim = Color3.fromRGB(40, 170, 70), Material = Enum.Material.SmoothPlastic, Unlock = { Type = "Gems", Value = 400 } },
	{ Id = "Frost", Name = "Frostbite", Hull = Color3.fromRGB(170, 220, 255), Sail = Color3.fromRGB(235, 250, 255), Material = Enum.Material.Ice, Unlock = { Type = "Tier", Value = 40 } },
	{ Id = "Molten", Name = "Molten Core", Hull = Color3.fromRGB(50, 20, 15), Sail = Color3.fromRGB(255, 110, 20), Trim = Color3.fromRGB(255, 140, 0), TrimNeon = true, Material = Enum.Material.Basalt, Unlock = { Type = "Gems", Value = 800 } },
	{ Id = "Gold", Name = "Solid Gold", Hull = Color3.fromRGB(240, 190, 50), Sail = Color3.fromRGB(255, 240, 180), Material = Enum.Material.Foil, Unlock = { Type = "Tier", Value = 60 } },
	{ Id = "Spectral", Name = "Spectral", Hull = Color3.fromRGB(90, 255, 220), Sail = Color3.fromRGB(200, 255, 245), Material = Enum.Material.ForceField, Unlock = { Type = "Gems", Value = 1_500 } },
	{ Id = "Galaxy", Name = "Galaxy Voyager", Hull = Color3.fromRGB(40, 20, 90), Sail = Color3.fromRGB(150, 120, 255), Trim = Color3.fromRGB(255, 255, 255), TrimNeon = true, Material = Enum.Material.Glass, Unlock = { Type = "Tier", Value = 90 } },
	{ Id = "Kraken", Name = "Kraken Ink", Hull = Color3.fromRGB(15, 15, 20), Sail = Color3.fromRGB(140, 30, 160), Trim = Color3.fromRGB(200, 60, 255), TrimNeon = true, Material = Enum.Material.Slate, Unlock = { Type = "Tier", Value = 100 } },
	{ Id = "Neon", Name = "Neon Raider", Hull = Color3.fromRGB(20, 20, 30), Sail = Color3.fromRGB(0, 255, 200), Trim = Color3.fromRGB(255, 0, 200), TrimNeon = true, Material = Enum.Material.SmoothPlastic, Unlock = { Type = "Pass", Value = "SkinPack" } },
	{ Id = "Diamond", Name = "Diamond Hull", Hull = Color3.fromRGB(180, 240, 255), Sail = Color3.fromRGB(255, 255, 255), Material = Enum.Material.Glass, Unlock = { Type = "Pass", Value = "SkinPack" } },
	{ Id = "Rainbow", Name = "Rainbow Fleet", Hull = Color3.fromRGB(255, 0, 0), Sail = Color3.fromRGB(255, 255, 255), Material = Enum.Material.SmoothPlastic, Rainbow = true, Unlock = { Type = "Pass", Value = "SkinPack" } },
}

function Config.GetSkin(id: string)
	for _, s in Config.Skins do
		if s.Id == id then
			return s
		end
	end
	return Config.Skins[1]
end

----------------------------------------------------------------------
-- REBIRTH ("Legend")
----------------------------------------------------------------------
Config.RebirthTier = 40 -- must reach a Galleon
Config.RebirthBonus = 0.5 -- +50% gold forever, per rebirth

----------------------------------------------------------------------
-- RETENTION
----------------------------------------------------------------------
-- 7-day login streak. Missing a day (48h) resets the streak to day 1.
Config.DailyRewards = {
	{ Gems = 10 },
	{ Gems = 15, GoldMinutes = 5 },
	{ Gems = 20 },
	{ Gems = 30, GoldMinutes = 10 },
	{ Gems = 40 },
	{ Gems = 60, GoldMinutes = 20 },
	{ Gems = 100, BoostMinutes = 30 }, -- day 7: 30 min of 2x gold
}
Config.DailyCooldownHours = 20
Config.DailyResetHours = 48

-- Session playtime gifts (minutes played this session).
Config.PlaytimeGifts = {
	{ Minutes = 2, Gems = 5 },
	{ Minutes = 5, GoldMinutes = 3 },
	{ Minutes = 10, Gems = 10 },
	{ Minutes = 15, GoldMinutes = 8 },
	{ Minutes = 25, Gems = 20 },
	{ Minutes = 40, BoostMinutes = 10 },
	{ Minutes = 60, Gems = 50 },
}

-- Daily quests: 3 picked from this pool each UTC day.
Config.QuestPool = {
	{ Id = "Dig", Text = "Dig %d times", Goals = { 60, 150, 300 }, Gems = { 10, 20, 35 } },
	{ Id = "Feed", Text = "Feed your ship %s gold", Goals = { 300, 900, 1_800 }, Gems = { 10, 20, 35 }, ScaleWithTier = true }, -- goal x passive gold/sec
	{ Id = "Hatch", Text = "Hatch %d eggs", Goals = { 3, 6, 12 }, Gems = { 10, 20, 35 } },
	{ Id = "Chest", Text = "Find %d treasure chests", Goals = { 1, 3, 5 }, Gems = { 15, 25, 40 } },
	{ Id = "Upgrade", Text = "Buy %d shovel upgrades", Goals = { 3, 6, 10 }, Gems = { 10, 20, 30 } },
}

-- Offline earnings: your ship keeps earning while you're away.
Config.OfflineMaxHours = 8
Config.OfflineRate = 0.5 -- 50% of passive income (VIP gets 100%)

-- FRIEND REFERRALS (Roblox invite prompt + join data; rewards are in-game only)
Config.Referral = {
	InviteeJoinGems = 50, -- new player who joined through an invite
	ReferrerJoinGems = 75, -- the friend who invited them
	ReferrerReturnGems = 150, -- paid again when the invited friend comes back on a later day
	ReturnMinHours = 20,
	MaxRewardedReferrals = 25, -- per referrer, to stop farming with alt accounts
	FriendBoostPer = 0.10, -- +10% gold for each Roblox friend in your server
	FriendBoostMax = 0.50,
}

-- Gems are earned by playing (never sold for Robux) and spent here.
Config.GemShop = {
	{ Id = "Boost10", Name = "2x Gold (10 min)", Cost = 40, BoostMinutes = 10 },
	{ Id = "Boost30", Name = "2x Gold (30 min)", Cost = 100, BoostMinutes = 30 },
	{ Id = "Slot", Name = "+1 Pet Slot (permanent)", Cost = 300, ExtraSlot = true, MaxBuys = 2 },
}

----------------------------------------------------------------------
-- ROBUX SHOP. Create these in the Creator Dashboard, then paste the IDs.
-- While an ID is 0 the item shows as "Coming soon" and can't be bought.
----------------------------------------------------------------------
Config.GamePasses = {
	DoubleGold = { Id = 0, Name = "2x Gold", Desc = "Double gold from everything, forever.", Price = 199 },
	VIP = { Id = 0, Name = "VIP Captain", Desc = "+20% gold, full offline earnings, gold name tag.", Price = 249 },
	AutoDig = { Id = 0, Name = "Auto Dig", Desc = "Your shovel digs nearby treasure for you.", Price = 299 },
	PetSlots = { Id = 0, Name = "+2 Pet Slots", Desc = "Equip 2 more pets at once.", Price = 149 },
	SkinPack = { Id = 0, Name = "Legendary Skin Pack", Desc = "Unlocks Neon Raider, Diamond Hull and Rainbow Fleet ship skins.", Price = 349 },
}

-- Gold packs scale with your progress so they stay useful.
-- Gold = max(MinGold, your passive gold/sec * Seconds).
Config.DevProducts = {
	GoldSmall = { Id = 0, Name = "Pouch of Gold", Seconds = 600, MinGold = 500, Price = 25 },
	GoldMedium = { Id = 0, Name = "Chest of Gold", Seconds = 3_600, MinGold = 3_000, Price = 99 },
	GoldLarge = { Id = 0, Name = "Captain's Hoard", Seconds = 18_000, MinGold = 15_000, Price = 399 },
	Boost15 = { Id = 0, Name = "2x Gold (15 min)", BoostMinutes = 15, Price = 49 },
	GrowPotion = { Id = 0, Name = "Grow Potion", Desc = "Fills 50% of your ship's next tier.", GrowFraction = 0.5, Price = 79 },
}

Config.VIPGoldBonus = 0.2

return Config
]===]
	s.Parent = parent
	print("Created ReplicatedStorage/Shared/Config")
end

-- Step 2 of 12: ReplicatedStorage/Shared/Format (ModuleScript)
do
	local parent = game:GetService("ReplicatedStorage")
	for _, folderName in { "Shared" } do
		local f = parent:FindFirstChild(folderName)
		if not f then
			f = Instance.new("Folder")
			f.Name = folderName
			f.Parent = parent
		end
		parent = f
	end
	local old = parent:FindFirstChild("Format")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "Format"
	s.Source = [===[
--!nonstrict
-- Short number formatting: 1234 -> "1.23K", 5600000 -> "5.6M"

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

function Format.Short(n: number): string
	n = math.floor(n)
	if n < 1000 then
		return tostring(n)
	end
	local i = 1
	local v = n
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	local s
	if v >= 100 then
		s = string.format("%d", math.floor(v))
	elseif v >= 10 then
		s = string.format("%.1f", math.floor(v * 10) / 10)
	else
		s = string.format("%.2f", math.floor(v * 100) / 100)
	end
	if string.find(s, ".", 1, true) then
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
	end
	return s .. SUFFIXES[i]
end

function Format.Time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	end
	return string.format("%d:%02d", m, s)
end

return Format
]===]
	s.Parent = parent
	print("Created ReplicatedStorage/Shared/Format")
end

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
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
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

-- Step 10 of 12: StarterPlayerScripts/Client/UI (ModuleScript)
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
	local old = parent:FindFirstChild("UI")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "UI"
	s.Source = [===[
--!nonstrict
-- Tiny helpers for building the UI in code (no Studio GUI editing needed).

local UI = {}

UI.Colors = {
	Bg = Color3.fromRGB(28, 36, 58),
	Panel = Color3.fromRGB(40, 52, 82),
	Row = Color3.fromRGB(55, 70, 108),
	Gold = Color3.fromRGB(255, 200, 50),
	Gem = Color3.fromRGB(90, 220, 255),
	Green = Color3.fromRGB(70, 200, 90),
	Red = Color3.fromRGB(220, 70, 70),
	Purple = Color3.fromRGB(150, 90, 230),
	Blue = Color3.fromRGB(60, 130, 230),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(180, 190, 210),
	Disabled = Color3.fromRGB(90, 95, 110),
}

local function round(inst: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = inst
end
UI.Round = round

local function stroke(inst: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(10, 14, 25)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end
UI.Stroke = stroke

function UI.Frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = UI.Colors.Panel
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

function UI.Label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = UI.Colors.Text
	l.TextScaled = true
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	local ts = Instance.new("UIStroke")
	ts.Thickness = 1.5
	ts.Color = Color3.fromRGB(10, 14, 25)
	ts.Parent = l
	for k, v in (props or {}) :: { [string]: any } do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

function UI.Button(parent: Instance, text: string, color: Color3, onClick: () -> (), props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = UI.Colors.Text
	b.TextScaled = true
	b.Text = text
	round(b, 8)
	stroke(b, 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	local ts = Instance.new("UIStroke")
	ts.Thickness = 1.5
	ts.Color = Color3.fromRGB(10, 14, 25)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = b
	for k, v in (props or {}) :: { [string]: any } do
		(b :: any)[k] = v
	end
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

function UI.List(parent: Instance, padding: number?, horizontal: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	if horizontal then
		l.FillDirection = Enum.FillDirection.Horizontal
	end
	l.Parent = parent
	return l
end

function UI.Clear(container: Instance)
	for _, c in container:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") and not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
end

return UI
]===]
	s.Parent = parent
	print("Created StarterPlayerScripts/Client/UI")
end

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

print("Grow a Pirate Ship installed! Press Play to test.")
