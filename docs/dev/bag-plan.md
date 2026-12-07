# Plan: the bag, redesigned, with a HELD ITEMS pocket

Written 2026-11-17 from a brainstorm. I asked to modernize the bag as the Pokégear, the START menu and the Pokédex were, and to add a pocket for the items that are equipped. The brainstorm offered cards, a compact list and an icon grid; I chose **the cards, with the grid as a second view the player can switch to** (11:57 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 312787a (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the small font of `pokegear-phone-plan.md` (`ui/SmallFont.lua`) and the app tiles of `phone-menu-plan.md` (`ui/PhoneIcons.lua`).

## Where we are

The bag is the engine's `PackMenu` with Polished's art painted over it (`ui/Pack.lua`): Polished's six pockets (Items, Medicine, Balls, TM/HM, Berries, Key Items), five items in view on two tile rows each, the bag's picture, the picked item's icon and a description box.

What is wrong with it:

- **Half the screen says little.** The bag's picture and the description box take more room than the list, and only the picked item's icon and description show.
- **Long names run into the quantity** ("Super Potion" over its "x 3").
- **The Items pocket is a drawer for everything.** Polished has 162 items that live there and room for 75. 88 of them are held items, mixed with Repels, stones, Nuggets and mail. START's sort by Type (`ui/PackSort.lua`) only puts them first.
- **It does not look like the screens around it** since the phone, the Pokégear and the Pokédex were redrawn.

Checked for the new pocket (Polished's `data/items/attributes.asm`): none of the 88 items with a held effect can be used from the bag, in the field or in battle. No item would belong to two pockets.

## What the player gets

- **A bar of seven pockets** in the START phone's style: coloured tiles, the open pocket a wider tile with its name. Left and right change pocket, as today.
- **A new pocket, HELD ITEMS**, second in the bar: every item whose only use is being held by a Pokémon. Berries keep their pocket.
- **Cards, the default view**: five items in view, each with its icon, its name, its quantity and its whole description in the small font. No description box, no bag picture.
- **Grid, the other view**: eighteen icons in view with the quantity on a badge, and the picked item's name and description under them.
- **START > View** switches between the two, in the menu that already sorts the pocket. The view is remembered in the save and is the same for every pocket.
- A, SELECT (move an item) and the submenus (Use, Give, Toss, the quantity, yes/no) work as today, in both views, in the field and in battle.

The mock-ups are drawn at the game's resolution with Polished's item icons and the cart's small font; the pocket tiles' drawings are a first draft.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The pocket is called HELD ITEMS, not BATTLE ITEMS.** In the official games "Battle Items" is the pocket of X Attack, Dire Hit and Guard Spec., which here stay in Items.
2. **What goes in it**: the 88 items with a held effect, plus the items that only work held but that Polished's table does not mark (Everstone, Exp.Share, Lucky Egg, Soothe Bell, Light Ball, Leek, Thick Club, Lucky Punch, Armor Suit; the list is checked against the cart's held-item code while coding). The items a Pokémon holds to evolve (Dragon Scale, Upgrade and the like) stay in Items with the stones. Mail stays in Items.
3. **No pocket is ever full.** Polished's rooms (75 items, 37 medicines...) go: each pocket holds every item that can live in it. Nobody enjoys "The bag is full", and with the split the limit protects nothing.
4. **In the grid, left and right move over the icons, and change pocket at the row's ends** (left on the first column, right on the last). The grid needs the two keys; the other way is a key only for pockets, and the game has none spare.
5. **No Cancel row.** B closes the bag, as on the phone's lists. A Cancel card or a Cancel icon would be the only row that is not an item.
6. **"(Hold)" is cut from the descriptions inside HELD ITEMS**, where it says nothing. The texts are Polished's otherwise.
7. **Give from the party opens the bag on HELD ITEMS.** Left and right still reach the berries and the rest.
8. **TM/HM cards**: "TM01 DynamicPunch" on the name's line and the move's description under it, as the pocket shows today. Type, power and accuracy on the card are not in this plan.
9. **The bag's picture by gender goes.** It is Polished's art and it is the cost of the room; nothing replaces it.
10. **No option to get the old bag back**, as on the other redrawn screens.
11. **The held pocket lists only what is in the bag**, not what the party is holding. Showing the equipped items there, to take or swap them, is the idea with the most value for this pocket and also the one with the most new behaviour (rows that are not bag rows, their own submenu); it gets its own plan after this one is played.
12. **Three PRs**, the pocket first.

## Design

### The pocket

- `Items.lua`: a seventh pocket id `HELD` in `Items.POCKET_ORDER` after `ITEM`, label "HELD ITEMS", `Items.POCKET_NAMES.HELD = "Held Pocket"` for the "put it in the..." line. An item's pocket is `HELD` when Polished's is `ITEM` and its `heldEffect` is not `HELD_NONE`, or when it is in `Items.HOLD_ONLY` (the nine of decision 2). `PackSort`'s held group reads the same test, from one function (`Items.isHeld(def)`).
- `Items.NEW_POCKETS` gets `HELD` as it has `MEDICINE` and `BERRIES`, so `PackMenu:rebuild` shows its counts. Every place that names the six pockets is found with a search for `BERRIES` and listed in the PR (the marts' sell list, `Bag.capacity`, `ui/Pack.lua`'s `POCKETS`, the tests).
- `Bag.capacity` answers the number of items of the pocket (decision 3); `Items.CAPACITY` goes.
- `PackSort`: the Items pocket's Type is evolution items, then the rest; HELD ITEMS offers Name and Qty.
- PR 1 keeps today's screen: the strip has no seventh name, so until PR 2 the HELD pocket shows the Items pocket's strip and picture with the plaque "HELD" (as MEDICINE and BERRIES did before Polished's art went in).

### The screen

A new `ui/BagView.lua` draws the bag in pixels; `ui/Pack.lua`'s wrap of `PackMenu.drawPanel` calls it in place of the engine's panel, and `Pack.lua`'s strip, picture and palettes are deleted with their cache reads (`pack_ui`'s left column). The engine keeps the model: the rows, the cursor, the scroll, the pockets, the submenus and every action.

- **The bar**: 20 px, the START phone's dark bar. Seven 14 px tiles; the open pocket's is 58 px with its name in the small font. The drawings are `ui/PhoneIcons.lua`'s format, in `ui/BagIcons.lua`, one colour per pocket. The longest name, "Held items", fits.
- **Cards**: five rows of 24 px from y 21. The item's 24x24 icon (`ui/ItemIcon.lua`, already used for the picked item), the name in the game's font, the quantity at the right on the name's line ("x3"; none on key items and TMs), the description wrapped to two lines of the small font. The picked row is the phone list's highlight with the cursor. Polished's longest names (12 tiles) fit on the line next to "x99".
  - Five rows is the engine's `VISIBLE_ROWS`, so its scroll is used as it is.
- **Grid**: six columns by three rows of 26 px cells, the icon in each, the quantity on a badge when it is over 1, the picked cell with the phone's cursor outline. Under it the picked item's name, quantity and description.
  - The cart replaces `PackMenu.ensureVisible` and `stepCursor` while the grid is on: the scroll moves by rows of six, up and down step six, left and right step one and change pocket at the row's ends (decision 4).
- **No Cancel row** (decision 5): `PackMenu.total` is wrapped to the number of rows (at least 1, so an empty pocket has a cursor and says "Empty"), and `isCancel` to false.
- **Messages and menus**: the engine prints its messages ("Threw away...", "This isn't the time...") in the description box. With no box, the cart draws the engine's text box over the bottom of the list only while a message is up; the submenu, the quantity and the yes/no boxes are the engine's and are drawn over the view as today.
- **SELECT's move**: the row being moved keeps the engine's hollow cursor in cards; in the grid its cell has a dashed outline.
- **The view**: `save.gleamingBagView` ("cards" or "grid", default cards). `PackSort`'s menu gets a row "View" before "quit" in every pocket (the TM/HM pocket, which has no sort menu today, gets "View" and "quit").
- **Descriptions**: the item's, or the move's for a TM (`TmPocket.lua` already puts them on the records). `BagView.describe(def, pocket)` joins the lines, cuts "(Hold)" in the held pocket and wraps with `SmallFont.fit`. A description longer than two lines is cut in cards and logged once, so the audit finds it; the grid has three lines.
- **Battle and the catching lesson** use the same screen (`opts.battle`, `opts.tutorial`). How the lesson reaches the Balls pocket (by id or by presses) is checked first in PR 1, since a pocket now sits in between.
- **Give** (`opts.give`): opens on `HELD` (decision 7).

### Drivers and tests

- Unit tests without the ROM: `Items.isHeld` over Polished's table (88 plus the nine, no berry, no X item); the seven pockets' order; the rooms; the grid's cursor at every edge and in a pocket with 1, 6, 7 and 19 items; the scroll by rows; `total` without Cancel on an empty pocket; `describe` with and without "(Hold)" and with a three-line text; the bar's layout for each open pocket.
- `tests/polished_cart_pack_test.lua` and `polished_cart_items_test.lua` updated: the strip's tests go with the strip; six pockets become seven.
- `cart/tests/drivers/items.lua`: the pack opens on MEDICINE, right reaches BERRIES in one more press; a held item given by script lands in HELD; screenshots of both views. Drivers that press through pockets by count are moved to a helper `L.packPocket(game, pack, id)`.
- No full battery while I am playtesting: the unit tests and the drivers that open the bag (`items`, `balls`, `qol`, `candyjar`, `goldcap`, `wings`, `garden`), plus `helditems`, `berries` and `market`.

## The PRs

1. **The pocket.** `HELD` in `Items.lua`, the rooms, the sort, Give opening on it, the driver helper. Today's screen.
2. **The cards.** `ui/BagView.lua`, `ui/BagIcons.lua`, the bar, the cards, no Cancel, the messages' box, the strip and the picture deleted. I see the seven tiles' sheet before it merges.
3. **The grid.** The second view, its cursor and scroll, START > View.

## Changes while coding

PR 1 (the pocket):

- **97 items in HELD ITEMS**, checked on a real cache: the 88 with a held effect and the nine of decision 2. The nine were checked against the cart's held-item code: Everstone (evolution, breeding), Exp. Share and Lucky Egg (experience), Soothe Bell (happiness), Light Ball, Leek and Thick Club and Lucky Punch (damage, critical hits) are read there by id. Armor Suit is read by nothing in the cart (Polished's armored Mewtwo form is not in); it goes in HELD all the same, as Polished's code treats it.
- **The rooms**: `Bag.capacity` answers the number of items registered in the pocket, never less than the engine's own room, counted once per items table. `Items.CAPACITY` is gone; `Items.POCKET_IDS` is the list of known pockets.
- **Give** opens on HELD when the caller names no pocket (the party's Give and the PC's boxes); the garden, which asks for the Berries, keeps them. The mart's Sell and the PC's Deposit are not Give and open as before.
- **The catching lesson** is not touched by the new pocket: the engine's tutorial pack throws the ball on A or B whatever pocket is open (`BattleState:openTutorialPack`, both callbacks are the throw), so the extra press to the Balls pocket changes nothing.
- **Sort by Type** in ITEM: evolution items, then the rest (the held group went with the pocket). The "(Hold)" cut and the cards are PR 2's.

PR 2 (the cards):

- **The tiles' drawings are 10x10**, not PhoneIcons' 16x16: the bar's tiles are 14 px high. `ui/BagIcons.lua` keeps PhoneIcons' format otherwise ('#' rows and a colour). I saw the sheet and said OK (12:15 UTC).
- **TM/HM cards** show the move's name on the name's line and the TM's number ("TM28") at the right in the small font, where the other pockets show the quantity: "TM28 DynamicPunch" in the game's font does not fit the line next to the icon.
- **Descriptions**: a word Polished cut over the two lines ("Poké-<NEXT>mon", "de-<NEXT>cent") is joined; a compound it broke at its own hyphen ("Fire-<NEXT>type", "gold-<NEXT>colored") keeps it (`BagView.COMPOUNDS`, from every item and move description of 3.2.3).
- **SELECT's move** does not draw "Where should this be moved to?": its box would cover the bottom two cards the cursor walks over. The moved card keeps a hollow cursor.
- **The scroll arrows** are in the cursor's column (top and bottom), clear of the names and the quantities.
- The picture by gender, Polished's strip and palettes, and their cache reads are gone from `ui/Pack.lua` (the cache still extracts `pack_ui`; dropping it is a cache format change, not worth one).

PR 3 (the grid):

- **Up and down** move a row of six. Up on the top row stays; down onto a shorter last row goes to its last cell; down on the last row stays (no wrap, as a grid of icons reads better without one).
- **Right on the last cell of a short row** changes pocket, like the last column: there is no cell further right.
- **While SELECT moves an item**, left and right stop at the row's ends instead of changing pocket (the engine's move cannot leave its pocket either). The moved cell has a dashed blue outline.
- **START's menu opens with any number of rows**, so View is reachable in an empty pocket or one with a single item (before, the sort menu opened only with two rows or more; Name and Qty on one row do nothing).
- The scroll arrows sit over the grid's middle column, under the bar and over the footer's rule.

After the plan (my playtest, 12:56 UTC: the catch rate was gone):

- **CATCH RATE** (`ui/CatchRate.lua`) drew over the old list's rows through `PackMenu.drawList`, which the cards no longer call. In a wild battle with CATCH RATE on, each ball now gets a dark tag in the cart's small font: on its card under the quantity (the description is narrowed to make room), on its grid cell's top right, and in the grid's footer. `CatchRate.forMenu` holds the old checks (the option, a wild battle, not the lesson, the Balls pocket); the small font gained `%` and `★`.
