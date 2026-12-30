# Papermon's battle scenes

[Papermon](https://github.com/Nexhas28/papermon) by Nexhas28 is two mods: the
map in 3D (`papermon`) and the battles in 3D scenes (`papermon_battles`). This
page is about the second one beside Gleaming 2.0, checked with 1.15.2 on
gen1recomp v0.4.24. Nothing of Papermon is copied here and none of its files
change; without it, none of this runs.

## What the cart changes in it

| Papermon alone | With the cart | Where |
|---|---|---|
| Its cards: no power, accuracy, category or weather; Crystal's icons | BATTLE HUD: CLASSIC (the default with it): its cards with Polished's icon of the form, and on them each move's PP and effectiveness, the picked one's category, power and accuracy, the held move of a swap, stat stages, shiny star, weather and SELECT's item | `Papermon.withIcon`, `compat/PapermonClassic.lua` |
| | BATTLE HUD: 3D: the cart's cards and buttons (`ui/BattleCards.lua`), message box at the bottom right | `compat/Papermon.lua` |
| Heights from Crystal's Pokedex: new species as big as they come, forms like the plain species | Polished's heights, the form's own | `PapermonPics.installSizes` |
| White left between a tail and the body | The gaps already listed in `VoxelBattle.PIC_GAPS` | `PapermonPics.installGaps` |
| The player's face and hands see-through before the send-out | Their white put back | `PapermonPics.fillBody` |
| Black/White animated sprites by Polished's dex number (another species) | By national number; forms and later species keep Polished's picture | `PapermonPics.installSprites` |
| Maps it does not know are a cave, a room or a meadow | The scene that fits (beaches, forests, volcano, snow, the Orange Islands' gyms) | `PapermonVenues.MAPS` |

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

## What is left

- The Black/White sprites were not seen running: they need that game's dump.
- Rain is only the chip on the HUD; the scenes have no weather.
- Two forms of one species in the same battle share the size of the first.
- Papermon needs BATTLE SPRITES: ORIGINAL, or the Black/White import, to show
  its scenes at all.

`tests/polished_cart_papermon_test.lua` covers the bridge without LOVE.
