# Plan: clouds in the 3D sky and in the water

Written 2026-11-26. I asked whether the light-blue diagonal streaks on 3D pond water were clouds. They were not: the voxel mod's sky has no clouds, and the streaks are its water reflecting the sky's pale band off the wave crests. I chose to have real clouds instead, in the sky and in the water. I saw a prototype in the real game before this plan (shots in the project files, `nubes-agua/mock/`; code at commit 0d19f0e5 on this branch, taken back out by the next commit). No code is written until I approve this plan. Every change made while coding goes in "Changes while coding" at the end.

Three PRs. The plan is written on `main` at 97ffb3c.

## What was checked before planning

**The streaks are Gmarc's, by design.** Voxel mod v1.0.19, `lib/Water.lua`: each one-pixel water column tilts its reflection by the wave field's slope (`Water.WAVE_SLOPE = 3.5`, opened up by `WAVE_SLOPE_LEAN` on the steep cameras). The dominant wave train runs diagonally, so where a crest faces the pale end of the sky ramp the whole crest reflects as a bright streak; the swell groups them in sets. `lib/Sky.lua` paints the sky as flat bands with a checker dither, "no clouds, nothing moving". The cart does not touch either file today.

**Both can be extended from the cart without editing the mod.**

- Water: the shader source is built by `Water._source(grid, bare)` (exported "for the suite") and compiled by `Water.shader(grid)`. The cart can take that source, add the cloud code at two known lines (the reflected sky in `effect()`, `refl = bodyAt(r, skyAt(r, parity), parity);`, and the final mix, `vec3 rgb = mix(base, refl, ...)`), compile it, and fall back to the mod's own shader if either line is missing. `Water.begin` binds the shader, so a wrap of it sends the cloud uniforms after.
- Sky: `Sky.paint`'s shader is a local, so it cannot be replaced; instead a wrap of `Sky.paint` draws a second pass over the sky region with the cart's own shader. Each pixel's direction comes from the inverse of the camera matrix (`Voxel3D.vp`), so the sky's clouds and the water's sit in the same world.
- `Water.WAVE_SLOPE` is a module field read every frame: setting it to 0 removes the streaks and keeps the wave columns themselves (their height and lit sides stay).

**What the prototype showed.** Clouds in the water read at every camera; in the sky they show on the low cameras (75 and 50), where the horizon is in frame. The moon stays visible because the clouds are skipped around it. At dusk the sky's clouds stayed white, which looks wrong against the orange bands. The rain in the shots was forced by the driver.

**Rain.** The cart already knows when it rains on a map: `Weather.state.weather` (`cart/runtime/Weather.lua`, from Polished's overcast table through `Overcast.forWorld`).

## The decisions

1. **Where**: the sky and the water (my choice, 2026-11-26). Indoors and in caves nothing changes: the mod's water has no sky to reflect there.
2. **Look**: pixel edges on the diorama's grid, a checker-dithered rim, a lit top and a darker underside. Two colours per cloud, like the sky's own bands.
3. **Movement**: the clouds drift slowly with a fixed wind (about 6 world pixels a second). The sky and the water use the same field, so a cloud and its reflection move together.
4. **No wave streaks**: the waves no longer tilt the reflection (`WAVE_SLOPE` 0). The sun and moon reflect as a clean disc instead of a broken glitter path; that is the cost.
5. **Night**: dark grey-blue clouds, never over the moon or its reflection.
6. **Rain**: more cover (about 60% instead of 35%) and greyer, while `Weather` says it rains on the map, including the thunderstorm.
7. **Dusk and dawn**: the clouds take the sky's warm colour: the lit side mixes toward the twilight glow colour (`DayNight.glow`), the underside toward the sky's darkest band. I recommend this; the prototype did not do it.
8. **Option**: a CLOUDS row in the cart's 3D options, on by default. Off gives back the mod's water exactly as it is today, streaks included. I recommend it because the change touches every lake in the game and some players may prefer Gmarc's look.
9. **Cameras**: the orbit cameras first (PR 1). The first-person and over-the-shoulder cameras paint the sky through a ray fan (`Sky.paint`'s `ray` path), so their sky clouds come in PR 3. Their water already gets the clouds in PR 1.
10. **Battles**: the battle camera keeps its flat sky (the mod paints no bands there), so no sky clouds. Its water, if any shows, follows PR 1.

## The PRs

**PR 1: clouds in the water and the orbit sky.** `cart/runtime/compat/VoxelClouds.lua` from the prototype, cleaned: the water shader extension with its fallback, the sky pass, `WAVE_SLOPE` 0, the CLOUDS option (decision 8), one log line when the mod's source is not recognised. Unit tests (cloud): the source patch finds both lines in the pinned mod's source and leaves it alone when they are missing; the 4x4 inverse; the colour and cover table. Driver `cart/tests/drivers/voxelclouds.lua`: Route 32 and New Bark at the high and low cameras, before and after, two shots two seconds apart to show the drift, the option off giving the old picture.

**PR 2: time of day and rain.** Dusk and dawn colours (decision 7), night grey, rain from `Weather.state` (decision 6), with the cover easing in and out over a few seconds when the weather changes instead of jumping. Driver: the same places at dusk, night and on a rainy day (a map and weekday from Polished's overcast table, not a forced flag).

**PR 3: the free cameras.** The sky clouds on the ray-fan path (first person and over the shoulder), on the same angular grid the mod's skybox uses so they do not shimmer when the head turns. Driver: one shot each.

## Tests

Unit tests on every PR (`scripts/test.sh`). The voxel driver per PR, on my PC through `~/bin/gleaming-driver.sh` for the checks and in the cloud for the shots I need to see. No full battery.

## Risks

- **A mod update changes the two lines.** The patch then finds nothing and the game draws the mod's own water with one log line. The pinned version is v1.0.19; the unit test fails first if the pin moves.
- **Cost.** The cloud field is three noise samples per water or sky pixel, plus one for the underside. Small next to the water's reflection march; checked with the mod's own frame timer on my PC in PR 1.
- **Precision on phones.** The noise is wrapped to a 289-cell period and the wind offset is wrapped in Lua, so the numbers stay small at mediump.

## Changes while coding

- PR 1 keeps the prototype's night grey and its rain look (read from `Weather.state.weather`), so a night lake does not show white clouds before PR 2. PR 2 still adds the dusk colours, the easing and the driver on a real rainy day.
- The water patch also refuses a mod source where one of its three places is there twice, not only missing.
- PR 2's rainy-day driver uses the Lake of Rage on a Monday instead of Azalea: Azalea does not rain until the Slowpoke Well is cleared, which a fresh driver game has not done.
- Night is a blend, not a switch: the clouds turn grey with the clock's night weight (the violet twilight counts half), so dusk into night has no jump. Rain also takes most of the dusk's colour out.
- PR 3: a rolled VR eye (Sky.paint's `axis` path) keeps its plain sky; only the ray-fan cameras (first person, over the shoulder) get the skybox clouds. The clear ring around the sun or moon there is measured in radians against the body's world direction, since the disc hangs in the world on those cameras.
