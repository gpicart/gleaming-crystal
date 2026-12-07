-- The move tutors' sprite (docs/dev/tutor-sprite-and-places-plan.md, PR 1).
--
-- In Polished 3.2.3 a move tutor looks like anybody else: the 29 tutors of
-- the regions (the Goldenrod punch tutor among them) wear 17 sprites, each
-- shared with ordinary people.  gpicart asked for one sprite that only the
-- tutors wear, so a tutor is known from far away: a mortarboard and a
-- gown, with shoes, always purple.
--
-- The cart draws it as it draws the record player (RecordPlayerSprite.lua):
-- six 16x16 frames in the four shades of every overworld sheet (white is
-- colour 0), in the engine's order (data/sprites/facings.asm): standing
-- down, up and left, then walking down, up and left.  The engine flips the
-- left frames for right and the walking frames for the other step.  The
-- sheet is baked at Convert beside Polished's sage.png, and the sprite def
-- is a copy of SPRITE_SAGE's (a walking person) on it, in purple.
--
-- Who wears it: every object whose script teaches a fixed move through
-- `special Special_MoveTutor` (a `setval` of a move before it), found by
-- following the object's script and every script it jumps or calls to.
-- Cianwood's Move Maniac also calls the tutor, with `setval NO_MOVE` (0):
-- he gives back a forgotten move, teaches none, and keeps his sprite, as the
-- Day-Care couple's daughter, who teaches egg moves (EggTutor.lua).  The
-- house's Tutor Master (HouseServices.lua) wears it too.
local TutorSprite = {}

TutorSprite.NAME = "SPRITE_CART_MOVE_TUTOR"
TutorSprite.BASE = "SPRITE_SAGE"
TutorSprite.SOURCE = "sage.png"
TutorSprite.FILE = "cart_move_tutor.png"
TutorSprite.FRAMES = 6
TutorSprite.PALETTE = "PAL_OW_PURPLE"
TutorSprite.PALETTE_ID = 4
TutorSprite.SPECIAL = "Special_MoveTutor"

-- "." white, "l" light (skin), "d" dark (the gown), "#" black.
local FRONT = {
  "......####......",
  "...##########...",
  ".##############.",
  "...##########.#.",
  "...#dddddddd#.#.",
  "..############d.",
  ".#l#dllddlld#l#.",
  ".#llll#ll#llll#.",
  "..##ll#ll#ll##..",
  "..###llddll###..",
  ".#dd##llll##dd#.",
  ".#dd#d#ll#d#dd#.",
  "..###dd##dd###..",
  "...#dddddddd#...",
  "...#l######l#...",
  "....###..###....",
}
local BACK = {
  "......####......",
  "...##########...",
  ".##############.",
  ".#.##########...",
  ".#.#dddddddd#...",
  ".d############..",
  ".#l#dddddddd#l#.",
  ".#llddddddddll#.",
  "..##lddddddl##..",
  "..###llllll###..",
  ".#dd########dd#.",
  ".#dd#dddddd#dd#.",
  "..###dddddd###..",
  "...#dddddddd#...",
  "...#l######l#...",
  "....###..###....",
}
local LEFT = {
  "......####......",
  "...##########...",
  ".##############.",
  ".#.##########...",
  ".#.#dddddddd#...",
  ".d.##########...",
  "...#dllddddd#...",
  "...#l#lldddd#...",
  "...#l#lldlld#...",
  "....#ddllll#....",
  ".....#ldl##.....",
  "....##dddd##....",
  "....#dllddd#....",
  "....#dllddd#....",
  "....#######.....",
  "...#ll#####.....",
}

-- A walking frame: the standing one a pixel lower (its lowest rows dropped
-- for a gown's hem and one shoe; the other foot is up).
local function walking(stand, feet)
  local out = { ("."):rep(16) }
  for i = 1, 12 do out[#out + 1] = stand[i] end
  for _, row in ipairs(feet) do out[#out + 1] = row end
  return out
end

TutorSprite.FRAMES_ROWS = {
  FRONT, BACK, LEFT,
  walking(FRONT, { "...#dddddddd#...", "...#l#####.##...", "....###........." }),
  walking(BACK, { "...#dddddddd#...", "...#l#####.##...", "....###........." }),
  walking(LEFT, { "...#dlldddd##...", "..#ll#######....", "..####...###...." }),
}
TutorSprite.SHADES = { ["."] = 1, l = 2 / 3, d = 1 / 3, ["#"] = 0 }

-- The sheet: 16 x 96, the six frames.
function TutorSprite.bake(newImageData)
  local out = newImageData(16, 16 * TutorSprite.FRAMES)
  for frame, rows in ipairs(TutorSprite.FRAMES_ROWS) do
    for y, row in ipairs(rows) do
      for x = 1, 16 do
        local v = TutorSprite.SHADES[row:sub(x, x)] or 1
        out:setPixel(x - 1, (frame - 1) * 16 + y - 1, v, v, v, 1)
      end
    end
  end
  return out
end

local function beside(image)
  return (image:gsub(TutorSprite.SOURCE:gsub("%p", "%%%0") .. "$", TutorSprite.FILE))
end

-- Convert's step: the sheet beside the source in the cache.
function TutorSprite.convert(cache)
  local def = (cache:data("sprites") or {})[TutorSprite.BASE]
  local image = def and def.image
  if type(image) ~= "string" then return 0 end
  local baked = TutorSprite.bake(love.image.newImageData)
  cache:write(beside(image), baked:encode("png"):getString())
  return 1
end

-- The move a script teaches through the tutor: the `setval` before
-- `special Special_MoveTutor`, in the script at `key` or any it reaches.
-- Answers the move's id, 0 for the Move Maniac's (no move), nil for none.
function TutorSprite.taughtMove(scripts, key)
  if type(scripts) ~= "table" or type(key) ~= "string" then return nil end
  local seen, queue = {}, { key }
  while #queue > 0 do
    local k = table.remove(queue)
    local list = not seen[k] and scripts[k]
    seen[k] = true
    for i, row in ipairs(type(list) == "table" and list or {}) do
      if type(row) == "table" then
        if row.op == "special" and row.special == TutorSprite.SPECIAL then
          for j = i - 1, 1, -1 do
            local prev = list[j]
            if type(prev) == "table" and prev.op == "setval" then
              return type(prev.args) == "table" and tonumber(prev.args[1]) or nil
            end
          end
          return nil
        end
        if type(row.script) == "string" then queue[#queue + 1] = row.script end
      end
    end
  end
  return nil
end

-- Whether a map object is a move tutor (teaches a move, not the Maniac).
function TutorSprite.isTutor(obj, scripts)
  local move = type(obj) == "table" and TutorSprite.taughtMove(scripts, obj.scriptKey)
  return move ~= nil and move ~= 0
end

-- Puts an object on the tutors' sprite, in purple.
function TutorSprite.dress(obj)
  obj.sprite = TutorSprite.NAME
  obj.palette, obj.paletteId = TutorSprite.PALETTE, TutorSprite.PALETTE_ID
  return obj
end

-- The sprite def (a copy of SPRITE_SAGE's on the cart's sheet, purple) and
-- every tutor of the maps dressed in it.  Answers the number of tutors (0
-- when the def could not be made: nobody is moved then).  Running it twice
-- changes nothing.
function TutorSprite.apply(sprites, maps, scripts)
  local base = sprites and sprites[TutorSprite.BASE]
  if not (base and type(base.image) == "string") then return 0 end
  local def = {}
  for k, v in pairs(base) do def[k] = v end
  def.id, def.image = TutorSprite.NAME, beside(base.image)
  def.palette, def.paletteId = TutorSprite.PALETTE, TutorSprite.PALETTE_ID
  def.source = "cart:TutorSprite"
  sprites[TutorSprite.NAME] = def
  local dressed = 0
  for _, map in pairs(maps or {}) do
    for _, obj in ipairs(type(map) == "table" and map.objects or {}) do
      if TutorSprite.isTutor(obj, scripts) then
        TutorSprite.dress(obj)
        dressed = dressed + 1
      end
    end
  end
  return dressed
end

return TutorSprite
