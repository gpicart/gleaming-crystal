# Plan: the text box as a card, with the speaker's name on a tab

Written 2026-11-17 from a brainstorm. I asked to modernize the message text box as the START phone, the Pokégear, the Pokédex and the bag were, and to check what it implies, since the box is used in many places. The brainstorm offered a new frame only, a card with a name tab, and a dark translucent bar; I chose **the card with the name tab** (12:11 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at bd003bf (gen1recomp v0.4.7, Polished Crystal 3.2.3). It reuses the small font of `pokegear-phone-plan.md` (`ui/SmallFont.lua`) and the dark bar's colour of `phone-menu-plan.md`.

## Where we are

Three shots of the running cart: a line of Lyra's, a yes/no question, a battle message. The frame is Polished's (the FRAME option), drawn from font tiles on a white rectangle.

Where boxes are drawn, counted on the pinned engine:

| What | Where | How many |
| --- | --- | --- |
| The dialogue box | one class, `src/render/TextBox.lua` | pushed from 60 engine files |
| Every bordered box (yes/no, lists, marts, the PC, the battle boxes) | one function, `Font.drawBox`, reached straight or through `Chrome.box` / `Chrome.paletteBox` | 223 calls in 88 engine files, 24 in the cart |
| The battle message box | `BattleState`, through `Chrome.paletteBox` | 1 |
| Six menus with a text box of their own (Mart, Day-Care, Trade, Mail, Mailbox, Held Item) | through `Chrome.box` | 6 |
| The cart's tile screens, which paint the frame from Polished's frame tiles | Party, Guide, EV editor, Relearner, Arcade board, starter list and others | 11 |

So the frame has one funnel, and the cart's tile screens are the only ones outside it.

What does not change, and why:

- **The font, the two lines and the box's place and size stay.** The ROM's 6913 texts are broken by hand for 18 columns and two lines. A smaller font or a third line would leave the box half empty unless every text were re-flowed, and it would read worse.
- **The ROM does not say who speaks.** 603 texts (9%) start with a name and a colon ("Lyra: ", "Elm: "; 168 different names), and 35 change speaker at a paragraph. Trainers are known by their class and name. Everyone else (most people in towns, signs, the game's own messages) has no name anywhere.

## What the player gets

- **Every box is a card**: white, rounded corners, a thin navy outline and a soft shadow, with the world showing at the corners. The dialogue box, yes/no, the lists, the marts, the PC and the battle boxes change together.
- **The speaker's name on a navy tab** over the box's top left corner, in the small font, when the game knows it: the texts that start with a name (the name leaves the text and goes to the tab) and the trainers' lines ("Youngster Joey"). No tab for anyone else.
- **The picked row of a yes/no box is highlighted**, with the cursor kept.
- **A blue "more" arrow** in place of the black one.
- **Text speed gets Instant**, next to Fast, Mid and Slow.

The mock-ups are drawn over real shots at the game's resolution with the ROM's font and the cart's small font.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **The card goes on every box, not only the dialogue box.** A new dialogue box next to old yes/no and mart boxes would look half done, and the funnel makes it one change.
2. **Polished's frames stay in Options.** FRAME gets a first value, "Gleaming", the default: the card. The numbered values draw Polished's frames as today. The name tab and the yes/no highlight show with any frame.
3. **Who gets a tab**: the 168 names that start a text, the player and the rival when a text starts with theirs, and trainers (class and name) on their before, win and after-battle lines. When a text changes speaker at a paragraph, the tab changes with it.
4. **No hand-written table of names for the rest.** Naming the people of every town is writing, not porting, and "Lass" or "Fisher" over a box adds little. It can be its own plan later.
5. **No tab on phone calls.** The caller's box at the top of the screen already says who is calling.
6. **No tab on battle messages.** A trainer's line inside a battle (the loss line) gets the tab only if the box that prints it is the dialogue class; checked while coding.
7. **The text does not move.** Both lines stay on the pixels they are on today, so nothing re-flows. A line that loses its "Lyra: " is just shorter.
8. **The arrow blinks as today**, only blue. No bounce.
9. **No dark variant.**
10. **Three PRs**, the card first.

## Design

### The card

- A new `ui/BoxCard.lua` wraps `Font.drawBox` (through `Patch`): with FRAME on "Gleaming" it draws the card in the box's tile rectangle (the rounded fill, the 1 px outline in the phone bar's navy, a 1 px shadow under and to the right, all inside the rectangle), and with a Polished frame it calls the engine's function. The `fill` argument (the Pokégear's cream paper) is the card's fill.
- `Chrome.paletteBox` calls `Font.drawBox` with the palette shader on. The card is drawn with the shader put aside and the palette's own colours (colour 0 the fill, colour 3 the outline), so a screen that tints its boxes keeps its tint. This is the first thing checked in PR 1, with the battle box and the Pokégear call box.
- The corners are clear, so the two or three pixels under each corner show. Over the world that is the point; over a white screen nothing shows. Boxes drawn over another box's edge are looked at in the shots (the battle menu over the message box, the mart's boxes) and get a square corner where two cards meet if it looks wrong.
- The cart's 11 tile screens read `save.options.frame` to load Polished's frame tiles. For "Gleaming" they load one more set, drawn by the cart: the card's outline as eight tiles (`ui/BoxCard.lua` builds them), so those screens need no new drawing code. The screens already redrawn as apps (Pokégear, phone, bag) have no frame and do not change.
- `save.options.frame`: "Gleaming" is stored as 0, Polished's frames keep their numbers, a new game starts on 0. The Options row is the engine's FRAME row with the value's range and label wrapped by the cart (`Options.lua`).
- The "more" arrow: `TextBox.draw` is already wrapped by the cart (`ui/ItemIcon.lua`); `BoxCard` wraps it once more to draw the arrow in blue over the engine's on "Gleaming".
- Wide screens and 3D: the box is 160 px wide in the middle of the view and anchored to the bottom, as today. It is not stretched.

### The name tab

- A new `ui/SpeakerTab.lua`.
- **Names in the text**: a wrap of `TextBox.new` reads the text before it is paginated. A text that starts with a name, a colon and a space loses the prefix and the box keeps the name (`box.cartSpeaker`). The pattern is a capital, up to 12 letters with the ROM's name characters, or the player's or rival's token. A test sweeps every text of the ROM and lists the names found, so "Note: " on a sign is not taken for a person (a short deny list, written from that sweep).
- **Paragraphs**: a paragraph that starts with a name the same way changes the tab from that page on (`box.cartSpeakerAt[page]`), and loses the prefix.
- **Trainers**: a wrap of the script VM's `trainertext` (it holds `trainerObject`) arms the tab with the class and name for the box it pushes, the way `ItemIcon` arms an icon. The name comes from the trainer's record, as the battle's intro line builds it.
- **The tab**: a navy rounded tab, 12 px high, from x 7, over the box's top edge (4 px on the box, 7 over the world), the name in white in the small font. Drawn after the box in the wrap of `TextBox.draw`. A name too wide for the box is cut with the small font's `fit` and logged once.
- The six menus with their own text box and the battle box do not go through `TextBox` and get no tab.
- **The yes/no highlight**: a wrap of `ChoiceBox.draw` paints the phone list's highlight under the picked row, between the box and its labels.
- The drivers and tests that look for "Elm:" or another prefix in a box's text are found with a search and changed to read the speaker and the text (listed in the PR).

### Instant text speed

- `save.options.textSpeed` gets a fourth value, `INSTANT`; the Options row lists it first. A wrap of `TextBox.new` sets the engine's own `noLetterDelay` on the box when the option is on, so a page appears whole and still waits for A. Where the battle types its own text instead of using the dialogue class, it is checked while coding and listed if it cannot follow the option.

### Drivers and tests

- Unit tests (plain Lua): the prefix parser over every text of the ROM (the 168 names, the 35 paragraph changes, the deny list, no name wider than the box), the frame value's range, the Instant option.
- A new driver `textbox.lua`, with shots: a named line, a plain line, a trainer's line, yes/no, a mart, a battle message and menu, a phone call, the party screen (a tile screen), and the same with one of Polished's frames.
- No full battery during the playtest: the unit tests and the area's drivers per PR (`textbox`, `hud`, `items`, `cherrygrove`, the phone drivers).

## The PRs

1. **The card**: `BoxCard.lua`, the FRAME value "Gleaming" as default, the tile screens' frame tiles, the blue arrow, the driver with its shots.
2. **The name tab**: `SpeakerTab.lua` (prefixes, paragraphs, trainers), the yes/no highlight, the drivers that read prefixes.
3. **Instant text speed.**

## Shared with the battle HUD plan

A plan being written at the same time redraws the battle's HUD panels, menu and move list in 3D mode. This plan owns the message box everywhere, the battle's included: it keeps its place and size (the bottom 160x48). That plan reuses this card (colours and shape) for its boxes.

## Changes while coding

PR 1 (the card):

- **The options outlive a new game.** The engine keeps them in `options.lua`, not in the save, and its default FRAME is 1, so "a new game starts on 0" could not hold. The cart's first boot sets FRAME to Gleaming once (`options.gleamingFrame`); after that the row is the player's. This also moves an existing install (my) to the card.
- **The card's colours over a palette**: white paper and black ink (the usual box) give the card's own white and navy; a screen whose boxes are tinted keeps its paper as the fill and its ink as the outline; DMG and CLASSIC use their four shades.
- **The tile screens' frame tiles have no shadow**: a tile screen's palette has no colour for it. The outline sits where the drawn card's does (2 px in from the top and left, 4 from the right and bottom).
- **FRAME's value** reads "Gleaming", then "Type 1" to "Type 8", in the value column; the engine's ":TYPE n" line is not used.
- Two cards meeting (the battle menu over the message box) were left as two cards: they read as two buttons.

PR 2 (the name tab):

- **The sweep** (`tests/polished_cart_speakertab_test.lua`, with a cache): 165 names in 622 paragraphs, 16 changes of speaker at a paragraph (the plan's count of 603 and 35 counted differently: it took any "Word:" at a text's start). Not people, left out: the weekdays of the Week lists, "Leader" on the gyms' signs, "Streak", "Record", "Diary", anything with a digit ("1F", "Question 6"), a word that is not a capital ("Best floor") and a number after the colon ("Wins: 2"). Pokemon that "speak" ("Pidgey: Pijji!") keep their tab.
- **Trainers**: the tab is armed on `trainertext` (the seen, win and loss lines). The after-battle line most trainers say when talked to again is a plain `writetext` and has no tab: the VM does not say whose it is there.
- **The highlight** is the phone list's yellow, 12 px high, from 5 px inside the choice box's left edge to 7 px inside its right one.

PR 3 (Instant text speed):

- **The battle follows the option**: its messages type through `src/ui/gen2/Typer.lua`, as the marts', the Day-Care's and the start menu's lines do, and `Typer.delay` answers 0 on INSTANT. A typer given its own speed by its screen keeps it.
- **The card's fill is pure white**, not the mock-ups' 248 (a fix to PR 1, found by the battle HUD thread in 3D): the engine prints most boxes' text through the box palette, which paints white behind every string, and on a 248 card those showed as white rectangles.
- INSTANT is not written to a Crystal-format save export (`Gen2Save` knows FAST, MID and SLOW only); nothing in the cart uses that export.

## Story speakers

A follow-up after the three PRs (gpicart, 2026-11-18): the story's people get the tab even where Polished's text does not name them.

- **Polished's texts**: `tools/speaker_table.lua` writes `cart/runtime/ui/SpeakerNames.lua`, a table of text key to name (242 texts). It walks every script from every map's objects, coord events and scene scripts. A script run by talking to an object whose sprite is a story character (Lyra, the rival, Elm, Oak, Mom, Lyra's Dad, Kurt, Lance, Eusine, Bill, the sixteen leaders, the Elite Four, Red, Blue, Giovanni, the Rocket executives, Jessie and James, Buena, Mary, Daisy, Ivy, Westwood, Steven, Cynthia, Lawrence, Lorelei, Agatha, Matsumoto) starts with that name; a command that moves, turns or puts an emote over an object makes that object the speaker (nobody when it is anyone else). Left out: texts that name their speaker already, a text reached with two speakers, the narration ("{PLAYER} handed…", "{STRBUF} looks…"), the radio's broadcasts and the battles' win and loss lines. The tool's `OVERRIDE` fixes where the walk is wrong, each with its reason; the table was reviewed against the labels of polishedcrystal-3.2.3.sym (`luajit tools/speaker_table.lua <sym>` writes them as comments).
- **Names** as Polished's own prefixes spell them: "Elm", "Oak", "Ivy", "Surge". The rival's is the name the player gave him; before the player names him (New Bark and Cherrygrove) his tab reads "???".
- **The cart's own lines**: Cap and Laser (their battles' lines out of battle, their scenes, the summit and Lavender), the house's visitors, the Orange leaders and the leaders' rematches register their keys with `SpeakerTab.register`; a line with no key (shown with `Vm:showRaw`) is armed by its caller with `SpeakerTab.as`.
- **How it shows**: a wrap of the VM's `showText` arms the tab with the text's name for the box it opens, unless something armed it already (a trainer's `trainertext`). A prefix in the text still wins.
- Still without a tab: generic people, phone calls, the battle box, and lines a story character says from a script that only shows text (no object to tell who).
- Tests: `tests/polished_cart_speakers_test.lua` (with a cache, the tool must give the committed table); driver `speakers.lua` (Mom, Lyra's Dad, Cap and Laser at Ecruteak's gate, the rival's name).
