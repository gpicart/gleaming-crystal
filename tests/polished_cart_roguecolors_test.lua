-- The colours of Trial Isle's buildings (cart/runtime/rogue/Colors.lua).
local Colors = require("cart.runtime.rogue.Colors")

local pass, total = 0, 0
local function eq(got, want, name)
  total = total + 1
  if got == want then pass = pass + 1 return end
  print(("FAIL %s: %s, not %s"):format(name, tostring(got), tostring(want)))
end

-- Two special palettes (slots 3 and 4: the grass and the next one) for each
-- time of day; a palette is told by its text.
local function sets(tag)
  local out = {}
  for _, period in ipairs(Colors.PERIODS) do out[period] = { tag .. period .. "3", tag .. period .. "4" } end
  return out
end
local source = sets("")
source.overcast = sets("wet ")
local PAL = { roofSlot = 7, special = { { selector = "map", group = 16, map = 2, source = "Plateau", first = 3 } },
  specialSources = { Plateau = source } }
local PLATEAU = { group = 16, map = 2 }
local PASTE = { toX = 14, toY = 5, w = 6, h = 3 }

local isle = { group = 1, map = 1 }
eq(Colors.dress(isle, PLATEAU, PASTE, PAL), 2, "the roof and one palette: the grass stays the isle's")
local roof, wall = isle.cartSwaps[1], isle.cartSwaps[2]
eq(roof.palette, 6, "the roof's palette, from 0")
eq(roof.inside.roof, 16, "wears the Plateau's group's roof")
eq(wall.palette, 3, "the wall's palette, from 0")
eq(table.concat(wall.inside.palettes, ","), "MORN4,DAY4,NITE4,EVE4,wet MORN4,wet DAY4,wet NITE4,wet EVE4",
  "by the time of day, then under a gray sky")
eq(wall.x[1] .. "-" .. wall.x[2] .. " " .. wall.y[1] .. "-" .. wall.y[2], "28-40 10-16", "the paste's cells")

Colors.dress(isle, PLATEAU, { toX = 14, toY = 9, w = 6, h = 3 }, PAL)
eq(#isle.cartSwaps, 4, "the second building adds its own")
eq(Colors.dress({}, { group = 3, map = 3 }, PASTE, PAL), 0, "a source with no colours of its own")
eq(Colors.dress(nil, PLATEAU, PASTE, PAL), 0, "no isle")

print(("%d/%d passed"):format(pass, total))
if pass ~= total then os.exit(1) end
