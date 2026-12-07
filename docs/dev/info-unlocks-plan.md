# Plan: information unlocked along the story

Written 2026-11-24 from a brainstorm. I asked for the game's detailed information (IVs and EVs, Hidden Power's type, learnsets, evolution conditions, the DexNav) to open step by step, each with an item handed out in the story, and for an option that shows everything from the start. The brainstorm checked what each screen shows today and pushed back on four points; I took the changes at 13:49 UTC. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Four PRs. The plan is written on `main` at d5cc87b.

## What was checked before planning

**The summary.** The Stats tab always shows each stat's IV and EV, the EV total and Hyper Training (`ui/Summary.lua`, `ui/SummaryView.lua`). Hidden Power is listed as a Normal move in the summary and in the relearn list: its real type is shown nowhere outside battle.

**The battle.** The HUD's move tab and the EFFECTIVENESS marks read Hidden Power's real type (`BattleCards.moveType`, `Chevrons`). Hiding the type in the summary alone would hide nothing.

**The Hidden Power Guru.** Polished's man in the house at the Lake of Rage (`Special_HiddenPowerGuru`) names one Pokemon's Hidden Power type for free. The lake is reached before Pryce.

**The Wing Case.** Polished's own key item, from the Ilex Forest tutor, opens a panel with each stat's EVs (`ui/EVPanel.lua`), long before Whitney.

**The Pokedex.** An entry has five tabs: Info, Stats, Bio, Moves, Area. Only Stats asks for a caught species (`Pokedex.CAUGHT_ONLY`). The evolution line is the lower half of Bio. The Stats tab shows the species' base stats, never my own Pokemon's: one entry can stand for many Pokemon because none of them is read. A form with its own base stats shows its own, and START turns the forms.

**The DexNav.** It is offered in START from the moment the Pokedex is received (`DexNav.offered`), with the area list, the call and the chain all at once.

**RELEARN** is in the party submenu from the start (`Relearn.lua`). The Move Maniac lives in Cianwood.

**Mr. Hyper's brother and Mr. Efficient** stand in Goldenrod's PokeCom Center with CASUAL on (`GoldenrodPeople.lua`).

**Options.** There is no COMFORT mode: Comfort is a page of options. CASUAL is a mode about money. EFFECTIVENESS and CATCH RATE are rows that start off.

**Cart items.** `Items.EXTRA` adds key items (the Tree Mallet is the precedent), and a leader's script can get one more step by the same script rewrite `TreeMallet.lua` and `FreeTutors.lua` use.

**Gleaming's own rules have no wiki.** MOVESETS changes learnsets, and the trade evolutions changed (level 37, trade items used like stones). The Pokedex is the only place a player can read them, which is why the evolution data comes early and the learnsets open partly before their item.

## The decisions

1. **Seven key items, each given by a story character.** All are in the Key Items pocket, cannot be tossed and have no use from the bag. Names fit the 12 letters of an item name; I can rename any of them in the review.

   | Who gives it | Item | What it opens |
   |---|---|---|
   | Whitney | Stat Scope | IVs, EVs and the EV total in the summary; EV numbers in the Wing Case; Mr. Hyper's brother and Mr. Efficient |
   | Morty | Evo Chip | The evolution conditions in the Pokedex |
   | Chuck | Move Journal | RELEARN in the party menu |
   | Jasmine | Nav Antenna | The DexNav's call |
   | Pryce | Type Prism | Hidden Power's real type, in battle and in the menus |
   | Clair | Move Chip | Every level-up move in the Pokedex |
   | Professor Elm, after the first Hall of Fame | Nav Booster | The DexNav's chain |

2. **The leader hands it right after the TM**, with one or two lines and the key item jingle. It cannot be missed, and it follows the leader, not the badge count, so any gym order works. The Nav Booster comes with Elm's S.S. Ticket scene; if that scene does not fit while coding, the nearest unmissable scene after the credits takes it.
3. **Having it means holding it.** One function, `InfoUnlocks.has(save, id)`, answers every screen: the item is in the bag, or INFO is All. Nothing else is stored.
4. **A save that is already past the giver gets the item on load.** When a save holds the badge (or the Hall of Fame flag) and not the item, the item is added silently. This is the safety net for the gift step too, and it covers my own save without touching the file by hand.
5. **An option, INFO, on the Comfort page.** Values Story (the default) and All. With All every screen shows everything from the start. The items are still handed out in the story either way, so switching back to Story later loses nothing. It can be changed at any time. It is its own row, not part of CASUAL, which stays about money.
6. **Before the Stat Scope** the summary's Stats tab shows the six stats, the nature's colours and the ability as today, without the IV and EV columns and without the EV total. The characteristic line on Info stays: it is a hint, not a number. The Wing Case still feeds wings and shows how many it holds, with the EV numbers and bars hidden. Mr. Hyper's brother and Mr. Efficient say they cannot help a trainer who cannot read the numbers yet.
7. **Before the Evo Chip** the Bio tab's evolution line shows the stages already seen as minis, and `???` where the condition would be. The "can evolve" arrow in the party stays, since it speaks of my own Pokemon now.
8. **Before the Move Chip** the Moves tab opens only for a caught species and lists its moves up to the level of my highest party Pokemon, with one line under them saying the rest needs the Move Chip. With the chip: every level-up move of every seen species, as today.
9. **Before the Type Prism** Hidden Power reads as `???` type in the battle's move tab and gets no EFFECTIVENESS mark. With the prism the battle shows it as today, and the summary's Moves tab and the relearn list show its real type too, which is new. The Guru at the Lake of Rage is left as Polished made him: he reads one Pokemon at a time for a player who walks there.
10. **The DexNav in three steps.** The area list and the species cards are there from the Pokedex, as today. The call (wild, rod, Headbutt, Rock Smash, and SEL Base with WILD SCALING) needs the Nav Antenna; without it the status row says so. The chain counts only with the Nav Booster; without it a called battle is a plain one and the chain row is not drawn.
11. **RELEARN needs the Move Journal.** Chuck gives it because the Move Maniac is in his town; without it the row is not in the party submenu. The Move Maniac himself works as before.
12. **CATCH RATE opens with Kurt.** The row in OPTIONS can be set at any time, and its description says the numbers appear once Kurt is back home from the Slowpoke Well. It reads that story event, which the Azalea gym already requires, so there is no item and nothing to miss.
13. **EFFECTIVENESS marks only against a species already seen.** A species is seen once its first battle is over (or it is caught), so the first meeting with a species shows no mark and every later one does. INFO All marks everything.
14. **No save migration code** beyond decision 4. There are no players yet.
15. **The engine is not touched.** Everything is in `cart/`.

## The PRs

### PR 1: the items, the option, the summary and Hidden Power

- `Items.lua`: the seven rows in `Items.EXTRA`, each from a Polished item picture with its own colours, shown in the PR's capture.
- `InfoUnlocks.lua` (new): the table of the seven (id, giver, the badge or event that proves the giver is passed), `has`, the grant on load, and the gift steps in the seven scripts. A rewrite is skipped and logged if the ROM's script is not where 3.2.3 has it; the grant on load still gives the item. Any `script.command` wrap gets an explicit priority.
- `Options.lua`, `ui/OptionPages.lua`, `ui/OptionIcons.lua`: the INFO row.
- `ui/Summary.lua`, `ui/SummaryView.lua`: the Stats tab without the IV and EV columns; Hidden Power's type on the Moves tab.
- `ui/EVPanel.lua` and the Wing Case screen: the hidden EV numbers.
- `ui/BattleCards.lua`, `battle/Chevrons.lua`, `ui/RelearnList.lua`: Hidden Power's `???` and its real type.
- `GoldenrodPeople.lua`: the two men's refusal.
- `Guide.lua`: one entry for the whole feature.

### PR 2: the Pokedex

- `ui/Pokedex.lua`, `ui/pokedex/EntryView.lua`, `ui/DexEvolution.lua`, `ui/DexMoves.lua`: the evolution conditions as `???`, the Moves tab's caught and level rule, its footer line.

### PR 3: the DexNav and RELEARN

- `DexNav.lua`, `DexNavChain.lua`, `ui/DexNavMenu.lua`, `ui/DexNavView.lua`: the call's refusal, the chain off and its row hidden.
- `Relearn.lua`, `ui/Party.lua`: the row's gate.

### PR 4: Kurt, the marks and the documents

- `ui/CatchRate.lua`, `Options.lua`: Kurt's event and the row's description.
- `battle/Chevrons.lua`: the seen rule.
- `README.md`: a new section, "Information you unlock", with the table of decision 1, Kurt and the marks; INFO added to the Comfort list and to "Customize your experience" (INFO All is the closest to Polished); the lines that say RELEARN, the IV/EV page and the DexNav are there from the start reworded.
- `CHANGELOG.md`, `docs/extras.md`.

## Tests

- `polished_cart_info_unlocks_test.lua` (new): `has` by item and by INFO All; the grant on load for each of the seven, once, and not without the badge.
- The existing summary, Pokedex entry, DexNav, relearn, chevrons and catch rate unit tests: one case with and one without each item.
- Drivers: a new `infounlocks.lua` (Whitney's gift after the TM, the summary before and after, Hidden Power in battle before and after the prism), and one case each in `pokedex.lua`, `dexnav.lua` and `relearn.lua`. Captures of every changed screen for the review.
- Per PR: unit tests and these drivers. No full battery unless I ask.

## Out of scope

- Hiding base stats, abilities or the Area tab.
- Gating the egg move tutor, the mint tea or the Tutor Master.
- Changing the Hidden Power Guru or the Move Maniac.
- A screen that lists the unlocks (the bag's Key Items pocket and the Guide's entry do that).

## Settled in the review

I approved the plan on 2026-11-24 at 13:52 UTC with these answers:

- The item names stand.
- Seven key items in the bag, not marks inside the screens.
- EFFECTIVENESS against seen species, not caught ones (decision 13).
- Pryce gives the Type Prism; the Guru stays as he is.

## Changes while coding

PR 1:
- **The grant reads the gift's own event, not the badge** (decision 4). Clair gives the Rising Badge in the Dragon Shrine and the TM in the Dragon's Den below it, so a grant on the badge would hand the Move Chip over on the stairs, before her. Each item is owed once the event the giver's script sets right before the gift is set: the TM's (`EVENT_GOT_TM45_ATTRACT` and the other five) and `EVENT_GOT_SS_TICKET_FROM_ELM` for the Nav Booster. The grant runs on load and on every map entered.
- **Hidden Power reads `???` everywhere before the Type Prism**: the summary's Moves tab and the relearn list too, not only the battle, so the screens agree. The classic battle HUD's move box shows the real type with the prism (it showed Normal before).
- **Only Goldenrod's Mr. Efficient refuses.** The house trainer's EV editor (HouseServices) is left as it is, as the plan names only the two men.
- The item pictures: Stat Scope from the Scope Lens, Evo Chip from the Up-Grade, Move Journal from the Portrait Mail, Nav Antenna from the Magnet, Type Prism from the NeverMeltIce, Move Chip from the Dubious Disc, Nav Booster from the Electirizer, each in its own two colours.

PR 2:
- No change from the plan. The Moves tab's footer reads "To Lv%d. The rest: Move Chip" and fits beside "A More".

PR 3:
- **The chain is off as a whole without the Nav Booster** (decision 10): no wild battle counts, no wild Pokemon gets the chain's DVs, egg move or shiny tries, and the rods are not swayed toward the chained species (`DexNavChain.active`). A chain kept in the save from before waits until the item is in the bag.
- **Without the Nav Antenna** the DexNav still opens on the area list and the cards; A on a card, START's random call and SEL Base are refused with "Needs a Nav Antenna", on the footer and on the card's button.
- RELEARN's gate is the party submenu's hook (`Relearn.allowed`); the Move Maniac in Cianwood does not ask for the Move Journal.

PR 4:
- **CATCH RATE opens with INFO All too**, like every other unlock; before Kurt the row can be set and its description says "after Kurt".
- **The first meeting is told apart as the foe comes out**: a wrap of `BattleState.markSeen` notes a species the Pokedex had not seen yet, on that battle only, so a trainer's second Pokemon of a new species gets no mark either, and the next battle marks it.
