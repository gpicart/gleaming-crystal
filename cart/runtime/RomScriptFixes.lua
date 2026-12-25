-- Two of the ROM's map scripts with a bug that Polished Crystal 3.3.0 fixed.
-- The cart reads 3.2.3, so the scripts are corrected here.
--
--   Elm and Togepi (maps/ElmsLab.asm, ProfElmScript).  Told by phone that
--   the Egg hatched, Elm calls (`scall`) the script that looks for Togepi
--   and, when that one ends, goes on to "I thought the Egg hatched. Where is
--   the Pokemon?", even after he saw Togepi and gave his souvenir.  The call
--   becomes a jump, and the line is said only when the party has no Togepi,
--   Togetic or Togekiss of the player's.
--
--   The fossils (maps/PewterMuseumOfScience1F.asm, Resurrect*).  The
--   scientist takes the fossil before giving the Pokemon, so with the party
--   and every box full the fossil was lost.  Now it is taken after.
--
-- Mechanism: rows of data.gen2Scripts changed in place, found by their
-- address in the 3.2.3 ROM.  A script that is not as expected is left alone.
local Fixes = {}

Fixes.EVENT_TOLD_ELM = 121 -- EVENT_TOLD_ELM_ABOUT_TOGEPI_OVER_THE_PHONE
Fixes.ELM = "29:482d"             -- the rows of ProfElmScript with the call
Fixes.ELM_HATCHED = "29:484a"     -- ElmEggHatchedScript
Fixes.ELM_EGG_AGAIN = "29:486f"   -- ElmCheckGotEggAgain
Fixes.ELM_WHERE_TEXT = "29:53a3"  -- ElmThoughtEggHatchedText

-- ResurrectHelixFossil, ResurrectDomeFossil, ResurrectOldAmber.
Fixes.FOSSILS = { "3f:7878", "3f:7888", "3f:7898" }
Fixes.NO_ROOM_TEXT = "3f:7b48"    -- NoRoomForFossilPokemonText
Fixes.TAKE_CARE_TEXT = "3f:7b6f"  -- TakeGoodCareOfItText

local function lohi(n) return { n % 256, math.floor(n / 256) } end

-- The index of the first row with this op (and script, when given).
local function rowOf(list, op, script)
  for i, row in ipairs(type(list) == "table" and list or {}) do
    if type(row) == "table" and row.op == op and (not script or row.script == script) then return i end
  end
  return nil
end

-- Answers true when placed (false on a second call).
function Fixes.elm(scripts)
  local main, hatched = scripts[Fixes.ELM], scripts[Fixes.ELM_HATCHED]
  local call = rowOf(main, "scall", Fixes.ELM_HATCHED)
  local none = rowOf(hatched, "sjumpfwd", Fixes.ELM_EGG_AGAIN)
  if not (call and none) then return false end
  main[call] = { op = "sjump", script = Fixes.ELM_HATCHED, args = main[call].args }
  local told = Fixes.EVENT_TOLD_ELM
  local jump = hatched[none]
  hatched[none] = { op = "checkevent", event = told, args = lohi(told) }
  hatched[none + 1] = { op = "iffalsefwd", script = Fixes.ELM_EGG_AGAIN, args = jump.args }
  hatched[none + 2] = { op = "jumpopenedtext", text = Fixes.ELM_WHERE_TEXT, args = { 0xa3, 0x53 } }
  return true
end

-- One fossil's script: takeitem, scall, givepoke and the jump to the shared
-- ending become scall, givepoke, the refusal, takeitem and the ending's line.
function Fixes.fossil(list)
  if type(list) ~= "table" or #list ~= 4 then return false end
  local take, call, give = list[1], list[2], list[3]
  if take.op ~= "takeitem" or call.op ~= "scall" or give.op ~= "givepoke" then return false end
  list[1], list[2] = call, give
  list[3] = { op = "iffalse_jumpopenedtext", text = Fixes.NO_ROOM_TEXT, args = { 0x48, 0x7b } }
  list[4] = take
  list[5] = { op = "jumpopenedtext", text = Fixes.TAKE_CARE_TEXT, args = { 0x6f, 0x7b } }
  return true
end

-- Both, on the game's scripts: whether Elm's was placed, and how many fossils.
function Fixes.patch(scripts)
  if type(scripts) ~= "table" then return false, 0 end
  local fossils = 0
  for _, id in ipairs(Fixes.FOSSILS) do
    if Fixes.fossil(scripts[id]) then fossils = fossils + 1 end
  end
  return Fixes.elm(scripts), fossils
end

function Fixes.apply(mod, Log)
  local data = mod and mod.game and mod.game.data
  local elm, fossils = Fixes.patch(data and data.gen2Scripts)
  if Log then
    Log.say("romscriptfixes: Elm's Togepi %s, %d of %d fossils", elm and "patched" or "not patched",
      fossils, #Fixes.FOSSILS)
  end
  return elm, fossils
end

return Fixes
