-- Phase 10, PR 3: Clair's gym, the Dragon's Den and the Shrine.  The
-- gym's 2F stone table read from its MAPCALLBACK_STONETABLE (ScriptLink.lua,
-- PR 2's reader, on the gym's three rows), and `givepoke`'s special move
-- (Script_givepoke's wCurPlayerMove: the Shrine's Dratini and Extreme Speed),
-- which the engine's givepoke has no operand for.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ScriptLink = dofile("cart/runtime/ScriptLink.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- 1. BlackthornGym2F's table: `stonetable 5, BLACKTHORNGYM2F_BOULDER1, ...`
-- and two more; the boulders are the map's objects 1-3 (2-4 in the cart).
local world = {
  map = { id = "BLACKTHORN_GYM_2F" },
  scripts = { BlackthornGym2FBoulders = { { op = "usestonetable", stones = {
    { warp = 5, object = 1, scriptKey = "BlackthornGym2FBoulders_Disappear4" },
    { warp = 3, object = 2, scriptKey = "BlackthornGym2FBoulders_Disappear5" },
    { warp = 4, object = 3, scriptKey = "BlackthornGym2FBoulders_Disappear6" },
  } }, { op = "endcallback" } } },
  mapCallbackScript = function(_, kind)
    if kind == "MAPCALLBACK_STONETABLE" then return "BlackthornGym2FBoulders" end
  end,
}
local entry = ScriptLink.stoneTableEntry(world, 2)
eq(entry and #entry.rows, 3, "the gym's three boulders")
eq(entry and entry.rows[1].warp, 5, "the first falls through the hole at warp 5 (8,3)")
eq(entry and entry.rows[1].object, 2, "as the cart's object 2")
eq(entry and entry.rows[2].warp, 3, "the second through warp 3 (2,5)")
eq(entry and entry.rows[3].object, 4, "the third is the cart's object 4")
eq(entry and entry.rows[3].script, "BlackthornGym2FBoulders_Disappear6", "with its fall script")

-- 2. GivePoke's special move: the first empty slot, else over the first.
local mon = { moves = { { id = "WRAP", pp = 20, maxPp = 20 }, { id = "LEER", pp = 30, maxPp = 30 } } }
eq(ScriptLink.addSpecialMove(mon, "EXTREMESPEED", 5), 3, "a free slot takes it")
eq(mon.moves[3].id, "EXTREMESPEED", "Extreme Speed in slot 3")
eq(mon.moves[3].pp, 5, "with its PP")
eq(mon.moves[1].id, "WRAP", "the others stay")
local full = { moves = { { id = "WRAP" }, { id = "LEER" }, { id = "THUNDER_WAVE" }, { id = "AQUA_JET" } } }
eq(ScriptLink.addSpecialMove(full, "EXTREMESPEED", 5), 1, "four moves: over the first (.move_loop falls through)")
eq(full.moves[1].id, "EXTREMESPEED", "Extreme Speed in slot 1")
eq(full.moves[4].id, "AQUA_JET", "the last stays")
local none = {}
eq(ScriptLink.addSpecialMove(none, "EXTREMESPEED", 5), 1, "no moves at all: slot 1")

-- 3. `givepoke DRATINI, PLAIN_FORM, 15, SITRUS_BERRY, ULTRA_BALL, EXTREMESPEED`
-- through the link: the engine's givepoke adds the mon, the link the move.
local save = { party = {} }
local game = { save = save }
local fakeWorld = { game = game }
local ran = {}
local function next(_, op, _args, cmd)
  ran[#ran + 1] = { op = op, cmd = cmd }
  if op == "givepoke" then
    save.party[#save.party + 1] = { species = "DRATINI", level = cmd.level,
      moves = { { id = "WRAP" }, { id = "LEER" }, { id = "THUNDER_WAVE" }, { id = "AQUA_JET" } } }
  end
end
local notes = {}
local link = ScriptLink.new({
  period = function() return "DAY" end,
  world = function() return fakeWorld end,
  items = { GOLD_BERRY = { index = 0x53 } },
  engineItems = function() return { GOLD_BERRY = { index = 0x53 } } end,
  itemNumbering = { regular = { [0x21] = "GOLD_BERRY" }, key = {}, machine = {} },
  pokemon = function() return { DRATINI = { index = 147 } } end,
  polishedPokemon = { DRATINI = { index = 147 } },
  moves = function() return { EXTREMESPEED = { pp = 5 } } end,
  moveOrder = { [245] = "EXTREMESPEED" },
  note = function(fmt, ...) notes[#notes + 1] = fmt:format(...) end,
})
local vm = { scriptVar = 0 }
link.call(next, { vm = vm }, "givepoke", {}, { op = "givepoke", species = 147, level = 15, item = 0x21, move = 245, args = {} })
local dratini = save.party[1]
eq(dratini and dratini.moves[1].id, "EXTREMESPEED", "the Shrine's Dratini knows Extreme Speed")
eq(dratini and dratini.moves[1].pp, 5, "at full PP")
eq(vm.scriptVar, 1, "into the party: 1 in the script variable")
link.call(next, { vm = vm }, "givepoke", {}, { op = "givepoke", species = 147, level = 15, item = 0, move = 0, args = {} })
eq(save.party[2].moves[1].id, "WRAP", "no special move: the mon's own")
link.call(next, { vm = vm }, "givepoke", {}, { op = "givepoke", species = 147, level = 15, item = 0, move = 9, args = {} })
eq(#notes > 0 and notes[#notes]:find("not in the engine", 1, true) ~= nil, true, "a move the engine lacks is a note")

print(("polished_cart_blackthorn_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
