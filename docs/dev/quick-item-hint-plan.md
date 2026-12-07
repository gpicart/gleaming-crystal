# Plan: show SELECT's item on the battle menu

Written 2026-11-27 from a brainstorm. I asked to make it visible in battles that SELECT has an item ready. The brainstorm offered a chip beside the Bag button and a small label riding over the Bag button; I chose **the chip beside Bag** (option A). No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at b03b011.

## Where we are

`cart/runtime/battle/QuickItem.lua`: on the battle's main menu, SELECT uses again the last item used from the bag in a battle (`save.gleamingLastItem`). A ball is thrown at once, a healing item asks which Pokémon. With none used yet, or none left, it says "No last item.". It is off in the catching tutorial and the Bug Contest.

Nothing on the screen says so. The only mention is the GUIDE's "Battle SELECT" entry, so a player either remembers it or never finds it. The module's header says the hint was skipped because the classic bottom box had no free row; that is no longer true (see "The classic HUD" below).

## What the player gets

- **A chip to the left of the Bag button** on the battle menu: a navy key cap that says SELECT, the item's name and how many are left. It is the cards' look (white card, navy outline, the small font).
- **Only when SELECT would do something.** No item used yet, none left in the bag, the tutorial, the Bug Contest, the Battle Tower and Trial Isle's locked bag: no chip.
- **It follows the bag.** After SELECT throws the last Ultra Ball the chip is gone on the next turn; after a Potion from the bag it says Potion.
- SELECT itself does not change: same item, same rules, same "No last item." when pressed with nothing.

The mock-ups are drawn over a real 3D frame on the game's pixel grid (5x at 720p) with the cart's small font.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **No item icon on the chip.** The first mock-up had a small potion; that was a placeholder. The game's item icons are 24x24 and the chip is 13 px tall, and halving pixel art looks bad. The name and the count are enough.
2. **Narrow windows.** At 16:9 there is room for one line. When the one-line chip does not fit between the left edge and the Bag button (4:3 windows with a long name), it becomes two lines, the key cap and the count over the name. When not even that fits, it is not drawn.
   
3. **The classic HUD in 2D gets it too**, inside the left half of the bottom box, which is empty on the menu. Same key cap, count and name.
   
4. **The classic HUD in 3D (BATTLE HUD: CLASSIC with the voxel mod) gets nothing.** The mod draws that HUD itself as black ink on glass, and it does not show the left half of the box. The default in 3D is the cards, which have the chip.
5. **SELECT keeps meaning "the last item used".** Picking the item by hand from the bag (as registering an item on the map) was considered: it never changes behind the player's back, but it needs a step nobody will take before the first battle. With the chip the player sees what SELECT holds before pressing it. To look at again if it bothers in the playtest.
6. **The word is "SELECT"**, as the GUIDE and the phone's pages write the key. No look-up of the player's own key binding.
7. **No option.** A chip that only shows when it is useful does not need a switch.
8. **One PR.**

## Design

### What to show

`QuickItem.hint(state)` returns `{ name, count }` or nil. It is nil unless the phase is `menu`, the bottom UI is visible, there is no message on the menu (the contest's), and SELECT would go through: `QuickItem.item(state.save)` is set, and the battle is not the tutorial, the contest, the Battle Tower or Trial Isle with the bag locked. The gates are read from the same places SELECT's own path reads them, so the chip never promises an item SELECT then refuses. The name is the item's display name as the bag writes it.

The Nuzlocke's, No Items' and Monotype's refusals happen on `useItem` with a message of their own; the chip does not try to predict them, except No Items, where the bag is closed for the whole battle and the chip is hidden.

### The cards (3D)

`ui/BattleCards.lua`:

- `BattleCards.quickChip(hint, room)`, pure, returns the list of draws and the chip's size: one line (13 px tall: key cap, name in ink, count in grey), two lines (22 px tall) when the one-line width is over `room`, nil when neither fits.
- `layout3d` gives the room: from the left margin to 4 px before the buttons. The chip is right-aligned against the Bag button, on the Bag row.
- `draw3d` captures it as its own layer (`cartQuick`) when the action is `menu`, and puts it with the buttons. The message box is not drawn on an empty menu, so nothing is under it.

### The classic HUD (2D)

`ui/Hud.lua`'s wrap of `drawBottom`: after the engine's draw, when the cards are off, the screen is 2D and `QuickItem.hint` is set, draw the key cap, the count and the name inside the left box (48 px of room; a name wider than that is cut with "…"). Black ink, the key cap in the box's own dark colour, so it follows the text box palette.

### Texts

- The GUIDE's "Battle SELECT" entry adds: "The battle menu shows which item."
- `QuickItem.lua`'s header drops the "Not done" paragraph.

### Drivers and tests

- Unit tests without the ROM: `QuickItem.hint` for no item, none left, the tutorial, the contest, a message on the menu, another phase; `BattleCards.quickChip` for a short name, the longest item name with a three-digit count, the two-line fall back and the no-room case; the 3D layout's room at 16:9, 4:3 and 160 px wide.
- `cart/tests/drivers/quickitem.lua`: no chip before the first item; the chip says Potion after a Potion from the bag; the chip is gone after the last Poké Ball is thrown. A shot of the classic box.
- `cart/tests/drivers/voxelbattle.lua`: a shot of the menu with the chip at 1280x720 and 1024x768, on my PC.
- The shots go to me before the PR merges. No full battery.

## Changes while coding

- **The classic box's name is not cut with "…"** but with SmallFont.fit's "." (the cart's small font cuts that way everywhere). The left part has 52 px, not 48: the menu's box starts at tile 8, so the left part runs to pixel 63. "Hyper Potion" (52 px) fits whole.
- **The count in the classic box** is left out when the key cap and it do not fit (never at 160 wide: "SELECT ×99" is 50 px).
- **The other locks** (Trial Isle's bag, No Items in a trainer battle) are read from Rogue.lua's and challenge/Runs.lua's state only when those modules are loaded (QuickItem.closed), so QuickItem does not load them.
- **The chip also waits for the intro slide**, as SELECT does.
