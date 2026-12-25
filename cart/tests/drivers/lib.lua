-- Helpers shared by the cart's drivers.  A driver runs inside upstream's
-- checkout (tools/cart_run.sh), so the engine's own tests/drivers/util is
-- `require`d as usual; this file is loaded with dofile from POLISHED_CART_DIR.
local U = require("tests.drivers.util")

local L = { U = U }
local C = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/checks.lua")
L.C = C

-- The ROM's texts and scripts by label (cart/runtime/RomPlaces.lua).
L.PLACE = dofile(os.getenv("POLISHED_CART_DIR") .. "/runtime/RomPlaces.lua").keys

L.out = os.getenv("SHOT_DIR") or "/tmp/polished-cart"
local logFile

-- The driver's file name ("ecruteak"), for checks_allow.txt.
L.driver = (os.getenv("DRIVER_FILE") or ""):match("([^/]+)%.lua$") or "?"

-- Chain mode (phase 31): set only by tools/longrun.sh.  A story driver then
-- starts from the save the segment before it left, asserts what its
-- stand-ins would have set instead of setting it (L.start), and its end is
-- saved for the next segment (L.pass, CHAIN_NEXT).
L.chain = os.getenv("DRIVER_CHAIN") == "1"
-- Phase 32, PR 8: the option profile of tools/longrun.sh --profile (nil
-- without DRIVER_PROFILE).
L.profile = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/profile.lua")(L)

-- One table per process (a chained driver dofiles the one before it, and
-- each gets its own L): the lines the engine and the cart printed when
-- they caught an error and went on, and the stand-ins and assists said.
local shared = rawget(_G, "DRIVER_SHARED")
if not shared then
  shared = { suspect = {}, standIns = 0, assists = 0 }
  rawset(_G, "DRIVER_SHARED", shared)
  local realPrint = print
  print = function(...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do parts[i] = tostring((select(i, ...))) end
    local line = table.concat(parts, "\t")
    if C.suspect(line) then shared.suspect[#shared.suspect + 1] = line end
    return realPrint(...)
  end
end
L.shared = shared
-- Phase 32, PR 9: the balance reading and --fair (nil out of chain mode).
L.balance = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/balance.lua")(L)

function L.open(name)
  os.execute('mkdir -p "' .. L.out .. '" 2>/dev/null')
  logFile = io.open(L.out .. "/" .. name .. ".log", "w")
  if L.profile then L.profile.watch(L.theGame()) end
  if L.balance then L.balance.watch() end
end

-- The highest level an assist may raise a Pokemon to: `level`, or the
-- LEVEL CAP's when that option is on and lower (phase 32, PR 8: the
-- assists obey the profile).
function L.levelLimit(game, level)
  local ok, LevelCap = pcall(require, "mods.gleaming_crystal.runtime.LevelCap")
  local cap = ok and LevelCap.forSave and LevelCap.forSave(game.save)
  if cap and level and level > cap then
    L.say("assist: held at the level cap, L%d instead of L%d", cap, level)
    return cap
  end
  return level
end

function L.say(fmt, ...)
  local line = fmt:format(...)
  if line:find("^stand%-in:") then shared.standIns = shared.standIns + 1 end
  if line:find("^assist:") then shared.assists = shared.assists + 1 end
  print("[driver] " .. line)
  if logFile then logFile:write(line .. "\n"); logFile:flush() end
end

function L.fail(fmt, ...)
  local reason = fmt:format(...)
  L.say("FAIL %s", reason)
  if logFile then logFile:close() end
  love.event.quit(1)
  error(reason, 0)
end

function L.pass(fmt, ...)
  L.freeChecks()
  if L.chain then L.chainEnd() end
  L.say("PASS " .. fmt, ...)
  if logFile then logFile:close() end
  love.event.quit(0)
end

function L.check(ok, fmt, ...)
  if not ok then L.fail(fmt, ...) end
  L.say("OK " .. fmt, ...)
end

function L.waitFor(label, predicate, frames)
  for _ = 1, frames or 900 do
    if predicate() then return end
    U.wait(1)
  end
  L.say("stalled: %s", L.worldState())
  L.fail("stalled waiting for %s", label)
end

-- What keeps the world busy, for a stall's log line.
function L.worldState()
  local game = rawget(_G, "game") or L.theGame()
  local w = game and game.world
  if not w then return "no world" end
  local parts = {}
  for _, k in ipairs({ "_modScriptLock", "pendingTrainerBattle", "mapSetup", "textbox", "moveState", "choicebox",
    "fishing", "headbutt", "fieldMove", "flyAnim" }) do
    if w[k] ~= nil then parts[#parts + 1] = k end
  end
  if w.vm and w.vm.running and w.vm:running() then
    local req = w.vm.pending
    local what = type(req) == "table" and (req.kind or req.type or req[1]) or req
    parts[#parts + 1] = ("vm in %s waiting on %s"):format(tostring(w.vm.ctxKey), tostring(what))
  end
  local p = w.player
  if p then
    parts[#parts + 1] = ("player %s,%s facing %s moving=%s"):format(tostring(p.cellX), tostring(p.cellY),
      tostring(p.facing), tostring(p.moving))
    for _, k in ipairs({ "turningDirection", "heldDir", "forcedMovement", "playerState" }) do
      if w[k] ~= nil then parts[#parts + 1] = k .. "=" .. tostring(w[k]) end
    end
  end
  if w.lastText then parts[#parts + 1] = "text " .. tostring(w.lastText):sub(1, 60) end
  return table.concat(parts, "; ")
end

-- Saved games between the story drivers (cherrygrove, violet, azalea,
-- goldenrod, ...): each one saves `<next>-start.save` where the next one
-- begins, in CHECKPOINT_DIR (default SHOT_DIR).  With CHAIN_RESUME=1 a story
-- driver starts from its save when there is one, instead of playing the
-- drivers before it again (tools/drivers.sh sets it unless --fresh).
L.checkpoints = os.getenv("CHECKPOINT_DIR") or L.out

function L.checkpointPath(name) return L.checkpoints .. "/" .. name .. ".save" end

function L.saveCheckpoint(game, name)
  local SaveSerializer = require("src.core.SaveSerializer")
  os.execute('mkdir -p "' .. L.checkpoints .. '" 2>/dev/null')
  local f = io.open(L.checkpointPath(name), "w")
  if f then f:write(SaveSerializer.encode(game:snapshotSave())); f:close() end
end

-- `settle` waits out the world after the load (walking.lua's W.settle).
function L.loadCheckpoint(game, name, settle)
  local f = io.open(L.checkpointPath(name), "r")
  if not f then return false end
  local raw = f:read("*a"); f:close()
  local SaveSerializer = require("src.core.SaveSerializer")
  local Save = require("src.core.gen2.Save")
  local data = SaveSerializer.decode(raw)
  Save.migrate(data); Save.normalize(data)
  game:continueGame(data)
  -- Phase 32, PR 9: the run's experience so far, beside the save.
  if L.balance then L.balance.load(name) end
  U.wait(60)
  if settle then settle(game.world) end
  return true
end

-- A story driver's start: its save under CHAIN_RESUME=1 (or `flag`=1, the
-- driver's own older switch), else false and the driver plays on from the
-- one before it.
function L.resume(game, name, settle, flag)
  local wanted = os.getenv("CHAIN_RESUME") == "1" or (flag and os.getenv(flag) == "1")
  return wanted and L.loadCheckpoint(game, name .. "-start", settle) or false
end

-- ---------------------------------------------------------------------------
-- Chain mode and the free checks (phase 31, PR 1).

-- The game: the driver's own L.game, or the one tools/driver_seed.lua
-- handed the driver.
function L.theGame()
  return L.game or rawget(_G, "DRIVER_GAME")
end

-- A stand-in for a battle in chain mode, logged ("assist:", counted apart
-- from the stand-ins): the lead raised to `level` at least, the party
-- healed and its PP refilled.
-- The level-ups an assist gives skip the evolutions a player's mon would
-- have had on the way (a Quilava raised to L60 stayed one): each party
-- member evolves while a row matches its level now, logged.
function L.evolveParty(game)
  local Evolution = require("src.core.gen2.Evolution")
  local data, party = game.data, game.save.party or {}
  for i, mon in ipairs(party) do
    for _ = 1, 3 do
      if mon.isEgg or mon.egg then break end
      local entry = Evolution.checkMon(data, mon, {})
      local evolved = entry and Evolution.apply(data, mon, entry)
      if not evolved then break end
      L.say("assist: %s evolved into %s at L%d (the level an assist gave)", tostring(mon.species),
        tostring(evolved.species), evolved.level or 0)
      Evolution.markPokedex(game.save, evolved.species)
      party[i], mon = evolved, evolved
    end
  end
end

-- The field moves an assist's new moveset keeps.
L.FIELD_MOVES = { CUT = true, FLY = true, SURF = true, STRENGTH = true, FLASH = true,
  WHIRLPOOL = true, WATERFALL = true, ROCK_SMASH = true }

-- Moves a player's strongest-move pick leaves out: the ones that cost the
-- user (confusion, recoil, a turn to charge or recharge, fainting).
L.COSTLY_EFFECTS = { EFFECT_RAMPAGE = true, EFFECT_RECOIL_HIT = true, EFFECT_HYPER_BEAM = true,
  EFFECT_SELFDESTRUCT = true, EFFECT_SOLARBEAM = true, EFFECT_SKULL_BASH = true,
  EFFECT_RAZOR_WIND = true, EFFECT_SKY_ATTACK = true, EFFECT_FLY = true, EFFECT_DIG = true,
  EFFECT_DREAM_EATER = true, EFFECT_JUMP_KICK = true }
-- And by name, Polished's recoil moves whose effect is not RECOIL_HIT
-- (a Typhlosion knocked itself out with Flare Blitz against Blue).
L.COSTLY_MOVES = { FLARE_BLITZ = true, BRAVE_BIRD = true, WOOD_HAMMER = true, HEAD_SMASH = true,
  DOUBLE_EDGE = true, TAKE_DOWN = true, SUBMISSION = true, VOLT_TACKLE = true, WILD_CHARGE = true }

-- Nor do they teach the moves learned on the way: a mon raised by an assist
-- keeps the field moves it knows and fills the rest with the strongest
-- level-up moves of its species up to its level, as a player would pick
-- them (power, the same type bonus, one move per type first; logged).
function L.levelMoves(game, mon)
  local data = game.data
  local def = data.pokemon[mon.species]
  local types = {}
  for _, t in ipairs(def and def.types or {}) do types[t] = true end
  local out, seen = {}, {}
  for _, m in ipairs(mon.moves or {}) do
    local id = type(m) == "table" and m.id or m
    if L.FIELD_MOVES[id] and #out < 4 then out[#out + 1] = m; seen[id] = true end
  end
  local pool = {}
  local function consider(id)
    local mdef = data.moves[id]
    local power = mdef and tonumber(mdef.power) or 0
    if seen[id] or power <= 1 or L.COSTLY_EFFECTS[mdef.effect] or L.COSTLY_MOVES[id] then return end
    seen[id] = true
    pool[#pool + 1] = { id = id, type = mdef.type, worth = power * (types[mdef.type] and 1.5 or 1) }
  end
  for _, m in ipairs(mon.moves or {}) do consider(type(m) == "table" and m.id or m) end
  for _, e in ipairs(def and def.levelMoves or {}) do
    if e.level <= (mon.level or 1) then consider(e.move) end
  end
  table.sort(pool, function(a, b) if a.worth ~= b.worth then return a.worth > b.worth end return a.id < b.id end)
  local usedType = {}
  for pass = 1, 2 do
    for _, c in ipairs(pool) do
      if #out >= 4 then break end
      if not c.taken and (pass == 2 or not usedType[c.type]) then
        local pp = data.moves[c.id].pp or 0
        out[#out + 1] = { id = c.id, pp = pp, maxPp = pp }
        c.taken, usedType[c.type] = true, true
      end
    end
  end
  if #out == 0 then return end
  local ids = {}
  for _, m in ipairs(out) do ids[#ids + 1] = tostring(type(m) == "table" and m.id or m) end
  mon.moves = out
  L.say("assist: %s L%d knows %s (its level's strongest moves)", tostring(mon.species), mon.level or 0,
    table.concat(ids, ","))
end

-- After the levels an assist gave: the evolutions, then the moves, of the
-- party members in `raised` (a set of the mons raised).
function L.afterRaise(game, raised)
  local before = {}
  for i, mon in ipairs(game.save.party or {}) do before[i] = mon end
  L.evolveParty(game)
  for i, mon in ipairs(game.save.party or {}) do
    if raised[before[i]] or raised[mon] then L.levelMoves(game, mon) end
  end
end

function L.assist(game, level)
  local Mon = require("src.battle.gen2.Mon")
  local data = game.data
  local lead
  for _, mon in ipairs(game.save.party or {}) do
    if not lead and not mon.egg and not mon.isEgg then lead = mon end
  end
  level = level and L.levelLimit(game, level)
  if level and L.balance and L.balance.raisesOff() then
    L.say("fair: no raise to L%d (the party as it stands)", level)
    level = nil
  end
  if lead and level and (lead.level or 1) < level then
    local def = data.pokemon[lead.species]
    local from = lead.level
    lead.level = level
    lead.experience = Mon.experienceForLevel(Mon.growthFor(data, def and def.growthRate), level)
    Mon.refreshStats(lead, data)
    L.say("assist: %s raised from L%d to L%d", tostring(lead.species), from or 0, level)
    L.afterRaise(game, { [lead] = true })
  end
  for _, mon in ipairs(game.save.party or {}) do
    if not mon.egg and not mon.isEgg then
      Mon.refreshStats(mon, data)
      mon.hp, mon.status = mon.maxHp, nil
      Mon.restoreAllPp(mon, data)
    end
  end
  L.say("assist: the party healed")
end

-- The mons L.assistMon added in this run (not written into the save).
L.assisted = setmetatable({}, { __mode = "k" })

-- An assist for the field in chain mode: a Pokemon the story never gave,
-- added to the party for a field move (an HM user) or a fight, logged.
-- Only when no party member knows `move` already.  Returns the mon.
function L.assistMon(game, species, level, moves, why)
  local Mon = require("src.battle.gen2.Mon")
  local party = game.save.party
  for _, mon in ipairs(party) do
    for _, m in ipairs(mon.moves or {}) do
      if (type(m) == "table" and m.id or m) == moves[1] then return mon end
    end
  end
  -- One in the box already (an earlier segment's assist): withdrawn.
  local Boxes = require("src.core.gen2.Boxes")
  for b = 1, Boxes.NUM_BOXES or 14 do
    for slot, mon in ipairs((game.save.boxes or {})[b] or {}) do
      for _, m in ipairs(mon.moves or {}) do
        if (type(m) == "table" and m.id or m) == moves[1] then
          if #party >= 6 then L.putAway(game, #party, "room for the assist") end
          local ok = Boxes.withdraw(game.save, b, slot)
          if ok then
            L.assisted[mon] = true
            L.say("assist: the %s that knows %s withdrawn from box %d", tostring(mon.species), moves[1], b)
            return mon
          end
        end
      end
    end
  end
  local mon = Mon.new(game.data, species, level)
  mon.moves = {}
  for _, id in ipairs(moves) do
    local def = game.data.moves[id] or {}
    mon.moves[#mon.moves + 1] = { id = id, pp = def.pp or 10, maxPp = def.pp or 10 }
  end
  mon.otId = game.save.player and game.save.player.id
  if #party >= 6 then L.putAway(game, #party, "room for the assist") end
  L.assisted[mon] = true
  party[#party + 1] = mon
  L.say("assist: a %s L%d (%s) joins the party%s",
    species, level, table.concat(moves, ", "), why and (" for " .. why) or "")
  return mon
end

-- A field move for chain mode: when no party member knows `move`, the
-- first party member of `species` learns it (over its last move), or an
-- assist of that species joins knowing it.  Logged.
function L.assistMove(game, move, species, level, why)
  for _, mon in ipairs(game.save.party) do
    for _, m in ipairs(mon.moves or {}) do
      if (type(m) == "table" and m.id or m) == move then return mon end
    end
  end
  for _, mon in ipairs(game.save.party) do
    if mon.species == species and not mon.isEgg then
      mon.moves = mon.moves or {}
      local def = game.data.moves[move] or {}
      mon.moves[math.min(#mon.moves + 1, 4)] = { id = move, pp = def.pp or 15, maxPp = def.pp or 15 }
      L.say("assist: the %s learns %s%s", species, move, why and (" for " .. why) or "")
      return mon
    end
  end
  return L.assistMon(game, species, level, { move }, why)
end

-- A party member out of the party: to the box in chain mode (the PC's
-- DEPOSIT, so the game keeps it), dropped in stand-in mode (the party was
-- made by hand).  Logged either way.
function L.putAway(game, index, why)
  local mon = game.save.party[index]
  if L.chain then
    local ok = require("src.core.gen2.Boxes").deposit(game.save, index, game.save.currentBox or 1, game.data)
    if not ok then table.remove(game.save.party, index) end
    L.say("assist: %s %s (%s)", tostring(mon and mon.species), ok and "deposited in the box" or "put aside", why or "")
  else
    table.remove(game.save.party, index)
    L.say("stand-in: %s put aside (%s)", tostring(mon and mon.species), why or "")
  end
end

-- A story driver's start.  `spec`:
--   badges, kantoBadges, events, items  what the driver's scenes need (lists
--                 of ids); stand-in mode sets them, chain mode asserts them
--   party         chain mode: the least party size it needs
--   set(game)     stand-in mode only: the rest of the stand-ins (the party,
--                 the first warp), with their own "stand-in:" lines
--   level         chain mode: L.assist's level for the lead
--   partyLevel    chain mode: every party member raised to it at least
--   chain(game)   chain mode only: what the segment needs on top (an HM
--                 user the story never gives, logged as an assist)
--   room          chain mode: free party slots the segment needs (default
--                 1); the last members go to the box
--   settle        walking.lua's W.settle, for the load
-- Returns true in chain mode.  A driver writes its scenes once; where they
-- must differ (a warp in stand-in mode, a walk in chain mode) it reads
-- L.chain.
function L.start(game, name, spec)
  spec = spec or {}
  L.game = game
  if not logFile then L.open(name) end
  if L.chain then
    local from = (spec.from or name) .. "-start"
    if not L.loadCheckpoint(game, from, spec.settle) then
      L.fail("chain: no save %s in %s", from, L.checkpoints)
    end
    L.say("chain: from %s", from)
    local missing = C.missing(game, spec)
    L.check(#missing == 0, "chain: the state the stand-ins would set is there%s",
      #missing > 0 and (" (missing: " .. table.concat(missing, ", ") .. ")") or "")
    if spec.level then L.assist(game, spec.level) end
    -- spec.fill: a full party for a battle that needs one (the League),
    -- the highest-level mons in the boxes withdrawn (logged).
    if spec.fill then
      local Boxes = require("src.core.gen2.Boxes")
      while #game.save.party < 6 do
        local best, bb, bs
        for b = 1, Boxes.NUM_BOXES or 14 do
          for slot, mon in ipairs((game.save.boxes or {})[b] or {}) do
            if not (mon.isEgg or mon.egg) and (not best or (mon.level or 0) > (best.level or 0)) then
              best, bb, bs = mon, b, slot
            end
          end
        end
        if not best or not Boxes.withdraw(game.save, bb, bs) then break end
        L.say("assist: %s L%d withdrawn from box %d (a full party)", tostring(best.species), best.level or 0, bb)
      end
    end
    if spec.partyLevel then spec.partyLevel = L.levelLimit(game, spec.partyLevel) end
    if spec.partyLevel and L.balance and L.balance.raisesOff() then
      L.say("fair: no party raise to L%d (the party as it stands)", spec.partyLevel)
      spec.partyLevel = nil
    end
    if spec.partyLevel then
      local Mon = require("src.battle.gen2.Mon")
      local raised = {}
      for _, mon in ipairs(game.save.party) do
        if not mon.isEgg and (mon.level or 1) < spec.partyLevel then
          raised[mon] = true
          local def = game.data.pokemon[mon.species]
          L.say("assist: %s raised from L%d to L%d", tostring(mon.species), mon.level or 0, spec.partyLevel)
          mon.level = spec.partyLevel
          mon.experience = Mon.experienceForLevel(Mon.growthFor(game.data, def and def.growthRate), spec.partyLevel)
          Mon.refreshStats(mon, game.data)
          mon.hp = mon.maxHp
        end
      end
      L.afterRaise(game, raised)
    end
    if spec.chain then spec.chain(game) end
    do
      local rows = {}
      for _, mon in ipairs(game.save.party or {}) do
        local ids = {}
        for _, mv in ipairs(mon.moves or {}) do ids[#ids + 1] = tostring(type(mv) == "table" and mv.id or mv) end
        rows[#rows + 1] = ("%s L%s (%s)"):format(tostring(mon.species), tostring(mon.level), table.concat(ids, ","))
      end
      L.say("chain party: %s", table.concat(rows, "; "))
    end
    -- Room in the party for what the segment hands over (a gift Pokemon
    -- joins the party only when there is room): the weakest one to the box
    -- (the lowest level, then the lowest base stats; the lead stays).
    local room = spec.room or 1
    local function worth(mon)
      if mon.egg or mon.isEgg then return math.huge end
      local total = 0
      for _, v in pairs((game.data.pokemon[mon.species] or {}).baseStats or {}) do
        if type(v) == "number" then total = total + v end
      end
      return (mon.level or 1) * 10000 + total
    end
    while #game.save.party > 6 - room and #game.save.party > 1 do
      local i
      for j = #game.save.party, 2, -1 do
        local mon = game.save.party[j]
        if not L.assisted[mon] and (not i or worth(mon) < worth(game.save.party[i])) then i = j end
      end
      if not i then break end
      L.putAway(game, i, "room in the party")
    end
    return true
  end
  local save = game.save
  local set = {}
  save.player.badges = save.player.badges or {}
  save.player.kantoBadges = save.player.kantoBadges or {}
  for _, b in ipairs(spec.badges or {}) do save.player.badges[b] = true; set[#set + 1] = b end
  for _, b in ipairs(spec.kantoBadges or {}) do save.player.kantoBadges[b] = true; set[#set + 1] = b end
  for _, e in ipairs(spec.events or {}) do game.world.events:set(e, true); set[#set + 1] = e end
  save.inventory = save.inventory or {}
  for _, i in ipairs(spec.items or {}) do
    if (save.inventory[i] or 0) < 1 then save.inventory[i] = 1 end
    set[#set + 1] = i
  end
  if #set > 0 then L.say("stand-in: %s", table.concat(set, ", ")) end
  if spec.set then spec.set(game) end
  return false
end

-- Turns one free check off for this driver, with the reason.
L.skips = {}
function L.skipCheck(name, reason)
  L.skips[name] = reason or "no reason given"
  L.say("check %s off: %s", name, L.skips[name])
end

L.allowPath = os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/checks_allow.txt"

-- The checks every driver gets from L.pass: the save's round trip, the
-- state's sanity, the errors the engine and the cart caught and logged.
-- A failing check fails the driver; DRIVER_CHECKS=off turns them all off,
-- DRIVER_CHECKS=report only reports.
function L.freeChecks()
  local mode = os.getenv("DRIVER_CHECKS") or "on"
  if mode == "off" then return end
  local started = os.clock()
  local allow = C.loadAllow(L.allowPath)
  local failures, results = {}, {}
  local function run(name, fn)
    if L.skips[name] then results[#results + 1] = name .. " off"; return end
    local ok, why = fn()
    local kept = {}
    for _, line in ipairs(why or {}) do
      if not C.allowed(allow, name, L.driver, line) then kept[#kept + 1] = line end
    end
    if ok or #kept == 0 then
      results[#results + 1] = name .. " ok"
    else
      results[#results + 1] = name .. " FAIL"
      for _, line in ipairs(kept) do failures[#failures + 1] = name .. ": " .. line end
    end
  end
  local game = L.theGame()
  local playing = type(game) == "table" and type(game.save) == "table" and game.world and game.world.map
  if playing then
    run("roundtrip", function()
      local ok, save = pcall(game.snapshotSave, game)
      if not ok then return false, { "snapshot: " .. tostring(save) } end
      return C.roundTrip(save)
    end)
    run("sanity", function() return C.sanity(game.save, game.data) end)
  else
    results[#results + 1] = "save n/a (no game in play)"
  end
  run("errors", function() return #shared.suspect == 0, shared.suspect end)
  L.say("checks: %s (%d ms)", table.concat(results, ", "), math.floor((os.clock() - started) * 1000 + 0.5))
  if #failures == 0 then return end
  for i = 1, math.min(#failures, 20) do L.say("check failed: %s", failures[i]) end
  if mode ~= "report" then L.fail("%d free check finding(s), the first: %s", #failures, failures[1]) end
end

-- A party lent for a scene whose rules want one the run does not have (a
-- facility's banned mon and distinct items): the run's party is kept aside
-- and comes back at the segment's end, before its save (phase 32).  In
-- stand-in mode `set` just runs.  `label` is the stand-in's reason.
function L.lendParty(game, label, set)
  if L.chain and not L.lent then
    local copy = {}
    for i, mon in ipairs(game.save.party or {}) do copy[i] = mon end
    L.lent = { party = copy }
    shared.lent = true
  end
  set()
  L.say("stand-in: %s%s", label, L.chain and " (lent: the run's party comes back after)" or "")
end

function L.giveBack(game)
  if not L.lent then return end
  game.save.party = L.lent.party
  L.lent = nil
  shared.lent = nil
  L.say("chain: the run's party is back (%d)", #game.save.party)
end

-- Chain mode's end of a segment: the save for the next one (CHAIN_NEXT,
-- set by tools/longrun.sh), and the ledger's lines.
function L.chainEnd()
  local game = L.theGame()
  if not (game and game.save) then return end
  L.giveBack(game)
  if L.profile then L.profile.atEnd(game) end
  -- --fair: a segment with fewer bosses than the one asked for; its end is
  -- not the run's.
  if L.balance and L.balance.fair then
    L.say("fair: %d no such boss (%d in the segment)", L.balance.fair, L.balance.bosses)
    L.balance.stop()
  end
  local nextName = os.getenv("CHAIN_NEXT")
  if nextName and nextName ~= "" then
    L.saveCheckpoint(game, nextName .. "-start")
    if L.balance then L.balance.saveFor(nextName .. "-start") end
    L.say("chain: saved %s-start", nextName)
  end
  pcall(game.snapshotSave, game)
  L.say("ledger: stand-ins=%d assists=%d", shared.standIns, shared.assists)
  L.say("state: %s", C.summary(game.save))
end

-- The cart's entry in the engine's mod loader.
function L.cart(game)
  local loader = game.mods
  return loader and loader.mods and loader.mods.gleaming_crystal
end

-- The START menu in either shape (docs/dev/phone-menu-plan.md): the
-- phone (ui/PhoneMenu.lua) or the engine's list (START MENU: LIST).
function L.isStartMenu(screen)
  if type(screen) ~= "table" then return false end
  if screen.isPhoneMenu then return true end
  return getmetatable(screen) == require("src.ui.gen2.StartMenu")
end

-- Opens START (up to `tries` presses) and returns the menu, or nil.
function L.startMenu(game, tries)
  local function top() return game.stack:top() end
  for _ = 1, tries or 4 do
    if L.isStartMenu(top()) then break end
    L.U.tap(game, "start"); L.U.wait(16)
  end
  return L.isStartMenu(top()) and top() or nil
end

-- The row of an open START menu whose label (or id) is `label`, matched
-- without case; a function picks by predicate(item, lowerLabel).
function L.startRow(menu, label)
  for i, item in ipairs(menu and menu.items or {}) do
    local l = tostring(item.label or ""):lower()
    if type(label) == "function" then
      if label(item, l) then return i end
    elseif l == tostring(label):lower() or item.value == label then
      return i
    end
  end
  return nil
end

-- Moves the open START menu's cursor to row `at`, whatever its shape: the
-- list moves a row with up/down, the phone a row of `menu.cols` icons.
function L.startMoveTo(game, menu, at)
  local cols = menu.cols or 1
  for _ = 1, 40 do
    local i = menu.list.index
    if i == at then return true end
    local dr = math.floor((at - 1) / cols) - math.floor((i - 1) / cols)
    local key = dr > 0 and "down" or dr < 0 and "up" or (at > i and "right" or "left")
    L.U.tap(game, key); L.U.wait(4)
  end
  return menu.list.index == at
end

-- Opens START and chooses the row named `label` (see L.startRow).  Returns
-- the menu and the row's index, or nil when START did not open or has no
-- such row.
function L.startPick(game, label, wait)
  local menu = L.startMenu(game)
  local at = menu and L.startRow(menu, label)
  if not at then return nil end
  L.startMoveTo(game, menu, at)
  L.U.tap(game, "a"); L.U.wait(wait or 12)
  return menu, at
end

-- On the Pokegear's home (docs/dev/pokegear-app-plan.md): moves the
-- dock's cursor to `card` ("map", "phone", "radio", "agenda") with left and
-- right, then presses A.  True when the gear is on that card.
L.GEAR_DOCK = { map = 1, phone = 2, radio = 3, agenda = 4 }
function L.gearOpen(game, gear, card)
  if gear:card() and gear:card().id == card then return true end
  L.U.wait(2)
  for _ = 1, 4 do
    local at = L.GEAR_DOCK[gear.polishedDock] or 0
    if gear.polishedDock == card then break end
    L.U.tap(game, at < (L.GEAR_DOCK[card] or 0) and "right" or "left"); L.U.wait(4)
  end
  L.U.tap(game, "a"); L.U.wait(20)
  return gear:card() ~= nil and gear:card().id == card
end

-- B on a Pokegear app goes back to the home, B on the home closes the
-- gear: B until `gear` is off the stack's top (three at most).  True when
-- it left.
function L.gearClose(game, gear, frames)
  for _ = 1, 3 do
    if game.stack:top() ~= gear then break end
    L.U.tap(game, "b"); L.U.wait(frames or 20)
  end
  return game.stack:top() ~= gear
end

-- The Pokegear map's free cursor (docs/dev/pokegear-free-cursor-plan.md)
-- on a landmark's own square, as the "Today" panel puts it there:
-- `landmark` a key ("CHERRYGROVE_CITY") or an index.  True when it moved.
function L.cursorTo(gear, landmark)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find("ui%.Pokegear$") and type(mod) == "table" and mod.cursorTo then
      local ok = mod.cursorTo(gear, landmark)
      if gear.drawPanel then gear:drawPanel() end
      return ok
    end
  end
  return false
end

-- In the bag (docs/dev/bag-plan.md): presses right until the pocket
-- `id` is open, so a driver does not count the pockets in between.  Returns
-- whether it got there.
function L.packPocket(game, pack, id)
  local PackMenu = require("src.ui.gen2.PackMenu")
  for _ = 1, #PackMenu.POCKETS do
    if pack:pocket().id == id then return true end
    L.U.tap(game, "right"); L.U.wait(8)
  end
  return pack:pocket().id == id
end

-- On the Pokegear's phone card (docs/dev/pokegear-phone-plan.md):
-- walks the cursor to the number whose name is `name` (from the top, so it
-- does not depend on the rows in view) and, unless `noCall`, calls it (A,
-- then Call).  Returns the contact's id, or nil when the book has no such
-- number.
function L.gearCall(game, gear, name, noCall)
  local Phone = require("src.core.gen2.Phone")
  for _ = 1, 80 do
    if (gear.phoneScroll or 0) + (gear.phoneCursor or 0) == 0 then break end
    L.U.tap(game, "up"); L.U.wait(3)
  end
  local found
  for _ = 1, 80 do
    local id = gear:phoneSelection()
    if id ~= 0 and Phone.contactName(id, gear.trainers) == name then
      found = id
      break
    end
    local before = gear.phoneScroll + gear.phoneCursor
    L.U.tap(game, "down"); L.U.wait(3)
    if gear.phoneScroll + gear.phoneCursor == before then break end
  end
  if not found then return nil end
  if not noCall then
    L.U.tap(game, "a"); L.U.wait(6)
    L.U.tap(game, "a"); L.U.wait(6)
  end
  return found
end

-- The AGENDA (docs/dev/pokegear-agenda-plan.md): a row record's
-- one-line form ("Alpha: Route 30", ui/Agenda.lua's Agenda.text), and a
-- list of them joined with " / ".
local function agendaModule()
  local cart = L.cart(L.theGame())
  local path = cart and cart.path and (cart.path:gsub("[/\\]", ".")) .. ".runtime.ui.Agenda"
  local ok, Agenda = pcall(require, path or "cart.runtime.ui.Agenda")
  return ok and Agenda or require("cart.runtime.ui.Agenda")
end

function L.agendaText(row)
  if row == nil then return "nil" end
  return agendaModule().text(row)
end

function L.agendaTexts(rows)
  local out = {}
  for i, r in ipairs(rows or {}) do out[i] = L.agendaText(r) end
  return table.concat(out, " / ")
end

-- Opens the AGENDA's page `name` ("today", "you") on the Pokegear `gear`:
-- the card, then left or right until that page shows.  Returns whether it
-- did.
function L.agendaPage(game, gear, name)
  if not gear:switchCard("agenda") then return false end
  local Agenda = agendaModule()
  local want
  for i, p in ipairs(Agenda.PAGES) do if p == name then want = i end end
  if not want then return false end
  for _ = 1, #Agenda.PAGES do
    local at = gear.agendaPage or 1
    if at == want then break end
    L.U.tap(game, at < want and "right" or "left"); L.U.wait(6)
  end
  gear:drawPanel()
  return (gear.agendaPage or 1) == want
end

return L
