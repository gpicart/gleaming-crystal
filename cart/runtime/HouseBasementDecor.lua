-- The house's basements, decorated (gpicart, 2026-11-25: "a bit of
-- decoration and posters" for the sellers' room and the Day Care's).
--
-- Not Polished's: the cart's.  Both basements (House.lua: CART_HOUSE_B1F,
-- the sellers', and CART_HOUSE_B2F, the Day Care's) were bare walls and a
-- bare floor.  Now each has a fixed set of pieces, the player's own room's
-- kinds, so nothing is drawn new and the 3D props of the room serve them:
--
--   * posters on the north wall: the room's poster blocks ($a1-$a5,
--     Tilesets.EXTRA_BLOCKS, the picture on the block's right half), so a
--     strip of plain wall parts them and their 3D props are the room's;
--   * blocks of the room's tileset on the floor: plants, a table, a crib
--     (the pink bed), rugs;
--   * Pokemon dolls (their icon, standing still, as the room's dolls),
--     some on the table.
--
-- The pieces stand off the people and the ways: the stairs, every seller,
-- the Day Care's lady and her two Pokemon are reached as before (the test
-- walks each basement, polished_cart_housebasementdecor_test.lua).  The
-- staircase to the Day Care (House.BASEMENT_DOWN_BLOCK, the first
-- basement's block (3, 0)) is left to House.onBasement.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseBasementDecor"):gsub("HouseBasementDecor$", "")

local Decor = {}

Decor.TAG = "housebasementdecor"
Decor.PREFIX = "cart:housebasementdecor:"
Decor.OP = "cart_housebasementdecor"

local function House() return require(ROOT .. "House") end
local HouseBlocks = require(ROOT .. "HouseBlocks")

-- The crib's two blocks (Tilesets.EXTRA_BLOCKS).
Decor.CRIB_TOP, Decor.CRIB_BOTTOM = 0xc2, 0xc3

-- The blocks, by map: { bx, by, block }.  TILESET_JOHTO_HOUSE: $90 the
-- potted plant (drawn whole on its right column, its top cell solid), $68 the big table (all four cells, a surface), $77 the pink bed
-- (its left column), $75 the pink rug (walked on); $a1 the Pikachu poster, $a2 the
-- Clefairy one, $a3 the Marill one, $a5 the plain poster.
Decor.BLOCKS = {
  CART_HOUSE_B1F = {
    { 1, 0, 0xa1 }, -- the Pikachu poster
    { 2, 0, 0xa5 }, -- a poster
    -- The potted plants in the room's south corners (playtest, gpicart,
    -- 2026-11-26: on the block's top cell they stood in the middle of the
    -- floor, in the way).  HouseBlocks' copies draw the pot on the block's
    -- bottom cell: "hv" the left one, "v" the right one.
    { 0, 2, HouseBlocks.blockFor(0x71, "hv") }, -- (0, 5)
    { 3, 2, HouseBlocks.blockFor(0x71, "v") },  -- (7, 5)
  },
  CART_HOUSE_B2F = {
    { 1, 0, 0xa2 }, -- the Clefairy poster
    { 2, 0, 0xa3 }, -- the Marill poster
    { 1, 1, 0x75 }, -- a pink rug before the lady
    { 2, 1, 0x75 },
    -- The crib (the pink bed) in the east column, its head against the
    -- north wall: cells (7, 1) and (7, 2), over two blocks (Tilesets'
    -- $c2, the wall with the crib's top, and $c3, the floor with its
    -- bottom).  Playtest (gpicart, 2026-11-26): on (6, 2)-(6, 3), with a TV
    -- on the wall above it, the crib, the Pokemon at (6, 4) and the plant
    -- walled in the cells before the TV (a PC in 3D), never reached.  The
    -- TV is gone and the crib stands in the corner.
    { 3, 0, Decor.CRIB_TOP },
    { 3, 1, Decor.CRIB_BOTTOM },
    { 0, 2, 0x68 }, -- the toys' table, in the south-west corner (gpicart:
                    -- not against the stairs)
    { 3, 2, 0x71 }, -- a potted plant
  },
}

-- The dolls, by map: { x, y, species, onTop }.  `onTop`: on the table.
Decor.DOLLS = {
  CART_HOUSE_B1F = {
    { 7, 2, "VOLTORB" }, -- by the catalogue's clerk: a Poke Ball look-alike
                         -- (not (7, 3): with the plant at (7, 5) the cell
                         -- (7, 4) would be walled in)
    { 0, 3, "MACHOP" },  -- by the practice dummy
  },
  CART_HOUSE_B2F = {
    { 0, 4, "PICHU", true },
    { 1, 4, "TOGEPI", true },
    { 0, 5, "CLEFFA", true },
    { 1, 5, "IGGLYBUFF", true },
  },
}

-- The maps' blocks set (once, as the maps are made): how many.
function Decor.paint(maps)
  local n = 0
  for mapId, list in pairs(Decor.BLOCKS) do
    local def = maps and maps[mapId]
    if def and def.blocks then
      for _, b in ipairs(list) do
        def.blocks[b[2] * def.width + b[1] + 1] = b[3]
        n = n + 1
      end
    end
  end
  return n
end

-- The DailyObjects provider: the dolls of the basement being loaded.
function Decor.objects(world, mapId)
  local list = Decor.DOLLS[mapId]
  local game = world and world.game
  if not (list and game and House().owned(game.save) and House().on(game.save)) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local pokemon = game.data and game.data.pokemon or {}
  local out = {}
  for i, d in ipairs(list) do
    local def = pokemon[d[3]]
    if def and def.index then
      local o = DailyObjects.object({ x = d[1], y = d[2], sprite = "SPRITE_MON_ICON", movement = "STILL",
        scriptKey = Decor.PREFIX .. mapId .. ":" .. i, monIcon = { species = def.index, form = 0 }, tag = Decor.TAG })
      -- On the table: in 3D its card stands on the table's top
      -- (compat/VoxelSeats.lua), as the room's dolls.
      o.cartOnTop = d[4] or nil
      out[#out + 1] = o
    end
  end
  return out
end

-- A doll's name as the ROM's decorations write it ("PICHU DOLL").
function Decor.dollName(species)
  return (tostring(species):gsub("_", " ")) .. " DOLL"
end

Decor.state = {}

function Decor.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local n = Decor.paint(data and data.gen2Maps)
  if data and data.gen2Scripts then
    for mapId, list in pairs(Decor.DOLLS) do
      for i in ipairs(list) do
        data.gen2Scripts[Decor.PREFIX .. mapId .. ":" .. i] = { { op = "opentext" },
          { op = Decor.OP, map = mapId, doll = i }, { op = "closetext" }, { op = "end" } }
      end
    end
  end
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register(Decor.TAG, Decor.objects)
  if link and link.OWN then
    -- A on a doll: the ROM's line for an ornament (the room's dolls').
    link.OWN[Decor.OP] = function(_next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local d = cmd and Decor.DOLLS[cmd.map] and Decor.DOLLS[cmd.map][cmd.doll]
      if not (vm and d) then return nil end
      local RomLines = require(ROOT .. "RomLines")
      local text = RomLines.fill(RomLines.line("_LookAdorableDecoText"), Decor.dollName(d[3]))
      Decor.state.last = text
      vm:showRaw(text)
      return nil
    end
  end
  if Log then Log.say("house basements: %d decoration blocks", n) end
  return true
end

return Decor
