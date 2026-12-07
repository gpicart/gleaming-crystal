-- Olivine Gym's two trainers battle (cart/runtime/OlivineGymTrainers.lua).
--   luajit tests/polished_cart_olivinegym_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart olivine gym trainers")
local check, eq = S.check, S.eq

local O = require("cart.runtime.OlivineGymTrainers")
local Rivals = require("cart.runtime.Rivals")

-- The lines fit the text box.
for _, t in ipairs(O.TRAINERS) do
  for _, what in ipairs({ "seen", "win", "after" }) do
    eq(#Rivals.lineErrors(t[what]), 0, t.key .. " " .. what .. ": every line fits")
  end
end

-- prepare: one new member per class, the Lighthouse's left alone.
local trainers = { classes = {
  GENTLEMAN = { index = 21, trainers = { { name = "PRESTON", party = { { level = 18, species = "GROWLITHE" } } },
    { name = "ALFRED", party = {} } } },
  LASS = { index = 11, trainers = { [1] = { name = "CONNIE", party = {} } } },
} }
eq(O.prepare(trainers), 2, "two parties")
eq(#trainers.classes.GENTLEMAN.trainers, 3, "the Gentleman's is a new member")
eq(trainers.classes.GENTLEMAN.trainers[1].party[1].species, "GROWLITHE", "the Lighthouse's Preston unchanged")
eq(O.state.members.preston.member, 3, "Preston's member")
eq(O.state.members.connie.member, 2, "Connie's member")
eq(O.state.members.connie.class, 11, "Connie's class index")
eq(O.prepare(trainers), 2, "a second prepare")
eq(#trainers.classes.GENTLEMAN.trainers, 3, "finds its own member again")
eq(O.prepare(nil), 0, "no table, nothing")
O.prepare(trainers)

-- install: the class-0 structs become battles.
local function gym()
  return { OLIVINE_GYM = { objects = {
    { sprite = "SPRITE_JASMINE" },
    { sprite = "SPRITE_GENTLEMAN", trainer = { class = 0, member = 0, id = 0, event = 37,
      seenText = "p:seen", scriptKey = "p:script" } },
    { sprite = "SPRITE_LASS", trainer = { class = 0, member = 0, id = 0, event = 36,
      seenText = "c:seen", scriptKey = "c:script" } },
  } } }
end
local maps, scripts, text = gym(), { ["p:script"] = {}, ["c:script"] = {} }, {}
eq(O.install(maps, scripts, text), 2, "both rewritten")
local g = maps.OLIVINE_GYM.objects[2].trainer
eq(g.class, 21, "the Gentleman's class")
eq(g.member, 3, "his member")
eq(g.event, 37, "Polished's flag kept")
eq(g.seenText, O.key(O.TRAINERS[1], "seen"), "his seen line")
check(text[g.seenText]:match("{DONE}$") ~= nil, "the line is in the text table")
check(text[g.winText] ~= nil, "a line when beaten")
local s = scripts[g.scriptKey]
eq(s[1].op, "endifjustbattled", "nothing straight after the battle")
eq(s[2].event, O.BEAT_JASMINE, "after Jasmine")
eq(s[3].script, "p:script", "Polished's own script")
eq(s[4].text, O.key(O.TRAINERS[1], "after"), "else the cart's line")
eq(maps.OLIVINE_GYM.objects[3].trainer.class, 11, "the Lass's class")
eq(O.install(maps, scripts, text), 0, "a second install changes nothing")
eq(O.install({}, scripts, text), 0, "no gym, nothing")

S.finish()
