# Plan: Cap and Laser on the phone, and no battle of theirs skipped

Written 2026-11-17 from a brainstorm. I asked that, with the new phone, Cap and Laser register their numbers after the first battle and call when there is a rematch. The brainstorm offered three readings of "rematch"; I chose **C: they call only after the story (the house, the summit), no calls during it**, and added: **"let's try to make the story battles impossible to skip"** (12:28 UTC). No code is written until me approves this plan. Every change made while coding goes in "Changes while coding" at the end.

The plan is written on `main` at 3e9c8a8 (gen1recomp v0.4.7, Polished Crystal 3.2.3). It builds on `pokegear-phone-plan.md` (the list, the SELECT page, the book with no limit), `phase15-plan.md` (the rivals), `phase28-plan.md` (the finale) and `phase30-plan.md` (Lyra's calls).

## Where we are

- **Cap and Laser are not in the phone.** They are my characters (`cart/runtime/Rivals.lua`, `rivals/Cap.lua`, `rivals/Laser.lua`), not Polished's, so the ROM's phone knows nothing of them.
- **They have no rematch as Joey has one.** After the story they have two repeatable fights:
  - *the house visits* (`HouseVisitors.lua`), from each one's last story battle: the day's visitor is drawn at random, so each of the two comes about one day in eight, and only the AGENDA's You page says who waits. The player must own the house;
  - *the summit* (`RivalsFinale.lua`), after Red and both last battles: the two fights in a row on Mt. Silver, again seven days after each win.
- **A story battle can be skipped today.** Each of the six of Cap's and five of Laser's is open during a window of the story (`when` to `lapse`), and one not fought when its window closes "is gone for good" (`Rivals.lua`'s header). The trigger cells were placed on the way the player walks, but nothing proves they close it, and three ways round are known from reading the windows:
  - *Fly.* Laser's Route 38 battle (open from Morty to Chuck) stands on the road to Olivine; a player who walked to Olivine before beating Morty flies there after and never crosses it. Laser's Blackthorn battle waits on the pond's shores for a player surfing back from the Dragon's Den; an Escape Rope and Fly avoid the pond;
  - *the order.* Cap's Route 36 and Lighthouse battles are both open from Whitney; winning the Lighthouse's first closes Route 36's ("no later battle has been fought");
  - *EXTRAS Off* during a window.
- **The phone side is ready for them.** A contact is a row of the engine's `Phone.CONTACTS` (class, member, map, the scripts of a call out and a call in). The cart's list draws any row (`ui/PhoneList.lua`), the SELECT page any trainer (`ui/PhoneInfo.lua`), and the book has a slot for every row. A call that must ring goes through the engine's special-call slot, as Lyra's do (`Announce.lua`, id 200).

## What the player gets

### No story battle skipped

- **The triggers close the way.** For each battle, a test walks the map's collision from every way in to every way out with the trigger cells taken as walls; a way through fails the test, and the trigger cells are widened until none is left. So nobody walks past him on foot.
- **He catches up.** A battle whose window closes without the fight is no longer gone: on the next town or route the player walks into, he comes in from off screen with his music, as he always does, says a line of his own about being walked past, and the missed battle is fought there, with its own team and its own lines after. This covers Fly, the Escape Rope and any way round nobody thought of.
- **The order holds.** A later battle of his does not open while an earlier one is still owed, so Cap's Lighthouse battle waits for Route 36's.
- The first battle of each can still be lost (as today); the others white out as a trainer's. A catch-up is the same battle, with the same rule.

### The phone

- **The number, after the first battle.** When the first battle fought against each ends, won or lost, he gives his number in a box of his own and the phone's jingle plays: "{PLAYER} registered Cap's number." No yes or no.
- **A row like any trainer's**: his map sprite in his colour, "Cap" over "Rival" in the small font. During the story the row says no place and has no mark, so the ambushes stay a surprise. After his last story battle the place is "Your house" the day he visits and "Mt. Silver" while the summit waits.
- **The swords when a rematch waits**: a visit not yet fought today, the summit. The home dock's red bubble and the AGENDA's "Rematch:" row count them as any other, since they read the same marks.
- **He calls, after the story only.** Once on a day he is at the house; once each time the summit is ready (the one who fights first that week calls). A call rings as Lyra's do, on entering a map, never over a ROM call, never two on the same map. A call whose reason is gone by the time it would ring (the day over) is dropped.
- **Calling him**: with a rematch waiting he says the same as his call; with nothing waiting, a short line in character that gives nothing away.
- **The SELECT page**: his battle picture and palette, "Battles: n" (story battles, visits and summit fights all count), and the team he last fought.
- **The number cannot be deleted** (as Mom's and Elm's): nobody could give it again.
- All of it follows EXTRAS: with EXTRAS Off he neither appears, registers nor calls, and a row already in the book shows no swords. A battle whose window closed with EXTRAS Off is owed when EXTRAS is on again, the latest one only.

## The lines (my characters: to approve or rewrite)

`/` is a new box. Each line fits the 18 glyphs of a box (checked).

**Cap**

| When | Line |
| --- | --- |
| Gives the number | Wait! Take my number. / I'll call when I want a rematch! |
| Catches up | There you are! / You walked right past me back there! / Nobody skips Cap. We do this now! |
| At the house | {PLAYER}! Cap! / I'm at your house. Nice place! / Come home. I want a match! |
| The summit | {PLAYER}! It's Cap. / Laser and I are up on Mt.Silver. / The score's still tied. Come settle it! |
| Nothing waiting | Cap here! What, miss me already? / I'm busy training. Laser won't beat himself! / See ya! |

**Laser**

| When | Line |
| --- | --- |
| Gives the number | Here. My number. / Don't call just to chat. / I'll call you when I'm bored. |
| Catches up | Hey. Slowpoke. / I waited for you. You never showed. / Nobody skips me. Battle. Now. |
| At the house | It's Laser. / I'm at your house. It's too quiet. / Come fix that. Battle! |
| The summit | Laser here. / Cap and I are up on Mt.Silver. / He says he's ahead. Come prove him wrong! |
| Nothing waiting | What? I said don't call to chat. / I'm training. Smell ya later! |

No new line claims a score in numbers, so the running count in their battle lines (and its test) is not touched.

## Decisions for me

Each has the plan's proposal; say so to change one.

1. **A catch-up replaces the missed battle's opening line, not its team.** His line before the fight is the catch-up line (the original speaks of the place: "Amphy looks awful"); the team, his line on losing and his goodbye are the missed battle's. The team may be a few levels behind by then; it is not raised, so the story's curve is his own.
2. **Catch-ups happen on towns and routes only**, never in caves, buildings or on water, and never while another scene runs; he waits for the next map that fits.
3. **The post-game battles (Vermilion, Lavender) have no window** and so nothing to catch up: they wait where they are, as today. They are the door to the house visits and the summit, which is reason enough to go.
4. **No calls and no place on the row during the story** (option C). A catch-up is the only word from him between battles.
5. **No chat calls at random.** A call from them always means a rematch.
6. **No new battles and no rematch by asking.** Calling him does not summon a visit.
7. **A save already past the first battle** (my playtest) gets the numbers on its next load, without the scene, and owes only the latest missed battle of each, not the whole chain.
8. **"Laser" stays without the accent** on the phone, as everywhere (the engine's text draws "á" as a blank).

## Design

### No skipping (`Rivals.lua`)

- **`Rivals.owed(rival, env)`** answers the battle that is owed: the latest `n` not fought whose `lapse` holds, with no later one fought, or nil. Battles without a `lapse` are never owed.
- **`Rivals.active(rival, n, env)`** changes in two places: a lapsed battle no longer stands at its place (as today), and a battle does not open while an earlier one is open or owed (new). The header's "gone for good" paragraph is rewritten.
- **The catch-up**: the wrap of `World:tryCoordScript` asks, after the trigger cells and before the map's own events, whether a battle is owed, the map is outdoors (the ROM's environment: town or route), the world is not busy and the player has taken a few steps on it. It then looks for a cell five to eight cells from the player that `Rivals.freeFn` allows and `Rivals.path` reaches the player from, preferring one off screen; with none, nothing happens on this map. The object is put there through `DailyObjects`' way of adding an object to a loaded map, and `Rivals.scene` runs with `late = true`: the same scene, the `late` line in place of `before`, no `leave` cell (he walks back to where he came in). `Rivals.setWon` as ever.
- **The chokepoint test** (unit, needs the cache's maps as the walk-up test of phase 15 does): for each battle with a `lapse`, flood the collision from each warp and map edge with the trigger cells as walls; assert that the cells beyond are not reached, per battle, with the list of leaks in the message. The cells of a battle that leaks are widened in `rivals/Cap.lua` and `rivals/Laser.lua`; each change is listed in "Changes while coding" for me, since the cells were his.
- Lines: `rival.late` in each record, checked by `Rivals.lineErrors`.

### The phone (`cart/runtime/RivalPhone.lua`)

- `RivalPhone.CONTACT = { cap = 60, laser = 61 }`: fixed ids well past Polished's 37, since the save's list holds ids. The rows are `{ index, class = "CAP", member = "CAP_1", calleeTime = ANYTIME, callerTime = 0, calleeKey = "cart:rivalphone:cap:out", cartRival = "cap" }`; `callerTime = 0` keeps them out of the engine's random callers. The engine rebuilds `Phone.CONTACTS` on every fold, so the rows are put back where `PhoneNames.reslot` puts Polished's.
- `RivalPhone.waiting(key, env)` answers what waits, the first that holds: `{ kind = "house" }` (`HouseVisitors.waiting` is him and not fought today), `{ kind = "summit" }` (`RivalsFinale.atSummit`), or nil. The row's place, the swords, the call out and the calls in all read this one function. Story battles are not in it.
- `RivalPhone.update(save, env)` queues calls in `save.gleamingRivalPhone = { told = { cap = { house = day, summit = day } }, waiting = { { key, kind } } }`: a reason not told yet is queued and marked told. `RivalPhone.ring(save, phone)` puts the first still-true entry into the special-call slot on a map load with the slot empty and nothing of `Announce`'s waiting; the caller script says the line and clears the slot. Ids 201 (Cap) and 202 (Laser) in `Phone.SPECIAL_CALLS`, each with his own contact, for the reason `Announce.lua` gives for 200. No house call rings while the player stands in the house.
- `RivalPhone.register(save, key)` adds the contact; `Rivals.scene` calls it after the goodbye of the first battle fought, with the number line and the ROM's register jingle. `Phone.canDelete` is wrapped to refuse the two ids.
- **The contact's map** is the house's or the summit's while one waits, so the engine's own "they are on this very map" answer holds for a call out.
- **The list and the page**: `state.phoneInfo` asks `RivalPhone.info(gear, id)` first for a contact with `cartRival`: sprite `{ name = rival.sprite, palette = PAL_OW row }`, marks `{ { kind = "rematch" } }` while `waiting` answers, `battles` from the tally, `teamRows` the class's rows and `count` the last battle fought. `PhoneBook.key` learns that a member ending in `_<n>` is the class's (today "CAP_1" would key as "CAP_"), so the "Battles" tally counts every fight against the class; the visit and the summit already load the class's rows.
- **The AGENDA and the dock** take the cart's marks through the phone's state; a test pins that the numbers agree.
- **Texts** in `rivals/Calls.lua` (the tables above, `\n`, `\f`, `\v` as the battle lines), checked by `Rivals.lineErrors` in a unit test.
- `docs/dev/cart-seams.md` gains the wrap on `Phone.canDelete` and the two special-call rows; `extras.md` and the GUIDE's rivals entry say that they catch up and that they call.

### Drivers and tests

- Unit tests without the ROM: `owed` and the new `active` (a battle lapsed and not fought is owed; the next does not open until it is fought; the latest only on a save with several; none for the two without `lapse`; nothing with EXTRAS Off); `waiting` and the queue (one house call a day, one summit call per readiness, a call dropped when its reason is gone); `register` once and not deletable; every line within 18 glyphs; `PhoneBook.key("CAP_3")`.
- The chokepoint test above.
- `cart/tests/drivers/cap.lua` and `laser.lua`: after the first battle the number is in the book and the row reads "Cap / Rival" with no mark; a new part sets a window's closing event without the fight, walks into a town and reads the catch-up line, the fight and the flag; the next battle then opens.
- `phone.lua`: the two rows draw, SELECT opens the page, Delete is refused. `finale.lua` and the house visitor's driver: the call of the day and the swords.
- No full battery while I am playtesting: the unit tests and those drivers.

## The PRs

1. **No skipping.** `Rivals.owed`, the order, the catch-up scene and its two lines, the chokepoint test and the widened cells, the drivers' new part.
2. **The number and the row.** `RivalPhone.lua` (contacts, `waiting`, `register`), the scene's number box, the list, the SELECT page, the call out, the playtest save's seeding.
3. **The calls in.** The queue, the two special-call rows, the house and the summit calls, the docs.

## Changes while coding

PR 1:

- **A catch-up's team is raised** (I chose it on 2026-11-17, against decision 1's "not raised"): as a house visitor's, every level up by the same amount so the highest equals the player's highest, never lowered (`HouseVisitors`' `trainer.party` link). The lines are still the missed battle's, with `late` in place of the opening.
- **His battle starts on the first step on its map** was tried and taken out the same day (my call, 2026-11-17 14:10: "when I said I did not want them skipped, I meant that they stand or trigger on certain tiles"): a story battle starts on its trigger cells only, which the chokepoint test keeps closed. `StoryPull.lua` (#388), which walked the player to Silver's and Lyra's cells, was removed with it; a flood of Polished's collision (no Surf) shows their own cells already close the way on every map but Victory Road 2F, where Silver's single cell is the ROM's own and stays so.
- **The rematches that wait in a room start on the first step there** (same request): the fighter visiting the house walks up and asks (NO still leaves him there for the day), the invitation plays, and the summit starts with the first speaker noticing the player. Once a visit: a loss or a NO does not start it again until the player has been on another map. Mom's and Elm's visits still wait to be talked to. A new module, `StepEvents.lua`, counts the steps per map load and asks each event in turn.
- **Widened trigger cells** (the chokepoint test on Polished's collision found two ways round):
  - Cap, Mahogany (battle 4): (18, 16) and (18, 17) added. The town's south field (the Gym, the Center) reaches Route 44 along the bottom rows without crossing the road's cells at x 16.
  - Laser, Blackthorn (battle 4): (20, 0) added, the step north of the Dragon's Den's door. From there the top row and column 27 go round the pond on foot to the town and Route 45, past every shore cell. He cannot walk there from his cell, so he comes in from a cell near the player.
  - The other nine windows were already closed: Cap's gate, Route 36 (to Route 37), the Lighthouse (every cell next to Jasmine and Amphy), Route 26 (the League's gate); Laser's Route 33 (the road to Azalea), Route 38 (the Ecruteak gate), Cianwood (the Gym's door).
- **The catch-up's walk**: he comes in from a cell 5 to 8 steps' walk from the player, off screen when there is one, after the player's third step on the map, and walks back to that cell to leave. Never on a map where a battle or scene of theirs stands.

PR 2:

- **The register line is in each rival's table** (`Calls.cap.registered`): the text audit measures a `%s` as ten letters, and the ROM's line with "Laser" in it fits.
- **The row's team** is the latest story battle fought (`count` is that battle less one, as `PhoneInfo.teamOf` adds the member's own number). The "Battles" line counts real fights from now on (`PhoneBook.key` strips `_<n>`).
- **The number box** comes between his goodbye and his walk away, only when the number was not in the book: a save seeded on load, or a later battle, shows none.
- **The drivers**: `rivalphone.lua` is new (the seed on load, the row, the page, the calls, Delete, EXTRAS Off), in place of a part in `phone.lua`, which drives the START menu, not the Pokegear. `laser.lua`'s battle 1 reads the number box and the register line.

PR 3:

- **Ids 202 and 203**, not 201 and 202: Elm's category prizes (`CompletionPrizes.lua`) took 201 after the plan was written. A unit test pins that the cart's special calls differ.
- **The invitation day** counts as Cap's house call (the invitation is his line at the house).
- **The summit's readiness** is named by the finale's record: "invited:<day>" until the first win, then "won:<last win's day>"; one call for each name.
- **Outside only**, as Lyra's: the house and the summit are indoors, so neither call rings where it would be "on this very map". A queued call waits in the slot until the player is outside, and holds Lyra's back meanwhile.
- **A call that rings after its reason went** (the slot filled, then the day changed on the same map) says what waits now, his idle line when nothing does; the next map load would have dropped it.
- **The drivers**: `rivalphone.lua` part 6 (Cap's house call rings on entering Cherrygrove and a few steps, once that day; Laser's summit call once that week), `finale.lua`, `visitors.lua` and `announce.lua` run as before.
