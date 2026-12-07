-- The cart's own scenes name the engine's species index (`engineSpecies`),
-- and ScriptLink leaves it alone.  Polished's script operands are its own
-- species numbers and are renumbered through the name; read that way, an
-- engine index past Crystal's 251 is another species (gpicart 2026-12-04: the
-- garden pen's Munchlax fought as a Happiny).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ScriptLink = dofile("cart/runtime/ScriptLink.lua")
local Pen = require("cart.runtime.GardenPen")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A clash as the real tables have it: the engine's Munchlax index is
-- Polished's number for Happiny.
local engine = { MUNCHLAX = { index = 300 }, HAPPINY = { index = 296 }, TOGEPI = { index = 175 } }
local polished = { MUNCHLAX = { index = 304 }, HAPPINY = { index = 300 }, TOGEPI = { index = 175 } }
local ran = {}
local ctx = { vm = {} }
local function next(_, op, args, cmd) ran[#ran + 1] = { op = op, args = args, cmd = cmd } end
local link = ScriptLink.new({
  period = function() return "DAY" end,
  world = function() return nil end,
  pokemon = function() return engine end,
  polishedPokemon = polished,
  note = function() end,
})

-- 1. A Polished script operand is renumbered (as before).
link.call(next, ctx, "loadwildmon", { 304, 20 }, { op = "loadwildmon", species = 304, level = 20, args = { 304, 20 } })
eq(ran[1].cmd.species, 300, "Polished's Munchlax (304) loads the engine's Munchlax (300)")
link.call(next, ctx, "cry", { 300 }, { op = "cry", id = 300, species = 300, args = { 300 } })
eq(ran[2].cmd.id, 296, "a Polished 300 is Happiny's cry")

-- 2. An engine index the cart names is kept.
ran = {}
link.call(next, ctx, "loadwildmon", { 300, 20 },
  { op = "loadwildmon", species = 300, level = 20, args = { 300, 20 }, engineSpecies = true })
eq(ran[1].cmd.species, 300, "the engine's Munchlax stays Munchlax")
link.call(next, ctx, "cry", { 300 }, { op = "cry", id = 300, species = 300, args = { 300 }, engineSpecies = true })
eq(ran[2].cmd.id, 300, "and cries as Munchlax")

-- 3. The pen's scene marks both rows, through the real link.
local save = { gleamingHouse = { owned = true, plots = {} } }
local pen = Pen.record(save)
pen.visitors = { { id = 1, cell = 1, species = "MUNCHLAX", level = 20 } }
ran = {}
local vm = { showRaw = function() end }
Pen.scene(vm, function(op, row)
  row.op = op
  if op == "startbattle" then vm.battleOutcome = "run" end
  return link.call(next, ctx, op, row.args or {}, row)
end, {
  save = save, perfect = 3,
  speciesIndex = function(id) return engine[id] and engine[id].index end,
  speciesName = function(id) return id end,
}, 1)
local load, cry
for _, r in ipairs(ran) do
  if r.op == "loadwildmon" then load = r.cmd end
  if r.op == "cry" then cry = r.cmd end
end
eq(load and load.species, 300, "the pen's Munchlax is fought as Munchlax")
eq(cry and cry.id, 300, "and its cry is Munchlax's")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
