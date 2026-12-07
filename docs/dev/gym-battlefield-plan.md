# Plan: gym battles on a battlefield, in 3D

Written 2026-11-18 from a brainstorm. I asked for the battles inside a gym, when the game is in 3D, to happen on a "battlefield" and not on the gym's own floor: it gives up the rule that a 3D battle is fought on the map, and it looks more like a gym fight. First one battlefield for every gym, later one in each gym's own style. The brainstorm offered a battlefield map of the cart's, a hand-picked corner inside each gym, and an abstract stage with a painted backdrop; I chose **the cart's own battlefield map** (08:32 UTC). No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 38c2a98 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19, still its newest version). What it says about the mod was read in the mod's source; none of it has been run on the cart yet. That is what PR 1 starts with.

## Where we are

With the 3D mode on and its 3D-BTL setting on MAP, the mod stages every battle on the map the player stands on (`lib/BattleArena.lua`). It looks for the nearest patch of open floor of 3 by 6 cells, puts the foe's Pokémon on one end and the player's on the other, and points a low camera down it. When no such patch exists it settles for a strip of 1 by 4 cells, and when that does not fit either the battle is drawn on the flat screen.

A gym is the worst room for that search: statues, puzzles, pits, ice, trainers in every corridor. The fight ends up in whatever corner is free, often the narrow strip, with a wall or a statue across the shot. And the leader's battle, the one that should look best, is fought in the two cells in front of the leader.

The mod already knows that some maps have nowhere to fight. An entry for a map may name **another map** to stage the fight on (it was written for cave floors that are all corridors), and `BattleArena.setOverride(mapId, entry)` sets such an entry at run time. The other map is loaded, and the scene is rendered from it with the mod's own light, shadows and camera. The cart reaches that function the way it already reaches the mod's HUD draw (`exports.lib`, `compat/VoxelBattle.lua`).

## What the player gets

- In 3D, every trainer battle inside a gym is fought on a **battlefield**: a hall with a marked court, a Poké Ball in the middle, walls and statues behind. Real 3D, the same camera and the same battle cards as any other 3D battle.
- The first version has **one battlefield for every gym**. The second gives **each gym its own**, built from that gym's own floor, walls and decoration.
- Nothing else changes: the gym's puzzle, the trainers' places, the scripts, the texts after the battle. The player is still standing in front of the trainer when the battle ends.
- The 2D game does not change at all. The mod's other battle modes (PLATFORMS, STADIUM A/B, OFF) do not change.
- No change to Gmarc's mod and none to the engine.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **Which battles.** Every trainer battle started on a gym map: the leader and the gym's trainers, the eight gyms of Johto and the eight of Kanto, and the leaders' rematches in their gyms (they are fought on the same maps). If only the leader's went to the battlefield, the gym's trainers would go on fighting in the corridors and the gym would have two looks.
2. **The Orange Islands' gyms too**, on the shared battlefield, in the first version. They are the cart's own maps and they are gyms. Their own battlefields come with the second version.
3. **Not the Elite Four, not the Fighting Dojo, not the Battle Tower.** The League's rooms are already arenas and the mod stages them well; the others are not gyms. A later plan can add them with one line each.
4. **Nobody stands on the battlefield in the first version.** The mod moves nobody: it only places the two Pokémon and the camera. The player and the leader are not on the court. PR 1 measures whether the cart can stand the leader and the player at the two ends (the mod draws the map's people from the world's list, which is the gym's, not the battlefield's); if it is cheap it goes in PR 2, if it needs the mod's scene replaced it does not.
5. **The first battlefield is built from the gym tileset's own blocks.** No new art in the first version: a floor, a border, the court's lines where the tileset has them, statues and a back wall. It will look correct and plain. New tiles (a painted Poké Ball, stands with a crowd) are a different size of work, and I see the first shots before deciding on it.
6. **An option, GYM FIELD: ON / OFF**, default ON, page COMFORT beside the other 3D rows, shown only with the mod installed. OFF is today's behaviour.
7. **No new transition.** The battle's own opening wipe covers the change of place.
8. **Two PRs for the first version**, then the second version in its own PRs, sized once the first is merged and I have seen how much work a battlefield is.

## Design

### The battlefield map

A new map `CART_GYM_FIELD`, made at boot the way the Trial Isle's rooms are (`Rogue.makeMaps`, `OrangeGyms.newMap`): a copy of a gym map's record with its people, scripts, warps and events emptied, and its blocks replaced by the battlefield's, written in a data file of the cart (`runtime/GymFieldData.lua`: width, height, the block numbers). It has no warp in or out, so the player can never walk on it; it is in no landmark list, no encounter table and no Pokédex area.

Size: about 10 by 9 blocks (20 by 18 cells), so the 3 by 6 court sits in the middle with open floor around it and the camera, which looks from behind the player's Pokémon towards the foe's, has a wall with statues as the backdrop and no wall between it and the pair.

The gym tileset gets a shape file (`runtime/voxel/gym.lua`) where it needs one for the battlefield's blocks: walls standing, statues as the mod's own models where `reuse.lua` already maps them.

### Sending the gyms there

A new `compat/VoxelField.lua`, installed with `VoxelBattle` (only when the mod is there):

- `VoxelField.GYMS`: the list of gym map ids, each with the battlefield it uses (all the same one in the first version). Written by hand and checked by a unit test against the cart's map table, so a gym renamed by Polished fails the test and not the game.
- For each, `BattleArena.setOverride(gymMapId, { map = "CART_GYM_FIELD", x, y, shape = "wide", turn, cam })`. `x`, `y`, `turn` and `cam` are chosen by eye from shots in PR 1 (the mod has a long lens and a short one for rooms).
- With GYM FIELD: OFF the overrides are dropped (`setOverride(id, nil)`); the option's change takes effect at the next battle.
- A wild battle cannot start in a gym, so the override needs no test for the battle's kind.

### If something is not as read

- The mod already falls back by itself: when the named map cannot be loaded or the court does not fit on it, it searches the gym's own map as today. The player never loses the battle scene.
- The cart installs the overrides only when `BattleArena.setOverride` exists; a mod version without it is logged once and the gyms fight on their own floor.
- **PR 1 starts with a spike**: one override by hand, a leader's battle in Violet's gym, a shot. It answers the three things the source does not: that a map made by the cart loads through the engine's `MapLoader` for the mod, that the mod's chunk mesher builds a map the player is not on without a visible wait, and what the mod draws of the gym's people on the battlefield. If the first fails, the fall back plan is to make the battlefield a real map record in the cache (written by the converter, as any other map) and not one made at boot. If the mesher's wait shows, the cart asks the mod to build the battlefield when the player enters a gym.

### Drivers and tests

- Unit tests without the ROM (`tests/polished_cart_gym_field_test.lua`): every id in `VoxelField.GYMS` is a map; the battlefield's data is a rectangle of block numbers the gym tileset has; the overrides are set with the option ON and dropped with OFF; nothing is installed without `setOverride`.
- `cart/tests/drivers/voxelfield.lua`: with the mod, a gym trainer's battle and the leader's in Violet, the leader's in one Kanto gym and in one Orange gym; each asserts that the mod's arena is on `CART_GYM_FIELD`, shoots the menu, ends the battle and checks the player is where they were and the trainer's after-battle text runs. With GYM FIELD: OFF the arena is on the gym's map.
- `cart/tests/drivers/voxelbattle.lua` and `violet.lua` unchanged and passing; `violet.lua` in 2D proves the flat game is untouched.
- No full battery while I am playtesting: the unit tests and these drivers.

## The PRs

1. **The battlefield.** The spike, `CART_GYM_FIELD` and its data, the shape file, `compat/VoxelField.lua` with the Johto and Kanto gyms, the option, the unit tests and the driver. I see shots of the leader's battle and of a gym trainer's before it merges.
2. **The rest of the first version.** The Orange gyms, the fixes from my first look (the court's place, the camera's lens and turn, the light), the people at the two ends if decision 4's measure says it is cheap, a sheet of shots with one battle in every gym.
3. **The second version: a battlefield for each gym.** Each is built from its own gym's blocks (a paste of that gym's floor, walls and statues, the way `Rogue.makeMaps` pastes rooms), so the style follows the gym with no new art: water around Misty's court, ice under Pryce's. `VoxelField.GYMS` points each gym at its own. It gets its own short plan after PR 2, with the count of PRs by how long the first battlefield took (my guess: three, Johto, Kanto, the Orange Islands).

## Changes while coding

- **PR 1, the spike.** The mod loads the other map with Gen 1's `src.world.MapLoader.load(Game.data, id)`, and on Crystal `Game.data` has no Johto maps: the load fails and the mod searches the gym's own floor, for any map, the cart's or the ROM's. Neither fall back of the plan (a map in the cache, a map built at boot) gets past that. The cart wraps `MapLoader.load` for its own battlefield ids only and answers with a Gen 2 map of the world's record (`World:connectionMap`'s way); with that, a battle in Violet's gym is staged on `CART_GYM_FIELD` and its first 3D frame comes 0.8 s after the battle starts, no visible wait. An engine patch the plan did not have (cart-seams.md).
- **PR 1, people.** The mod draws nobody in any 3D battle, on any map: `BattleScene` has the two Pokemon, their shadows and the effects, and nothing of the world's people. So the gym's people are not on the battlefield, as decision 4 wanted. Standing the leader and the player at the two ends would need new billboards drawn inside the mod's scene (a wrap of its render): a piece of work of its own, for decision 4 in PR 2.
- **PR 1, the map.** The template is `GOLDENROD_GYM` (the gym tileset in day colours): the Elite Four rooms that have the court's blocks are in night colours (Karen's) or have the court among lava (Bruno's). The battlefield is 9 by 9 blocks, so the court's Poke Ball sits in the middle column: Bruno's green court and its ball (0x38, 0x40, 0x41), the gyms' blue brick around, Karen's back wall with its windows, four Poke Ball statues. No shape file was needed (`runtime/voxel/gym.lua`): the statues stand and the walls rise with the shapes the cart and the mod already give the gym tileset.
- **PR 1, the court.** The entry is `x = 8, y = 7, turn = 0, cam = "wide"` (the mod's lens for indoor maps), chosen from four tries: the ball shows between the two Pokemon and the back wall's window behind the foe.
