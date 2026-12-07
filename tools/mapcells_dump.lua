-- Each region's coverage table (cart/runtime/ui/MapCells.lua) as a text
-- grid, one character a square, with its legend and its stacks: how the
-- overrides are written and reviewed (docs/dev/pokegear-free-cursor-plan.md).
--
--   luajit tools/mapcells_dump.lua CACHE [REGION] [--raw]
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated).  REGION is johto, kanto or orange
-- (all three when left out).  --raw leaves MapCells.OVERRIDES out, to see
-- the fill alone.  '.' is land or sea, '?' a drawn square nobody reaches,
-- '*' after a character a square with several places.
package.path = "./?.lua;./?/init.lua;" .. package.path

local MapCells = require("cart.runtime.ui.MapCells")

local cache, region, raw = nil, nil, false
for _, a in ipairs(arg) do
  if a == "--raw" then raw = true
  elseif not cache then cache = a
  else region = a end
end
if not cache then
  io.stderr:write("usage: luajit tools/mapcells_dump.lua CACHE [REGION] [--raw]\n")
  os.exit(2)
end
local function load(name)
  for _, dir in ipairs({ cache .. "/data/generated/", cache .. "/" }) do
    local f = io.open(dir .. name .. ".lua")
    if f then
      f:close()
      return dofile(dir .. name .. ".lua")
    end
  end
  error("no " .. name .. ".lua in " .. cache)
end
local ui, landmarks = load("pokegear_ui"), load("landmarks")
local entries = landmarks.landmarks
local function index(key) return entries[key] and entries[key].index end

-- The ranges PG.limits gives (the Hall of Fame on, everything shown).
local RANGES = {
  johto = { index("NEW_BARK_TOWN"), index("SILVER_CAVE") },
  kanto = { index("PALLET_TOWN"), index("ROUTE_28") },
  orange = { index("SHAMOUTI_ISLAND"), index("FARAWAY_ISLAND") },
}

local saved = MapCells.OVERRIDES
if raw then MapCells.OVERRIDES = { johto = {}, kanto = {}, orange = {} } end
for _, r in ipairs({ "johto", "kanto", "orange" }) do
  if not region or region == r then
    local range = RANGES[r]
    local t = MapCells.forRegion(ui, entries, r, range[1], range[2])
    local order = {}
    for key, e in pairs(entries) do
      if e.index >= range[1] and e.index <= range[2] then order[#order + 1] = key end
    end
    table.sort(order, function(a, b) return entries[a].index < entries[b].index end)
    local grid, legend = MapCells.dump(ui.maps[r], t, order)
    print(("== %s%s"):format(r, raw and " (no overrides)" or ""))
    print(grid)
    print(legend)
    print()
  end
end
MapCells.OVERRIDES = saved
