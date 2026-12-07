-- Prof. Oak's Pokedex rating by Polished's table:
-- engine/events/prof_oaks_pc.asm and data/events/pokedex_ratings.asm.
--
-- The engine's ProfOaksPCBoot is Crystal's: nineteen rows capped at 255,
-- with Crystal's lines.  Polished keeps the nineteen rows but its last caps
-- are 259 and 288 and the top one has none (`dw -1`, a perfect Pokedex past
-- NUM_POKEMON), and its lines are its own ("Poke Balls", "Pokedex").  Oak's
-- Lab runs ProfOaksPCBoot after the dex check (OaksLab.asm); the Pokemon
-- Center's PC runs the same rating in a screen (CenterPcMenu.oakRate), which
-- reads the engine's exported findOakRating and OAK_PC_TEXT: both are
-- replaced, so the two keep to one table.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local OakRating = {}

-- data/events/pokedex_ratings.asm: at most `max` caught, the sound (the
-- engine's sfx names for Polished's SFX_DEX_FANFARE_* ones), the text.
local LT20, F2049, F5079, F80109 = "Sfx_DexFanfareLessThan20", "Sfx_DexFanfare2049", "Sfx_DexFanfare5079", "Sfx_DexFanfare80109"
local CAUGHT, F140, F170, F200, F230 = "Sfx_CaughtMon", "Sfx_DexFanfare140169", "Sfx_DexFanfare170199", "Sfx_DexFanfare200229", "Sfx_DexFanfare230Plus"
OakRating.ROWS = {
  { 9, LT20 }, { 19, LT20 }, { 34, F2049 }, { 49, F2049 }, { 64, F5079 },
  { 79, F5079 }, { 94, F80109 }, { 109, F80109 }, { 124, CAUGHT }, { 139, CAUGHT },
  { 154, F140 }, { 169, F140 }, { 184, F170 }, { 199, F170 }, { 214, F200 },
  { 229, F200 }, { 259, F230 }, { 288, F230 }, { math.huge, F230 },
}

local function line(text)
  if type(text) ~= "string" then return nil end
  return (text:gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("[\f\v\n ]+$", ""))
end

-- The table with each row's text from rom_text (_OakRating01 to _OakRating19).
function OakRating.table(romText)
  local out = {}
  for i, row in ipairs(OakRating.ROWS) do
    out[i] = { max = row[1], sfx = row[2], text = line(romText and romText[("_OakRating%02d"):format(i)]) }
  end
  return out
end

-- FindOakRating: the first row whose cap covers the caught count.
function OakRating.find(rows, caught)
  for _, row in ipairs(rows) do
    if caught <= row.max then return row end
  end
  return rows[#rows]
end

local MODULE = ...

function OakRating.apply(_mod, cache, Log)
  local root = MODULE:match("^(.-)[^%.]+$")
  local Specials = require(root .. "Specials")
  local romText = cache and cache:data("rom_text") or {}
  local rows = OakRating.table(romText)
  if not rows[#rows].text then return false end
  local engine = require("src.script.gen2.Specials")
  local Strings = require("src.core.Strings")
  -- _OakPCText2 and _OakPCText3 (its two `text_decimal`s are the {NUM}s).
  local completion = line(romText._OakPCText2)
  local counts = line(romText._OakPCText3)
  if completion then engine.OAK_PC_TEXT.completion = completion end
  if counts then engine.OAK_PC_TEXT.counts = (counts:gsub("%%", "%%%%"):gsub("{NUM}", "%%d")) end
  Patch.replace(engine, "findOakRating", function(caught) return OakRating.find(rows, caught) end)

  Specials.HANDLERS.ProfOaksPCBoot = function(vm)
    vm:showRaw(Strings(engine.OAK_PC_TEXT.completion))
    local seen, caught = engine.dexCounts(vm.specials and vm.specials.save and vm.specials.save() or nil)
    vm:showRaw(Strings(engine.OAK_PC_TEXT.counts, seen, caught))
    local rating = OakRating.find(rows, caught)
    local co, isMain = coroutine.running()
    if co and not isMain then coroutine.yield({ kind = "waitsfx" }) end
    local h = vm.specials or {}
    if h.playSfxNamed then h.playSfxNamed(rating.sfx) end
    vm:showRaw(Strings(rating.text), nil, nil, true)
  end
  Specials.OVERRIDES.ProfOaksPCBoot = "Polished's rating table (its caps past 255) and lines"
  if Log then Log.say("Prof. Oak's rating: Polished's %d rows", #rows) end
  return true
end

return OakRating
