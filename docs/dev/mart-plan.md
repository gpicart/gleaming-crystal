# Plan: the marts, redesigned

Written 2026-11-17 from a brainstorm. The inventory of screens still in the old look put the marts next, after the party menu, the summary and Bill's PC boxes. The brainstorm offered the bag's cards with a price (A), a compact one-line list with a footer (B) and a shelf of icons with price tags (C). I chose **A** and asked that a TM says the move's name, on the card or in its description (18:42 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 3b4a5ea (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the bag's bar, cards and highlight (`ui/BagView.lua`, `ui/BagIcons.lua`), the small font (`ui/SmallFont.lua`) and the box card (`ui/BoxCard.lua`).

## Where we are

`ui/Mart.lua` paints Polished's buy screen over the engine's `MartMenu`: a "Bag × N" box, a money box, a blue column with the picked item's icon, four items in view and a description box. The engine keeps the model (the phases, the cursor, the scroll, the quantity, the clerk's lines) and that stays.

What is wrong with it:

- **Four items in view**, two tile rows each, in marts that sell 5 to 13 things (most 9 to 12). A long name runs into the price under it.
- **One description at a time**, in a box that takes a third of the screen.
- **Nothing says what you cannot afford** until the clerk refuses.
- **A TM is "TM17"**: the move's name only shows in the clerk's question, after picking it.
- **Selling already opens the new bag**, so Buy and Sell look like two different games.

## What the player gets

- **The bag's dark bar**: the shop on a pill at the left, your money in gold at the right (Battle Points at a BP counter).
- **Five cards**, the bag's: the item's icon, its name, its description in the small font, its price at the bottom right, how many you hold at the top right (a small bag and the count in blue, nothing at zero).
- **A price you cannot pay is red** and the name grey. The row can still be picked; the clerk answers as today.
- **A TM's card is named after its move**, with "TM17" at the top right and the move's description under it, as in the bag's TM pocket. A TM you own says "Owned" in place of its price.
- **"How many" is a panel**, for buying and for selling: the item, its unit price, the count with its arrows, the total, the money you will have after. Ten or more Balls say "+1 Premier Ball".
- **While selling, each card of the bag shows what the clerk pays for one.**
- Everything the marts do today stays: Buy / Sell / Quit, the clerks' lines, the question before paying, the TM counters' flow, the bargain shop, the candy shop, the Battle Point counters, the Premier Ball bonus.

The mock-ups are drawn at the game's resolution with Polished's icons and the cart's small font (`mart/mock.py`).

## Decisions

Say so to change one; merging this PR approves them.

1. **A TM's card: the move's name as the card's name, the TM's number at the top right in the small font, the move's description.** The same as the bag's TM pocket (`BagView.card`), so a TM reads the same in both. The clerk's question keeps "TM17 Protect will be ¥10000."
2. **An owned TM says "Owned"** on a green tag where the price was, its name grey. Picking it still gets "You already have that TM." A sold-out bargain says "Sold out" on a grey tag the same way.
3. **Five cards in view** in place of four. The list still does not wrap (as the ROM's).
4. **No Cancel row**, as in the bag: B leaves the list.
5. **How many you hold** is a small bag and the count at the top right, hidden at zero. At the candy shop it is the jar's count.
6. **The description's first line is the card's full width; the second stops before the price.** The lines sit one pixel higher than in the bag so the price clears them. Every description of 3.2.3 must fit (tested on the ROM run, as the bag's were).
7. **Unaffordable is red, not hidden and not blocked.**
8. **The quantity's ceiling is what you can pay for**, 1 at least and 99 at most, in every mart (today only the Battle Point counters do it). Up from 1 then lands on "as many as I can pay for". The keys do not change: up and down by one, left and right by ten.
9. **The quantity panel replaces the "How many?" line and its box**, over the lower half of the list, which is dimmed. The question before paying and the clerk's lines stay in the text box card.
10. **The Premier Ball line** shows from ten of a Ball-pocket item (`Mart.premierCount`); it is a hint of what the purchase already gives, not a new bonus.
11. **While selling, the price for one** is a tag on each card, where the CATCH RATE tag goes in a battle. Nothing on what cannot be sold (key items, HMs).
12. **The pill's name by the mart's kind**: "Poké Mart" for the standard dialog, and a short name each for the TM counters, the herb shop, the pharmacy, the bargain shop, the candy shop, the Battle Point counters and the rest of Polished's kinds. The pill's colour is blue, purple at the Battle Point counters.
13. **Buy / Sell / Quit stays** as the engine's menu over the map (already a card).
14. **No option to get the old screen back.** Polished's mart tiles and palettes stop being read (the cache still extracts them).
15. **Not in this plan**: a basket for several items in one payment (it would bypass the clerk's lines and the bonus, per purchase today), the bag's grid view in the mart, a TM's type and power on its card. Each can be its own brainstorm.
16. **Two PRs.**

## Design

### The buy screen

`ui/MartView.lua` (pure parts tested without LOVE): `MartView.cards(menu)` answers the five rows in view and `MartView.card(menu, entry)` what one shows: `{ name, corner, lines, price, tag, poor }`.

- **The bar**: 20 px, `BagView`'s. The pill at x 3: `BagIcons`' painter with a basket glyph (10x10, new) and the name in the small font. The money right-aligned at x 156 in the game's font, gold; it is `menu.cartMoneyText` when the mart has one (the Battle Point counters), trimmed.
- **The cards**: five rows of 24 px from y 21, `BagView`'s geometry and colours (`BagView.COLOURS`, `ICON_X`, `TEXT_X`, `RIGHT`). The name at y+1; the corner at y+2 in the small font; the lines at y+9 and y+16, wrapped with `BagView.wrap` at 121 px and then 76 px; the price right-aligned at y+16 in the game's font (`menu.cartPriceText` or the yen, trimmed); a tag in the price's place when there is one. The picked row in the phone list's highlight with the cursor, hollow while a question or a line is up.
- **The icon** is the code that finds it today (`ItemIcon.lookup`, the candy's from `candy_ui`), drawn at 24x24 on the card.
- **The model**: the engine's `VISIBLE_ROWS` is 4 and local, so `ensureVisible` is replaced with the same rule on five rows; `total` and `isCancel` are replaced as `ui/Pack.lua` does (no Cancel).
- **`ui/Mart.lua`** keeps `applyText`, `applyTm`, `applyPremier` and the wraps of `drawUnder` and `drawMoneyBox`, which now call `MartView`. `Mart.bagLine`, `boxLine`, `paletteAt`, the column and the tile constants are deleted with their tests. The mart no longer needs `martPals` or `PackInterfaceGFX` in the cache to draw.

### The quantity panel

- `MartView.quantity(menu)` answers `{ name, unit, qty, total, after, bonus, selling }`; `MartMenu.drawQuantityBox` is replaced, and the "How many?" text box is not drawn in the two quantity phases. The Battle Point counters' own `drawQuantityBox` wrap goes (the panel prints their points through `cartPriceText`).
- The panel is a card (`BoxCard`) at (8,78) 144x61 over the dimmed list: the icon and the name, "¥200 each", the count on a highlighted pill between two arrows, "Total" and the total at the right, "After" and the money after it under them, the bonus line in red.
- The ceiling: `offerToBuy` is wrapped to set `qtyMax = clamp(floor(money / price), 1, 99)`; `BPMart.maxQuantity` already is that rule and moves to `Mart` for all.
- Selling: the same panel over the bag, the total being what the clerk pays and "After" the money plus it. The low money box (`drawMoneyBoxLow`) is not drawn.

### Selling's price tags

`BagView.draw` already takes `ctx.rate` for a tag per card. `MartMenu:enterSell` builds the pack; the cart marks it (`pack.cartSellPrice = function(itemId) ... end`, half the item's price through `MartMenu.sellPrice`, nil when `canToss` is false) and `ui/Pack.lua` passes it as the tag when there is no CATCH RATE tag (there is none outside a battle).

### Tests and drivers

- Unit tests without the ROM: `MartView.card` for an item held and not held, an unaffordable one, a TM owned and not owned, a sold-out bargain, a candy, a Battle Point row, a twelve-letter name with a five-digit price; `MartView.cards` at the top, scrolled and with fewer than five rows; the replaced `ensureVisible`; `MartView.quantity` for buying, selling, the bonus at 9, 10 and 25 Balls; the ceiling at no money, some money and plenty.
- `tests/polished_cart_debts11_test.lua` loses its tile assertions; `tests/polished_cart_premier_test.lua` and `tests/polished_cart_bpmart_test.lua` stay, the latter updated for the shared ceiling and the panel.
- Drivers: `items.lua` (Cherrygrove's mart) and `bpmart.lua` with their key sequences updated for five rows and no Cancel; `screens.lua` takes shots of the buy screen, a TM counter, the quantity panel buying and selling, and the bag with its sell tags.
- No full battery while I am playtesting: the unit tests and those drivers.

## The PRs

1. **The buy screen.** `ui/MartView.lua`, the bar, the cards and every kind of mart on them (TM, bargain, candy, Battle Points), five rows, no Cancel, the tile code deleted. A zip for me.
2. **The quantity panel and selling.** The panel for buying and selling, the ceiling by what you can pay, the Premier Ball line, the sell tags on the bag's cards. A zip for me.

## Changes while coding

- **PR 1.** The buy screen's checks live in `cart/tests/drivers/debts11.lua`, the driver that already walked Cherrygrove's mart and Goldenrod's TM counter (the pill, the counts, no Cancel, five rows, a TM named after its move with "Owned"), not in `screens.lua`. It also builds every mart's card (95 items of 35 lists and the bargain shop) and checks that no description is cut. The second line's width is computed from the card's own price or tag, not a fixed 76 px, so a short price gives the description more room. The `drawMoneyBox` wrap went: the engine calls it only from the buy screen, which the cart now draws whole. The pill names: Poké Mart, TM Corner, Candy Shop, Herb Shop, Bargains, Pharmacy, Silph Mart, Adventurer, Stall, Bazaar, Exchange.
- **PR 2.** The panel's money line says "After ¥N" (the mock-up said "Left"); when the money is short (a price over what you have, the ceiling then being 1) it says "Short ¥N" in red, so the clerk's refusal is no surprise. The ceiling lives in `MartView.maxQuantity`; `BPMart.maxQuantity` calls it, and BPMart's own `offerToBuy` and `drawQuantityBox` wraps went. The small font gained "¥" for the panel and the sell tags. While the panel, a question or a clerk's line is over the bag, its cursor is hollow (`pack.cartHollow`). `debts11.lua` shoots the panel (the ceiling at ¥1000, ten Balls with the Premier Ball line on a stand-in Ball row, since Cherrygrove sells none), the bag's sell tags and the selling panel.
