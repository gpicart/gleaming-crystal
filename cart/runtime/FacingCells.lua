-- Polished's objects that are not one 16x16 frame.
--
-- Some movement rows draw through a facing of their own
-- (data/sprites/facings.asm): half a tree of an arch, a window's light, a
-- sailboat or a legendary bird two cells wide.  Polished 3.3.0 packs those
-- tiles in the spare third frame of other sheets (the arch trees of Ecruteak
-- City are the last frame of the Snorlax's), so drawing the sheet's first
-- frame puts the wrong thing on the map.
--
-- The engine's sprites can be made of cells: 8x8 tiles, each at its offset
-- from the object's cell.  The cart copies the facings' rows as such cells,
-- gives every sprite and movement that meet on a map a def of its own, and
-- puts the object on it.  Two frames alternate as the engine's bouncing
-- icons do, every 16 frames, which is Polished's AlternateStepFrame too.
--
-- What a def cannot say is put on the object as it spawns: NOCLIP
-- (EMOTE_OBJECT, walked through), two cells wide and tall (BIG_OBJECT), how
-- far from its cell it is drawn (BG_ALIGNED, BG_OFFSET), and the tiles in a
-- second palette (NEXT_PALETTE, dual_obj_pals.asm).
-- The Alolan Exeggutor has a module of its own (AlolanExeggutor.lua).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local FacingCells = {}

local STILL, BOUNCE = 0x01, 0x16 -- Crystal's SPRITEMOVEDATA_STILL and _POKEMON
local FLIP = true

-- A facing is a list of { y, x, tile, x flip }, as facings.asm writes them
-- (a tile from $80 on counts from the sheet's second half).
local function facing(rows, second)
  local cells = {}
  for i, r in ipairs(rows) do
    local tile = r[3] >= 0x80 and r[3] - 0x80 + second or r[3]
    cells[i] = { dy = r[1], dx = r[2], tile = tile, flipX = r[4] or false }
  end
  return cells
end

-- A 32x32 facing from its left half: the same tiles mirrored on the right.
local function mirrored(rows, width)
  local out = {}
  for _, r in ipairs(rows) do
    out[#out + 1] = r
    out[#out + 1] = { r[1], width - 8 - r[2], r[3], FLIP }
  end
  return out
end

-- `count` rows of three windows, eight pixels each.
local function windows(count)
  local out = {}
  for y = 0, count - 1 do
    for x = -12, 4, 8 do out[#out + 1] = { y * 8, x, 0x84 } end
  end
  return out
end

local HO_OH = {
  mirrored({ { 8, 0, 0 }, { 8, 8, 1 }, { 16, 0, 2 }, { 16, 8, 3 }, { 24, 0, 4 }, { 24, 8, 5 } }, 32),
  mirrored({ { 8, 0, 0x80 }, { 8, 8, 0x81 }, { 16, 0, 0x82 }, { 16, 8, 0x83 }, { 24, 0, 0x84 }, { 24, 8, 0x85 } }, 32),
}
local HO_OH_BODY = {
  mirrored({ { 9, 4, 6 }, { 17, 4, 7 } }, 32),
  mirrored({ { 16, 4, 0x86 }, { 24, 4, 0x87 } }, 32),
}
local LUGIA = {
  mirrored({ { 8, 0, 0 }, { 8, 8, 1 }, { 16, 0, 2 }, { 16, 8, 3 }, { 24, 8, 5 } }, 31),
  mirrored({ { 8, 8, 7 }, { 16, 0, 8 }, { 16, 8, 9 }, { 24, 0, 10 }, { 24, 8, 11 } }, 31),
}
local LUGIA_BODY = { mirrored({ { 24, 8, 4 } }, 31), mirrored({ { 24, 8, 6 } }, 31) }
local GYARADOS = {
  { { 0, 0, 0 }, { 0, 8, 1 }, { 8, 0, 2 }, { 8, 8, 3 }, { 0, 16, 4 }, { 0, 24, 5 }, { 8, 16, 6 }, { 8, 24, 7 },
    { 16, 0, 8 }, { 16, 8, 9 }, { 24, 0, 10 }, { 24, 8, 11 }, { 16, 16, 12 }, { 16, 24, 13 }, { 24, 16, 14 },
    { 24, 24, 0x80 } },
  { { 0, 0, 0 }, { 0, 8, 1 }, { 8, 0, 0x81 }, { 8, 8, 0x82 }, { 0, 16, 0x83 }, { 0, 24, 0x84 }, { 8, 16, 0x85 },
    { 8, 24, 0x86 }, { 16, 0, 0x87 }, { 16, 8, 0x88 }, { 24, 0, 0x89 }, { 24, 8, 0x8a }, { 16, 16, 0x8b },
    { 16, 24, 0x8c }, { 24, 16, 0x8d }, { 24, 24, 0x8e } },
}
local SAIL_TOP = { { -8, 16, 0 }, { 0, 8, 1 }, { 8, 0, 2 }, { 8, 8, 3 }, { 0, 16, 4 }, { 0, 24, 5 }, { 8, 16, 6 },
  { 8, 24, 7 } }
local SAIL_BOTTOM = { { 16, 0, 8 }, { 16, 8, 9 }, { 24, 0, 10 }, { 24, 8, 11 }, { 16, 16, 0x80 }, { 16, 24, 0x81 },
  { 24, 16, 0x82 }, { 24, 24, 0x83 } }

-- Movement -> its frames; `under` the tiles in the second palette (drawn
-- first: they come later in OAM), `underPalette` its id; `second` the tile
-- $80 stands for, 12 but in the Gyarados's longer sheet.
FacingCells.ROWS = {
  ARCH_TREE_LEFT = { noclip = true, frames = { { { 0, 0, 8 }, { 8, 0, 10 } } } },
  ARCH_TREE_RIGHT = { noclip = true, frames = { { { 0, 8, 9 }, { 8, 8, 11 } } } },
  MUSEUM_DRILL_DOWN = { noclip = true, frames = { { { 8, 0, 8 }, { 8, 8, 11 } } } },
  MUSEUM_DRILL_UP = { noclip = true, frames = { { { 8, 0, 10 }, { 8, 8, 9 } } } },
  STANDING_DOWN_FLIP = { frames = { { { 0, 0, 1, FLIP }, { 0, 8, 0, FLIP }, { 8, 0, 3, FLIP }, { 8, 8, 2, FLIP } } } },
  STANDING_UP_FLIP = { frames = { { { 0, 0, 5, FLIP }, { 0, 8, 4, FLIP }, { 8, 0, 7, FLIP }, { 8, 8, 6, FLIP } } } },
  SAILBOAT_TOP = { big = true, frames = { SAIL_TOP } },
  SAILBOAT_BOTTOM = { big = true, frames = { SAIL_BOTTOM } },
  BIG_GYARADOS = { big = true, second = 15, frames = GYARADOS },
  BIG_HO_OH = { big = true, frames = HO_OH, under = HO_OH_BODY, underPalette = 2 },
  BIG_LUGIA = { big = true, frames = LUGIA, under = LUGIA_BODY, underPalette = 1 },
}

-- FACING_TINY_WINDOWS_0-6: the object's radius says which.
FacingCells.WINDOWS = {
  [0] = { { 8, 8, 0x85 }, { 0, 20, 0x84 } },
  { { 8, 0, 0x84 }, { 8, 8, 0x84 } },
  { { 4, 4, 0x84 }, { 4, 20, 0x84 } },
  { { 16, 4, 0x84 }, { 16, 20, 0x84 } },
  { { 0, -16, 0x86 }, { 0, 8, 0x86, FLIP }, { 8, -16, 0x88 }, { 8, -8, 0x87 }, { 8, 0, 0x87, FLIP },
    { 8, 8, 0x88, FLIP } },
  windows(2),
  windows(3),
}
for i, frame in pairs(FacingCells.WINDOWS) do
  FacingCells.ROWS["TINY_WINDOWS_" .. i] = { noclip = true, frames = { frame } }
end

-- Rows the engine draws right but that nobody bumps into (EMOTE_OBJECT).
FacingCells.NOCLIP = { PAGODA_LEFT = true, PAGODA_RIGHT = true, LILYPAD = true, POKECOM_NEWS = true }

-- Where a row's sprites stand (InitSprite, engine/overworld/map_objects.asm):
-- people 4 px above their cell; BG_ALIGNED on it, so 4 px lower; BG_OFFSET
-- 8 px above it, so 4 px higher; both, 4 px below it.
FacingCells.DROP = {
  CUTTABLE_TREE = 4, POKECOM_NEWS = 4, MUSEUM_DRILL_DOWN = 4, MUSEUM_DRILL_UP = 4, ARCH_TREE_LEFT = 4,
  ARCH_TREE_RIGHT = 4, TINY_WINDOWS = 4, MICROPHONE = 4, ADMIN_MEOWTH = 4, SPINARAK_CART = 4, PAGODA_LEFT = 4,
  PAGODA_RIGHT = 4, LILYPAD = 4, AQUARIUM_TOP = -4, RADIO_DISH = -4, AQUARIUM_BOTTOM = 8,
}

-- The name of the row an object draws through, or nil.
function FacingCells.rowName(obj)
  local movement = type(obj.polishedMovement) == "string" and obj.polishedMovement:gsub("^SPRITEMOVEDATA_", "")
  if movement == "TINY_WINDOWS" then movement = "TINY_WINDOWS_" .. ((obj.radius or {}).x or 0) end
  return FacingCells.ROWS[movement] and movement or nil
end

local function cellDef(base, id, frames, second)
  local def = {}
  for k, v in pairs(base) do def[k] = v end
  def.id, def.source, def.walker = id, "cart:FacingCells", false
  def.frames, def.cells = #frames, {}
  for i, rows in ipairs(frames) do def.cells[i] = facing(rows, second) end
  return def
end

-- The def of `sprite` drawn through `name`, made once.
function FacingCells.define(sprites, sprite, name)
  local id = ("%s_%s"):format(sprite, name)
  if sprites[id] then return id end
  local row, base = FacingCells.ROWS[name], sprites[sprite]
  if not base then return nil end
  local def = cellDef(base, id, row.frames, row.second or 12)
  if row.under then
    def.cartUnder = cellDef(base, id .. "_UNDER", row.under, row.second or 12)
    def.cartUnder.paletteId, def.cartUnder.palette = row.underPalette, nil
  end
  sprites[id] = def
  return id
end

-- Every object with such a facing onto its def.  Returns how many.
function FacingCells.apply(sprites, maps)
  local moved = 0
  for _, map in pairs(maps or {}) do
    for _, obj in ipairs(type(map) == "table" and map.objects or {}) do
      local name = not obj.cartFacing and FacingCells.rowName(obj)
      local id = name and FacingCells.define(sprites or {}, obj.sprite, name)
      if id then
        obj.sprite, obj.cartFacing = id, name
        obj.movement = #FacingCells.ROWS[name].frames > 1 and BOUNCE or STILL
        moved = moved + 1
      end
    end
  end
  return moved
end

local function never() return false end
local function twoByTwo(self, cx, cy)
  local dx, dy = cx - self.cellX, cy - self.cellY
  return dx >= 0 and dx < 2 and dy >= 0 and dy < 2
end

-- What a def cannot say, on the object itself.
function FacingCells.dress(npc, SpriteRenderer)
  local obj = npc.def
  local row = FacingCells.ROWS[obj.cartFacing] or {}
  local short = tostring(obj.polishedMovement):gsub("^SPRITEMOVEDATA_", "")
  if row.noclip or FacingCells.NOCLIP[short] then npc.cartCovers = never end
  if npc.sprite and npc.sprite.anchorY and npc.cartDropped ~= npc.sprite then
    npc.sprite.anchorY = npc.sprite.anchorY - (FacingCells.DROP[short] or 0)
    npc.cartDropped = npc.sprite
  end
  if row.big then npc.cartCovers = twoByTwo end
  local under = npc.spriteDef and npc.spriteDef.cartUnder
  if not under or npc.cartUnder then return end
  npc.cartUnder = SpriteRenderer.new(under, npc.id .. ":under")
  npc.sprite.draw = function(self, ...)
    npc.cartUnder:draw(...)
    return SpriteRenderer.draw(self, ...)
  end
end

-- The second palette, of the clock's period.
local function paintUnder(world, npc, Palettes)
  if not (npc and npc.cartUnder and world.palettes) then return end
  local daytime = world.daytime
    or Palettes.daytimeFor(world.map and world.map.def, world:hour(), world.flashUsed)
  local id = npc.cartUnder.def.paletteId
  local colors = Palettes.spritePalette(world.palettes, daytime, npc.cartUnder.def)
  if colors then npc.cartUnder:setObjPalette(colors, ("gen2:%s:%d"):format(tostring(daytime), id)) end
end

function FacingCells.patchCovers(NPC)
  local covers = Patch.original(NPC, "covers")
  Patch.wrap(NPC, "covers", function(self, cx, cy)
    return (self.cartCovers or covers)(self, cx, cy)
  end)
end

function FacingCells.patch(World)
  local pooled = Patch.original(World, "pooledNpc")
  Patch.wrap(World, "pooledNpc", function(self, mapId, obj, ...)
    local npc = pooled(self, mapId, obj, ...)
    if npc and npc.def and npc.def.polishedMovement then
      FacingCells.dress(npc, require("src.render.SpriteRenderer"))
      paintUnder(self, npc, require("src.world.gen2.Palettes"))
    end
    return npc
  end)
  local paint = Patch.original(World, "applySpritePalette")
  Patch.wrap(World, "applySpritePalette", function(self, entity, ...)
    local out = paint(self, entity, ...)
    paintUnder(self, entity, require("src.world.gen2.Palettes"))
    return out
  end)
end

return FacingCells
