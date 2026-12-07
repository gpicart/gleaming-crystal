# Plan: honey that lasts the day, and a honey for each rare group

This plan comes from a brainstorm on 2026-12-07 (thread "Improve the pen's honey with types per group"). I asked for two things: the honey should last the whole day (the three visitors), and there should be different honeys to buy, one for each group of Pokémon that can come to the pen, with the starters as one group because they are few. Claude sent a proposal and a sketch of the menu; I answered at 09:30 UTC: a group honey must not need a Sweet Honey, and the rest is fine. Every change made while coding goes in "Changes while coding" at the end.

The work is one coding PR. There are no players yet, so nothing here keeps old saves working.

The plan is written on `main` at fef6531.

## What was checked before planning

- **The honey today** (`GardenPen.update`, `HoneyTree.lua`): `save.gleamingHouse.pen.honey` is a flag. It doubles the rare chance (`Pen.rareChance`, at most `Pen.RARE_MAX` 60) of the next arrival only, and that arrival clears it. A on the tree with Sweet Honey in the bag asks "Spread some Sweet Honey?" and takes one; with honey on it, A says it is still there. The tree wears its fruit while the honey is on.
- **The groups** (`Pen.STAGES`, the sign's rows): eight rare stages, each open from a point in the story: `start` (nine babies), `johto4`, `johto8`, `league` (the two Johto starters I did not choose), `kanto4` (the three Kanto starters), `kanto8`, `red`, `summit`. The common ones (`Pen.COMMON`) go by the part of the day.
- **The rare chance** (`Pen.LEVELS`): 10, 15, 20 and 30 percent for the base and PEN LVL 1 to 3; doubled by honey: 20, 30, 40, 60.
- **Sweet Honey is not sold anywhere.** It comes from Lyra's visits, from a lot Pokémon's find and from Honey Gather.
- **The cart has never added a bag item of its own**: every item is Polished's, entered in the engine by name (`Items.lua`). Seven new items would need icons, a pocket, the registry and the marts.
- **The prices around it** (PR #977): the house ¥10,000, PEN LVL 1 to 3 ¥10,000, ¥15,000 and ¥20,000.
- **Not checked:** how the tree's menu looks in the real game (the sketch is a drawing); whether the tree's sprite can show a colour per honey.

## Decisions

### How long it lasts

1. **Honey lasts the next three arrivals**, not until midnight. Three arrivals are a day, and honey spread at night is not lost at the day's change. Arrivals missed with the game off count (at most three come, as today).
2. **One honey at a time.** With honey on the tree, the menu shows which one and how many arrivals it has left. Choosing another asks first, then takes its place; the old one is lost, with no refund. Honeys never add up or mix.

### The honeys

3. **Sweet Honey is the plain one.** It does what it does today, for three arrivals: the rare chance doubled, a rare one from any open group. It is used from the bag, free, as today.
4. **Seven group honeys**, one per rare group, the two starter stages as one. Each is offered once its stage is reached (the Starter Honey from the Elite Four, with the Kanto starters joining its pool at four Kanto badges):

    | Honey | Group (`Pen.STAGES`) | Price |
    |---|---|---|
    | Baby Honey | `start` | ¥500 |
    | Meadow Honey | `johto4` | ¥1,000 |
    | Wild Honey | `johto8` | ¥1,500 |
    | Amber Honey | `kanto8` | ¥2,000 |
    | Starter Honey | `league` + `kanto4` | ¥2,500 |
    | Exotic Honey | `red` | ¥3,000 |
    | Summit Honey | `summit` | ¥3,000 |

5. **What a group honey does**: for its three arrivals the rare chance is doubled, as with Sweet Honey, and an arrival that is rare **always comes from that honey's group**. It is not a sure visitor: at the base that is one arrival in five, at PEN LVL 3 three in five (about two of the group a day). A sure one three times a day, with PEN LVL 3's shiny odds of one in six, would make the pen a shiny shop.
6. **A group honey costs money only.** It does not need or use a Sweet Honey (my answer at 09:30 UTC).
7. **The hidden ability, the perfect DVs and the shiny odds do not change**: they are the pen's level's and the stage's, as today.

### Where it is bought

8. **A menu on the honey tree**, with no new bag items. A on the tree opens a list in the extras' look: the bar with my money; a row per honey, Sweet Honey first with how many are in the bag (greyed at none), then the group honeys with their prices, a stage not reached as `???`; the footer names who the picked honey attracts and the rare chance it gives. A buys and spreads in one step, after a yes/no. The sketch is `miel-corral/mock-menu-miel.png` in the project files.
9. **CHEAP IMPROVEMENTS and CASUAL do not touch honey prices**: honey is a thing to use up, not an improvement.
10. **The sign's list** shows the honey on the tree: the footer's rare chance as today, and the group's row marked while its honey is on.
11. **The tree** wears its fruit while any honey is on it, as today.

## The work

One PR, `GardenPen.lua`, `HoneyTree.lua`, a new `ui/HoneyMenu.lua`:

- `pen.honey` becomes `{ kind, left }` (`kind` "sweet" or a honey's key, `left` arrivals); `Pen.update` takes one off per arrival and clears it at none.
- `Pen.HONEYS`: key, label, stages, price. `Pen.draw` takes `env.honey` as the kind: the doubled chance for any kind, and for a group honey the rare pool cut to its stages (if that pool is empty, because the game lacks the species, the whole rare pool).
- The tree's script opens the menu; buying checks the money, takes it and sets the record.
- **A shot of the menu from the real game goes to me before the code is finished** (my rule for UI changes).
- Tests: `polished_cart_gardenpen_test.lua` (three arrivals, the pool per honey, the starters' two stages, replacing), `polished_cart_honeytree_test.lua` (the menu's rows by progress, the money); the `gardenpen` and `garden` drivers buy a honey and see three arrivals.
- Docs, in the same PR: CHANGELOG, `docs/extras.md` (the pen and the honey tree), the GUIDE's "The honey tree" entry, Lyra's pen tip if it names the honey.

## Changes while coding

- **The menu's rows go in the story's order**, not the table's: Baby, Meadow, Wild, Starter, Amber, Exotic, Summit (the sketch's order). The groups not reached are then always the last rows. The prices are the table's.
- **The yes/no is the text box's**, after the menu closes (as the tree asked before): with honey on the tree it first says which one and how many visits it has left, and that the new one takes its place. Short of money or of Sweet Honey, the menu says so in its footer and stays open.
- **The sign marks the rows** of the group honey on the tree with `Honey` beside `Rare` (or `Hidden ability`); Sweet Honey marks none.
- **An old `honey = true` is no honey** (`GardenPen.honey`): there are no players yet.
