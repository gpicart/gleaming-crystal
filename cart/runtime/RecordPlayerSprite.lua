-- The record player's sprite (docs/dev/record-player-plan.md, PR 2).
--
-- Not Polished's: the house's record player is the mod's own piece, and no
-- overworld sheet of Polished's reads as one (the consoles read as
-- consoles).  So the cart draws it: one 16x16 frame, in the four shades of
-- every overworld sheet (white is colour 0), baked at Convert into a sheet
-- of three frames beside Polished's snes.png, and a sprite def copied from
-- SPRITE_SNES (its brown palette, a standing sprite) onto that sheet.
--
-- The drawing, top-down as the consoles are: a wooden case, a black disc
-- with its label, the tone arm on the right, the front with its knobs.
local RecordPlayerSprite = {}

RecordPlayerSprite.NAME = "SPRITE_CART_RECORD_PLAYER"
RecordPlayerSprite.BASE = "SPRITE_SNES"
RecordPlayerSprite.SOURCE = "snes.png"
RecordPlayerSprite.FILE = "cart_record_player.png"
RecordPlayerSprite.FRAMES = 3

-- "." white, "l" light, "d" dark, "#" black.
RecordPlayerSprite.ROWS = {
  ".##############.",
  "#llllllllllllll#",
  "#lll######ll##l#",
  "#ll########ld#l#",
  "#ll###dd###ll#l#",
  "#ll##d..d##ll#l#",
  "#ll##d..d##l#ll#",
  "#ll###dd###l#ll#",
  "#ll#########lll#",
  "#lll######lllll#",
  "#llllllllllllll#",
  "################",
  "#dddddddddddddd#",
  "#ddlllldddd.d.d#",
  "#dddddddddddddd#",
  ".##############.",
}
RecordPlayerSprite.SHADES = { ["."] = 1, l = 2 / 3, d = 1 / 3, ["#"] = 0 }

-- The sheet: 16 x 48, the drawing in every frame.
function RecordPlayerSprite.bake(newImageData)
  local out = newImageData(16, 16 * RecordPlayerSprite.FRAMES)
  for frame = 0, RecordPlayerSprite.FRAMES - 1 do
    for y, row in ipairs(RecordPlayerSprite.ROWS) do
      for x = 1, 16 do
        local v = RecordPlayerSprite.SHADES[row:sub(x, x)] or 1
        out:setPixel(x - 1, frame * 16 + y - 1, v, v, v, 1)
      end
    end
  end
  return out
end

local function beside(image)
  return (image:gsub(RecordPlayerSprite.SOURCE:gsub("%p", "%%%0") .. "$", RecordPlayerSprite.FILE))
end

-- Convert's step: the sheet beside the source in the cache.
function RecordPlayerSprite.convert(cache)
  local def = (cache:data("sprites") or {})[RecordPlayerSprite.BASE]
  local image = def and def.image
  if type(image) ~= "string" then return 0 end
  local baked = RecordPlayerSprite.bake(love.image.newImageData)
  cache:write(beside(image), baked:encode("png"):getString())
  return 1
end

-- The sprite def (a copy of SPRITE_SNES's on the cart's sheet).  Answers
-- whether it was added.
function RecordPlayerSprite.apply(sprites)
  local base = sprites and sprites[RecordPlayerSprite.BASE]
  if not (base and type(base.image) == "string") then return false end
  local def = {}
  for k, v in pairs(base) do def[k] = v end
  def.id, def.image = RecordPlayerSprite.NAME, beside(base.image)
  def.source = "cart:RecordPlayerSprite"
  sprites[RecordPlayerSprite.NAME] = def
  return true
end

return RecordPlayerSprite
