# House advisor and the estate agent's calls: plan

gpicart, 2026-12-07: "next to the one who sells the house's upgrades in
Goldenrod, add another who tells you what each upgrade does. The options
depend on what you have unlocked. And when you buy the house she gives you
her number, and calls when there are new upgrades, naming them briefly; for
more, go and see her."

Two coding PRs. All of it follows EXTRAS (nothing with EXTRAS Off).

## Decisions (approved in the brainstorm)

1. **One desk, two people.** The agent's desk in Goldenrod Dept. Store 1F
   grows one cell north: arms on rows 3 and 6, bar (14,3)-(14,6). The agent
   stays at (15,5); the advisor stands at (15,4), a Lady in another colour
   (teal), talked to across the bar from (13,4). The top arm gets a tile of
   the cart's own so its grey edge runs on from the bar's (today's arm
   reads as a separate piece).
2. **Her menu** lists every upgrade whose milestone is reached (badges,
   Hall of Fame), bought or not, in `Services.ORDER`; the three pen levels
   are one row, GARDEN PEN. A chained upgrade (BOUTIQUE, CANDY) shows with
   its milestone and she says what it needs first. She never says a price:
   the agent does (`Services.price`), so price changes never touch her.
3. **The number.** On buying the house the agent gives her number (the
   register jingle, as Cap's and Laser's); it cannot be deleted. The row
   reads "Nora" over "Estate Agent". A save that already owns the house
   gets the number on its next load, without the box.
4. **She calls** when an upgrade's milestone is reached after the house is
   bought and the upgrade can be bought then: five badges (GARDEN,
   GARDENER), six (CATALOGUE), seven (CANDY, with the catalogue owned), the
   Hall of Fame (TRAINER, not with CASUAL's free trainer). One call names
   all that opened together. Upgrades a purchase opens (BOUTIQUE, CANDY
   after the catalogue; the pen's next level) get no call: the agent says
   so at the desk, right after the sale. A call whose upgrades were all
   bought before it rings is dropped.
5. **Calling her**: she names what is open to buy, or says nothing is new.

## PR 1: the advisor

- `HouseAgentDesk.lua`: three blocks (the new north one, the middle
  without its arm, the south as it is), the top arm's own tile
  (`Tilesets` art picks, as `HouseArt`), Convert version bump; the 3D
  counter classes as today's.
- `HouseAdvisor.lua` (new): the object through DailyObjects (there while
  `House.agentHere`), `Advisor.rows(save, progress)`, the scene with
  `ui/ScrollMenu`, the texts below.
- Tests: unit (rows by progress, every line within 18 glyphs), driver
  `houseadvisor.lua` (talk across the desk, open two rows), 2D and 3D shots.
- CHANGELOG, docs/extras.md ("A house of your own").

## PR 2: the number and the calls

- `HouseAgentPhone.lua` (new), on RivalPhone's pattern: contact slot 62,
  special call 204, `Phone.canDelete` wrap, queue rung on a map load
  outside with the slot empty, `save.gleamingAgentPhone = { registered,
  told = { key = true }, waiting = { key... } }`. At registration every
  upgrade already qualified is marked told.
- `House.scene`: the number after `agentSold`; `HouseServices.confirm`:
  the "something new" line after a sale that opens a chained upgrade.
- Tests: unit (what queues at each milestone, drops, CASUAL, EXTRAS Off),
  driver `houseagentphone.lua` (buy, get the number, sixth badge, the ring,
  call her).
- CHANGELOG, docs/extras.md; this plan's closing review of the docs.

## Texts (need gpicart's OK; 18 glyphs a line)

`/` is a new line in the same box, `//` a new box.

### Advisor

| When | Text |
| --- | --- |
| Hello | Hi! I'm the house / advisor. Ask me / about any upgrade! |
| No house yet | Buy the house / first! Then I'll / tell you all / about its upgrades. |
| Menu | Which one shall I / explain? |
| After a row | Anything else? |
| Bye | Enjoy your home! |
| Row already bought | You already have / this one! |
| Row open to buy | My colleague can / set it up today! |
| Row needs the catalogue | It needs the / CATALOGUE first. |
| RECORD PLAYER | A record player / for your room. // Pick the music / that plays in / your house. |
| DUMMY | A practice dummy / in the basement. // Pick any Pokémon / you've seen and / hit it. It shows / the damage, and / nothing is spent. |
| DAY CARE | Your own Day-Care / in a second / basement. // It takes Pokémon / from your party / or your PC boxes. |
| GARDEN | Four more berry / plots in your / garden. |
| CATALOGUE | A clerk in the / basement. // He sells what the / Poké Marts sell. / His stock grows / with your badges. |
| TM COUNTER | A TM counter in / the basement. // It sells every TM. / Stronger moves / come with more / badges. |
| TRAINER | A trainer in the / basement. // He does Hyper / Training, sets / effort, renames / Pokémon and brews / MINT TEA to change / their nature. |
| TUTOR MASTER | The TUTOR MASTER / in the basement. // He teaches tutor / moves and Egg / moves for free. / More moves come / with more badges. |
| GARDENER | A gardener in / your yard. // He waters your / plots and picks / the ripe berries / for you. |
| BOUTIQUE | New shelves for / your clerk: / evolution stones / and held items. |
| CANDY | New shelves for / your clerk: EXP. / CANDY, and three / RARE CANDY a day. |
| GARDEN PEN | A finer pen for / the wild Pokémon / that visit your / garden. // Each level makes / rare and shiny / visitors likelier. |

### Agent (Nora)

| When | Text |
| --- | --- |
| The number, after the sale | Take my number / too! I'll call / when there's / something new for / your house. |
| Registered | {PLAYER} got / Nora's number! |
| After a sale that opens more | That opens up / something new. / Ask me again! |
| She calls | Hello, {PLAYER}! / Nora here, your / estate agent. // New for your / house: // (the names, one a line, "and" before the last) // My colleague at / the desk can tell / you all about it. / See you soon! |
| You call, something open | Nora speaking! // Ready for your / house: // (the names) // Come by the / DEPT.STORE! |
| You call, nothing open | Nora speaking! / Nothing new for / your house yet. / I'll call you! |
