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
-- SPRITE_BALL_CUT_TREE is standing frames: the ball (down) and the cut tree
-- (up).  STILL would draw the ball, so the cut tree stands up.  Fruit trees
-- get a sheet of their own (FruitTrees.lua) and the rows that draw through a
-- facing of their own a def of cells (FacingCells.lua): theirs here only
-- have to be fixed.  POKEMON is Crystal's bouncing icon (OBJECT_ACTION_BOUNCE).
Objects.NEAREST = {
  CUTTABLE_TREE = "STANDING_UP",
  SNORLAX = "BIGDOLLSYM",
  BIG_GYARADOS = "STILL",
  BIG_HO_OH = "STILL",
  BIG_LUGIA = "STILL",
  SWIM_AROUND = "SWIM_WANDER",
  SWIM_UP_DOWN = "SWIM_WANDER",
  SWIM_LEFT_RIGHT = "SWIM_WANDER",
  FRUIT = "STILL",
  STANDING_DOWN_FLIP = "STILL",
  STANDING_UP_FLIP = "STILL",
  POKECOM_NEWS = "STANDING_LEFT",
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
  ADMIN_MEOWTH = "POKEMON",
  RATTATA_BACK = "POKEMON",
  AQUARIUM_TOP = "POKEMON",
  AQUARIUM_BOTTOM = "POKEMON",
  SPINARAK_CART = "STANDING_DOWN",
  PAGODA_LEFT = "STANDING_DOWN",
  PAGODA_RIGHT = "STANDING_UP",
  RADIO_DISH = "STANDING_DOWN",
  LILYPAD = "STANDING_DOWN",
}

-- SPRITEMOVEDATA_MICROPHONE (Piers' microphone in GOLDENROD_UNDERGROUND, on
-- SPRITE_PIDGEOTTO_SIDE) draws the third frame's tiles $08-$0b, unflipped,
-- and the row carries FIXED_FACING so jumptextfaceplayer never turns it.
-- STANDING_LEFT draws those tiles; patchMicrophone keeps it from turning.
-- (Its 4 px drop: FacingCells.DROP.)  STILL drew the down frame, which is
-- the Pidgeotto.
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
-- The microphone faces left for good (see above).
function Objects.patchMicrophone(NPC)
  local new = Patch.original(NPC, "new")
  Patch.wrap(NPC, "new", function(mapId, objDef, ...)
    local npc = new(mapId, objDef, ...)
    if npc and Objects.isMicrophone(objDef) then
      npc.facing = "left"
      npc.fixedFacing = true
    end
    return npc
  end)
end

-- LOW_PRIORITY (data/sprites/map_objects.asm): the object is drawn under
-- everybody, whichever row it is on.  The player rides a Spinarak cart,
-- stands on the Yellow Forest's lily pads and walks under the arches' trees.
Objects.UNDERFOOT = {
  SPRITEMOVEDATA_SPINARAK_CART = true, SPRITEMOVEDATA_LILYPAD = true,
  SPRITEMOVEDATA_ARCH_TREE_LEFT = true, SPRITEMOVEDATA_ARCH_TREE_RIGHT = true,
}
-- The engine draws people by their pixel row (World's drawOrder), so such an
-- object is lifted this far for the sort and drawn as much lower.
Objects.UNDERFOOT_LIFT = 17

local function lift(npcs, by)
  for _, npc in ipairs(npcs or {}) do
    local movement = npc.def and npc.def.polishedMovement
    if Objects.UNDERFOOT[movement] then
      npc.py = npc.py - by
      npc.spriteYOffset = (npc.spriteYOffset or 0) + by
    end
  end
end

function Objects.patchUnderfoot(World)
  local draw = Patch.original(World, "drawPeople")
  Patch.wrap(World, "drawPeople", function(self, ...)
    -- The engine calls itself back at the screen's own scale.
    if self.cartLifted then return draw(self, ...) end
    self.cartLifted = true
    lift(self.npcs, Objects.UNDERFOOT_LIFT)
    local ok, err = pcall(draw, self, ...)
    lift(self.npcs, -Objects.UNDERFOOT_LIFT)
    self.cartLifted = nil
    if not ok then error(err, 0) end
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
