# Plan: the heist as a real takeover

Written 2026-11-30 from a brainstorm (thread "Make the Rocket takeover of the Radio Tower feel real"). In a playtest I found Team Rocket holding the Radio Tower again and they were just standing in the lobby as if nothing was happening: no music, nobody looks at me, the people of the tower talk as on any other day. I asked for Team Rocket's music on entering, for Rockets standing where they cannot be walked around and who challenge me when they see me, one after another until the last one, and for the people of the place to react. I then chose: every place of the heist, not only the tower; the whole tower, not only its lobby; and the tower's services closed until the Rockets are out. I approved the picture of the tower's layout. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Four PRs. It adds no option: it follows EXTRAS as the heist does.

The plan is written on `main` at 8b4f149, engine gen1recomp v0.4.7.

## What was checked before planning

- **What I saw is the cart's heist, not the story's takeover.** `cart/runtime/Heist.lua`: once the Radio Tower is free, a squad of three grunts and one executive holds one of eight places for three days. The row for the tower is `RADIO_TOWER_1F` with the cells (2,2), (6,3), (10,3) and (14,3), all in the lobby.
- **Standing idle is the design of phase 24**, not a bug: the cells come from the daily objects' tile rule, whose point is that an object never blocks a path; "none of them sees the player: A starts each fight"; the executive refuses to fight until the three grunts are beaten.
- **The squad's objects** are `DailyObjects.object` rows: `OBJECTTYPE_SCRIPT`, `STANDING_DOWN`, `sight = 0`, put on the map by the `World:setMap` wrap and taken out when beaten.
- **The cart already builds trainers that see the player:** `OrangeGyms.lua` adds `OBJECTTYPE_GENERICTRAINER` objects with `sight` and a trainer struct (`class`, `member`, `event`, `seenText`, `winText`, `scriptKey`) that the engine treats as any map trainer.
- **The teams are generated** (`Heist.party`, through the `trainer.party` hook reading `Heist.state.party`, which the scene sets just before `startbattle`).
- **Music:** a map's song comes from the `map_songs` registry (`audio.mapSongs`), which the engine reads on every load, warp and restore; `HouseMusic.lua` already rewrites it at run time for the house. The story's takeover uses the engine's own Radio Tower rule, keyed to the story's flag, which the heist must not set.
- **The tower's people** during a heist are the after-story ones. 1F: the receptionist, the Lucky Number man, the Radio Card woman, a lass and a youngster. 2F: Buena, her prize receptionist, a Pokémaniac, a teacher, a black belt, a rocker and a Jigglypuff. 3F: a Super Nerd, the gym guide and a Cooltrainer. 4F: a fisher, DJ Mary and her Meowth. 5F: the Director and DJ Ben. The story's takeover hides most of them; the heist will not.
- **The tower above 3F is two halves that do not connect.** Left: 3F's middle stairs, 4F's offices, the Director's office on 5F. Right: through the Card Key's shutter on 3F, Mary's studio on 4F, the studio on 5F.
- **Not checked** (the engine is not checked out where the plan was written; each is the first thing its PR does): how the engine marks a seen trainer as beaten (its `event`) and whether that can follow `save.gleamingHeist.beaten`; whether a trainer added by the `World:setMap` wrap is seen on the first frame; the exact song label; nothing was run.

## Decisions

1. **Every place of the heist becomes a chain.** Each place gets a list of posts instead of four free cells. A post is a map, a cell, a facing and a sight range. The squad stays three grunts and one executive, with today's teams, levels, prizes and three-day rule.
2. **A post cannot be walked around.** The grunt stands in the only way forward, or looks across it. Each post closes the way to the next one, and the last grunt's post closes the way to the executive. A unit test checks this for every place: from the place's entrances, without stepping on a post or a cell a post sees, the next post's far side cannot be reached.
3. **They see me and challenge me.** The exclamation mark, the walk up to me, the line, the fight: the engine's own trainer sequence. Talking to one with A still works. The executive's "deal with my grunts first" line goes away where the chain makes it impossible to reach him early, and stays as a guard.
4. **Blocking the way is the point.** In a place I have to cross (Union Cave, Mt. Moon, the Slowpoke Well) the Rockets close the passage for the three days unless I beat them. I accept that.
5. **A place can span several maps.** The Radio Tower is its five floors. The agenda, the news and the map icon keep naming the place once.
6. **Team Rocket's music plays on every map of the place while the heist is there**, and the place's own song comes back when the executive falls or the three days end. The song is the takeover's (Rocket Overture) everywhere (open point 1).
7. **Losing is a normal loss**, as today: the grunts already beaten stay beaten for the period.
8. **A grunt never appears on top of me.** If I am standing on a post's cell when its map loads (a save made there before the heist moved in), that grunt waits for the next load.
9. **The people of the place react.** While the Rockets are there each person has one frightened line instead of their own script, so whatever they offer is closed. When the executive falls they go back to normal and one person per place thanks me for the rest of the period. The Pokémon (Jigglypuff, Meowth) keep their cries.
10. **Places with no people** (the caves, the Rocket Hideout) get the music and the chain only.

## The Radio Tower

The approved picture: `atraco-cadena/mock-torre.png` in the project files.

| Post | Floor | Cell | Facing | Sight | What it closes |
| --- | --- | --- | --- | --- | --- |
| Grunt 1 | 1F | (15,1) | down | 4 | stands on the only cell under the stairs to 2F |
| Grunt 2 | 2F | (0,1) | down | 2 | stands on the only cell under the stairs to 3F |
| Grunt 3 | 3F | (14,3) | down | 2 | the Card Key shutter's gap (three cells tall): he stands in the top one and sees the other two |
| Executive | 5F | (16,6) | up | 3 | the end of the corridor into the studio; DJ Ben stays at his microphone at (13,5) |

4F has no Rocket: I only walk through Mary's studio. The left half of the tower (4F's offices, the Director's office) stays open, with its people frightened.

The lines (18 glyphs a line when written into the game; the grunts and the executive keep the heist's own lines):

| Who | While the Rockets are there |
| --- | --- |
| 1F receptionist | "Team Rocket again! They went upstairs. Please be careful!" |
| Lucky Number man | "No Lucky Number today. Not with those thugs in here!" |
| Radio Card woman | "The quiz is off. I can't think with Team Rocket around!" |
| 1F lass | "I only came for an autograph... I want to go home!" |
| 1F youngster | "That Rocket by the stairs won't let anyone up." |
| Buena | "They cut my show mid-password! No points until they're gone." |
| Prize receptionist | "The prize counter is closed. Sorry!" |
| 2F Pokémaniac | "Not again... I just got my desk back." |
| 2F teacher | "Shh! Don't let them hear us." |
| 2F black belt | "I held these stairs once. This one's too tough for me." |
| 2F rocker | "No signal, no music. What a drag." |
| 3F Super Nerd | "They walked straight to the shutter, like they knew the way." |
| Gym guide | "Yo, champ in the making! Those Rockets need a lesson!" |
| 3F Cooltrainer | "I'd fight them myself, but my Pokémon are at the Center..." |
| 4F fisher | "I'm staying under this desk until it's over." |
| DJ Mary | "They're in the studio upstairs! Oak's show is off the air!" |
| Director | "My tower, again! Please, drive them out of the studio!" |
| DJ Ben | "They're making me play THEIR music. Help!" |

After the executive falls, until the period ends: the 1F receptionist says "You saved the tower again! Thank you!", and the Director says "You have my thanks, once more. The tower is yours any time." Everyone else is back to normal.

The Lucky Number is the same number all day, so on the day I drive the Rockets out I can still claim it. A day they spend there is a day's draw I miss; that is the price of leaving them (decision 9).

## The other seven places

Each gets its own picture before its code (the rule for map changes), with the same content as the tower's: the posts, what each sees, my way through, the people who react.

- **Interiors:** the Underground (switch room entrances), the Rocket Hideout B1F, the Celadon Game Corner, the Power Plant. The Game Corner and the Power Plant have people and services (the coin counter, the prize window next door is another map and stays open; the Power Plant's manager).
- **Caves:** the Slowpoke Well B1F, Union Cave 1F, Mt. Moon 1F. No people. These are passages, so the posts go across the main way through (decision 4).

A place stays one map unless its picture shows it needs more.

## The PRs

1. **The chain and the music, on the Radio Tower.** `Heist.PLACES` rows take `posts` (map, cell, facing, sight) and the list of maps; the squad's objects become trainers that see; the beaten state follows the save's record; the music on the place's maps; decision 8. The seven other places keep today's cells and A-to-fight until their PR, with the music already on. Unit tests: the posts' cells are walkable, each post's sight cells are in line and walkable, the "cannot be walked around" check, the period's reset. Drivers: `heist.lua` walks the tower from the door, is seen by each grunt in turn, beats the executive and hears the song change both ways; `radiotower.lua` (the story) still passes.
2. **The tower's people.** The frightened lines, the closed services, the two thank-you lines. Unit test: every person of the five floors has a line and no script of theirs runs during the heist. Driver: talk to each one during and after.
3. **The interiors**: Underground, Rocket Hideout, Game Corner, Power Plant. Picture first.
4. **The caves**: Slowpoke Well, Union Cave, Mt. Moon. Picture first. `Heist.PLACES` has no free cells left after this one, and the old tile-rule path is deleted.

The README's heist line and the in-game GUIDE entry are updated in PR 1; CHANGELOG in each.

## What does not change

- The story's takeover of the Radio Tower.
- The heist's draw, its three days, its teams, levels, prizes and BP.
- EXTRAS Off: no heist.
- The engine: everything is the cart's (wraps and data).

## Open points

1. **The song.** Rocket Overture (the takeover's) everywhere is my pick. The alternative is the Rocket Hideout's song in the caves and the hideout. Easy to change per place later.
2. **The radio during a tower heist.** The Pokégear's stations could go silent or play the Rockets' broadcast while they hold the tower. Not in this plan; a follow-up if I want it.
3. **A fourth grunt on 4F.** I chose to keep four fights. If the walk through 4F feels empty in play, a tower-only extra grunt is one row.

## Changes while coding

- **PR 1, the walk-around check is in the driver, not the unit test.** It needs the maps' collision, which only the running game has (the unit test reads no tilesets). `heist.lua` floods each post's map from its warps, without the post's cell and the cells it sees, and checks the cell the post `guards` (the stairs up) is not reached. The unit test checks the posts' data, the objects, the scripts and the music.
- **PR 1, the song is `Music_RocketTheme`**, the one the engine plays in the story's takeover (`World.mapMusicLabel`). `World.mapMusicSong` is wrapped, so every load, warp and restore picks it.
- **PR 1, how a post sees.** The post is a trainer of the engine's (`OBJECTTYPE_GENERICTRAINER` with `sight`), so the engine's own eyesight test engages it; `World.startTrainerScript` is wrapped to run the heist's script instead of the engine's (the "!", the walk up, then the heist's scene, which keeps its own team, prize and beaten record). Its record has no `event`: the beaten state stays `save.gleamingHeist.beaten`, and a beaten member is not put on the map.
- **PR 2, the people are found by their object's home cell** (`people` and `thanks` rows on the place, map and cell). `World.talkObject` is wrapped: a person of the place says their line (`jumptextfaceplayer`) instead of starting their own script. Trainers and the cart's objects are never matched, and 5F's (13,5) is DJ Ben once the story's Archer is hidden there.
- **PR 3, the interiors' posts** (picture `atraco-cadena/mock-interiores.png`; chosen without a review, at my word to go on with the recommended options). The Underground: the corridor from the Warehouse Entrance's stairs, a grunt in each of its three narrows, the executive at its west end. The Rocket Hideout B1F: the office room south of the long hall, through its one door at (19,8), the way down and the gap between the plants, the executive by the desk. The Game Corner: the row by the counter (a grunt across it: the gap one cell lower leaks past the gym guy, whom the check does not count as a wall) and the top aisle up to the old hideout's stairs, the executive under them; its chain is checked from the street door (`entrances`), since the hideout behind the stairs is only entered from there. The Power Plant: a grunt over the way in, one in the only gap to the generators, one past it, the executive by the manager. The Power Plant's 7 people and the Game Corner's 8 get lines (the Game Corner's rich boy is a trainer and keeps his battle); the coin counter and the manager thank you.
- **PR 3, the executive on the grunts' own map**: in the tower the executive is on another floor, so the next load made him see. In the Rocket Hideout (and the caves) he stands on the map where the last grunt falls: `Heist.armExecutive` makes his standing object a trainer that sees right then.
- **PR 4, the caves' posts** (picture `atraco-cadena/mock-cuevas.png`; chosen without a review, as PR 3's). Union Cave 1F, from Route 32's door (`entrances`): two grunts in the narrows of the passage by the door (from Route 33 the way north passes them too), the third at the mouth of the side pocket with the ladder down to B1F's north part, the executive in it: off the way through, so he is never the one closing the passage from Route 33's side. The Slowpoke Well B1F, from its ladder: the narrow way north, the corridor's turn, the passage west, the executive in the old Slowpoke room. Mt. Moon 1F, from Route 3: one grunt in the way in (he closes every ladder), one in the corridor to every ladder, one before the ladder down to Route 4's side (`guards` it), the executive by the east ladder, off the way through. Every place has posts now: the free `cells`, the tile-rule note and the driver's "the squad closes no way" check are gone.
- **PR 5, each place's prize and lines** (asked by gpicart after PR 2, 2026-12-01; not in the first plan). A prize of the place's own: the Pokemon the Rockets stole there, given back by the executive, a regional form (a wild one is no prize) with perfect DVs and the hidden ability, at the party's top minus 5 (Galarian Slowpoke, Hisuian Sneasel, Hisuian Voltorb, Galarian Mr. Mime, Hisuian Qwilfish, Alolan Geodude, Alolan Meowth, Alolan Vulpix). The item table adds the Ability Patch and the Gold Bottle Cap, the two the shops never sell; the Master Ball stays one period in ten; no Amulet Coin (one is enough). Each place's three grunt greetings and the executive's; the executive's win line names the next period's place (`Heist.placeFor`, no record touched).
- **PR 3, the driver walks every chained place**: after the tower, each other place with posts in a period that draws it (the Hall of Fame stood in for Kanto's), its grunts seen and beaten, its people, its executive, its song.
