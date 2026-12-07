# Plan: the Tutor Master and CHEAP IMPROVEMENTS

Written 2026-11-18 from a brainstorm (thread "Design the house's Tutor Master"). I asked at 17:25 UTC for a Tutor Master in my house who teaches the moves of the tutors I have found, and at 17:31 UTC for him to teach the Egg moves too, for the moves to open by badges, for everything he teaches to be free, and for a Comfort option, CHEAP IMPROVEMENTS, that makes the house's improvements ten times cheaper. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is two small PRs. It adds one person, one upgrade and one option, off by default.

The plan is written on `main` at eb45d85, engine gen1recomp v0.4.7.

## What was checked before planning

- **Polished 3.2.3 has 31 tutor moves** (the tail of `TMHMMoves`, read from the ROM): 28 tutors of one move each, and Fire Punch, Ice Punch and ThunderPunch from one tutor in Goldenrod City (200 coins a move, hidden until the League is beaten).
- **Every tutor's script is the same shape**: `setval MOVE`, `special Special_MoveTutor`. The 28 asked for a Silver Leaf until `FreeTutors.lua` (PR #529) made them free; the punch tutor still asks for coins.
- **Who can learn a tutor move is in the cache**: each species' and form's `tutorMoves` (`src/polished/Pokemon.lua`), the list the engine's tutor screen already reads.
- **The egg-move tutor is the cart's** (`EggTutor.lua`): the Day-Care couple's daughter on Route 34, ¥3,000 a move. She picks the Pokemon first, then shows its moves on the move reminder's screen (`ui/RelearnList.lua`), and the learning is the engine's (`Game2:learnMoveOn`). The basement trainer's EGG MOVE row is the same service at the same price.
- **The house's upgrades** (`HouseServices.lua`): six, bought from the estate agent in Goldenrod, each with a milestone and a price (¥20,000 to ¥50,000). The house itself is ¥60,000 at four badges (`House.PRICE`). The basement is 8x6 cells with four people's places taken: (1,2), (3,2), (6,2), (6,4).
- **Every price of the cart's goes through `Options.price`**, which halves it with CASUAL.
- **The sixteen badges are engine flags** (`ENGINE_ZEPHYRBADGE` ... `ENGINE_EARTHBADGE`), so "this leader is beaten" is one read.
- **Not checked:** where on Route 46 the Rollout tutor stands (the half reached from Route 29 or the half reached from Blackthorn); how Warm Beach is first reached; which basement cell reads best for a fifth person. Nothing was run.

## Starting decisions

1. **A new person, the Tutor Master, in the house's basement**, as a seventh upgrade sold by the estate agent: label TUTOR MASTER, ¥50,000, no milestone of its own (the house already needs four badges). CASUAL halves it like the others.
2. **Everything he teaches is free**, tutor moves and Egg moves alike, as often as I ask. The upgrade is the price.
3. **A tutor move opens with a badge, not with meeting the tutor.** Each of the 31 moves is tied to one leader (the table below); the move is on the Master's list once that leader's badge is held. Nothing is stored and nothing has to be visited: a save of today already has its list.
4. **The three punches open with Whitney's badge** like Goldenrod's other tutors, and are free. The ROM's tutor in Goldenrod is untouched (still after the League, still 200 coins).
5. **His menu:** TUTOR MOVE, EGG MOVE, QUIT.
6. **TUTOR MOVE picks the Pokemon first, then the move.** The party list, then the move reminder's screen with the open tutor moves that Pokemon can learn and does not know (name, type, category, power, accuracy, description, as RELEARN shows them). An Egg is refused; a Pokemon with nothing to learn is told so.
7. **Who can learn what is the ROM's**: the species' and form's `tutorMoves`, nothing added.
8. **EGG MOVE is `EggTutor`'s own service with the price at 0**, with a greeting of his own.
9. **The basement trainer loses the EGG MOVE row** (his menu is HYPER TRAIN, EFFORT, NICKNAME, QUIT, and BUY with CASUAL): two people in one room selling the same thing at two prices reads as a mistake. The daughter on Route 34 keeps her ¥3,000.
10. **The move reminder is untouched**: RELEARN in the party menu and the Move Maniac stay as they are. The Master does not remind moves.
11. **The tutors of the world are untouched**: they stay where they are, free, with their own conditions.
12. **A new option, CHEAP IMPROVEMENTS, Off or On, Off by default**, on the Comfort page. On, the house's seven upgrades cost a tenth (¥2,000 to ¥5,000). CASUAL then halves that. The house itself keeps its price.

## The badge of each move

The rule: the leader of the tutor's town; for a tutor out of town, the leader of the town the road there passes, or the leader whose badge the road needs.

| Badge | Moves (where the ROM's tutor is) |
|---|---|
| Falkner | Sleep Talk (Route 31) |
| Bugsy | Headbutt (Ilex Forest) |
| Whitney | Pay Day (Game Corner), Hyper Voice (Goldenrod Harbor), Baton Pass (Goldenrod Museum), Charm (National Park gate), Fire Punch, Ice Punch, ThunderPunch (Goldenrod City) |
| Morty | Defense Curl (Mt. Mortar), Earth Power (Cherrygrove Bay, across the water) |
| Jasmine | Knock Off (Route 40), Trick (Battle Tower), Icy Wind (Snowtop Mountain) |
| Chuck | Seed Bomb (Yellow Forest) |
| Pryce | Agility (Mahogany's shop) |
| Clair | Skill Swap (Route 27), Rollout (Route 46) |
| Brock | Seismic Toss (Pewter Museum) |
| Misty | Iron Head, Aqua Tail (Route 4), Zap Cannon (Power Plant) |
| Erika | Swagger (Celadon), Counter (Celadon Dept. Store), Trick Room (Routes 16 and 17's gate) |
| Sabrina | Zen Headbutt (Mr. Psychic's house) |
| Janine | Double-Edge (Safari Zone), Sucker Punch (Scary Cave) |
| Blue | Dream Eater (Viridian) |
| The Hall of Fame | Body Slam, Endure (Warm Beach) |

Lt. Surge and Blaine open nothing. Since the house needs four badges, the first four rows are open the day the Master arrives.

Three rows are judgment calls, and I can change any of them in the review:

- **The punches at Whitney** follow my own example, but they arrive five badges before the ROM shows their tutor. They are 75-power coverage moves, so this does make the middle of the game easier for whoever buys the Master.
- **Earth Power at Morty**, not Falkner: the Bay is beside Cherrygrove but across the water, and a 90-power move at one badge would be the strongest thing in the early game.
- **Rollout at Clair** if the tutor stands on Route 46's northern half; Falkner if on the southern one. Read from the map in PR 1.

## How it is built

- `TutorMaster.lua`: the table above (move id to badge flag, or the Hall of Fame), `TutorMaster.open(save)` (the open moves), `TutorMaster.movesFor(data, save, mon)` (open, in the species' `tutorMoves`, not known), and the talk. The list is `ui/RelearnList.lua` and the learning `Game2:learnMoveOn`, the way `EggTutor` does both.
- `EggTutor.talk` takes a price (0 from the Master) instead of reading its constant.
- `HouseServices.lua`: the `tutor` upgrade, its person and its place in the basement, the agent's row; the trainer's menu without EGG MOVE.
- `Options.lua`: `cheapImprovements` on the Comfort page; `HouseServices.price` divides by ten before `Options.price`, rounded down to ¥100.
- No engine function is wrapped and no ROM script is changed.

## The PRs

| PR | What | Tests |
|---|---|---|
| 1 | The Tutor Master: the upgrade, the person, TUTOR MOVE by badge, EGG MOVE free, the trainer's row gone | unit: the 31 moves each have a row and every row's move is a tutor move of the ROM; the open list by badges; `movesFor` on a species, a form, an Egg, a Pokemon that knows them all; the Egg price at 0 and at ¥3,000. `services.lua` driver: buy the upgrade, learn a tutor move and an Egg move from him, money unchanged |
| 2 | CHEAP IMPROVEMENTS, the GUIDE's row for the Master, docs (`cart-seams.md` unchanged, CHANGELOG, README's feature list), the zip | unit: the seven prices Off and On, with and without CASUAL; the options page's row |

## Not in this plan

- Moves from tutors of other games, or a wider compatibility than the ROM's.
- Tracking which tutors I talked to (replaced by the badges).
- A hint of where a tutor is, or a count of tutors found.
- The house's own price under CHEAP IMPROVEMENTS.

## Changes while coding

- **PR 1, Rollout stays at Clair.** Read from the ROM's Route 46 (blocks, the overcast Johto tileset's collision, the ledges): the Rollout tutor is the hiker at (15, 13), in the part reached from Route 45, south of Blackthorn, before the ledges drop to Route 29. From Route 29 the gate only reaches the grass by the gate. The other way in is Dark Cave from Route 31, and its exit to Route 46 sits behind a Rock Smash boulder. So the rule gives Clair.
- **PR 1, the Master's cell is (3, 4)**, under the trainer, facing down. The basement's floor is rows 2 to 5. Rows 3 and 5 stay free to walk, so every person can still be reached.
- **PR 1, the upgrade's milestone is written as four badges**, the house's own, so the economy table (`tools/economy.lua`) has a row for it like the others. It changes nothing in the game, because the house already needs four.
- **PR 1, his sprite is the Sage** (`SPRITE_SAGE`), and his menu is TUTOR MOVE, EGG MOVE, QUIT.
- **PR 1, the trainer's rows move up.** With EGG MOVE gone, his menu is HYPER TRAIN, EFFORT, NICKNAME, QUIT, with BUY before QUIT under CASUAL.
- **PR 2, CHEAP IMPROVEMENTS is the Comfort page's last row**, after START MENU. Other tests pin QUICK HEAL to AUTORUN and RIDE MUSIC to FREE HMS, so it can't go between them. Its label is longer than the row's room: the picked row scrolls it, and the other rows show "Cheap improve".
- **PR 2, the GUIDE has a Tutor Master entry** in House. The options driver (`cart/tests/drivers/options.lua`) had fallen behind REMATCH on the Modes page; it now expects REMATCH and checks the new row.
