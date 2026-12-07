-- Polished's object_events in the shape Crystal's engine reads, and the
-- object time-of-day masks on Polished's clock.
--
-- Two fields of an object_event mean something else in the cache:
--
--   * `movement` is the SPRITEMOVEDATA_* name.  The engine reads a number
--     and keys its tables on Crystal's numbering (src/world/gen2/Npc.lua:
--     the facing, the walk pattern, FIXED_FACING_MOVE, the big dolls).
--     Polished keeps Crystal's numbers up to SPINRANDOM_FAST ($0a) and
--     renumbers from there (its $0c is CUTTABLE_TREE, its $10 POKEMON).  So
--     the cart writes Crystal's number for the same name, and for the rows
--     Crystal does not have, the nearest row Crystal does (MOVEMENT below).
--     With Crystal's numbers in the data, the engine's own tables answer
--     right, and FIXED_FACING_MOVE does not need the copy the plan expected.
--   * `timeOfDay` is Polished's one byte of period bits (MORN 1, DAY 2,
--     NITE 4, EVE 8; 255 is "always").  The engine reads `hours`, Crystal's
--     two bytes, where {-1, bits} is the same kind of bitmask.  So the cart
--     writes {-1, bits}, or {-1, -1} for "always".
--
-- The mask itself comes from World:clockTimeMask, which answers Crystal's
-- three periods on Crystal's hours.  The cart replaces it with one that
-- answers Polished's four periods on Polished's hours (MapPalettes.clockDaytime),
-- so the evening Mom stands where Polished puts her from 17:00 to 20:59.
-- That is a patch of an engine module: docs/dev/cart-seams.md.
--
-- Two object types have no script of their own in the cache, and the engine
-- starts a talk only from `scriptKey` (World's A-press arm):
--
--   * OBJECTTYPE_COMMAND (5): the sight byte is a script command and the
--     object's pointer its operands (Polished's TryObjectEvent .command).
--     The extractor decoded it into `command` (`jumptextfaceplayer`,
--     `jumptext`, `jumpstd`, `pokemart`, `fruittree`, `trade`, `end`).
--     The cart gives each a one-command script, "cart:obj:<map>:<n>".
--   * OBJECTTYPE_POKEMON (4): Polished's `showcrytext text, species`: the
--     text, the species' cry, a button.  Same, as the commands that spell
--     it.
--
-- The cache's own values stay in `polishedMovement` and `polishedTimeOfDay`,
-- so running this twice changes nothing.  The pass writes into tables the
-- cart itself put in game.data (DataRouting), so it adds no seam of its own.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Objects = {}

-- Crystal's SPRITEMOVEDATA_* numbers (pokecrystal constants/map_object_constants.asm).
Objects.CRYSTAL_MOVEMENT = {
  STILL = 0x01, WANDER = 0x02, SPINRANDOM_SLOW = 0x03, WALK_UP_DOWN = 0x04,
  WALK_LEFT_RIGHT = 0x05, STANDING_DOWN = 0x06, STANDING_UP = 0x07,
  STANDING_LEFT = 0x08, STANDING_RIGHT = 0x09, SPINRANDOM_FAST = 0x0a,
  PLAYER = 0x0b, FOLLOWING = 0x13, SCRIPTED = 0x14, BIGDOLLSYM = 0x15,
  POKEMON = 0x16, SUDOWOODO = 0x17, SMASHABLE_ROCK = 0x18,
  STRENGTH_BOULDER = 0x19, FOLLOWNOTEXACT = 0x1a, SHADOW = 0x1b, EMOTE = 0x1c,
  SCREENSHAKE = 0x1d, SPINCOUNTERCLOCKWISE = 0x1e, SPINCLOCKWISE = 0x1f,
  BIGDOLLASYM = 0x20, BIGDOLL = 0x21, BOULDERDUST = 0x22, GRASS = 0x23,
  SWIM_WANDER = 0x24,
}

-- Polished's rows that Crystal has no row for, as the Crystal row that
-- draws and moves closest.  None is on the New Bark maps; they are here so
-- no object anywhere is left with a name for a movement.
--
-- SPRITE_BALL_CUT_FRUIT is three standing frames: the ball (down), the cut
-- tree (up) and the fruit (left).  Polished picks the frame with its own
-- facings (FACING_CUT_TREE is the up frame's tiles; the fruit trees draw
-- one fruit tile of the left frame), so the cut tree stands up; STILL
-- would draw the ball.  Fruit trees get a sheet of their own
-- (FruitTrees.lua), so their row only has to be fixed.
Objects.NEAREST = {
  CUTTABLE_TREE = "STANDING_UP",
  SNORLAX = "BIGDOLLSYM",
  BIG_GYARADOS = "BIGDOLLSYM",
  SWIM_AROUND = "SWIM_WANDER",
  SWIM_UP_DOWN = "SWIM_WANDER",
  SWIM_LEFT_RIGHT = "SWIM_WANDER",
  FRUIT = "STILL",
  STANDING_DOWN_FLIP = "STANDING_DOWN",
  STANDING_UP_FLIP = "STANDING_UP",
  POKECOM_NEWS = "STILL",
  MUSEUM_DRILL_DOWN = "STILL",
  MUSEUM_DRILL_UP = "STILL",
  ARCH_TREE_LEFT = "STILL",
  ARCH_TREE_RIGHT = "STILL",
  SAILBOAT_TOP = "STILL",
  SAILBOAT_BOTTOM = "STILL",
  ALOLAN_EXEGGUTOR = "STILL",
  TINY_WINDOWS = "STILL",
  PLACEHOLDER_UP = "STANDING_UP",
  MICROPHONE = "STANDING_LEFT",
}

-- SPRITEMOVEDATA_MICROPHONE (Piers' microphone in WAREHOUSE_ENTRANCE, on
-- SPRITE_PIDGEOTTO_SIDE) draws through FACING_MICROPHONE
-- (data/sprites/facings.asm): the third frame's tiles $08-$0b, unflipped,
-- 4 px lower, and the row carries FIXED_FACING so jumptextfaceplayer never
-- turns it.  STANDING_LEFT draws those tiles; the turn and the offset are
-- put back on the object in patchMicrophone.  STILL drew the down frame,
-- which is the Pidgeotto.
Objects.MICROPHONE_Y_OFFSET = 4

function Objects.isMicrophone(objDef)
  local m = type(objDef) == "table" and objDef.polishedMovement
  return m == "MICROPHONE" or m == "SPRITEMOVEDATA_MICROPHONE"
end

-- Polished's period bits (wTimeOfDay: MORN 0, DAY 1, NITE 2, EVE 3).
Objects.PERIOD_BIT = { MORN = 1, DAY = 2, NITE = 4, EVE = 8 }
Objects.ALWAYS = 255

local PREFIX = "SPRITEMOVEDATA_"

-- Crystal's number for a cache movement name; the second value says how it
-- was found: "same", "nearest" or "unknown" (STILL).
function Objects.movementFor(name)
  local short = type(name) == "string" and name:gsub("^" .. PREFIX, "") or nil
  if short and Objects.CRYSTAL_MOVEMENT[short] then
    return Objects.CRYSTAL_MOVEMENT[short], "same"
  end
  local near = short and Objects.NEAREST[short]
  if near then return Objects.CRYSTAL_MOVEMENT[near], "nearest" end
  return Objects.CRYSTAL_MOVEMENT.STILL, "unknown"
end

function Objects.hoursFor(timeOfDay)
  if timeOfDay == nil or timeOfDay == Objects.ALWAYS then return { -1, -1 } end
  return { -1, timeOfDay % 16 }
end

Objects.COMMAND, Objects.POKEMON = 5, 4
Objects.SCRIPT_PREFIX = "cart:obj:"

-- The script an object without one gets, or nil.
function Objects.scriptFor(obj)
  if obj.typeId == Objects.COMMAND and type(obj.command) == "table" and obj.command.op then
    local row = {}
    for k, v in pairs(obj.command) do row[k] = v end
    return { row, { op = "end" } }
  end
  if obj.typeId == Objects.POKEMON and obj.text and obj.monIcon then
    local species = obj.monIcon.species
    return {
      { op = "opentext" }, { op = "writetext", text = obj.text },
      { op = "cry", id = species, species = species, args = { species } },
      { op = "waitsfx" }, { op = "waitbutton" }, { op = "closetext" }, { op = "end" },
    }
  end
  return nil
end

function Objects.normalize(def, mapId, scripts)
  local counts = { same = 0, nearest = 0, unknown = 0, timed = 0, scripted = 0 }
  for n, obj in ipairs(def.objects or {}) do
    if obj.polishedMovement == nil and type(obj.movement) == "string" then
      obj.polishedMovement, obj.polishedTimeOfDay = obj.movement, obj.timeOfDay
      local number, how = Objects.movementFor(obj.movement)
      obj.movement = number
      counts[how] = counts[how] + 1
      obj.hours = Objects.hoursFor(obj.timeOfDay)
      if obj.hours[2] ~= -1 then counts.timed = counts.timed + 1 end
    end
    if scripts and not obj.scriptKey then
      local script = Objects.scriptFor(obj)
      if script then
        local key = Objects.SCRIPT_PREFIX .. tostring(mapId) .. ":" .. tostring(obj.index or n)
        scripts[key] = script
        obj.scriptKey = key
        counts.scripted = counts.scripted + 1
      end
    end
  end
  return counts
end

function Objects.apply(maps, scripts)
  local total = { same = 0, nearest = 0, unknown = 0, timed = 0, scripted = 0 }
  for id, def in pairs(maps) do
    if type(def) == "table" then
      local c = Objects.normalize(def, id, scripts)
      for k, v in pairs(c) do total[k] = total[k] + v end
    end
  end
  return total
end

-- The patch: NPC.new gives a microphone object its fixed left facing and
-- FACING_MICROPHONE's 4 px drop (see Objects.NEAREST above).
function Objects.patchMicrophone(NPC)
  local new = Patch.original(NPC, "new")
  Patch.wrap(NPC, "new", function(mapId, objDef, ...)
    local npc = new(mapId, objDef, ...)
    if npc and Objects.isMicrophone(objDef) then
      npc.facing = "left"
      npc.fixedFacing = true
      npc.spriteYOffset = Objects.MICROPHONE_Y_OFFSET
    end
    return npc
  end)
end

-- The patch: World:clockTimeMask on Polished's periods.  `daytime` is the
-- cart's clock (MapPalettes.clockDaytime).
function Objects.patchClock(World, daytime)
  Patch.replace(World, "clockTimeMask", function(self)
    return Objects.PERIOD_BIT[daytime(self:hour())] or Objects.PERIOD_BIT.DAY
  end)
end

return Objects
