-- Neighbours and talking (docs/dev/phase2-plan.md, PR 5).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/talk.lua
--
-- Polished's opening, played through the engine's own VM with the cart's
-- script link, from a new game in the bedroom at 12:00:
--
-- 1. The time-of-day Moms: on the floor below, each of the four timed Mom
--    objects shows in its own period only, on Polished's hours (EVE too),
--    and a new game's flags leave exactly one Mom in the kitchen.
-- 2. Down the stairs, Mom's coord event: the Pokegear (a Polished-only
--    command), the clock questions (yes/no), and its flags and scene.
-- 3. Talking to Mom afterwards.
-- 4. At the lab door, Lyra's coord event takes the player in, and the lab's
--    scene script walks them up to Elm (intro, yes/no, the e-mail).
-- 5. The lab's leave check, and talking to Elm's aide.
-- 6. The music: Polished's song on the maps and in Mom's event (phase 2,
--    PR 6, by label; since phase 3, Polished's own arrangement, see
--    cart/runtime/Audio.lua and music.lua).
--
-- The checks read the engine's state (flags, scenes, string buffer, the
-- pages shown); the pages themselves are Polished's text, so they go to the
-- log and the screenshots in SHOT_DIR, never into the repository.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Music = require("src.core.Music")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local HOUR = 12
-- Polished's flags and engine flags these scripts touch, from the cache
-- (maps.lua object_events and the scripts' own operands).
local EVENT_PLAYERS_HOUSE_MOM_1, EVENT_PLAYERS_HOUSE_MOM_2 = 1680, 1681
local ENGINE_POKEGEAR, ENGINE_PHONE_CARD = 4, 2
local MISSING = "..." -- what the VM shows for a text key it cannot find

local function moms(world)
  local out = {}
  for _, npc in ipairs(world.npcs or {}) do
    if npc.def and npc.def.sprite == "SPRITE_MOM" then out[#out + 1] = npc end
  end
  return out
end

local function logPages(label, pages)
  for i, page in ipairs(pages) do
    L.say("%s page %d: %s", label, i, (page:gsub("\n", " / ")))
  end
end

local function checkPages(label, pages, atLeast)
  L.check(#pages >= atLeast, "%s: %d pages shown (at least %d)", label, #pages, atLeast)
  for i, page in ipairs(pages) do
    if page == MISSING then L.fail("%s: page %d has no text behind its key", label, i) end
  end
end

-- Steps `dir` until a script starts (a coord event), at most n steps.
-- Returns whether one did, and the page that was up before it.
local function untilScript(game, dir, n)
  local since = game.world.lastText or false
  local function started()
    local world = game.world
    return (world.vm and world.vm:running()) or W.waiting(world)
  end
  for _ = 1, n do
    if started() then return true, since end
    W.step(game, dir, true)
  end
  return started() and true or false, since
end

return function(game)
  L.open("talk")
  L.U.wait(5)
  local world = game.world
  L.check(world and world.map, "a world is up")
  world.clockHour = HOUR
  W.settle(world)
  W.at(world, "PLAYERS_HOUSE_2F", 3, 3, "the bedroom")
  local mapSongs = game.data.audio.mapSongs
  for map, song in pairs({ PLAYERS_HOUSE_2F = "Music_NewBarkTown", ELMS_LAB = "Music_ElmsLab",
      ROUTE_29 = "Music_Route29" }) do
    L.check(mapSongs[map] == song, "%s plays %s (%s)", map, song, tostring(mapSongs[map]))
  end
  L.check(Music.current() == "Music_NewBarkTown", "and New Bark's song is playing (%s)", tostring(Music.current()))

  -- 1. The time-of-day Moms, on the engine's own visibility test.
  local house = game.data.gen2Maps.PLAYERS_HOUSE_1F
  local periods = { { 6, "MORN", 1 }, { 12, "DAY", 2 }, { 18, "EVE", 8 }, { 22, "NITE", 4 }, { 3, "NITE", 4 } }
  for _, p in ipairs(periods) do
    world.clockHour = p[1]
    local shown = {}
    for _, obj in ipairs(house.objects) do
      if obj.sprite == "SPRITE_MOM" and obj.polishedTimeOfDay ~= 255 then
        if world:objectTimeVisible(obj) then shown[#shown + 1] = obj end
      end
    end
    L.check(#shown == 1 and shown[1].polishedTimeOfDay == p[3],
      "%02d:00 (%s): one timed Mom shows, the %s one (%d shown)", p[1], p[2], p[2], #shown)
  end
  world.clockHour = HOUR

  -- 2. Down the stairs; Mom is in the kitchen, alone.
  W.walk(game, "right", 1)
  W.goTo(game, 7, 1)
  W.through(game, "up", 2)
  W.at(world, "PLAYERS_HOUSE_1F", nil, nil, "down the stairs")
  L.U.wait(20)
  local before = moms(world)
  L.check(#before == 1, "a new game has one Mom on the floor below (%d)", #before)
  L.check(world.events:get(EVENT_PLAYERS_HOUSE_MOM_2) and not world.events:get(EVENT_PLAYERS_HOUSE_MOM_1),
    "the new game's seed hides the timed Moms and shows the first")
  L.U.shot(game, L.out .. "/talk-1f.png")

  -- Mom's coord events are on (10,4), (11,4), (9,1) and (9,2): walking down
  -- from the stairs crosses one.
  local started, since = untilScript(game, "down", 6)
  L.check(started, "a coord event starts Mom's script (at %d,%d)", world.player.cellX, world.player.cellY)
  L.waitFor("Mom's first page", function() return W.waiting(world) end, 900)
  L.check(Music.current() == "Music_Mom", "Mom's event plays Mom's song (%s)", tostring(Music.current()))
  local pages = W.talkThrough(game, "Mom's event", nil, L.out .. "/talk-mom-event.png", since)
  logPages("mom-event", pages)
  checkPages("Mom's event", pages, 5) -- no clock questions (game-clock-plan.md, PR 2)
  local item = world.vm and world.vm.stringBuffer
  local named = false
  for _, page in ipairs(pages) do
    if item and item ~= "" and page:find(item, 1, true) then named = true end
  end
  L.check(item and item ~= "?" and named,
    "givespecialitem named the Pokegear from the cache's names (%s)", tostring(item))
  L.check(world:engineFlag(ENGINE_POKEGEAR) and world:engineFlag(ENGINE_PHONE_CARD),
    "the Pokegear and its phone card are on")
  L.check(world.events:get(EVENT_PLAYERS_HOUSE_MOM_1) and not world.events:get(EVENT_PLAYERS_HOUSE_MOM_2),
    "the event swaps Mom's flags")
  L.check(world.mapScenes.PLAYERS_HOUSE_1F == 1, "and moves the floor below to scene 1 (%s)",
    tostring(world.mapScenes.PLAYERS_HOUSE_1F))

  -- 3. Talking to Mom: she is still at (9,4) until the map reloads.
  local mom = moms(world)[1]
  L.check(mom ~= nil, "Mom is still in the kitchen")
  W.goTo(game, mom.cellX + 1, mom.cellY)
  local talk = W.talkTo(game, "left", "Mom", L.out .. "/talk-mom.png")
  logPages("mom", talk)
  checkPages("talking to Mom", talk, 1)

  -- 4. Out of the house; Lyra's coord event at the lab door, (6,4).
  W.goTo(game, 9, 6)
  W.through(game, "down", 3)
  W.at(world, "NEW_BARK_TOWN", nil, nil, "out into the town")
  L.U.wait(20)
  W.goTo(game, 6, 5)
  -- Polished numbers a map's objects from 1, Crystal from 2: the scene must
  -- move Lyra (the second object), not the rival (the first).
  local rivalNpc, lyraNpc
  for _, npc in ipairs(world.npcs or {}) do
    if npc.def and npc.def.sprite == "SPRITE_RIVAL" then rivalNpc = npc end
  end
  local rivalAt = rivalNpc and (rivalNpc.cellX .. "," .. rivalNpc.cellY)
  local lyraSeen = false
  started, since = untilScript(game, "up", 2)
  for _ = 1, 120 do
    for _, npc in ipairs(game.world.npcs or {}) do
      if npc.def and npc.def.sprite == "SPRITE_LYRA" and not npc.hidden then lyraSeen = true; lyraNpc = npc end
    end
    if lyraSeen then break end
    L.U.wait(1)
  end
  L.check(rivalNpc == nil or (rivalNpc.cellX .. "," .. rivalNpc.cellY) == rivalAt,
    "the rival stays by the lab window (%s, was %s)", rivalNpc and (rivalNpc.cellX .. "," .. rivalNpc.cellY) or "-",
    tostring(rivalAt))
  L.check(lyraSeen, "Lyra appears for her walk to the lab door")
  L.check(started, "Lyra's coord event starts at the lab door")
  -- Lyra's walk ends in a warp into the lab, whose scene 0 walks the player
  -- up to Elm (a deferred scene script) with no pause between: one run.
  local lab = W.talkThrough(game, "Lyra and Elm", 12000, L.out .. "/talk-lyra.png", since)
  logPages("lyra-elm", lab)
  checkPages("Lyra and Elm", lab, 4)
  W.at(world, "ELMS_LAB", nil, nil, "Lyra takes the player into the lab")
  L.check(world.mapScenes.ELMS_LAB == 1, "the lab is at scene 1 (%s)", tostring(world.mapScenes.ELMS_LAB))
  L.check(world.mapScenes.NEW_BARK_TOWN == 2, "the town is at scene 2 (%s)",
    tostring(world.mapScenes.NEW_BARK_TOWN))
  L.U.shot(game, L.out .. "/talk-lab.png")

  -- 5. The lab's scene 1 keeps the player by Elm until they pick a Pokemon:
  -- stepping on (4,6) or (5,6) runs LabTryToLeaveScript, which sends them
  -- back up.  starter.lua picks the starter; here, after checking the
  -- block, the driver moves the lab to scene 2 (no coord events, no scene
  -- script) as a stand-in, and walks to Elm's aide at (2,9).
  for _, npc in ipairs(world.npcs) do
    L.say("lab object %s at (%d,%d)", tostring(npc.def and npc.def.sprite), npc.cellX, npc.cellY)
  end
  local fromX = world:npcAt(4, 5) and 5 or 4
  W.goTo(game, fromX, 5)
  started, since = untilScript(game, "down", 1)
  L.check(started, "stepping on (%d,6) starts the lab's leave check", fromX)
  local leave = W.talkThrough(game, "the leave check", nil, nil, since)
  logPages("leave", leave)
  checkPages("the leave check", leave, 1)
  L.check(world.player.cellY < 6, "and it walks the player back (now %d,%d)",
    world.player.cellX, world.player.cellY)
  world.mapScenes.ELMS_LAB = 2
  local aide
  for _, npc in ipairs(world.npcs) do
    if npc.def and npc.def.sprite == "SPRITE_SCIENTIST" then aide = npc end
  end
  L.check(aide ~= nil, "the aide is in the lab")
  local spots = {
    { aide.cellX + 1, aide.cellY, "left" }, { aide.cellX, aide.cellY - 1, "down" },
    { aide.cellX - 1, aide.cellY, "right" }, { aide.cellX, aide.cellY + 1, "up" },
  }
  local spot
  for _, s in ipairs(spots) do
    if W.route(world, s[1], s[2]) then spot = s; break end
  end
  L.check(spot ~= nil, "a cell beside the aide is reachable")
  W.goTo(game, spot[1], spot[2])
  local aideTalk = W.talkTo(game, spot[3], "the aide", L.out .. "/talk-aide.png")
  logPages("aide", aideTalk)
  checkPages("talking to the aide", aideTalk, 1)

  L.pass("Mom's Pokegear, Mom, Lyra, Elm and the aide talk through the cart's script link")
end
