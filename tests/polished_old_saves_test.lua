-- Phase 32, PR 4: saves written by earlier versions of the cart load in
-- today's.  Each fixture in tests/fixtures/old_saves/ is a save as the
-- cart wrote it at the close of an earlier phase (made by that version's
-- own story drivers, see tests/fixtures/old_saves/README.md).  Each one
-- goes through the real load path (decode, migrate, normalize, validate),
-- must quarantine nothing beyond ALLOWED, must pass the drivers' sanity
-- check, and must survive the round trip.  No LOVE, no ROM.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
if not rawget(_G, "love") then
  local ok = pcall(require, "tests.love_stub")
  if not ok then rawset(_G, "love", { filesystem = {}, math = { random = math.random } }) end
end

local C = dofile("cart/tests/drivers/checks.lua")
local SaveSerializer = require("src.core.SaveSerializer")
local Save = require("src.core.gen2.Save")
-- The cart's boot gives Save its event bytes before any load (Boot.lua).
local Boot = dofile("cart/runtime/Boot.lua")
Boot.apply({ game = {}, hooks = { wrap = function() end } })

local DIR = "tests/fixtures/old_saves"
-- What a load may quarantine from an old save, by fixture and report key,
-- with the reason.  Empty: nothing is known to be dropped.
local ALLOWED = {}

local checks = require("tests.polished_harness").new()
local check = checks.check

local function list()
  local out = {}
  local p = io.popen('ls "' .. DIR .. '"/*.save 2>/dev/null')
  if p then
    for line in p:lines() do out[#out + 1] = line end
    p:close()
  end
  table.sort(out)
  return out
end

-- The species, moves and items the saves name are checked against the
-- game's data only when a Polished cache is given; without one, any name
-- is accepted (the shape is still checked).
local data
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache and cache ~= "" then
  local function load(name)
    local ok, t = pcall(dofile, cache .. "/data/generated/" .. name .. ".lua")
    return ok and type(t) == "table" and t or nil
  end
  local pokemon, moves, polishedItems = load("pokemon"), load("moves"), load("items")
  -- The items as the game registers them (Items.apply): items.lua keeps
  -- the key items, the TMs and HMs and the candies in their own tables,
  -- which a lookup by id at the top level misses (phase 37, PR 1).
  local items
  if polishedItems then
    items = {}
    local Items = dofile("cart/runtime/Items.lua")
    for _, row in ipairs(Items.records(polishedItems, load("marts"), function() return nil end)) do
      items[row.id] = row.record
    end
  end
  if pokemon then
    data = { pokemon = pokemon.species or pokemon, moves = moves and (moves.moves or moves), items = items }
  end
end
if not data then
  local any = setmetatable({}, { __index = function() return true end })
  data = { pokemon = any }
end

local files = list()
check(#files >= 6, ("at least six fixtures (%d)"):format(#files))
for _, path in ipairs(files) do
  local name = path:match("([^/]+)%.save$")
  local f = assert(io.open(path, "r"))
  local raw = f:read("*a")
  f:close()
  local save, err = SaveSerializer.decode(raw)
  check(type(save) == "table", name .. ": decodes (" .. tostring(err) .. ")")
  if type(save) == "table" then
    local report
    local ok, e = pcall(function()
      Save.migrate(save)
      Save.normalize(save)
      report = Save.validate(save)
    end)
    check(ok, name .. ": migrates, normalizes and validates (" .. tostring(e) .. ")")
    local dropped = {}
    for key, rows in pairs(report or {}) do
      if type(rows) == "table" and #rows > 0 and not (ALLOWED[name] and ALLOWED[name][key]) then
        dropped[#dropped + 1] = ("%d %s"):format(#rows, key)
      end
    end
    table.sort(dropped)
    check(#dropped == 0, name .. ": nothing quarantined (" .. table.concat(dropped, ", ") .. ")")
    local sane, why = C.sanity(save, data)
    check(sane, name .. ": sane (" .. table.concat(why or {}, "; ") .. ")")
    local round, rwhy = C.roundTrip(save)
    check(round, name .. ": round trip (" .. table.concat(rwhy or {}, "; ") .. ")")
    print(("%s: %s"):format(name, C.summary(save)))
  end
end

print(("old saves: %d/%d"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
