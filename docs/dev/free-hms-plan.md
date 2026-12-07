# Plan: FREE HMS, field moves with the badge and the machine only

Written 2026-11-16 from a brainstorm. I asked for it at 13:54 UTC ("with the badge and the HM") and said yes to the five decisions of the brainstorm at 13:59 UTC and changed the third at 14:00 UTC (the line names the first party mon, not the player); they are in "Starting decisions". No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one small PR. It adds one option, off by default. With it off the game is unchanged.

The plan is written on `main` at a6bbe45 (phase 37 closed, gen1recomp v0.4.7).

## What the player gets

With FREE HMS on, a field move works from the map when the player has its machine in the bag and its badge, even if no Pokemon in the party knows it or can learn it. The line names the first Pokemon of the party that is not an egg: "MAGIKARP used Cut!".

With it off (the default), the rule stays Polished's: a mon that knows the move, or a mon that can learn it while the machine is in the bag.

## Starting decisions (my call, 2026-11-16)

1. **An option, off by default.** A row on the GLEAMING options pages. The pre-publication audit already flagged extras that are on by default against the "faithful to Polished" claim; this one does not add to it.
2. **Eight moves.** The six HMs (Cut, Fly, Surf, Strength, Whirlpool, Waterfall) with badge and HM. Flash and Rock Smash with the TM alone, because Polished gives them no badge. Headbutt stays out: it is a tutor move, there is no item to own. Dig, Teleport and Fresh Snack stay out: they are party-menu moves of a mon that knows them.
3. **The line names a party mon.** The first compatible mon when there is one, as today; otherwise the first mon of the party that is not an egg. (The brainstorm proposed the player's name; I chose the lead mon.)
4. **No new entry point.** Fly from the Pokegear's map, Flash from A in a dark cave, the rest from A at the tree, rock, water, waterfall or whirlpool. The party menu gets no new row: its rows belong to a mon.
5. **Independent of every mode.** Nuzlocke, Hardcore, the challenges and CASUAL neither set it nor lock it. Progress is not broken: the badge and the machine are still needed.

## What was checked before planning

- **One seam covers every map arm.** The engine asks who can use a field move through `fieldmove.eligibility` (`FieldMoves.partyMoveUser`), and the cart already wraps it in `cart/runtime/FieldMoveRules.lua` for Polished's CheckPartyMove. Cut, Surf, Strength, Whirlpool, Waterfall, Rock Smash (`CallAsm`), the cart's Flash arm (`FieldMoveRules.flashOW`) and the Pokegear's Fly (`ui/Pokegear.lua`, `canFly`) all go through it.
- **The badge checks are separate** (`FieldMoves.hasBadge` at each arm, and in `canFly`), so they keep working untouched.
- **What the engine reads from the returned mon** (v0.4.7, `src/world/gen2/World.lua` and `FieldMoves.lua`): `nickname or name or species` for the line (`setNickname`), `species` for the cry after Strength (`playMonCry` returns quietly without one) and for the surf sprite (`surfType`: only PIKACHU changes it). The lead mon is a real party mon, so all three get what they expect: its name on the line, its cry after Strength, and Pikachu's surf sprite when the lead is a Pikachu.
- **Headbutt** has no row in `FieldMoveRules.MACHINE`, so it falls out by itself.
- **Other readers of the chain** (`WorldAPI`, `Gen2Compat`, `UnifiedWorld`) get a real mon too, so nothing of theirs needs a guard.
- **Not checked:** nothing was run. A party of eggs only cannot happen after the starter; the rule returns nil for it anyway.

## The PR (small)

- **The option.** A row in `cart/runtime/Options.lua`: key `freeHms`, `FREE HMS`, OFF / ON, default off, on the same page as the other comforts, with a two-line help text ("Field moves with the / badge and HM alone." or what fits the box). Saves without the key read off.
- **The rule.** In `FieldMoveRules.lua`, after the real mon and Polished's learner both fail: if the option is on, the move has a row in `MACHINE` and the bag holds that machine, return the first party mon that is not an egg, with its slot. A pure function (`FieldMoveRules.freeUser`) so the unit test covers it without the engine. Order stays: a mon that knows it, a mon that can learn it, then the lead.
- The engine is not edited.
- **Tests.**
  - `tests/polished_cart_fieldmoves_test.lua`: option off gives nil with machine and no learner; on gives the lead; an egg in slot 1 is skipped; no machine gives nil; a real learner wins over the lead; Headbutt never gets one.
  - `cart/tests/drivers/fieldmoves.lua`, a new case: a party of one mon that learns none of them, badges and machines as stand-ins. Off: Surf, Cut and Fly are refused. On: Surf from Cherrygrove's shore, Cut, Strength on a boulder, Flash in Dark Cave, Fly from the Pokegear's map to a visited town. The lines carry the lead's name.
- **Docs.** The option's row in `cart/README.md` and the options list in the public docs; one CHANGELOG line.
- **Runs.** Unit tests plus the `fieldmoves` and `pokegear` drivers on the PR. The option is off by default, so the battery's 152 stay as they are; the full battery runs with the next grouped close, not for this PR alone.

## Out of scope

- A party-menu row or a key item to trigger the moves.
- Headbutt, Dig, Teleport, Fresh Snack.
- Any change to badges, to which machines exist or to where they are found.
- Turning it on from CASUAL or from an option profile.

## Order with the audit

The audit of 2026-11-16 asks for three small PRs before a beta. This PR touches `Options.lua` and `FieldMoveRules.lua`, which those fixes do not centre on, but it goes after them so the beta's fixes are not held up and conflicts in `Options.lua` are resolved once.

## Changes while coding

- **Cut trees did not go through the seam.** The cut tree's script asks `HasCutAvailable` (`callasm`), which `ScriptLink.lua` answered with its own scan of the party (`ScriptLink.canCut`), not with `fieldmove.eligibility`. Its branch now also asks the chain (`World:partyMoveUser("CUT")`, with the Hive Badge) and keeps the mon it finds as `curPartyMon`. That carries FREE HMS to the trees, and it fixes a stale name on "... used Cut!": `PrepareOverworldMove` (`GetPartyNickname`) read `curPartyMon`, which nothing set on this path, so the line named whatever mon an earlier field move left there, or the first slot. `canCut` itself is unchanged.
- **The row's page.** COMFORT, after RIDE MUSIC, as planned; its description reads "Field moves with / badge and HM only.".
- **Runs.** Unit tests, the `fieldmoves` and `pokegear` drivers, and the full battery (the `ScriptLink` change touches every cut tree the story drivers walk through).
