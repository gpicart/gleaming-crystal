# Plan: a pen in the yard where wild Pokémon come to stay

This plan comes from a brainstorm on 2026-11-26 (thread "Design the garden's Pokémon pen"). At 08:10 UTC I asked what the yard's honey tree attracts. The answer was a draw from the headbutt trees' sets, mostly Spearow and Hoothoot, ready for two days after the honey. That did not make much sense to me, so at 08:19 UTC I asked for a pen instead (a drawing of where it goes, with its gate on the west side), and at 08:23 UTC I answered the brainstorm point by point. At 08:30 UTC I asked for shots of each level before any work; Claude made them from the real game with a scratch map, and I approved the second version at 09:09 UTC. Every change made while coding goes in "Changes while coding" at the end.

The work is three PRs, each one playable on its own. There are no players yet, so nothing here keeps old saves working.

The plan is written on `main` at a3ced9b, engine gen1recomp v0.4.7.

## What was checked before planning

- **The honey tree today** (`HoneyTree.lua`): at cell (17, 7) of `CART_HOUSE_YARD`, from the day the house is mine. A with Sweet Honey spreads it; the honey soaks in that day, and for the two days after (days of the game's clock, which follows the real one) A starts a wild battle. The species is drawn by a hash of the honey's day and my trainer ID from the headbutt sets (`encounters.treeSets`): the eight Johto sets, Kanto's after the Hall of Fame, 80% common and 20% rare, level 10 raised by WILD SCALING. Two bugs in it go away with this plan: the Noisy Forest set's levels are `LEVEL_FROM_BADGES` bytes read raw (175 to 181), and the Hisuian forms are dropped.
- **The yard** (house-yard-plan.md): 14x12 blocks, the fenced part cells 7..20 x 7..16, the tilled field rows 12..15 with fruit trees at y12 and y15. The four lot Pokémon (`HouseLot.CELLS`: (10, 9), (19, 11), (8, 14), (18, 15), radius 2) walk with `MonIconObjects.wander`. Two of them live where the pen goes.
- **Daily objects** (`DailyObjects.lua`): objects added to a map per day, with a script key, a tag and a sprite; the honey tree and the visitors use them. `DailyObjects.today()` is the game clock's day.
- **Perfect DVs and shinies on one wild mon**: `Identity.state.wildBonus` is the seam the alpha (`Alpha.perfect`) and the DexNav chain (`DexNavChain.applyDVs`, extra shiny tries) already use. The normal shiny chance is `Stats.SHINY_NUMERATOR` 16/65536 (1/4096), 48 with the Shiny Charm.
- **The house's upgrades** (`HouseServices.UPGRADES`, `ORDER`): a badge count or the Hall of Fame, and a price; CHEAP IMPROVEMENTS and CASUAL lower it.
- **The story marks** (`Records.lua`): champion, badges, Kanto badges, Red, the summit (Cap and Laser, `save.gleamingFinale.won`).
- **Species**: every Pokémon named below is in Polished 3.2.3's manifest.
- **Not checked:** which town tiles (flowers, pond, rocks) fit the yard's tileset for the pen's looks; whether the mon icons can show a shiny palette. The coding thread looks first.

## Starting decisions

### The pen

1. **A fenced pen in the yard's north-east grass**, east of the path from the back door: inside, cells 15..20 by 7..10 (the honey tree's (17, 7) among them). Its west fence is the cell column 14 with the **gate at (14, 9)**, beside the path; its south fence is the cell row 11, just above the field's first trees. The yard's own north and east fences close it. It comes free with the house. The pen is small (six by four inside); Claude offered to grow the yard two cells south for room, and I kept this size after seeing the shots.
2. **The lot Pokémon move out**: the two homes inside the pen move to cells outside it (the west strip and the path south of the field), and none of the four walks into the pen.
3. **The pen looks better at each level** (decision 15), as in the mock shots I approved at 09:09 UTC:
    - base: the fence, the gate, the grass as it is today (with the dirt strips by the fences);
    - PEN I: grass over the whole pen, the strips along the north and east fences too;
    - PEN II: the whole pen in tall grass ($03's tiles), **decorative only**: floor collision, no wild encounters when walking in it. The honey tree's cell keeps plain grass, since tall grass is drawn over a sprite's feet;
    - PEN III: as PEN II, with the small fountain ($86) in the north-east corner, cells (19..20, 7..8).
    Each level is a set of composed cart blocks (the fence cells are quadrants of $44, $48, $49 and $4a, the ground $02 or $03) on the yard's tileset. TILESET_JOHTO_TRADITIONAL@NEW_BARK already uses every id up to $fe, so the new blocks go from $ff on, or the yard gets its own copy of the tileset: the coding thread checks that the 3D conversion takes ids over 255 (the mock did, in 2D and 3D).

### The visitors

4. **A wild Pokémon arrives once per part of the day** (morning, day, night), so at most three a day. It walks in the pen like the lot Pokémon, with its own icon.
5. **Up to three at once.** With three in the pen, the next arrival on a later day takes the place of the one that has been there longest. The three of one day never push each other out.
6. **Talking to one starts a normal wild battle.** If I catch it, it leaves the pen. If it faints, it leaves. If I run, or I black out, it stays.
7. **The level** is the ROM's level from badges (the one the Noisy Forest uses), raised by WILD SCALING when it is on. In a Nuzlocke the pen is a place of its own (`CART_HOUSE_PEN`, the honey tree's key renamed), so it gives one first encounter.
8. **The AGENDA's YOU page** shows `Wild Pokémon in your garden!` while at least one is there, with how many.

### What comes

9. **Common or rare.** Each arrival is rare with the pen's chance (decision 13), common otherwise. The common ones depend on the part of the day: morning and day Spearow, Aipom, Ledyba, Exeggcute, Pineco, Heracross; night Hoothoot, Spinarak, Murkrow, Venonat, Pineco.
10. **The rare ones grow with the story**; each stage adds to the ones before:
    - from the start: Togepi, Pichu, Cleffa, Igglybuff, Smoochum, Elekid, Magby, Tyrogue, Happiny;
    - 4 Johto badges: Eevee, Chansey, Ditto, Munchlax, Mareep, Phanpy;
    - 8 Johto badges: Dratini, Larvitar, Lapras, Porygon, Scyther, Pinsir;
    - the Elite Four: the two Johto starters I did not choose;
    - 4 Kanto badges: Bulbasaur, Charmander, Squirtle;
    - 8 Kanto badges: Kabuto, Omanyte, Aerodactyl, Sneasel, Kangaskhan;
    - Red: regional forms that the wild does not give: Alolan Vulpix, Alolan Sandshrew, Galarian Ponyta, Galarian Farfetch'd, Hisuian Growlithe;
    - the summit (Cap and Laser's last battle): more rare forms, no legendaries: the spiky-eared Pichu, Galarian Slowpoke, Galarian Corsola, Paldean Tauros, Hisuian Qwilfish.
    I asked for the stages; the species after the Elite Four's are Claude's proposal. At 08:29 UTC I said Red's and the summit's first lists were not rare enough; at 08:30 UTC the Galarian birds for the summit were too strong, and at 09:09 UTC I asked that the summit still bring species of its own, but no legendaries. The coding thread checks each form exists in Polished 3.2.3 and is not already given somewhere else in the game, and I read the final list on PR 1.
11. **Overlap with Trial Isle**: floor 10 already gives a starter I did not catch, with its hidden ability. The pen keeps the starters anyway: the island's is a sure prize, the pen's is luck.

### The honey tree

12. **The honey no longer starts a battle.** A with Sweet Honey spreads it, and **the next arrival** has twice the pen's rare chance. The honey is used up by that arrival. With honey already on the tree, A says it is still there.

### The upgrades

13. **The pen's three levels** are upgrades from the estate agent (`HouseServices.UPGRADES`, label PEN I, II, III), each needing the one before:

    | Level | Unlock | Price | Rare | Perfect DVs | Shiny |
    |---|---|---|---|---|---|
    | Base | the house | free | 10% | 3 | 1/512 |
    | PEN I | 6 badges | ¥20,000 | 15% | 4 | 1/128 |
    | PEN II | Hall of Fame | ¥50,000 | 20% | 5 | 1/32 |
    | PEN III | Red | ¥100,000 | 30% | 6 | 1/6 |

    The honey doubles the rare chance (60% at most). The perfect DVs are drawn at random among the six stats; the rest are rolled as usual. The Shiny Charm does not stack on top.
14. **PEN III gives six perfect DVs and one shiny in six.** I first asked for one in four; Claude warned that with three visitors a day that makes shinies common, and at 08:29 UTC I settled on one in six.
15. **Each level changes the pen's looks** (decision 3).

### The sign

16. **A sign outside the gate** opens a list of what can come, by stage: a Pokémon I have seen shows its picture and name, one I have not seen shows its silhouette, and a stage I have not reached shows `???`. The top of the list says the pen's level and its rare and shiny chances.

## The PRs

**PR 1: the pen and its visitors.** The pen's fence and gate (base looks, 2D and 3D), the lot homes moved, the arrivals (one per part of the day, up to three, the oldest replaced from the next day), the battle and what happens after it, the common and rare draw by stage, the base DVs and shiny, the level, the Nuzlocke key, the agenda row, the honey tree's new effect. Tests: unit (arrivals over several days and parts of the day, the replacement rule, each stage's pool, the honey used up, the DVs and shiny odds over many draws) and a garden driver with shots of the pen in 2D and 3D.

**PR 2: the sign.** The sign, the list screen with silhouettes, stages and chances. Tests: unit (seen, unseen, locked stages) and a driver with a shot of the list early and late.

**PR 3: the upgrades.** PEN I, II and III at the estate agent, their chances, and the pen's looks per level in 2D and 3D. Tests: unit (each level's odds, the order of the upgrades, the prices with CHEAP IMPROVEMENTS) and a driver with shots of the four looks.

Each PR also brings its part of extras.md, the GUIDE, economy.md and a CHANGELOG line, and drops the honey tree's old text from them.

## Open points

- **The looks per level**: settled on the mock (decision 3); shots of the real ones before PR 1 and PR 3 merge.
- **The final species list**: read on PR 1.

## Changes while coding

- **The forms of Red's and the summit's stages are all wild already** (checked on the cache of Polished 3.2.3, 2026-11-26): Alolan Vulpix in the Ice Path, Alolan Sandshrew in the Seafoam Islands, Galarian Ponyta in Shamouti's shrine ruins, Galarian Farfetch'd on Route 47, Hisuian Growlithe and Hisuian Qwilfish on the Rugged Road, Galarian Slowpoke on Beautiful Beach, Galarian Corsola in the Scary Cave, Paldean Tauros in the Safari Zone; the spiky-eared Pichu is the Wonder Trade's after the Elite Four. Every base regional form of 3.2.3 is wild somewhere. At 09:19 UTC I kept the eleven, and the rare ones of those two stages always come with their hidden ability.
- **The spiky-eared Pichu** is Polished's form name `PICHU_SPIKY_EARED_FORM`, so its pictures are the form's; the evolution block, the scaling and the Wonder Trade's refusal take it as they take the Wonder Trade's `SPIKY_EARED`.
- **The visitors' homes**: (16, 10) walking along the south fence, (18, 9) and (20, 9) walking up and down, so none walks into the gate, the gate's inner cell or the honey tree's front. The lot's Pokemon at (19, 11) moved to (12, 16), on the path south of the field.
- **The shiny is drawn on arrival**, so the pen's icon shows it in the species' shiny colours (Polished's per-species overworld icon colours; a form has the species' colours). Shininess, the perfect DVs and the hidden ability go on through `Identity.state.wildBonus`, applied after the DexNav chain (which sets the seam instead of wrapping it).
- **Missed parts of the day**: at most three arrivals are made, the last three, since older ones would have been pushed out anyway.
- **The sign** (PR 2, mock approved at 09:42 UTC): it stands in the grass west of the gate, at (13, 10), read from the gate's path. The common ones are two rows, morning and day and night, since they change with the hour; the stages follow. The footer names the Pokemon under the cursor and gives the chances; the pen's level joins it with PR 3.
- **The levels' looks** (PR 3) are the approved mock's, as 33 cart blocks from $104 (the sign took $103), put in when the yard is entered. The gate keeps its ground at every level (the mock had grass there). PEN II's tall grass has floor collision. The sign's footer names the level ("PEN II  Rare 20%  Shiny 1/32"). PEN III needs Red, as the upgrades' `red` milestone (`save.gleamingRedBeaten`).
- **No milestones for PEN I-III** (2026-11-27, playtest): I could only buy one level and asked why the upgrades were locked when the visitors' species already follow the badges. They now need only their price and the level before; the six badges, the Hall of Fame and Red in decision 13's table no longer apply.
