-- The tables in Goldenrod's PokeCom Center 1F, where Polished's Judge
-- Machine stood.  gpicart's (docs/dev/pokecom-tables-plan.md): the summary
-- already shows every IV and EV, so the machine told nothing new; the
-- corner now holds two glass tables with their stools, the room's own
-- furniture, and people sitting at them who only talk.
--
-- Applied when the data is routed, on the map's def:
--
--   blocks     block columns 11 to 15, rows 0 to 6: plain wall with big
--              palms at its foot, over the
--              room's seating group (`19 07 19 07 19` over `1a 18 1a 18 1a`,
--              the bottom left's), floor below.  The wall screen, the unit
--              and its shadow are gone.
--   bg events  the sixteen around the unit (`special JudgeMachine`) are
--              dropped; the hidden Rare Candy and the Journal stay.
--   callback   MAPCALLBACK_TILES (the screen lit by ENGINE_JUDGE_MACHINE)
--              is dropped.
--   objects    the engineer sits at the first table with one line (no event
--              flag, no walk), the Rocker moves onto the stool at (22, 6),
--              the floating news ball over the old screen goes (gpicart,
--              2026-11-18),
--              and four people sit down: three with a tip about the cart's
--              features and Cap, the coder.
--
-- A stool is a FLOOR cell drawn with the stool's four tiles ($0c $0d $1c
-- $1d of the tileset): block $19 has one in each cell of its left column,
-- $18 one in each cell of its top row (data/tilesets/pokecom_center_
-- metatiles.bin).  PokecomTables.STOOLS says so; the driver checks it
-- against the tileset the game loaded.
local MODULE = ...
local ROOT = (MODULE or ""):gsub("PokecomTables$", "")

local PokecomTables = {}

PokecomTables.MAP = "GOLDENROD_POKECOM_CENTER_1F"
PokecomTables.PREFIX = "cart:pokecom:"
PokecomTables.MACHINE_SPECIAL = "JudgeMachine"

-- The corner: block columns 11 to 15 from row 0 (gpicart, 2026-11-18: one
-- block right of the plan's 10 to 14, so no empty strip is left by the
-- right wall).  A rug under the tables and palms against the wall: the
-- blocks below.
PokecomTables.BLOCK_X = 11
-- $100-$106 are the cart's (Tilesets.EXTRA_BLOCKS): the big palms against the
-- wall ($100/$102 their leaves at the wall's foot, $101/$103 their pots), and
-- one wide rug under the tables ($104 left, $105 middle, $106 right).  Block
-- column 12 keeps the plain foot: the hidden Rare Candy is at (24, 3).
-- (gpicart, 2026-11-18.)
PokecomTables.BLOCKS = {
  { 0x1c, 0x1c, 0x1c, 0x1c, 0x1c },
  { 0x100, 0x0d, 0x100, 0x0d, 0x102 },
  { 0x101, 0x01, 0x101, 0x01, 0x103 },
  { 0x19, 0x07, 0x19, 0x07, 0x19 },
  { 0x1a, 0x18, 0x1a, 0x18, 0x1a },
  { 0x01, 0x104, 0x105, 0x106, 0x01 },
  { 0x01, 0x01, 0x01, 0x01, 0x01 },
}
-- The bottom wall's two small palm blocks ($15, which gpicart found looked
-- wrong beside the big ones) become big palms: { block column, row, id }.
PokecomTables.BOTTOM = { { 12, 7, 0x14 }, { 14, 7, 0x16 } }

-- The stool cells of a block, as { dx, dy } inside it.
PokecomTables.STOOLS = {
  [0x19] = { { 0, 0 }, { 0, 1 } },
  [0x18] = { { 0, 0 }, { 1, 0 } },
}
-- The stool's tiles, top left to bottom right.
PokecomTables.STOOL_TILES = { 0x0c, 0x0d, 0x1c, 0x1d }

-- The two people Polished had there.
PokecomTables.ENGINEER = { sprite = "SPRITE_ENGINEER", x = 23, y = 10 }
PokecomTables.ROCKER = { sprite = "SPRITE_ROCKER", x = 21, y = 6 }

-- Who sits where.  `facing` looks at the table.
PokecomTables.SEATS = {
  rocker = { x = 22, y = 6, facing = "right" },
  engineer = { x = 26, y = 6, facing = "left" },
  dexnav = { x = 24, y = 8, facing = "up", sprite = "SPRITE_SCIENTIST" },
  missions = { x = 30, y = 6, facing = "left", sprite = "SPRITE_TEACHER" },
  rematch = { x = 28, y = 8, facing = "up", sprite = "SPRITE_ACE_TRAINER_M" },
  -- Cap's coat in another colour than Saffron's employees' grey (gpicart,
  -- 2026-11-18).
  cap = { x = 29, y = 8, facing = "up", sprite = "SPRITE_SILPH_EMPLOYEE", palette = "PAL_OW_AZURE", paletteId = 10 },
}
PokecomTables.NEW = { "dexnav", "missions", "rematch", "cap" }

-- The lines: 18 glyphs a line (\n a new line, \f a new box, \v a scroll).
PokecomTables.LINES = {
  engineer = "I meant to build\na Judge Machine.\fA computer the\nsize of a room!\f"
    .. "Then somebody put\nevery stat's\vpotential and\veffort right on\vthe summary.\f"
    .. "So now I sit here.\nThe stools are\vnice.",
  dexnav = "Open DEXNAV from\nthe START menu.\fIt lists every\nPokémon on the\vroute, by time\vand by rod.\f"
    .. "One you haven't\ncaught? Pick it\vand call it out\vto battle!",
  missions = "Every Center has\na missions board\vby the Journal.\f"
    .. "Three new ones a\nday, and a prize\vfor each one!\f"
    .. "Your Pokégear's\nAGENDA keeps\vtrack of them.",
  rematch = "A trainer I beat\nwanted to go\vagain. So did I!\f"
    .. "Turn on REMATCH in\nOPTIONS and talk\vto a beaten\vtrainer.\f"
    .. "They'll battle you\nagain, for EXP.\vand money!",
  cap = "Hey! I'm Cap.\fNot the rival!\nWell, that's also\vme. I'm the coder.\f"
    .. "I'm the one who\nmade Gleaming\vCrystal.\f"
    .. "If you find a bug,\ncome and tell me.\vI'll say it's a\vfeature.\f"
    .. "Thanks for\nplaying!",
}

function PokecomTables.key(who) return PokecomTables.PREFIX .. who end

-- The blocks of the corner written into `def` (a copy of its blocks, so a
-- shared table is left alone).
function PokecomTables.writeBlocks(def)
  local blocks = {}
  for i, b in ipairs(def.blocks or {}) do blocks[i] = b end
  for row, ids in ipairs(PokecomTables.BLOCKS) do
    for col, id in ipairs(ids) do
      blocks[(row - 1) * def.width + PokecomTables.BLOCK_X + col] = id
    end
  end
  for _, b in ipairs(PokecomTables.BOTTOM) do
    blocks[b[2] * def.width + b[1] + 1] = b[3]
  end
  def.blocks = blocks
end

-- The stool cells of `def` { [y * 4096 + x] = true }, from its blocks.
function PokecomTables.stoolCells(def)
  local out = {}
  for by = 0, (def.height or 0) - 1 do
    for bx = 0, (def.width or 0) - 1 do
      for _, d in ipairs(PokecomTables.STOOLS[def.blocks[by * def.width + bx + 1]] or {}) do
        out[(by * 2 + d[2]) * 4096 + bx * 2 + d[1]] = true
      end
    end
  end
  return out
end

-- Whether the script runs the Judge Machine.
local function machineScript(script)
  for _, cmd in ipairs(script or {}) do
    if cmd.op == "special" and cmd.special == PokecomTables.MACHINE_SPECIAL then return true end
  end
  return false
end
PokecomTables.machineScript = machineScript

local function movement(facing)
  local Objects = require(ROOT .. "Objects")
  local name = "STANDING_" .. facing:upper()
  return Objects.CRYSTAL_MOVEMENT[name], "SPRITEMOVEDATA_" .. name
end

local function seat(obj, at)
  obj.x, obj.y = at.x, at.y
  obj.movement, obj.polishedMovement = movement(at.facing)
  obj.movementId = obj.movement
  obj.radius = { x = 0, y = 0 }
end

-- The machine's bg events and the screen's callback out of `def`.
local function dropMachine(def, scripts)
  local bgs = {}
  for _, bg in ipairs(def.bgEvents or {}) do
    if not machineScript(scripts and bg.scriptKey and scripts[bg.scriptKey]) then bgs[#bgs + 1] = bg end
  end
  def.bgEvents = bgs
  local callbacks = {}
  for _, cb in ipairs(def.callbacks or {}) do
    if cb.callback ~= "MAPCALLBACK_TILES" then callbacks[#callbacks + 1] = cb end
  end
  def.callbacks = callbacks
end

-- The floating news ball (Polished's ICE_BOULDER on POKECOM_NEWS) out, the
-- objects after it renumbered.
PokecomTables.NEWS_MOVEMENT = "SPRITEMOVEDATA_POKECOM_NEWS"
local function dropNews(def)
  local kept = {}
  for _, o in ipairs(def.objects) do
    if o.polishedMovement ~= PokecomTables.NEWS_MOVEMENT then
      kept[#kept + 1] = o
      o.index = #kept
    end
  end
  def.objects = kept
end

-- Polished's engineer and Rocker onto their stools.  Returns how many moved.
local function seatPolished(def)
  local S, E, R = PokecomTables.SEATS, PokecomTables.ENGINEER, PokecomTables.ROCKER
  local moved = 0
  for _, o in ipairs(def.objects) do
    if o.sprite == E.sprite and o.x == E.x and o.y == E.y then
      seat(o, S.engineer)
      o.eventFlag, o.script, o.command = nil, nil, nil
      o.scriptKey = PokecomTables.key("engineer")
      o.type, o.typeId = "OBJECTTYPE_SCRIPT", 0
      o.cartPokecom = "engineer"
      moved = moved + 1
    elseif o.sprite == R.sprite and o.x == R.x and o.y == R.y then
      seat(o, S.rocker)
      o.cartPokecom = "rocker"
      moved = moved + 1
    end
  end
  return moved
end

-- Everything, once (the new people are tagged).  Returns how many people
-- went in or moved.
function PokecomTables.install(maps, scripts, text, sprites)
  local def = maps and maps[PokecomTables.MAP]
  if type(def) ~= "table" then return 0 end
  def.objects = def.objects or {}
  for _, o in ipairs(def.objects) do
    if o.cartPokecom then return 0 end
  end
  PokecomTables.writeBlocks(def)
  dropMachine(def, scripts)
  dropNews(def)
  local moved = seatPolished(def)
  local object = require(ROOT .. "OrangeGyms").object
  for _, who in ipairs(PokecomTables.NEW) do
    local at = PokecomTables.SEATS[who]
    local index = #def.objects + 1
    local extra = { scriptKey = PokecomTables.key(who), cartPokecom = who }
    if at.palette then extra.palette, extra.paletteId = at.palette, at.paletteId end
    def.objects[index] = object(index, at.x, at.y, at.sprite, at.facing, sprites, extra)
    moved = moved + 1
  end
  for who, line in pairs(PokecomTables.LINES) do
    local key = PokecomTables.key(who)
    if scripts then scripts[key] = { { op = "jumptextfaceplayer", text = key } } end
    if text then text[key] = line .. "{DONE}" end
  end
  return moved
end

function PokecomTables.apply(mod, Log)
  local d = mod.game and mod.game.data
  local n = 0
  if d then
    n = PokecomTables.install(d.gen2Maps, d.gen2Scripts, d.gen2Text, rawget(d, "gen2Sprites") or d.sprites)
  end
  if Log then Log.say("pokecom tables: the Judge Machine's corner, %d people seated", n) end
  return n
end

return PokecomTables
