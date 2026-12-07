-- Polished's unique wild moves (engine/battle/unique_wild_moves.asm,
-- data/pokemon/unique_wild_moves.asm), which the engine lacks.
--
-- LoadEnemyMon calls CheckUniqueWildMove on every wild mon: when the
-- player's landmark, the mon's species and (for a row that names one) its
-- form match a row, the mon is taught the row's move.  Most rows teach it
-- half the time (a random byte doubled carries); the Team Rocket base's
-- Explosion (MAHOGANY_TOWN), Union Cave's Lapras and the surfing Pikachu
-- always.  The move goes in the first empty slot from the second on, or
-- over the first when all four are full.  A Pikachu taught Fly becomes the
-- flying Pikachu (.UseFlyingPikachu): Yellow Forest's grass has them, half
-- of its plain Pikachu.
--
-- ROWS is the 3.2.3 ROM's table (UniqueWildMoves, 6b:5970) without its
-- placeholder rows (move 0).  The mon is built by the engine (Mon.new with
-- `wild`, every wild battle's); the move goes on once its form is known.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local UniqueWildMoves = {}

UniqueWildMoves.ROWS = {
  -- event mons (always)
  { "MAHOGANY_TOWN", "VOLTORB", "EXPLOSION" },
  { "MAHOGANY_TOWN", "KOFFING", "EXPLOSION" },
  { "MAHOGANY_TOWN", "GEODUDE", "EXPLOSION" },
  { "UNION_CAVE", "LAPRAS", "SHELL_SMASH" },
  -- wild mons
  { "CHERRYGROVE_BAY", "CORSOLA", "SUCKER_PUNCH" },
  { "SPROUT_TOWER", "BELLSPROUT", "GROWTH" },
  { "ROUTE_32_COAST", "FLAAFFY", "PURSUIT" },
  { "RUINS_OF_ALPH", "SHUCKLE", "ANCIENTPOWER" },
  { "SLOWPOKE_WELL", "SLOWPOKE", "GROWTH" },
  { "ROUTE_34_COAST", "STARYU", "DREAM_EATER" },
  { "MURKY_SWAMP", "MISDREAVUS", "SUCKER_PUNCH" },
  { "MAGNET_TUNNEL", "MAGNEMITE", "PSYBEAM" },
  { "GOLDENROD_HARBOR", "PSYDUCK", "ENCORE" },
  { "QUIET_CAVE", "MUNCHLAX", "GIGA_IMPACT" },
  { "LAKE_OF_RAGE", "MAGIKARP", "HYDRO_PUMP" },
  { "SILVER_CAVE", "TYRANITAR", "DRAGON_DANCE" },
  { "VIRIDIAN_FOREST", "PIKACHU", "DISARM_VOICE" },
  { "CERULEAN_CAVE", "MACHAMP", "METRONOME" },
  { "CERULEAN_CAVE", "GOLEM", "METRONOME" },
  { "CERULEAN_CAVE", "GENGAR", "METRONOME" },
  { "CERULEAN_CAVE", "ALAKAZAM", "METRONOME" },
  { "CERULEAN_CAPE", "POLIWHIRL", "METRONOME" },
  { "DIGLETTS_CAVE", "DUGTRIO", "SCREECH" },
  { "ROCK_TUNNEL", "ELECTABUZZ", "METRONOME" },
  { "DIM_CAVE", "GRAVELER", "SUCKER_PUNCH" },
  { "DIM_CAVE", "RHYDON", "CRUNCH" },
  { "SOUL_HOUSE", "HAUNTER", "MOONBLAST" },
  { "SOUL_HOUSE", "MISDREAVUS", "HEAL_BELL" },
  { "LAV_RADIO_TOWER", "MAROWAK", "PERISH_SONG" },
  { "LUCKY_ISLAND", "CHANSEY", "TRI_ATTACK" },
  { "SAFARI_ZONE", "TANGELA", "LEECH_SEED" },
  { "SAFARI_ZONE", "TAUROS", "STOMP" },
  { "SAFARI_ZONE", "PINSIR", "SLASH" },
  { "URAGA_CHANNEL", "TENTACRUEL", "RECOVER" },
  { "SCARY_CAVE", "GOLBAT", "HYPNOSIS" },
  { "SCARY_CAVE", "LANTURN", "SUCKER_PUNCH" },
  { "SEAFOAM_ISLANDS", "JYNX", "METRONOME" },
  { "POKEMON_MANSION", "WEEZING", "CRUNCH" },
  { "POKEMON_MANSION", "RAPIDASH", "NASTY_PLOT" },
  { "CINNABAR_VOLCANO", "MAGMAR", "METRONOME" },
  { "ROCKY_BEACH", "DONPHAN", "LOW_KICK" },
  { "NOISY_FOREST", "PINECO", "PAIN_SPLIT" },
  { "SHRINE_RUINS", "HYPNO", "METRONOME" },
  { "SHAMOUTI_TUNNEL", "GOLBAT", "OUTRAGE" },
  { "WARM_BEACH", "SEADRA", "FLAMETHROWER" },
  { "FIRE_ISLAND", "HOUNDOOM", "SUCKER_PUNCH" },
  { "ICE_ISLAND", "WEAVILE", "LOW_KICK" },
  { "LIGHTNING_ISLAND", "ELECTRODE", "SUCKER_PUNCH" },
  { "ROUTE_23", "GYARADOS", "POWER_WHIP" },
  { "ROUTE_44", "AIPOM", "ROCK_BLAST" },
  { "ROUTE_49", "PARASECT", "CONFUSE_RAY" },
  -- `form`: false is the plain form only, a name that form only.
  { "YELLOW_FOREST", "PIKACHU", "FLY", form = false },
  { "YELLOW_FOREST", "PIKACHU", "SURF", form = "PIKACHU_SURF_FORM" },
}

-- The landmarks whose rows always teach (the event mons), and the move
-- that always does.
UniqueWildMoves.ALWAYS = { MAHOGANY_TOWN = true, UNION_CAVE = true }
UniqueWildMoves.ALWAYS_MOVE = { SURF = true }
UniqueWildMoves.FLY_FORM = "PIKACHU_FLY_FORM"

-- 0..n-1.  Tests replace it.
function UniqueWildMoves.random(n)
  if love and love.math and love.math.random then return love.math.random(0, n - 1) end
  return math.random(0, n - 1)
end

-- "LANDMARK_YELLOW_FOREST" and "YELLOW_FOREST" are the same landmark.
local function bare(landmark)
  if type(landmark) ~= "string" then return nil end
  return (landmark:gsub("^LANDMARK_", ""))
end

local function formMatches(row, form)
  if row.form == nil then return true end
  if row.form == false then return form == nil end
  return form == row.form
end

-- The first row for this landmark, species and form (Polished's loop stops
-- at the first match), or nil.
function UniqueWildMoves.find(landmark, species, form)
  landmark = bare(landmark)
  if not (landmark and species) then return nil end
  for _, row in ipairs(UniqueWildMoves.ROWS) do
    if row[1] == landmark and row[2] == species and formMatches(row, form) then return row end
  end
  return nil
end

-- Whether any row names this landmark and species (the form is only known
-- once the mon is built).
function UniqueWildMoves.names(landmark, species)
  landmark = bare(landmark)
  for _, row in ipairs(UniqueWildMoves.ROWS) do
    if row[1] == landmark and row[2] == species then return true end
  end
  return false
end

-- Teaches `mon` its row's move, as .TeachMove does.  Answers the move or nil.
function UniqueWildMoves.teach(mon, landmark, moves, random)
  random = random or UniqueWildMoves.random
  if type(mon) ~= "table" then return nil end
  local row = UniqueWildMoves.find(landmark, mon.species, mon.form)
  if not row then return nil end
  local move = row[3]
  if not (UniqueWildMoves.ALWAYS[bare(landmark)] or UniqueWildMoves.ALWAYS_MOVE[move]) then
    if random(256) < 128 then return nil end
  end
  mon.moves = mon.moves or {}
  local list = mon.moves
  local slot = 1
  for i = 2, 4 do
    local m = list[i]
    if m == nil or (type(m) == "table" and m.id == nil) then slot = i break end
  end
  -- A mon that already knows it keeps its moves.
  for i = 1, 4 do
    local m = list[i]
    if type(m) == "table" and m.id == move then slot = nil break end
  end
  if slot then
    local def = moves and moves[move]
    local pp = (def and tonumber(def.pp)) or 10
    list[slot] = { id = move, pp = pp, maxPp = pp }
    -- Fill the gap a short list leaves (a slot past the end).
    for i = 1, slot - 1 do
      if list[i] == nil then list[i] = list[slot]; list[slot] = nil; break end
    end
  end
  if move == "FLY" and mon.species == "PIKACHU" then
    mon.form = UniqueWildMoves.FLY_FORM
    if type(mon.dvs) == "table" then mon.dvs.form = UniqueWildMoves.FLY_FORM end
  end
  return move
end

-- Wraps Mon.new after Forms.lua (whose wrap sets the form once the engine
-- built the mon), so the form a row names is known here.
function UniqueWildMoves.patch(Mon, landmark, gameData)
  local new = Patch.original(Mon, "new")
  Patch.wrap(Mon, "new", function(data, species, level, opts)
    local mon = new(data, species, level, opts)
    if mon and opts and opts.wild then
      local d = gameData and gameData() or data
      UniqueWildMoves.teach(mon, landmark(), d and d.moves)
    end
    return mon
  end)
end

function UniqueWildMoves.apply(mod, Log)
  UniqueWildMoves.patch(require("src.battle.gen2.Mon"), function()
    local world = mod.game and mod.game.world
    return world and world.currentLandmarkId and world:currentLandmarkId() or nil
  end, function() return mod.game and mod.game.data end)
  if Log then Log.say("unique wild moves: %d rows", #UniqueWildMoves.ROWS) end
end

return UniqueWildMoves
