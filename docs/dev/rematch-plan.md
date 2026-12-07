# Plan: the REMATCH option

Written 2026-11-18 from a brainstorm (thread "Add a REMATCH option for trainers"). I asked at 09:15 UTC for an option, REMATCH, so that talking to a trainer or a gym leader I have already beaten offers to battle them again. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is two small PRs. It adds one option, off by default.

The plan is written on `main` at a9af4c3, engine gen1recomp v0.4.7.

## What was checked before planning

- **A map trainer is an object with a struct**, `trainer = { class, member, event, seenText, winText, lossText, scriptKey }` (`cart/runtime/Trainers.lua`, `Trainers.normalize`). Once its event is set, talking to it runs `scriptKey`: Polished's own after-battle script, or for a `generictrainer` the cart's two rows (`endifjustbattled`, `jumptext`).
- **Gym leaders are not trainer objects.** They are plain scripts that check their own `EVENT_BEAT_*`.
- **The leaders already have a rematch of the cart's** (`cart/runtime/LeaderRematches.lua`): once Red is beaten, each of the sixteen fights once a day in their gym with their second roster (the Fighting Dojo's), the money paid, no badge and no TM. It works by putting one command of the cart's in front of the leader's script (ScriptLink's `OWN` table) that either runs the rematch or hands the script on untouched. The four Orange leaders do the same (`OrangeGyms.lua`). The day's mark is a key of `save.gleamingDaily`, which `Daily.lua` clears.
- **Polished's phone rematches** (`ENGINE_*_READY_FOR_REMATCH`, the rosters `JOEY 2` to `JOEY 5`) live inside each phone trainer's own after-battle script.
- **LEVEL SCALING** (`cart/runtime/battle/Scaling.lua`) raises a team when it is built: a boss to the reference + 2, an ordinary trainer to the reference - 5, never down, with evolutions and up to two new moves on the way. Nothing is stored.
- **The trainer shinies** (`battle/Shinies.lua`) are a hash of the class and the name, and **the gym battlefield** (`docs/dev/gym-battlefield-plan.md`) is keyed by the gym's map.
- **Not checked:** how many map trainers there are (the cache has 878 trainer rows, rematch rosters included); whether two trainer objects ever share one `scriptKey`; how the engine marks "just battled" when it runs `scriptKey` right after the battle; nothing was run.

## Starting decisions

1. **An option, REMATCH, Off or On, Off by default**, on OPTIONS → GLEAMING only (not on the play style screen). Off plays as today in every respect.
2. **It asks, it never forces.** Talking to a beaten trainer runs their script as today first (the line, the phone number, a gift), then shows "Battle again?" with YES and NO; NO ends the talk. When their own script fights (Polished's own phone rematch) or ends in a whiteout, no question follows. (Playtest, 2026-11-25: the question used to come before the line.)
3. **No limit**, with the experience and the money of any trainer battle, every time. I chose this on the card at 09:18 UTC over once a day (my advisor's pick, for the early economy: the option is off by default and whoever turns it on wants the grind). Nothing is stored: no mark of the day, no counter.
4. **The same team, raised to my party.** A rematch is built with the LEVEL SCALING rules whatever that option says: an ordinary trainer to the reference - 5, a leader to the reference + 2, never down, with the evolutions and the new moves. SCALE FROM and DIFFICULTY apply as in any battle.
5. **Who:** every ordinary trainer standing on a map, the sixteen gym leaders and the four Orange leaders.
6. **Who not:** Silver, Lyra, Cap and Laser (their story battles, the house visits and the summit are theirs); Team Rocket's bosses and the other story battles that are scripts, not trainer objects; the Elite Four, Lance and Red (the League can already be fought again); the Battle Tower, the Factory, Trial Isle and its annex, the Trainer House, the Fighting Dojo, the Bug-Catching Contest.
7. **A rematch is an ordinary battle for every other rule:** a loss blacks out, NUZLOCKE counts its faints, the LEVEL CAP holds, the AI and the items of Hard and Ultra apply. RETRY BOSSES covers a leader's rematch as it covers the ones after Red.
8. **Nothing else is given again:** no badge, no TM, no gift. A rematch sets and clears no event of Polished's.
9. **Polished's phone rematches are untouched.** A phone trainer can be fought through REMATCH (the roster standing on the map, raised) and, when they call, through Polished's script (its own roster by progress), on the same day.
10. **No record, no AGENDA row.** The map's trainer tally and the RECORDS page do not change.

## The leaders

- **Before Red is beaten**, with REMATCH on, a leader I have already beaten offers the rematch in their gym, as often as I ask, with their **first** roster raised to my party (decision 4), with the lines `LeaderRematches.LINES` already has. On Hard and Ultra that roster is built as the first battle was (the items, the bigger Johto teams).
- **After Red**, the rematch is the one of today, with the second roster. With REMATCH off it stays once a day; with REMATCH on the day's limit is lifted and the leader asks "Battle again?" every time (the first of the day still counts for the RECORDS page's sweep).
- A leader who is not in the gym (away for the story) offers nothing: the command sits on the gym's object.
- The Orange leaders the same way, with `OrangeGyms`' own rows.
- The gym's ordinary trainers are in decision 5 like any other.

## How it fits the newest features

- **Trainer shinies:** nothing to do. The pick is by class and name, so a rematch shows the same shiny in the same slot; scaling's evolutions keep it on the slot.
- **Gym battlefield:** nothing to do. The field is chosen by the gym's map, so a rematch in a gym is staged on it. The driver checks one.
- **EXTRAS:** REMATCH is its own row; EXTRAS Off does not switch it.

## The work

### PR 1: the option and the ordinary trainers

1. **Spike first** (in the PR's description): the three "not checked" points above, and the count of trainer objects wrapped.
2. **`Options.ROWS`:** `{ key = "rematch", values = { false, true }, default = false, page = true, upper = "Rematch" }`, with its description line on the page.
3. **`cart/runtime/TrainerRematch.lua`** (new), on `LeaderRematches`' pattern:
   - `install(maps, scripts, text)`: for each object with a trainer struct, a script under a key of the cart's (`cart:rematch:<map>:<n>`) with one command, `cart_trainer_rematch`, in front of the rows of its `scriptKey`. Classes for which `Scaling.isBoss` is true and the maps of the facilities in decision 6 are skipped (`TrainerRematch.SKIP_MAPS`).
   - `scene(...)`: hands the script on ("pass") when the option is off, when the struct's event is not set, or when the battle has just ended. Otherwise the question; on YES `winlosstext` with the struct's own win line, `loadtrainer`, `startbattle`, `reloadmapafterbattle`, and the script ends. The save gets no field.
   - The rows run through `ScriptLink.call`, as the leaders' do, so the battle is the engine's own trainer battle.
4. **Scaling for a rematch.** `TrainerRematch.active` is set around the battle; `Scaling.apply`'s settings read `levelScaling` as `all` while it is set. No other rule of Scaling changes.
5. **`Guide.lua`:** one entry under Battles. **`docs/extras.md`:** the option's row and a short section. **`CHANGELOG.md`:** one line.

### PR 2: the leaders before Red

1. **`LeaderRematches.scene`:** with the option on, Red not beaten and the leader's `EVENT_BEAT_*` set (a column added to `LeaderRematches.LEADERS`), the question and the same scene with roster 1 and `TrainerRematch.active`. After Red, the code path of today, with the question in place of "tomorrow" when the option is on.
2. **`OrangeGyms`:** the same branch before Red, with the first roster.
3. **Docs:** the leaders' paragraph of `docs/extras.md` and the Guide entry.

## Tests

- Unit (`tests/polished_cart_rematch_test.lua`): the scene passes with the option off, with the event unset, and just after the battle; YES runs the battle rows in order and writes nothing to the save; NO runs the trainer's own rows unchanged; a boss class and a skipped map are never wrapped; every wrapped script still ends with the rows of the original; the forced scaling raises a level 5 row to the reference - 5 with LEVEL SCALING Off and never lowers one; the leader branch before Red, and after Red with the option off (once a day) and on (no limit).
- Driver (`cart/tests/drivers/rematchtalk.lua`): Route 30's Joey beaten, then talked to with a level 40 party: the question, YES, his team raised, the money paid, the question again on the next talk and a second battle paid; NO gives the phone number offer; with the option Off no question. PR 2: Falkner before Red, on the battlefield when 3D is on.
- No full battery while the playtest runs: the unit tests and this driver, plus `gymrematches.lua` and `islanders.lua` for PR 2 (they cover the code PR 2 touches).

## Open points, closed

I chose "no limit, experience and money" on the card at 09:18 UTC. One consequence I should read before approving: after Red, REMATCH on also lifts the leaders' once-a-day limit ("The leaders"). If I want the leaders to stay daily, that line changes and nothing else.

I approved the plan as written at 09:19 UTC ("OK"), the leaders without a daily limit included.

## Changes while coding

- **PR 1, the spike.** 685 trainer structs stand on the maps (Polished's and the cart's); none is on a facility's map, so `SKIP_MAPS` wraps nothing today and stays as a guard. No two structs share an after-battle script. The engine runs a struct's script through `scripttalkafter` in two cases: right after the first battle, with the VM's `justBattled` set, and on every later talk with it clear; the command reads that flag.
- **PR 1: who fights is decided on the talk, not at the install.** When `TrainerRematch.apply` runs, the trainer classes are still Crystal's 67 (Polished's come in later), so a class index above 67 is unknown then. Every struct off the facilities' maps is wrapped, and the command hands the script on for a boss class, a Rocket executive (Archer, Ariana, Proton, Petrel, Giovanni: `SKIP_CLASSES`) or a class the roster does not know. Of the 685, 676 offer a rematch; the nine that do not are four Rocket executives' structs and five structs with no class (class 0, and 248 on Route 35).
- **PR 1: the battle.** YES runs `loadtemptrainer` (the struct's own class and member) and the struct's own win line, as the first battle did; no `winlosstext` is needed.
- **PR 1: Kimono Girls and grunts.** They are ordinary trainer objects, so they are covered like any other.
- **PR 2: a leader's badge, not their `EVENT_BEAT_*`, says they are beaten.** The cart has no table of the leaders' event numbers, and the badge is what the player sees; it also keeps Clair (beaten, but no badge before the Dragon's Den) out until her badge. `LeaderRematches.BADGES` is that column.
- **PR 2: after Red the second roster is not forced up.** With REMATCH on, the leaders after Red lift the daily limit and ask every time, but the battle is today's (roster 2 at 70-75, the Orange leaders at 73-75), as "the code path of today" in the plan says. Only the before-Red rematches (roster 1) are raised by TrainerRematch.active.
- **PR 2: NO hands the leader's own script on** (Polished's after-badge line, or the Orange leader's "after" line), after Red as before. Changed in the playtest (2026-11-25): that script, or the "after" line, now runs first and the question follows it; NO ends the talk.
- **PR 2: the 3D battlefield** is not checked by the driver: the voxel mod is not installed in the cloud. The field is chosen by the gym's map, so nothing in this PR touches it.
