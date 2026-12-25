-- Playtest (2026-11-16): actors the ROM hides off the Game Boy's screen
-- (cart/runtime/WideScenes.lua).  ROM-free: the map and the movements are
-- stand-ins with the cache's shapes.
--   luajit tests/polished_cart_widescenes_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local ENTERS, APPROACHES = PLACE["Movement_LyraEnters_NBT"], PLACE["Movement_LyraApproaches_NBT"]

local S = require("tests.harness").suite("polished cart wide scenes")
local check, eq = S.check, S.eq

local WideScenes = dofile("cart/runtime/WideScenes.lua")

local function rom()
  local maps = { NEW_BARK_TOWN = { objects = {
    { sprite = "SPRITE_RIVAL", x = 3, y = 2 },
    { sprite = "SPRITE_LYRA", x = 1, y = 6 },
  } } }
  local scripts = { movements = { [ENTERS] = { 15, 15, 71 }, [APPROACHES] = { 15, 13, 13, 15, 71 } } }
  return maps, scripts
end

-- Where a list of big steps from (x, y) ends.
local function walk(x, y, bytes)
  for _, b in ipairs(bytes) do
    if b == 0x0f then x = x + 1 elseif b == 0x0d then y = y - 1 elseif b ~= 0x47 then error("step " .. b) end
  end
  return x, y
end

do
  local maps, scripts = rom()
  local x, y = walk(1, 6, scripts.movements[ENTERS])
  x, y = walk(x, y, scripts.movements[APPROACHES])
  local done, missed = WideScenes.apply(maps, scripts)
  eq(done, 1, "Lyra's intro fixed")
  eq(#missed, 0, "nothing missed")
  local lyra = maps.NEW_BARK_TOWN.objects[2]
  eq(lyra.x, 0, "she starts at the town's west edge")
  eq(lyra.y, 8, "on the road from Route 29")
  local nx, ny = walk(lyra.x, lyra.y, scripts.movements[ENTERS])
  nx, ny = walk(nx, ny, scripts.movements[APPROACHES])
  eq(nx, x, "she ends on the ROM's column (" .. x .. ")")
  eq(ny, y, "and row (" .. y .. ")")
  eq(maps.NEW_BARK_TOWN.objects[1].x, 3, "the rival is untouched")
end

do
  local maps, scripts = rom()
  maps.NEW_BARK_TOWN.objects[2].x = 2
  local done, missed = WideScenes.apply(maps, scripts)
  eq(done, 0, "a ROM that differs is left alone")
  eq(missed[1], "NEW_BARK_TOWN SPRITE_LYRA", "and named")
  eq(#scripts.movements[ENTERS], 3, "its movements too")
end

do
  local done, missed = WideScenes.apply(nil, nil)
  eq(done, 0, "no data, nothing done")
  check(#missed == 1, "and the fix reported as missed")
end

S.finish()
