-- The credits roll after the Hall of Fame.
--
-- The engine rolls its own port's credits (src/ui/gen2/Credits.lua: "THE TEXT
-- IS OURS", the staff of the port, on Crystal's machinery), not Polished's
-- CreditsScript, which is Game Freak's Crystal staff.  The cart keeps that
-- roll and adds one act before its copyright tail: Gleaming Crystal, based on
-- Polished Crystal by Rangi42 and its contributors (the fork guidelines' first
-- point), each with the version it is, and based on gen1recomp in its licence's own sentence, the same
-- way the README credits both.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Credits = {}

-- Each line at most 20 tiles, centred by leading spaces as the engine's are.
Credits.LINES = {
  GLEAMING = "GLEAMING CRYSTAL 1.2",
  MOD_BY = "       MOD BY",
  AUTHOR = "       GPICART",
  BASED_ON = "      BASED ON",
  POLISHED = "POLISHED CRYSTAL 3.3",
  RANGI = "      RANGI42",
  CONTRIBUTORS = "  AND CONTRIBUTORS",
  -- gen1recomp's licence asks for this sentence in any in-app credits
  -- (LICENSE.md, Additional Terms, 1), whole and with its address.
  G1R_BASED = "    BASED ON THE",
  G1R_POKEMON = "   POKEMON GEN 1",
  G1R_RECOMP = "   RECOMPILATION",
  G1R_PROJECT = "     PROJECT BY",
  G1R_BOIS = "BOIS CLUB GAMES, LLC",
  G1R_URL1 = "    GITHUB.COM/",
  G1R_URL2 = "    BRYANTHABOI/",
  G1R_URL3 = "     GEN1RECOMP",
  -- So does Papermon's, for the modules that work inside its 3D map
  -- (compat/PapermonMaps.lua).
  PAPERMON_BASED = "BASED ON NEXHAS28'S",
  PAPERMON = "      PAPERMON",
  PAPERMON_URL1 = "    GITHUB.COM/",
  PAPERMON_URL2 = " NEXHAS28/PAPERMON",
}
Credits.ORDER = { "GLEAMING", "MOD_BY", "AUTHOR", "BASED_ON", "POLISHED", "RANGI", "CONTRIBUTORS",
  "G1R_BASED", "G1R_POKEMON", "G1R_RECOMP", "G1R_PROJECT", "G1R_BOIS", "G1R_URL1", "G1R_URL2", "G1R_URL3",
  "PAPERMON_BASED", "PAPERMON", "PAPERMON_URL1", "PAPERMON_URL2" }

-- The act, as script bytes: a cleared banner, scene 0 (the first mon), four
-- groups of four rows at most, each held 12 passes like the engine's.
local function act(C, ids)
  local s = { C.WAIT, 0, C.CLEAR, C.WAIT, 1, C.SCENE, 0 }
  local function group(...)
    for index, id in ipairs({ ... }) do
      s[#s + 1] = id
      s[#s + 1] = index - 1
    end
    s[#s + 1] = C.WAIT
    s[#s + 1] = 12
  end
  group(ids.GLEAMING, ids.MOD_BY, ids.AUTHOR)
  group(ids.BASED_ON, ids.POLISHED, ids.RANGI, ids.CONTRIBUTORS)
  group(ids.G1R_BASED, ids.G1R_POKEMON, ids.G1R_RECOMP, ids.G1R_PROJECT)
  group(ids.G1R_BOIS, ids.G1R_URL1, ids.G1R_URL2, ids.G1R_URL3)
  group(ids.PAPERMON_BASED, ids.PAPERMON, ids.PAPERMON_URL1, ids.PAPERMON_URL2)
  return s
end

-- Where the copyright tail starts: the last `COPYRIGHT, 0` pair.
function Credits.tailIndex(C)
  local script = C.SCRIPT or {}
  for i = #script - 1, 1, -1 do
    if script[i] == C.ID.COPYRIGHT and script[i + 1] == 0 then return i end
  end
end

-- Adds the strings past the engine's last id and the act before the tail.
-- Returns true when the roll was changed (once; a second call is a no-op).
function Credits.patch(C)
  if not (C and C.SCRIPT and C.STRINGS and C.ID) or C.gleamingCrystal then return false end
  local at = Credits.tailIndex(C)
  if not at then return false end
  local nextId = 0
  for _, id in pairs(C.ID) do
    if type(id) == "number" and id >= nextId then nextId = id + 1 end
  end
  local ids = {}
  for _, key in ipairs(Credits.ORDER) do
    ids[key] = nextId
    C.ID["GLEAMING_" .. key] = nextId
    C.STRINGS[nextId] = Credits.LINES[key]
    nextId = nextId + 1
  end
  local script = {}
  for i = 1, at - 1 do script[#script + 1] = C.SCRIPT[i] end
  for _, b in ipairs(act(C, ids)) do script[#script + 1] = b end
  for i = at, #C.SCRIPT do script[#script + 1] = C.SCRIPT[i] end
  C.SCRIPT = script
  Credits.spellPokemon(C)
  C.gleamingCrystal = true
  return true
end

-- The engine's headings spell Pokémon "#MON", which Crystal's text engine
-- expands to "POKé" (Font's MACRO_TEXT).  Polished's font has a glyph of its
-- own on '#', and a charmap entry wins over the macro, so the heading
-- printed a stray tile and "MON".  The cart's roll spells
-- it out, in the roll's capitals.
Credits.POKEMON = "POK\xc3\xa9MON"
local function spelled(value)
  if type(value) == "string" then return (value:gsub("#MON", Credits.POKEMON)) end
  if type(value) == "table" then
    local out = {}
    for i, line in ipairs(value) do out[i] = spelled(line) end
    return out
  end
  return value
end
Credits.spelled = spelled

-- The engine's STRINGS is a proxy over its own table (a function value is
-- called on read): the cart spells on the way out of the proxy.
function Credits.spellPokemon(C)
  local mt = getmetatable(C.STRINGS)
  if type(mt) == "table" and type(mt.__index) == "function" then
    local index = Patch.original(mt, "__index")
    Patch.wrap(mt, "__index", function(t, key) return spelled(index(t, key)) end)
    return true
  end
  for id, value in pairs(C.STRINGS) do C.STRINGS[id] = spelled(value) end
  return true
end

function Credits.apply(Log)
  local ok, C = Patch.require("src.ui.gen2.Credits")
  if not ok then
    if Log then Log.say("credits: the engine's roll did not load (%s)", tostring(C)) end
    return false
  end
  local patched = Credits.patch(C)
  if not patched and Log then Log.say("credits: the engine's roll has no copyright tail; left as it is") end
  return patched
end

return Credits
