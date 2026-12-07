-- New Bark on screen, still (docs/dev/phase2-plan.md, PR 3).
--
--   POKEPORT_BOOT_CINEMA=1 POLISHED_ROM=<rom> \
--     tools/cart_run.sh cart/tests/drivers/newbark.lua
--
-- 1. The boot: the main menu comes up without Crystal's intro, NEW GAME goes
--    straight to the bedroom (SPAWN_HOME), the player is called Chris and
--    the game clock starts at 10:00 on its first day.
--    Needs POKEPORT_BOOT_CINEMA=1 (without it the engine's driver mode skips
--    the boot and starts the world on its own), and an identity with no
--    Crystal save, so that NEW GAME is the first row.
-- 2. The conversion: every tile of every block of the tilesets the four maps
--    use has the source sheet's pixels (or the roof's) and the block's
--    palette and flips.
-- 3. The captures: the bedroom, the floor below, the town and Elm's lab at
--    6:00, 12:00, 18:00 and 22:00 (MORN, DAY, EVE, NITE), as the screen shows
--    them, plus each whole map baked.  The interiors are PALETTE_DAY and must
--    look the same at every hour; the town must not.  The images are
--    Polished's art, so they stay out of the repository.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local HOURS = { { 6, "MORN" }, { 12, "DAY" }, { 18, "EVE" }, { 22, "NITE" } }
local SHOTS = {
  { map = "PLAYERS_HOUSE_2F", x = 3, y = 3, name = "room" },
  { map = "PLAYERS_HOUSE_1F", x = 8, y = 5, name = "house-1f" },
  { map = "NEW_BARK_TOWN", x = 15, y = 6, name = "town-house" },
  { map = "NEW_BARK_TOWN", x = 6, y = 4, name = "town-lab" },
  { map = "ELMS_LAB", x = 5, y = 7, name = "lab" },
}

local function load(path)
  local chunk = love.filesystem.load(path)
  return chunk and chunk() or nil
end

local function writePng(canvas, path)
  local f = io.open(path, "wb")
  if not f then return false end
  f:write(canvas:newImageData():encode("png"):getString())
  f:close()
  return true
end

local function samePixels(a, ax, ay, b, bx, by)
  for y = 0, 7 do
    for x = 0, 7 do
      local r1, g1, b1 = a:getPixel(ax + x, ay + y)
      local r2, g2, b2 = b:getPixel(bx + x, by + y)
      if r1 ~= r2 or g1 ~= g2 or b1 ~= b2 then return false end
    end
  end
  return true
end

-- Every (block, tile) of `converted` against the extractor's sheet.
local function checkConversion(_world, root, source, converted, roofs)
  local src = love.image.newImageData(root .. source.image)
  local out = love.image.newImageData(converted.image)
  local roofImage = converted.roof and roofs.roofs[converted.roof]
    and love.image.newImageData(roofs.roofs[converted.roof].image)
  local tiles, wrong = 0, 0
  for b, block in ipairs(source.blocks) do
    local attrs = source.attributes[b] or {}
    for i = 1, 16 do
      local tile, attr = block[i] or 0, attrs[i] or 0
      local index = (math.floor(attr / 8) % 2 == 1 and 256 or 0) + tile
      local id = converted.blocks[b][i]
      local a = converted.tileAttrs[id + 1]
      local ok = a and a.palette == attr % 8 + 1
        and a.xFlip == (math.floor(attr / 0x20) % 2 == 1)
        and a.yFlip == (math.floor(attr / 0x40) % 2 == 1)
        and a.priority == (attr >= 0x80) and a.vramBank == 0
      local ox, oy = (id % 16) * 8, math.floor(id / 16) * 8
      if roofImage and index >= 0x0a and index <= 0x12 then
        ok = ok and samePixels(out, ox, oy, roofImage, (index - 0x0a) * 8, 0)
      else
        ok = ok and samePixels(out, ox, oy, src, (index % 16) * 8, math.floor(index / 16) * 8)
      end
      tiles = tiles + 1
      if not ok then wrong = wrong + 1 end
    end
  end
  return tiles, wrong
end

return function(game)
  L.open("newbark")
  local cart = L.cart(game)
  L.check(cart and cart.state == "loaded", "the cart is loaded")

  -- 1. The boot.
  L.check(os.getenv("POKEPORT_BOOT_CINEMA") == "1",
    "POKEPORT_BOOT_CINEMA=1 (the boot is part of what this driver checks)")
  L.waitFor("the main menu", function()
    local top = game.stack:top()
    return top ~= nil and game.world == nil
  end, 300)
  local menu = game.stack:top()
  L.say("first screen: %s", tostring(menu and (menu.name or menu.id or menu.__name)))
  L.U.wait(20)
  for _ = 1, 60 do
    if game.world and game.world.map then break end
    L.U.tap(game, "a")
    L.U.wait(5)
  end
  local world = game.world
  L.check(world and world.map, "NEW GAME reached the world (phase %s)", tostring(game.phase))
  L.check(world.map.id == "PLAYERS_HOUSE_2F", "it starts in the bedroom (%s)", tostring(world.map.id))
  L.check(game.save.player.name == "Chris", "the player is called %s", tostring(game.save.player.name))
  -- With no clock-setting screen the game keeps its own clock's start
  -- (GameClock.lua): 10:00 on the first day, nothing read from the PC.
  local Clock = require("src.core.gen2.Clock")
  local game_ = Clock.hour(game.save) * 60 + Clock.minute(game.save)
  L.check(game_ >= 10 * 60 and game_ <= 10 * 60 + 5, "the game clock starts at 10:00 (%02d:%02d)",
    Clock.hour(game.save), Clock.minute(game.save))
  L.U.wait(30)
  L.U.shot(game, L.out .. "/newbark-boot.png")

  -- 2. The conversion.
  local CacheFormat = require(cart.path:gsub("[/\\]", ".") .. ".polished.CacheFormat")
  local root = ("mod_cache/gleaming_crystal/polished-v%d/"):format(CacheFormat.VERSION)
  local sources = load(root .. "data/generated/tilesets.lua")
  local seen = {}
  for _, shot in ipairs(SHOTS) do
    local def = world.maps[shot.map]
    if not seen[def.tileset] then
      seen[def.tileset] = true
      local converted = world.tilesets[def.tileset]
      local source = sources[def.baseTileset or def.tileset]
      local tiles, wrong = checkConversion(world, root, source, converted, world.roofs)
      L.check(wrong == 0, "%s: %d of %d block tiles match the source (%d new tiles)",
        def.tileset, tiles - wrong, tiles, #converted.tileAttrs)
    end
  end
  local town = world.maps.NEW_BARK_TOWN
  L.check(town.tileset == "TILESET_JOHTO_TRADITIONAL@NEW_BARK",
    "the town draws its roof variant (%s)", town.tileset)

  -- 3. The captures.
  local Palettes = require("src.world.gen2.Palettes")
  local baked = {}
  for _, h in ipairs(HOURS) do
    local hour, period = h[1], h[2]
    world.clockHour = hour
    L.check(Palettes.clockDaytime(hour) == period, "%d:00 is %s", hour, period)
    for _, shot in ipairs(SHOTS) do
      world:setMap(shot.map, shot.x, shot.y, "down")
      world:applyPalettes()
      world.mapImages = {}
      world.mapImage = world:imageFor(shot.map)
      world:rebuildNeighbors()
      local def = world.maps[shot.map]
      local want = def.palette == "PALETTE_DAY" and "DAY" or period
      L.check(world.daytime == want, "%s at %d:00 is lit as %s", shot.map, hour, tostring(world.daytime))
      L.U.wait(10)
      L.U.still(game, ("%s/newbark-%s-%s.png"):format(L.out, shot.name, period:lower()))
      local key = shot.map .. "-" .. period
      if not baked[key] then
        baked[key] = true
        writePng(world.mapImage, ("%s/newbark-map-%s-%s.png"):format(L.out,
          shot.map:lower():gsub("_", "-"), period:lower()))
      end
    end
  end
  L.pass("New Bark on screen at four times of day")
end
