-- Papermon's map in 3D on Polished's maps (cart/runtime/compat/PapermonMaps.lua
-- and compat/papermon/, docs/dev/papermon.md): the edits, all or nothing, on a
-- stand-in of its loader.  With PAPERMON_DIR=<its mods/papermon>, also that
-- every edit fits that copy.
package.path = "./?.lua;./?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local Maps = require("cart.runtime.compat.PapermonMaps")
local edits = require("cart.runtime.compat.papermon.edits")

local function slurp(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end
local function ours(file) return slurp("cart/" .. file) end

-- ------------------------------------------------------------ the edits

eq(Maps.edited("a\nb\nc\n", { { "a\n", "A\n" }, { "c\n", "C\n" } }), "A\nb\nC\n", "two lines changed")
local text, at = Maps.edited("a\nb\n", { { "a\n", "A\n" }, { "z\n", "Z\n" } })
eq(text, nil, "a missing line stops it")
eq(at, 2, "and says which")
eq(Maps.edited("a\na\n", { { "a\n", "A\n" } }), nil, "a line found twice is not a place")
eq(Maps.edited("b\na\n", { { "a\n", "A\n" }, { "b\n", "B\n" } }), nil, "out of order is another version")

-- A Papermon module that has just the lines the edits look for.
local function standIn(name)
  local lines = {}
  for _, pair in ipairs(edits[name]) do lines[#lines + 1] = pair[1] end
  return table.concat(lines, "-- between\n")
end
local function theirs(file)
  local name = file:gsub("%.lua$", "")
  return edits[name] and standIn(name)
end

-- ------------------------------------------------------------ the loader

-- Papermon's main.lua, as far as the cart reaches into it.
local function fakePapermon(read)
  local mod = { read = function(_, file) return read(file) end }
  local imports, released = {}, 0
  local function module(name)
    imports[name] = imports[name] or mod:read(name .. ".lua")
    return imports[name]
  end
  local function johto(ctx) return module("johto"), ctx end
  local function crystal(ctx) return johto(ctx) end
  imports.johto = { disposeField = function(release) release({ release = function() released = released + 1 end }) end }
  return { draw = function(ctx) return crystal(ctx) end, imports = imports, module = module,
    released = function() return released end }
end
local cart = { read = function(_, file) return ours(file) end }

local fake = fakePapermon(theirs)
eq(Maps.loader(fake.draw), fake.module, "its loader, from what it draws")
eq(Maps.attach(fake.draw, cart), true, "attached")
eq(next(fake.imports), nil, "what it had read is forgotten")
eq(fake.released(), 1, "and let go")
eq(fake.module("crystal_rooms"), Maps.edited(standIn("crystal_rooms"), edits.crystal_rooms), "its module, edited")
for _, name in ipairs(Maps.MODULES) do
  eq(fake.module(name), ours(Maps.FOLDER .. name .. ".lua"), name .. " is the cart's")
end

local older = fakePapermon(function(file) return file == "crystal_land.lua" and "-- another\n" or theirs(file) end)
local kept = older.imports.johto
local ok, why = Maps.attach(older.draw, cart)
eq(ok, nil, "another version is left alone")
eq(why, "crystal_land.lua is another version's (edit 1)", "and named")
eq(older.imports.johto, kept, "with what it had read")
eq(Maps.attach(function() end, cart), nil, "no loader, nothing done")

-- ------------------------------------------------------------ the cart's modules

for _, name in ipairs(Maps.MODULES) do
  eq(type(loadstring(ours(Maps.FOLDER .. name .. ".lua"))), "function", name .. " compiles")
end
local kinds, unknown = {}, 0
for kind in slurp("cart/" .. Maps.FOLDER .. "gleaming_facades.lua"):gmatch("[%w_]+") do kinds[kind] = true end
local buildings = dofile("cart/" .. Maps.FOLDER .. "gleaming_buildings.lua")
local count = 0
for _, list in pairs(buildings) do
  for _, b in ipairs(list) do
    count = count + 1
    if not kinds[b[6]] then unknown = unknown + 1 end
  end
end
eq(count, 354, "Polished's buildings")
eq(unknown, 0, "each of a kind it can draw")

-- What Papermon's own modules give ours, as far as these two ask.
local stubs = { mesh = { indoorRise = 0.6, indoorDepth = 0.8 } }
local function run(name)
  local chunk = assert(loadstring(ours(Maps.FOLDER .. name .. ".lua"), name))
  return chunk({}, function(other) return stubs[other] or {} end)
end

-- People are drawn without the tiles the game paints over them.
local Gleaming = run("gleaming")
local painted, seen = 0, nil
local world = setmetatable({}, { __index = {
  drawBgPriorityOver = function() painted = painted + 1 end,
  drawPeople = function(self, scale) seen = scale; self:drawBgPriorityOver() end,
} })
Gleaming.people(world, 2, function() end)
eq(seen, 2, "the people are drawn")
eq(painted, 0, "with nothing painted over them")
world:drawBgPriorityOver()
eq(painted, 1, "and the 2D paints again afterwards")
world.drawPeople = function() error("stop", 0) end
eq(select(2, pcall(Gleaming.people, world, 1)), "stop", "an error goes on up")
eq(rawget(world, "drawBgPriorityOver"), nil, "and leaves nothing behind")

-- A shrine's gate: its beam and its posts are its own, the path is not.
local field = { w = 12, h = 8, g = { w = 6 }, tile = function(x, z) return x == 2 and z == 0 and 90015 or 0 end }
local claims, items = 0, {}
run("gleaming_props").gates(field, function(_, _, w, h) claims = claims + w * h return true end,
  function(o) items[#items + 1] = o end)
eq(#items, 1, "one gate")
eq(items[1] and items[1].foot, 48, "standing on the third row of cells")
eq(claims, 28, "sixteen tiles of beam, twelve of posts")
eq(field.path[2] and field.path[3] and not field.path[1], true, "the path goes on under it")

local dir = os.getenv("PAPERMON_DIR")
if dir then
  local sources, missing = Maps.sources(function(file) return slurp(dir .. "/" .. file) end, ours)
  eq(missing, nil, "every edit fits " .. dir)
  for file, source in pairs(sources or {}) do
    eq(type(loadstring(source, file)), "function", file .. " compiles edited")
  end
end

print(("polished_cart_papermonmaps_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
