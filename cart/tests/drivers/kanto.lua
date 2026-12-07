-- Stand-ins the Kanto drivers share (phase 13): the game as the Hall of
-- Fame leaves it, a party strong enough for Kanto, and its badges.  Every
-- stand-in is logged.
--
--   local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")

return function(L)
local K = {}

-- Polished's event flags (constants/event_flags.asm, counted from 0).
K.EV = {
  GOT_SS_TICKET_FROM_ELM = 42, BEAT_ELITE_FOUR = 73, DECO_SILVER_TROPHY = 601,
  BATTLE_TOWER_OPEN = 703, BATTLE_TOWER_CLOSED = 704, BEAT_CHAMPION_LANCE = 752,
  RIVAL_SPROUT_TOWER = 1677,
  OLIVINE_PORT_SPRITES_BEFORE_HALL_OF_FAME = 1807, OLIVINE_PORT_SPRITES_AFTER_HALL_OF_FAME = 1808,
  RESTORED_POWER_TO_KANTO = 318, ROUTE_5_6_POKEFAN_M_BLOCKS_UNDERGROUND_PATH = 2024,
  SAFFRON_TRAIN_STATION_POPULATION = 2025, GOLDENROD_TRAIN_STATION_GENTLEMAN = 1825, ROUTE_24_ROCKET = 2016,
}

K.JOHTO = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
K.KANTO = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }

function K.mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

-- A mon at `level` with `moves` (ids).
function K.mon(data, species, level, moves)
  local mon = Mon.new(data, species, level)
  mon.moves = {}
  for i, id in ipairs(moves or {}) do mon.moves[i] = K.mv(id, id == "EARTHQUAKE" and 10 or 15) end
  return mon
end

function K.heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- Johto badges are kept in save.player.badges, Kanto's in
-- save.player.kantoBadges (the engine's FieldMoves.BADGE_FLAG stores).
function K.badges(save, list)
  local store = list == K.KANTO and "kantoBadges" or "badges"
  for _, b in ipairs(list) do
    for _, k in ipairs(K.KANTO) do if k == b then store = "kantoBadges" end end
  end
  save.player[store] = save.player[store] or {}
  for _, b in ipairs(list) do save.player[store][b] = true end
end

function K.hasKanto(save, badge)
  return save.player.kantoBadges and save.player.kantoBadges[badge] and true or false
end

-- What HallOfFame.asm's script leaves set (the first induction), and
-- Lance's room's own flag.
function K.afterHallOfFame(game)
  local events = game.world.events
  for _, name in ipairs({ "BEAT_ELITE_FOUR", "BEAT_CHAMPION_LANCE", "DECO_SILVER_TROPHY", "RIVAL_SPROUT_TOWER",
    "OLIVINE_PORT_SPRITES_BEFORE_HALL_OF_FAME", "BATTLE_TOWER_OPEN" }) do
    events:set(K.EV[name], true)
  end
  events:set(K.EV.OLIVINE_PORT_SPRITES_AFTER_HALL_OF_FAME, false)
  events:set(K.EV.BATTLE_TOWER_CLOSED, false)
  K.badges(game.save, K.JOHTO)
  L.say("stand-in: the League beaten and the Hall of Fame's events (HallOfFame.asm), eight Johto badges")
end

-- What the Power Plant's manager sets when he takes the Machine Part
-- (PowerPlant.asm, .FoundMachinePart): the power is back in Kanto.
function K.restorePower(game)
  local events = game.world.events
  events:set(K.EV.SAFFRON_TRAIN_STATION_POPULATION, false)
  events:set(K.EV.ROUTE_5_6_POKEFAN_M_BLOCKS_UNDERGROUND_PATH, true)
  events:set(K.EV.ROUTE_24_ROCKET, true)
  events:set(K.EV.RESTORED_POWER_TO_KANTO, true)
  events:set(K.EV.GOLDENROD_TRAIN_STATION_GENTLEMAN, false)
  L.say("stand-in: the power restored to Kanto (PowerPlant.asm's .FoundMachinePart events)")
end

-- A party of L100 mons that wins Kanto's trainers on the driver's one move:
-- Earthquake first (the electric gyms), then Ice Beam, Surf, Psychic.
function K.party(game)
  local data = game.data
  game.save.party = {
    K.mon(data, "FERALIGATR", 100, { "EARTHQUAKE", "SURF", "ICE_BEAM", "CRUNCH" }),
    K.mon(data, "LAPRAS", 100, { "ICE_BEAM", "SURF", "THUNDERBOLT", "PSYCHIC_M" }),
    K.mon(data, "TYPHLOSION", 100, { "FLAMETHROWER", "EARTHQUAKE", "THUNDERPUNCH", "CUT" }),
  }
  L.say("stand-in: a Feraligatr, a Lapras and a Typhlosion (with Cut) L100")
end

-- Sabrina's gym (SaffronGym.asm): each pad is a warp to another pad of the
-- same map.  A breadth-first search over the pads: from where the player
-- stands, the pads it walks to without crossing another pad, and where
-- each one lands.  The answer is the list of pads to step on.
function K.padPath(game, W, goalX, goalY)
  local world = game.world
  local warps = world.map.def.warps
  local pads = {}
  for i, w in ipairs(warps) do
    if (w.map or w.destMap) == world.map.id or (w.map or w.destMap) == nil then pads[i] = w end
  end
  local function avoidBut(gx, gy)
    local avoid = {}
    for _, w in pairs(pads) do
      if not (w.x == gx and w.y == gy) then avoid[w.x .. "," .. w.y] = true end
    end
    return avoid
  end
  local p = world.player
  local sx, sy = p.cellX, p.cellY
  local function reach(x, y, gx, gy)
    p.cellX, p.cellY = x, y
    local route = W.route(world, gx, gy, avoidBut(gx, gy))
    return route ~= nil
  end
  local key = function(x, y) return x .. "," .. y end
  local from, queue, head = { [key(sx, sy)] = false }, { { sx, sy } }, 1
  local found
  while queue[head] do
    local cur = queue[head]; head = head + 1
    if reach(cur[1], cur[2], goalX, goalY) then found = cur break end
    for _, w in pairs(pads) do
      if reach(cur[1], cur[2], w.x, w.y) then
        local land = warps[w.warp or w.destWarp]
        if land and from[key(land.x, land.y)] == nil then
          from[key(land.x, land.y)] = { cur, w }
          queue[#queue + 1] = { land.x, land.y }
        end
      end
    end
  end
  p.cellX, p.cellY = sx, sy
  if not found then return nil end
  local steps, cur = {}, found
  while from[key(cur[1], cur[2])] do
    local back = from[key(cur[1], cur[2])]
    table.insert(steps, 1, back[2])
    cur = back[1]
  end
  return steps
end

-- Walks over the pads to (x, y), one pad at a time, the search made again
-- from where each pad lands (a trainer's battle on the way, or a pad that
-- lands elsewhere, does not lose the way).  True once (x, y) is reachable.
function K.overPads(game, W, P, x, y)
  local map = game.world.map.id
  for _ = 1, 16 do
    local steps = K.padPath(game, W, x, y)
    local _, px, py = W.where(game.world)
    if not steps then L.say("no way over the pads from (%d,%d) to (%d,%d)", px, py, x, y) return false end
    if #steps == 0 then return true end
    L.say("pad (%d,%d) from (%d,%d), %d to go", steps[1].x, steps[1].y, px, py, #steps)
    -- A trainer on the way may block the walk after the battle: plan again
    -- from where the player stands (over other pads, if need be).
    P.walkTo(game, steps[1].x, steps[1].y, true)
    P.settle(game)
    if game.world.map.id ~= map then return false end
  end
  return false
end

-- Cuts every cuttable tree (cuttree_event: SPRITEMOVEDATA_CUTTABLE_TREE)
-- of the current map the player can walk up to, with the party's Cut.
-- Returns how many fell.
-- Clears the field objects of one movement the player can reach (a tree
-- with Cut, a rock with Rock Smash), again while one more opens the way.
local function clearField(game, W, P, movement, what)
  local world = game.world
  local done = 0
  repeat
    local more = 0
    for _, npc in ipairs(world.npcs or {}) do
      local def = npc.def or npc.object or {}
      if def.polishedMovement == movement and not npc.hidden and P.npcAt(world, npc.cellX, npc.cellY) then
        local x, y = npc.cellX, npc.cellY
        local near = false
        for _, d in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
          local nx, ny = x + d[1], y + d[2]
          if world.map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) and W.route(world, nx, ny) then near = true end
        end
        if near then
          P.talkAt(game, x, y, ("the %s at (%d,%d)"):format(what, x, y))
          P.settle(game)
          if not P.npcAt(game.world, x, y) then more = more + 1 end
        end
      end
    end
    done = done + more
  until more == 0 or game.world ~= world
  if done > 0 then L.say("%s: %d on %s", what, done, world.map.id) end
  return done
end

function K.cutTrees(game, W, P)
  return clearField(game, W, P, "SPRITEMOVEDATA_CUTTABLE_TREE", "cut tree")
end

-- Rock Smash (Polished's Brick Break) needs the move or its TM in the bag.
function K.smashRocks(game, W, P)
  return clearField(game, W, P, "SPRITEMOVEDATA_SMASHABLE_ROCK", "smashed rock")
end

-- The Cycling Road downhill (Route 17: ENGINE_DOWNHILL, the bike rolls
-- down with no button held): rides to the map's bottom edge and on to
-- `to`.  When the cell below is shut (a wall, a biker), it steers along
-- the row to the nearest column that is open below.  The trainers who see
-- the player on the way are fought through P.settle.
function K.rideDown(game, W, P, to)
  local map = game.world.map.id
  local function open(world, x, y)
    return world.map:isWalkableCell(x, y) and not world:npcAt(x, y)
  end
  for _ = 1, 600 do
    local world = game.world
    if world.map.id ~= map then break end
    local _, x, y = W.where(world)
    local h = world.map.def.height * 2
    if y >= h - 1 or open(world, x, y + 1) then
      W.step(game, "down", true)
    else
      local w = world.map.def.width * 2
      local best
      for d = 1, w do
        for _, nx in ipairs({ x - d, x + d }) do
          if not best and nx >= 0 and nx < w and open(world, nx, y) and open(world, nx, y + 1) then
            local ok = true
            local step = nx < x and -1 or 1
            for cx = x + step, nx, step do
              if not open(world, cx, y) then ok = false end
            end
            if ok then best = nx end
          end
        end
        if best then break end
      end
      if not best then break end
      W.step(game, best < x and "left" or "right", true)
    end
    P.settle(game)
  end
  L.check(game.world.map.id == to, "down %s to %s (%s)", map, to, game.world.map.id)
end

-- Getting about over land and sea (phase 13, PR 7's Scary Cave and
-- Seafoam Islands, PR 9's Cerulean Cave): `goTo` a map by its warp, Surfing
-- to a cave's mouth; `climb` through the floors in `within` to `to`, with
-- `onArrive(map)` on each arrival; `talk` to the object at (x, y) from a
-- cell next to it.
-- Out of the map by an edge over land or sea: P.leave walks only, so the
-- edge's water cells are tried next (Surf across the connection).  With
-- `opts.sea`, by sea only, from the far end of the edge with `opts.last`
-- (the part of the next map the land side does not reach).
function K.leave(game, W, P, dir, to, opts)
  opts = opts or {}
  local function at(id) return game.world.map.id == id end
  local here = game.world.map.id
  local n0 = #P.standIns
  if not opts.sea and P.leave(game, dir, to) and at(to) then return true end
  while #P.standIns > n0 do table.remove(P.standIns) end -- tried by sea next
  local w, h = game.world.map.def.width * 2, game.world.map.def.height * 2
  local n = (dir == "left" or dir == "right") and h or w
  local first, last, step = 0, n - 1, 1
  if opts.last then first, last, step = n - 1, 0, -1 end
  for i = first, last, step do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    if P.seaRoute(game.world, x, y) and P.voyage(game, x, y) then
      W.through(game, dir, 3)
      P.settle(game)
      if at(to) then return true end
      if not at(here) then break end
    end
  end
  L.check(at(to), "out of %s to the %s into %s (%s)", here, dir, to, game.world.map.id)
  return at(to)
end

-- The Pokegear's radio on the Poke Flute channel (knob 78, with the EXPN
-- Card), then B: the flute keeps playing on the map.  The song after.
function K.flute(game, P)
  local Screens = require("src.ui.Screens")
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "radio")
  for _ = 1, 60 do
    if (gear.tuningKnob or 0) >= 78 then break end
    L.U.tap(game, "up"); L.U.wait(3)
  end
  L.U.wait(60)
  local view = gear.polishedView
  L.say("radio: card %s, knob %d, %s", tostring(gear:card().id), gear.tuningKnob or -1,
    tostring(view and view.radio and view.radio.name))
  P.shot(game, "flute-" .. game.world.map.id)
  L.gearClose(game, gear, 30)
  local Music = require("src.core.Music")
  return Music.current and Music.current()
end

function K.sea(game, W, P)
  local S = {}
  local function clear()
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
  end
  -- Into `to` by its warp over land and sea (Surf to a cave's mouth).
  function S.goTo(to)
    clear()
    local from = game.world.map.id
    for _, w in ipairs(P.warpsTo(game.world.map.def, to)) do
      -- Again while the wild battles on a long crossing (Scary Cave's
      -- Tentacool) use up a voyage's legs.
      for _ = 1, 6 do
        if game.world.map.id ~= from or not P.seaRoute(game.world, w.x, w.y) then break end
        P.voyage(game, w.x, w.y)
      end
    end
    P.settle(game)
    if game.world.map.id == to then
      W.at(game.world, to, nil, nil, "into " .. to)
      return true
    end
    return P.goTo(game, to)
  end
  -- P.climb over land and sea: a ladder the walk cannot reach may be
  -- across the water (the Seafoam Islands' lower floors).
  local function seaClimb(to, within, seen, from, ok)
    seen = seen or {}
    local world = game.world
    if world.map.id == to and (not ok or ok()) then return true end
    local here = world.map.id
    local _, ax, ay = W.where(world)
    seen[here .. ":" .. ax .. "," .. ay] = true
    -- The goal's warps first, then onward, the way back last.
    local order = {}
    for i, w in ipairs(world.map.def.warps or {}) do
      local dest = w.map or w.destMap
      order[#order + 1] = { w = w, rank = dest == to and 0 or dest == from and 2 or 1, i = i }
    end
    table.sort(order, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.i < b.i end)
    for _, o in ipairs(order) do
      local w = o.w
      local dest = w.map or w.destMap
      local key = here .. ":" .. w.x .. "," .. w.y
      if within[dest] and not seen[key] and not (w.x == ax and w.y == ay) then
        -- Seen once tried: a warp shut from one arrival may be open from
        -- another (B2F's ice).
        if P.reachable(game.world, w) then
          seen[key] = true
          P.takeWarp(game, w, dest)
        elseif P.seaRoute(game.world, w.x, w.y) then
          seen[key] = true
          for _ = 1, 6 do -- again after the battles and currents of a long crossing
            if game.world.map.id ~= here or not P.seaRoute(game.world, w.x, w.y) then break end
            P.voyage(game, w.x, w.y)
            P.settle(game)
          end
          -- On the warp's cell (a cave mouth): the step through it.
          local _, wx, wy = W.where(game.world)
          if game.world.map.id == here and wx == w.x and wy == w.y then P.takeWarp(game, w, dest) end
        end
        if game.world.map.id == dest then
          K.heal(game) -- the floors' trainers and wild mons, one after another
          if S.onArrive then S.onArrive(dest) end
          seen[dest .. ":" .. select(2, W.where(game.world)) .. "," .. select(3, W.where(game.world))] = true
          if seaClimb(to, within, seen, here, ok) then return true end
          local back
          for _, b in ipairs(game.world.map.def.warps or {}) do
            if (b.map or b.destMap) == here and (P.reachable(game.world, b) or P.seaRoute(game.world, b.x, b.y)) then back = back or b end
          end
          if back then
            if P.reachable(game.world, back) then P.takeWarp(game, back, here) else P.voyage(game, back.x, back.y); P.settle(game) end
          end
          if game.world.map.id ~= here then return false end
        end
      end
    end
    return false
  end
  -- Talks to the object at (x, y) from a cell next to it over land and sea.
  local SIDES = { { 0, 1, "up" }, { -1, 0, "right" }, { 1, 0, "left" }, { 0, -1, "down" } }
  function S.talk(x, y, label)
    for _, d in ipairs(SIDES) do
      local nx, ny = x + d[1], y + d[2]
      if P.seaRoute(game.world, nx, ny) and P.voyage(game, nx, ny) then
        game.world.player.facing = d[3]
        local since = game.world.lastText or false
        L.U.tap(game, "a")
        L.U.wait(10)
        local pages = P.through(game, label, since)
        -- The press can land while the last step of the surf still runs
        -- (phase 34: Articuno after a walk-back on Hard): once more.
        if type(pages) == "table" and #pages == 0 then
          L.say("%s: nothing on the first press, pressed again", label)
          L.U.wait(20)
          game.world.player.facing = d[3]
          since = game.world.lastText or false
          L.U.tap(game, "a")
          L.U.wait(10)
          pages = P.through(game, label, since)
        end
        return pages
      end
    end
    L.fail("%s: no cell next to (%d,%d) over land and sea on %s", label, x, y, game.world.map.id)
  end
  function S.climb(to, within, ok)
    return seaClimb(to, within, nil, nil, ok)
  end
  return S
end

-- Through a map of warps to its own cells (Fire Island, Navel Rock): a
-- breadth-first search over the warps on warp tiles that lead back into the
-- map, to a node where `goal(node)` answers a warp to take last or `true`
-- (the walk ends on that node).  `goal` may be a map id: a warp to it.
-- Again from where a wild battle left the walk, five times at most.
function K.maze(game, P, goal, label)
  local function once()
    local world = game.world
    local here, def, p = world.map.id, world.map.def, world.player
    local sx, sy = p.cellX, p.cellY
    local key = function(x, y) return x .. "," .. y end
    local test = goal
    if type(goal) == "string" then
      test = function(node)
        for _, w in ipairs(def.warps or {}) do
          local dest = w.map or w.destMap
          if dest == goal and not (w.x == node[1] and w.y == node[2])
              and world.map:isWarpTileCell(w.x, w.y) and P.reachable(world, w) then
            return w
          end
        end
      end
    end
    local prev, queue, head, found = { [key(sx, sy)] = false }, { { sx, sy } }, 1, nil
    while queue[head] and not found do
      local node = queue[head]; head = head + 1
      p.cellX, p.cellY = node[1], node[2]
      local last = test(node)
      if last then
        found = { node = node, last = last ~= true and last or nil }
        break
      end
      for _, w in ipairs(def.warps or {}) do
        local dest = w.map or w.destMap
        -- A hole's landing is a warp of no warp tile: one way only.
        if dest == here and not (w.x == node[1] and w.y == node[2])
            and world.map:isWarpTileCell(w.x, w.y) and P.reachable(world, w) then
          local a = def.warps[w.destWarp]
          if a and prev[key(a.x, a.y)] == nil then
            prev[key(a.x, a.y)] = { w = w, from = node }
            queue[#queue + 1] = { a.x, a.y }
          end
        end
      end
    end
    p.cellX, p.cellY = sx, sy
    if not found then return false end
    local path, step = {}, prev[key(found.node[1], found.node[2])]
    while step do
      table.insert(path, 1, step.w)
      step = prev[key(step.from[1], step.from[2])]
    end
    if found.last then path[#path + 1] = found.last end
    L.say("the maze of %s to %s: %d warps", here, label or tostring(goal), #path)
    for _, w in ipairs(path) do
      local dest = w.map or w.destMap
      P.takeWarp(game, w, dest)
      if game.world.map.id ~= dest then return false end
    end
    return found.last == nil or game.world.map.id == (found.last.map or found.last.destMap)
  end
  local here = game.world.map.id
  for _ = 1, 5 do
    if once() then return true end
    if game.world.map.id ~= here then break end
  end
  return false
end

return K
end
