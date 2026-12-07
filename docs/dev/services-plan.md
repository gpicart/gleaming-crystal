# Plan: the service screens, redesigned

Written 2026-11-17 from a brainstorm. The inventory of screens still in the old look left a last group that is the engine's plain Crystal, with no cart code over it: the Day-Care, the bedroom PC's decorations, the elevator, the mail, the Bank of Mom, the Bug-Catching Contest's comparison and the Battle Tower's menu. The brainstorm offered the four that are worth it plus a Day-Care card (A), the same plus the mail (B), and the elevator and the bank alone (C). Claude recommended A and argued against the mail (four screens a one-player game barely uses); I chose **B** (19:23 UTC), so the mail is in, and approved the plan as written (19:25 UTC). Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 7a978ae (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the bag's bar and tiles (`ui/BagView.lua`, `ui/BagIcons.lua`), the options' rows (`ui/OptionsView.lua`), the mart's panel (`ui/MartView.lua`), the party's card pieces (`ui/MonCard.lua`), the small font (`ui/SmallFont.lua`) and the box card (`ui/BoxCard.lua`). Nothing in the engine is edited: each screen keeps its model and input, and the cart replaces its `drawPanel`.

## Where we are

Since the text box became a card, every box these screens draw already has the card's frame. What is left is the layout, which is the Game Boy's:

- **The elevator** shows four floors at a time and only their numbers. Nothing says what is on a floor; the player learns the store by riding.
- **The Bank of Mom** is three lines in a box and a blinking digit. It accepts an amount you do not have, and Mom then refuses.
- **The contest's comparison** is two boxes of text on a white screen: a name, a level, "HEALTH". No picture of either Pokémon, and a yes/no whose "yes" means "throw away the one in stock".
- **The decorations** are a column of words over the bedroom. Nothing says what is set up now until you pick it.
- **The Day-Care** has no screen of its own: it is the text box, a yes/no and the party menu, all already in the new look. What it lacks is information: who is in, how much they grew and what it costs are spread over four lines of talk and two people.
- **The Battle Tower's menu** is Crystal's level picker (`BattleTowerRoomMenu`). Polished's Tower does not ask for a level and the cart runs it with the party menu (`TowerChallenge.lua`); nothing in the cart opens this screen. PR 1 confirms it on the ROM run and writes the answer here.
- **The mail** is four screens. The letter is a plain box the size of the screen (the stationery's art is not in the cache). The keyboard is the old naming screen's cousin, ten columns of bare letters. The bedroom PC's mailbox lists four authors at a time and not a word of what they wrote. The READ / TAKE / QUIT menu over the party is a box, already a card.

## What the player gets

- **The elevator**: every floor on one screen, each with its number on a button and a few words on what is there. The floor you are on is green and says "Here".
- **The Bank of Mom**: a panel over the room, as the mart's "how many": what is saved, what you hold, the amount as six cells with arrows on the picked digit, and what both will be after. The amount stops at what can really move.
- **The contest**: the two Pokémon side by side on cards with their pictures, "In stock" and "Just caught", the same facts as today (name, gender, level, max HP), and two buttons that say what they do: Switch and Keep.
- **The decorations**: the bag's bar and the options' rows. Each kind shows how many you own and whether one is set up; the footer names it. In a kind's list the one in the room has an "In room" tag.
- **The Day-Care**: while the man or the lady talks, a card at the top shows both Pokémon in their care: level, levels gained, the fee to take each back, and how they get along when there are two.
- **The mail**:

  a letter is a sheet of paper on the stationery's colour, with who wrote it and who holds it; the mailbox is the bag's cards, each with the author and the start of the message; writing a letter is the naming screen's keys, ten across, with the letter's two lines over them.
- Every rule stays: the floors and where they lead, the bank's limits, the contest's judging, the decorations' sides and "put it away", the Day-Care's talk, prices, eggs and refusals, the mail's questions (send to the PC, lose the message) and its ten-letter mailbox.

The mock-ups are drawn at the game's resolution with Polished's pictures and the cart's small font (`services/mock.py`).

## Decisions

Say so to change one; merging this PR approves them.

1. **One file per screen under `ui/`** (`ElevatorView`, `BankView`, `ContestView`, `DecorView`, `DayCareCard`, `MailView` for the mail's three), each replacing the engine screen's `drawPanel` (and `drawWidescreen` where it has one) through `Patch.wrap`. The engine's `update` is not replaced except where a decision below says so.
2. **The elevator lists every floor, no scroll window**, in rows of 17 px (seven fit; a longer list scrolls by pixels as the options do). The order is the script's, as today.
3. **What is on each floor is the cart's own short text**, keyed by the destination map (`Floors.lua`: "TMs", "Medicine", "Service counter"...). It is not the ROM's directory sign: that text is Polished's and stays out of the repository, and reading it from the cache would give lines too long for a row. A floor without an entry shows only its number.
4. **Picking the floor you are on still closes without a ride**, as the ROM does; the row is grey so it reads as "nowhere to go".
5. **The elevator becomes a full screen** (opaque): the cabin behind it is four tiles of wall and the list needs the width.
6. **The bank's panel stays over the room** (not opaque), a card at (8,14) 144x115 with Mom's sprite on its bar and "Deposit" or "Withdraw" on a tag.
7. **The bank's amount is capped**: at what you hold (and at what the account can still take) for a deposit, at what is saved (and at what you can still carry) for a withdrawal. The cart clamps `menu.amount` after the engine's `update`. Mom's refusal lines can no longer be reached from the panel; they stay in the script. The keys do not change.
8. **The contest's cards show what the ROM shows**: name, gender, level, max HP, plus the picture and the header. No stats, no score, no hint of which one the judges prefer; that would change the contest.
9. **Switch / Keep replace Yes / No on that screen.** Same model: the cursor starts on Switch (the ROM's YES), B is Keep. The labels are the cart's.
10. **The decorations' screen becomes a full screen** with two levels, as the engine's menu has: the kinds, then one kind's list. No Exit or Cancel row (B goes back, as in the bag); "Put it away" stays as the list's last row. The right / left side question for ornaments stays a box over the list.
11. **The Day-Care's card is new information, not a new flow.** It is drawn at the top while `DayCareMenu` is up (not while the party menu covers it), for the man, the lady and the house's Day-Care (`HouseDayCare.lua`). It reads `Breeding.side`, `levelGrowth`, `retrievePrice` and the compatibility the cart already computes (`DayCare.lua`), in three words at most ("They get along"). An empty side says "Empty". Outside, at the egg handover, there is no card.
12. **The letter is a sheet, not the ROM's stationery.** The ten stationeries' art is not in the cache and extracting it is the engine's work; each mail item gets a paper colour and its bag icon on the sheet. The message keeps the ROM's two lines of sixteen in the game's font; the author is signed at the bottom right; the holder (mini and name) under the sheet when the letter is read from the party. A, B or START close it, as today.
13. **The mailbox is the bag's cards**: the mail's icon, the author, the message's first words in the small font, five in view (four today), "3/10" in the bar. A opens the engine's READ MAIL / PUT IN PACK / ATTACH MAIL / CANCEL box over the list, untouched. The mailbox becomes a full screen.
14. **Writing a letter uses the naming screen's keys and buttons** (`ui/Naming.lua`'s key painter, shared), on the mail's own board: ten columns by five, the ROM's two cases read at run time as the engine does. The engine's input stays whole: the cursor's wraps, SELECT for the case, B deletes, START parks on END, and a full letter still needs END.
15. **The READ / TAKE / QUIT menu over the party is not redrawn**; it is a card already and sits on the new party menu.
16. **The Battle Tower's menu is not touched.** If PR 1 finds a way to open it on Polished's ROM, that goes to me before anything is drawn.
17. **No option to get the old screens back**, as with the other redesigns.
18. **Four PRs**, the mail last: it is the least seen.

## Design

### The elevator (`ui/ElevatorView.lua`)

- `ElevatorView.rows(menu)` answers `{ floor, label, here, picked }` per floor; pure, tested without LOVE.
- The bar: the bag's, a steel tile with an up/down glyph and "Elevator"; "Now on 1F" at the right in the small font.
- A row: the floor's name in the game's font on a 34x13 pill (navy, green for the current floor), the label in the small font at x 50, "Here" right-aligned on the current floor. The picked row has the list's highlight and cursor.
- `ElevatorMenu.isOpaque` becomes true for the cart; `scrollFor` is not used when the floors fit.

### The Bank of Mom (`ui/BankView.lua`)

- `BankView.model(menu)` answers `{ kind, saved, held, digits, position, afterSaved, afterHeld, limit }`.
- The panel is a `BoxCard` with a navy bar; the two amounts in the game's font right-aligned; the six cells 11x14 with the picked one highlighted between two orange arrows; "After" with both results in the small font.
- The cap: `BankOfMom.update` wrapped, `amount = min(amount, limit)` after the engine's step; `limit` as decision 7.
- The engine's blinking square is not drawn.

### The contest (`ui/ContestView.lua`)

- `ContestView.cards(menu)` answers the two cards `{ header, species, name, gender, level, maxHp }`.
- The bar: a green tile with a net and "Bug Contest"; the Park Balls left at the right (`BugContest`'s state).
- Two cards of 76x91 at x 3 and x 81, y 23: a header strip (navy "In stock", orange "Just caught"), the 56x56 front picture through the code the party's card uses (`MonCard`), name and gender, level, "Max HP".
- The question strip from y 117: the ROM's question in the game's font and the two buttons, the picked one highlighted. `drawYesNo` is not drawn.

### The decorations (`ui/DecorView.lua`)

- `DecorView.kinds(menu)` answers `{ label, owned, placed }` per category; `DecorView.items(menu)` `{ label, inRoom, putAway }` per row. The placed decoration of a kind comes from `Decorations.state`.
- Rows of 15 px, the options' geometry and colours. A kind's tile is coloured when one of it is set up, grey when none; the count and "›" at the right. The footer (from y 128): "In the room" and the placed one's name, or "Nothing"; in a list, what picking the row will replace.
- The model: `buildCategories` and the list's rows lose Exit and Cancel as `ui/Pack.lua` does for the bag; B is the way back.
- `ui/HouseDecorMode.lua` (the house's own decorating screen) is not changed here; its picker can take `DecorView`'s rows in a later PR if I want the two to match.

### The Day-Care's card (`ui/DayCareCard.lua`)

- `DayCareCard.model(save, data)` answers `{ man = { name, species, gender, level, grown, fee } | nil, lady = ..., bond }`.
- A card at (3,3) 154x47: a navy bar with an egg glyph, "Day-Care" and the bond on a pink pill; two halves, each with the mini, the name, "Lv21 +3" (the gain in green), who holds it and the fee.
- Drawn from a wrap of `DayCareMenu.drawPanel` when the side is not "outside" and at least one side holds a Pokémon.

### The mail (`ui/MailView.lua`)

- `MailView.sheet(entry, holder)` answers `{ lines, author, paper, icon, holder }`; `MailView.cards(menu)` the mailbox's rows in view `{ author, preview, icon, picked }`; `MailView.board(menu)` the keys, the field's two lines and the next slot. All pure.
- The letter: the bag's bar with a pink tile, "Mail" and the stationery's name; a white sheet at (6,27) 148x93 on the paper colour, ruled lines, the message at the ROM's two lines, "From" and the author right-aligned, the item's icon at the sheet's bottom left. `MailRead.drawPanel` and `drawWidescreen` replaced.
- The mailbox: `BagView`'s card geometry (24 px rows from y 21). The engine's four-row window (`VISIBLE_ROWS`, local) is replaced by the same rule on five rows, as the mart's was. `MailboxMenu.isOpaque` becomes true; its submenu, text box and yes/no are drawn by the engine over the cards.
- Writing: the field is a card at the top with the holder's mini and two lines of sixteen 8 px cells (an orange underline on the next slot, grey on the rest); the board is 10x5 keys of 13x12 at a 15x14 pitch from (6,57); the three buttons ("SEL lower", "B Del", "START End") are the engine's bottom-row targets. The key and button painters move out of `ui/Naming.lua` into functions both screens call; the naming screen's look does not change.

### Tests and drivers

- Unit tests without the ROM, one file per view: the rows of a seven-floor and a three-floor elevator, the current floor, a floor with no label; the bank's model and cap for a deposit and a withdrawal at no money, some and the 999999 ceilings; the contest's two cards and the buttons' mapping onto the engine's choice; the kinds with and without a placed decoration, a list with "Put it away", no Exit and no Cancel; the Day-Care's model with none, one and two Pokémon and each bond; a letter's sheet with one line, two lines and no author; the mailbox's cards at 1, 5 and 10 letters and its scroll; the board's keys in both cases and the cursor's place on the bottom row.
- Drivers: `goldenrod.lua` (the department store's elevator), `bedroom.lua` (the decorations, its key sequences updated for no Exit row), `housedaycare.lua` and the Route 34 Day-Care's driver for the card, the contest's driver for the comparison, the driver that reaches Mom's bank. `bedroom.lua` also opens the mailbox, and a mail driver (new) gives a letter to a Pokémon, writes it, reads it, sends it to the PC and attaches it back. `screens.lua` takes a shot of each.
- No full battery while I am playtesting: the unit tests and those drivers.

## The PRs

1. **The elevator and the Bank of Mom.** `ui/ElevatorView.lua`, `Floors.lua`, `ui/BankView.lua` and the cap. The check that nothing opens the Battle Tower's menu. A zip for me.
2. **The contest, the decorations and the Day-Care's card.** `ui/ContestView.lua`, `ui/DecorView.lua`, `ui/DayCareCard.lua`. A zip for me.
3. **Reading mail.** `ui/MailView.lua`: the letter and the mailbox. A zip for me.
4. **Writing mail.** The board on the naming screen's keys, the shared painters. A zip for me.

## Changes while coding

- **PR 1.** The Battle Tower's menu is unreachable: Polished's specials have no `BattleTowerRoomMenu` (159 specials read on the ROM run), so nothing opens Crystal's level picker; the driver checks it. The elevator keeps the script's order, so Goldenrod's list starts at B1F (the mock-up drew 6F first). Three lifts have floor lists: Goldenrod's store (seven floors), Celadon's (six) and the Rocket Hideout's (B1F, B2F, B4F, numbers only). The drivers are a new `servicescreens.lua` (opened from `World:openElevator` and `World:bankOfMomAmount`), not `goldenrod.lua`: no driver rode the lift, and `services.lua` is the house's services (phase 26). The bank's money signs are the game font's, as the mart's.
- **PR 2.** The contest's buttons also answer left and right (they sit side by side). The decorations keep the engine's flow; going back from a list puts the cursor on the kind it came from (the engine left it on the list's row). Its footer in a list says what picking the row does ("Replaces the Town Map.", "Asks which side it goes on."). The Day-Care's bond is Polished's four answers in at most three words ("Won't breed", "Not friendly", "They get along", "Very friendly"). A shared `ui/MonPic.lua` draws a front picture or a mini outside the party and the PC (the contest, the Day-Care, later the letter's holder).
- **PR 3.** The engine does not tell the letter who holds it; the sheet finds the holder through the party's mail menu underneath (reading from the PC's mailbox shows none). The mailbox is opaque only with letters in it: an empty one keeps the engine's "no mail" line over the room. A card's preview is cut with the small font's own "." (the mock-up drew ".."). The mailbox's submenu (READ MAIL, PUT IN PACK, ATTACH MAIL, CANCEL) stays the engine's, drawn over the cards.
- **PR 4.** The ROM's blank board cells are empty keys (they type nothing), not the naming screen's space bar. The case button says what SELECT switches to ("SEL lower" on the capitals, "SEL UPPER" on the small letters). The holder and the stationery come from the cart's PC push (`holder`, `item` in the opts) or from the party's held-item menu underneath. `Naming.box`, `Naming.key` and `Naming.button` are the shared painters; the naming screen's draw list is the same as before, item for item. The writing driver lives in `servicescreens.lua` (parts 9 and 10) rather than a new mail driver.
