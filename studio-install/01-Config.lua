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
