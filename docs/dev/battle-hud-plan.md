# Plan: a battle HUD of cards and buttons, for battles in 3D

Written 2026-11-17 from a brainstorm. I asked to modernize the battle HUD for the 3D map mode. The brainstorm offered the same HUD on solid cards, new cards and buttons, and plates floating over each Pokémon; I chose **the new cards and buttons** (12:22 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 90da1a6 (gen1recomp v0.4.7, Polished Crystal 3.2.3, Gmarc's Gen 2 Voxel Mod 1.0.19). It reuses the small font (`ui/SmallFont.lua`), the phone's app tiles and cursor (`phone-menu-plan.md`) and the text box's card (`text-box-plan.md`, PR #380).

## Where we are

Real shots, 1280x720, Route 30. With the 3D mode on, the mod stages the battle on the map and draws the HUD itself (`lib/GoldBattleHud.lua`): it asks the battle screen for its three layers (`drawEnemyHud`, `drawPlayerHud`, `drawBottom`), deletes every white pixel and lays the black ink that is left on panes of frosted glass.

What is wrong with it:

- **Hard to read.** Black ink on a translucent pane, over grass, flowers or a wall.
- **The panes do not fit Polished's HUD.** The shiny star hangs off the player's pane; `compat/VoxelBattle.lua` already nudges the HUD 8 px to hide the worst of it.
- **The move info box covers the player's Pokémon**, and the move list's empty left box covers the ground for nothing.
- **The message box is stretched** across the whole window, for two lines of 18 letters.
- **Game Boy frames on a 3D scene**, next to a phone, a Pokégear and a bag that no longer look like that.

## What the player gets

- **A card for each Pokémon**: a navy bar with the name, the gender and the shiny star; under it the level, the HP bar and, on the player's, the HP numbers and a thin line of experience. The status is a badge on the card's corner. Solid, so it reads on any ground.
- **Four buttons** for Fight, Pokémon, Bag and Run, in the same places and with the same keys as today, coloured like the phone's app tiles, the picked one with the phone's gold outline.
- **A move list that says more**: each row has a stripe in the move's type colour and its PP, so the four types and the four PP counts are in view at once; a navy tab over the list has the picked move's category, type, power and accuracy. Nothing covers the player's Pokémon.
- **The message box is the text box's card** (PR #380), 160 px wide in the middle of the bottom edge, not stretched.
- The battle's rules, texts, keys and timing do not change. The 2D battle screen does not change unless the player asks for it (decision 1).

The mock-ups are drawn over real 3D frames on the game's pixel grid (5x at 720p), with Polished's font and icons and the cart's small font.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **One HUD, not a 3D-only one.** The cards are drawn on the 160x144 grid and no piece is wider than 104 px, so the same code draws them in 2D. Option **BATTLE HUD: 3D / ALWAYS / CLASSIC**, default 3D (cards in 3D battles, Polished's HUD in 2D). Two HUDs that only work in one mode each would have to be kept in step forever; this way the 2D one is a setting away. PR 3 checks it in 2D and can be dropped if it does not look right there.
2. **The level goes under the name, not beside it.** A ten-letter name with gender and star fills the bar (the first mock-up had the level in the bar; it only fitted short names).
3. **The status is a badge on the card's corner**, as the Pokégear dock's bubbles, in Polished's status colours.
4. **"Pokémon" written out** on its button, where Polished has the two-tile PKMN sign. The Bug Contest's menu keeps its own labels ("Ball×20") on the same buttons.
5. **Button colours**: Fight red, Pokémon green, Bag orange, Run blue. The order is Polished's (Fight, Pokémon / Bag, Run).
6. **No glass.** The mod's frosted panes are not drawn under the cards. The mod's own HUD comes back with BATTLE HUD: CLASSIC.
7. **Stat tags, weather and the trainer's ball row move into the new look**: the stat tags as small pills under the enemy's card and over the player's; the weather icon on a round chip at the top middle; the six balls of a trainer's party inside a short card before the first send-out.
8. **What is not redrawn**: yes/no, the forget-a-move list, the level-up stats box and the party, bag and summary screens opened from battle. They are boxes, and they get the text box's card from PR #380 on their own.
9. **No effectiveness hint on the move rows.** The option EFFECTIVENESS already says it where Polished does; a mark on each row is a new feature, for another plan.
10. **Three PRs**, the cards first. This plan is coded after PR #380's first PR (the card), which it draws its message box with.

## Design

### The pieces

A new `ui/BattleCards.lua`, in two halves as `ui/Hud.lua`: pure layout functions that return lists of draws (checked without LOVE), and a drawer. Coordinates are GB pixels inside each piece's own box.

- **Enemy card**, 104x24: bar (12 px) with name, gender, star; body with the caught ball, "Lv5" in the small font and the HP bar to the card's end.
- **Player card**, 104x32: bar; body with "Lv30", the HP bar, "48/78" in the small font, right-aligned; a 2 px experience line along the bottom.
- **HP bar**: 5 px, dark track, green over half, yellow over a fifth, red under (Polished's thresholds, `Hud.hpPalette`); it follows the engine's chased HP (`hudHpPixels`), so it drains as today.
- **Status badge**: the three letters in the small font on Polished's status colour (`battle_ui.lua`), hanging 4 px over the card's top right corner.
- **Buttons**: four of 60x19, 4 px apart (124x42). Labels from `BattleState:menuLabels()`, with "Pokémon" for the second outside the contest.
- **Move list**, 150x44: four rows of 10 px. A 3 px stripe in the type's colour (`TypeIconPals`), the name, the PP ("20/20", grey unless picked). The picked row is the bag's highlight with the cursor; the row held for a swap keeps the engine's hollow arrow; a move with no PP or disabled is grey.
- **Move tab**, 124x15 over the list's top left: category icon, type icon, "Pow 60", "Acc 100" (what `Hud.moveInfoLayout` reads today, Hidden Power's type included).
- **Stat tags**: `ui/StatTags.lua` keeps choosing and ordering them; it gets a second set of cells for the cards.
- **Trainer's balls**: a 104x14 card with the six balls, in place of the Pokémon's card while `ballRows` is set.

Colours and shapes are the ones the phone, the Pokégear and the bag use (navy 32,36,56; card 248,248,248; highlight 255,232,160; radius 4; the text box's shadow), read from one place if PR #380 has put them in `ui/BoxCard.lua` by then.

### Where the cart draws them

- `ui/Hud.lua`'s wraps of `drawEnemyHud` and `drawPlayerHud` ask `BattleCards.on(state)` first (the option and `state:bgMode()`), and draw the cards in place of Polished's layout. The engine's state is read the same way (the cleared-HUD flags, `captureScreen`, `ballRows`, `caughtMarkerVisible`, `LevelDisplay`).
- A new wrap of `drawBottom`: in the phases `menu` and `moves` the cart draws the buttons or the list; in every other phase the engine's own runs (message, yes/no, forget list, stats box).
- In 2D the cards sit in the HUD's places: enemy at (0, 0), player at (56, 56), buttons and list in the bottom 48 px, right-aligned. The cards are 8 px wider than Polished's HUDs on each side; PR 3 checks them against every picture size.

### In 3D

- `compat/VoxelBattle.lua` replaces `GoldBattleHud.draw` (reached through the mod's `exports.lib`, as the back picture and the sprite provider already are) while the cards are on. The cart's draw captures the same three layers with the mod's own `capture`, and draws them as they are: no ink shader, no glass.
- **Layout** (GB pixels at the mod's whole scale, 4 px from the edges): enemy card top left; buttons or move list bottom right; player card right, 4 px over the bottom zone; message box and the engine's other boxes 160 px wide, centred at the bottom (`drawBottom(0)`, not the mod's extra columns). It holds from a 160 px wide window to 21:9.
- It returns the same layout record the mod's draw returns (`GoldBattle.lastHud`).
- **If the mod changes**: the replacement is installed only when `GoldBattleHud` has `draw` and `layout`; an error inside the cart's draw is logged once and the mod's own draws that frame and the rest of the battle. The player never loses the HUD.
- `VoxelBattle.PLAYER_HUD_DX` (the 8 px nudge) stays for BATTLE HUD: CLASSIC only.
- The mod's other battle modes (PLATFORMS, STADIUM A/B) go through the same `GoldBattleHud.draw`, so they get the cards too; the driver shoots PLATFORMS.

### The option

`battleHud` in `Options.lua`, page COMFORT under 3D BACK PIC: `"3d"` (default), `"always"`, `"classic"`. Without the mod installed the row offers ALWAYS and CLASSIC, default CLASSIC.

### Drivers and tests

- Unit tests without the ROM (`tests/polished_cart_battle_cards_test.lua`): each card's layout for a ten-letter name with gender and star, level 100, 999/999 HP, every status, no gender; the HP colour at the thresholds; the buttons' labels in and out of the contest; the move rows with a swap marker, no PP and a disabled move; `BattleCards.on` for each option value in 2D and 3D; the 3D layout at 160, 204, 256 and 336 px wide (nothing overlaps, nothing off the frame).
- `cart/tests/drivers/voxelbattle.lua`: with the mod, shots of the menu, the move list, a message, a yes/no (a level-up that offers a move) and a trainer's ball row, in MAP and PLATFORMS, with BATTLE HUD 3D and CLASSIC; the cart's draw is the one in use and no error was logged.
- `cart/tests/drivers/hud.lua`: the classic HUD is untouched with the default; ALWAYS draws the cards in 2D (PR 3).
- No full battery while I am playtesting: the unit tests and the drivers `hud`, `voxelbattle`, `texts`, `helditems`, `balls` and `bugcontest`.

## The PRs

1. **The cards in 3D.** `ui/BattleCards.lua` (enemy and player cards, status badge, stat tags, weather chip, trainer's balls), the option, the replacement of the mod's HUD draw with its fall back, the 3D layout with the engine's bottom boxes centred. The menu and the move list are still the engine's boxes, inside the new layout.
2. **The buttons and the move list.** The `drawBottom` wrap, the four buttons, the list with stripes and PP, the tab. I see shots before it merges.
3. **The cards in 2D.** BATTLE HUD: ALWAYS checked on the flat screen (picture overlaps, the naming and dex backdrops, the contest), fixes, shots.

## Changes while coding

PR 1 (the cards in 3D):

- **The option has two values for now**, 3D and CLASSIC, and shows only with the mod installed (as 3D BACK PIC). ALWAYS comes with PR 3, which is when the cards can be drawn in 2D; a row offering it before then would do nothing.
- **"On" is decided by the cart's 3D draw itself**: `BattleCards.on` is true only while the cart's replacement of `GoldBattleHud.draw` is capturing the HUD layers. The option is read there; with CLASSIC the mod's draw runs and the HUD wraps draw Polished's HUD as before.
- **The fall back lasts the session**, not only the battle: after an error in the cart's draw the mod's own HUD draws until the game is restarted (one log line). A draw that failed once would fail again in the next battle.
- **The cards' paper, outline and shadow are read from `ui/BoxCard.lua`** (PR #385).
- **The gender sign is the game font's ♂/♀** in Polished's blue and pink on the bar, the star and the caught ball are small pixel drawings of the cart's (the BattleExtras tiles carry a white ground).
- `ui/StatTags.lua`'s `layout` and `draw` take an optional list of cells, so the tags are placed by the cards (pixel positions as fractions of a tile).
- `cart/tests/drivers/hud.lua` accepted only `ui/Hud.lua` as the source of `drawPlayerHud`; with the voxel mod installed `compat/VoxelBattle.lua` wraps it last (true on main too). It accepts both now.
- At 1024x768 (the drivers' window, a 204x153 grid at 5x) the player's card sits over the engine's move info box until PR 2 replaces that box.

PR 2 (the buttons and the move list):

- **The player's card sits right on top of the action piece** (my call, playtest of PR 1, 2026-11-17: the card was too close to the enemy Pokémon). 6 px over the buttons, and at messages; while the move list is open it rides up 13 px to clear the list's tab.
- **EFFECTIVENESS's marks stay**, on the list's rows left of the PP, as small arrows in the option's green and red (decision 9 was about adding a new hint; dropping the option's marks from the 3D list would have taken one away). `battle/Chevrons.lua` no longer draws its column while the cards' list is up.
- The tab's type is Hidden Power's own type (`BattleCards.moveType`), as Chevrons reads it.
- At the menu the engine's bottom draws only a message, when there is one (`BattleCards.drawBottomAround`), and no empty box under the buttons.
- `cart/tests/drivers/voxelbattle.lua` takes `VOXEL_WINDOW=1280x720` to shoot another window size.

After PR 2:

- **The status badge rises 8 px over the card** (#397): hanging 4 px over the corner it covered the shiny star of a nine-letter name with its gender. The enemy's card moves down 8 px in 3D to make room.
- **PR 3 (the cards in 2D) is dropped** (my call, 2026-11-17). Tried: on the 160 px screen the player's card covers half the back picture (more with the move list open), the cards overlap the enemy's picture, and a trainer's picture cuts the enemy's ball card. BATTLE HUD stays 3D / CLASSIC, and the flat screen keeps Polished's HUD.
