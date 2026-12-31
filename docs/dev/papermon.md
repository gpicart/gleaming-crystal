# Papermon beside the cart

[Papermon](https://github.com/Nexhas28/papermon) by Nexhas28 is two mods: the
map in 3D (`papermon`) and the battles in 3D scenes (`papermon_battles`). Both
were checked beside Gleaming 1.2 with 1.15.2 on gen1recomp v0.4.24. The player
installs the original: none of its files are here or change, and without it
none of this runs. The battles come first, then [the map](#the-map-in-3d).

## What the cart changes in the battles

| Papermon alone | With the cart | Where |
|---|---|---|
| Up and down walk the four moves in a row, sideways on its cards | Each arrow goes its own way on its cards; the list of BATTLE HUD: 3D stays a column | `Papermon.gridMoves`, the engine's `battle.move_grid_navigation` |
| Its cards: no power, accuracy, category or weather; Crystal's icons | BATTLE HUD: CLASSIC (the default with it): its cards with Polished's icon of the form, and on them each move's PP and effectiveness, the picked one's category, power and accuracy, the held move of a swap, stat stages, shiny star, weather, SELECT's item and the INFO panel on START | `Papermon.withIcon`, `compat/PapermonClassic.lua`, `compat/PapermonInfo.lua` |
| | BATTLE HUD: 3D: the cart's cards and buttons (`ui/BattleCards.lua`), message box at the bottom right | `compat/Papermon.lua` |
| Heights from Crystal's Pokedex: new species as big as they come, forms like the plain species | Polished's heights, the form's own | `PapermonPics.installSizes` |
| White left between a tail and the body | The gaps already listed in `VoxelBattle.PIC_GAPS` | `PapermonPics.installGaps` |
| The player's face and hands see-through before the send-out | Their white put back | `PapermonPics.fillBody` |
| Black/White animated sprites by Polished's dex number (another species) | By national number; forms and later species keep Polished's picture | `PapermonPics.installSprites` |
| Maps it does not know are a cave, a room or a meadow | The scene that fits (beaches, forests, volcano, snow, the Orange Islands' gyms) | `PapermonVenues.MAPS` |
| A move's palette flash turns the arena into its negative, and a shake after it keeps it; a Pokemon that lights up is a white cut-out; bubbles are hollow | The arena goes dark or light, the Pokemon keep their colours under a veil, the bubbles are filled | `PapermonFx.lua` |

The yes or no box, the stats of a level up and the move to forget are the
engine's own, over the scene.

The back pictures' white is not Papermon's: the import cleared the page from
all four edges, and a back picture is cut at the waist, so a white body lost
its inside. `Pokemon.matteBack` (cache v44) leaves the bottom edge out. Real
gaps that open to that edge are in `PIC_GAPS`.

## How it gets there

Papermon exports nothing for battles. It replaces `BattleState.drawScene`, so
its tables are upvalues of that function: `Papermon.modules` looks for them by
the functions they hold, at the first battle, from the
`battle.status_hud_visible` hook (the scene asks it before it prepares a
frame). A new version that renames them, or an error while drawing, leaves one
line in the log and Papermon's own HUD for the session.

`PapermonClassic.lua` draws with Papermon's own `label`, `plate` and `grid`,
upvalues of its `moves`, so fonts and plates match. Without them, or after an
error, its cards stay as Papermon draws them, with one log line. The default
comes from `defaultNow` on the `battleHud` row (`Options.lua`); a save with a
choice keeps it.

### The colours of the moves

A Game Boy move flashes by permuting palettes against a white screen, and
Papermon applies the same bytes to a painted arena. `PapermonFx.frame` wraps
the scene's `prepare`: it puts the animation's `bg.bgp` away for the length of
the call, so the pictures are drawn in their own colours, and answers the
arena's range itself through `bgpRange` (`PapermonFx.arena`). A byte darker at
its white end than at its black one is a negative, and there the background
counts: the arena goes dark. A shake with no flash asks for the swatch to be
written again, because Papermon keeps the last one. A Pokemon's own shade
(`shadeColors`) is a veil of white or black, and a palette put on the whole
Pokemon (Dazzling Gleam) goes in halfway. It is for every move, Crystal's and
Polished's too; the 2D screen does not change.

## What is left

- The Black/White sprites were not seen running: they need that game's dump.
- Rain is only the chip on the HUD; the scenes have no weather.
- Two forms of one species in the same battle share the size of the first.
- Papermon needs BATTLE SPRITES: ORIGINAL, or the Black/White import, to show
  its scenes at all.

`tests/polished_cart_papermon_test.lua` covers the bridge without LOVE.

## The map in 3D

Papermon knows a map by Crystal's tileset names and tile numbers. The cart has
its own of both, so alone it leaves seams, flat houses and spikes on floors.

`compat/PapermonMaps.lua` finds Papermon's module loader as an upvalue of the
`papermon:hd` pipeline (`drawWorld`, `crystal`, `johto`, `module`) on
`game.ready` and answers what that loader reads:

- **fourteen of its own modules**, read from the player's copy and changed on the
  way by `compat/papermon/edits.lua`: pairs of its lines and ours. Every pair
  has to be found, once and in order, or none is used: Papermon stays as it is
  and the log says which file and which pair;
- **the cart's modules**, `compat/papermon/gleaming*.lua`. They are chunks
  called with Papermon's `mod` and `module`, like its own, and in its style:

| Module | What it has |
|---|---|
| `gleaming` | A cart tile in Crystal's number; the house's decorating cursor; Crystal's own maps for its catalogue |
| `gleaming_tiles` | The numbers, by Polished's tileset, tile and flips. From 90001 up are things Crystal has not |
| `gleaming_buildings`, `gleaming_facades`, `gleaming_roofs` | Where the 354 buildings stand, their kinds and their roofs |
| `gleaming_rooms` | Indoors: potted plants, bins and the crib by Polished's own tiles, counters in one piece, the wall over a table, what stays flat |
| `gleaming_tall` | Furniture two cells tall, by indoor tileset: fridges, dressers, bookcases, machines |
| `gleaming_things` | The small things Polished adds outdoors: berry trees, mailboxes, lamps, tombs, statues |
| `gleaming_works` | The bigger ones: Goldenrod Harbor's tower, stalls and boats, Cinnabar's ruin, Olivine's bunting, Cherrygrove Bay's cherry tree, Route 23's galleries |
| `gleaming_props`, `gleaming_machines` | Trees, palms, pillars, graves, rocks, buoys, Cerulean's fountain (by the name the cart gives its drawn tiles); the Magnet Tunnel's consoles and drills; loose stones, carts and rails in caves |
| `gleaming_terraces` | Heights outdoors: stairs, cliffs, bridges, ponds |
| `gleaming_cliffs` | The rock of a wall of several levels, its drawing repeated once a level |
| `gleaming_ledges` | Cliff Edge's gate, the one cave with walls of several levels; runs of stairs in any cave |
| `gleaming_lab` | The Cinnabar Lab and the Pokemon Mansion: how high each tile of their tileset stands, tanks and machines |
| `gleaming_ramps` | High ground that goes on into a flat map: it slopes down over its last three cells |

The pixels are always the live picture's. `edits.crystal_light` also mends
floors that turn black after the window changes size, which Papermon does alone
too.

**For a new Papermon**, run the test with `PAPERMON_DIR=<its mods/papermon>`: it
says which pair no longer fits. Change that pair, then `PapermonMaps.TESTED`.

The game also paints some tiles over people (a bridge seen from below, an
arch). In 3D those things stand and hide people by themselves, so
`Gleaming.people` leaves that paint out while Papermon draws the actors.

**To fix a place**, change its tile's number in `gleaming_tiles`, its row in
`gleaming_buildings`, or its level in `known` and `seams` of
`gleaming_terraces`.

Three things come from single maps: the Bell Tower's roof is laid out as the 2D
draws it (`Props.picture`), the summit of Mt. Silver has sky beyond its sides
instead of its border's snow (`Gleaming.border`), and a big ice stone, four
cells of one block, stands at one height (`footprint` in `gleaming_machines`).

**Heights outdoors** come from the stairs: each flight is one level a cell, and
`settle` adds them up from the sea or the next map. What no stairs tell goes in
`seams` (`pins` = {x, z, level}, and the next map's levels along `north` and
`south`). A bridge has two states in the game, walked on (`0xb2`, `0xb3`) and
passed under (water): check both. `0x33` is a waterfall, `0x3b` only a current.
In this camera a rise of one level hides the cell behind it, so ground that
rises towards the player stays flat on purpose: Snowtop's south, Sinjoh Ruins
and Cerulean Cape have such edges.

**A tileset Crystal has nothing for** has all its solid tiles four rows high,
walls too. `gleaming_lab` is the way out: an id of its own, the sheet's own tile
numbers, and `solids` and `mixed` by those numbers.

**Indoors**, a thing's height comes from its tiles' numbers, by vote in each
cell (`solids` in Papermon's `crystal_mask`). Half a table on one number and
half on another is a step in the table: give all of it one number. Papermon's
own rooms measured by hand (the player's bedroom, Elm's lab) are for Crystal's
furniture, so `crystal_scene` leaves them out here. A plant is a list of tiles
in `gleaming_rooms`, top to bottom.

**Something lies flat?** Papermon raises what it has a Crystal rule for, and
Polished draws much that Crystal has not. Outdoors, add a row to `lists` in
`gleaming_things`: its shape, its width in tiles and its tiles, row by row. A
shape is a list of boxes cut from the drawing. Indoors, add the left column of
its tiles to `gleaming_tall`: the wall stays whole and the piece stands in front
of it, its top above.

**An object is missing?** Papermon paints by rows, from the back, so a table two
cells deep covers what lies on its back cell. `edits.crystal_rooms` keeps which
triangles fill each cell (`rests`), and `Gleaming.rest` has them painted right
before the object on them.

Papermon's catalogue points at Crystal's own maps, some 5 ms each to read.
`PapermonMaps.warm` reads one a frame from the title on while the 3D is on; the
first map outdoors waited over a second for all of them.

What is left: rain does not show in the 3D, and the side walls by Route 47's stairs
are a little uneven.

`tests/polished_cart_papermonmaps_test.lua` covers it without LOVE.

These modules are based on Nexhas28's Papermon
(https://github.com/Nexhas28/papermon), Copyright (C) 2026 Nexhas28, under
GPLv3 with its attribution term (Section 7(b)): the credit stands in the README
and in the credits roll.
