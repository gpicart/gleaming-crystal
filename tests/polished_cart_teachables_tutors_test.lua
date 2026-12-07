-- Who learns the ROM's 31 tutor moves (docs/dev/tm-tutor-egg-plan.md,
-- PR 4; cart/runtime/teachables/Tutors.lua): every row is one of the ROM's
-- tutor moves, applies only under MOVESETS GLEAMING, adds nothing a
-- species already had, and drops nothing (gains only).
--   POKEPORT_POLISHED_CACHE=... luajit tests/polished_cart_teachables_tutors_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local T = require("cart.runtime.Teachables")
local TutorMaster = require("cart.runtime.TutorMaster")
local data = require("cart.runtime.teachables.Tutors")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function text(list) return table.concat(list or {}, " ") end
local function has(list, x)
  for _, v in ipairs(list or {}) do if v == x then return true end end
  return false
end

-- 1. The file: tutor rows only, each a ROM tutor move, nothing ours.
local rom = {}
for _, row in ipairs(TutorMaster.MOVES) do
  if not row.cart then rom[row.move] = true end
end
local n = 0
for _ in pairs(rom) do n = n + 1 end
eq(n, 31, "the Tutor Master's ROM moves")
check(has(T.SOURCES, "Tutors"), "Tutors is a source")
check(next(data.TM or {}) == nil and next(data.EGG or {}) == nil, "only tutor rows")
for move, row in pairs(data.TUTOR) do
  check(rom[move], move .. " is one of the ROM's tutor moves")
  check(not T.isNew("TUTOR", move), move .. " is not a new move")
  check(next(row.ours or {}) == nil, move .. ": nothing ours")
  eq(T.lists().TUTOR[move].source, "Tutors", move .. ": read from Tutors")
end

-- 2. The modes: POLISHED keeps the ROM's lists, GLEAMING adds; nobody loses.
check(has(T.listFor("TUTOR", "TYRANITAR", {}, "gleaming"), "KNOCK_OFF"), "GLEAMING: Tyranitar gains Knock Off")
check(not has(T.listFor("TUTOR", "TYRANITAR", {}, "polished"), "KNOCK_OFF"), "POLISHED: it does not")
eq(text(T.listFor("TUTOR", "DRAGONITE", { "DOUBLE_EDGE", "BODY_SLAM" }, "gleaming", function(m)
  return not T.isNew("TUTOR", m)
end)), "DOUBLE_EDGE BODY_SLAM", "GLEAMING: Dragonite keeps Double-Edge (the cart's new tutor moves aside)")
for move, row in pairs(data.TUTOR) do
  check(next(row.drop or {}) == nil, move .. ": drops nobody")
  check(#(row.add or {}) > 0, move .. ": a row adds someone")
end

-- 3. The real data, with a cache: every add is new.
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua", "r")
if f then
  f:close()
  local pokemon = dofile(root .. "/data/generated/pokemon.lua")
  local gains = 0
  for move, row in pairs(data.TUTOR) do
    for _, s in ipairs(row.add or {}) do
      check(not has(pokemon[s] and pokemon[s].tutorMoves, move), move .. ": " .. s .. " did not have it")
      gains = gains + 1
    end
  end
  print(("  %d gains"):format(gains))
else
  print("No POKEPORT_POLISHED_CACHE: the real data was not checked")
end

print(("teachables tutors: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
