-- The move tutors' sprite (docs/dev/tutor-sprite-and-places-plan.md,
-- PR 1): the sheet, who wears it, and nobody else.  ROM-free; with
-- POKEPORT_POLISHED_CACHE it also checks the real maps.
--   luajit tests/polished_cart_tutorsprite_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart tutor sprite")
local check, eq = S.check, S.eq

local T = require("cart.runtime.TutorSprite")
local Services = require("cart.runtime.HouseServices")

-- ---------------------------------------------------------------- the sheet

eq(#T.FRAMES_ROWS, 6, "six frames: standing and walking, down, up and left")
local shapes = true
for _, rows in ipairs(T.FRAMES_ROWS) do
  if #rows ~= 16 then shapes = false end
  for _, row in ipairs(rows) do
    if #row ~= 16 or row:find("[^%.ld#]") then shapes = false end
  end
end
check(shapes, "every frame 16 rows of 16, in the four shades")
for i = 1, 3 do
  check(T.FRAMES_ROWS[i + 3][1] == ("."):rep(16), ("walking frame %d: a pixel lower than standing"):format(i))
  eq(T.FRAMES_ROWS[i + 3][2], T.FRAMES_ROWS[i][1], ("walking frame %d: the same top"):format(i))
end

local function fakeImage(w, h)
  local px = {}
  return { w = w, h = h, px = px,
    setPixel = function(_, x, y, r) px[y * w + x] = r end,
    getPixel = function(_, x, y) return px[y * w + x] end }
end
local img = T.bake(fakeImage)
eq(img.w, 16, "the sheet is 16 wide")
eq(img.h, 96, "and 96 high (six frames)")
local shades, filled = {}, 0
for _, v in pairs(img.px) do shades[v] = true filled = filled + 1 end
eq(filled, 16 * 96, "every pixel drawn")
check(shades[1] and shades[0] and shades[2 / 3] and shades[1 / 3], "white, light, dark and black")
eq(img:getPixel(0, 0), 1, "white around the drawing (colour 0, see-through)")

-- ---------------------------------------------------------------- who wears it

local scripts = {
  tutor = { { op = "faceplayer" }, { op = "iftrue", script = "offer" } },
  offer = { { op = "setval", args = { 38 } }, { op = "writetext" }, { op = "special", special = "Special_MoveTutor" } },
  maniac = { { op = "setval", args = { 0 } }, { op = "special", special = "Special_MoveTutor" } },
  loop = { { op = "continue", script = "loop" } },
  other = { { op = "jumptext" } },
}
eq(T.taughtMove(scripts, "tutor"), 38, "a tutor's move, through a jump")
eq(T.taughtMove(scripts, "maniac"), 0, "the Move Maniac: no move")
eq(T.taughtMove(scripts, "loop"), nil, "a loop ends")
eq(T.taughtMove(scripts, "other"), nil, "anybody else: none")
eq(T.taughtMove(scripts, nil), nil, "no script")

local sprites = { SPRITE_SAGE = { id = "SPRITE_SAGE", image = "assets/generated/sprites/sage.png",
  palette = "PAL_OW_BLUE", paletteId = 1, frames = 6, walker = true } }
local maps = { A = { objects = {
  { scriptKey = "tutor", sprite = "SPRITE_FAT_GUY", palette = "PAL_OW_RED", paletteId = 0 },
  { scriptKey = "maniac", sprite = "SPRITE_COSPLAYER" },
  { scriptKey = "other", sprite = "SPRITE_LASS" },
} } }
eq(T.apply(sprites, maps, scripts), 1, "one tutor dressed")
local def = sprites[T.NAME]
check(def and def.image == "assets/generated/sprites/cart_move_tutor.png", "the def on the cart's sheet")
check(def.walker and def.frames == 6, "a walking person, as the sage")
eq(def.palette, "PAL_OW_PURPLE", "purple")
eq(sprites.SPRITE_SAGE.palette, "PAL_OW_BLUE", "the sage keeps his")
local o = maps.A.objects
check(o[1].sprite == T.NAME and o[1].palette == "PAL_OW_PURPLE" and o[1].paletteId == 4,
  "the tutor: the sprite, purple")
eq(o[2].sprite, "SPRITE_COSPLAYER", "the Move Maniac keeps his")
eq(o[3].sprite, "SPRITE_LASS", "anybody else keeps theirs")
eq(T.apply(sprites, maps, scripts), 1, "twice: the same")
eq(T.apply({}, maps, scripts), 0, "no sage: nothing done")
eq(Services.PEOPLE.tutor.sprite, T.NAME, "the Tutor Master wears it")

-- ---------------------------------------------------------------- the real maps

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local function load(name)
  for _, dir in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(dir .. "/" .. name .. ".lua", "r")
    if f then f:close() return dofile(dir .. "/" .. name .. ".lua") end
  end
end
if root then
  local realSprites, realMaps, realScripts = load("sprites"), load("maps"), load("scripts")
  check(realSprites and realMaps and realScripts, "the cache's sprites, maps and scripts")
  -- The 29 of plan PR 1 (28 tutors over the regions and the punch tutor).
  local want = {
    "BATTLE_TOWER_1F 6,14", "CELADON_CITY 5,16", "CELADON_DEPT_STORE_3F 8,1", "CHERRYGROVE_BAY 9,32",
    "GOLDENROD_CITY 16,22", "GOLDENROD_GAME_CORNER 10,1", "GOLDENROD_HARBOR 17,3", "GOLDENROD_MUSEUM_2F 11,3",
    "ILEX_FOREST 17,16", "MAHOGANY_MART_1F 6,6", "MOUNT_MORTAR_B1F 11,31", "MR_PSYCHICS_HOUSE 5,3",
    "PEWTER_MUSEUM_OF_SCIENCE_2F 12,5", "POWER_PLANT 14,10", "ROUTE_16_17_GATE_2F 2,5", "ROUTE_27_REST_HOUSE 2,4",
    "ROUTE_31 17,7", "ROUTE_35_NATIONAL_PARK_GATE 5,2", "ROUTE_4 26,13", "ROUTE_4 29,13", "ROUTE_40 16,27",
    "ROUTE_46 15,13", "SAFARI_ZONE_NORTH 15,14", "SCARY_CAVE_1F 8,24", "SNOWTOP_MOUNTAIN_INSIDE 5,20",
    "VIRIDIAN_CITY 6,23", "WARM_BEACH_SHACK 1,3", "WARM_BEACH_SHACK 3,3", "YELLOW_FOREST 15,18",
  }
  eq(T.apply(realSprites, realMaps, realScripts), #want, "29 tutors dressed")
  local got, maniac = {}, nil
  for id, map in pairs(realMaps) do
    for _, obj in ipairs(type(map) == "table" and map.objects or {}) do
      if obj.sprite == T.NAME then
        got[("%s %d,%d"):format(id, obj.x, obj.y)] = obj.palette == "PAL_OW_PURPLE" and obj.paletteId == 4
      end
      if id == "MOVE_MANIACS_HOUSE" and T.taughtMove(realScripts, obj.scriptKey) == 0 then maniac = obj end
    end
  end
  local all = true
  for _, at in ipairs(want) do
    if not got[at] then all = false print("  not dressed in purple: " .. at) end
    got[at] = nil
  end
  check(all, "every tutor on the sprite, in purple")
  check(next(got) == nil, "nobody else wears it" .. (next(got) and (": " .. next(got)) or ""))
  check(maniac and maniac.sprite ~= T.NAME, "the Move Maniac keeps his sprite")
else
  print("No POKEPORT_POLISHED_CACHE: the real maps were not checked")
end

S.finish()
