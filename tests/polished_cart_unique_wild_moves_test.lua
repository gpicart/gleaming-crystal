-- Polished's unique wild moves (cart/runtime/UniqueWildMoves.lua).
--   luajit tests/polished_cart_unique_wild_moves_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart unique wild moves")
local eq = S.eq

local U = require("cart.runtime.UniqueWildMoves")

local MOVES = { FLY = { pp = 15 }, SURF = { pp = 15 }, EXPLOSION = { pp = 5 }, ROCK_BLAST = { pp = 10 } }
local function mon(species, form, ...)
  local m = { species = species, form = form, dvs = { form = form }, moves = {} }
  for i, id in ipairs({ ... }) do m.moves[i] = { id = id, pp = 10, maxPp = 10 } end
  return m
end
local function always(_) return 255 end
local function never(_) return 0 end

-- The table: the ROM's 73 rows less the placeholders.
eq(#U.ROWS, 53, "53 rows with a move")

-- Yellow Forest: a plain Pikachu taught Fly becomes the flying one.
local p = mon("PIKACHU", nil, "THUNDERSHOCK", "GROWL")
eq(U.teach(p, "YELLOW_FOREST", MOVES, always), "FLY", "a plain Pikachu learns Fly")
eq(p.moves[3].id, "FLY", "in the first empty slot from the second on")
eq(p.moves[3].maxPp, 15, "with the move's PP")
eq(p.form, "PIKACHU_FLY_FORM", "and flies")
eq(p.dvs.form, "PIKACHU_FLY_FORM", "the DVs' copy too")

local q = mon("PIKACHU", nil, "THUNDERSHOCK")
eq(U.teach(q, "LANDMARK_YELLOW_FOREST", MOVES, never), nil, "half the time it does not")
eq(q.form, nil, "and stays plain")

-- The surfing Pikachu always knows Surf, and never Fly.
local s = mon("PIKACHU", "PIKACHU_SURF_FORM", "THUNDERSHOCK", "GROWL", "QUICK_ATTACK", "TAIL_WHIP")
eq(U.teach(s, "YELLOW_FOREST", MOVES, never), "SURF", "Surf even on a losing roll")
eq(s.moves[1].id, "SURF", "over the first move when all four are full")
eq(s.form, "PIKACHU_SURF_FORM", "still the surfer")

local known = mon("PIKACHU", "PIKACHU_SURF_FORM", "SURF")
U.teach(known, "YELLOW_FOREST", MOVES, never)
eq(#known.moves, 1, "a mon that knows it is not taught twice")

-- Elsewhere a Pikachu is just a Pikachu.
local r = mon("PIKACHU", nil, "THUNDERSHOCK")
eq(U.teach(r, "ROUTE_2", MOVES, always), nil, "no row, no move")
eq(r.form, nil, "no form")

-- The event mons always learn theirs.
local v = mon("VOLTORB", nil, "TACKLE")
eq(U.teach(v, "MAHOGANY_TOWN", MOVES, never), "EXPLOSION", "the Rocket base's Voltorb explodes")
local a = mon("AIPOM", nil)
eq(U.teach(a, "ROUTE_44", MOVES, always), "ROCK_BLAST", "a mon with no moves")
eq(a.moves[1].id, "ROCK_BLAST", "gets it first")

-- The Mon.new wrap: wild mons only, at the player's landmark.
local Mon = { new = function(_, species) return mon(species, nil, "THUNDERSHOCK") end }
local saved = U.random
U.random = always
U.patch(Mon, function() return "YELLOW_FOREST" end, function() return { moves = MOVES } end)
eq(Mon.new({}, "PIKACHU", 20, { wild = true }).form, "PIKACHU_FLY_FORM", "a wild one flies")
eq(Mon.new({}, "PIKACHU", 20, {}).form, nil, "a gift does not")
U.random = saved

S.finish()
