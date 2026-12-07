-- The estate agent's number and calls (cart/runtime/HouseAgentPhone.lua,
-- docs/dev/house-advisor-plan.md, PR 2): what is told at registration,
-- what queues at each milestone, the drops, CASUAL's trainer, EXTRAS Off,
-- the ring, the texts.
--   luajit tests/polished_cart_houseagentphone_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house agent phone")
local check, eq = S.check, S.eq

local House = require("cart.runtime.House")
local Services = require("cart.runtime.HouseServices")
local AgentPhone = require("cart.runtime.HouseAgentPhone")

local function phone()
  local p = { list = {}, slot = 0 }
  function p.hasContact(_, id) return p.list[id] == true end
  function p.addContact(_, id) p.list[id] = true return true end
  function p.specialCallVar() return p.slot end
  function p.hasSpecialCall() return p.slot ~= 0 end
  function p.clearSpecialCall() p.slot = 0 end
  function p.queueSpecialCall(_, id) p.slot = id end
  return p
end
local function save(upgrades)
  return { [House.KEY] = { owned = true, plots = {}, upgrades = upgrades or {} } }
end
local function keysOf(waiting)
  local out = {}
  for _, call in ipairs(waiting) do out[#out + 1] = table.concat(call.keys, "+") end
  return table.concat(out, ",")
end

-- ---------------------------------------------------------------- the number

local P = phone()
local s = save()
check(AgentPhone.register(s, { badges = 4 }, P), "the number registered at four badges")
check(P.list[AgentPhone.CONTACT], "her row in the book")
check(not AgentPhone.register(s, { badges = 4 }, P), "registering again: nothing new")
local rec = AgentPhone.record(s)
for _, key in ipairs({ "record", "dummy", "daycare", "tms", "tutor", "pen1", "pen2", "pen3" }) do
  check(rec.told[key], key .. ": qualified at registration, told")
end
check(not rec.told.garden, "the garden not told yet")
eq(#AgentPhone.update(s, { badges = 4 }), 0, "four badges: nothing to call")

-- ---------------------------------------------------------------- the milestones

eq(keysOf(AgentPhone.update(s, { badges = 5 })), "garden+gardener",
  "five badges: one call, the garden and the gardener")
eq(keysOf(AgentPhone.update(s, { badges = 5 })), "garden+gardener", "the same call, not twice")
eq(AgentPhone.take(s)[2], "gardener", "the call taken")
eq(#AgentPhone.record(s).waiting, 0, "nothing waits after it")
eq(keysOf(AgentPhone.update(s, { badges = 6 })), "shop", "six badges: the catalogue (BOUTIQUE needs it)")
check(AgentPhone.record(s).told.boutique, "BOUTIQUE told silently")
AgentPhone.take(s)
-- Seven badges without the catalogue: CANDY told silently.
eq(#AgentPhone.update(s, { badges = 7 }), 0, "seven badges, no catalogue: no call")
check(AgentPhone.record(s).told.candy, "CANDY told silently")
-- Seven badges with it: CANDY called.
local s2 = save({ shop = true })
AgentPhone.register(s2, { badges = 6 }, phone())
eq(keysOf(AgentPhone.update(s2, { badges = 7 })), "candy", "seven badges with the catalogue: CANDY")
-- The Hall of Fame: the trainer; not with CASUAL's free trainer.
eq(keysOf(AgentPhone.update(s, { badges = 8, hof = true })), "trainer", "the Hall of Fame: the trainer")
local s3 = save({ trainer = true })
AgentPhone.register(s3, { badges = 8 }, phone())
eq(#AgentPhone.update(s3, { badges = 8, hof = true }), 0, "CASUAL's trainer already there: no call")

-- A call whose upgrades were bought before it rings is dropped, one
-- bought of two kept short.
local s4 = save()
AgentPhone.register(s4, { badges = 4 }, phone())
AgentPhone.update(s4, { badges = 5 })
Services.record(s4).garden = true
eq(keysOf(AgentPhone.update(s4, { badges = 5 })), "gardener", "the garden bought: the gardener alone")
Services.record(s4).gardener = true
eq(#AgentPhone.update(s4, { badges = 5 }), 0, "both bought: the call dropped")

-- Not registered: nothing queues.
local s5 = save()
eq(#AgentPhone.update(s5, { badges = 6 }), 0, "no number: no call")

-- ---------------------------------------------------------------- the ring

local s6 = save()
local P6 = phone()
AgentPhone.register(s6, { badges = 4 }, P6)
AgentPhone.update(s6, { badges = 5 })
check(AgentPhone.ring(s6, P6), "rung into the empty slot")
eq(P6.slot, AgentPhone.CALL_ID, "her special call in the slot")
check(not AgentPhone.ring(s6, P6), "not rung twice")
local P7 = phone()
P7.slot = 9
check(not AgentPhone.ring(s6, P7), "a ROM call in the slot: she waits")
eq(P7.slot, 9, "the ROM call kept")
AgentPhone.take(s6)
AgentPhone.ring(s6, P6)
eq(P6.slot, 0, "nothing waits: her call out of the slot")

-- ---------------------------------------------------------------- what opens

check(AgentPhone.opensMore(save({ shop = true }), "shop", { badges = 6 }), "the catalogue opens BOUTIQUE")
check(not AgentPhone.opensMore(save({ shop = true, boutique = true }), "shop", { badges = 6 }),
  "BOUTIQUE bought already: nothing new")
check(AgentPhone.opensMore(save({ pen1 = true }), "pen1", { badges = 4 }), "PEN LVL 1 opens LVL 2")
check(not AgentPhone.opensMore(save({ dummy = true }), "dummy", { badges = 4 }), "the dummy opens nothing")

-- ---------------------------------------------------------------- the texts

eq(AgentPhone.names({ "garden" }), "GARDEN", "one name")
eq(AgentPhone.names({ "garden", "gardener" }), "GARDEN\nand GARDENER", "two names, and before the last")
eq(AgentPhone.names({ "a", "b", "c" }), "a\nb\vand c", "three lines")
local call = AgentPhone.callText({ "shop" })
check(call:find("Nora here", 1, true) and call:find("CATALOGUE", 1, true) and call:find("See you soon", 1, true),
  "her call names the catalogue")
eq(AgentPhone.answerText({}), AgentPhone.TEXT.outNothing, "nothing open: nothing new")
check(AgentPhone.answerText({ "tms" }):find("TM COUNTER", 1, true), "something open: named")
local function glyphs(line)
  local _, n = line:gsub("[^\128-\191]", "")
  return n
end
for k, v in pairs(AgentPhone.TEXT) do
  local text = v:gsub("{PLAYER}", "ABCDEFG")
  for line in (text:gsub("[\n\v\f]", "\0") .. "\0"):gmatch("(%Z*)%z") do
    check(glyphs(line) <= 18, ("%s: %q fits 18 glyphs"):format(k, line))
  end
end
for _, key in ipairs(Services.ORDER) do
  check(glyphs("and " .. Services.UPGRADES[key].label) <= 18, key .. ": its name line fits")
end

-- ---------------------------------------------------------------- the row and EXTRAS

local row = AgentPhone.row()
eq(row.index, AgentPhone.CONTACT, "her contact slot")
eq(row.name, "Nora", "her name")
check(row.cartAgent and not row.class, "a non-trainer row of the cart's")
local info = AgentPhone.info(nil, row, {})
eq(info.className, "Estate Agent", "her title")
eq(info.sprite.name, House.AGENT.sprite, "the agent's sprite")

local Options = require("cart.runtime.Options")
local extrasOn = Options.extrasOn
Options.extrasOn = function() return false end
AgentPhone.state.phone = phone()
check(not AgentPhone.give({ save = save(), show = function() end }), "EXTRAS Off: no number")
local s8 = save()
local P8 = phone()
eq(AgentPhone.check({ save = s8 }, setmetatable({ SPECIAL_CALLS = {} }, { __index = P8 })), nil,
  "EXTRAS Off: no call")
check(not AgentPhone.record(s8).registered, "EXTRAS Off: nothing registered on load")
Options.extrasOn = extrasOn

-- A save owning the house gets the number on load, silently.
local shown = 0
local s9 = save()
local P9 = setmetatable({ SPECIAL_CALLS = {} }, { __index = phone() })
AgentPhone.check({ save = s9 }, P9)
check(AgentPhone.record(s9).registered, "an owned house: the number on load")
eq(shown, 0, "without a box")
AgentPhone.state.phone = phone()
local said = {}
check(AgentPhone.give({ save = save(), show = function(t) said[#said + 1] = t end,
  playerName = function() return "GOLD" end }), "the number given at the desk")
eq(said[2], "GOLD got\nNora's number!", "the registered line")

S.finish()
