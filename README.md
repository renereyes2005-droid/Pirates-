# Grow a Pirate Ship

A Roblox "Grow a" + Dig + Eggs simulator. Dig treasure on islands, feed it to your
ship, and watch it grow through **100 tiers** (Driftwood Raft I to Celestial Ark X).
Bigger ships sail to richer islands. Hatch sea-creature pets, stack ship mods, and
collect ship skins.

Why this concept: see [docs/TRENDS.md](docs/TRENDS.md) (Playsurge, RBLXSTAT and
ROLearn charts, December 2026).

## Core loop

1. **Dig**: equip your **Shovel** (press 1), walk to a red X on the sand and click
   (or hold E) to dig gold. Buy 11 shovel tiers, from Wooden to Celestial, in the
   Shovels menu. Some digs
   find gems, and 2% are treasure chests worth 10x.
2. **Feed**: press **FEED SHIP**. Gold becomes ship XP; the ship grows a tier and
   earns more gold per second, even while you're offline.
3. **Sail**: new ship classes unlock new islands (10 islands) with bigger treasure.
4. **Hatch**: each island has an egg stand. Eggs cost gold and the odds are shown.
   Pets multiply all gold.
5. **Rebirth** at tier 40 for +50% gold forever.

## Systems

| System | Where |
|---|---|
| 100 ship tiers (10 classes x Mk I-X), growing ship model with more masts, decks and cannons | `Config.luau` (`ShipClasses`, `TierXP`), `WorldBuilder.luau` |
| Equippable Shovel tool with 11 tiers, plus Sharpness/Swiftness enchants | `Config.Shovels`, `Config.Upgrades`, `GameService.GiveShovel` |
| Ship mods: Golden Sails, Treasure Cannons, Growth Barrels, Lucky Figurehead, Iron Hull, Crow's Nest | `Config.Mods` |
| 14 ship skins (tier milestones, gems, or the Skin Pack pass) | `Config.Skins` |
| 11 pets, 8 eggs with shown odds | `Config.Pets`, `Config.Eggs` |
| 7-day login streak, 3 daily quests, playtime gifts, offline earnings | `RetentionService.luau` |
| Friend referrals and play-together boost | `ReferralService.luau` |
| Robux shop: 5 game passes, 5 developer products | `ShopService.luau`, `Config.GamePasses`, `Config.DevProducts` |
| Data saving with receipt tracking | `DataService.luau` |

### Friend referrals
- The **Invite** button opens Roblox's own invite prompt.
- A **new** player who joins from an invite gets 50 gems; the inviter gets 75.
- When that friend comes back on a later day (20h+), the inviter gets 150 more.
- Each Roblox friend in your server gives +10% gold (max +50%).
- Capped at 25 rewarded friends per player to stop alt-account farming.
- Rewards are in-game currency only.

### Monetization (kept within Roblox rules)
- Game passes: 2x Gold, VIP Captain, Auto Dig, +2 Pet Slots, Legendary Skin Pack.
- Developer products: three gold packs that scale with your progress, a 15-minute
  2x Gold boost, and a Grow Potion.
- **No paid loot boxes**: eggs cost gold, never Robux directly, and every egg shows its
  odds before you hatch (Roblox requires odds disclosure for random items).
- Gems can't be bought with Robux. Robux items are labeled optional.

## Setup in Roblox Studio

**No Rojo?** Follow `studio-install/STEPS.md` and paste `studio-install/00-ALL-IN-ONE.lua` into Studio's Command Bar.

You need [Rojo](https://rojo.space) (VS Code extension or CLI) and the Rojo Studio plugin.

1. Open Studio, create a new **Baseplate** place.
2. In this folder, run `rojo serve`, then click **Connect** in the Rojo plugin.
   The map builds itself from code when you press Play.
3. **Game Settings > Security**: turn on **Enable Studio Access to API Services**
   (needed for saving).
4. Press **Play** to test.

### Turn on the shop
1. Publish the place (File > Publish to Roblox).
2. In the [Creator Dashboard](https://create.roblox.com/dashboard/creations), open the
   experience, then **Monetization**:
   - Create the 5 **Passes** and 5 **Developer Products** listed in
     `src/shared/Config.luau` (suggested prices are there).
3. Paste each ID into `Config.GamePasses[...].Id` and `Config.DevProducts[...].Id`.
   Items with ID `0` show "Soon" and can't be bought.
4. Fill out the experience questionnaire (it includes random-item questions because of eggs).

### Art and audio
- A generated game icon and thumbnail are linked in the pull request. Upload them
  on the experience's **Places > Thumbnails** page.
- Sound effect slots are in `src/client/Main.client.luau` (`SFX` table). Paste
  `rbxassetid://` IDs after uploading sounds.
- Ships, islands and pets are built from parts so the game runs right away. Swap in
  meshes later; gameplay only depends on part names and attributes.

## Balancing
Everything is in `src/shared/Config.luau`: XP curve, gold rates, egg odds, mod costs,
reward amounts and prices.

## Before a big launch
- Swap `DataService` for [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore)
  for session locking.
- Playtest the 100-tier curve and tune `TierXP` / `TierGoldPerSec`.
- Add real models, music and SFX.
