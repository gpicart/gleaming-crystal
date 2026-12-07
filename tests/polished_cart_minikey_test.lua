-- The minis' cut-out (cart/runtime/ui/MiniKey.lua): the mask keeps the
-- white inside a mini opaque (Togekiss's face on the summary's dark
-- header), and without a mask only the white reached from the frame's edge
-- is cleared.  Without LOVE; with POKEPORT_POLISHED_CACHE it also checks
-- every mini of the cache has its mask.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local MiniKey = require("cart.runtime.ui.MiniKey")

local passed, total = 0, 0
local function check(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end

-- Rows of a picture: "." white, anything else ink.
local function picture(rows)
  return function(x, y) return rows[y + 1]:sub(x + 1, x + 1) == "." end
end
local function maskOf(rows)
  return function(x, y) return rows[y + 1]:sub(x + 1, x + 1) == "#" end
end

-- ------------------------------------------------------------ mask paths

eq(MiniKey.maskPath("assets/generated/minis/polished/togekiss.png"),
  "assets/generated/minis/polished/togekiss_mask.png", "a mini's mask")
eq(MiniKey.maskPath("assets/generated/minis/polished/magikarp_mask1.png"),
  "assets/generated/minis/polished/magikarp_mask1_mask.png", "Magikarp's Mask 1 form is a mini, not a mask")
eq(MiniKey.maskPath("assets/generated/minis/polished/togekiss_mask.png"), nil, "a mask has no mask")
eq(MiniKey.maskPath("assets/generated/icons/polished/togekiss.png"), nil, "an icon has no mask")
eq(MiniKey.maskPath(nil), nil, "no path")

-- ------------------------------------------------------------ the mask

-- A ring of ink around a white face, one 4x4 frame wide in a 16-high strip
-- (the cut works on the picture as given; frames only matter without one).
local rows = {
  "........",
  ".######.",
  ".#....#.",
  ".#....#.",
  ".######.",
  "........",
}
local mask = {
  "        ",
  " ###### ",
  " ###### ",
  " ###### ",
  " ###### ",
  "        ",
}
local cut = MiniKey.opaque(8, 6, picture(rows), maskOf(mask))
eq(cut[0][0], false, "the ground outside the mask is clear")
eq(cut[2][2], true, "the white face inside the mask is opaque")
eq(cut[1][1], true, "the outline is opaque")
eq(cut[5][7], false, "the corner is clear")

-- ------------------------------------------------------------ no mask

-- The same face without a mask: the flood from the edge stops at the
-- outline, so the face stays.
cut = MiniKey.opaque(8, 6, picture(rows), nil)
eq(cut[0][0], false, "flood: the ground is clear")
eq(cut[2][2], true, "flood: the enclosed face is opaque")
eq(cut[3][5], true, "flood: the whole face is opaque")
eq(cut[1][3], true, "flood: the outline is opaque")

-- A gap in the outline lets the ground in (4-way: a diagonal gap doesn't).
local open = {
  "........",
  ".###.##.",
  ".#....#.",
  ".#....#.",
  ".######.",
  "........",
}
cut = MiniKey.opaque(8, 6, picture(open), nil)
eq(cut[2][2], false, "flood: an open outline lets the ground in")
local diagonal = {
  "........",
  ".###....",
  ".#..#...",
  ".#..#...",
  ".####...",
  "........",
}
cut = MiniKey.opaque(8, 6, picture(diagonal), nil)
eq(cut[2][2], true, "flood: a closed outline keeps its inside")

-- Each 16x16 frame floods from its own edge, so white that only the seam
-- between the frames would shut in is still the ground.
local strip = {}
for y = 1, 32 do strip[y] = ("."):rep(16) end
strip[16] = "################"  -- the last row of frame 1
strip[17] = "################"  -- the first row of frame 2
strip[18] = "#..............#"
strip[19] = "################"
cut = MiniKey.opaque(16, 32, picture(strip), nil)
eq(cut[8][8], false, "frame 1's ground is clear even above an ink row")
eq(cut[17][5], true, "frame 2's enclosed white stays")
eq(cut[25][5], false, "frame 2's ground is clear")

-- ------------------------------------------------------------ the cache

local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local ok, icons = pcall(dofile, cacheDir .. "/data/generated/icons.lua")
  if ok and type(icons) == "table" then
    local missing, count = {}, 0
    local function visit(name, entry)
      if type(entry) ~= "table" or not entry.mini then return end
      count = count + 1
      local want = MiniKey.maskPath(entry.mini)
      if entry.mask ~= want then missing[#missing + 1] = name end
    end
    for species, entry in pairs(icons.species or {}) do visit(species, entry) end
    for species, forms in pairs(icons.forms or {}) do
      for form, entry in pairs(forms) do visit(species .. "/" .. tostring(form), entry) end
    end
    check(count > 250, "the cache has its minis (" .. count .. ")")
    check(#missing == 0, "every mini's mask is where MiniKey looks: " .. table.concat(missing, ", "))
  else
    print("skip: no icons.lua in " .. cacheDir)
  end
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
