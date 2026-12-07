# The economy

Phase 29, PR 6. Every source and sink of money and BP the cart adds or changes. The tables below are printed by `tools/economy.lua` from the modules' own constants, so they follow the code. Rows marked ROM are Polished's and are written by hand. To refresh them, run `POKEPORT_POLISHED_CACHE=<cache> lua tools/economy.lua` and paste the output under "The tables".

## The findings

- **The house comes late.** The agent offers it at 4 badges for ¥100,000. Beating every trainer once up to Pokemon of about level 30 pays at most ~¥51,000, and less once Poké Balls and potions are bought. So the house arrives around badge 6 or 7. The upgrades open at 3 and 4 badges (dummy, Day Care, TM counter), but they all wait for the house.
- **The visitor's battle pays 1 BP**, the least of the cart's daily battles. The wanderer pays 3.
- **BP.** The capped daily sources give 12 BP a day at four badges, 14 after the Hall of Fame and 17 after Red. One Battle Tower run of seven fights from a streak of 0 gives 20, and runs are uncapped. The BP marts' items cost 16 to 64. Nothing here needs changing.
- **Money after Red.** The sixteen leaders' daily rematches pay about ¥1,875 each (base 25 x level 75), so about ¥30,000 a day. The TM counter's top tier (¥50,000) is two days of rematches.
- The Day Care and the dummy say 3 badges, but the house they belong to needs 4. This has no effect in play.

Proposed to me (one yes or no each): the house at ¥60,000; the visitor's battle at 3 BP. The findings above describe the game before the change; "Accepted" says what changed.

## CASUAL (phase 30)

With the CASUAL option on, everything the cart charges in money is half (`Options.price`: rounded down to ¥100, never under ¥100), the house is given with its trainer, and every trainer pays double (`Options.payFactor`). ROM marts, ROM fees and BP are untouched. The tables' CASUAL column is printed by the same tool.

## Accepted

I said yes to both:

- The house: ¥100,000 to **¥60,000** (`House.PRICE`), still at four badges.
- The visitor's battle: 1 BP to **3 BP** (`HouseVisitors.BP`), the wanderer's pay.

Later (2026-12-07) I cut the house and its upgrades again, so that what opens in the middle of the game is bought with what the game pays by then (at four badges, every trainer beaten once pays about ¥51,000 before the shops):

- The house: ¥60,000 to **¥10,000**.
- The upgrades: three to five badges at most ¥7,500 (the dummy, the second plots and the gardener ¥5,000; the Day Care, the TM counter and the Tutor Master ¥7,500); six and seven badges ¥10,000 (the catalogue, BOUTIQUE, CANDY); the trainer ¥25,000; the pen's levels ¥10,000, ¥15,000 and ¥20,000; the record player ¥2,000. All of them ¥139,500, the house with them ¥149,500 (it was ¥570,000).

## The tables

### BP sources

| Source | Opens | BP | How often | From | Note |
|---|---|---|---|---|---|
| Daily missions | start | 9 | day | cart | 3 missions x 3 BP, plus an item each |
| Wandering trainer | 2 badges | 3 | day | cart | from badge 2; won or lost, once |
| Rocket heist (executive) | Radio Tower | 5 | 3 days | cart | one place every three days |
| House visitor's battle | house + a rival's last battle | 3 | day | cart | one day in four nobody; 4 of the 6 visitors fight |
| Weekly cup | Hall of Fame | 8 | week | cart | 2 BP a fight, 8 for the cup, and a GOLD_BOTTLE_CAP |
| Champion's challenger | Red | 3 | day | cart | 3 BP, +1 per 5 defenses, up to 10 |
| Cap and Laser's summit | Red + both last battles | 5 | week | cart | 10 the first time |
| COMPLETION's prizes (Elm) | each row's 25-100%, the total's 100% | 330 | once | cart | 50 BP the total's 100%, 280 BP the rows (Decor, Facility, Pokedex), plus items |
| Battle Tower / Factory run | Olivine | 20 | run | ROM | 7 fights, 1-5 BP each from streak 0, up to 8 a fight; uncapped |
| Battle Hall / Arcade run | Kanto annex | 1-8 | run | ROM | per fight by rank or streak; uncapped |

### BP sinks

| Sink | BP | From | Note |
|---|---|---|---|
| BP marts (Polished's six lists) | 16-64 | ROM | held items, Rare Candy 16, Ability Cap 32, PP Max 64; Choice items 48 |

### Money sinks (¥)

| Sink | Opens | ¥ | CASUAL ¥ | Per | From |
|---|---|---|---|---|---|
| The house | Cherrygrove | 10000 | 0 | once | cart |
| Upgrade: RECORD PLAYER | 0 badges | 2000 | 1000 | once | cart |
| Upgrade: DUMMY | 3 badges | 5000 | 2500 | once | cart |
| Upgrade: DAY CARE | 3 badges | 7500 | 3700 | once | cart |
| Upgrade: GARDEN | 5 badges | 5000 | 2500 | once | cart |
| Upgrade: CATALOGUE | 6 badges | 10000 | 5000 | once | cart |
| Upgrade: TM COUNTER | 4 badges | 7500 | 3700 | once | cart |
| Upgrade: TRAINER | Hall of Fame | 25000 | 12500 | once | cart |
| Upgrade: TUTOR MASTER | 4 badges | 7500 | 3700 | once | cart |
| Upgrade: GARDENER | 5 badges | 5000 | 2500 | once | cart |
| Upgrade: BOUTIQUE | 6 badges | 10000 | 5000 | once | cart |
| Upgrade: CANDY | 7 badges | 10000 | 5000 | once | cart |
| Upgrade: PEN I | 6 badges | 10000 | 5000 | once | cart |
| Upgrade: PEN II | Hall of Fame | 15000 | 7500 | once | cart |
| Upgrade: PEN III | Red | 20000 | 10000 | once | cart |
| TM counter, power <= 70 | 4 badges | 10000 | 5000 | a TM | cart |
| TM counter, power <= 85 | 8 badges | 20000 | 10000 | a TM | cart |
| TM counter, power <= 100 | 12 badges | 30000 | 15000 | a TM | cart |
| TM counter, power <= any | 16 badges | 50000 | 25000 | a TM | cart |
| Egg move tutor | Route 34 | 3000 | 1500 | a move | cart |
| Goldenrod tea / effort edit | Goldenrod | 500 | 200 | each | cart |
| Underground market: BOTTLE_CAP | Radio Tower | 10000 | 5000 | each | cart |
| Underground market: ABILITY_CAP | Radio Tower | 10000 | 5000 | each | cart |
| Mr. Hyper's brother and the house's trainer: ABILITY_CAP, ABILITYPATCH | CASUAL only | - | 1000 | each | ROM price |
| Underground market: RARE_CANDY | Radio Tower | 4800 | 2400 | each | cart |
| House clerk: RARE_CANDY (3 a day before the Hall of Fame) | 7 badges + CANDY | 4800 | 2400 | each | cart |
| Day Care fees (both Day Cares) | Route 34 / house | 100 + 100/level | 100 + 100/level | each | ROM |

The house with every upgrade: ¥149500 (with CASUAL ¥57100, the trainer given with the house).

With CASUAL every trainer pays double (Options.payFactor, before the Amulet Coin's own doubling); BP is not touched.

### Money sources

| Source | ¥ | From | Note |
|---|---|---|---|
| Trainers, leaders' daily rematches, wanderer, visitors, heist executive | class money | ROM | the class's base pay x the last Pokemon's level; the cart only adds fights |
| Missions' Nugget, lot finds, heist prizes (sold) | items | ROM | shop's half price |

Every trainer beaten once (the cache's trainers, the engine's reward):

| Last Pokemon's level up to | ¥ in all |
|---|---|
| 20 | 26263 |
| 30 | 50918 |
| 50 | 161319 |
| 100 | 536052 |

### Capped BP a day and a week (facilities apart)

| Point | BP a day | BP a week |
|---|---|---|
| Four badges | 12.0 | 84 |
| Hall of Fame | 15.2 | 114 |
| After Red | 18.2 | 140 |
