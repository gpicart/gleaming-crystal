# Plan: Lyra, Cap and Laser tell you what there is

Written 2026-12-01 from a brainstorm. I asked that, between Lyra, Cap and Laser, the game tells the player about its many events, characters and useful things, so nobody misses them. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 12e0429 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on `phase30-plan.md` (Lyra's calls, `Announce.lua`), `rival-phone-plan.md` (Cap and Laser on the phone, `RivalPhone.lua`), `pokegear-phone-plan.md` (the list, its marks and the SELECT page) and `rival-dialogue-plan.md` (their voices).

## Where we are

- **Lyra already calls six times** (`Announce.lua`), once each when one of the cart's systems opens: the Pokégear and a first Pokémon (the missions, the alpha, the outbreak), two badges (the wanderer), four badges (the house), the Radio Tower freed (the heists, the Underground seller), the Hall of Fame (Kanto's extras, the weekly cup) and Red (the leaders' rematches, the challenger). Prof. Elm calls instead until her number is in the phone. The calls go through the engine's special-call slot (id 200), on a map load, never over a ROM call. Super Fly's call (Celadon, its own thread) is one more of these.
- **Cap's and Laser's numbers come early**: after their first battles, at Route 31's gate and on Route 33. During the story, calling them gets a short line in character (`rivals/Calls.lua`'s `idle`) and their row has no place and no mark, so the ambushes stay a surprise.
- **Nobody tells the player about the rest.** The GUIDE lists everything, but only for a player who opens it. Many things are met only by walking up to them (the mint tea, the egg-move tutor, the Tree Mallet), are off by default (EFFECTIVENESS, CATCH RATE, REMATCH) or sit behind the house's upgrades.
- **The phone already rings at random.** Polished's registered trainers ring on a countdown (`PhoneCalls.lua` halved it to about one call every 13 to 15 minutes of walking); the engine draws the caller among the contacts in the book whose row allows a call at this hour (`Phone.availableCallers`). Lyra's, Cap's and Laser's rows allow none (`callerTime = 0`).
- **The phone list has a blue "!" mark** for news (Ralph's Qwilfish, Anthony's Dunsparce...), drawn by `ui/PhoneList.lua` from `PhoneBook.marks`.

## What the player gets

- **A list of tips**, each owned by one of the three and fitting their character:
  - **Lyra** cares for Pokémon, catches them and knows the places: the DexNav, the Tree Mallet, Kurt's Apricorns, the egg-move tutor, the radio stations, the house's garden, pen and yard.
  - **Cap** prepares everything: EFFECTIVENESS, the bag's tricks, the mint tea and the stones, and the house's upgrades that help plan a team (the dummy, the TM counter, the Tutor Master, the catalogue, the trainer).
  - **Laser** wants the next fight: REMATCH, DIFFICULTY, Trial Isle and its Arcade, the Orange gyms, and three of Lyra's six calls (below).
- **A tip opens** with the story (a badge, a place, the house), and is **found** once the player has used the thing on their own: a tip already found is never told.
- **The blue "!"** on a friend's phone row while they have an open tip not told yet. The SELECT page says "Has a tip for you!".
- **Calling them** tells their next tip: their greeting, the tip, and the tip is told. With none, they say what they say today (Cap's and Laser's `idle`, Lyra's own Polished line).
- **They call at random, as Polished's trainers do, and only while they have a tip.** No call of their own is added: while one of the three holds an open tip, they are one more name in the engine's random draw; once they have told everything that is open, they are out of it until something new opens. A random call from them tells one tip.
- **Laser takes over three of Lyra's calls**: the wanderer, the heists and Red's. Each rings at once as today, in his words. Lyra keeps the Pokégear's, the house's and the Hall of Fame's. Until his number is in the phone, Lyra (or Elm) says it as today.
- **With EXTRAS Off** there are no tips, no "!" and no random calls from the three, as there are none of Lyra's calls today. A tip opened then waits.

## Decisions for me

Taken in the brainstorm (2026-12-01):

1. **The phone only.** No tips at the house visits: a player without the house would miss them all.
2. **No calls of their own.** The tips ride Polished's random calls; a friend with nothing new is out of the draw.
3. **The wanderer, the heists and Red's call go to Laser.**
4. **The "!" on their row**, the news mark already in the list (mock in the brainstorm: a real shot of the phone card).
5. **No tip is a sure call.** The six announcements (three Lyra's, three Laser's) and Super Fly's stay sure calls.

Left for this review, with the plan's proposal; say so to change one:

6. **The order of a friend's tips** is the order they open in; two opened by the same event go in the table's order.
7. **The greetings rotate** among three per friend and way (they call, you call), so no line becomes a refrain (my rule for Cap and Laser from `rival-dialogue-plan.md`).
8. **A tip is told once.** Calling again with nothing new gets the usual line; the GUIDE keeps every entry for a second reading.
9. **The "!" does not count in the AGENDA's or the home dock's numbers**: those count things to do, a tip is not one.
10. **A save already past many things** (my playtest) is seeded on its first load: every tip whose thing is found is told silently, the rest wait, so the three may show a "!" at once.

## The lines (my characters: to approve or rewrite)

`/` is a new box. Each line fits the 18 glyphs of a box ({PLAYER} counted as seven; checked). `{PLAYER}` is the player's name.

### The greetings

One opens each tip. A box of its own.

| Who | They call (one of three, in turn) | You call them (one of three, in turn) |
| --- | --- | --- |
| Lyra | Hi, {PLAYER}! It's Lyra!<br>{PLAYER}? Lyra here!<br>Hey, {PLAYER}! Got a second? | Oh, {PLAYER}! Good timing!<br>Lyra here! I was about to call you!<br>Hi! I've got news for you! |
| Cap | Cap here! Got a minute, {PLAYER}?<br>Hey! Cap here.<br>{PLAYER}? Cap. I found something. | Cap here! Perfect timing.<br>Oh, it's you! I have a tip ready.<br>Cap! Listen, this one's good. |
| Laser | It's Laser. Don't get used to this.<br>Laser. Listen up, I'll say it once.<br>It's me. Laser. Quick one. | What? ...Fine. One thing.<br>You again. OK, since you called.<br>Laser. Make it fast. Oh, right. |

### The tips

The "Found when" column says what marks the tip told without a word. Where no module records the thing yet, the tip module adds a first-use mark (see Design).

**Lyra**

| Key | Opens with | Found when | Line |
| --- | --- | --- | --- |
| `gift` | the Pokégear | the MYSTERY GIFT row used once | The PC in your room has a gift for you every day. / Look for MYSTERY GIFT on it! |
| `dexnav` | the Pokédex | the DexNav opened once (a new first-use mark) | Did you see the DexNav? It's under the Pokédex in your menu. / It shows who lives on each route! |
| `sumdex` | the Pokédex | START on a summary used once (first-use mark) | In a Pokémon's summary, press START! / It opens its Pokédex page, with its moves! |
| `today` | the Pokégear's map card | SELECT's Today opened on the map once (first-use mark) | On your Pokégear's map, press SELECT! / It lists today's events, north to south! |
| `radio` | the radio card | 11.5, 14.5 or 17.5 tuned once (first-use mark) | Try 11.5 and 14.5 on your radio! / Nonstop music, calm or for battles. / And 17.5 has the day's news! |
| `mallet` | Bugsy's badge | the Tree Mallet in the bag | The Headbutt man in Ilex Forest has a present now. / A Tree Mallet! It shakes trees, no Pokémon needed! |
| `eggtutor` | Route 34 visited | the Day-Care daughter taught a move once | The Day-Care couple's daughter teaches egg moves! / She's in their house on Route 34. |
| `apricorn` | Kurt back home from the Slowpoke Well | Kurt made a ball once | Kurt is home in Azalea again! / Bring him Apricorns and he makes special balls. / Your Apricorn Box shows what you have, too! |
| `catchrate` | Kurt back home | CATCH RATE not Off | Kurt says every ball has its odds! / Turn on CATCH RATE in Options. Your bag shows them in battle! |
| `garden` | the house | a plot planted once | Your yard has a field, right? / Plant Berries or Apricorns there. They're ready the next day! |
| `lot` | the house, with a Pokémon in a box | one of the lot talked to once | Your boxed Pokémon play in your yard! / Talk to them. They like it, and some find things! |
| `pen` | the house | a pen visitor battled once | Wild Pokémon visit the pen in your yard! Morning, day and night. / Some are rare. And Sweet Honey on the tree brings more! |
| `daycare` | the house and three badges | the DAY CARE upgrade bought | My mom's friend in Goldenrod sells a Day Care for your basement! / Two more Pokémon growing at home! |
| `chain` | the Nav Booster | a DexNav chain of 5 | Elm's Nav Booster makes chains! / Battle the same Pokémon again and again. The next ones get better! |
| `photo` | the Hall of Fame and the house | the Champion Photo set up | You're in the Hall of Fame! Hang your Champion Photo at home! |

**Cap**

| Key | Opens with | Found when | Line |
| --- | --- | --- | --- |
| `effect` | the first badge | EFFECTIVENESS on | My secret? I know what hits hard. / Turn on EFFECTIVENESS in Options. Every move gets a mark! |
| `sort` | the first badge | a pocket sorted once (first-use mark) | Messy bag? Press START in it. / Sort by name or quantity, or see it as a grid! |
| `select` | an item used in a battle | SELECT on the battle menu used once (first-use mark) | Battle trick: on the menu, SELECT uses your last item again. / A ball, a potion. No digging! |
| `tea` | Goldenrod visited | a cup of mint tea drunk | The Flower Shop lady in Goldenrod brews mint tea. / It changes a Pokémon's nature. Half my strategy is right there! |
| `stones` | Goldenrod visited | a stone bought from the clerk | The stone clerk on Dept. Store 4F in Goldenrod sells every stone. / Evolve right when it suits you! |
| `dummy` | the house and three badges | the practice dummy bought | I test my moves on a dummy. / Get one for your basement from the agent in Goldenrod! / It shows the damage of every hit! |
| `tms` | the house and four badges | the TM counter bought | Missing a TM? Your basement can sell them all! / Ask the agent for the TM counter. |
| `tutor` | the house and four badges | the Tutor Master bought | The house agent sells a Tutor Master. Free tutor moves and egg moves, any time! |
| `shop` | the house and six badges | the catalogue clerk bought | Shopping takes too long. Get the catalogue clerk for your basement! / He sells what the marts sell, at home! |
| `trainer` | the Hall of Fame and the house | the home trainer bought | Champion now, huh? The agent has a trainer for your basement. / Hyper Training, EVs, mint tea. All at home! |

**Laser**

| Key | Opens with | Found when | Line |
| --- | --- | --- | --- |
| `rematch` | the first badge | REMATCH on | Beat a trainer? Fight them again. / Turn on REMATCH in Options. More battles. Good. |
| `hard` | two badges | DIFFICULTY not Normal | Too easy for you? It is for me. / Set DIFFICULTY to Hard. Then we'll talk. |
| `trial` | the Hall of Fame | Trial Isle visited | A sailor at Vermilion's ferry gate sails to Trial Isle. / Ten floors of fights. My kind of place. |
| `arcade` | Trial Isle visited | the annex entered | Trial Isle has a second building. / The Battle Arcade: a roulette before each fight. Chaos. / I love it. |
| `orange` | Shamouti Island visited | an Orange badge | The Orange Islands have four gyms. / Hidden. Rudy's is behind Shamouti's Merchant door. / Find the rest yourself. |

### Laser's three calls

His own words for three of Lyra's six (`Announce.LINES`' `wanderer`, `radio`, `red`). Lyra's and Elm's lines for them stay, for a save without his number.

| Milestone | Laser's line |
| --- | --- |
| Two badges (the wanderer) | Laser. There's a trainer wandering Johto. / Strong, too. A new route every day. Your AGENDA says where. Go. |
| The Radio Tower freed (the heists, the Underground seller) | You kicked Team Rocket out? Hmph. / Some squads still rob places. The AGENDA says where. / Go crush them. And there's a seller down in the Underground. |
| Red beaten (the leaders' rematches, the challenger) | You beat Red? I'm next. Watch. / Meanwhile, the Gym Leaders want rematches. And someone wants your title. / Check your AGENDA. |

No line tells a secret the game keeps (the cup's rival in the final, the summit).

## Design

### The tips (`cart/runtime/Tips.lua`, lines in `cart/runtime/rivals/TipLines.lua`)

- **`Tips.LIST`**: `{ key, who = "lyra" | "cap" | "laser", opens = fn(env), found = fn(env) }`, in the tables' order. `env` reads the save through the modules that own each thing (badges, `House.owned` and the upgrades, the visited maps, the options, the bag, the events: Kurt back home, the Radio Tower), the way `Guide.lua` reads its `when`.
- **The record**: `save.gleamingTips = { told = { key = true }, used = { key = true }, turn = { lyra = n, cap = n, laser = n } }`. `turn` rotates the greetings.
- **`Tips.pending(save, who, env)`**: the first tip of `who` that is open, not told and not found. A tip found before it is told is marked told then (so it never comes back).
- **`Tips.use(save, key)`**: the first-use mark for the things nothing records yet: the DexNav opened, a summary's START, the map's Today, a playlist or news station tuned, a pocket sorted, SELECT on the battle menu. One line in each of those places (a wrap where the module is the cart's, `Patch.wrap` otherwise).
- **`Tips.tell(save, who, way)`**: the greeting of `way` ("in" or "out") in turn, then the tip's line; marks it told. Answers nil when nothing is pending.
- **Seeding**: on the first load with this feature, every found tip is told silently.
- Lines are checked by `Rivals.lineErrors` in a unit test.

### The calls out and the "!"

- **Cap and Laser**: `RivalPhone`'s callee script asks `Tips.tell(save, key, "out")` first; with nil, as today (a rematch waiting comes first: the house and the summit lines win over a tip).
- **Lyra**: her contact (5) is Polished's. Her row's `calleeKey` is pointed at a cart script that asks `Tips.tell(save, "lyra", "out")` and, with nil, runs Polished's own callee script (`62:53a9`), so her ROM answers are untouched.
- **The mark**: `RivalPhone.info` adds `{ kind = "news", text = "Has a tip for you" }` when `Tips.pending` answers, after the swords. Lyra's row gets it through `state.phoneInfo` (ui/Pokegear.lua), wrapped for contact 5. `ui/PhoneInfo.lua`'s news line takes a whole text instead of adding " now!".
- **Not counted** by the dock's bubble or the AGENDA (decision 9): they read the rematch and item marks only, which a test pins.

### The random calls

- **`Phone.availableCallers` is wrapped**: after the engine's list, the cart adds 5, 60 and 61 when the contact is in the book, `Tips.pending` answers for them, EXTRAS is on and they are not on this map. The draw (`chooseRandomCaller`), the countdown, the coin flip and the signal stay the engine's.
- **Their caller script**: a cart script for each of the three that says `Tips.tell(save, who, "in")`. Lyra's row gets a `callerKey` pointing at hers; her special calls keep their own scripts (they go through `Phone.SPECIAL_CALLS`). If the tip went between the draw and the ring, the friend says their usual line.
- `docs/dev/cart-seams.md` gains the wrap on `Phone.availableCallers` and Lyra's row's two keys.

### Laser's three calls (`Announce.lua`)

- `Announce.CALLER = { wanderer = "laser", radio = "laser", red = "laser" }`: those three ring from Laser's contact (61) when his number is in the book, with `Announce.LASER_LINES`; else from Lyra or Elm as today. The queue, the seeding and the one-slot rule are unchanged. The special-call row 200 takes its contact from the call queued, as it already does for Elm.

### Docs

- `docs/extras.md`: "Lyra's calls" becomes "Friends' tips and calls" (the tips, the "!", the random calls, Laser's three).
- The GUIDE: the "Lyra's calls" entry becomes "Friends' tips", with where (the phone) and when (from the Pokégear).
- README: one line under the extras' list, and the CHANGELOG.

### Drivers and tests

- Unit tests without the ROM: every tip has a teller, an `opens` and a `found`; `pending` follows the order and skips found ones; a found tip is marked told; `tell` rotates the greetings; seeding; the wrap of `availableCallers` adds a friend only with a tip, in the book, off this map and with EXTRAS on; Laser's three calls fall back to Lyra without his number; every line within 18 glyphs.
- `cart/tests/drivers/rivalphone.lua` gets a part: Cap with a tip shows the "!", calling him says a greeting and the tip, the "!" goes, the next call is his idle line. A new `tips.lua` driver: a forced random draw rings Lyra with a tip; Laser's wanderer call at two badges; EXTRAS Off: no "!" and no call. `announce.lua` runs as before for Lyra's three.
- No full battery while I am playtesting: the unit tests and those drivers.

## The PRs

1. **The tips and the calls out.** `Tips.lua`, `TipLines.lua`, the first-use marks, the "!", calling the three, the seeding, the unit tests and `rivalphone.lua`'s part.
2. **The random calls and Laser's three.** The wrap of `availableCallers`, the caller scripts, `Announce.lua`'s split, `tips.lua`, the docs (extras, GUIDE, README, CHANGELOG).

## Changes while coding

PR 1 (the tips and the calls out):

- **The stone clerk**: no hook tells a purchase from his shop, so `stones` is found once the player talks to him (his script marks it before the shop opens).
- **Kurt**: `apricorn` is found once Apricorns are given to him (the ball comes the next day).
- **The dock's count**: Polished's news marks still count as before; only the tip's mark (it carries `tip`) is left out (decision 9).
- **Drivers**: the tips follow the drivers' extra-rivals switch (`Rivals.state.off`), so the story drivers see no "!" and no tip; `rivalphone.lua` keeps them.

PR 2 (the random calls and Laser's three):

- **Laser's three lines** live with the tips' lines (`rivals/TipLines.lua`'s `LASER_CALLS`), written as the plan writes them and wrapped by the same rule; `Announce.lua` reads them.
- **Cap's and Laser's rows** carry their `callerKey` in `RivalPhone.row`; Lyra's is pointed at the cart's script with her callee, Polished's own kept as the fallback.
- **The GUIDE**: "Lyra's calls" became "Friends' calls" (who calls for what), and "Friends' tips" is a new entry, rather than one entry for both.
