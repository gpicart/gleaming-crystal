-- Phase 24, PR 2: the Rocket heist in the running game
-- (docs/dev/phase24-plan.md, cart/runtime/Heist.lua); the chain, PR 1 of
-- docs/dev/heist-chain-plan.md: the Radio Tower held floor by floor.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/heist.lua
--
-- The day is the drivers' fixed clock (tools/driver_seed.lua), then moved
-- to a period whose place is the Radio Tower.
--   1. Before the Radio Tower is free, no heist.  After, the period's place.
--      Every place: each post is walked to from the warps, on no object,
--      and sees along walkable cells;
--      a post that `guards` a cell (the tower's stairs) closes it: from the
--      map's warps, without the post's cell and the cells it sees, it is
--      not reached.
--   2. In the tower: grunt 1 at the 1F stairs, a trainer that sees; Team
--      Rocket's song on its floors; the AGENDA, the map card's R and the
--      news name the place.  Arriving on a post's cell: that grunt waits
--      for the next load.
--   3. The executive on 5F first: "Deal with my grunts first." and no battle.
--   4. The three grunts, each seen from his line: the "!", the walk up,
--      two Pokemon each at the party's top minus 2; each says his own
--      parting line and warps out (SFX_WARP_FROM, teleport_from), gone
--      once beaten, and not back on re-entry.
--   4b. The tower's people (PR 2): each says their frightened line, not
--      their own script (the Lucky Number, the quiz, Buena, the prize
--      counter closed).
--   5. The executive, seen from his line on 5F: four Pokemon at the party's
--      top; the prize and 5 BP; the parting line and the warp out; the
--      squad gone; the AGENDA says "driven
--      out"; the tower's own song back.
--   5b. After: the receptionist and the Director thank you; the Lucky
--      Number man is back to his own script.
--   5c. Every other place with posts (PR 3 on), in a period that draws it:
--      the song, the three grunts seen and beaten, its people's lines, the
--      executive, its own song back, the thanks.
--   6. The next period: another place, the squad back in full.
--   7. EXTRAS Off: no heist.
--
-- HEIST_FRAMES=1 writes a shot every two frames while grunt 1 and the
-- executive leave (heist-leave-*.png, for a GIF); HEIST_3D=1 turns the 3D
-- on first (Gmarc's mod installed, tools/voxel_mod.sh), HEIST_3D=0 off.
--
-- Stand-ins, all logged: the events, the badges, the party, the warps, the
-- day moved, the foe at 1 HP (the win made sure, as the wanderer's).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "heist")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

return function(game)
  L.open("heist")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local Heist = module("runtime.Heist", "placeIndex")
  local DailyObjects = module("runtime.DailyObjects", "tiles")
  local Options = module("runtime.Options", "extrasOn")
  local DayIcons = module("runtime.ui.DayIcons", "collect")
  L.check(Heist and DailyObjects and Options and DayIcons, "the cart's modules are loaded")
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true
  if os.getenv("HEIST_3D") == "1" or os.getenv("HEIST_3D") == "0" then
    local on = os.getenv("HEIST_3D") == "1"
    require("src.render.Pipelines").setLevel("voxel", on and 1 or 0)
    L.say("stand-in: the 3D %s (HEIST_3D)", on and "on" or "off")
  end

  -- What a beaten Rocket does on the way out: SFX_WARP_FROM and a
  -- teleport_from movement (DailyObjects.teleportOut).  With HEIST_FRAMES,
  -- a shot every two frames from the parting line to the end of the warp.
  local function warpProbe(world, label, line)
    local seen = { sfx = false, teleport = false }
    local warpId = world:sfxIdNamed("Sfx_WarpFrom", 20)
    local move, sfx = world.beginMovement, world.playSfx
    world.beginMovement = function(self, obj, bytes, done)
      for _, b in ipairs(bytes or {}) do if b == 0x4c then seen.teleport = true end end
      return move(self, obj, bytes, done)
    end
    world.playSfx = function(self, id, ...)
      if id == warpId then seen.sfx = true end
      return sfx(self, id, ...)
    end
    local frames, n, tick, input = os.getenv("HEIST_FRAMES") == "1" and label, 0, 0, P.input
    if frames then
      game.driverSpeed = 1
      P.input = function(top)
        local t = world.lastText and tostring(world.lastText):gsub("[\n\v]", " ") or ""
        if (seen.teleport or t:find(line, 1, true)) and n < 90 then
          tick = tick + 1
          if tick % 2 == 0 then
            n = n + 1
            L.U.shot(game, ("%s/heist-leave-%s-%03d.png"):format(L.out, frames, n))
          end
        end
        return input(top)
      end
    end
    function seen.stop()
      world.beginMovement, world.playSfx = nil, nil
      P.input = input
      if frames then game.driverSpeed = nil end
    end
    return seen
  end

  local function team(level)
    local list = {
      { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
      { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
      { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
      { "STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" } },
      { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
      { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    }
    local party = {}
    for i, t in ipairs(list) do
      local m = Mon.new(data, t[1], level)
      m.moves = {}
      for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
      party[i] = m
    end
    return party
  end
  -- Chain mode (phase 32, the long run's extras): the run's badges and
  -- party (the squad's sizes follow its badge count), its cleared places,
  -- the walk to the squad.
  local chained = L.start(game, "heist", {
    badges = { "ZEPHYR" }, party = 1, settle = W.settle,
    set = function()
      game.save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true, STORM = true, MINERAL = true, GLACIER = true, RISING = true }
      game.save.party = team(40)
      L.say("stand-in: eight badges, a party of six at L40")
    end,
  })
  save = game.save
  local events = game.world.events
  local okW, Whiteout = pcall(require, "mods.gleaming_crystal.runtime.battle.Whiteout")
  local nBadges = chained and okW and Whiteout.badgeCount and Whiteout.badgeCount(save) or 8
  local gruntSize, execSize = Heist.gruntSize(nBadges), Heist.execSize(nBadges)
  L.say("%d badges: grunts of %d, the executive with %d", nBadges, gruntSize, execSize)
  save.gleamingHeist = nil

  -- ------------------------------------------------ 1: the draw
  events:set(Heist.EVENT_CLEARED_RADIO_TOWER, false)
  L.check(Heist.today(save, game.world) == nil, "before the Radio Tower is free: no heist")
  events:set(Heist.EVENT_CLEARED_RADIO_TOWER, true)
  local unset = 0
  for _, p in ipairs(Heist.PLACES) do
    if p.event and not events:get(p.event) then unset = unset + 1; events:set(p.event, true) end
  end
  if unset > 0 or not chained then
    L.say("stand-in: the Radio Tower, the Slowpoke Well and the hideout cleared, the power back (%d set)", unset)
  end
  -- The tower as the story leaves it once it is free (pokecrystal's flags):
  -- its Rockets and the black belt on 2F's stairs hidden, the civilians
  -- back (both groups), the Card Key's shutter open, the real Director
  -- back in his office (5F's scene 2: the fake one's trigger spent).
  local AFTER = { [1692] = true, [1695] = true, [43] = true, [1693] = false, [1694] = false, [1696] = false }
  if (game.world.mapScenes.RADIO_TOWER_5F or 0) < 2 then
    game.world.mapScenes.RADIO_TOWER_5F = 2
    L.say("stand-in: RADIO_TOWER_5F's scene as after the story (2)")
  end
  local moved = 0
  for n, v in pairs(AFTER) do
    if (events:get(n) and true or false) ~= v then moved = moved + 1; events:set(n, v) end
  end
  if moved > 0 then L.say("stand-in: the tower's story flags as after its takeover (%d moved)", moved) end
  -- Each post: walked to from the map's warps (the rock around a cave is
  -- walkable collision nobody steps onto), on no object of the map's, and
  -- closing the next post (or its `guards` cell).
  local Map = require("src.world.gen2.Map")
  local STEPS = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
  local function reach(map, def, blocked)
    local seen, queue, qi = {}, {}, 1
    for _, w in ipairs(def.warps or {}) do
      local k = w.y * 1024 + w.x
      if not seen[k] then seen[k] = true; queue[#queue + 1] = { w.x, w.y } end
    end
    while queue[qi] do
      local c = queue[qi]; qi = qi + 1
      for dir, d in pairs(STEPS) do
        local nx, ny = c[1] + d[1], c[2] + d[2]
        local k = ny * 1024 + nx
        if not seen[k] and not blocked[k] and map:inBounds(nx, ny) and map:isWalkableCell(nx, ny)
            and map:stepPermitted(c[1], c[2], dir) then
          seen[k] = true; queue[#queue + 1] = { nx, ny }
        end
      end
    end
    return seen
  end
  local function sees(post, x, y)
    for _, c in ipairs(Heist.sightCells(post)) do if c[1] == x and c[2] == y then return true end end
    return false
  end
  for _, p in ipairs(Heist.PLACES) do
    local posts = Heist.posts(p)
    local byMap = {}
    for _, post in ipairs(posts) do
      byMap[post.map] = byMap[post.map] or {}
      table.insert(byMap[post.map], post)
    end
    for mapId, list in pairs(byMap) do
      local def = game.world.maps[mapId]
      local map = Map.new(def, game.world.tilesets[def.tileset])
      local objects = {}
      -- The map's own objects that are on it now (an object hidden by its
      -- flag, as 2F's black belt on the stairs once the tower is free, is not).
      for _, o in ipairs(def.objects or {}) do
        if o.x and o.y and not o.cartDaily and events:objectVisible(o.eventFlag) then objects[o.y * 1024 + o.x] = true end
      end
      local open = reach(map, def, {})
      local okReach, okFree, okSight = true, true, true
      for _, post in ipairs(list) do
        local k = post.y * 1024 + post.x
        -- What the post closes: its `guards` cell (the tower's stairs), or
        -- the next post's cell on the same map (the chain).
        local guards = post.guards
        for i, q in ipairs(posts) do
          if p.posts and q == post and not guards and posts[i + 1] and posts[i + 1].map == mapId then
            guards = { posts[i + 1].x, posts[i + 1].y }
          end
        end
        if not open[k] then okReach = false; L.say("%s: (%d,%d) is not reached from the warps", mapId, post.x, post.y) end
        if objects[k] then okFree = false; L.say("%s: (%d,%d) is an object's cell", mapId, post.x, post.y) end
        for _, c in ipairs(Heist.sightCells(post)) do
          local ck = c[2] * 1024 + c[1]
          if not (map:inBounds(c[1], c[2]) and map:isWalkableCell(c[1], c[2])) or objects[ck] then
            okSight = false; L.say("%s: the post at (%d,%d) sees (%d,%d), not a free floor cell", mapId, post.x, post.y, c[1], c[2])
          end
        end
        if guards then
          local blocked = { [k] = true }
          for _, c in ipairs(Heist.sightCells(post)) do blocked[c[2] * 1024 + c[1]] = true end
          local g = guards
          -- From the place's entrances on this map (the Game Corner: its
          -- street door, the hideout behind it is only entered from there),
          -- else from every warp but the guarded one.
          local entry = { warps = {} }
          local listed = p.entrances and p.entrances[mapId]
          if listed then
            for _, e in ipairs(listed) do entry.warps[#entry.warps + 1] = { x = e[1], y = e[2] } end
          else
            for _, w in ipairs(def.warps or {}) do
              if not (w.x == g[1] and w.y == g[2]) then entry.warps[#entry.warps + 1] = w end
            end
          end
          local got = reach(map, entry, blocked)
          L.check(not got[g[2] * 1024 + g[1]], "%s: the post at (%d,%d) cannot be walked around to (%d,%d)",
            mapId, post.x, post.y, g[1], g[2])
        end
      end
      L.check(okReach, "%s (%s): the player walks to the posts", mapId, p.name)
      L.check(okFree, "%s (%s): the posts are on none of the map's objects", mapId, p.name)
      L.check(okSight, "%s (%s): each post sees along free floor", mapId, p.name)
    end
  end
  -- The tower's period: the clock moved to the first period that draws it.
  local real = DailyObjects.today
  local day0 = real()
  for k = 0, 200 do
    DailyObjects.today = function() return day0 + 3 * k end
    local hk = Heist.today(save, game.world)
    if hk and hk.map == "RADIO_TOWER_1F" then
      if k > 0 then L.say("stand-in: the clock moved %d days, to the Radio Tower's period", 3 * k) end
      day0 = day0 + 3 * k
      break
    end
  end
  DailyObjects.today = function() return day0 end
  local h = Heist.today(save, game.world)
  L.check(h, "a heist this period")
  local exec = Heist.member(h.period, h.trainerId, Heist.SQUAD)
  L.say("period %d: %s at %s, %d days left", h.period, exec.name, h.map, h.daysLeft)

  local posts = Heist.posts(h.place) -- the place being walked (arrival, intoSight)
  L.check(h.map == "RADIO_TOWER_1F" and #posts == Heist.SQUAD, "the Radio Tower's period, four posts")
  local okMusic, Music = pcall(require, "src.core.Music")
  local function song() return okMusic and Music.mapSong and Music.mapSong() or nil end
  local function npcDef(x, y)
    local npc = P.npcAt(game.world, x, y)
    return npc and npc.def
  end
  -- A free floor cell next to the map's first warp: where the player comes in.
  -- `to` (x, y), when given: a cell the arrival must walk to (the tower's
  -- upper floors are two halves that do not connect).
  local function arrival(mapId, to)
    local def = game.world.maps[mapId]
    local map = Map.new(def, game.world.tilesets[def.tileset])
    local warps = {}
    for _, w in ipairs(def.warps or {}) do warps[w.y * 1024 + w.x] = true end
    for _, o in ipairs(def.objects or {}) do
      if o.x and o.y and not o.cartDaily and events:objectVisible(o.eventFlag) then warps[o.y * 1024 + o.x] = true end
    end
    for _, w in ipairs(def.warps or {}) do
      for _, d in pairs(STEPS) do
        local x, y = w.x + d[1], w.y + d[2]
        local seenBy = false
        for _, post in ipairs(posts) do if post.map == mapId and (sees(post, x, y) or (post.x == x and post.y == y)) then seenBy = true end end
        local ok = map:inBounds(x, y) and map:isWalkableCell(x, y) and not warps[y * 1024 + x] and not seenBy
        if ok and to then
          -- `to` or a cell beside it, or two away (across a counter).
          local got = reach(map, { warps = { { x = x, y = y } } }, {})
          ok = got[to[2] * 1024 + to[1]]
          for _, d2 in pairs(STEPS) do
            for k = 1, 2 do
              if got[(to[2] + k * d2[2]) * 1024 + to[1] + k * d2[1]] then ok = true end
            end
          end
        end
        if ok then return x, y end
      end
    end
    L.fail("%s: no free cell next to a warp", mapId)
  end
  local function enter(mapId, x, y, facing)
    if not x then x, y = arrival(mapId) end
    if chained then
      P.enter(game, mapId, x, y, facing or "up", "the tower")
    else
      game.world:warpToMapId(mapId, x, y, facing or "up")
    end
    P.settle(game)
  end

  -- ------------------------------------------------ 2: on the map
  enter("RADIO_TOWER_1F")
  L.check(game.world.map.id == "RADIO_TOWER_1F", "on RADIO_TOWER_1F")
  if not chained then L.say("stand-in: warped to RADIO_TOWER_1F") end
  local g1 = npcDef(posts[1].x, posts[1].y)
  L.check(g1 and g1.type == "OBJECTTYPE_GENERICTRAINER" and g1.sight == posts[1].sight and g1.trainer,
    "grunt 1 at the 1F stairs (%d,%d), a trainer that sees %d", posts[1].x, posts[1].y, posts[1].sight)
  L.check(song() == Heist.SONG, "Team Rocket's song on 1F (%s)", tostring(song()))
  local rows = Heist.agendaRows(save, game.world)
  L.check(L.agendaText(rows[1]) == ("Rockets: %s - %d day%s"):format(h.place.name, h.daysLeft, h.daysLeft == 1 and "" or "s")
    and rows[1].map == h.map, "the AGENDA's row (%s)", L.agendaText(rows[1]))
  L.check(DayIcons.info(save, data, game.world).rocket == h.map, "the map card's R")
  P.shot(game, "squad")

  -- 2026-11-27: the map card's R sits centred just above its landmark
  -- (DayIcons.OWN_OFFSET), not on the road beside it.  Shot from the place
  -- (the player's icon over it) and from a town of the same region.
  local Screens = require("src.ui.Screens")
  save.pokegearFlags = save.pokegearFlags or {}
  save.pokegearFlags.map = true
  local function mapShot(label)
    local gear = Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = game.world:currentLandmarkId(),
    })
    L.U.wait(20)
    L.check(gear:switchCard("map"), "the map card (%s)", label)
    L.U.wait(10)
    gear:drawPanel()
    local rd = gear:radioData()
    local index = rd.mapLandmark[h.map]
    local entry = index and rd.landmarks[index]
    local r
    for _, icon in ipairs(gear.polishedView.icons or {}) do
      if icon.icon == "rocket" then r = icon end
    end
    local o = DayIcons.OWN_OFFSET.rocket
    L.check(r and entry and r.x == entry.x + o[1] and r.y == entry.y + o[2],
      "the R just above %s's landmark (%s,%s from %s,%s)", h.map, tostring(r and r.x), tostring(r and r.y),
      tostring(entry and entry.x), tostring(entry and entry.y))
    P.shot(game, "map-r-" .. label)
    L.gearClose(game, gear, 20)
  end
  mapShot("at-place")
  local town = h.place.kanto and "PALLET_TOWN" or "NEW_BARK_TOWN"
  game.world:warpToMapId(town, 5, 8, "down")
  P.settle(game)
  L.say("stand-in: warped to %s for the map card", town)
  L.check(song() ~= Heist.SONG, "not outside the tower (%s)", tostring(song()))
  mapShot("from-town")
  -- Decision 8: a load with the player on a post's cell leaves that grunt out.
  game.world:warpToMapId("RADIO_TOWER_1F", posts[1].x, posts[1].y, "down")
  L.U.wait(20)
  L.check(not P.npcAt(game.world, posts[1].x, posts[1].y), "arriving on grunt 1's cell: he waits for the next load")
  L.say("stand-in: warped onto grunt 1's cell")
  enter("RADIO_TOWER_1F")
  L.check(P.npcAt(game.world, posts[1].x, posts[1].y), "the next load: grunt 1 back at his post")

  -- ------------------------------------------------ 3: the executive waits
  local seen
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      seen = { classId = b.trainer.classId, party = {} }
      for _, m in ipairs(b.enemyParty or {}) do seen.party[#seen.party + 1] = { species = m.species, level = m.level } end
      -- At 1 HP a berry or a faster foe could still turn a seed's battle
      -- (phase 29's close lost one): no item and only Splash too.
      for _, m in ipairs(b.enemyParty or {}) do
        m.hp = math.min(m.hp or 1, 1)
        m.item = nil
        m.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
      end
      L.say("stand-in: the foe's Pokemon at 1 HP, no item, only Splash (the win is made sure)")
    end
    return b
  end
  local ep = posts[Heist.SQUAD]
  game.world:warpToMapId(ep.map, arrival(ep.map, { ep.x, ep.y - 1 }))
  P.settle(game)
  L.say("stand-in: warped to %s before the grunts are beaten", ep.map)
  L.check(song() == Heist.SONG, "Team Rocket's song on 5F (%s)", tostring(song()))
  local ed = npcDef(ep.x, ep.y)
  L.check(ed and ed.type == "OBJECTTYPE_SCRIPT" and (ed.sight or 0) == 0,
    "the executive sees nobody while grunts stand")
  seen = nil
  local text = P.joined(P.talkAt(game, ep.x, ep.y, "the executive, first"))
  P.settle(game)
  L.say("the executive: %s", text:sub(1, 120))
  L.check(seen == nil, "no battle while grunts stand")
  L.check(text:find("grunts first", 1, true) ~= nil, "\"Deal with my grunts first.\"")
  game.world:warpToMapId("RADIO_TOWER_4F", arrival("RADIO_TOWER_4F"))
  P.settle(game)
  L.check(song() == Heist.SONG, "Team Rocket's song on 4F, where no Rocket stands (%s)", tostring(song()))

  -- ------------------------------------------------ 4: the grunts, on sight
  -- Into the post's line from the side (or from one cell past its sight),
  -- one step: the engine's eyesight test engages him.
  local FACE = { up = "down", down = "up", left = "right", right = "left" }
  local function intoSight(post, label)
    local d = Heist.FACING[post.facing]
    local far = Heist.sightCells(post)[post.sight]
    local def = game.world.maps[post.map]
    local map = Map.new(def, game.world.tilesets[def.tileset])
    local taken = {}
    for _, o in ipairs(def.objects or {}) do
      if o.x and o.y and not o.cartDaily and events:objectVisible(o.eventFlag) then taken[o.y * 1024 + o.x] = true end
    end
    -- The other squad members still standing on this map: their lines
    -- are not a place to warp to (the Game Corner's grunt 2 sees the cell
    -- beside grunt 1's line).
    local _, hh = Heist.active(save, game.world)
    local others = {}
    for slot, q in ipairs(Heist.posts(hh.place)) do
      if q ~= post and q.map == post.map and not hh.rec.beaten[slot] then others[#others + 1] = q end
    end
    local function free(x, y)
      if not (map:inBounds(x, y) and map:isWalkableCell(x, y)) or sees(post, x, y) or taken[y * 1024 + x] then return false end
      for _, q in ipairs(others) do
        if sees(q, x, y) or (q.x == x and q.y == y) then return false end
      end
      return true
    end
    -- Beyond the line's far end, or beside one of its cells (the far one
    -- first): the step goes into the line.
    local line = Heist.sightCells(post)
    local tries = { { far[1] + d[1], far[2] + d[2], FACE[post.facing] } }
    for k = #line, 1, -1 do
      local c = line[k]
      for dir, s in pairs({ left = { 1, 0 }, right = { -1, 0 }, up = { 0, 1 }, down = { 0, -1 } }) do
        if s[1] ~= -d[1] or s[2] ~= -d[2] then
          if not (s[1] == d[1] and s[2] == d[2]) then tries[#tries + 1] = { c[1] + s[1], c[2] + s[2], dir } end
        end
      end
    end
    for _, t in ipairs(tries) do
      if free(t[1], t[2]) then
        game.world:warpToMapId(post.map, t[1], t[2], t[3])
        P.settle(game)
        L.say("stand-in: warped to %s (%d,%d), one step from %s's line", post.map, t[1], t[2], label)
        local since = game.world.lastText or false
        W.step(game, t[3], true)
        L.U.wait(10)
        return P.through(game, label, since)
      end
    end
    L.fail("%s: no free cell to step into the line from", label)
  end
  local money = save.player.money or 0
  for slot = 1, Heist.SQUAD - 1 do
    local post = posts[slot]
    seen = nil
    local gtop = Heist.partyLevel(save.party)
    local m = Heist.member(h.period, h.trainerId, slot)
    local line = Heist.leaving(m, slot):gsub("[\n\v]", " ")
    local probe = warpProbe(game.world, slot == 1 and "grunt1" or nil, line)
    local said = P.joined(intoSight(post, "grunt " .. slot)):gsub(" / ", " "):gsub("[\n\v]", " ")
    P.settle(game)
    probe.stop()
    L.check(said:find(line, 1, true) ~= nil, "grunt %d's parting line (%s)", slot, line)
    L.check(probe.sfx and probe.teleport, "grunt %d warps out: sound %s, teleport_from %s", slot,
      tostring(probe.sfx), tostring(probe.teleport))
    L.check(seen and seen.classId == m.class, "grunt %d (%s): seen and a battle with %s (%s)", slot, post.map, m.class,
      seen and tostring(seen.classId) or "none")
    if seen then
      local names = {}
      for _, p in ipairs(seen.party) do names[#names + 1] = ("%s L%d"):format(p.species, p.level) end
      L.say("grunt %d's team: %s", slot, table.concat(names, ", "))
      L.check(#seen.party == gruntSize, "%d Pokemon with %d badges (%d)", gruntSize, nBadges, #seen.party)
      L.check(seen.party[1] and seen.party[1].level == gtop - 2, "at the party's top minus 2 (L%d)", gtop - 2)
    end
    L.check(h.rec.beaten[slot], "grunt %d beaten", slot)
    L.check(not P.npcAt(game.world, post.x, post.y), "grunt %d gone", slot)
    if slot == 1 then P.shot(game, "grunt1-beaten") end
  end
  L.check((save.player.money or 0) > money, "the grunts' money (+%d)", (save.player.money or 0) - money)
  enter("RADIO_TOWER_1F")
  L.check(not P.npcAt(game.world, posts[1].x, posts[1].y), "not back on re-entry")

  -- ------------------------------------------------ 4b: the tower's people
  -- The person whose home cell is (x, y), wherever they stand now.
  local function person(x, y)
    for _, npc in ipairs(game.world.npcs or {}) do
      if npc.def and npc.def.x == x and npc.def.y == y and not npc.def.cartDaily then return npc end
    end
  end
  local talkPerson
  local function talkTo(p, label)
    -- Each from the warp on their half (the upper floors are two halves).
    -- Nobody sees on the way (the executive sees once the grunts are
    -- beaten, and the walk to Ben crosses his line): the seeing is
    -- sections 4 and 5's.
    local world = game.world
    world.checkTrainerBattle = function() return false end
    local text3 = talkPerson(p, label)
    world.checkTrainerBattle = nil
    return text3
  end
  function talkPerson(p, label)
    game.world:warpToMapId(p.map, arrival(p.map, { p.x, p.y }))
    P.settle(game)
    local text4 = ""
    -- A walker (the Power Plant's (7,2) paces left and right) can step off
    -- while the driver walks up: tried again from where it is now.
    for _ = 1, 8 do
      local npc = person(p.x, p.y)
      if not npc then L.say("%s: nobody from (%d,%d) on %s", label, p.x, p.y, p.map); break end
      local x, y, world = npc.cellX, npc.cellY, game.world
      local beside = false
      for _, d in pairs(STEPS) do
        local nx, ny = x + d[1], y + d[2]
        if world.map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) and W.route(world, nx, ny) then beside = true end
      end
      if beside then
        text4 = P.joined(P.talkAt(game, x, y, label))
      else
        -- Behind a counter (the receptionists): from two cells away.
        local FACING = { up = "down", down = "up", left = "right", right = "left" }
        for dir, d in pairs(STEPS) do
          if text4 == "" then
            local fx, fy = x + 2 * d[1], y + 2 * d[2]
            if world.map:isWalkableCell(fx, fy) and W.route(world, fx, fy) then
              P.walkTo(game, fx, fy)
              game.world.player.facing = FACING[dir]
              W.step(game, FACING[dir], true)
              local since = game.world.lastText or false
              L.U.tap(game, "a")
              L.U.wait(10)
              text4 = P.joined(P.through(game, label, since))
            end
          end
        end
      end
      P.settle(game)
      if text4 ~= "" then break end
    end
    return text4
  end
  -- A phone call can ring on the way (Cap's tips): then talk once more.
  local function talkPast(p, label)
    local text8 = talkTo(p, label)
    if text8:find("Click!", 1, true) then
      L.say("%s: the phone rang on the way; talking again", label)
      text8 = talkTo(p, label)
    end
    return text8
  end
  local function first(t) return (t:gsub("[\n\v]", " "):sub(1, 14)) end
  local function flat(t) return (t:gsub("[\n\v]", " "):gsub(" / ", " "):gsub("%s+", " ")) end
  L.say("stand-in: warped from floor to floor to talk to the tower's people")
  L.say("stand-in: no trainer sees while the driver walks to the people")
  for i, p in ipairs(h.place.people) do
    local text5 = talkPast(p, ("person %d (%s)"):format(i, p.map))
    L.check(flat(text5):find(first(p.text), 1, true) ~= nil, "%s (%d,%d): the frightened line (%s)", p.map, p.x, p.y,
      text5:sub(1, 60))
  end
  L.check(not h.rec.done, "talking closed nothing of the heist's")

  -- The place's stolen Pokemon given back (PR 5): its regional form, at the
  -- party's top minus 5, perfect DVs and the hidden ability; and the
  -- executive's last word names the next place.
  local function rescued(place, _top)
    local r = place.rescue
    -- The party's top as the scene read it: after the battle (its EXP).
    local want = Heist.rescueLevel(save.party)
    local found
    local function look(list)
      for _, mon in ipairs(list or {}) do
        local d = type(mon) == "table" and mon.dvs or {}
        if mon.species == r.species and (mon.form or d.form) == r.form and d.attack == 15 and d.special == 15
            and d.abilitySlot == 3 and mon.level == want then found = mon end
      end
    end
    look(save.party)
    local okB, Boxes = pcall(require, "src.core.gen2.Boxes")
    if okB then for b = 1, Boxes.NUM_BOXES do look(Boxes.box(save, b)) end end
    if not found then
      -- What is there of the species, to say which part is off.
      local function show(list, where)
        for _, mon in ipairs(list or {}) do
          if type(mon) == "table" and mon.species == r.species then
            local d = mon.dvs or {}
            L.say("%s %s: form %s/%s L%s atk %s spc %s hp %s ability %s", where, mon.species, tostring(mon.form),
              tostring(d.form), tostring(mon.level), tostring(d.attack), tostring(d.special), tostring(d.hp), tostring(d.abilitySlot))
          end
        end
      end
      show(save.party, "party")
      if okB then for b = 1, Boxes.NUM_BOXES do show(Boxes.box(save, b), "box " .. b) end end
    end
    L.check(found ~= nil, "%s: %s (%s) rescued at L%d, perfect, hidden ability", place.map, r.species, r.form, want)
    local win = (data.gen2Text or {})[Heist.TEXT.execWin] or ""
    L.check(win:find("Next we hit", 1, true) ~= nil, "%s: the executive names the next place (%s)", place.map,
      win:gsub("[\n\v]", " "):sub(1, 60))
  end

  -- ------------------------------------------------ 5: the executive
  local bp = save.cartBattlePoints or 0
  local prize = Heist.prize(h.period, h.trainerId)
  local Items = module("runtime.Items", "engineId")
  local pid = Items.engineId(prize[1])
  local before = (save.inventory and save.inventory[pid]) or 0
  game.world:warpToMapId(ep.map, arrival(ep.map, { ep.x, ep.y - 1 }))
  P.settle(game)
  ed = npcDef(ep.x, ep.y)
  L.check(ed and ed.type == "OBJECTTYPE_GENERICTRAINER" and ed.sight == ep.sight,
    "the grunts beaten: the executive sees %d", ep.sight)
  P.shot(game, "executive")
  seen = nil
  local top = Heist.partyLevel(save.party)
  local eline = Heist.EXEC_LEAVES:gsub("[\n\v]", " ")
  local eprobe = warpProbe(game.world, "executive", eline)
  text = P.joined(intoSight(ep, "the executive"))
  P.settle(game)
  eprobe.stop()
  local eflat = text:gsub(" / ", " "):gsub("[\n\v]", " ")
  local at = eflat:find(eline, 1, true)
  local bpAt = eflat:find("5 BP", 1, true)
  L.check(at and bpAt and at > bpAt, "the executive's parting line after the prize (%s)", eline)
  L.check(eprobe.sfx and eprobe.teleport, "the executive warps out: sound %s, teleport_from %s",
    tostring(eprobe.sfx), tostring(eprobe.teleport))
  local found = eflat:find("stolen Pokemon", 1, true)
  L.check(at and found and found > at, "the stolen Pokemon found once the squad is gone")
  L.say("the executive: %s", text:sub(1, 240))
  L.check(seen and seen.classId == exec.class, "seen and a battle with %s (%s)", exec.class,
    seen and tostring(seen.classId) or "none")
  if seen then
    L.check(#seen.party == execSize, "%d Pokemon with %d badges (%d)", execSize, nBadges, #seen.party)
    L.check(seen.party[1] and seen.party[1].level == top, "at the party's top (L%d)", top)
  end
  L.check(h.rec.done, "driven out")
  local after = (save.inventory and save.inventory[pid]) or 0
  local pc = save.pcItems and save.pcItems[pid]
  L.check(after == before + prize[2] or pc, "the prize: %d %s", prize[2], prize[1])
  L.check((save.cartBattlePoints or 0) == bp + 5, "5 BP (%d)", (save.cartBattlePoints or 0) - bp)
  rescued(h.place, top)
  L.check(not P.npcAt(game.world, ep.x, ep.y), "the executive gone")
  L.check(song() ~= Heist.SONG, "the tower's own song back (%s)", tostring(song()))
  L.check(L.agendaText(Heist.agendaRows(save, game.world)[1]) == "Rockets: Driven out ★", "the AGENDA: driven out")
  L.check(DayIcons.info(save, data, game.world).rocket == nil, "no R on the map card")
  enter("RADIO_TOWER_1F")
  L.check(song() ~= Heist.SONG, "1F's own song too (%s)", tostring(song()))
  for _, p in ipairs(h.place.thanks) do
    local text6 = talkTo(p, "thanks on " .. p.map)
    L.check(flat(text6):find(first(p.text), 1, true) ~= nil, "%s (%d,%d) thanks you (%s)", p.map, p.x, p.y,
      text6:sub(1, 60))
  end
  local lucky = h.place.people[2]
  local text2 = talkTo(lucky, "the Lucky Number man, after")
  L.check(text2 ~= "" and flat(text2):find(first(lucky.text), 1, true) == nil,
    "the Lucky Number man back to his own script (%s)", text2:sub(1, 60))

  -- ------------------------------------------------ 5c: the other chains
  -- PR 3 on: every other place with posts, in its own period, walked the
  -- same way: the song, each grunt seen from his line and beaten, the
  -- people's lines, the executive, the song back and the thanks.
  local hof = DailyObjects.hofEntered
  DailyObjects.hofEntered = function() return true end
  L.say("stand-in: the Hall of Fame entered (Kanto's places drawn)")
  for _, place in ipairs(Heist.PLACES) do
    if place.posts and place.map ~= h.map then
      local hp
      for k = 1, 400 do
        DailyObjects.today = function() return day0 + 3 * k end
        save.gleamingHeist = nil
        hp = Heist.today(save, game.world)
        if hp and hp.map == place.map then break end
        hp = nil
      end
      L.check(hp, "%s: a period that draws it", place.map)
      if hp then
        posts = Heist.posts(place)
        local first1 = posts[1]
        game.world:warpToMapId(first1.map, arrival(first1.map, { first1.x, first1.y }))
        P.settle(game)
        L.say("stand-in: the clock moved to period %d, warped to %s", hp.period, first1.map)
        L.check(song() == Heist.SONG, "%s: Team Rocket's song (%s)", place.map, tostring(song()))
        P.shot(game, "chain-" .. place.map)
        for slot = 1, Heist.SQUAD - 1 do
          seen = nil
          intoSight(posts[slot], ("%s grunt %d"):format(place.name, slot))
          P.settle(game)
          L.check(seen and hp.rec.beaten[slot], "%s: grunt %d seen, fought and beaten", place.map, slot)
        end
        for i, pp in ipairs(place.people or {}) do
          -- A person with an hour window (the Game Corner's fat guy, day
          -- and night) is not there at the driver's morning: skipped.
          local here = true
          for _, o in ipairs(game.world.maps[pp.map].objects or {}) do
            if o.x == pp.x and o.y == pp.y and not o.cartDaily and not game.world:objectTimeVisible(o) then here = false end
          end
          if here then
            local text7 = talkPast(pp, ("%s person %d"):format(place.name, i))
            L.check(flat(text7):find(first(pp.text), 1, true) ~= nil, "%s (%d,%d): the frightened line (%s)", pp.map,
              pp.x, pp.y, text7:sub(1, 60))
          else
            L.say("%s person %d at (%d,%d): not there at this hour, skipped", place.name, i, pp.x, pp.y)
          end
        end
        local e = posts[Heist.SQUAD]
        game.world:warpToMapId(e.map, arrival(e.map, { e.x, e.y }))
        P.settle(game)
        seen = nil
        local etop = Heist.partyLevel(save.party)
        intoSight(e, place.name .. " executive")
        P.settle(game)
        L.check(seen and hp.rec.done, "%s: the executive seen, fought, driven out", place.map)
        rescued(place, etop)
        L.check(song() ~= Heist.SONG, "%s: its own song back (%s)", place.map, tostring(song()))
        for _, pp in ipairs(place.thanks or {}) do
          local text8 = talkTo(pp, place.name .. " thanks")
          L.check(flat(text8):find(first(pp.text), 1, true) ~= nil, "%s (%d,%d) thanks you (%s)", pp.map, pp.x, pp.y,
            text8:sub(1, 60))
        end
      end
    end
  end
  DailyObjects.hofEntered = hof
  posts = Heist.posts(h.place)
  save.gleamingHeist = nil
  DailyObjects.today = function() return day0 end
  local hb = Heist.today(save, game.world)
  hb.rec.done, hb.rec.beaten = true, { true, true, true, true }
  h = hb
  Battle.new = newBattle

  -- ------------------------------------------------ 6: the next period
  DailyObjects.today = function() return day0 + 3 end
  L.say("stand-in: the clock moved three days")
  local h2 = Heist.today(save, game.world)
  L.check(h2 and h2.period == h.period + 1 and not h2.rec.done, "the next period's heist")
  L.check(h2.map ~= h.map, "another place (%s, was %s)", h2.map, h.map)
  L.check(Heist.member(h2.period, h2.trainerId, Heist.SQUAD).name ~= exec.name, "another executive")
  local p2 = Heist.posts(h2.place)
  posts = p2
  if chained then
    -- Only counted here: the walk in ends in front of the first grunt.
    L.say("stand-in: no trainer sees while the driver walks to the next squad")
    game.world.checkTrainerBattle = function() return false end
    P.enter(game, h2.map, p2[1].x, p2[1].y + 1, "up", "the next squad")
  else
    game.world:warpToMapId(h2.map, arrival(h2.map, { p2[1].x, p2[1].y }))
  end
  P.settle(game)
  local n = 0
  for _, c in ipairs(p2) do if c.map == h2.map and P.npcAt(game.world, c.x, c.y) then n = n + 1 end end
  game.world.checkTrainerBattle = nil
  L.check(n == 4, "the squad in full (%d)", n)
  L.check(song() == Heist.SONG, "Team Rocket's song at %s (%s)", h2.map, tostring(song()))
  P.shot(game, "next")

  -- ------------------------------------------------ 7: EXTRAS
  Options.set(save, "extras", false)
  L.check(Heist.today(save, game.world) == nil, "EXTRAS Off: no heist")
  Options.set(save, "extras", true)
  DailyObjects.today = real

  L.pass((chained and "chain: " or "") .. "the heist: %s at %s, three grunts, the prize %s and 5 BP; the next period at %s", exec.name, h.map, prize[1], h2.map)
end
