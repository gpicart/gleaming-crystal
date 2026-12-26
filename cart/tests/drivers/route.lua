-- The walking helpers the story drivers share (violet.lua, azalea.lua):
-- walk to a cell, take a warp, leave by an edge, climb a tower's ladders,
-- talk to an object, read any script through with A and fight any battle
-- on the way.  A path the walk cannot find is crossed with a warp, logged
-- in P.standIns.
--
--   local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "violet")
local Mon = require("src.battle.gen2.Mon")
local Map = require("src.world.gen2.Map")
local Permissions = require("src.world.gen2.Permissions")
local NamingScreen = require("src.ui.gen2.NamingScreen")
local FieldMoves = require("src.world.gen2.FieldMoves")

return function(L, W, prefix)
local P = { prefix = prefix }
local log, standIns = {}, {}
-- Every page any `through` read, in order; mark() and since(m) take the
-- pages of one stretch of the run, whichever walk or talk read them.
local PAGES = {}
local function mark() return #PAGES end
local function since(m)
  local out = {}
  for i = m + 1, #PAGES do out[#out + 1] = PAGES[i] end
  return out
end
-- The name on the text box's tab when each page came up (false: none),
-- beside PAGES (ui/SpeakerTab.lua).
local SPEAKERS = {}
local speakerTab
local function speakerNow(game)
  if speakerTab == nil then
    speakerTab = false
    for key, mod in pairs(package.loaded) do
      if type(key) == "string" and key:find("ui%.SpeakerTab$") and type(mod) == "table" then speakerTab = mod end
    end
  end
  local top = game.stack:top()
  if not (speakerTab and type(top) == "table") then return false end
  local ok, name = pcall(speakerTab.current, top)
  return ok and name or false
end
function P.speakersSince(m)
  local out = {}
  for i = m + 1, #PAGES do out[#out + 1] = SPEAKERS[i] or false end
  return out
end
local battleText = {}

local function busy(world)
  return W.waiting(world) or (world.vm and world.vm:running()) or world:busy()
end

local function inBattle(game)
  local top = game.stack:top()
  -- A screen over a battle can carry `battle = true` (a flag, not the
  -- battle): only a table is one.
  return top and type(top.battle) == "table" and top or nil
end

local function shot(game, name) L.U.shot(game, L.out .. "/" .. P.prefix .. "-" .. name .. ".png") end

local fought = setmetatable({}, { __mode = "k" })

local function fight(game, label)
  local state = inBattle(game)
  local battle = state.battle
  if fought[battle] then
    for _ = 1, 3000 do
      if not inBattle(game) then break end
      L.U.tap(game, "a")
      L.U.wait(3)
    end
    return log[#log]
  end
  fought[battle] = true
  local where = game.world and game.world.map and {
    map = game.world.map.id, x = game.world.player.cellX, y = game.world.player.cellY,
    facing = game.world.player.facing } or nil
  -- Stand-in: the driver only ever picks the first move, so its PP is put
  -- back before each battle (the walk has no Pokemon Center stops).
  -- It also puts the strongest damaging move first that the foes are not
  -- immune to (a Normal move does nothing to the rival's Gastly, a Ground
  -- move nothing to a Levitate foe).
  local foes = battle.enemyParty or {}
  -- Chain mode: a rival (Silver, Cap, Laser) meets a party healed, as a
  -- player heals between the trainers of a floor; so does any trainer when
  -- the party is under half its HP (the last battle left it so, and a
  -- player would have gone to a Pokemon Center).  An assist, logged.
  local cls = battle.trainer and tostring(battle.trainer.classId or battle.trainer.class) or ""
  local hp, maxHp = 0, 0
  for _, mon in ipairs(game.save.party or {}) do
    if not (mon.egg or mon.isEgg) then hp, maxHp = hp + (mon.hp or 0), maxHp + (mon.maxHp or mon.hp or 0) end
  end
  if L.chain and (cls:find("RIVAL") or cls == "CAP" or cls == "LASER" or (battle.trainer and hp * 2 < maxHp)) then
    L.assist(game)
  end
  local function levitates(foe)
    local ok, A = pcall(require, "mods.gleaming_crystal.runtime.battle.Abilities")
    return ok and A.raw and A.raw(nil, foe) == "LEVITATE"
  end
  local function hitsAll(def)
    for _, foe in ipairs(foes) do
      local fdef = game.data.pokemon[foe.species]
      for _, t in ipairs(fdef and fdef.types or {}) do
        if (def.type == "NORMAL" or def.type == "FIGHTING") and t == "GHOST" then return false end
        if def.type == "GHOST" and t == "NORMAL" then return false end
        if def.type == "ELECTRIC" and t == "GROUND" then return false end
        if def.type == "GROUND" and t == "FLYING" then return false end
      end
      -- Polished's Levitate (Archer's Weezing, Gastly's line): Earthquake
      -- first would never land, and the battle is lost on it.
      if def.type == "GROUND" and levitates(foe) then return false end
    end
    return true
  end
  for _, mon in ipairs(game.save.party or {}) do
    local best, bestPower = nil, 0
    for i, mv in ipairs(mon.moves or {}) do
      if type(mv) == "table" then
        mv.pp = Mon.maxPpOf(mv, game.data)
        local def = game.data.moves[mv.id]
        local power = def and tonumber(def.power) or 0
        if def and power > bestPower and hitsAll(def) then best, bestPower = i, power end
      end
    end
    if best and best ~= 1 then mon.moves[1], mon.moves[best] = mon.moves[best], mon.moves[1] end
  end
  do
    local lead = (game.save.party or {})[1]
    local ids = {}
    for _, mv in ipairs(lead and lead.moves or {}) do ids[#ids + 1] = type(mv) == "table" and tostring(mv.id) or tostring(mv) end
    L.say("  lead %s L%s, moves %s", tostring(lead and lead.species), tostring(lead and lead.level), table.concat(ids,
      ","))
  end
  local emit = battle.emit
  battle.emit = function(self, ev, ...)
    if type(ev) == "table" and type(ev.text) == "string" then battleText[#battleText + 1] = ev.text end
    return emit(self, ev, ...)
  end
  local trainer = battle.trainer
  local enemy = battle.enemyParty or {}
  local names = {}
  for _, mon in ipairs(enemy) do names[#names + 1] = tostring(mon.species) .. " L" .. tostring(mon.level) end
  local entry = { label = label, trainer = trainer and (tostring(trainer.classId or trainer.class) .. " " .. tostring(trainer.name)),
    party = table.concat(names, ", ") }
  L.say("battle (%s): %s, %s", label, tostring(entry.trainer or "wild"), entry.party)
  if L.balance then L.balance.before(game, battle) end
  L.U.wait(60)
  shot(game, "battle-" .. label:gsub("%W", ""))
  -- gen1recomp v0.4.2: B no longer cuts a battle animation short, so a
  -- long battle (Leaf's six at L95-100) takes more taps than 4000.
  for i = 1, 10000 do
    if battle.over then break end
    -- A move with no PP left is refused: dismiss the line, then move the
    -- cursor down to the next move.
    if state.phase == "refuse-move" then
      L.U.tap(game, "a")
      for _ = 1, 60 do
        if state.phase ~= "refuse-move" then break end
        L.U.wait(2)
      end
      if state.phase == "moves" then L.U.tap(game, "down") end
    elseif state.phase == "submenu" then
      -- The party list after a faint: walk the cursor over the rows (up to
      -- the top, then down a row at a time) and press A on each until a
      -- Pokemon that can fight goes in.
      -- When the list says where its cursor is, it goes straight to the
      -- first Pokemon that can fight (a blind walk can cycle between CANCEL,
      -- which reopens the forced list on the fainted row, and that row).
      local top = game.stack:top()
      local target
      local forced = top and top.promptKey == "which"
      for i2, m in ipairs(forced and top.party or {}) do
        if not target and (m.hp or 0) > 0 and not m.isEgg and m ~= battle.player then target = i2 end
      end
      if forced and top.index and target and not top.itemResult then
        L.U.tap(game, top.index == target and "a" or top.index > target and "up" or "down")
      else
        local SEQ = { "up", "up", "up", "a", "a", "b", "down", "a", "a", "b",
          "down", "a", "a", "b", "down", "a", "a", "b" }
        state.cartDriverStep = (state.cartDriverStep or 0) % #SEQ + 1
        L.U.tap(game, SEQ[state.cartDriverStep])
      end
    else
      state.cartDriverStep = nil
      -- P.smartMoves: on the move list, the cursor goes to the move a
      -- player would pick against the foe in front (power, type matchup,
      -- STAB), instead of the first.  Chain mode always picks so.
      if (P.smartMoves or L.chain) and state.phase == "moves" and not state.cartPicked then
        local best = P.bestMove(game, battle)
        if best then state.moveIndex = best end
        state.cartPicked = true
      elseif state.phase ~= "moves" then
        state.cartPicked = nil
      end
      L.U.tap(game, (i % 12 == 0) and "b" or "a")
    end
    L.U.wait(state.phase == "menu" and 4 or 3)
    if i == 2000 then shot(game, "battle-slow-" .. label:gsub("%W", "")) end
  end
  if not battle.over then
    shot(game, "battle-stuck-" .. label:gsub("%W", ""))
    L.say("battle (%s) did not end: phase %s, top %s", label, tostring(state.phase),
      tostring(game.stack:top() and (game.stack:top().name or game.stack:top().kind)))
    L.say("  its last lines: %s", table.concat(battleText, " / ", math.max(1, #battleText - 11)))
  end
  entry.outcome = tostring(battle.outcome)
  -- Phase 36, PR 2: the battle can be over while a screen of its own is
  -- still on top of it.  In SHIFT style the foe's next Pokemon is offered
  -- before the end of the turn, and the end of the turn (a sandstorm) can
  -- then knock that Pokemon out and win the battle: the offer still plays,
  -- as on Polished's ROM (HandleBetweenTurnEffects replaces the fainted foe,
  -- EnemySwitch's OfferSwitch included, before HandleWeather).  A YES opens
  -- the party list with the cursor on the Pokemon already out, where A
  -- only says "is already out." (Navel's stall on Hard, seed 1).  So once
  -- the battle is over, its party list is left with B, which a player
  -- would press: the offer is declined and the battle closes.
  local closed = 0
  for _ = 1, 3000 do
    local top = game.stack:top()
    local list = top and top.screenId == "Gen2PartyMenu" and game.world and game.world.battleActive
    if not inBattle(game) and not list then break end
    if list and battle.over then
      closed = closed + 1
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(3)
  end
  if closed > 0 then L.say("battle (%s): its party list left with B after the end (%d presses)", label, closed) end
  L.say("battle (%s) ends: %s", label, entry.outcome)
  if entry.outcome == "lose" and not P.lossLogged then
    P.lossLogged = true
    local lines = {}
    for i = math.max(1, #battleText - 40), #battleText do lines[#lines + 1] = battleText[i] end
    L.say("  the lost battle's last lines: %s", (table.concat(lines, " / "):gsub("\n", " ")))
  end
  log[#log + 1] = entry
  if L.balance then L.balance.after(game, battle, entry) end
  -- Only a battle met on the walk itself: a named battle is the driver's
  -- own (a loss it means to have, a boss it fights again itself).
  if entry.outcome == "lose" and trainer and where and type(label) == "string"
      and (label:find("^on the way") or label:find("^arriving")) then
    P.walkBack(game, entry, where)
  end
  return entry
end

-- Phase 34, PR 3: a trainer battle lost on the way, on a Hard or Ultra run
-- (DRIVER_DIFFICULTY), does not end the walk at home: once the whiteout
-- has settled, the player is put back where the battle started, healed,
-- and the walk goes on (the trainer sees the player again).  An assist,
-- and a "first-try loss:" line for the report; each loss after the first
-- to the same trainer raises the party 10 levels, and the fourth is left to
-- fail as before.
-- Only for a battle met on the walk ("on the way", "arriving"), never a
-- battle the driver names (a loss it means to have, a boss it fights again
-- itself), and not inside P.boss; on Normal a loss on the way still fails
-- the driver.
local walkBacks = {}
function P.walkBack(game, entry, where)
  local difficulty = os.getenv("DRIVER_DIFFICULTY")
  if not difficulty or difficulty == "" or difficulty == "normal" then return end
  if P.inBoss then return end
  P.settle(game)
  -- A battle that can be lost (Cap's gate, a visitor's fight) leaves the
  -- player where it was fought: nothing to walk back from.
  if game.world.map.id == where.map then return end
  local key = tostring(entry.trainer)
  walkBacks[key] = (walkBacks[key] or 0) + 1
  local n = walkBacks[key]
  if n > 3 then return end
  if n == 1 then L.say("first-try loss: %s (on the way, %s)", key, where.map) end
  L.say("assist: back on %s (%d,%d) after the loss to %s (time %d), the party healed", where.map, where.x, where.y,
    key, n)
  if n >= 2 then P.raiseParty(game, 10) end
  -- From here on the driver picks the move against the foe in front.
  if not P.smartMoves then L.say("assist: the move against the foe in front from here on") end
  P.smartMoves = true
  L.assist(game)
  -- The trainer may see the player at once: that battle is fought inside
  -- this settle.
  game.world:warpToMapId(where.map, where.x, where.y, where.facing or "down")
  P.settle(game)
end

-- Every Pokemon of the party `by` levels up (to 100 at most), with its
-- level's moves: the assist of a retry's last try.
function P.raiseParty(game, by)
  local Mon2 = require("src.battle.gen2.Mon")
  local raised, names = {}, {}
  for _, mon in ipairs(game.save.party or {}) do
    if not (mon.egg or mon.isEgg) and (mon.level or 1) < 100 then
      local to = L.levelLimit(game, math.min(100, (mon.level or 1) + by))
      if to and to > (mon.level or 1) then
        local def = game.data.pokemon[mon.species]
        names[#names + 1] = ("%s L%d->L%d"):format(tostring(mon.species), mon.level or 1, to)
        mon.level = to
        mon.experience = Mon2.experienceForLevel(Mon2.growthFor(game.data, def and def.growthRate), to)
        Mon2.refreshStats(mon, game.data)
        raised[mon] = true
      end
    end
  end
  if #names > 0 then
    L.say("assist: the party raised: %s", table.concat(names, ", "))
    L.afterRaise(game, raised)
  end
end

-- The index of the strongest move of the player's mon against the foe in
-- front: power x the type matchup x STAB, among moves with PP left.
function P.bestMove(game, battle)
  local Damage = require("src.battle.gen2.Damage")
  local me, foe = battle.player, battle.enemy
  if not (me and foe) then return nil end
  local foeTypes = battle:battlerTypes(foe)
  local myTypes = battle:battlerTypes(me)
  local matchups = battle:matchupsAgainst(foe)
  -- The foe's ability that cancels a type (phase 34, PR 3: Hard's run lost
  -- to a Boarder's Lapras three times, Surf into its Water Absorb).
  local okA, A = pcall(require, "mods.gleaming_crystal.runtime.battle.Abilities")
  local foeAbility = okA and A.raw and A.raw(battle, foe) or nil
  local nullified = okA and A.TYPE_NULLIFY and A.TYPE_NULLIFY[foeAbility]
  if foeAbility == "LEVITATE" then nullified = "GROUND" end
  local best, bestScore
  for i, mv in ipairs(me.moves or {}) do
    local def = type(mv) == "table" and game.data.moves[mv.id]
    local power = def and tonumber(def.power) or 0
    if def and power > 1 and (mv.pp or 1) > 0 then
      local score = power * Damage.typeMultiplier(def.type, foeTypes, matchups)
      if nullified and def.type == nullified then score = 0 end
      for _, t in ipairs(myTypes) do if t == def.type then score = score * 1.5 end end
      if not bestScore or score > bestScore then best, bestScore = i, score end
    end
  end
  return best
end

local function through(game, label, since2)
  local last = game.world.lastText
  if since2 ~= nil or last == nil then last = since2 end
  local pages, idle, stuck = {}, 0, 0
  for _ = 1, 30000 do
    local world = game.world
    -- The credits end on the title screen: no world any more.  `P.stop` lets
    -- a driver take over (a screen pushed over the world).
    if not world or (P.stop and P.stop()) then break end
    if world.lastText ~= last and world.lastText ~= nil then
      last = world.lastText
      pages[#pages + 1] = last
      PAGES[#PAGES + 1] = last
      SPEAKERS[#PAGES] = speakerNow(game)
    end
    local top = game.stack:top()
    local key = P.input and P.input(top)
    if not key and top and getmetatable(top) == NamingScreen then
      -- A nickname asked on the way (an egg hatching): the name as it is.
      idle = 0
      L.U.tap(game, "start"); L.U.wait(4); L.U.tap(game, "a"); L.U.wait(6)
    elseif key then
      idle = 0
      L.U.tap(game, key)
      L.U.wait(6)
    elseif top and top.screenId == "Gen2EggHatchAnim" then
      -- An egg hatching: its card (ui/HatchView.lua) waits for A.
      idle = 0
      L.U.tap(game, "a"); L.U.wait(6)
    elseif inBattle(game) then
      fight(game, label)
      idle = 0
    elseif W.waiting(world) then
      idle = 0
      L.U.tap(game, "a")
      L.U.wait(6)
    elseif busy(world) or (world.player and world.player.moving) then
      idle, stuck = 0, stuck + 1
      if stuck % 90 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
    else
      idle = idle + 1
      if idle >= 40 then break end
      L.U.wait(1)
    end
  end
  for i, p in ipairs(pages) do L.say("%s page %d: %s", label, i, (p:gsub("\n", " / "))) end
  return pages
end

local function joined(pages) return table.concat(pages or {}, " / ") end

-- The map's warp cells but (x, y), so a walk does not fall into a door or
-- a cave on the way.
local function warpCells(world, x, y)
  local avoid = {}
  for _, w in ipairs(world.map.def.warps or {}) do
    -- A warp whose cell is no warp tile (floor, ice) is where a hole above
    -- lands the player (the Ice Path's B2F, Blackthorn Gym's 1F): it warps
    -- nobody (checkWarpOnArrive), so it is walked over like the floor.
    local coll = world.map:cellCollision(w.x, w.y)
    if not (w.x == x and w.y == y) and Permissions.isWarpCollision(coll) then avoid[w.x .. "," .. w.y] = true end
  end
  return avoid
end

-- Walks to (x, y), reading through any script on the way.  Returns false if
-- the map changed (a warp under the path, or a script that moved the
-- player).  With no path, a stand-in warp to the cell (logged); with
-- `noStandIn`, nil instead, so the caller plans again (a trainer who
-- walked up to the player now stands in the way).
local STEP = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }

-- A path to (x,y); with none, it gives a wanderer in the way (Viridian's
-- coffee man, in the one-cell gap to the west) a while to move on.
local function patientRoute(world, x, y, avoid)
  for _ = 1, 8 do
    local path = W.route(world, x, y, avoid)
    if path then return path end
    L.U.wait(90)
    W.settle(world)
  end
  return nil
end

local function walkTo(game, x, y, noStandIn)
  local start = game.world.map.id
  for _ = 1, 30 do
    local world = game.world
    local map, px, py = W.where(world)
    -- A script on the way took the player elsewhere (Route 34's Lyra walks
    -- them into the Day Care): the cell is not on this map any more.
    if map ~= start then return false end
    if px == x and py == y then return true end
    local path = W.route(world, x, y, warpCells(world, x, y))
    -- Surfing (phase 32: the walk arrived by sea): over the water to it.
    if not path and L.chain and FieldMoves.isSurfing(world.playerState) and P.seaRoute(world, x, y) then
      return P.voyage(game, x, y, P.atSea, true)
    end
    if not path and noStandIn then return nil end
    path = path or patientRoute(world, x, y, warpCells(world, x, y))
    if not path then
      standIns[#standIns + 1] = ("%s (%d,%d) to (%d,%d)"):format(map, px, py, x, y)
      L.say("stand-in: no path on %s from (%d,%d) to (%d,%d), warped", map, px, py, x, y)
      world:warpToMapId(map, x, y, world.player.facing or "down")
      L.U.wait(30)
      W.settle(game.world)
      return true
    end
    for _, dir in ipairs(path) do
      local since3 = game.world.lastText or false
      local _, bx, by = W.where(game.world)
      W.step(game, dir, true)
      if busy(game.world) or inBattle(game) then through(game, "on the way on " .. map, since3) break end
      if game.world.map.id ~= map then return false end
      -- A warp to the same map (the Cliff Cave's ladders): the player jumped.
      -- A ledge's hop (two cells) or a slide over ice goes on in the step's
      -- direction, and is a step.
      local _, ax, ay = W.where(game.world)
      local v = STEP[dir]
      local n = math.abs(ax - bx) + math.abs(ay - by)
      local straight = ax - bx == v[1] * n and ay - by == v[2] * n
      -- Sideways stairs (SideStairs): two cells across and one up or down.
      local stairs = math.abs(ax - bx) == 2 and math.abs(ay - by) == 1
      if n > 1 and not stairs and not (straight and (n == 2 or W.onIce(game.world.map, bx + v[1], by + v[2])))
          and not W.onSpin(game.world.map, bx + v[1], by + v[2]) then
        return false
      end
    end
  end
  return true
end

local function settle(game, since4)
  L.U.wait(20)
  return through(game, "arriving on " .. tostring(game.world.map.id), since4)
end

-- Leaves by the `dir` edge for the connected map `to`.
-- `soft` (P.journey): a way out that does not lead to `to` is not a
-- failure; the journey bans the hop and plans again.
local function leave(game, dir, to, soft)
  local world = game.world
  local map = world.map.id
  local w, h = world.map.def.width * 2, world.map.def.height * 2
  -- The edge cells the player can walk to, nearest first.  The connected
  -- map may be shut on the other side of a cell (Route 9's east edge meets
  -- Route 10's cliff on some rows): the next one is tried.
  local cells = {}
  for i = 0, (dir == "left" or dir == "right") and h - 1 or w - 1 do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    if world.map:isWalkableCell(x, y) then
      local route = W.route(world, x, y, warpCells(world, -1, -1))
      if route then cells[#cells + 1] = { x, y, #route, i } end
    end
  end
  -- The first nearest cell in edge order, as before (a stable sort).
  table.sort(cells, function(a, b) return a[3] < b[3] or (a[3] == b[3] and a[4] < b[4]) end)
  if #cells == 0 then
    standIns[#standIns + 1] = ("%s to %s by the %s edge"):format(map, to, dir)
    L.say("stand-in: no way out of %s to the %s; warping to %s", map, dir, to)
    return false
  end
  -- Twice: a script on the way (an egg hatching, a call) can stop the
  -- step at the edge.
  for _ = 1, 2 do
    local last
    for i = 1, math.min(#cells, 8) do
      local c = cells[i]
      -- Cells next to one already refused are refused too: skip a run.
      if not (last and math.abs(c[1] - last[1]) + math.abs(c[2] - last[2]) <= 1) then
        walkTo(game, c[1], c[2])
        if game.world.map.id == map then W.through(game, dir, 3) end
        if game.world.map.id ~= map then break end
        last = c
      end
    end
    settle(game)
    if game.world.map.id ~= map then break end
  end
  if soft then return game.world.map.id == to end
  W.at(game.world, to, nil, nil, "out of " .. map .. " to the " .. dir)
  return true
end

local function warpsTo(def, to)
  local out = {}
  for _, w in ipairs(def.warps or {}) do
    if (w.map or w.destMap) == to then out[#out + 1] = w end
  end
  return out
end

-- Takes a warp of the current map to `to`: walks onto it (a ladder, a cave
-- mouth) or next to it and into it (a door).  True once on `to`.
local DIRS = { { 0, 1, "up" }, { 0, -1, "down" }, { 1, 0, "left" }, { -1, 0, "right" } }
local ONTO = { "down", "left", "right", "up" }
local BACK = { down = "up", up = "down", left = "right", right = "left" }
local function takeWarp(game, w, to)
  local world = game.world
  local map = world.map.id
  local since5 = world.lastText or false
  local _, sx, sy = W.where(world)
  L.say("warp of %s at (%d,%d) to %s, from (%d,%d)", map, w.x, w.y, to, sx, sy)
  if W.route(world, w.x, w.y, warpCells(world, w.x, w.y)) then
    walkTo(game, w.x, w.y)
    -- A mat or a ladder: the step off the map's side of it.  A wild battle
    -- on a step ends the round with the player still on the mat, so the
    -- steps are tried again (twice more at most).
    for _ = 1, 3 do
      for _, dir in ipairs(ONTO) do
        if game.world.map.id ~= map then break end
        local _, x0, y0 = W.where(game.world)
        if x0 ~= w.x or y0 ~= w.y then break end
        W.step(game, dir, true)
        -- A wild battle can start while the player stands on the mat (the
        -- step onto it rolled one): fight it before the next press.
        if game.world.battleActive then settle(game) end
        local m, x1, y1 = W.where(game.world)
        if m ~= map or math.abs(x1 - x0) + math.abs(y1 - y0) > 1 then break end
        if x1 ~= x0 or y1 ~= y0 then W.step(game, BACK[dir], true) end
      end
      local _, xe, ye = W.where(game.world)
      if game.world.map.id ~= map or xe ~= w.x or ye ~= w.y then break end
    end
  else
    for _, d in ipairs(DIRS) do
      local nx, ny = w.x + d[1], w.y + d[2]
      if world.map:isWalkableCell(nx, ny) and W.route(world, nx, ny) then
        walkTo(game, nx, ny)
        W.through(game, d[3], 2)
        break
      end
    end
  end
  local pages = settle(game, since5)
  local m, x, y = W.where(game.world)
  L.say("  now on %s (%d,%d)", m, x, y)
  return game.world.map.id == to, pages
end

local function reachable(world, w)
  if W.route(world, w.x, w.y, warpCells(world, w.x, w.y)) then return true end
  for _, d in ipairs(DIRS) do
    local nx, ny = w.x + d[1], w.y + d[2]
    if world.map:isWalkableCell(nx, ny) and W.route(world, nx, ny, warpCells(world, -1, -1)) then return true end
  end
  return false
end

-- Finds the way to `to` through the warps of the maps in `within` (a
-- tower's floors): a depth-first walk over the ladders, back down a ladder
-- when a floor's part leads nowhere.  True once on `to`.
local function climb(game, to, within, seen)
  seen = seen or {}
  local world = game.world
  if world.map.id == to then return true end
  local here = world.map.id
  local _, ax, ay = W.where(world)
  seen[here .. ":" .. ax .. "," .. ay] = true
  for _, w in ipairs(world.map.def.warps or {}) do
    local dest = w.map or w.destMap
    local key = here .. ":" .. w.x .. "," .. w.y
    if within[dest] and not seen[key] and not (w.x == ax and w.y == ay) and reachable(game.world, w) then
      seen[key] = true
      takeWarp(game, w, dest)
      if game.world.map.id == dest then
        -- A driver's hook on each floor (a heal after the floor's trainers).
        if P.onArrive then P.onArrive(game, dest) end
        if climb(game, to, within, seen) then return true end
        -- Back the way it came: the ladder it stands next to or on.
        local back
        for _, b in ipairs(game.world.map.def.warps or {}) do
          if (b.map or b.destMap) == here and reachable(game.world, b) then back = back or b end
        end
        if back then takeWarp(game, back, here) end
      end
      -- A battle lost on the way ends in the last Center.
      if game.world.map.id ~= here then return false end
    end
  end
  return false
end

local function goTo(game, to)
  local from = game.world.map.id
  -- No warp of this map leads there, an edge does (Route 43's north edge is
  -- the Lake of Rage): the journey's walk (phase 32, chain mode).
  if L.chain and #warpsTo(game.world.map.def, to) == 0 and P.journey then
    P.journey(game, to)
    W.at(game.world, to, nil, nil, "into " .. to)
    return true
  end
  for _, w in ipairs(warpsTo(game.world.map.def, to)) do
    if takeWarp(game, w, to) then return true end
    if game.world.map.id ~= from then break end
  end
  -- Behind a tree or a rock, or across the water (phase 32, chain mode
  -- only: stand-in mode keeps its warp, and its time).
  if L.chain and game.world.map.id == from and P.clearField(game) > 0 then
    for _, w in ipairs(warpsTo(game.world.map.def, to)) do
      if game.world.map.id ~= from or not reachable(game.world, w) then break end
      takeWarp(game, w, to)
    end
  end
  if L.chain and game.world.map.id == from and P.canSurf(game) then P.seaHop(game, { to = to, warp = true }) end

  if game.world.map.id ~= to then
    standIns[#standIns + 1] = ("%s to %s"):format(from, to)
    L.say("stand-in: no warp of %s reached %s; warping", from, to)
    local w = (warpsTo(game.world.map.def, to))[1]
    local target = w and w.warp or 1
    local def = game.data.gen2Maps and game.data.gen2Maps[to]
    local land = def and def.warps and def.warps[target]
    game.world:warpToMapId(to, land and land.x or 1, land and land.y or 1, "down")
    L.U.wait(30)
    settle(game)
  end
  W.at(game.world, to, nil, nil, "into " .. to)
  return true
end

-- Talks to the object at (x, y): stands below it (or beside it) and
-- presses A facing it.
local function talkAt(game, x, y, label)
  local world = game.world
  for _, d in ipairs(DIRS) do
    local nx, ny = x + d[1], y + d[2]
    if world.map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) and W.route(world, nx, ny) then
      walkTo(game, nx, ny)
      local face = d[3]
      game.world.player.facing = face
      W.step(game, face, true)
      -- The last step can roll a wild battle, which starts a few frames
      -- later: fight it, then face the person again.
      L.U.wait(4)
      if game.world.battleActive then
        settle(game)
        game.world.player.facing = face
        W.step(game, face, true)
      end
      -- The pages from here on, even one already up before `through` looks.
      local since6 = game.world.lastText or false
      L.U.tap(game, "a")
      L.U.wait(10)
      return through(game, label, since6)
    end
  end
  L.fail("%s: no cell next to (%d,%d) on %s", label, x, y, world.map.id)
end

-- The Pokemon Center nurse (pc_nurse_event 5, 1): across the counter,
-- from (5,3) facing up.  Heals the party and sets the spawn.
-- The nurse across the counter from (x, y): (5, 3) in the common Centers.
local function nurse(game, x, y)
  walkTo(game, x or 5, y or 3)
  game.world.player.facing = "up"
  W.step(game, "up", true)
  local since7 = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  local pages = through(game, "the nurse", since7)
  L.U.wait(30)
  return pages
end

-- The person at (x, y) across a counter on her west: from (x - 2, y)
-- facing right (the estate agent behind her desk, HouseAgentDesk.lua).
local function across(game, x, y, label)
  walkTo(game, x - 2, y)
  game.world.player.facing = "right"
  W.step(game, "right", true)
  local before = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  return through(game, label, before)
end

-- Talks to the object at (x, y) facing `face`: from the cell on the other
-- side of it.  False when that cell cannot be reached.
local OFFSET = { up = { 0, 1 }, down = { 0, -1 }, left = { 1, 0 }, right = { -1, 0 } }
local function talkFacing(game, x, y, face, label)
  local o = OFFSET[face]
  local nx, ny = x + o[1], y + o[2]
  local world = game.world
  if not (world.map:isWalkableCell(nx, ny) and W.route(world, nx, ny)) then return false end
  -- Somebody who came to battle on the way may stand on the cell now: the
  -- caller tries another side.
  if walkTo(game, nx, ny, true) == nil then return false end
  game.world.player.facing = face
  W.step(game, face, true)
  local since8 = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  return through(game, label, since8)
end

local function npcAt(world, x, y)
  for _, npc in ipairs(world.npcs or {}) do
    if npc.cellX == x and npc.cellY == y and not npc.hidden then return npc end
  end
end

-- The sea: a route over water and land cells (the player surfs from one to
-- the other), with no warp under it but the goal (cianwood.lua's, shared).
local CURRENTS = { [0x38] = "right", [0x39] = "left", [0x3a] = "up", [0x3b] = "down" }
local function seaRoute(world, x, y, waterOnly)
  local map = world.map
  local w, h = map.def.width * 2, map.def.height * 2
  local avoid = warpCells(world, x, y)
  local p = world.player
  local start, goal = p.cellY * w + p.cellX, y * w + x
  local from, queue, head = { [start] = false }, { start }, 1
  local dirs = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }
  while queue[head] do
    local cur = queue[head]; head = head + 1
    if cur == goal then break end
    local cx, cy = cur % w, math.floor(cur / w)
    -- On a current (COLL_CURRENT_*) the sea carries the player one way.
    local forced = CURRENTS[world:cellCollisionAcross(map, cx, cy) or 0]
    for _, d in ipairs(dirs) do
      local nx, ny = cx + d[1], cy + d[2]
      if forced and d[3] ~= forced then nx = -1 end
      local key = ny * w + nx
      local coll = nx >= 0 and ny >= 0 and nx < w and ny < h and world:cellCollisionAcross(map, nx, ny)
      if nx >= 0 and ny >= 0 and nx < w and ny < h and from[key] == nil and not avoid[nx .. "," .. ny]
          and (map:isWaterCell(nx, ny) or (not waterOnly or key == goal) and map:isWalkableCell(nx, ny))
          and not world:npcAt(nx, ny)
          -- A whirlpool is crossed with Whirlpool, not swum into.
          and coll ~= 0x24 and coll ~= 0x2c
          and not (map.stepPermitted and not map:stepPermitted(cx, cy, d[3])) then
        from[key] = { cur, d[3] }
        queue[#queue + 1] = key
      elseif not forced and not waterOnly then
        -- A ledge (.TryJump), as W.route: standing on it, facing a way it
        -- hops, the step is a jump of two cells (Route 47's, phase 32).
        local hops = Permissions.ledgeFacings(map:cellCollision(cx, cy))
        local jx, jy = cx + 2 * d[1], cy + 2 * d[2]
        local jkey = jy * w + jx
        if hops and hops[d[3]] and jx >= 0 and jy >= 0 and jx < w and jy < h and from[jkey] == nil
            and map:isWalkableCell(jx, jy) and not world:npcAt(jx, jy) and not avoid[jx .. "," .. jy] then
          from[jkey] = { cur, d[3] }
          queue[#queue + 1] = jkey
        end
      end
    end
  end
  if from[goal] == nil then return nil end
  local path, cur = {}, goal
  while from[cur] do
    table.insert(path, 1, from[cur][2])
    cur = from[cur][1]
  end
  return path
end

-- Over the sea to (x, y), reading through any battle on the way (`after`
-- runs after each one).  False if the map changed.
local function swimTo(game, x, y, after, waterOnly)
  local map = game.world.map.id
  for _ = 1, 30 do
    local _, px, py = W.where(game.world)
    if game.world.map.id ~= map then return false end
    if px == x and py == y then return true end
    local path = seaRoute(game.world, x, y, waterOnly)
    if not path then L.fail("no way over the sea of %s from (%d,%d) to (%d,%d)", map, px, py, x, y) end
    for _, dir in ipairs(path) do
      local since9 = game.world.lastText or false
      W.step(game, dir, true)
      if busy(game.world) or inBattle(game) then
        through(game, "at sea on " .. map, since9)
        if after then after(game) end
        break
      end
      if game.world.map.id ~= map then return false end
    end
  end
  return true
end

-- Over land and sea to (x, y): a step from the shore into the water that
-- is refused is taken with Surf (A facing the water, YES to the question,
-- if Polished asks it).  False if the map changed.
local function voyage(game, x, y, after, soft)
  local map = game.world.map.id
  for _ = 1, 40 do
    local world = game.world
    local _, px, py = W.where(world)
    if world.map.id ~= map then return false end
    if px == x and py == y then return true end
    local path = seaRoute(world, x, y)
    if not path and soft then return false end
    if not path then L.fail("no way over land and sea of %s from (%d,%d) to (%d,%d)", map, px, py, x, y) end
    for _, dir in ipairs(path) do
      local since10 = game.world.lastText or false
      local _, bx, by = W.where(game.world)
      local moved = W.step(game, dir, true)
      local _, ax, ay = W.where(game.world)
      local d = Map.DELTA[dir]
      -- Carried off the path (a current): the route again from here.
      local carried = moved and (ax ~= bx + d[1] or ay ~= by + d[2])
      if busy(game.world) or inBattle(game) then
        through(game, "on the way on " .. map, since10)
        if after then after(game) end
        break
      end
      if game.world.map.id ~= map then return false end
      if carried then break end
      if not moved then
        local _, cx, cy = W.where(game.world)
        if game.world.playerState ~= "surf" and game.world.map:isWaterCell(cx + d[1], cy + d[2]) then
          L.say("surfing from (%d,%d), facing %s", cx, cy, dir)
          local prev = P.input
          P.input = function() if game.world.choicebox then return "a" end end
          game.world.player.facing = dir
          L.U.tap(game, "a"); L.U.wait(4)
          through(game, "Surf", game.world.lastText or false)
          W.settle(game.world)
          P.input = prev
        end
        break
      end
    end
  end
  local _, px, py = W.where(game.world)
  return px == x and py == y
end

-- Out of the map by its `dir` edge over land and sea (Surf from the
-- shore): the nearest edge cell a sea route reaches, then a step across.
local function sail(game, dir, to, after, soft)
  local world = game.world
  local map = world.map.id
  local w, h = world.map.def.width * 2, world.map.def.height * 2
  local cells = {}
  for i = 0, (dir == "left" or dir == "right") and h - 1 or w - 1 do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    local path = seaRoute(world, x, y)
    -- An edge cell on the water first: a step from the shore across the
    -- edge onto the next map's sea is refused (no Surf across a border).
    if path then cells[#cells + 1] = { x, y, #path, world.map:isWaterCell(x, y) and 0 or 1 } end
  end
  table.sort(cells, function(a, b)
    if a[4] ~= b[4] then return a[4] < b[4] end
    return a[3] < b[3]
  end)
  if #cells == 0 and soft then return false end
  if #cells == 0 then L.fail("no way over land and sea out of %s to the %s", map, dir) end
  -- The connected map can be shut across the edge (Route 21's east edge
  -- meets the Uraga Channel's wall in places): the next cell is tried.
  for i = 1, math.min(#cells, 12) do
    local c = cells[i]
    voyage(game, c[1], c[2], after, soft)
    if game.world.map.id == map then W.step(game, dir, true) end
    settle(game)
    if game.world.map.id ~= map then break end
  end
  if soft then return game.world.map.id == to end
  W.at(game.world, to, nil, nil, "out of " .. map .. " to the " .. dir)
  return true
end

-- Up a waterfall (Script_UsedWaterfall): surfing below it, facing up, A and
-- YES to "Want to use Waterfall?".  The pages.
local function waterfall(game, label)
  local prev = P.input
  P.input = function() if game.world.choicebox then return "a" end end
  game.world.player.facing = "up"
  local since11 = game.world.lastText or false
  L.U.tap(game, "a"); L.U.wait(10)
  local pages = through(game, label, since11)
  W.settle(game.world)
  P.input = prev
  return pages
end

-- A Strength puzzle for one boulder: the player's steps and pushes that
-- bring the boulder at (bx, by) to (gx, gy) (a hole, say), breadth first
-- over (player, boulder).  A push moves the boulder and leaves the player
-- where they stood (World:tryPushBoulder).  `avoid` is a set of "x,y" cells
-- the player keeps off (the holes, the warps).  A list of { kind, dir }.
local DELTA4 = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }
local function boulderPlan(world, bx, by, gx, gy, avoid)
  local map = world.map
  local w, h = map.def.width * 2, map.def.height * 2
  local boulder = world:npcAt(bx, by)
  local function free(x, y)
    if x < 0 or y < 0 or x >= w or y >= h then return false end
    local npc = world:npcAt(x, y)
    return not (npc and npc ~= boulder)
  end
  local p = world.player
  local function key(px, py, qx, qy) return ((py * w + px) * h + qy) * w + qx end
  local start = key(p.cellX, p.cellY, bx, by)
  local from = { [start] = false }
  local queue, head = { { p.cellX, p.cellY, bx, by } }, 1
  local goal
  while queue[head] do
    local st = queue[head]; head = head + 1
    local px, py, qx, qy = st[1], st[2], st[3], st[4]
    if qx == gx and qy == gy then goal = st break end
    for _, d in ipairs(DELTA4) do
      local nx, ny = px + d[1], py + d[2]
      local nk, ns, kind
      if nx == qx and ny == qy then
        local tx, ty = qx + d[1], qy + d[2]
        if free(tx, ty) and map:objectStepPermitted(qx, qy, d[3])
            and (tx == gx and ty == gy or map:isWalkableCell(tx, ty) and not (avoid and avoid[tx .. "," .. ty])) then
          ns = { px, py, tx, ty }; kind = "push"
        end
      elseif free(nx, ny) and map:isWalkableCell(nx, ny) and not (avoid and avoid[nx .. "," .. ny])
          and not (map.stepPermitted and not map:stepPermitted(px, py, d[3])) then
        ns = { nx, ny, qx, qy }; kind = "step"
      end
      if ns then
        nk = key(ns[1], ns[2], ns[3], ns[4])
        if from[nk] == nil then
          from[nk] = { key(px, py, qx, qy), kind, d[3], st }
          queue[#queue + 1] = ns
        end
      end
    end
  end
  if not goal then return nil end
  local plan, cur = {}, key(goal[1], goal[2], goal[3], goal[4])
  while from[cur] do
    table.insert(plan, 1, { from[cur][2], from[cur][3] })
    cur = from[cur][1]
  end
  return plan
end

-- Carries a boulderPlan out: the first push asks for Strength (YES).  A
-- battle or a text on the way (a wild mon, the boulder's fall) ends the
-- plan's run; it is planned again from where things stand, until the
-- boulder is at (gx, gy) or gone (fallen through a hole).  Returns the
-- number of moves made and the pages read.
local function pushBoulder(game, bx, by, gx, gy, avoid, label)
  local boulder = game.world:npcAt(bx, by)
  local moves, pages = 0, {}
  -- The last boulder's "The boulder fell through." would hide this one's.
  game.world.lastText = nil
  local function done()
    return not boulder or boulder.hidden or (boulder.cellX == gx and boulder.cellY == gy)
      or game.world:npcAt(boulder.cellX, boulder.cellY) ~= boulder
  end
  for _ = 1, 12 do
    if done() then break end
    local plan = boulderPlan(game.world, boulder.cellX, boulder.cellY, gx, gy, avoid)
    if not plan then
      L.fail("%s: no way to push the boulder at (%d,%d) to (%d,%d) on %s", label, boulder.cellX, boulder.cellY, gx, gy,
        game.world.map.id)
    end
    for _, a in ipairs(plan) do
      local since12 = game.world.lastText or false
      if a[1] == "push" and not game.world.strengthActive then
        local prev = P.input
        P.input = function() if game.world.choicebox then return "a" end end
        game.world.player.facing = a[2]
        L.U.tap(game, "a"); L.U.wait(10)
        for _, t in ipairs(through(game, label .. ": Strength", since12)) do pages[#pages + 1] = t end
        P.input = prev
        since12 = game.world.lastText or false
      end
      if a[1] == "push" then
        -- One push: the player bumps and stays, so a held button would
        -- push again as soon as the boulder lands.
        game.world.player.facing = a[2]
        local queue = game.input.pressQueue
        table.insert(queue, a[2])
        for _ = 1, 20 do
          game.input.state[a[2]] = true
          coroutine.yield()
          if boulder.moving then break end
        end
        game.input.state[a[2]] = false
        for k = #queue, 1, -1 do queue[k] = nil end
        L.U.wait(4)
        W.settle(game.world, true)
      else
        W.step(game, a[2], true)
      end
      moves = moves + 1
      if busy(game.world) or inBattle(game) or game.world.lastText ~= (since12 or nil) then
        for _, t in ipairs(through(game, label, since12)) do pages[#pages + 1] = t end
        break
      end
    end
  end
  return moves, pages, boulder
end

local function has(game, id) return ((game.save.inventory or {})[id] or 0) > 0 end

-- ---------------------------------------------------------------------------
-- The walk between two scenes (phase 31, chain mode): from the map the
-- player is on to `to`, over the maps' warps and connections.
--
-- A breadth-first plan over the map graph (a warp of one map to another, a
-- connection by its edge), then one hop at a time: a hop that cannot be
-- walked from where the player stands (a cut tree, a ledge's wrong side,
-- water) is banned and the rest planned again from there.  With no plan
-- left the player is warped to `to` and that is a logged stand-in.
-- opts.avoid: maps never entered on the way (a set); opts.via: a list of
-- maps walked to in order first.
local EDGE_DIR = { north = "up", south = "down", west = "left", east = "right" }

local function mapEdges(data, id)
  local def = data.gen2Maps and data.gen2Maps[id]
  local out = {}
  if not def then return out end
  for side, c in pairs(def.connections or {}) do
    local dest = type(c) == "table" and (c.mapId or c.map)
    if type(dest) == "string" and EDGE_DIR[side] then out[#out + 1] = { to = dest, dir = EDGE_DIR[side] } end
  end
  local seen = {}
  for _, w in ipairs(def.warps or {}) do
    local dest = w.map or w.destMap
    if type(dest) == "string" and dest ~= id and not seen[dest] then
      seen[dest] = true
      out[#out + 1] = { to = dest, warp = true }
    end
  end
  table.sort(out, function(a, b)
    if a.to ~= b.to then return a.to < b.to end
    return (a.dir or "") < (b.dir or "")
  end)
  return out
end
P.mapEdges = mapEdges

local function edgeKey(from, e) return from .. ">" .. e.to .. ":" .. (e.dir or "warp") end

-- The hops from `from` to `to` (a list of { from, to, dir|warp }), or nil.
local function plan(data, from, to, banned, avoid)
  if from == to then return {} end
  local prev, queue, head = { [from] = false }, { from }, 1
  while head <= #queue do
    local here = queue[head]; head = head + 1
    for _, e in ipairs(mapEdges(data, here)) do
      if prev[e.to] == nil and not banned[edgeKey(here, e)] and not (avoid and avoid[e.to] and e.to ~= to) then
        prev[e.to] = { from = here, to = e.to, dir = e.dir, warp = e.warp }
        if e.to == to then
          local hops, at = {}, to
          while prev[at] do table.insert(hops, 1, prev[at]); at = prev[at].from end
          return hops
        end
        queue[#queue + 1] = e.to
      end
    end
  end
  return nil
end
P.plan = plan

-- Whether the party can Surf where it stands (phase 32): the Fog Badge and
-- a party mon the game lets use the move (the cart's eligibility hook, so
-- an HM in the bag counts as the game counts it).  Or already surfing.
local function surfing(world) return FieldMoves.isSurfing(world.playerState) end
local function canSurf(game)
  local world = game.world
  if surfing(world) then return true end
  local save = game.save
  if not FieldMoves.hasBadge(save, FieldMoves.BADGE.SURF) then return false end
  local ok, mon = pcall(FieldMoves.partyMoveUser, save.party, "SURF",
    world.fieldContext and world:fieldContext() or { save = save, data = game.data })
  return ok and mon ~= nil
end
P.canSurf = canSurf

-- Whether an edge cell is reached over land and sea (sail picks among
-- them, water ones first: a step from the shore across a border onto the
-- next map's water is refused).
local function seaEdge(world, dir)
  local w, h = world.map.def.width * 2, world.map.def.height * 2
  for i = 0, (dir == "left" or dir == "right") and h - 1 or w - 1 do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    if (world.map:isWaterCell(x, y) or world.map:isWalkableCell(x, y)) and seaRoute(world, x, y) then return true end
  end
  return false
end

-- A warp the sea reaches: onto its cell (a cave mouth on the water, a
-- shore's door) or a cell next to it.
local function seaWarp(world, w)
  if seaRoute(world, w.x, w.y) then return { w.x, w.y } end
  for _, d in ipairs(DIRS) do
    local nx, ny = w.x + d[1], w.y + d[2]
    if world.map:isWalkableCell(nx, ny) and seaRoute(world, nx, ny) then return { nx, ny } end
  end
end

-- How a hop can be taken from where the player stands: "land" (walked),
-- "sea" (with Surf, phase 32), or nil.  Surfing, the sea is tried first:
-- the land route starts from a water cell the walk does not stand on.
local function hopReady(game, hop)
  local world = game.world
  local sea = canSurf(game)
  if hop.warp then
    if surfing(world) then
      for _, w in ipairs(warpsTo(world.map.def, hop.to)) do
        if seaWarp(world, w) then return "sea" end
      end
    end
    for _, w in ipairs(warpsTo(world.map.def, hop.to)) do
      if reachable(world, w) then return "land" end
    end
    if sea then
      for _, w in ipairs(warpsTo(world.map.def, hop.to)) do
        if seaWarp(world, w) then return "sea" end
      end
    end
    return nil
  end
  if surfing(world) and seaEdge(world, hop.dir) then return "sea" end
  local w, h = world.map.def.width * 2, world.map.def.height * 2
  local dir = hop.dir
  for i = 0, (dir == "left" or dir == "right") and h - 1 or w - 1 do
    local x = dir == "left" and 0 or dir == "right" and w - 1 or i
    local y = dir == "up" and 0 or dir == "down" and h - 1 or i
    if world.map:isWalkableCell(x, y) and W.route(world, x, y, warpCells(world, -1, -1)) then return "land" end
  end
  if sea and seaEdge(world, dir) then return "sea" end
  return nil
end
P.hopReady = hopReady

-- A hop by sea: out by the edge surfing, or over the water to a warp and
-- through it.  `P.atSea` (a driver's heal) runs after each battle on the
-- way.  True once on `to`.
local function seaHop(game, hop)
  local world = game.world
  local here = world.map.id
  L.say("by sea from %s to %s (%s)", here, hop.to, hop.dir or "warp")
  if not hop.warp then return sail(game, hop.dir, hop.to, P.atSea, true) end
  for _, w in ipairs(warpsTo(world.map.def, hop.to)) do
    local cell = seaWarp(game.world, w)
    -- Again while the battles of a long crossing use up a voyage's legs.
    for _ = 1, 6 do
      if not cell or game.world.map.id ~= here then break end
      local _, px, py = W.where(game.world)
      if px == cell[1] and py == cell[2] then break end
      voyage(game, cell[1], cell[2], P.atSea, true)
      cell = seaWarp(game.world, w)
    end
    settle(game)
    if game.world.map.id == here then
      local _, px, py = W.where(game.world)
      if cell and px == cell[1] and py == cell[2] then
        if px == w.x and py == w.y then
          -- On a cave mouth: the step through it.
          takeWarp(game, w, hop.to)
        else
          for _, d in ipairs(DIRS) do
            if px == w.x + d[1] and py == w.y + d[2] then W.through(game, d[3], 2) end
          end
          settle(game)
        end
      end
    end
    if game.world.map.id ~= here then break end
  end
  return game.world.map.id == hop.to
end
P.seaHop = seaHop

-- The map's cut trees and Brick Break rocks the walk can reach, cleared with
-- the game's own field moves (A facing them, YES), as kanto.lua's
-- clearField did for single drivers (phase 32: the walk between scenes
-- uses it where a hop is shut).  The count cleared.
local function partyCan(game, move)
  local save = game.save
  if not FieldMoves.hasBadge(save, FieldMoves.BADGE[move]) then return false end
  local ok, mon = pcall(FieldMoves.partyMoveUser, save.party, move,
    game.world.fieldContext and game.world:fieldContext() or { save = save, data = game.data })
  return ok and mon ~= nil
end
local FIELD = {
  { "SPRITEMOVEDATA_CUTTABLE_TREE", "cut tree", "CUT" },
  { "SPRITEMOVEDATA_SMASHABLE_ROCK", "smashed rock", "ROCK_SMASH" },
}
local function clearField(game)
  local world = game.world
  local done = 0
  for _, f in ipairs(FIELD) do
    if f[3] ~= "ROCK_SMASH" and not partyCan(game, f[3]) then goto next end
    repeat
      local more = 0
      for _, npc in ipairs(world.npcs or {}) do
        local def = npc.def or npc.object or {}
        if def.polishedMovement == f[1] and not npc.hidden and npcAt(world, npc.cellX, npc.cellY) then
          local x, y = npc.cellX, npc.cellY
          local near = false
          for _, d in ipairs(DIRS) do
            local nx, ny = x + d[1], y + d[2]
            if world.map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) and W.route(world, nx, ny) then near = true end
          end
          if near then
            talkAt(game, x, y, ("the %s at (%d,%d)"):format(f[2], x, y))
            settle(game)
            if game.world ~= world then return done end
            if not npcAt(game.world, x, y) then more = more + 1 end
          end
        end
      end
      done = done + more
    until more == 0 or game.world ~= world
    ::next::
  end
  if done > 0 then L.say("cleared %d on %s", done, world.map.id) end
  return done
end
P.clearField = clearField

-- Fly (phase 32, PR 2): the game's own way, START, POKéMON, the mon with
-- FLY, FLY, the town's row on the Fly map, A, and the flight.  `spawn` is
-- a SPAWN_* id; a town whose fly point is not set fails (a state bug: the
-- run has been there).  True once landed.
local function canFly(game)
  -- CheckOutdoorMap: a route or a town, nothing else.
  local ok, ctx = pcall(function() return game.world:fieldContext() end)
  local env = ok and ctx and ctx.environment
  if not (env == "ROUTE" or env == "TOWN") or not partyCan(game, "FLY") then return false end
  -- A mon that knows it: the menu offers FLY only on such a mon's rows.
  for _, mon in ipairs(game.save.party or {}) do
    for _, m in ipairs(mon.moves or {}) do
      if not mon.isEgg and (type(m) == "table" and m.id or m) == "FLY" then return true end
    end
  end
  return false
end
P.canFly = canFly

local function spawnMap(game, spawn)
  local s = game.world.landmarks and game.world.landmarks.spawns and game.world.landmarks.spawns[spawn]
  return s and s.map
end
P.spawnMap = spawnMap

local function fly(game, spawn, label)
  local function top() return game.stack:top() end
  local to = spawnMap(game, spawn)
  local from = game.world.map.id
  L.say("Fly from %s to %s (%s)", from, tostring(to), label or spawn)
  local visited = false
  for _, row in ipairs(game.world:flyPoints()) do
    if row.spawn == spawn then visited = true end
  end
  L.check(visited, "%s is on the Fly map from %s (its fly point is set)", spawn, from)
  if not visited then return false end
  -- START, then the party's row.
  settle(game)
  local menu = L.startMenu(game, 6)
  if not menu then
    local t = top()
    L.say("Fly: the screen on top is %s", tostring(t))
  end
  local at
  -- Polished's rows carry no id: the label, "Pokémon" (or Crystal's id).
  for i, item in ipairs(menu and menu.items or {}) do
    local label = tostring(item.label or ""):lower()
    if item.id == "pokemon" or label == "pokémon" or label == "pokÉmon" then at = at or i end
  end
  if not (menu and at) then
    local ids = {}
    for _, item in ipairs(menu and menu.items or {}) do ids[#ids + 1] = tostring(item.id) .. "/" .. tostring(item.label) end
    L.fail("Fly: no Pokémon row in START on %s (%s)",
      from, table.concat(ids, ","))
  end
  L.startMoveTo(game, menu, at)
  L.U.tap(game, "a"); L.U.wait(30)
  -- The engine's PartyMenu or a subclass of it (the cart's Polished one).
  local party
  for _ = 1, 30 do
    local t = top()
    if t and t.submenuItems and t.openSubmenu then party = t break end
    L.U.wait(4)
  end
  if not party then L.fail("Fly: the party did not open (%s)", tostring(top())) end
  -- The mon with FLY (the game's rows, as the menu builds them).
  local slot
  for i, mon in ipairs(game.save.party or {}) do
    if not slot and not mon.isEgg then
      for _, item in ipairs(party:submenuItems(mon)) do if item.id == "FLY" then slot = i end end
    end
  end
  if not slot then L.fail("Fly: no mon offers FLY") end
  for _ = 1, 12 do
    if party.index == slot then break end
    L.U.tap(game, "down"); L.U.wait(4)
  end
  L.U.tap(game, "a"); L.U.wait(8)
  local sub = party.submenu
  local row
  for i, item in ipairs(sub and sub.items or {}) do if item.id == "FLY" then row = i end end
  if not row then L.fail("Fly: no FLY row in the mon's menu") end
  for _ = 1, 12 do
    if party.submenu.index == row then break end
    L.U.tap(game, "down"); L.U.wait(4)
  end
  L.U.tap(game, "a")
  -- The Fly map (after its blank frames).
  local gear
  for _ = 1, 120 do
    L.U.wait(2)
    local t = top()
    if t and t.flyRow then gear = t break end
  end
  if not gear then L.fail("Fly: the Fly map did not open") end
  -- The free cursor (docs/dev/pokegear-free-cursor-plan.md) on its place.
  for _, r in ipairs(gear.fly or {}) do
    if r.spawn == spawn then L.cursorTo(gear, r.landmark) end
  end
  L.U.wait(6)
  L.check(gear:flyRow() and gear:flyRow().spawn == spawn, "%s's row on the Fly map", spawn)
  shot(game, "fly-" .. spawn:lower())
  L.U.tap(game, "a"); L.U.wait(30)
  for _ = 1, 3 do
    settle(game)
    if game.world.map.id ~= from then break end
    L.U.wait(60)
  end
  L.U.wait(60)
  settle(game)
  L.check(game.world.map.id == to, "flown to %s (%s)", tostring(to), game.world.map.id)
  return game.world.map.id == to
end
P.fly = fly

-- A driver's flight: in chain mode the game's own Fly (above), in stand-in
-- mode (or with no mon that knows Fly) the warp it always was, logged.
-- `also`: a stand-in made with the flight (the clock), said on its line.
function P.flyTo(game, spawn, map, x, y, facing, label, also)
  if L.chain and canFly(game) then
    if also then L.say("stand-in: %s", also) end
    fly(game, spawn, label)
    if game.world.map.id ~= map then P.journey(game, map, { noFly = true }) end
    -- The warp's landing cell, where the old warp put the player, when the
    -- walk reaches it; otherwise the driver walks on from where Fly left
    -- it (its next step is a walk or a door of the same town).
    if x and walkTo(game, x, y, true) == nil then
      L.say("from the fly point, (%d,%d) is not walked to", x, y)
    end
    if facing then game.world.player.facing = facing end
    return
  end
  L.say("stand-in: flown to %s%s", label or map, also and (", " .. also) or "")
  game.world:warpToMapId(map, x or 1, y or 1, facing or "down")
  settle(game)
end

-- A detour (phase 32): the map graph has one node per map, so a part of a
-- map the walk cannot reach from where it stands (Route 47 past the Cliff
-- Cave, a lake's far shore) is not in the plan.  Through a warp of this map
-- into another (a cave, a house) and out by another of its warps back
-- onto this one, landing where the walk could not go.  True if it did.
local function detour(game, tried)
  local world = game.world
  local here = world.map.id
  local _, ox, oy = W.where(world)
  for _, w in ipairs(world.map.def.warps or {}) do
    local d = w.map or w.destMap
    local key = here .. ":" .. w.x .. "," .. w.y
    if type(d) == "string" and d ~= here and not tried[key] and reachable(game.world, w) then
      tried[key] = true
      takeWarp(game, w, d)
      if game.world.map.id == d then climb(game, here, { [d] = true, [here] = true }) end
      if game.world.map.id ~= here then return false end
      local _, nx, ny = W.where(game.world)
      if not W.route(game.world, ox, oy) then
        L.say("detour from %s (%d,%d) through %s to (%d,%d)", here, ox, oy, d, nx, ny)
        return true
      end
    end
  end
  return false
end

P.FLY_HOPS = 8
P.MAX_HOPS = 24
local function journey(game, to, opts)
  opts = opts or {}
  for _, stop in ipairs(opts.via or {}) do journey(game, stop, { avoid = opts.avoid }) end
  local banned, start, tried, detours, cleared, flown = {}, game.world.map.id, {}, 0, {}, opts.noFly
  local walked = 0
  for _ = 1, 80 do
    local here = game.world.map.id
    if here == to then return true end
    local hops = plan(game.data, here, to, banned, opts.avoid)
    -- A long way (more than FLY_HOPS hops, or none) to a place near a town
    -- the run has flown to: the game's own Fly, once per journey.
    if not flown and canFly(game) and (not hops or #hops > P.FLY_HOPS) then
      local best, bestLen = nil, hops and #hops - 3 or math.huge
      for _, row in ipairs(game.world:flyPoints()) do
        local m = spawnMap(game, row.spawn)
        local p2 = m and plan(game.data, m, to, {}, opts.avoid)
        if p2 and #p2 < bestLen then best, bestLen = row.spawn, #p2 end
      end
      if best then
        flown = true
        fly(game, best, "the journey to " .. to)
        banned = {}
        here = game.world.map.id
        if here == to then return true end
        hops = plan(game.data, here, to, banned, opts.avoid)
      end
    end
    local hop = hops and hops[1]
    -- A walk that wanders (no Fly, the way round a whole region): it stops
    -- after MAX_HOPS hops and the rest is the logged warp.
    if walked >= P.MAX_HOPS then
      L.say("the walk to %s stops after %d hops", to, walked)
      hop = nil
    elseif not hop and detours < 3 and detour(game, tried) then
      detours = detours + 1
      banned = {}
      hops = plan(game.data, game.world.map.id, to, banned, opts.avoid)
      hop = hops and hops[1]
      here = game.world.map.id
    end
    if not hop then break end
    local how = hopReady(game, hop)
    -- Shut by a tree or a rock: cleared once per map, then asked again.
    if not how and not cleared[here] then
      cleared[here] = true
      if clearField(game) > 0 then how = hopReady(game, hop) end
    end
    if not how then
      local _, px, py = W.where(game.world)
      L.say("no way from %s (%d,%d) to %s by %s%s", here, px, py, hop.to, hop.dir or "warp",
        canSurf(game) and "" or " (no Surf)")
      banned[edgeKey(here, hop)] = true
    else
      walked = walked + 1
      if how == "sea" then seaHop(game, hop)
      elseif hop.warp then goTo(game, hop.to)
      else
        leave(game, hop.dir, hop.to, true)
        -- Walked to the edge but shut across it (Cinnabar's north row
        -- meets Route 21's sea): by sea from there.
        if game.world.map.id == here and canSurf(game) and seaEdge(game.world, hop.dir) then seaHop(game, hop) end
      end
      if game.world.map.id ~= hop.to then banned[edgeKey(here, hop)] = true end
    end
  end
  if game.world.map.id == to then return true end
  standIns[#standIns + 1] = ("%s to %s (no walk)"):format(game.world.map.id, to)
  L.say("stand-in: no walk from %s to %s (from %s); warping", game.world.map.id, to, start)
  local def = game.data.gen2Maps and game.data.gen2Maps[to]
  local land = def and def.warps and def.warps[1]
  game.world:warpToMapId(to, land and land.x or 1, land and land.y or 1, "down")
  L.U.wait(30)
  settle(game)
  return false
end
P.journey = journey

-- A stand-in a driver makes itself (state written by hand, a warp), logged
-- and counted: P.standIns for the driver's summary, the "stand-in:" line
-- for the long run's ledger.
function P.standIn(fmt, ...)
  local text = fmt:format(...)
  standIns[#standIns + 1] = text
  L.say("stand-in: %s", text)
end

-- A scene's start: in chain mode the walk there (P.journey, then to the
-- cell), in stand-in mode the warp, logged, as the drivers always did.
function P.reach(game, map, x, y, facing, label)
  if L.chain then
    journey(game, map)
    local _, px, py = W.where(game.world)
    if x and game.world.map.id == map and not (px == x and py == y) then
      -- A door or a mat at the cell would take the player through it: the
      -- cell before it instead, on the side the player faces it from (but
      -- the player who arrived through it stays where it put them).
      local onWarp = false
      for _, w in ipairs(game.world.map.def.warps or {}) do
        if w.x == x and w.y == y then onWarp = true end
      end
      if onWarp then
        local o = ({ up = { 0, 1 }, down = { 0, -1 }, left = { 1, 0 }, right = { -1, 0 } })[facing or "up"]
        x, y = x + o[1], y + o[2]
      end
      walkTo(game, x, y)
    end
    if facing then game.world.player.facing = facing end
  else
    L.say("stand-in: warped to %s (%s)", map, label or (x and (x .. "," .. y)) or "")
    game.world:warpToMapId(map, x or 1, y or 1, facing or "down")
    settle(game)
  end
end

P.mark = mark
P.since = since
P.busy = busy
P.inBattle = inBattle
P.shot = shot
P.fight = fight
P.through = through
P.joined = joined
P.warpCells = warpCells
P.walkTo = walkTo
P.settle = settle
P.leave = leave
P.warpsTo = warpsTo
P.takeWarp = takeWarp
P.reachable = reachable
P.climb = climb
P.goTo = goTo
P.talkAt = talkAt
P.npcAt = npcAt
P.has = has
P.seaRoute = seaRoute
P.swimTo = swimTo
P.voyage = voyage
P.sail = sail
P.waterfall = waterfall
P.boulderPlan = boulderPlan
P.pushBoulder = pushBoulder
P.nurse = nurse
P.across = across
P.talkFacing = talkFacing

-- Azalea Gym's maze (3.3.0): Spinarak carts ridden from below or above, and
-- switches that move their strings.  What can be used from here, as
-- { x, y, face }: every cart at the end of its string and every switch.
local CART_SWITCHES = { { 1, 10, "up" }, { 3, 4, "up" }, { 3, 4, "down" }, { 8, 5, "down" }, { 8, 10, "up" } }
local function cartMoves(world)
  local moves = {}
  local function add(x, y, face)
    local o = OFFSET[face]
    local nx, ny = x + o[1], y + o[2]
    if world.map:isWalkableCell(nx, ny) and W.route(world, nx, ny) then moves[#moves + 1] = { x, y, face } end
  end
  for _, s in ipairs(CART_SWITCHES) do add(s[1], s[2], s[3]) end
  for _, npc in ipairs(world.npcs or {}) do
    if npc.def and npc.def.sprite == "SPRITE_SPINARAK_CART" then
      add(npc.cellX, npc.cellY, "up")
      add(npc.cellX, npc.cellY, "down")
    end
  end
  return moves
end

-- Rides and switches, the least used first, until (x, y) can be walked to.
-- Answers the number of them, or nil.
function P.rideCarts(game, x, y)
  local used = {}
  for n = 0, 60 do
    if W.route(game.world, x, y) then return n end
    local best, least
    for _, m in ipairs(cartMoves(game.world)) do
      local key = table.concat(m, ",")
      if not least or (used[key] or 0) < least then best, least = m, used[key] or 0 end
    end
    if not best then return nil end
    local key = table.concat(best, ",")
    used[key] = least + 1
    L.say("Azalea Gym: %s", key)
    talkFacing(game, best[1], best[2], best[3], "the carts")
    settle(game)
  end
  return nil
end
-- Into `map` at (x, y) in chain mode, where a scene's people are placed as
-- the map loads (a visitor, the summit's two): from another map by the
-- walk, or, when the player is on it already, out by one of its warps and
-- back in (phase 32).
function P.enter(game, map, x, y, facing, label)
  local world = game.world
  if world.map.id == map then
    for _, w in ipairs(world.map.def.warps or {}) do
      local dest = w.map or w.destMap
      if dest and dest ~= map and P.reachable(world, w) then
        P.takeWarp(game, w, dest)
        break
      end
    end
    if game.world.map.id ~= map then P.goTo(game, map) end
  end
  P.reach(game, map, x, y, facing, label)
end

-- Trial Isle's annex lobby the way a player goes (phase 32, chain mode):
-- the Vermilion ferry gate's Trial Isle sailor, then the walk to its door.
-- The cell (x, y) in the lobby is walked to.  Out of chain mode, the warp
-- the facility drivers always took.
function P.toTrialIsle(game, lobby, x, y)
  if not L.chain then
    L.say("stand-in: warped into the annex's lobby")
    game.world:warpToMapId(lobby, x, y, "up")
    settle(game)
    return
  end
  if game.world.map.id ~= lobby then
    journey(game, "SEAGALLOP_FERRY_VERMILION_GATE")
    P.talkAt(game, 7, 3, "the Trial Isle sailor")
    settle(game)
    if game.world.map.id ~= lobby then journey(game, lobby, { noFly = true }) end
    L.check(game.world.map.id == lobby, "by the ferry into the annex's lobby (%s)", game.world.map.id)
  end
  walkTo(game, x, y)
  game.world.player.facing = "up"
end

-- A boss battle fought again on a loss (phase 34, PR 3): the move against
-- the foe in front (P.smartMoves), and when the boss wins, the party healed,
-- the player back at the boss and the battle fought again, `tries` times at
-- most (3).  The driver does not switch or use items, so a loss on the rolls
-- (or on Hard, where the battles are meant to be lost now and then) is not
-- a failure: each retry is an assist, and the first loss is a
-- "first-try loss:" line, which tools/drivers.sh counts by name.
--   opts.fight(try)  starts the battle (P.talkAt and the like)
--   opts.won()       true once the boss is beaten (its event flag)
--   opts.back(try)   optional: what else the retry needs once the player is
--                    back where the first battle started (a team to give
--                    back, a visitor to call again); the party is healed
--                    after it, and on the last try the lead is raised
-- Returns whether the boss was beaten.
function P.boss(game, label, opts)
  local smart, inBoss = P.smartMoves, P.inBoss
  P.smartMoves, P.inBoss = true, true
  local beaten = false
  local tries = opts.tries or 3
  local w = game.world
  local where = { map = w.map.id, x = w.player.cellX, y = w.player.cellY, facing = w.player.facing }
  for try = 1, tries do
    if try > 1 then
      if try == 2 then L.say("first-try loss: %s", label) end
      L.say("assist: %s won, tried again (try %d)", label, try)
      -- Back where the driver stood before the battle: a loss whites out
      -- to the last Center, or home, and the walk from there is not what
      -- this driver checks.
      if game.world.map.id ~= where.map then
        game.world:warpToMapId(where.map, where.x, where.y, where.facing or "down")
        settle(game)
        L.say("assist: back on %s (%d,%d) by %s", where.map, where.x, where.y, label)
      end
      if opts.back then opts.back(try) end
      -- The last try: the party 10 levels up (the driver does not switch,
      -- so the same party can lose the same way three times).
      if try == tries then P.raiseParty(game, 10) end
      L.assist(game)
    end
    opts.fight(try)
    settle(game)
    if opts.won() then beaten = true break end
  end
  P.smartMoves, P.inBoss = smart, inBoss
  return beaten
end

P.log, P.standIns, P.PAGES, P.battleText = log, standIns, PAGES, battleText
return P
end
