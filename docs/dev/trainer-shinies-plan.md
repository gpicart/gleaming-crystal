# Plan: some trainers carry a shiny Pokemon

Written 2026-11-18 from a brainstorm (thread "Give some trainers shiny Pokemon"). I asked at 08:27 UTC that some trainers have shiny Pokemon, at random or by some logic, the rivals for sure. At 08:29 UTC I added the gym leaders, the Elite Four and the other bosses, and agreed that only about one boss in three gets one, so that a shiny stays rare. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

This is one small PR. It adds no option.

The plan is written on `main` at 38c2a98, engine gen1recomp v0.4.7.

## What was checked before planning

- **Polished's shiny is a bit of its own**, bit 7 of the personality byte, not a pattern of DVs. A shiny Pokemon has the stats of a plain one.
- **Trainer rows already carry the bit.** `src/polished/Trainers.lua` (`readPersonality`) reads it and `Stats` (the trainer part, `cart/runtime/battle/Stats.lua`) applies it: `shiny = raw >= 128` for a row with a personality byte, `false` for a row without one. `Identity.lua` writes it on the battle's Pokemon in the `trainer.party` chain (priority 10, the last link).
- **A hash of the row exists** (`Items.hash(classIndex, member, slot)`, `Sets.mix`): a function of the row, never of the save or the RNG.
- **Cap's and Laser's teams are the cart's own tables** (`cart/runtime/rivals/Cap.lua`, `Laser.lua`); a row takes extra fields.
- **The boss teams named below were read from `challenge/Bosses.lua`**, whose species a test checks against the cache. Teams that file does not list (the rematches, the Elite Four, Lance, Red, Blue, Leaf, the Orange Islands leaders) were not read.
- **Not checked:** how many of the ROM's trainer Pokemon are already shiny; whether the shiny sparkle plays when a trainer sends a Pokemon out; nothing was run.

## Starting decisions

1. **Looks only.** No stat, no reward, no record. It is on every difficulty.
2. **Fixed, never rolled.** The same trainer has the same shiny in every battle and every save. A player can tell another where one is.
3. **One shiny per team at most** (the rivals too: a second one was offered and I advised against it).
4. **It follows the slot.** With the RANDOMIZER, LEVEL SCALING or the evolutions of scaling, the shiny is whatever stands in that slot.
5. **A ROM row that is already shiny stays shiny** and counts as that team's one.
6. **Left out:** the third Pokemon of Hard (`Company.lua`) and the leaders' added slots (`Bosses.EXTRA`), the Battle Tower and the other facilities, the cup, the practice dummy, the heists, the wanderer and the challenger. Kimono Girls, Giovanni's Mewtwo and Victor's Pikachu (`Company.EXEMPT`) are never picked.
7. **EXTRAS Off plays Polished:** no added shiny at all, the ROM's own only.
8. **NUZLOCKE does not change:** its shiny clause is about wild Pokemon.

## Who

### The rivals: the ace, from the first battle

The same Pokemon through the whole story, shiny from the first time it is seen and through its evolutions, also in the house visits and at the Mt. Silver summit.

| Rival | Shiny | Notes |
| --- | --- | --- |
| Silver (`RIVAL1`, `RIVAL2`) | His starter's line | Chikorita, Cyndaquil or Totodile, by the player's pick |
| Cap | The Squirtle line | Last slot in all six battles |
| Laser | The Charmander line | My choice over his ace (the Gastly line): a black Charizard reads better than a shiny Gengar |
| Lyra (`LYRA1`, `LYRA2`) | Her starter's line | By the player's pick, as Silver's; her last slot |

### The bosses: about one in three

A table by class, `Shinies.BOSSES`, names the species line; every battle of that class that has the line (the first battle and the rematches) shows it shiny. Proposed, from the teams read:

| Boss | Shiny |
| --- | --- |
| Bugsy | Scyther |
| Morty | Gengar |
| Clair | Kingdra |
| Misty | Starmie |
| Blaine | Rapidash |
| Sabrina | Alakazam |

That is 6 of 16 leaders. For the rest the coding thread reads the rows from the cache and proposes in the PR, for my OK there: **one** of the Elite Four, **Lance** (a red Gyarados if his team has one, else his ace), and **one or two** among Red, Blue, Leaf, the Orange Islands leaders and the other boss rows. A test checks, as for `Bosses.TABLES`, that every named species is in its class's rows.

### Ordinary trainers: about 1 in 40

- `Items.hash(classIndex, trainerName)`-style hash of the class and the trainer's **name** (not the member number), so the phone rematches of one trainer agree. One trainer in 40 is picked: about 20 of 878.
- The shiny is the **last** Pokemon of the team (the highest slot), so it is the same place in every rematch.
- Boss classes, the rivals and the left-out list above are not in this draw.

## The work

1. **`cart/runtime/battle/Shinies.lua`** (new): `Shinies.BOSSES`, `Shinies.RATE = 40`, `Shinies.slot(classId, name, party)` (the slot to make shiny, or nil) and a `trainer.party` link that sets the bit on the built Pokemon (`mon.shiny`, `dvs.shiny`) after Identity dressed it. Its place in `HookOrder` is added first (an explicit priority, outside Identity's).
2. **Cap and Laser:** `shiny = true` on the rows of the line in `rivals/Cap.lua` and `rivals/Laser.lua`; `HouseVisitors` and `RivalsFinale` use the same rows or pass the field on.
3. **Silver and Lyra:** `RIVAL1`/`RIVAL2` and `LYRA1`/`LYRA2` in `Shinies.BOSSES` with the three starter lines.
4. **The sparkle.** Check whether the send-out sparkle plays for a trainer's shiny. If it does not and the fix is a small patch, it goes in; if not, it is written here and left out.
5. **`tools/shinies_report.lua`:** prints every trainer with a shiny (class, name, map when known, species), to read the list before merging.
6. **`docs/extras.md`** and **`docs/differences.md`:** one line each. `CHANGELOG.md`: one line.

## Tests

- Unit (`tests/polished_cart_shinies_test.lua`): the draw is a function of class and name only; the count over the cache's ordinary trainers is between 15 and 30; never two in a team; the left-out classes are never picked; every `BOSSES` species is in its class's rows; Cap's and Laser's line is shiny in every battle that has it; Silver's and Lyra's starter line for each of the three picks; EXTRAS Off adds none; a ROM-shiny row is kept.
- Driver: one battle with a picked trainer and Cap's first battle, with a screenshot of each.
- No full battery (looks only; the unit tests and the two drivers).

## Open points, closed

I approved the plan at 08:32 UTC ("OK") with two choices: Laser's shiny is the Charmander line, and Lyra gets her starter's line. The six leaders stay as listed.

## Changes while coding

- **What the cache showed.** Polished already has 11 shiny trainer rows: Lance's Dragonite (both battles), Red's Gyarados, Lawrence's Charizard (both), Eusine's Electrode and five ordinary trainers (Charlotte, Theresa, Carlene, Rose, Miguel). By decision 5 they stay and count as the team's one, so Lance and Red get nothing added.
- **The proposed bosses**, which I approved on the PR at 08:50 UTC: Karen's Houndoom (her ace in both battles), Blue's Arcanine (not his Blastoise, which would repeat Cap's) and Green's Venusaur (Leaf's class; her starter, as the rivals'). With the six leaders that is 9 bosses added, 11 with Lance and Red.
- **Silver's Cherrygrove battle is `RIVAL0`**, a class of its own (the "boy" before his name is known), so it is in `Shinies.BOSSES` with his starter's lines. It was not a boss for Scaling and would otherwise have been in the ordinary draw.
- **Cap and Laser are in `Shinies.BOSSES`** (class `CAP`, Squirtle; class `LASER`, Charmander) instead of `shiny = true` on their rows. The house visits and the summit load the same classes, so nothing has to be passed on, and Laser's last battle (Charizard not last) still finds it.
- **A generic name is drawn by id.** The 31 Rocket Grunts (and 6 female ones) share the name "Grunt": by name they were all picked or none. A name more than five trainers of a class share (a phone rematch chain is five at most) is drawn per trainer id. The draw now picks 13 ordinary trainers; with the ROM's own, 20 have a shiny, the plan's "about 20".
- **The hash** is an arithmetic one (sdbm's multiplier modulo a prime, then a mix), not `Items.hash`, which is linear in the class index and the member and would put the picks in stripes.
- **The row of each Pokemon.** Identity's dressing now writes `mon.cartRow` (the row it was built from), so a row the engine dropped does not move the shiny to the next Pokemon. The added Pokemon (Company's third, `Bosses.EXTRA`) are never shiny: an added slot copies the ace's DVs, so a shiny ace would otherwise have made it shiny too.
- **The sparkle plays.** The engine's `BattleState:startSendOut` replays the send-out's shiny arm for either side, so a trainer's shiny sparkles with no patch (the driver checks it).
- **HookOrder:** `Shinies = 20` on `trainer.party`, between HouseVisitors (40) and Identity (10).
