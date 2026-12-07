# Plan: the bosses' teams and sets are ours (Hard and Ultra)

gpicart asked (2026-12-02): with the AI and what we know now, write new,
better and more challenging sets for the bosses. His decision in the thread:
on Hard and Ultra **every boss and gym leader fights with sets made by us,
nothing of Polished's**. On the options card he chose: the species may
change too, **but a boss's iconic Pokemon are never lost** ("Red's Pokemon
cannot change, his moves and his strategy can"), and Hard and Ultra share
one table. Normal stays Polished's.

The aim is the standing one: the illusion of playing against another person.

## What was measured

Every boss team as built for battle on Hard (`teams.tsv` of the 2026-12-01
audit, natural levels):

- **163 teams, 862 Pokemon, 71 classes**: 16 gym leaders and their
  rematches, the Elite Four and Lance twice, Red, Blue and Leaf, Silver
  (18 rows), Lyra (15), the Rocket executives and Giovanni, Prof. Elm (4),
  the Kimono Girls (8) and about 40 special characters (Cynthia, Steven,
  Lorelei, Agatha, the Battle Frontier's guests and the like). Cap and
  Laser are the cart's own and already ours.
- Today `Bosses.lua` writes the items only (and `Sets.moves` for the rows
  without moves: Lyra, Elm, the added slots); `SideRows.lua` patches about
  45 rows. The moves, natures and abilities are Polished's.
- Bosses have full EVs on the six stats: a spread is the nature only.
- What reads as "not a person":
  - luck items on the most important fights: King's Rock (Karen's Weavile,
    Lance's Aerodactyl, Silver's Weavile), BrightPowder (Will's Jynx,
    Koga's Muk, Silver's Alakazam, Whitney's Miltank), Quick Claw (Bruno's
    Hitmontop, Red's Gyarados), Focus Band (Hitmonlee);
  - evasion instead of play: Double Team on three of Lt. Surge's six and
    on Koga's Crobat, Minimize on Muk;
  - filler: Karen's Umbreon with Mud-Slap, Feint Attack and Mean Look;
    Surge's Magnezone hitting with Wild Charge; Foresight on Machamp and
    Hitmonlee; Screech on five League Pokemon; two-turn Fly on Gyarados
    and Dragonite;
  - type items of the wrong type (Hitmonchan's NeverMeltIce, Surge's
    Jolteon with one, Weezing's Magnet for a lone Thunder).

Not measured: the bosses' natures and abilities (the dump's columns came
out empty); PR 1 dumps them.

## The decisions

1. **Hard and Ultra, one table.** Ultra keeps its identity from #819
   (bosses at the reference plus two, always six). Normal is Polished's.
2. **By hand.** One written team per boss battle: species, item, ability,
   nature and four moves per slot. No picker for a boss on Hard or Ultra,
   with one exception (decision 7).
3. **Every boss.** The 163 teams, in waves (the PRs below). When the last
   wave merges a test fails if any boss team on Hard reaches battle
   without a row of ours, and the boss rows of `SideRows.lua` and
   `Bosses.TABLES` are gone.
4. **The icons stay.** Each boss has a written list of locked species
   (`icons`), checked by a test:
   - Red, Blue, Leaf: all six.
   - a gym leader or Elite Four member: the ace and the Pokemon the
     character is known for (Whitney's Miltank and Clefairy line, Morty's
     Gengar line, Bugsy's Scyther, Jasmine's Steelix, Clair's Kingdra,
     Koga's Crobat, Bruno's Machamp and the Hitmons, Karen's Umbreon and
     Houndoom, Lance's Dragonites, Gyarados and Charizard, Surge's Raichu,
     Misty's Starmie, Brock's Onix, Sabrina's Alakazam, Giovanni's Nidos
     and Rhydon line...). The full list is written in PR 1 for the whole
     game and reviewed by gpicart there, before any species changes.
   - Silver: the starter, the Sneasel line, the Gastly line, the Zubat
     line, Magnemite line and Alakazam (his whole team is his story).
   - Lyra: the starter and Marill's line.
   - A special character with a team from its own game (Cynthia, Steven):
     the ace and the two best known.
5. **A change of species needs a reason**, written beside the row: a
   repeated species, a Pokemon that cannot do anything useful at that level,
   a hole the whole team shares. Limits: a leader's or Elite Four member's
   type stays (one off-type Pokemon at most, as today); two changes at most
   per team; the new species is one the character could plausibly own and
   the player can have met by then; the Rocket teams of #651 and Cap's and
   Laser's are reviewed for moves and items only.
6. **Legal sets.** A move must be in the species' own pool at the row's
   level: level-up moves at or below it, TMs, HMs, tutors and egg moves (a
   boss bred and taught its team). Early bosses are held back so the
   first gyms are not walls: no attack above 65 power before two badges,
   80 before five (STAB signature moves the ROM row already had are
   allowed), no Leftovers before three badges, no Choice item or Life Orb
   before five.
7. **Levels and LEVEL SCALING.** The rows keep the ROM's levels and the
   raise works as today. A written species is final: scaling does not
   evolve it or add moves to it. Only when a team is raised 8 or more
   levels above its written level, and a Pokemon is past its evolution,
   does it evolve and take `Sets.moves` for the evolution (our picker; the
   item is refitted). The Johto leaders' added slots (`Bosses.EXTRA`) move
   into the same table as written rows.
8. **Only what the AI plays well.** A tactic goes into a set only when the
   report shows the AI using it properly (see "The tactics list"). A set
   move the AI picks in under 3% of its chances over the measured battles
   is a dead slot and is replaced, or the AI rule is fixed in the same PR
   when the fix is small.
9. **The README says nothing about tactics** (standing rule): one line,
   "on Hard and Ultra the bosses bring teams of our own".

## How a team is written

Each team gets a one-line game plan in a comment, then the rows. The
plan's parts, as a person builds a team:

- **A lead with a job**: hazards, screens, weather, a fast status, or a
  pivot. Not a random first slot.
- **An ace with a way to win**: a set-up move that fits its attacks, the
  item that goes with it, the ability chosen on purpose (Intimidate,
  Multiscale, Technician, the weather ones).
- **An answer to the obvious counter**: the type the player brings against
  a mono-type team gets hit by at least two of the six (Surge against
  Ground, Clair against Ice and Fairy, Bruno against Psychic and Flying).
- **No two Pokemon doing the same thing**: one screen setter, one hazard
  setter, sweepers on both sides.
- **Out**: Focus Band, BrightPowder, King's Rock, Quick Claw, Double Team
  and Minimize (Koga and Janine keep evasion on one Pokemon each, their
  signature), Mud-Slap, Foresight, Swift, two-turn attacks without their
  item or weather, a type item for one move.
- **Character first**: Whitney still rolls out, Morty still curses and
  traps, Koga still poisons, Red is still six monsters without a trick.
  Better sets, the same person.

## The tactics list

PR 1 measures each of these on Hard with `tools/ai_report.sh` (attack and
human policies, 3 seeds) on test rows, and writes the result here. A set
may use the ones marked "plays well".

Hazards (Spikes, Toxic Spikes, Stealth Rock if in the pool), screens with
Light Clay, weather with its abusers, Toxic with Protect or healing
(#726), set-up sweepers (#705, #734), priority finishers, pivoting
(U-turn, Volt Switch, Baton Pass), Trick Room, Destiny Bond and Explosion
(#782), Rest with Sleep Talk or a berry, Substitute, Encore and Disable,
Counter and Mirror Coat (#733), phazing (Roar, Whirlwind, Haze), Leech
Seed, Perish Song with trapping, Choice items, Focus Sash leads, Weakness
Policy.

### Measured (PR 1, 2026-12-02)

`tools/boss_report.sh --probe tools/boss_tactics.lua --diff hard` (four
probe teams as Clair's first team, human policy, 5 seeds) and the pilot's
own battles (Hard, 5 seeds at the team's badges and 5 at one badge more).
"Uses" is the share of the turns the move was on the menu.

Plays well (a set may use it):

- Spikes (9% probe, 32% pilot, early, at two thirds HP or more).
- Roar and Haze (11% and 20% probe, mostly against a boosted player).
- Explosion (6 to 14%, at a third HP on average: only when doomed, #782).
- Priority finishers: Aqua Jet 30%, Bullet Punch 50% (at under half HP).
- Toxic and Protect (8 to 25%, Protect fails only on a second use).
- Set-up: Swords Dance 14 to 17%, Dragon Dance 14 to 26%, Bulk Up 17%,
  Calm Mind 39%, all at high HP; Curse 8%.
- Weather set by its own Pokemon (Rain Dance 9 to 13%), Reflect 14 to
  22%, Trick Room 14%, Encore 5 to 9%, Perish Song 9%.
- U-turn 10% and Leech Seed 13% in the pilot (none in the probe, where
  other moves won).
- Sleep and paralysis (Sing 33%, Thunder Wave 17%).

Not played (no set uses them until the AI learns them; the later PRs'
AI layers): Volt Switch (0 of 26), Light Screen (0 of 30), Nasty Plot (2%),
Belly Drum (0 of 37), Toxic Spikes, Sandstorm and Sunny Day (0), Rest
(2 to 4%).  Destiny Bond: 0 of 6, too few to tell; it stays on Morty's
Misdreavus as his signature.

### The new moves, measured (touch-up PR 2, 2026-12-02)

`boss-sets-touchup-plan.md`, decisions 7 and 9: three probe teams
(`NEW_MOVES`, `ARCHETYPES_A`, `ARCHETYPES_B` in `tools/boss_tactics.lua`),
each fought once per lead, Hard, 5 seeds; `tools/boss_report.py
--tactics` prints them in its new-moves table.  After this PR's AI fixes:

Plays well (a set may use it):

- Foul Play 41% (Umbreon 63%, Alolan Persian 16% beside Dark Pulse).
- Draco Meteor 64%. It keeps firing after its own drop (58 of 66 chances
  on Dragonite) because the drop cuts its other special attacks as much:
  the AI's damage reads the stage, and Draco is still the strongest.
  Kingdra, with Dragon Pulse beside it, takes the sure Dragon Pulse when
  both knock out.  A nuke as the last Dragon move is played as meant.
- Phantom Force with its Power Herb: 13 of 22 chances (59%) while the
  herb is held, 8 of 69 (12%) once it is spent.  `BossSets.TWO_TURN`'s
  Power Herb rule stands.
- Triple Axel 81% (Weavile 80%, Skill Link Cloyster 83%); Dual Chop 30%.
- The weakening attackers: Snarl 65%, Mud Shot 66%, Struggle Bug 18%
  (Yanmega prefers Air Slash's STAB).
- The spreaders: Discharge 29%, Lava Plume 9% (Magmortar's Thunderbolt
  and Focus Blast won the matchups).
- Priority: Vacuum Wave 38%, Shadow Sneak 9% (Mismagius 11%; Ariados
  0 of 14, it never had the knock-out).  The lethal layer picks them
  when they knock out; otherwise they are the weaker attack.

Fixed in that PR: `Ai.damage` read Triple Kick and Triple Axel as one
hit of their base power, so Triple Axel was never chosen (0 of 42); it
now counts the kicks (`Ai.tripleKicks`: Triple Axel 1 + 2a + 3a^2,
Triple Kick 10/3, Skill Link 6).  A two-turn attack of the enemy's
without a Power Herb is worth half its hit (`Ai.chargeShare`): Phantom
Force was still chosen over Flare Blitz once the herb was spent (25 of
38 uses before).  `Sets.value` counts the kicks the same way and takes
Foul Play at face value on either side.  Every written boss battle on
Hard (2 seeds) is unchanged by the fixes: no set carries these moves
yet.

## The PRs

PR 1 first; the others in parallel after it (gpicart's standing rule).
Each is one development thread.

### PR 1: the table, the tools and the pilot (medium)

- `cart/runtime/battle/challenge/BossSets.lua` and one file per wave under
  `challenge/bosssets/`. A row: `{ species, item, ability, nature, moves,
  add = n }` (`add`: the order of a slot that exists only in a bigger
  team). `Challenge.trainerParty` builds the boss team from it when the
  battle has an entry (new species through `env.newMon`, as
  `Bosses.extend`), else today's path until the waves are done.
- `icons` for every boss of the game, for gpicart's review in this PR.
- `tests/polished_cart_boss_sets_test.lua` against the cache: the row
  exists in the ROM and has the same size and levels; every move is in the
  species' pool at the level (decision 6); the ability is one of the
  species'; the icons are present; the early limits; the "out" list; a
  Choice item or an Assault Vest only on four attacks; an Eviolite only on
  a Pokemon that evolves; one of each luck-free item rule of #821.
- `tools/boss_report.sh [boss...]`: per boss battle, on Hard and Ultra,
  human policy, 5 seeds: the AI's wins, the player's Pokemon knocked out,
  each set move's uses and chances (dead slots), failed moves, switches;
  `--base` for before and after. It also writes the review page of a wave:
  per boss, the old team beside the new one with the species changes
  marked.
- The teams dump gets its ability and nature columns.
- The tactics list, measured.
- The pilot: the eight Johto leaders' first battles (with their added
  slots) and Prof. Elm's four.

### PR 2: the rivals (medium)

Silver's 18 rows and Lyra's 15 (the three starters share the rest of each
team, so about 11 distinct teams), and a review of Cap's and Laser's moves
and items against the same rules (their species stay). Silver's nicknames
(#771, #778) follow the species.

### PR 3: the League and Kanto (medium)

The Elite Four and Lance (both rounds), the eight Kanto leaders' first
battles, Blue, Red, Leaf, Giovanni's team and the Rocket executives
(moves and items; #651's species stay).

### PR 4: the rematches (medium)

The 16 leaders' second battles. The Dojo rematch roster and the rematch
plan (#479-#483) read these teams: its driver runs here.

### PR 5: the special characters (large, may be split in two)

The Kimono Girls, Oak, Ivy, Eusine, Kiyo, Jessie & James and the special
trainers from Lorelei to Rei (about 70 teams). Then the closing step of
decision 3: the test that no boss is left, `SideRows.lua`'s boss rows and
`Bosses.TABLES` removed.

### In every wave's PR

- The review page (old beside new, changes of species with their reason)
  attached for gpicart before the merge.
- `tools/boss_report.sh --base` before and after for the wave's bosses,
  and `tools/ai_report.sh --diff hard,ultra --policy human` for the whole
  game.
- Unit tests, and the `ai`, `challenge` and `scaling` drivers. No full
  battery (playtest rule).

## What to watch

- **Hard may get too hard.** Against the simulated player Hard's bosses
  already win 70 to 100% of the battles from three badges, and the same
  table serves Ultra. Each wave reports the bosses' win rate before and
  after on Hard; a wave that takes a band to 100% is told to gpicart with
  the numbers before the merge, and he decides (soften the early limits of
  decision 6, or leave it). The simulated player is weaker than a person:
  the numbers compare runs, they are not the real difficulty.
- **The sets are the design.** 862 rows written by hand are the work of
  this plan, more than the code; the review pages are how gpicart reads
  them without opening Lua.

## Not in this plan

- Normal: Polished's teams and sets.
- Ordinary trainers (the picker of `Sets.lua`), the Battle Tower and the
  other prebuilt rosters.
- New AI layers. A gap found while measuring the tactics list is fixed in
  the wave's PR when small, else listed here for a plan of its own.

## Changes while coding

### PR 2: the rivals (2026-12-02)

- `bosssets/rivals.lua`: Silver's 18 rows and Lyra's 15, written per
  starter on shared rows.  The team sizes stay the ROM's: Silver's Burned
  Tower and Underground and Lyra's Route 42 are six with one `add` row (the
  former `Bosses.EXTRA` slots, now written), and Ultra does not grow the
  rivals' earlier teams.  Their `Bosses.TABLES` rows and `Bosses.EXTRA`
  entries are gone; the `SideRows.lua` rival rows stay for PR 5.
- One change of species: Lyra's Sunkern 17 (Route 34's battle) is the
  Sunflora of her later teams (30 in every stat can do nothing at 17).
- Silver's one trap a team is the Gastly line's Mean Look (Curse in
  Azalea, Perish Song from the Underground on).  In the Burned Tower a
  leading Haunter never used Mean Look (0 of 18), so that team has none.
- Lyra: no traps and no sleep.  Her first battle (level 5) has the
  starter's two first moves, one bred or tutored move and Protect (the
  test asks for four moves; the dead slots are accepted there).
- Not played by the AI in these battles (boss report, 5 seeds), so out of
  the sets: U-turn (0 of 25 to 83 on every Pokemon that had it), Return and
  Double-Edge beside Brave Bird, Alakazam's Recover and Focus Blast.
- Cap and Laser, every difficulty, moves only: the "out" list (Mud-Slap,
  Screech), what the AI does not play (Sandstorm, Nasty Plot) and Morty's
  80 cap at the Lighthouse (a player can meet Cap there before Morty:
  Dragon Pulse to Power Gem, Aqua Tail to Waterfall).
- Hard win rates against the simulated player, before and after: 0 badges
  53% -> 80%, 1-2 badges 17% -> 63%, 3-4 badges 87% -> 100%, from 5 badges
  100% both.  gpicart kept them as they are (2026-12-02).

### PR 4: the rematches (2026-12-02)

- The sixteen teams are the fifteen leaders' second
  rosters and Blue's (`BLUE2`), all six at levels 70 to 75 and fought after
  Red, so `badges = 16` and no early limits.  No species changed.  The PR 1
  test allowed no evasion at all, ignoring `BossSets.EVASION_KEPT`; it now
  allows Koga and Janine one Pokemon each, and Janine's Crobat keeps
  Double Team (gpicart).
  The Hard band was already at 100% before the wave (Polished's teams won
  14 of the 16 rematches in every seed), so its report reads the player's
  knock-outs and the dead slots rather than the wins.
  The first report left twenty status and setup slots unused (Toxic,
  Protect, Leech Seed, Thunder Wave, Roar, Sing, Will-O-Wisp, Swords
  Dance where the boss wins before it would set up); gpicart chose to turn
  them into attacks the Pokemon learns, and the plans now say so.
