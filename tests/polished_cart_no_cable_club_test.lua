-- The Centers' second floor closed (cart/runtime/NoCableClub.lua), without
-- the ROM: a 1F, Indigo Plateau's and the PokeCom Center's warps and the
-- stairs' blocks as Polished 3.2.3 has them.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local TEACHER = PLACE["CherrygrovePokeCenter1FTeacherScript#1"]
local TEACHER_AFTER = PLACE["CherrygrovePokeCenter1FTeacherScript.Text2"]
local GAMEBOY_KID = PLACE["GoldenrodPokecenter1FGameboyKidText"]

local NoCableClub = require("cart.runtime.NoCableClub")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function filled(w, h, id)
  local t = {}
  for i = 1, w * h do t[i] = id end
  return t
end

local shared = filled(6, 4, 0x01)
shared[3 * 6 + 1] = 0x29
local maps = {
  AZALEA_POKECENTER_1F = { tileset = "TILESET_POKECENTER", width = 6, height = 4, blocks = shared,
    warps = { { x = 5, y = 7, destMap = "AZALEA_TOWN", destWarp = 1 },
              { x = 6, y = 7, destMap = "AZALEA_TOWN", destWarp = 1 },
              { x = 0, y = 7, destMap = "POKECENTER_2F", destWarp = 1 } } },
  INDIGO_PLATEAU_POKECENTER_1F = { tileset = "TILESET_POKECENTER", width = 8, height = 7,
    blocks = filled(8, 7, 0x01),
    warps = { { x = 9, y = 13, destMap = "INDIGO_PLATEAU", destWarp = 1 },
              { x = 10, y = 13, destMap = "INDIGO_PLATEAU", destWarp = 2 },
              { x = 0, y = 13, destMap = "POKECENTER_2F", destWarp = 1 },
              { x = 12, y = 3, destMap = "WILLS_ROOM", destWarp = 1 } } },
  WILLS_ROOM = { tileset = "TILESET_ELITE_FOUR_ROOM", width = 5, height = 9,
    warps = { { x = 5, y = 17, destMap = "INDIGO_PLATEAU_POKECENTER_1F", destWarp = 4 } } },
  GOLDENROD_POKECOM_CENTER_1F = { tileset = "TILESET_POKECOM_CENTER@x", width = 16, height = 8,
    blocks = filled(16, 8, 0x01),
    warps = { { x = 6, y = 15, destMap = "GOLDENROD_CITY", destWarp = 15 },
              { x = 7, y = 15, destMap = "GOLDENROD_CITY", destWarp = 15 },
              { x = 1, y = 6, destMap = "GOLDENROD_POKECOM_CENTER_OFFICE", destWarp = 2 },
              { x = 0, y = 15, destMap = "POKECENTER_2F", destWarp = 1 } } },
  POKECENTER_2F = { tileset = "TILESET_POKECENTER", width = 8, height = 4, blocks = filled(8, 4, 0x01),
    warps = { { x = 0, y = 7, destMap = "POKECENTER_2F", destWarp = 3 } } },
}
maps.INDIGO_PLATEAU_POKECENTER_1F.blocks[6 * 8 + 1] = 0x39
maps.GOLDENROD_POKECOM_CENTER_1F.blocks[7 * 16 + 1] = 0x06

local closed, flattened = NoCableClub.install(maps)
eq(closed, 3, "three warps up closed")
eq(flattened, 3, "three stairs drawn without the stairs")

local az = maps.AZALEA_POKECENTER_1F
eq(#az.warps, 2, "the 1F keeps its two doors")
eq(az.blocks[3 * 6 + 1], 0x01, "the 1F's stairs are floor")
eq(shared[3 * 6 + 1], 0x29, "the shared blocks table is left alone")

local ind = maps.INDIGO_PLATEAU_POKECENTER_1F
eq(#ind.warps, 3, "Indigo keeps its doors and Will's room")
eq(ind.warps[3].destMap, "WILLS_ROOM", "Will's room's warp is the third now")
eq(ind.blocks[6 * 8 + 1], 0x04, "Indigo's stairs are the shadow row over floor")
eq(maps.WILLS_ROOM.warps[1].destWarp, 3, "Will's room lands on the renumbered warp")

local pc = maps.GOLDENROD_POKECOM_CENTER_1F
eq(#pc.warps, 3, "the PokeCom Center keeps its doors and the office")
eq(pc.blocks[7 * 16 + 1], 0x01, "the PokeCom Center's stairs are floor")

eq(#maps.POKECENTER_2F.warps, 1, "the second floor itself is left alone")
eq(select(1, NoCableClub.install(maps)), 0, "a second run changes nothing")
check(NoCableClub.install(nil) == 0, "no maps: nothing")

-- The lines that sent the player upstairs: each fits the box (18 glyphs a
-- line), ends the text, and no longer says "upstairs".
for _, row in ipairs(NoCableClub.TEXTS) do
  check(row.text:sub(-6) == "{DONE}", row.key .. " ends with {DONE}")
  check(not row.text:lower():find("upstairs", 1, true), row.key .. " no longer says upstairs")
  local body = row.text:gsub("{DONE}$", "")
  for line in (body .. "\n"):gmatch("([^\n\11\12]*)[\n\11\12]") do
    local len = #line:gsub("\195\169", "e")
    check(len <= 18, row.key .. ": '" .. line .. "' fits 18 (" .. len .. ")")
  end
end

-- Stand-ins in the ROM's shape: each opens as the ROM's line does.
local text = {
  [TEACHER] = "The Communication\nCenter upstairs\11stand-in one.{DONE}",
  [TEACHER_AFTER] = "The Communication\nCenter upstairs\11stand-in two.{DONE}",
  [GAMEBOY_KID] = "The Colosseum\nupstairs\11stand-in.{DONE}",
  ["2b:4122"] = "It's great. A\nstand-in.{DONE}",
}
eq(NoCableClub.patchTexts(text), 3, "three lines changed")
check(text[TEACHER]:find("Goldenrod", 1, true) ~= nil, "the teacher sends the player to Goldenrod")
check(text[TEACHER_AFTER]:find("traded", 1, true) ~= nil, "and afterwards says she traded there")
check(text[GAMEBOY_KID]:find("no\11Colosseum", 1, true) ~= nil, "the boy says there is no Colosseum")
eq(text["2b:4122"]:sub(1, 11), "It's great.", "the fisher's line stays")
eq(NoCableClub.patchTexts(text), 0, "a second run changes nothing")
local moved = { [GAMEBOY_KID] = "Something else.{DONE}" }
eq(NoCableClub.patchTexts(moved), 0, "a moved line is left alone")
eq(NoCableClub.patchTexts(nil), 0, "no text, nothing to do")

print(("polished cart no cable club: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
