-- Gleaming Crystal's options.
--
-- One place for them: save.gleamingOptions, a table on the save (as
-- save.polishedApricorns), read through this module and nowhere else.  A
-- save without the field, or without one of its keys, reads the default,
-- and the defaults are Polished 3.2.3's (data/options/default_options.asm:
-- natures on, EVs Modern, experience Old, perfect stats off) plus the
-- cart's own rows, off except for EXTRAS (asked at a new game, ON first)
-- and the comforts that change no rule (cursor memory, stat tags, the
-- autosave).  A player who turns EXTRAS off at a new game plays Polished
-- (docs/extras.md says what EXTRAS covers).
--
-- Two screens edit them:
--   * the play style screen at a new game (ui/PlayStyle.lua, Polished's
--     SetInitialOptions), with the rows a player picks once;
--   * the Gleaming section of the engine's OPTIONS (the ui.options.rows
--     hook): the GUIDE and four pages with the rows that may change
--     mid-game, drawn by ui/OptionsView.lua.
--
-- Every rule asks Options.get(save, key) (or Options.current(key) when it
-- has no save at hand), so switching a row mid-game is safe: nothing is
-- cached.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")
local Options = {}
local here = ((...) or "cart.runtime.Options"):match("^(.-)[^%.]+$")

-- Each row: the save key, its values in cycle order, the play style
-- screen's label and value strings (Polished's mixed case) and the OPTIONS
-- page's (the engine's capitals).  `start` puts it on the play style
-- screen, `page` on the GLEAMING page.  `rom` names a row Polished's own
-- screen has (its label and description come from the ROM).
Options.ROWS = {
  { key = "natures", values = { true, false }, default = true, start = true, rom = "Natures",
    label = "Natures", show = { [true] = "Yes", [false] = "No" } },
  { key = "evs", values = { "modern", "classic", "off" }, default = "modern", start = true, rom = "EVs",
    label = "EV gain", show = { off = "No", modern = "510", classic = "All" } },
  { key = "exp", values = { "old", "new", "none" }, default = "old", start = true, rom = "Experience",
    label = "Experience gain", show = { old = "Old", new = "New", none = "No" } },
  { key = "perfectStats", values = { false, true }, default = false, start = true, rom = "PerfectIVs",
    label = "Perfect stats", show = { [true] = "Yes", [false] = "No" } },
  { key = "difficulty", values = { "normal", "hard", "ultra" }, default = "normal", start = true, page = true,
    label = "Difficulty", show = { normal = "Normal", hard = "Hard", ultra = "Ultra" },
    upper = "Difficulty", caps = { normal = "Normal", hard = "Hard", ultra = "Ultra" } },
  { key = "expShare", values = { "held", "gen6", "gen6reduced" }, default = "held", start = true, page = true,
    label = "Exp. Share", show = { held = "Held", gen6 = "Gen 6", gen6reduced = "Reduced" },
    upper = "Exp. Share", caps = { held = "Held", gen6 = "Gen 6", gen6reduced = "Reduced" } },
  { key = "expRate", values = { 100, 75, 50, 25 }, default = 100, start = true, page = true,
    label = "Exp. rate", show = { [100] = "100%", [75] = "75%", [50] = "50%", [25] = "25%" },
    upper = "Exp. rate", caps = { [100] = "100%", [75] = "75%", [50] = "50%", [25] = "25%" } },
  { key = "levelScaling", values = { "off", "bosses", "all" }, default = "off", start = true, page = true,
    label = "Level scaling", show = { off = "Off", bosses = "Bosses", all = "All" },
    upper = "Level scaling", caps = { off = "Off", bosses = "Bosses", all = "All" } },
  { key = "wildScaling", values = { false, true }, default = false, start = true, page = true,
    label = "Wild scaling", show = { [false] = "Off", [true] = "On" },
    upper = "Wild scaling", caps = { [false] = "Off", [true] = "On" } },
  { key = "scaleFrom", values = { "party", "boxes" }, default = "party", start = true, page = true,
    label = "Scale from", show = { party = "Party", boxes = "Party+Box" },
    upper = "Scale from", caps = { party = "Party", boxes = "All mons" } },
  { key = "shinyOdds", values = { "default", 4096, 2048, 1024, 512, 256, 128, 64, 32, 16, 8, 4, 2, "always" },
    default = "default", page = true, upper = "Shiny odds" },
  { key = "effectiveness", values = { false, true }, default = false, page = true,
    upper = "Effectiveness", caps = { [false] = "Off", [true] = "On" } },
  -- gpicart's extras that meet the player unasked, asked at a new game (on
  -- the play style screen, ON first) and changeable later: OFF takes away
  -- Cap and Laser, the heists, the house's events, the daily weather, the
  -- outbreaks and the missions, and gives Palmer and Thorton the ROM's
  -- random sets.  The rest of the extras are met only by walking in.
  { key = "extras", values = { true, false }, default = true, start = true, page = true,
    label = "Extras", show = { [true] = "On", [false] = "Off" },
    upper = "Extras", caps = { [true] = "On", [false] = "Off" } },
  -- Comforts that change no rule, on by default.
  { key = "cursorMemory", values = { true, false }, default = true, page = true,
    upper = "Cursor memory", caps = { [true] = "On", [false] = "Off" } },
  { key = "statTags", values = { true, false }, default = true, page = true,
    upper = "Stat tags", caps = { [true] = "On", [false] = "Off" } },
  -- The autosave (apart from the save; on) and the boss
  -- retry (off: it changes what a loss costs).
  { key = "autosave", values = { true, false }, default = true, page = true,
    upper = "Autosave", caps = { [true] = "On", [false] = "Off" } },
  { key = "retryBosses", values = { false, true }, default = false, page = true,
    upper = "Retry bosses", caps = { [true] = "On", [false] = "Off" } },
  -- The level cap by the next leader's ace (off).
  { key = "levelCap", values = { false, true }, default = false, page = true,
    upper = "Level cap", caps = { [true] = "On", [false] = "Off" } },
  -- The nurse in one press (off; QuickHeal.lua).
  { key = "quickHeal", values = { false, true }, default = false, page = true,
    upper = "Quick heal", caps = { [true] = "On", [false] = "Off" } },
  -- AUTORUN, Polished's running shoes the other way round
  -- (FieldMoveRules: B walks while it is on; off).
  { key = "autorun", values = { false, true }, default = false, page = true,
    upper = "Autorun", caps = { [true] = "On", [false] = "Off" } },
  -- RIDE MUSIC (Region.lua): Off keeps the map's music on
  -- the bike and on the water (on, the ROM's).
  { key = "rideMusic", values = { true, false }, default = true, page = true,
    upper = "Ride music", caps = { [true] = "On", [false] = "Off" } },
  -- CATCH RATE (ui/CatchRate.lua): in a wild battle the
  -- bag's Balls pocket shows each ball's chance as marks or a percent (off,
  -- the ROM's).
  { key = "catchRate", values = { "off", "marks", "percent" }, default = "off", page = true,
    upper = "Catch rate", caps = { off = "Off", marks = "Marks", percent = "Percent" } },
  -- MOVESETS (EarlyMoves.lua, docs/dev/movesets-plan.md;
  -- InheritedMoves.lua, docs/dev/inherited-moves-plan.md): GLEAMING
  -- offers a weak attack that is still an upgrade at a lower level, and
  -- lets the player's evolved Pokemon learn their pre-evolutions' level-up
  -- moves; the lists the cart writes whole (Learnsets.lua: the starters,
  -- docs/dev/starter-movesets-plan.md, then every line).  GLEAMING by
  -- default; POLISHED gives Polished's learnsets back.
  { key = "movesets", values = { "gleaming", "polished" }, default = "gleaming", page = true,
    upper = "Movesets", caps = { polished = "Polished", gleaming = "Gleaming" } },
  -- FREE HMS (docs/dev/free-hms-plan.md): a field move works with
  -- its badge and its machine in the bag, no compatible mon needed; the
  -- first party mon that is not an egg uses it (FieldMoveRules.freeUser).
  -- Off by default.
  { key = "freeHms", values = { false, true }, default = false, page = true,
    upper = "Free HMs", caps = { [true] = "On", [false] = "Off" } },
  -- In a battle Gmarc's voxel mod stages on the map, the
  -- player's Pokemon from behind (on) or from the front, as the mod draws
  -- it (compat/VoxelBattle.lua).  Only on the page with the mod installed.
  -- Off by default: gpicart tried both and prefers the front (2026-11-10).
  { key = "voxelBackPic", values = { false, true }, default = false, page = true,
    upper = "3D back pic", caps = { [true] = "On", [false] = "Off" },
    when = function() return require(here .. "compat.Voxel").state.api ~= nil end },
  -- BATTLE HUD (docs/dev/battle-hud-plan.md): in a battle the voxel mod
  -- stages on the map, or Papermon in its scenes (compat/Papermon.lua), the
  -- cart's cards and buttons (3D, ui/BattleCards.lua) or the mod's own HUD
  -- (CLASSIC).  Only on the page with one of them on.  3D by default, and
  -- CLASSIC with Papermon, whose cards carry the cart's data
  -- (compat/PapermonClassic.lua; gpicart, 2026-12-30).
  { key = "battleHud", values = { "3d", "classic" }, default = "3d", page = true,
    upper = "Battle HUD", caps = { ["3d"] = "3D", classic = "Classic" },
    defaultNow = function() return require(here .. "compat.Papermon").present() and "classic" or nil end,
    when = function()
      return require(here .. "compat.Voxel").state.api ~= nil or require(here .. "compat.Papermon").present()
    end },
  -- GYM FIELD (docs/dev/gym-battlefield-plan.md): in 3D, a gym's battles
  -- on the cart's battlefield (compat/VoxelField.lua) or on the gym's own
  -- floor, as the mod stages them.  Only on the page with the mod
  -- installed.  On by default.
  { key = "gymField", values = { false, true }, default = true, page = true,
    upper = "Gym field", caps = { [true] = "On", [false] = "Off" },
    when = function() return require(here .. "compat.Voxel").state.api ~= nil end },
  -- FIELD FX (docs/dev/voxel-screen-effects-plan.md): in 3D, a move that
  -- shakes, flashes or tints the Game Boy screen does it to the whole 3D
  -- picture (compat/VoxelScreenFx.lua), or only inside the Pokemon's cards
  -- (off).  Only on the page with the mod installed.  On by default.
  { key = "fieldFx", values = { false, true }, default = true, page = true,
    upper = "Field FX", caps = { [true] = "On", [false] = "Off" },
    when = function() return require(here .. "compat.Voxel").state.api ~= nil end },
  -- CLOUDS (docs/dev/clouds-plan.md): in 3D, clouds drift over the sky
  -- and in the water's reflection, and the waves no longer tilt the
  -- reflection into streaks (compat/VoxelClouds.lua).  Off gives back the
  -- mod's own sky and water.  Only on the page with the mod installed.
  -- On by default.
  { key = "clouds", values = { false, true }, default = true, page = true,
    upper = "Clouds", caps = { [true] = "On", [false] = "Off" },
    when = function() return require(here .. "compat.Voxel").state.api ~= nil end },
  -- PIC LOOP (docs/dev/classic-pic-loop-plan.md): with the classic battle
  -- pics, a Pokemon plays its Crystal animation again and again through the
  -- battle (battle/PicLoop.lua), or once when it comes out, as in Crystal
  -- (off).  On by default.
  { key = "picLoop", values = { true, false }, default = true, page = true,
    upper = "Pic loop", caps = { [true] = "On", [false] = "Off" } },
  -- CASUAL, for a player with little time (gpicart's): the
  -- Goldenrod trainers, any Bottle Cap as a gold one, the house's trainer
  -- with the house, the cart's prices at half and trainers' pay doubled
  -- (Casual.lua).  Changed at any time; nothing is taken back when it goes
  -- off.  Off by default.
  { key = "casual", values = { false, true }, default = false, page = true,
    upper = "Casual", caps = { [true] = "On", [false] = "Off" } },
  -- REMATCH (TrainerRematch.lua, docs/dev/rematch-plan.md): a beaten
  -- trainer asks to battle again, with no limit, the team raised to the
  -- party.  Off by default.
  { key = "rematch", values = { false, true }, default = false, page = true,
    upper = "Rematch", caps = { [true] = "On", [false] = "Off" } },
  -- Polished's POKEDEX UNITS (wOptions2's POKEDEX_UNITS): the Pokedex's
  -- height and weight in feet and pounds (the ROM's default) or metres
  -- and kilograms (docs/dev/pokedex-plan.md, PR 2).
  { key = "dexUnits", values = { "imperial", "metric" }, default = "imperial", page = true,
    upper = "Dex units", caps = { imperial = "Imperial", metric = "Metric" } },
  -- START MENU (docs/dev/phone-menu-plan.md): the phone (ui/PhoneMenu.lua)
  -- or the engine's list.  Changed at any time.  The phone by default.
  { key = "startMenu", values = { "phone", "list" }, default = "phone", page = true,
    upper = "Start menu", caps = { phone = "Phone", list = "List" } },
  -- CHEAP IMPROVEMENTS (docs/dev/tutor-master-plan.md, PR 2): the house's
  -- upgrades at ¥100 each (HouseServices.price); the house
  -- keeps its own.  Off by default.
  { key = "cheapImprovements", values = { false, true }, default = false, page = true,
    upper = "Cheap improvements", caps = { [true] = "On", [false] = "Off" } },
  -- INFO (InfoUnlocks.lua, docs/dev/info-unlocks-plan.md): Story opens
  -- IVs and EVs, Hidden Power's type, the Pokedex's evolutions and moves,
  -- RELEARN and the DexNav's call and chain with key items handed out in
  -- the story; All shows everything from the start (the items still come).
  -- Changed at any time.  Story by default.
  { key = "info", values = { "story", "all" }, default = "story", page = true,
    upper = "Info", caps = { story = "Story", all = "All" } },
  -- The Nuzlocke, asked at NEW GAME only (a run cannot
  -- start mid-game: the maps met before it have no first encounter).
  -- DAY LENGTH (GameClock.lua, docs/dev/game-clock-plan.md, PR 4): the
  -- real minutes a game day lasts, or the PC's clock (the old behaviour).
  -- Switching keeps the hour and the day where they are (PC CLOCK takes the
  -- PC's hour, the day keeps counting up).
  { key = "dayLength", values = { 72, 180, 24, "pc" }, default = 72, page = true,
    upper = "Day length", caps = { [24] = "24 min", [72] = "72 min", [180] = "3 h", pc = "PC clock" } },
  { key = "nuzlocke", values = { false, true }, default = false, start = true,
    label = "Nuzlocke", show = { [false] = "Off", [true] = "On" },
    upper = "Nuzlocke", caps = { [true] = "On", [false] = "Off" } },
  -- The randomizer, asked at NEW GAME only (its SEED row,
  -- Randomizer.SEED_ROW, follows it on the play style screen when not Off).
  { key = "randomizer", values = { "off", "wild", "all" }, default = "off", start = true,
    label = "Randomizer", show = { off = "Off", wild = "Wild", all = "All" },
    upper = "Randomizer", caps = { off = "Off", wild = "Wild", all = "All" } },
  -- ANY STARTER (Starter.lua), asked at NEW GAME only; on
  -- Any the species is save.gleamingStarter, picked from a list.
  { key = "starter", values = { "classic", "any" }, default = "classic", start = true,
    label = "Starter", show = { classic = "Classic", any = "Any" },
    upper = "Starter", caps = { classic = "Classic", any = "Any" } },
  -- The challenges (challenge/Runs.lua), asked at NEW GAME
  -- only and shown locked on the GLEAMING page; TYPE only for Monotype.
  -- Inverse (every battle on the inverse chart).
  { key = "challenge", values = { "off", "monotype", "solo", "noItems", "hardcore", "inverse" }, default = "off",
    start = true, page = true, locked = true,
    label = "Challenge", show = { off = "Off", monotype = "Monotype", solo = "Solo", noItems = "No Items",
      hardcore = "Hardcore", inverse = "Inverse" },
    upper = "Challenge", caps = { off = "Off", monotype = "Monotype", solo = "Solo", noItems = "No items",
      hardcore = "Hardcore", inverse = "Inverse" } },
  { key = "challengeType", values = { "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST",
      "STEEL", "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC", "ICE", "DRAGON", "DARK", "FAIRY" },
    default = "NORMAL", start = true, page = true, locked = true, label = "Type", upper = "Type",
    when = function(save) return Options.get(save, "challenge") == "monotype" end },
}

-- Rows another row sets (Hardcore sets NUZLOCKE and LEVEL
-- CAP): key -> function(save) returning the value, or nil to leave it.
Options.FORCED = {}
-- RANDOMIZER All picks the starters, so STARTER is Classic.
Options.FORCED.starter = function(save)
  if Options.get(save, "randomizer") == "all" then return "classic" end
  return nil
end

-- The rows a PR has made work.  A row whose rule is not in yet stays off
-- both screens (the plan's "the rows that do something").  PR 2 added the
-- difficulty and scaling rows, PR 3 the chevrons.
Options.ACTIVE = {
  natures = true, evs = true, exp = true, perfectStats = true, expShare = true, shinyOdds = true,
  difficulty = true, levelScaling = true, wildScaling = true, scaleFrom = true, expRate = true,
  effectiveness = true, extras = true, cursorMemory = true, statTags = true,
  autosave = true, retryBosses = true, levelCap = true, nuzlocke = true, randomizer = true,
  quickHeal = true, challenge = true, challengeType = true, autorun = true, rideMusic = true, starter = true,
  voxelBackPic = true, catchRate = true, casual = true, freeHms = true, movesets = true,
  dexUnits = true, startMenu = true, battleHud = true, gymField = true, fieldFx = true, clouds = true, rematch = true,
  cheapImprovements = true, picLoop = true, info = true, dayLength = true,
}

-- The cart's four pages (and the GUIDE above them) are rows of OPTIONS'
-- top level, under "Gleaming" (docs/dev/options-plan.md); every row of
-- the cart's has a page and a description, shown in the footer while the
-- cursor is on it.  MODES also shows the run's start-only rows, which do
-- not move there.
Options.GROUPS = {
  { id = "rules", label = "Rules", desc = "How hard battles are." },
  { id = "exp", label = "Exp.", desc = "How fast your team grows." },
  { id = "modes", label = "Modes", desc = "How the run is played." },
  { id = "comfort", label = "Comfort", desc = "Helpers that leave the rules alone." },
}
Options.GUIDE_DESC = "What Gleaming adds and where it is."
Options.GROUP_OF = {
  difficulty = "rules", levelScaling = "rules", wildScaling = "rules", scaleFrom = "rules",
  levelCap = "rules", retryBosses = "rules", effectiveness = "rules", catchRate = "rules",
  movesets = "rules",
  expShare = "exp", expRate = "exp",
  casual = "modes", rematch = "modes", dayLength = "modes", nuzlocke = "modes", randomizer = "modes", starter = "modes",
  challenge = "modes", challengeType = "modes",
  shinyOdds = "comfort", extras = "comfort", cursorMemory = "comfort", statTags = "comfort",
  autosave = "comfort", quickHeal = "comfort", cheapImprovements = "comfort", autorun = "comfort",
    rideMusic = "comfort",
  freeHms = "comfort", voxelBackPic = "comfort", dexUnits = "comfort", startMenu = "comfort",
  battleHud = "comfort", gymField = "comfort", fieldFx = "comfort", clouds = "comfort", picLoop = "comfort",
  info = "comfort",
}
-- One string each, wrapped by the footer (ui/OptionsView.lua): two lines
-- of the small font, the second sharing its line with "Default: X"
-- (docs/dev/options-plan.md, decision 8; a test checks they fit).
Options.DESC = {
  difficulty = "Hard and Ultra: trainers with sharper teams.",
  levelScaling = "Trainers match your team's level.",
  wildScaling = "Wild Pokémon match your team's level.",
  scaleFrom = "Scaling reads your party, or your party and boxes.",
  levelCap = "No EXP past the next leader's ace.",
  retryBosses = "Lost to a boss? Try again at once.",
  effectiveness = "Marks how well a move works in battle.",
  catchRate = "Each ball's chance in wild battles, after Kurt.",
  expShare = "Who shares EXP: the holder or the team.",
  expRate = "Less EXP for a slower climb.",
  movesets = "Gleaming: every Pokemon's own moves.",
  casual = "Cheap training and money, free house.",
  rematch = "Talk to a beaten trainer to battle again.",
  dayLength = "Real time a game day lasts, or the PC's clock.",
  nuzlocke = "One catch a route. Set at New Game.",
  randomizer = "Shuffled Pokémon. Set at New Game.",
  starter = "Any: pick any first Pokémon. Set at New Game.",
  challenge = "The run's rule. Set at New Game.",
  challengeType = "Monotype's type. Set at New Game.",
  shinyOdds = "A better chance of a shiny Pokémon.",
  extras = "Off: no rivals, daily events, heists or house.",
  cursorMemory = "Menus remember where you were.",
  statTags = "Stat changes as tags in battle.",
  autosave = "Saves aside after maps and battles.",
  quickHeal = "The nurse heals in one press.",
  cheapImprovements = "House upgrades cost ¥100.",
  autorun = "Run without holding B. Hold B to walk.",
  rideMusic = "Off: the map's music on the bike and water.",
  freeHms = "Field moves with the badge and the HM alone.",
  voxelBackPic = "3D battles: your Pokémon from behind.",
  battleHud = "3D battles: the cart's cards or the mod's HUD.",
  gymField = "3D gym battles on a battlefield.",
  fieldFx = "3D battles: moves shake and flash the field.",
  clouds = "3D: clouds in the sky and in the water.",
  picLoop = "Classic pics: the Pokémon move again and again.",
  dexUnits = "Pokédex sizes in feet or metres.",
  startMenu = "START opens the phone or the old list.",
  info = "All: IVs, Dex data and DexNav from the start.",
}

-- A row whose footer follows its value (docs/dev/ai-trainers-difficulty-
-- plan.md, PR 5: each DIFFICULTY says what it changes, in one line).
Options.DESC_BY_VALUE = {
  difficulty = {
    normal = "Normal: Polished's trainers and teams.",
    hard = "Hard: sharper teams, items and AI. Bosses with EVs.",
    ultra = "Ultra: Hard, bosses over your level, 3+ Pokémon.",
  },
}

-- The footer's description of row `key` at `value`.
function Options.describe(key, value)
  local by = Options.DESC_BY_VALUE[key]
  return by and by[value] or Options.DESC[key]
end

Options.BY_KEY = {}
for _, row in ipairs(Options.ROWS) do
  Options.BY_KEY[row.key] = row
  row.group = Options.GROUP_OF[row.key]
  row.desc = Options.DESC[row.key]
end
do
  local row = Options.BY_KEY.challengeType
  row.show = {}
  for _, t in ipairs(row.values) do row.show[t] = t:sub(1, 1) .. t:sub(2):lower() end
end

Options.state = { save = nil }

function Options.default(key)
  local row = Options.BY_KEY[key]
  if row == nil then return nil end
  return row.defaultNow and row.defaultNow() or row.default
end

local function valid(row, value)
  for _, v in ipairs(row.values) do
    if v == value then return true end
  end
  return false
end

-- The value of `key` on `save`, the default when the save has none (or an
-- unknown value: a row whose values changed reads its default).
function Options.get(save, key)
  local row = Options.BY_KEY[key]
  if row == nil then return nil end
  local force = Options.FORCED[key]
  if force then
    local value = force(save)
    if value ~= nil then return value end
  end
  local t = type(save) == "table" and save.gleamingOptions
  if type(t) == "table" then
    local value = t[key]
    if value ~= nil and valid(row, value) then return value end
  end
  return Options.default(key)
end

-- Rows whose rule keeps something built from the option (MOVESETS puts
-- its learnsets on the species): key -> function(save, value), called after
-- the row is set.
Options.CHANGED = {}

function Options.set(save, key, value)
  local row = Options.BY_KEY[key]
  if not (row and type(save) == "table" and valid(row, value)) then return false end
  if type(save.gleamingOptions) ~= "table" then save.gleamingOptions = {} end
  save.gleamingOptions[key] = value
  local changed = Options.CHANGED[key]
  if changed then changed(save, value) end
  return true
end

-- One step left (-1) or right (+1) through the row's values, wrapping
-- (Polished's rows wrap both ways).
function Options.step(save, key, delta)
  local row = Options.BY_KEY[key]
  if not row then return nil end
  local current = Options.get(save, key)
  local at = 1
  for i, v in ipairs(row.values) do
    if v == current then at = i break end
  end
  local n = #row.values
  local nextAt = (at - 1 + (delta or 1)) % n + 1
  Options.set(save, key, row.values[nextAt])
  return row.values[nextAt]
end

-- Every key with its value, defaults filled in.
function Options.all(save)
  local out = {}
  for _, row in ipairs(Options.ROWS) do out[row.key] = Options.get(save, row.key) end
  return out
end

-- The save the game is playing, for the rules that have none at hand
-- (the stat formula, the shiny roll).  Options.apply keeps it.
function Options.currentSave()
  local game = Options.state.game
  if game and type(game.save) == "table" then return game.save end
  return Options.state.save
end

function Options.current(key)
  return Options.get(Options.currentSave(), key)
end

-- The value as the play style screen prints it.
function Options.showValue(key, value)
  local row = Options.BY_KEY[key]
  if not row then return "" end
  return (row.show and row.show[value]) or tostring(value)
end

-- The value as the OPTIONS page prints it.
function Options.capsValue(key, value)
  local row = Options.BY_KEY[key]
  if not row then return "" end
  if key == "shinyOdds" then
    if value == "default" then return "Default" end
    if value == "always" then return "Always" end
    return "1/" .. tostring(value)
  end
  return (row.caps and row.caps[value]) or (row.show and row.show[value]) or tostring(value)
end

-- The rows of a screen ("start" or "page"), in order, the active ones only
-- (and, with a save, the ones whose `when` holds).
function Options.rowsFor(screen, save)
  local out = {}
  for _, row in ipairs(Options.ROWS) do
    if row[screen] and Options.ACTIVE[row.key] and (save == nil or not row.when or row.when(save)) then
      out[#out + 1] = row
    end
  end
  return out
end

-- A row the GLEAMING page shows but does not move: a start-only row
-- (`locked`), or one another row sets.
function Options.locked(save, key)
  local row = Options.BY_KEY[key]
  if row and row.locked then return true end
  local force = Options.FORCED[key]
  return force ~= nil and force(save) ~= nil
end

-- SHINY ODDS: an extra roll over the ROM's, only when the ROM's said no.
-- `random(n)` answers 0..n-1.  "default" adds nothing; "always" makes every
-- rolled mon shiny.
function Options.extraShiny(odds, random)
  if odds == nil or odds == "default" then return false end
  if odds == "always" then return true end
  local n = tonumber(odds)
  if not n or n < 1 then return false end
  return random(n) == 0
end

-- One row of a page: the label, the value, the step (none on a locked
-- row), the description.
local function pageRow(row)
  local key = row.key
  return {
    id = "gleaming." .. key, label = row.upper, port = true, desc = row.desc,
    value = function(g) return Options.capsValue(key, Options.get(g and g.save, key)) end,
    step = function(g, dir)
      if row.page and not Options.locked(g and g.save, key) then Options.step(g and g.save, key, dir) end
      return true
    end,
  }
end

-- The rows that may change mid-game, all pages together.  It shows only
-- with a game going (the title screen's OPTIONS has no save of the
-- player's to edit).
function Options.pageRows(game)
  local rows = {}
  for _, row in ipairs(Options.rowsFor("page", game and game.save or {})) do rows[#rows + 1] = pageRow(row) end
  return rows
end

-- One page's rows: its GLEAMING rows, and on MODES the start-only rows of
-- the run, shown locked.
function Options.groupRows(game, group)
  local save = game and game.save or {}
  local rows = {}
  for _, row in ipairs(Options.ROWS) do
    if row.group == group and Options.ACTIVE[row.key] and (row.page or group == "modes")
        and (not row.when or row.when(save)) then
      rows[#rows + 1] = pageRow(row)
    end
  end
  return rows
end

-- The Gleaming section of OPTIONS' top level: the GUIDE, then the four
-- pages (`section` puts them first, ui/OptionsView.lua's order).
function Options.menuRows(_game)
  local rows = {
    { id = "gleaming.guide", label = "Guide", port = true, desc = Options.GUIDE_DESC, section = "Gleaming",
      activate = function(g)
        local Guide = require(here .. "Guide")
        Guide.open(g, Guide.state.cache)
      end },
  }
  for _, group in ipairs(Options.GROUPS) do
    local id = group.id
    rows[#rows + 1] = { id = "gleaming." .. id, label = group.label, port = true, desc = group.desc,
      section = "Gleaming", activate = function(g) Options.openGroup(g, id) end }
  end
  return rows
end

-- One of the four pages, with its title and tile on the bar.
function Options.openGroup(game, group)
  local Pages = require(here .. "ui.OptionPages")
  local page = Pages.new(game, Options.groupRows(game, group))
  for _, g in ipairs(Options.GROUPS) do
    if g.id == group then page.cartTitle = g.label end
  end
  page.cartTileId = "gleaming." .. group
  game.stack:push(page)
  return page
end

-- gpicart's extras on (the EXTRAS row; on without a save).
function Options.extrasOn(save)
  return Options.get(save, "extras") ~= false
end

-- CASUAL.
function Options.casual(save)
  return Options.get(save, "casual") == true
end

-- CASUAL's prices: what the cart charges in money, half
-- with CASUAL on, rounded down to ¥100 (never below ¥100 for a price that
-- was not 0).  Every price the cart charges or shows asks this.
function Options.price(save, amount)
  amount = math.floor(tonumber(amount) or 0)
  if amount <= 0 or not Options.casual(save) then return amount end
  return math.max(100, math.floor(amount / 200) * 100)
end

-- CASUAL's pay: trainers pay double.
Options.PAY_FACTOR = 2
function Options.payFactor(save)
  return Options.casual(save) and Options.PAY_FACTOR or 1
end

function Options.inGame(game)
  return type(game) == "table" and type(game.save) == "table" and game.world ~= nil
    and type(game.save.player) == "table"
end

-- The engine's OPTIONS rows in Polished's case (gpicart, 2026-11-16): "TEXT
-- SPEED" -> "Text speed", "AUTO (FILL HUD)" -> "Auto (fill HUD)".  A
-- string with a lowercase letter is already as shown; short codes keep
-- their capitals.  Only the OPTIONS screens change: the rows' own labels
-- and values, not the engine's string table.
Options.KEEP_CAPS = { HUD = "HUD", BG = "BG", FPS = "FPS", FX = "FX", SFX = "SFX", UI = "UI", OG = "OG",
  VSYNC = "VSync", PC = "PC", HZ = "Hz", ["3D"] = "3D", EXP = "Exp.", IV = "IV", EV = "EV",
  GBC = "GBC", DMG = "DMG", GBA = "GBA", SGB = "SGB", CGB = "CGB", GB = "GB", CRT = "CRT", LCD = "LCD",
  NTSC = "NTSC", TV = "TV", RGB = "RGB", HD = "HD", AI = "AI", BP = "BP", TM = "TM", HM = "HM" }
-- Names with a capital wherever they stand.  \1 stands for the accented E,
-- so that it is one letter for Lua's patterns (Options.mixedCase).
Options.PROPER = { ["POK\1DEX"] = "Pok\1dex", ["POK\1MON"] = "Pok\1mon" }
local ACUTE_UPPER, ACUTE_LOWER = "\195\137", "\195\169"

local function lowered(word) return (word:lower():gsub("\1", ACUTE_LOWER)) end

local function mixedWord(word, first)
  local upper = word:upper()
  if Options.KEEP_CAPS[upper] then return Options.KEEP_CAPS[upper] end
  if Options.PROPER[upper] then return (Options.PROPER[upper]:gsub("\1", ACUTE_LOWER)) end
  if upper:match("^%d+HZ$") then return upper:sub(1, -3) .. "Hz" end
  if first then return word:sub(1, 1) .. lowered(word:sub(2)) end
  return lowered(word)
end

function Options.mixedCase(text)
  if type(text) ~= "string" or text:find("%l") then return text end
  text = text:gsub(ACUTE_UPPER, "\1")
  local mixed = text:gsub("()([%w\1]+)", function(at, word)
    return mixedWord(word, not text:sub(1, at - 1):find("[%w\1]"))
  end)
  return (mixed:gsub("\1", ACUTE_UPPER))
end

-- Mixes a list of OPTIONS rows in place, once each: the label, the value
-- (Gen 1's row.value, Gen 2's row.text and row.display), and a group's
-- page when it opens (its rows and the BACK Gen 2 adds under them).
function Options.mixRows(rows)
  for _, row in ipairs(type(rows) == "table" and rows or {}) do
    if type(row) == "table" and not row.cartMixed then
      row.cartMixed = true
      if type(row.label) == "string" then row.label = Options.mixedCase(row.label) end
      for _, field in ipairs({ "value", "text" }) do
        local fn = row[field]
        if type(fn) == "function" then
          row[field] = function(...)
            local v = fn(...)
            return type(v) == "string" and Options.mixedCase(v) or v
          end
        end
      end
      if type(row.display) == "table" then
        for k, v in pairs(row.display) do
          if type(v) == "string" then row.display[k] = Options.mixedCase(v) end
        end
      end
      -- A group's page, when it opens: its rows mixed, and its title and
      -- tile for the bar (ui/OptionsView.lua).
      local activate = row.activate
      if row.group and type(activate) == "function" then
        local title, id = row.label, row.id
        row.activate = function(game, ...)
          local out = activate(game, ...)
          local top = game and game.stack and game.stack:top()
          if top and top.sub then
            Options.mixRows(top.view or top.rows)
            top.cartTitle, top.cartTileId = top.cartTitle or title, top.cartTileId or id
          end
          return out
        end
      end
    end
  end
  return rows
end

function Options.apply(mod, Log)
  Options.state.game = mod.game
  mod.events:on("save.loaded", function(p)
    Options.state.save = p and p.save or nil
    Options.state.game = mod.game
  end)
  mod.events:on("game.ready", function() Options.state.game = mod.game end)
  mod.hooks:wrap("ui.options.rows", function(nextFn, game, rows)
    rows = nextFn(game, rows) or rows
    if not Options.inGame(game) then return rows end
    local out = {}
    for _, row in ipairs(rows) do out[#out + 1] = row end
    -- Before BACK (the bottom row), after the engine's own; the view puts
    -- them first under "Gleaming" (OptionsMenu.new below).
    local at = #out + 1
    for i, row in ipairs(out) do
      if row.cancel then at = i break end
    end
    for k, row in ipairs(Options.menuRows(game)) do table.insert(out, at + k - 1, row) end
    return out
  end, HookOrder.of("ui.options.rows", "Options"))
  -- OPTIONS' top level in sections (docs/dev/options-plan.md, decision
  -- 4): Gleaming, System, then any row the cart does not know under
  -- "Other", Back last.  The engine's grouping (OptionsMenu groupRows) puts
  -- a mod's row after its own ORDER, whatever the hook did; the view is
  -- sorted after it.
  local OptionsView = require(here .. "ui.OptionsView")
  local OptionsMenu = require("src.ui.OptionsMenu")
  local newMenu = Patch.original(OptionsMenu, "new")
  Patch.wrap(OptionsMenu, "new", function(game, opts, ...)
    local menu = newMenu(game, opts, ...)
    if menu and not (opts and opts.rows) then OptionsView.order(menu.view) end
    if menu then
      Options.mixRows(menu.view)
      if menu.rows ~= menu.view then Options.mixRows(menu.rows) end
    end
    return menu
  end)
  -- Every OPTIONS screen drawn by the cart's view (the engine's class, which
  -- ui/OptionPages.lua inherits).
  OptionsView.patch(require("src.ui.gen2.OptionsMenu"), Patch)
  if Log then
    Log.say("options: save.gleamingOptions, the Gleaming section and its four pages in OPTIONS, drawn by the cart")
  end
end

return Options
