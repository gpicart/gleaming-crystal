# Plan: hints for the events nothing points at

This plan comes from a sweep on 2026-12-07 (thread "List events the player can miss"). After the Rainbow Wing call (#966) I asked which other optional events a player can walk past because nothing in the game names them. Claude read Polished 3.2.3's scripts and the cart's calls, tips, GUIDE and NPC hints, and sent a list sorted by how hidden each event is. I chose the four recommended hints: a call for Celebi (and, a few minutes later, Kurt giving the GS Ball instead of the Wonder Trade), a call for Giovanni, a hint for the Galarian birds, and GUIDE entries for the rest.

The work is one coding PR. There are no players yet, so nothing here keeps old saves working beyond what `Announce.seed` already does.

The plan is written on `main` at f60d543.

## What was checked before planning

- **Celebi.** The GS Ball only comes from a Wonder Trade at Goldenrod's PokéCom Center once `EVENT_BEAT_ELITE_FOUR` (73) is set and `EVENT_GOT_GS_BALL_FROM_POKECOM_CENTER` (727) is not (`DoWonderTrade`, the cart's `WonderTrade.gsBallDue`). Kurt keeps it a day, then the Ilex shrine takes it and Celebi comes at level 30. No line in the game tells the player to trade; only `docs/extras.md` says it. Celebi is the one legendary that does not come back after the League if it faints.
- **Giovanni and the armored Mewtwo.** `IlexForestShrineScript`: with `EVENT_TIME_TRAVEL_FINISHED` (730) not set and a Celebi in the party (`checkpoke CELEBI`), reading the shrine starts the trip to the past with Lyra: Route 22, Giovanni's cave in Tohjo Falls (`GIOVANNI2`) and Cinnabar's lab (`GIOVANNI1`, the Mewtwo in armor). Kurt's line after the catch only says that people who tamper with the shrine disappear. A catch sets `ENGINE_PLAYER_CAUGHT_CELEBI`.
- **The Galarian birds.** Candela, Blanche and Spark stand in `ROCKET_HIDEOUT_B4F`, under Celadon's Game Corner (the switch behind the poster), only in the evening and at night (`checktime EVE | NITE`). Each one beaten gives a lure (Harsh for Moltres, Potent for Articuno, Malign for Zapdos) and they name the Great Tree of Cherrygrove Bay, where the lure calls its bird at 65. Nothing leads to the three of them.
- **Cynthia.** The signpost of the small chamber on Ruins of Alph's outside (`RUINS_OF_ALPH_SINJOH_CHAMBER`) warps to Mystri Stage: an Egg, and her battle once the Elite Four are beaten. Her rematch is in the Sinjoh Ruins house.
- **Mew.** The Old Sea Map is an item ball in Pokémon Mansion B1F; with it the Seagallop sailor in Vermilion sails to Faraway Island.
- **Trainers met by walking up to them**, none of them named anywhere:

  | Who | Where | Condition |
  |---|---|---|
  | Steven | Embedded Tower (Route 47) | battles after the Elite Four |
  | Lorelei | Ice Path B3F | battles after the Elite Four |
  | Agatha | Soul House, Lavender | none |
  | Kukui | Route 22 | none; a stronger team after the second League win |
  | Bill | his house, Cerulean Cape | Raikou, Entei and Suicune caught |
  | Valerie | Bellchime Trail | mornings, after Suicune's battle |
  | Maylene | Celadon Café | none |
  | Flannery | Safari Zone West rest house | none |
  | Katy | Noisy Forest | none |
  | Rei | Ecruteak's shrine | once a day |
  | Victor | Route 19 beach house | a Pikachu that knows Surf |
  | Imakuni | Celadon University, classroom 1 | none |

- **Already hinted, left alone:** Ho-Oh (`rainbow` call), Mt. Silver and Oak (`silver`), Lugia (the shrine guardians and Melody), the Hisuian Typhlosion (Mr. Fuji's line in `NpcHints`), Mewtwo (the cave's guard leaves after Blue), Yellow's Dojo rematch, Leaf (Red hands the Mystic Ticket himself), the Bloodmoon Ursaluna (it stands in sight in Murky Swamp).
- **The cart's channels**: `Announce.lua` (Lyra's one-time calls, Elm before her number, they follow EXTRAS; the last two keys are `silver` and `rainbow`), `NpcHints.lua` (a ROM line replaced by the cart's while the ROM's still opens the same way) and `Guide.lua` (one screen an entry, `module` checked by `tests/polished_cart_guide_test.lua`).
- **Not checked:** the address of the Game Corner line in the cache (`NpcHints` keys are `bank:address`), and whether `world:engineFlagId("ENGINE_PLAYER_CAUGHT_CELEBI")` answers as it does for the beasts. The coding thread checks both first.

## Decisions

### 1. Kurt has the GS Ball, and Lyra calls about it (`gsball`)

After the sweep I said I did not want the GS Ball to be a chance find in the Wonder Trade: Kurt, or someone, should give it.

**Kurt gives it.** Once the Elite Four are beaten, talking to Kurt in his house starts the chain at the point where Polished's ball starts to shake (`.NotMakingBalls` in `KurtsHouse.asm`): he has found the ball himself, it shakes in his hands, he runs out, and outside he hands it over as Polished's script already does. From there nothing changes: the forest is restless, the shrine takes the ball, Celebi comes. There is no ball to bring him and no day to wait. A ball order in progress is given first, as now.

His line in the house (instead of `KurtsHouseKurtThisBallStartedToShakeText`):

> <PLAYER>! Good / timing!
>
> A Pichu with odd / ears turned up at / my door with this / old Ball.
>
> Gold and silver. / I've never seen / one like it.
>
> …Huh? It started / to shake!

Outside, "<PLAYER>, here's / your GS Ball back!" becomes "<PLAYER>, take / this GS Ball!", and after the ball he gives the Pichu:

> And take the Pichu / along. It won't / leave that Ball / alone!

**The Pichu comes from Kurt too** (asked right after the first version of this plan). The spiky-eared Pichu is the same one the Wonder Trade gave (level 30, the player's own, `WonderTrade.GS_PICHU`), handed over in Azalea right after the ball; with a full party it goes to the PC as every gift does (#949). The Wonder Trade no longer has a fixed first trade after the League: every trade is a random one.

**The call.** Reached with the Elite Four beaten (73) and Kurt's ball not yet shown (`EVENT_GOT_GS_BALL_FROM_POKECOM_CENTER`, 727, which the cart now sets at Kurt's). Dropped from the queue if the player visits Kurt first. After `hof` in `Announce.ORDER`, so it rings on a later map than the Champion call. Lyra, Elm without her number. It follows EXTRAS; Kurt's ball does not.

Lyra:

> {PLAYER}! It's / Lyra!
>
> I ran into Kurt in / Azalea Town.
>
> He found an odd / old Ball at home / and wants you to / see it.
>
> Go visit him when / you can!

Elm:

> {PLAYER}? It's / PROF.ELM!
>
> KURT rang me from / AZALEA TOWN.
>
> He found an odd / old BALL at home / and wants you to / see it.
>
> Go visit him when / you can!

### 2. Lyra's call for the shrine (`shrine`)

Reached with `ENGINE_PLAYER_CAUGHT_CELEBI` set and `EVENT_TIME_TRAVEL_FINISHED` (730) not set. Dropped if the trip is made first. Lyra walks up at the shrine in Polished's scene, so she is the one who calls. It does not say what waits there.

Lyra:

> {PLAYER}! You / caught Celebi?!
>
> Kurt told me all / about it!
>
> He says the shrine / in Ilex Forest has / felt strange ever / since.
>
> Take Celebi with / you and look at / the shrine again. / Be careful!

Elm:

> {PLAYER}! It's / PROF.ELM! You / caught CELEBI?!
>
> KURT told me all / about it!
>
> He says the shrine / in ILEX FOREST has / felt strange ever / since.
>
> Take CELEBI with / you and look at / the shrine again. / Be careful!

### 3. The Galarian birds: a line in the Game Corner

The man beside the slots in Celadon's Game Corner (`CeladonGymGuyText`, the one saving coins for a prize Pokémon) gains a last box through `NpcHints`:

> Odd thing, though. / At night, three / trainers slip / behind that poster / in the back.

No call: it is a rumour heard in the place, as the Route 48 nurse's and Mr. Fuji's.

### 4. GUIDE entries

Five entries in **Places**, shown as every other entry is, with EXTRAS On or Off (they describe the game, not an extra):

| Title | Text | Where | Opens |
|---|---|---|---|
| Celebi | Kurt gives you an old ball, the GS Ball, and the Pichu that brought it. The Ilex Forest shrine takes it and Celebi comes. It comes once: save first. | Kurt's house in Azalea; Ilex Forest. | After the Elite Four. |
| The shrine again | With Celebi in your party, look at the Ilex Forest shrine once more. | Ilex Forest. | With Celebi caught. |
| Galarian birds | Candela, Blanche and Spark meet under the Game Corner in the evening and at night. Each one beaten gives a lure, and the Great Tree answers it with a bird. | Celadon's Game Corner, behind the poster; Cherrygrove Bay. | Once you reach Celadon. |
| Faraway Island | An Old Sea Map lies in the Pokémon Mansion's basement. The Seagallop sailor reads it and sails to an island where Mew plays. | Cinnabar's mansion; Vermilion's ferry gate. | Once you reach Cinnabar. |
| Special trainers | Strong trainers wait off the road: Steven, Lorelei, Agatha, Kukui, Bill, Valerie, Maylene, Flannery, Katy, Rei, Victor, Imakuni and Cynthia. Most have a gift. | The table above, in a few words each; Cynthia through the small chamber of the Ruins of Alph. | Most always; Steven, Lorelei and Cynthia battle after the Elite Four. |

"Special trainers" will likely need two screens' worth of places; if one entry cannot hold them, it splits in two ("Johto's" and "Kanto's") rather than dropping names.

The "Friends' calls" entry lists the two new calls.

### 5. Docs

CHANGELOG and `docs/extras.md` (the Celebi paragraph, the calls' list, the NPC hints, the GUIDE entries) in the same PR.

## The PR

1. Kurt's GS Ball: his script and two lines, the Pichu as his gift, and the Wonder Trade's fixed trade removed (`WonderTrade.lua`).
1. `Announce.lua`: keys `gsball` and `shrine` (flags, `reached`, `progress`, lines, Elm's lines, the drop from the queue as `silver` and `rainbow` do).
2. `NpcHints.lua`: the Game Corner row.
3. `Guide.lua`: the five entries and the "Friends' calls" text.
4. Tests: the Announce unit test (reached, dropped, order), the 18-glyph check on the new lines, the guide test, the NpcHints test; the `announce` driver gains a step for each call; a driver step talks to Kurt after the League and walks to the shrine.
5. CHANGELOG, `docs/extras.md`.

## Changes while coding

- **Checked first.** The Game Corner line is `1f:7bac` in the cache (the only object that uses it, the man at (8,10)); `world:engineFlagId("ENGINE_PLAYER_CAUGHT_CELEBI")` answers as the beasts' flags do, and the shrine's script sets it on a catch.
- **How Kurt gets there.** `KurtGsBall.lua` sets the three events the trade and the hand-over set (727, 289, 290) on arrival in his house, while no Apricorn order is in his hands, so Polished's own script runs from `.NotMakingBalls`. Azalea's scene gains one op of the cart's after `verbosegivekeyitem GS_BALL` for the Pichu.
- **The Pichu's form.** The old trade named it `SPIKY_EARED`, which the forms' tables do not know; Kurt's Pichu is `PICHU_SPIKY_EARED_FORM`, as the garden pen's.
- **Special trainers** did not fit one entry (about thirty lines), so it is two: "Johto trainers" and "Kanto trainers" (Katy, in the Orange Islands' Noisy Forest, is in Kanto's).
