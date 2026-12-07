-- Polished's variable sprites (constants/sprite_constants.asm, from
-- SPRITE_VARS): an object whose sprite is one of them takes the sprite the
-- slot holds (wVariableSprites, filled by `variablesprite`).
--
-- The engine resolves a variable sprite from its NUMBER ($f0 and up,
-- Crystal's SPRITE_VARS).  The extractor names Polished's objects by
-- Polished's sprite order, so Copycat's object carries "SPRITE_COPYCAT"
-- (Polished's $fd), a name with no sheet: World:pooledNpc spawned nothing
-- and the Copycat was not in her room.  Polished's `variablesprite` writes
-- Polished's slot (`\1 - SPRITE_VARS`, so COPYCAT is 8) and a sprite number
-- in Polished's order, which is the order the engine reads the slot with.
-- So the name is turned back into the engine's number for the same slot.
-- The first four slots (the bedroom's CONSOLE, DOLL_1, DOLL_2, BIG_DOLL)
-- are the same in both games.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local VariableSprites = {}

VariableSprites.SLOTS = {
  SPRITE_CONSOLE = 0, SPRITE_DOLL_1 = 1, SPRITE_DOLL_2 = 2, SPRITE_BIG_DOLL = 3,
  SPRITE_FUCHSIA_GYM_1 = 4, SPRITE_FUCHSIA_GYM_2 = 5, SPRITE_FUCHSIA_GYM_3 = 6,
  SPRITE_FUCHSIA_GYM_4 = 7, SPRITE_COPYCAT = 8, SPRITE_JANINE_IMPERSONATOR = 9,
  SPRITE_LINK_TRAINER = 10,
}
-- Crystal's SPRITE_VARS, where World:resolveSprite reads the slots from.
VariableSprites.ENGINE_VARS = 0xf0
VariableSprites.LAST_SLOT = 10

-- The day-care pair (Route 34's two mons): Polished's SPRITE_DAYCARE_MON_1
-- and _2 by name, which no sheet carries; the engine resolves Crystal's
-- numbers for them, $e0 and $e1, to the deposited mon's icon
-- (World:resolveSprite, GetMonSprite's .BreedMon1 / .BreedMon2).  With the
-- name they resolved to nothing and neither mon was drawn
-- (tools/coverage.lua's first report).
VariableSprites.DAY_CARE = { SPRITE_DAYCARE_MON_1 = 0xe0, SPRITE_DAYCARE_MON_2 = 0xe1 }

-- The engine's sprite value for an object's `sprite`: the number of the
-- same slot (or of the day-care mon), or the sprite unchanged.
function VariableSprites.engineSprite(sprite)
  local slot = type(sprite) == "string" and VariableSprites.SLOTS[sprite]
  if slot then return VariableSprites.ENGINE_VARS + slot end
  return VariableSprites.DAY_CARE[sprite] or sprite
end

-- A slot's sprite by Polished's numbering.  Polished counts its sprites
-- from 0 (`const_def`, SPRITE_NONE is $00) and the cache's spriteOrder
-- lists them from SPRITE_NONE at [1], so Polished's number n is order[n + 1];
-- the engine reads order[n] (Crystal's `const_def 1`), one sprite off:
-- Janine's $1c came out as Erika.  Answers false when the order is not
-- Polished's or the sprite is not a slot (the engine's arm then runs).
function VariableSprites.slotSprite(world, sprite)
  if type(sprite) ~= "number" or sprite < VariableSprites.ENGINE_VARS
      or sprite > VariableSprites.ENGINE_VARS + VariableSprites.LAST_SLOT then
    return false
  end
  local order = world.constants and world.constants.spriteOrder
  if not order or order[1] ~= "SPRITE_NONE" then return false end
  local byte = world.variableSprites and world.variableSprites[sprite - VariableSprites.ENGINE_VARS]
  if not byte or byte == 0 then return nil end
  return order[byte + 1]
end

function VariableSprites.apply(Log)
  local World = require("src.world.gen2.World")
  local resolveSprite = Patch.original(World, "resolveSprite")
  Patch.wrap(World, "resolveSprite", function(self, sprite, ...)
    sprite = VariableSprites.engineSprite(sprite)
    local name = VariableSprites.slotSprite(self, sprite)
    if name ~= false then return name end
    return resolveSprite(self, sprite, ...)
  end)
  -- The new game's slots (InitialVariableSpritesAndMapScenes): the
  -- extractor writes each row's sprite as Polished's name, with its number
  -- in `spriteId`; the slot holds the number (`variablesprite` writes one).
  -- Fuchsia's gym has no callback that fills its four slots, so with the
  -- name in them Janine's doubles never spawned.
  local loadPlayerData = Patch.original(World, "loadPlayerData")
  Patch.wrap(World, "loadPlayerData", function(self, ...)
    for i, row in ipairs(self.initialSprites or {}) do
      if type(row) == "table" and type(row.sprite) == "string" and type(row.spriteId) == "number" then
        self.initialSprites[i] = { slot = row.slot, sprite = row.spriteId, spriteId = row.spriteId }
      end
    end
    return loadPlayerData(self, ...)
  end)
  Log.say("variable sprites: Polished's %d slots", 11)
  return true
end

return VariableSprites
