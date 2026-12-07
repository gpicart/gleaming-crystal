# Plan: the DexNav marks a complete area

Written 2026-11-27 from a short brainstorm. I asked for the DexNav to say "You caught every Pokémon in this area!" with a little star once every species of the area is caught. The mock-up was shown and approved before any code (`dexnav/complete-area.png`, drawn over a real capture of Route 29; not a capture itself). This is one small PR, written on `main` at 6a903f0.

## What was checked before planning

- `DexNav.completion` already counts the area: distinct species (a variant form on its own) over every page of every time of day. `ui/DexNavView.drawBar` already turns the count and its ball gold when the count is complete. It was easy to miss.
- The count also took **every rod**, owned or not (decision 5 of `dexnav-plan.md`), while only the rods in the bag have a line on screen. With every visible cell caught, the bar could still say 9/10.
- WILD SCALING can add rows (rare slots evolve when the raise crosses their level), so a complete area can stop being complete later.
- The Pokégear map's bar already has a ★ for a place whose trainers and items are all done (`ui/MapBar.lua`).

## The decisions

1. **What the area is.** The map the player stands on (the DexNav's map), every time of day and every way of meeting with a line on screen: land, surf, Headbutt, Rock Smash and **only the rods in the bag**. A variant form counts on its own, as before. This replaces decision 5's "the count counts every rod": the count now matches what the screen shows, and a new rod opens the area again.
2. **The star is live, not saved.** It shows whenever the count is complete, and goes away if WILD SCALING adds a species not caught yet.
3. **The bar.** When complete, the count stays gold and the ball becomes a gold star (7x7).
4. **The footer.** When complete, the state line says `★ You caught every Pokémon here!` in dark gold. The picked species' own states (a refusal, the outbreak, the chain, the scaling's evolution) come first; this is the last one.
5. **The moment it happens.** After the battle in which the player catches the last species of the area, once back on the field, a text box says `You caught every Pokémon in this area!`. It shows once per area. The save keeps, per map, the list of species the message was shown for; if the area grows (a new rod, the scaling) and is completed again, the box shows again. Only when the player has the DexNav (the START row is offered).
6. **The Pokégear map is not touched.** Adding the Pokémon to the map's ★ is a bigger change left for later.
7. **The engine is not touched.** Everything is in `cart/`.

## The PR

- `DexNav.lua`: the count from the pages on screen; `DexNav.completion` also returns the area's key (its species, sorted); `DexNav.completeNews` (pure) says whether the box is due; a step listener (`Snapshot.onStep`) shows the box once the field is settled after a catch on that map.
- `ui/DexNavView.lua`: the star in the bar; the "complete" state colour.
- `ui/DexNavMenu.lua`: the footer's state line.
- Tests: the count without the rods not owned, the news (due, once, again when the area grows, never when the catch is not of the area), the footer's state order.

## Changes while coding

None yet.
