# Plan: the GUIDE by pages, with Legendaries and Special trainers

The GUIDE is one list of 84 entries under eight headings, seven rows on screen. I asked for the headings to become pages you pick, so nobody has to scroll a list that long, and for two new categories: Legendaries, with what brings each legendary out, and Special trainers, with the strong trainers who wait off the road (thread "Split the GUIDE into pages by section", 2026-12-07).

The plan is written on `main` at fdc534e. There are no players yet, so nothing here keeps anything of the old screen.

## What was checked before planning

- `cart/runtime/Guide.lua` holds the entries (`cat`, `title`, `module`, `fn`, `when`, `extras`, `text`, `where`, `opens`) and `Guide.rows` builds one list: a heading per category, then its entries. `cart/runtime/ui/Guide.lua` draws that list on OPTIONS' rows (`ui/OptionsView.lua`: 14 px rows, 98 px of list) and a page per entry.
- Entries per category today: House 19, Places 18, Play style 11, Battles 11, Menus 11, Daily 5, Pokegear 5, Modes 4. With EXTRAS Off the House category has no entry left and is not shown.
- `tests/polished_cart_guide_test.lua` passes on main (1549 checks). It demands a `module` under `cart/runtime` for every entry, so the trainers' entries name `Beasts` today although that module has nothing to do with them.
- The special trainers are two entries, "Johto trainers" and "Kanto trainers" (#973), with thirteen people squeezed into the `where` and `opens` lines.
- Polished 3.2.3's one-off legendary battles (`loadwildmon` in its maps): Suicune 40 (Tin Tower 1F), Ho-Oh 75 (Tin Tower roof, Rainbow Wing), Lugia 75 (Whirl Islands, Silver Wing), Articuno, Zapdos and Moltres 65 (Seafoam Islands B4F, Route 10, Cinnabar Volcano B2F), Mewtwo 80 (Cerulean Cave B1F), Mew 30 (Faraway Jungle), Celebi 30 (Ilex Forest), the three Galarian birds 65 (Cherrygrove Bay). Raikou and Entei roam. There are no others.
- Other one-off wild battles that are not legendaries: the Red Gyarados, Sudowoodo, both Snorlax, Union Cave's Lapras, the Bloodmoon Ursaluna in Murky Swamp, the Hisuian Typhlosion in Violet Outskirts, Shamouti's Alolan Exeggutor.

## Decisions

1. **Three levels.** The GUIDE opens on its categories. A opens a category's entries, A again an entry's page; B goes up one level and closes the guide from the categories. The cursor of each level is kept while the guide is open, so B from a page lands on the entry it came from and B from a category on that category.
2. **The categories' screen is a grid** (option B of the picture, my pick on 2026-12-07 over the list, option A): two columns of cards, every category on screen at once, each with its name and its number of entries. The footer describes the category under the cursor in two lines. The bar shows the total of entries. Left, right, up and down move over the cards. A name too long for a card is shortened on the card only ("Sp. trainers").
3. **A category's screen** is today's list without headings: the bar shows the category's name after the Guide tile and the cursor's place ("3/11"), the rows keep "Not yet" and the footer keeps the entry's first words. Left and right still move a screenful.
4. **The categories**, in this order: Play style, Modes, Battles, Special trainers, Legendaries, Places, Daily, House, Garden, Pokegear, Menus. A category with no entry for the save (House and Garden with EXTRAS Off) is not shown and the grid closes up.
5. **Garden is split from House**: The garden, Twelve plots, The gardener, The garden pen and The honey tree (5). House keeps 14.
6. **Special trainers: an entry each.** Steven, Lorelei, Valerie, Rei, Cynthia, Agatha, Kukui, Bill, Maylene, Flannery, Victor, Imakuni and Katy: who they are in a line, where they stand, when they battle, and that they have a gift where they do (not which). "Johto trainers" and "Kanto trainers" go. Cap, Laser, the wanderer and the challenger stay in Battles: they are the cart's own, with their own rules.
7. **Legendaries: an entry each or each group.** Raikou and Entei; Suicune; Ho-Oh; Lugia (both ways: the Silver Wing, and Melody's song); Kanto birds (with the guardians' relics); Mewtwo; Mew (today's "Faraway Island"); Celebi; The shrine again; Galarian birds. The last four move out of Places, which keeps 12. Each says what brings it out, where it waits and its level.
8. **"Caught" on a legendary's row.** A Legendaries entry names its species (`species = { "RAIKOU", "ENTEI" }`); when the save's Pokédex has all of them caught the row says "Caught" in place of "Not yet" or nothing. "The shrine again" has no species and keeps today's mark.
9. **Entries about Polished's own content name no module.** A Special trainers or Legendaries entry may leave `module` out; the test asks for a module only in the other categories. Entries that describe the cart's own code keep theirs (Celebi names `KurtGsBall`, Lugia `OrangeTreasures`).
10. **Nothing is hidden.** As today, every entry reads before it opens, with "Not yet" on its row. Legendaries is a list of spoilers for a first game, but the guide already tells where everything is and a player opens the category by choice. (Pending: I may prefer to hide an entry until a point of the story.)
11. **The one-offs that are not legendaries** (Snorlax, Lapras, Ursaluna, the Hisuian Typhlosion and the rest) get no entry: they stand in plain sight or the cart already hints at them.
12. **The texts are written from the scripts.** The coding thread reads each event's script in Polished 3.2.3 and the cart's own modules for the conditions and levels, as #973 did for the trainers; nothing is written from memory. Every line must fit the page (the test measures it) and the small font has no `;`.

## Pull requests

**PR 1: the pages.** `Guide.categories(save, extras)` (name, description, count, rows) in place of the one list of rows; the categories' grid and the three levels in `ui/Guide.lua`; a description per category; Garden split from House; the unit test and the `guide` driver follow (the grid's moves, a hidden empty category, B at each level). CHANGELOG and docs/extras.md's GUIDE paragraph. A picture of the real screens for me before the merge.

**PR 2: Special trainers and Legendaries.** The thirteen trainers' entries and the ten legendaries' entries, the four moved out of Places, `species` and the "Caught" label, `module` optional in those two categories. CHANGELOG and docs/extras.md (the lines of #973 that name the GUIDE's entries change too).

Development is for an Opus medium thread, as the project's rule says.
