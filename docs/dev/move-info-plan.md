# Plan: move info when a move must be forgotten

Written 2026-11-16 from a brainstorm. I asked at 18:34 UTC that, when a Pokemon learns a move, the game show info (power and description) for its moves and for the new one. After the brainstorm I chose, on a card at 18:37 UTC, "like Polished, as is". No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one small PR. It adds no option and no data.

The plan is written on `main` at 8371202, engine gen1recomp v0.4.7.

## What was checked before planning

- **Polished 3.2.3 already does this.** `ForgetMove` (`engine/pokemon/learn.asm`) calls `ChooseMoveToForget`, which is `MoveScreen` in `MOVESCREEN_NEWMOVE` (`engine/pokemon/mon_menu.asm`): the mon's four moves and the new move as a fifth row (the list scrolls, with the arrows at (18,2) and (18,10)), and under it the panel of the row under the cursor: category, type, power, accuracy and description. PP is the current PP for the known moves and the move's default PP for the new one. A on a known move forgets it; A on the fifth row (the new move) or B is cancel, which goes to "Stop learning?".
- **The cart shows the engine's bare list.** Four names in a box (`src/ui/gen2/ForgetMoveList.lua`). This is a fidelity gap, not a new feature.
- **The cart already has that screen for the reminder.** `cart/runtime/ui/RelearnList.lua` (screen `GleamingRelearn`) is `MoveScreen` in `MOVESCREEN_REMINDER`: same frame, list, panel, palettes and cursor arithmetic.
- **The engine reaches the forget list on two paths.**
  1. Outside battle (TM, tutors, RELEARN, the egg tutor, evolution, Rare Candy), everything goes through `Game2:learnMoveOn`, which pushes the screen `Gen2MoveDeleter` with `layout = "forget"` and takes `onChoose(slot)` / `onCancel()`.
  2. A level-up in battle is handled inside `src/ui/gen2/BattleState.lua`: `answerForgetPrompt(true)` sets the phase `choose-forget`, `update` moves `forgetIndex`, and A calls `battle:resolveForget(index, slot, move, moveName)`; B calls `askStopLearning()`.
- **The Move Deleter** (Blackthorn) uses the same `MoveScreen` in Polished (`MOVESCREEN_DELETER`) and the engine's bare list in the cart (`World:chooseMoveToDelete`, `Gen2MoveDeleter` with no layout). The Ether pick uses the same engine screen with the same options, so the two cannot be told apart from the screen's options alone.
- **Not checked:** nothing was run.

## Starting decisions

1. **Polished's screen, as is** (my card). No side-by-side comparison of our own, no "new" tag, the cursor starts on the first row as in Polished.
2. **Always on, no option.** It is Polished's behavior.
3. **Every path that asks to forget a move:** level-up in battle, Rare Candy, evolution, TM, tutors, RELEARN, the egg tutor.
4. **The Move Deleter too**, in the same PR, as `MOVESCREEN_DELETER` (four rows, no fifth). It is the piece to drop if it costs more than a small patch; it would then be noted here and left for later.
5. **The texts around the screen do not change:** "Delete an older move?", "Which move should be forgotten?", "Stop learning?", "1, 2 and... Poof!" stay the engine's flow with the ROM's lines.
6. **The HM rule stays the cart's** (my call, phase 12): an HM move can always be forgotten. Polished's failsafe for Fly, Surf, Strength and Whirlpool is not ported.

## The work

1. **`ui/RelearnList.lua` learns two more modes.** Today it takes `moves` (ids) and returns an id. It gains `mode`:
   - `reminder` (today's behavior, the default);
   - `newmove`: rows are the mon's moves plus `newMove`; PP is each known move's current PP over its maximum and the new move's default; `onChoose(slot)` for rows 1 to 4; the fifth row and B are `onCancel()`;
   - `deleter`: rows are the mon's moves with their current PP; `onChoose(slot)`; B is `onCancel()`.
   The layout, the panel and the cursor arithmetic are not touched.
2. **Outside battle:** the cart registers its own screen under `Gen2MoveDeleter` (as it does for `Gen2PartyMenu`). With `layout == "forget"` it opens the list in `newmove`; with any other options it builds the engine's own `MoveDeleter`, so the Ether pick is unchanged. `Game2:learnMoveOn` does not pass the new move's id in the options, so the cart wraps `learnMoveOn` to remember the pending move for the screen (one wrap, no copy of the routine).
3. **In battle:** one `Patch.wrap` on `BattleState.answerForgetPrompt`. On YES in the phase `ask-forget` it pushes the cart's list over the battle; a slot calls the same `battle:resolveForget(...)` and queue steps that `update` runs today; the fifth row or B calls `askStopLearning()`. The engine's inline list is then never reached.
4. **The Move Deleter:** one `Patch.wrap` on `World.chooseMoveToDelete` that pushes the list in `deleter` mode with the same `onDone(slot or nil)` contract.
5. **`docs/dev/cart-seams.md`:** three new rows (the `learnMoveOn` wrap, the battle wrap, the deleter wrap), each with the hook that would retire it (`ui.move.forget` or the new move's id in the screen's options).

## Tests

- **Unit** (`tests/polished_cart_relearn_test.lua`, extended): the `newmove` view has five rows with the right PP on each; the fifth row and B cancel; a slot is returned for rows 1 to 4; `deleter` has four rows; `reminder` is unchanged.
- **Driver** (`cart/tests/drivers/relearn.lua`, extended): teach a TM to a mon with four moves and check that the top screen is the cart's list, that the fifth row is the TM's move, that its panel shows the move's power, and that forgetting row 2 replaces that move; one in-battle level-up with four moves; the Move Deleter. A still of each for the PR.
- **Battery:** the relearn, levelcap, qol and texts drivers reach the forget list today and are rerun. The full battery follows the project's current rule (not during my playtest until he says).

## To confirm while coding

- Whether a screen registered over `Gen2MoveDeleter` can still build the engine's class for the Ether pick (`require("src.ui.gen2.MoveDeleter").new`). If not, the Ether pick takes the `deleter` mode too, which is what the Move Deleter shows.
- The battle's draw while the list is on top: the list is opaque (`isOpaque = true`), so the battle scene is hidden and comes back when the list pops, as in Polished (`ChooseMoveToForget` reloads the battle scene afterwards).
- Drivers that press through the old list by key count (`relearn`, `levelcap`, `qol`): the cursor still starts on row 1 and A still forgets it, so they should pass unchanged.

## Order with the other work

Independent of MOVESETS and of the Pokedex moves page (different screens; they only share the move data). It touches `ui/RelearnList.lua` and `Relearn.lua`, so it goes after any phase 38 refactor PR that is open on those two files at the time.

## Changes while coding

- **The Ether pick is unchanged.** The cart's screen under `Gen2MoveDeleter` builds the engine's own `MoveDeleter` for any options other than `layout = "forget"` (or when the pending move is for another mon), so the Ether pick in battle still gets the engine's list.
- **The battle waits in the phase `submenu`** under the list, the phase the engine gives every screen it pushes over the battle (the party, the nickname). A driver that drives a battle by its phase now sees the list on top; the drivers that pressed B on the old inline list (`challenges`, `hud`, `levelcap`, `nuzlocke`, `qol`, `qol20`, `radio`, `weather`) now press B on "Delete an older move?" too, which reaches the same "Stop learning?" and the same outcome.
- **The HM rule inside the battle list:** the wrap calls `battle:resolveForget` directly, as the engine's inline list does after its `isHMMove` check, which the cart already answers "no" (phase 12). No HM message can show from the cart's list.
- **`RelearnList.layout` prints cur/max** from the row's own `maxPp` (the reminder passes the default twice, as before).
