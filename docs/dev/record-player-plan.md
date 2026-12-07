# Plan: the house's record player

This plan comes from a brainstorm on 2026-11-18 (thread "Fix the house"). I asked at 21:15 UTC to be able to buy a music player or a radio that picks my house's music. At 21:16 UTC I chose a record player over GBC Sounds (which PR #555 took out for now). At 21:24 UTC I said yes to every recommendation below. No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

The work is two small PRs. It adds one decoration of the mod's own and one screen.

The plan is written on `main` at 8a0bd17, engine gen1recomp v0.4.7.

## What was checked before planning

- **Polished's song titles are in the ROM**: `SongInfo` (1d:4b76), 193 rows from `data/music_player/song_info.asm`. Each row is a title string (`li`) and three bytes: origin, composer, extra credit. The rows follow the music constants from MUSIC_TITLE on, so row *i* names `musicOrder[i + 1]` (row 0 of `musicOrder` is Music_Nothing). The titles use Polished's charmap: `#` is "POKé", and a few long titles carry padding spaces where the music player breaks the line ("Bug-Catching ContestRanking"). The titles are **not** in the cart's cache today.
- **Every song is already translated and playable**: `Audio.lua` registers all of Polished's songs, and the radio plays them with `Music.play(data, song, ...)` (`radio/Stations.lua`). The radio also has its own short titles for some songs (`radio/Playlists.lua`).
- **What the house plays**: since PR #554, its three maps (`CART_HOUSE_1F`, `_B1F`, `_B2F`) play their template's song, Cherrygrove's, through `audio.mapSongs`. The engine picks a map's song from that table by map id (`Music.playMap`), on every load, warp and restore.
- **The house's decorations** (`HouseDecor.lua`): floor pieces go on allowed cells, at most 12, and A on a piece outside the mode does nothing today. Ownership is the engine's decoration flags, shared with the bedroom. A piece of the mod's own needs its own ownership: the engine's table has no free row.
- **The house's seller**: the estate agent on Goldenrod Dept. Store 1F sells the house and its upgrades (`HouseServices.lua`). Every price of the mod's goes through `Options.price` (half with CASUAL).
- **Not checked:** which existing overworld sprite reads best as a record player. Nothing was run.

## Starting decisions

1. **A record player, a floor decoration of 1 cell**, sold by the estate agent for ¥10,000 (half with CASUAL) once the house is mine. It is the mod's own piece: owned in `save.gleamingHouse.recordPlayer`, listed in the decorating mode with the other floor pieces, set up and put away like them. It counts toward the 12. The bedroom does not get it.
2. **A on the record player** (outside the decorating mode) opens the song list.
3. **The list has all 193 songs**, with Polished's titles read from the ROM when the mod imports it (the cache gets a `songTitles` table). Nothing of Polished's is copied into the repository. `#` becomes "Poké" and the padding spaces become one space.
4. **Every song is there from the start.** Nothing is unlocked by hearing it.
5. **The first row is "Normal"**: the house's own song (Cherrygrove's).
6. **The song plays while the cursor moves**, after a short pause so scrolling fast does not start every song. A keeps it, B leaves and puts back what was playing before.
7. **The chosen song plays on the three floors of the house** (room, basement, Day Care). Outside, the town's music comes back as always. It is kept in `save.gleamingHouse.song` (a song label, or nothing for "Normal").
8. **Putting the record player away** (or not owning it) brings back "Normal". The chosen song stays saved, so setting it up again plays it again.

## The PRs

**PR 1: the titles.** Read `SongInfo` into the cache (`songTitles`, keyed by song label), add the symbol to the ROM manifest, and bump the cache version. Add `HouseMusic.lua`, the model: the list (Normal plus the 193 in ROM order), the title of a label, the house's song for a save, and a function that writes it into `audio.mapSongs` for the three maps. Unit tests on a cache: 193 titles, every label is a registered song, no title is empty, every title fits the list's row.

**PR 2: the record player.** The decoration (the mod's piece in `HouseDecor`, its sprite, the decorating mode's list), the agent's row RECORD PLAYER, the A press on it, and the song list screen (`ui/RecordPlayer.lua`, a scrolling list in the cart's menu style, with the preview). The map songs are rewritten when the save loads, when a song is chosen, and when the piece is set up or put away. Docs in extras.md and the GUIDE, and a CHANGELOG line. Tests: unit (list, preview delay, put away, save round trip); driver `recordplayer.lua` (buy, set up, pick a song, it plays on the three floors and not in Cherrygrove, put away gives back Normal, a reload keeps the song).

## Open points

- The sprite: the first candidate is the engine's game console decoration, recoloured. If it reads badly I will show you two options.

## Changes while coding

- PR 1: the cache keeps the ROM's titles as they are (with the padding); `HouseMusic.clean` makes them one line ("Radio Tower Occu-   pied!" becomes "Radio Tower Occupied!"). `#` already decodes to "Pokémon".
- After PR 1 (gpicart, 21:28 UTC): PR 2 also drops the 12 floor pieces' limit (the allowed cells are the only limit) and replaces the fixed walkway with the reachability check, so more of row 4 is free.
- PR 2: ownership is the agent's upgrade `record` (`save.gleamingHouse.upgrades.record`, beside the others) instead of a field of its own; the agent sells it with no badge, first on her list.
- PR 2: the sprite is drawn by the mod (`RecordPlayerSprite.lua`: a wooden case, a black disc, the tone arm), baked at Convert beside Polished's console sheet and worn in the console's brown palette. No Polished sheet read as a record player.
- PR 2: the decorating mode lists it under a **Music** category of its own (or straight away when it is the only piece owned).
- PR 2: the room's reload after the decorating mode keeps the music that plays, so setting the record player up or putting it away plays the room's song at once (`House.musicAfterDecor`).
