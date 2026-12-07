-- MOVESETS (cart/runtime/EarlyMoves.lua, docs/dev/movesets-plan.md): the
-- swap between the cart's own lists (GLEAMING) and the ROM's (POLISHED) on
-- the game's species and forms, the option's row, and with a Polished cache
-- that every learnset but the four gimmick ones has a list of its own.  The
-- early rule this file tested before the learnset audit is gone
-- (docs/dev/learnset-audit-plan.md, decision 11).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local EarlyMoves = require("cart.runtime.EarlyMoves")
local Learnsets = require("cart.runtime.Learnsets")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Every move exists, as in the game.
local MOVES = setmetatable({}, { __index = function() return { type = "NORMAL", power = 40, effect = "EFFECT_NORMAL_HIT" } end })

local function rows(list)
  local out = {}
  for i = 1, #list, 2 do out[#out + 1] = { level = list[i], move = list[i + 1] } end
  return out
end
local function text(list)
  local out = {}
  for _, r in ipairs(list) do out[#out + 1] = r.level .. ":" .. r.move end
  return table.concat(out, " ")
end
local function levelOf(list, move)
  for _, r in ipairs(list or {}) do if r.move == move then return r.level end end
end

-- 1. The swap on the game's data: GLEAMING gives a species its written list
-- (Bellsprout's, batch A) and leaves the ROM's table to one with none
-- (Ditto); POLISHED gives back the ROM's own tables.
EarlyMoves.state.moves = MOVES
EarlyMoves.state.written = {}
local romBell = rows({ 1, "VINE_WHIP", 39, "RAZOR_LEAF" })
local romDitto = rows({ 1, "TRANSFORM" })
local data = { pokemon = { BELLSPROUT = { levelMoves = romBell }, DITTO = { levelMoves = romDitto } } }
eq(EarlyMoves.sync(data, "polished"), "polished", "POLISHED")
check(data.pokemon.BELLSPROUT.levelMoves == romBell, "POLISHED: the ROM's rows, the same table")
eq(EarlyMoves.sync(data, "gleaming"), "gleaming", "GLEAMING")
eq(text(data.pokemon.BELLSPROUT.levelMoves), text(Learnsets.listFor("BELLSPROUT")), "GLEAMING: Bellsprout's own list")
eq(levelOf(data.pokemon.BELLSPROUT.levelMoves, "RAZOR_LEAF"), 20, "with Razor Leaf at 20")
check(data.pokemon.DITTO.levelMoves == romDitto, "GLEAMING: Ditto, with no list, keeps the ROM's table")
local first = data.pokemon.BELLSPROUT.levelMoves
EarlyMoves.sync(data, "gleaming")
check(data.pokemon.BELLSPROUT.levelMoves == first, "GLEAMING twice: the list is built once")
EarlyMoves.sync(data, "polished")
check(data.pokemon.BELLSPROUT.levelMoves == romBell, "back to POLISHED: the ROM's table again")
eq(EarlyMoves.gleamingRows(romBell, MOVES, "BELLSPROUT")[1].move, Learnsets.listFor("BELLSPROUT")[1].move,
  "gleamingRows: the written list")
check(EarlyMoves.gleamingRows(romDitto, MOVES, "DITTO") == romDitto, "gleamingRows: the ROM's rows otherwise")

-- 2. A form with its own learnset, built after a GLEAMING sync, and synced
-- after; a form without one reads its species'.
local slow = { levelMoves = rows({ 1, "TACKLE" }) }
data.pokemon.SLOWPOKE = slow
EarlyMoves.sync(data, "gleaming")
local formDef = setmetatable({ form = "GALARIAN_FORM" }, { __index = slow })
local formRom = rows({ 1, "TACKLE", 28, "WATER_PULSE" })
formDef.levelMoves = EarlyMoves.track(formDef, formRom, "SLOWPOKE", "GALARIAN_FORM")
eq(levelOf(formDef.levelMoves, "WATER_PULSE"), levelOf(Learnsets.listFor("SLOWPOKE", "GALARIAN_FORM"), "WATER_PULSE"),
  "a Galarian Slowpoke built under GLEAMING: its own list")
local cosmetic = setmetatable({ form = "Y" }, { __index = slow })
EarlyMoves.sync(data, "polished", { SLOWPOKE = { GALARIAN_FORM = formDef, Y = cosmetic, Z = false } })
check(formDef.levelMoves == formRom, "the form back to its ROM rows")
check(rawget(cosmetic, "levelMoves") == nil, "a form without its own learnset is left to its species")
check(cosmetic.levelMoves == slow.levelMoves, "and reads the species' list")

-- 3. The option: MOVESETS, GLEAMING by default, on the RULES page; setting
-- it runs the sync.
eq(Options.get({}, "movesets"), "gleaming", "MOVESETS: GLEAMING by default")
eq(Options.get({ gleamingOptions = { movesets = "bogus" } }, "movesets"), "gleaming",
  "an unknown value reads GLEAMING")
eq(Options.BY_KEY.movesets.group, "rules", "on the RULES page")
eq(Options.capsValue("movesets", "gleaming"), "Gleaming", "Gleaming, mixed case")
check(not Options.BY_KEY.movesets.start, "not on the play style screen")
do
  local seen
  local saved = Options.CHANGED.movesets
  Options.CHANGED.movesets = function(_, value) seen = value end
  local save = {}
  Options.step(save, "movesets", 1)
  eq(seen, "polished", "stepping the row calls its sync with POLISHED")
  eq(Options.get(save, "movesets"), "polished", "and the save holds it")
  Options.CHANGED.movesets = saved
end
check(require("cart.runtime.ui.OptionsView").footer(Options.DESC.movesets, "Polished").fits,
  "the description fits the OPTIONS footer")

-- 4. With a Polished cache: every learnset has a list of its own but the
-- four whose moves are their gimmick (and the Egg's).
local root = os.getenv("POKEPORT_POLISHED_CACHE")
if not root then
  local home = os.getenv("HOME") or ""
  local guess = home .. "/.local/share/love/pokeport-test-caches/mod_cache/gleaming_crystal/polished-v32"
  local f = io.open(guess .. "/data/generated/moves.lua", "r")
  if f then f:close() root = guess end
end
local dir
if root then
  for _, d in ipairs({ root .. "/data/generated", root }) do
    local f = io.open(d .. "/moves.lua", "r")
    if f then f:close() dir = d break end
  end
end
if dir then
  local pokemon = dofile(dir .. "/pokemon.lua")
  local missing = {}
  for id, mon in pairs(pokemon) do
    if type(mon) == "table" and mon.levelMoves and mon.index then
      if not Learnsets.replaces(id) then missing[#missing + 1] = id end
      for name, rec in pairs(mon.forms or {}) do
        if type(rec) == "table" and rec.kind == "variant" and rec.levelMoves and not Learnsets.replaces(id, name) then
          missing[#missing + 1] = id .. "/" .. name
        end
      end
    end
  end
  table.sort(missing)
  eq(table.concat(missing, " "), "DITTO EGG UNOWN WOBBUFFET WYNAUT", "every learnset is written but these")
else
  print("No POKEPORT_POLISHED_CACHE: the 3.2.3 count skipped")
end

print(("earlymoves: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
