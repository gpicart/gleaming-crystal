-- Touch everything, the items slice (docs/dev/auto-audits-plan.md, PR 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/touchall.lua
--
-- From one save holding one of every item and a full party, each item is
-- used from the field PACK (USE, as A on its row), then given to the first
-- Pokemon when its submenu has GIVE.  Whatever opens is answered with A (the
-- first party slot, the first choice) until the PACK or the field is idle
-- again.  The save is put back before the next item.
--
-- Fails on an error (a pcall, or a line the engine printed as one) and on a
-- hang.  An item where nothing happened at all (no text, no screen, no change
-- to the save) is listed in touchall-items.tsv, with every item's outcome,
-- for a reading by hand: most of them are honest (an item Polished also
-- ignores), some are a missing effect.
--
--   TOUCH_ONLY=POTION,BICYCLE   just these items
--   TOUCH_GIVE=0                skip GIVE
--
-- TOUCH=scripts, the scripts slice: on each map, every person's (trainers
-- but), sign's and coord event's script, started from a cell beside it (a
-- coord event's straight on the VM), its waits answered by route.lua's
-- `through` (A, the first choice, battles fought).  The map's state is put
-- back before each.  Fails on an error, an unknown script command, a hang
-- and a text with a Lua value or a format in it.  touchall-scripts.tsv has
-- every outcome.
--
--   TOUCH_MAPS=ROUTE_29,...     just these maps
--   TOUCH_SHARD=2/4             every 4th map from the 2nd
--
-- Stand-ins, logged: the party, the bag, the warp to Route 29.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "touchall")
local Mon = require("src.battle.gen2.Mon")
local PackMenu = require("src.ui.gen2.PackMenu")
local MailCompose = require("src.ui.gen2.MailCompose")
local SaveSerializer = require("src.core.SaveSerializer")
local Save = require("src.core.gen2.Save")

local LIMIT = 1500 -- frames one item may take before it counts as a hang

local function only()
  local raw = os.getenv("TOUCH_ONLY")
  if not raw or raw == "" then return nil end
  local set = {}
  for id in raw:gmatch("[^,%s]+") do set[id] = true end
  return set
end

-- Everything the bag can hold, pocket by pocket, in a stable order.
-- An item whose pocket the PACK has no tab for is listed apart.
local function allItems(items, wanted)
  local pockets = {}
  for _, p in ipairs(PackMenu.POCKETS) do pockets[p.id] = true end
  local list, lost = {}, {}
  for id, def in pairs(items) do
    if type(def) == "table" and tostring(id):match("^[A-Z0-9_]+$") and (not wanted or wanted[id]) then
      local pocket = def.pocket or "ITEM"
      if pockets[pocket] then
        list[#list + 1] = { id = id, pocket = pocket }
      else
        lost[#lost + 1] = id .. " (" .. pocket .. ")"
      end
    end
  end
  table.sort(lost)
  table.sort(list, function(a, b)
    if a.pocket ~= b.pocket then return a.pocket < b.pocket end
    return tostring(a.id) < tostring(b.id)
  end)
  return list, lost
end

local function mv(id, pp) return { id = id, pp = pp or 10, maxPp = pp or 10 } end

-- Six Pokemon an item can act on: hurt and poisoned in front (heals, status
-- cures), an Eevee and a Pikachu (stones), a low level (candies, vitamins),
-- a fainted one (revives) and an Egg at the back.
local function party(data)
  local front = Mon.new(data, "QUILAVA", 20)
  front.moves = { mv("TACKLE", 35), mv("EMBER", 1), mv("SMOKESCREEN", 20), mv("QUICK_ATTACK", 30) }
  front.hp = 1
  front.item = nil
  front.status = "poison"
  local eevee = Mon.new(data, "EEVEE", 25)
  local pikachu = Mon.new(data, "PIKACHU", 25)
  local low = Mon.new(data, "SENTRET", 5)
  local fainted = Mon.new(data, "PIDGEY", 12)
  fainted.hp = 0
  local egg = Mon.new(data, "TOGEPI", 5)
  egg.isEgg = true
  return { front, eevee, pikachu, low, fainted, egg }
end

local function encode(game) return SaveSerializer.encode(game:snapshotSave()) end

local SCRIPT_LIMIT = 900 -- loops of P.through with nothing new before a script is a hang

-- P.stop for one script: true once SCRIPT_LIMIT loops went by with no new
-- line and no new screen (a long battle or a long scene is not a hang), or
-- after ten times that in all.  Calling it again after it fired says true.
local function staller(game)
  local idle, total, text, top, fired = 0, 0, nil, nil, false
  return function()
    if fired then return true end
    total = total + 1
    local world = game.world
    local nowText, nowTop = world and world.lastText, game.stack:top()
    if nowText ~= text or nowTop ~= top then
      text, top, idle = nowText, nowTop, 0
    else
      idle = idle + 1
    end
    fired = idle > SCRIPT_LIMIT or total > SCRIPT_LIMIT * 10
    return fired
  end
end
-- route.lua's settle with a limit: a map whose own script waits on what a
-- scripted arrival would have set up (the Battle Factory's hallway) would
-- hold `through` for its 30000 loops.  Answers whether the VM is still busy.
local function settle(game)
  local own = P.stop
  if own then
    P.settle(game)
  else
    P.stop = staller(game)
    P.settle(game)
    P.stop = nil
  end
  local vm = game.world and game.world.vm
  return vm and vm:running() or false
end

-- The save put back in place (game:continueGame on every item grows the
-- heap until the run is killed): the same save table, its fields replaced,
-- the flags and the scenes handed to the world, and a warp back to where it
-- was saved when the player moved (or always, with `rewarp`: a script moves
-- people the map load puts back).
local function restore(game, raw, rewarp)
  if game.stack and game.stack.clear then game.stack:clear() end
  local data = SaveSerializer.decode(raw)
  Save.migrate(data); Save.normalize(data)
  local save = game.save
  for k in pairs(save) do save[k] = nil end
  for k, v in pairs(data) do save[k] = v end
  local world = game.world
  if world.events and save.events then world.events:restore(save.events) end
  world.mapScenes = save.mapScenes or world.mapScenes
  if world.applyPlayerState then world:applyPlayerState(save.playerState) end
  local pos, p = save.position, world.player
  if pos and (rewarp or world.map.id ~= pos.map or p.cellX ~= pos.x or p.cellY ~= pos.y) then
    world:warpToMapId(pos.map, pos.x, pos.y, pos.facing)
    L.U.wait(10)
    settle(game)
  else
    p.facing = pos and pos.facing or p.facing
    L.U.wait(2)
  end
end

-- What the parts of the save an item may change look like, as one string.
local function fingerprint(game)
  local save = game.save
  local ok, s = pcall(SaveSerializer.encode, {
    inventory = save.inventory, party = save.party, player = save.player,
    flags = save.flags, cart = save.cart,
  })
  return ok and s or tostring(save)
end

local function stackHas(game, screen)
  for _, s in ipairs((game.stack and game.stack.states) or {}) do
    if s == screen then return true end
  end
  return false
end

local function worldIdle(world)
  for _, k in ipairs({ "_modScriptLock", "pendingTrainerBattle", "mapSetup", "textbox", "moveState", "choicebox",
    "fishing", "headbutt", "fieldMove", "flyAnim" }) do
    if world[k] ~= nil then return false end
  end
  local p = world.player
  if p and p.moving then return false end
  return not (world.vm and world.vm.running and world.vm:running())
end

-- "pack" or "field" when nothing is left to answer, else nil.
local function idleOn(game, pack, top, top0)
  local world = game.world
  if top == pack and not pack.message and not pack.qtyState and not pack.submenu then return "pack" end
  if not stackHas(game, pack) and (top == nil or top == top0 and top ~= pack) and worldIdle(world) then
    return "field"
  end
  if top == nil and worldIdle(world) then return "field" end
end

-- The lines Game2:say put up (a party list's refusal, a TM's "can't learn").
local SAID = {}

local function lineOf(v)
  if type(v) == "table" then v = table.concat(v.text and { tostring(v.text) } or v, " ") end
  return tostring(v):gsub("[\n\f\v\t]", " "):sub(1, 60)
end

-- One frame's look at what the use has done so far, into `seen`.
local function observe(game, pack, top, seen)
  local world = game.world
  if top ~= pack and top ~= nil and not seen.tops[top] then
    seen.tops[top] = true
    seen.screens = seen.screens + 1
  end
  if pack.message then
    seen.message = true
    seen.say = seen.say or lineOf(pack.message)
  end
  if #SAID > seen.said then
    seen.said = #SAID
    seen.texts = seen.texts + 1
    seen.say = seen.say or lineOf(SAID[seen.said])
  end
  -- A screen's own line (the party list's "Recovered 20 HP!").
  local line = top and top ~= pack and (top.itemResult or top.message)
  if line and line ~= seen.lastLine then
    seen.lastLine = line
    seen.texts = seen.texts + 1
  end
  if world.lastText ~= seen.lastText then
    seen.lastText = world.lastText
    seen.texts = seen.texts + 1
  end
end

-- The button for whatever is up: A, or B after a while (out of a menu that
-- would go round and round); on the mail keyboard (GIVE of a mail) a few
-- letters, then START, which puts the cursor on END.
local function button(top, frame)
  if top and getmetatable(top) == MailCompose and frame % 64 == 0 then return "start" end
  return frame > LIMIT / 2 and "b" or "a"
end

-- Runs `act` (which opens something over `pack`) and answers it until the
-- PACK or the field is idle.  Answers what was seen.
local function drive(game, pack, act)
  local seen = { texts = 0, screens = 0, frames = 0, tops = {}, said = #SAID, lastText = game.world.lastText }
  local suspects = #L.shared.suspect
  local ok, err = pcall(act)
  if not ok then seen.error = tostring(err) end
  local quiet, top0 = 0, game.stack:top()
  for frame = 1, LIMIT do
    seen.frames = frame
    local top = game.stack:top()
    observe(game, pack, top, seen)
    local where = idleOn(game, pack, top, top0)
    if where and frame > 2 then
      quiet = quiet + 1
      if quiet > 12 then
        seen.left = where
        break
      end
    else
      quiet = 0
      if frame % 8 == 0 then L.U.tap(game, button(top, frame)) end
    end
    L.U.wait(1)
  end
  if not seen.left then seen.hang = true end
  for i = suspects + 1, #L.shared.suspect do
    seen.error = seen.error or L.shared.suspect[i]
  end
  return seen
end

-- The START menu's PACK (Game2:pushStartMenuItem), on `id`'s row.
local function openPack(game, pocket, id)
  game:pushStartMenuItem("pack")
  local pack = game.stack:top()
  if getmetatable(pack) ~= PackMenu and not (pack and pack.useSelected) then return nil end
  for i, p in ipairs(PackMenu.POCKETS) do
    if p.id == pocket then pack.pocketIndex = i end
  end
  pack:rebuild()
  for i, row in ipairs(pack.rows or {}) do
    if row.id == id then pack.index = i end
  end
  if (pack.rows[pack.index] or {}).id ~= id then return nil end
  L.U.wait(4)
  return pack
end

local function outcome(seen, before, after)
  if seen.error then return "error" end
  if seen.hang then return "hang" end
  seen.changed = before ~= after
  if seen.texts > 0 or seen.message or seen.changed or seen.left == "field" then return "ok" end
  -- A screen came and went (a party list, say) and left nothing behind.
  if seen.screens > 0 then return "screen" end
  return "nothing"
end

local function describe(seen)
  return ("changed=%s texts=%d screens=%d message=%s left=%s frames=%d%s%s"):format(
    tostring(seen.changed or false), seen.texts, seen.screens,
    tostring(seen.message or false), tostring(seen.left), seen.frames,
    seen.say and (" said=" .. seen.say) or "",
    seen.error and (" error=" .. seen.error:gsub("[\t\n]", " ")) or "")
end

local function itemsSlice(game)
  local data, world = game.data, game.world
  local say = game.say
  game.say = function(self, text, ...)
    SAID[#SAID + 1] = text
    return say(self, text, ...)
  end
  local wanted = only()
  local list, lost = allItems(data.items, wanted)
  local pocketIds = {}
  for _, p in ipairs(PackMenu.POCKETS) do pocketIds[#pocketIds + 1] = p.id end
  L.say("the PACK's pockets: %s", table.concat(pocketIds, " "))
  if #lost > 0 then L.say("in no pocket: %s", table.concat(lost, ", ")) end
  for id in pairs(wanted or {}) do
    local def = data.items[id]
    if not def then L.say("TOUCH_ONLY: no item %s", id) end
    if def then L.say("TOUCH_ONLY: %s pocket %s", id, tostring(def.pocket)) end
  end
  L.check(#list > 0, "%d items to touch", #list)

  local save = game.save
  save.party = party(data)
  save.inventory = {}
  for _, it in ipairs(list) do save.inventory[it.id] = 1 end
  save.player.money = 100000
  L.say("stand-in: a party of six (hurt, poisoned, fainted, an Egg) and one of each of %d items", #list)
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  P.settle(game)
  L.say("stand-in: warped to Route 29 (%d,%d)", world.player.cellX, world.player.cellY)
  local base = encode(game)

  local give = os.getenv("TOUCH_GIVE") ~= "0"
  local tsv = io.open(L.out .. "/touchall-items.tsv", "w")
  tsv:write("item\tpocket\taction\toutcome\tdetail\n")
  local counts, bad = {}, {}
  local function record(it, action, result, seen)
    counts[result] = (counts[result] or 0) + 1
    tsv:write(("%s\t%s\t%s\t%s\t%s\n"):format(it.id, it.pocket, action, result, describe(seen)))
    tsv:flush()
    if result == "error" or result == "hang" then bad[#bad + 1] = it.id .. " " .. action .. ": " .. describe(seen) end
    if result ~= "ok" then L.say("%s %s: %s (%s)", action, it.id, result, describe(seen)) end
  end

  for n, it in ipairs(list) do
    restore(game, base)
    local pack = openPack(game, it.pocket, it.id)
    if not pack then
      record(it, "use", "error", { texts = 0, screens = 0, frames = 0, error = "not in the PACK" })
    else
      local before = fingerprint(game)
      local seen = drive(game, pack, function() pack:useSelected() end)
      record(it, "use", outcome(seen, before, fingerprint(game)), seen)
      if give then
        local rows = pack:submenuRows(it.id)
        local canGive = false
        for _, r in ipairs(rows) do canGive = canGive or r == "give" end
        if canGive then
          restore(game, base)
          pack = openPack(game, it.pocket, it.id)
          before = fingerprint(game)
          local row = pack.rows[pack.index]
          seen = drive(game, pack, function() pack:giveItem(row) end)
          local result = outcome(seen, before, fingerprint(game))
          if result ~= "error" and result ~= "hang" and (game.save.party[1] or {}).item ~= it.id then
            result = "notheld"
          end
          record(it, "give", result, seen)
        end
      end
    end
    if n % 25 == 0 then L.say("%d/%d items", n, #list) end
  end
  tsv:close()
  restore(game, base)
  local parts = {}
  for k, v in pairs(counts) do parts[#parts + 1] = k .. "=" .. v end
  table.sort(parts)
  L.say("outcomes: %s (touchall-items.tsv)", table.concat(parts, " "))
  for _, line in ipairs(bad) do L.say("bad: %s", line) end
  L.check(#bad == 0, "no item errors or hangs (%d)", #bad)
  return "every item used and given"
end

-- ------------------------------------------------------------ the scripts

local SCREEN_PATIENCE = 40 -- loops a screen may stay on top before B

-- A screen a script opened and `through` has no answer for (a mart, the
-- Battle Tower's menu, a PC, the Unown puzzle): B and START once it has sat
-- on top a while.  A battle
-- is `through`'s own.
local function leaver()
  local last, count = nil, 0
  return function(top)
    if not top or type(top.battle) == "table" then
      last, count = nil, 0
      return nil
    end
    if top ~= last then last, count = top, 0 end
    count = count + 1
    -- B leaves most; START leaves the Unown puzzle.
    if count > SCREEN_PATIENCE and count % 4 == 0 then return count % 8 == 0 and "start" or "b" end
  end
end

-- After a hang: whatever was left up is dropped and the VM let go, so the
-- next script does not start behind it.
local function unstick(game)
  if game.stack and game.stack.clear then game.stack:clear() end
  local world = game.world
  local vm = world and world.vm
  if vm then vm.busy, vm.co, vm.pending, vm.waitLeft = false, nil, nil, nil end
  if world then
    world._modScriptLock, world.textbox, world.choicebox, world.moveState = nil, nil, nil, nil
  end
end

-- A text no script should print: a Lua value or a format left in it.
local BAD_TEXT = { "table: 0x", "function: 0x", "%%[sd]", "%f[%w]nil%f[%W]" }
local function badText(text)
  for _, pat in ipairs(BAD_TEXT) do
    if text:find(pat) then return pat end
  end
end

-- Maps whose arrival starts a battle the slice cannot end: their own drivers
-- (tower.lua, factory.lua) walk them in.  TOUCH_MAPS still
-- reaches them.
local ELSEWHERE = { BATTLE_TOWER_BATTLE_ROOM = true, BATTLE_FACTORY_BATTLE_ROOM = true }

local function mapList(maps)
  local raw, list = os.getenv("TOUCH_MAPS"), {}
  local set
  if raw and raw ~= "" then
    set = {}
    for id in raw:gmatch("[^,%s]+") do set[id] = true end
  end
  for id, def in pairs(maps) do
    if type(def) == "table" and (set and set[id] or not set and not ELSEWHERE[id]) then list[#list + 1] = id end
  end
  table.sort(list)
  -- TOUCH_SHARD=i/n: every n-th map from the i-th, to split a long run.
  local i, n = (os.getenv("TOUCH_SHARD") or ""):match("^(%d+)/(%d+)$")
  if i then
    local out = {}
    for k, id in ipairs(list) do
      if (k - 1) % tonumber(n) == tonumber(i) - 1 then out[#out + 1] = id end
    end
    list = out
  end
  return list
end

local DIRS = { { 0, 1, "up" }, { 0, -1, "down" }, { 1, 0, "left" }, { -1, 0, "right" } }

-- A free cell beside (x, y) and the way it faces (x, y), or nil.
local function beside(world, x, y)
  for _, d in ipairs(DIRS) do
    local nx, ny = x + d[1], y + d[2]
    if world.map:isWalkableCell(nx, ny) and not world:npcAt(nx, ny) then return nx, ny, d[3] end
  end
end

-- Any free cell of the map, to stand on while a coord event's script runs.
local function anyCell(world)
  local map = world.map
  for cy = 0, map.heightCells - 1 do
    for cx = 0, map.widthCells - 1 do
      if map:isWalkableCell(cx, cy) and not world:npcAt(cx, cy) then return cx, cy end
    end
  end
end

-- What a map has to touch: its people (not trainers, whose battles the
-- story drivers fight), its signs and its coord events.
local function targets(world)
  local list, trainers = {}, 0
  for i, npc in ipairs(world.npcs or {}) do
    local def = npc.def or {}
    if npc.hidden then -- luacheck: ignore 542
    elseif def.trainer then
      trainers = trainers + 1
    elseif def.scriptKey or def.itemball or def.runtime then
      list[#list + 1] = { kind = "npc", index = i, x = npc.cellX, y = npc.cellY,
        key = tostring(def.scriptKey or (def.itemball and "itemball") or "runtime") }
    end
  end
  for i, ev in ipairs(world.map.def.bgEvents or {}) do
    if ev.scriptKey or ev.onTalk then
      list[#list + 1] = { kind = "sign", index = i, x = ev.x, y = ev.y, key = tostring(ev.scriptKey or "onTalk"),
        facing = ev.kind }
    end
  end
  for i, ev in ipairs(world.map.def.coordEvents or {}) do
    if ev.scriptKey then
      list[#list + 1] = { kind = "coord", index = i, x = ev.x, y = ev.y, key = tostring(ev.scriptKey) }
    end
  end
  return list, trainers
end

local BG_FACING = { [1] = "up", [2] = "down", [3] = "right", [4] = "left" }

-- Starts one target's script the way the game does, from a cell beside it.
local function start(game, t)
  local world = game.world
  if t.kind == "coord" then
    local x, y = t.x, t.y
    if not world.map:isWalkableCell(x, y) then x, y = anyCell(world) end
    if not x then return false, "no cell" end
    world:warpToMapId(world.map.id, x, y, "down")
    L.U.wait(10)
    return world.vm:start(world.map.def.coordEvents[t.index].scriptKey) or world.vm:running(), "vm busy"
  end
  local nx, ny, face = beside(world, t.x, t.y)
  if t.kind == "sign" and BG_FACING[t.facing] then
    -- A sign read from one side only: stand on that side.
    local want = BG_FACING[t.facing]
    for _, d in ipairs(DIRS) do
      if d[3] == want then nx, ny, face = t.x + d[1], t.y + d[2], want end
    end
  end
  if not nx then return false, "no free cell beside it" end
  world:warpToMapId(world.map.id, nx, ny, face)
  L.U.wait(10)
  world = game.world
  world.player.facing = face
  if t.kind == "npc" then
    local npc = world.npcs[t.index]
    if not npc or npc.hidden then return false, "gone after the warp" end
    return world:talkObject(npc, npc.cellX, npc.cellY), "nothing to start"
  end
  return world:interactTile(t.x, t.y), "nothing to start"
end

local function unknownOps(world)
  local n = 0
  for _, c in pairs((world.vm and world.vm.unknownOps) or {}) do n = n + (tonumber(c) or 1) end
  return n
end

-- One target's script, started and answered: its outcome and a detail.
local function touchOne(game, mapId, t)
  local suspects = #L.shared.suspect
  local ops = unknownOps(game.world)
  game.world.lastText = nil
  local okStart, started, why = pcall(start, game, t)
  if not okStart then return "error", started end
  if not started then return "skip", why end
  local stalled = staller(game)
  P.stop = stalled
  P.input = leaver()
  local okRun, pages = pcall(P.through, game, mapId .. " " .. t.kind .. "#" .. t.index, false)
  P.stop, P.input = nil, nil
  if not okRun then return "error", pages end
  if #L.shared.suspect > suspects then return "error", L.shared.suspect[suspects + 1] end
  if game.world and unknownOps(game.world) > ops then return "error", "an unknown script command" end
  if stalled() then
    local state = L.worldState()
    unstick(game)
    return "hang", state
  end
  for _, page in ipairs(pages or {}) do
    local pat = badText(page)
    if pat then return "badtext", pat .. ": " .. page end
  end
  -- A person or a sign that said nothing at all, for a reading.
  return #(pages or {}) == 0 and "silent" or "ok", #(pages or {}) .. " pages"
end

local function scriptsSlice(game)
  local data = game.data
  local maps = mapList(data.gen2Maps)
  L.check(#maps > 0, "%d maps to touch", #maps)
  -- A party that wins the battles a script starts (a Sudowoodo, a Snorlax).
  local strong = {}
  for _, sp in ipairs({ "TYPHLOSION", "FERALIGATR", "MEGANIUM", "AMPHAROS", "TYRANITAR", "DRAGONITE" }) do
    strong[#strong + 1] = Mon.new(data, sp, 100)
  end
  game.save.party = strong
  game.save.player.money = 999999
  L.say("stand-in: a party of six at L100 and 999999 money")
  local base = encode(game)
  local tsv = io.open(L.out .. "/touchall-scripts.tsv", "w")
  tsv:write("map\tkind\tindex\tx\ty\tscript\toutcome\tdetail\n")
  local counts, bad, trainersSkipped = {}, {}, 0
  local function record(map, t, result, detail)
    counts[result] = (counts[result] or 0) + 1
    detail = tostring(detail or ""):gsub("[\t\n]", " ")
    tsv:write(("%s\t%s\t%d\t%d\t%d\t%s\t%s\t%s\n"):format(map, t.kind, t.index, t.x, t.y, t.key, result, detail))
    tsv:flush()
    if result == "error" or result == "hang" or result == "badtext" then
      bad[#bad + 1] = ("%s %s#%d %s: %s %s"):format(map, t.kind, t.index, t.key, result, detail)
      L.say("%s %s#%d (%s): %s %s", map, t.kind, t.index, t.key, result, detail)
    end
  end

  for m, mapId in ipairs(maps) do
    restore(game, base, true)
    local ok = pcall(game.world.warpToMapId, game.world, mapId, 1, 1, "down")
    local held = ok and settle(game)
    if held then
      -- Not this audit's to judge: the map is reached here by a warp, not
      -- the way its own arrival script expects (Morty away, a scene that
      -- needs the story's state).  Its people wait for a story save.
      record(mapId, { kind = "map", index = 0, x = 0, y = 0, key = "-" }, "arrival", L.worldState())
      unstick(game)
    elseif not ok or game.world.map.id ~= mapId then
      record(mapId, { kind = "map", index = 0, x = 0, y = 0, key = "-" }, "skip", "the warp did not land")
    else
      local list, trainers = targets(game.world)
      trainersSkipped = trainersSkipped + trainers
      local mapBase = encode(game)
      for _, t in ipairs(list) do
        restore(game, mapBase, true)
        record(mapId, t, touchOne(game, mapId, t))
        local vm = game.world and game.world.vm
        if vm and vm:running() then unstick(game) end
      end
    end
    -- Each map load leaves LOVE images behind until their finalizers run.
    collectgarbage("collect")
    if m % 10 == 0 then L.say("%d/%d maps (%d MB of Lua heap)", m, #maps, collectgarbage("count") / 1024) end
  end
  tsv:close()
  restore(game, base)
  local parts = {}
  for k, v in pairs(counts) do parts[#parts + 1] = k .. "=" .. v end
  table.sort(parts)
  L.say("outcomes: %s, %d trainers left to the story drivers (touchall-scripts.tsv)",
    table.concat(parts, " "), trainersSkipped)
  L.check(#bad == 0, "no script errors, hangs or broken texts (%d)", #bad)
  return "every person's, sign's and coord event's script run"
end

return function(game)
  local slice = os.getenv("TOUCH") or "items"
  L.open(slice == "scripts" and "touchall-scripts" or "touchall")
  L.game = game
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local said = (slice == "scripts" and scriptsSlice or itemsSlice)(game)
  L.pass(said)
end
