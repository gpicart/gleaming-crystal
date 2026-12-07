# Plan: effectiveness on a party member's moves when switching

Written 2026-11-27 from a short brainstorm. I asked for the moves of the Pokémon I am about to switch to, on its summary in battle, to be painted green when they are super effective against the foe on the field and red when they are not very effective. The mock-ups were shown before any code (drawn over real captures; not captures themselves). I picked option C: the name painted **and** the FIGHT list's arrows. This is one small PR, written on `main` at 14a22f2.

## What was checked before planning

- The EFFECTIVENESS option already exists (`Options`, key `effectiveness`, off by default). `battle/Chevrons.lua` marks the FIGHT list: `▲▲` x4 and `▲` x2 in green, `▼` x1/2 and `▼▼` x1/4 in red, `×` in grey for no effect. `Chevrons.forMove(battle, attacker, defender, moveId)` answers the mark for any attacker, so a benched Pokémon can be asked too.
- Its rules: types only (nothing about the foe's ability or item is given away), nothing on a status move or a neutral one, only the immunity for fixed damage, Counter, Mirror Coat and the OHKO moves, Hidden Power only with the Type Prism, and no mark at all against a species met for the first time in this battle (INFO All marks everything).
- The summary's Moves tab is `ui/SummaryView.moveRow`; the view already knows it is in battle (`view.inBattle`). `ui/BattleCards.drawList` already draws a `mark` item (the small arrows).
- The party menu's side card (`ui/MonCard.card`) lists the picked Pokémon's four moves in the small font, also on the battle's SWITCH screen.

## The decisions

1. **Where.** In battle only, on two screens: the summary's Moves tab of any party member, and the party menu's side card. The side card is where the choice is actually made, so the marks are there without opening the summary.
2. **The look (option C).** The move's name takes the mark's colour (green, red, grey for no effect) and the same arrows as the FIGHT list follow it. Colour alone would not tell x2 from x4 and would not read for a red-green colour-blind player; the arrows do both.
   - Moves tab: the arrows right after the name, in the small pixel arrows of the battle cards.
   - Side card: the arrows at the card's right edge; a long name is cut shorter to leave them room.
3. **It follows the EFFECTIVENESS option.** Off, nothing is painted anywhere. The summary must not give for free what the FIGHT list hides by choice.
4. **The same rules as the FIGHT list**, through `Chevrons.forMove`: status and neutral moves keep the plain ink, an unseen species gives no marks, types only. The attacker is the party member being looked at (its own Hidden Power type); the defender is the foe on the field.
5. **The Pokémon on the field is marked too**, like the others: it is the same summary.
6. **Out of battle nothing changes**, nor on the move screens that reuse `moveRow` (learning, the relearner).
7. **The engine is not touched.** Everything is in `cart/`.

## The PR

- `battle/Chevrons.lua`: `Chevrons.forParty(game, mon, moveId)` finds the running battle and its foe and answers `forMove`'s mark, or nil out of battle or with the option off. The colours come from one table shared with the battle cards.
- `ui/Summary.lua`: each move of the view gets its `mark` and `markColour` in battle.
- `ui/SummaryView.lua`: `moveRow` paints the name and adds the `mark` item after it.
- `ui/Party.lua` and `ui/MonCard.lua`: the card's moves carry the mark; `MonCard.card` paints the name, fits it to the room left and puts the arrows at the right edge.
- Tests (`polished_cart_chevrons_test.lua`, `polished_cart_summary_test.lua`, `polished_cart_party_test.lua`): the mark for a benched attacker, nil with the option off, out of battle and against a first-met species; the row's ink and mark item; the card's fit with one and two arrows.
- Drivers: `chevrons.lua` gains a SWITCH step with captures of the side card and the Moves tab.

## Changes while coding

- **The side card has the colour alone, no arrows** (asked on the mock-up, 2026-11-27): the card is too narrow, and losing x2 against x4 there does not matter. This replaces decision 2's second bullet; the mock-up above still shows the arrows. `MonCard.card` only takes `card.moveColours`; no name is cut shorter.
- **A long name on the Moves tab.** When the arrows would run into the PP (a 14-letter name such as Dazzling Gleam), they go on the row's second line, after the category.
- `Chevrons.forParty` reads the option itself (`Chevrons.on`), so the screens only ask for the mark. Out of battle the party card has no `moveColours` at all (Bill's PC shares it).
- The code is in the same PR as the plan.
