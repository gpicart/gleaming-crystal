-- Pikachu learns Surf or Fly from the HMs (cart/runtime/PikachuForms.lua).
--   luajit tests/polished_cart_pikachu_forms_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart pikachu forms")
local check, eq = S.check, S.eq

local P = require("cart.runtime.PikachuForms")

local function pika(form, ...)
  local m = { species = "PIKACHU", form = form, dvs = { form = form }, moves = {} }
  for i, id in ipairs({ ... }) do m.moves[i] = { id = id } end
  return m
end

-- Who may learn what.
check(P.allowed(pika(nil), "SURF"), "a plain Pikachu may learn Surf")
check(P.allowed(pika(nil), "FLY"), "and Fly")
check(P.allowed(pika("PIKACHU_SURF_FORM"), "SURF"), "the surfer, Surf")
check(not P.allowed(pika("PIKACHU_SURF_FORM"), "FLY"), "the surfer, never Fly")
check(not P.allowed(pika("PIKACHU_FLY_FORM"), "SURF"), "the flier, never Surf")
check(P.allowed(pika("PIKACHU_RED_FORM"), "SURF"), "Red's Pikachu, Surf (its signature move)")
check(not P.allowed(pika("PIKACHU_RED_FORM"), "FLY"), "Red's Pikachu, never Fly")
check(P.allowed(pika("PIKACHU_SPARK_FORM"), "SURF"), "Spark's Pikachu, Surf")
check(not P.allowed(pika("PIKACHU_SPARK_FORM"), "FLY"), "Spark's Pikachu, never Fly")
check(P.allowed(pika("PIKACHU_YELLOW_FORM"), "SURF") and P.allowed(pika("PIKACHU_YELLOW_FORM"), "FLY"),
  "Yellow's Pikachu, both")
check(not P.allowed(pika("PIKACHU_OTHER_FORM"), "SURF"), "a form with no row, neither")
check(P.allowed(pika("PIKACHU_SURF_FORM"), "THUNDERBOLT"), "other moves are not ours")
check(P.allowed({ species = "LAPRAS" }, "FLY"), "other species are not ours")

-- Learning gives the form.
local p = pika(nil)
eq(P.learned(p, "SURF"), "PIKACHU_SURF_FORM", "Surf makes a surfer")
eq(p.dvs.form, "PIKACHU_SURF_FORM", "the DVs' copy too")
eq(P.learned(p, "FLY"), nil, "a surfer stays one")
local f = pika(nil)
P.learned(f, "FLY")
eq(f.form, "PIKACHU_FLY_FORM", "Fly makes a flier")
eq(P.learned(pika(nil), "THUNDERBOLT"), nil, "another move, no form")

-- The machine list.
local pokemon = { PIKACHU = { tmhm = { "THUNDERBOLT" } } }
eq(P.patchSpecies(pokemon), 2, "two machines added")
eq(P.patchSpecies(pokemon), 0, "once")
eq(#pokemon.PIKACHU.tmhm, 3, "three in all")

-- RELEARN.
local r = P.relearnMoves(pika("PIKACHU_SURF_FORM", "THUNDERSHOCK"), { "GROWL" })
eq(r[2], "SURF", "the surfer can relearn Surf")
eq(#P.relearnMoves(pika("PIKACHU_SURF_FORM", "SURF"), { "GROWL" }), 1, "not when it knows it")
eq(P.relearnMoves(pika("PIKACHU_FLY_FORM"), {})[1], "FLY", "the flier, Fly")
eq(#P.relearnMoves(pika(nil), { "GROWL" }), 1, "a plain Pikachu, nothing more")
local y = P.relearnMoves(pika("PIKACHU_YELLOW_FORM", "THUNDERSHOCK"), { "GROWL" })
eq(table.concat(y, " "), "GROWL SURF FLY", "Yellow's Pikachu can relearn Surf and Fly")
y = P.relearnMoves(pika("PIKACHU_YELLOW_FORM", "SURF"), { "GROWL" })
eq(table.concat(y, " "), "GROWL FLY", "only the one it forgot")
eq(P.relearnMoves(pika("PIKACHU_RED_FORM"), {})[1], "SURF", "Red's, Surf")
eq(P.relearnMoves(pika("PIKACHU_SPARK_FORM"), {})[1], "SURF", "Spark's, Surf")

S.finish()
