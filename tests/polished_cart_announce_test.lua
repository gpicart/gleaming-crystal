-- Phase 30, PR 3: Lyra's calls (cart/runtime/Announce.lua): the
-- milestones, the queue, the engine's one slot, old saves, EXTRAS, the
-- lines' widths.
--   luajit tests/polished_cart_announce_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart announce")
local check, eq = S.check, S.eq

local Announce = require("cart.runtime.Announce")
dofile("tests/phone_events.lua") -- the engine's phone tables (v0.4.7: from events.lua)
local Phone = require("src.core.gen2.Phone")
local Audit = dofile("tools/text_audit.lua")

-- The cart's row.
Announce.install(Phone)
local row = Phone.SPECIAL_CALLS[Announce.ID]
eq(row and row.contact, Announce.CONTACT, "the cart's special call, Lyra's")
eq(row and row.scriptKey, Announce.SCRIPT, "with the cart's script")
for id = 1, 8 do check(Phone.SPECIAL_CALLS[id].scriptKey ~= Announce.SCRIPT, "ROM row " .. id .. " untouched") end
local save = {}
Phone.queueSpecialCall(save, Announce.ID)
local call = Phone.checkSpecialCall(save, { environment = "TOWN" })
eq(call and call.scriptKey, Announce.SCRIPT, "the engine rings it outside")
eq(Phone.checkSpecialCall(save, { environment = "INDOOR" }), nil, "not inside")
Phone.clearSpecialCall(save)

-- A new game: nothing told, each milestone once, in order.
save = {}
local p = { badges = 0 }
Announce.seed(save, p, false)
eq(#Announce.update(save, p, true), 0, "nothing reached")
p.gear = true
eq(table.concat(Announce.update(save, p, true), ","), "gear", "the Pokegear")
eq(Announce.ring(save, Phone, true), "gear", "into the empty slot")
eq(Phone.specialCallVar(save), Announce.ID, "the slot holds the cart's call")
p.badges = 4
eq(table.concat(Announce.update(save, p, true), ","), "gear,wanderer,house", "two and four badges wait behind")
eq(Announce.ring(save, Phone, true), nil, "the slot is taken: no second call")
local key, lines = Announce.take(save)
eq(key, "gear", "the call: the Pokegear's")
check(lines and lines:find("missions", 1, true), "its lines")
Phone.clearSpecialCall(save)
-- A ROM call queued first goes first.
Phone.queueSpecialCall(save, 3)
eq(Announce.ring(save, Phone, true), nil, "a ROM call in the slot: wait")
eq(Phone.specialCallVar(save), 3, "the ROM's call kept")
Phone.clearSpecialCall(save)
eq(Announce.ring(save, Phone, true), "wanderer", "then the next")
Announce.take(save)
Phone.clearSpecialCall(save)
check(Announce.record(save).told.gear and Announce.record(save).told.wanderer, "told")
eq(table.concat(Announce.update(save, p, true), ","), "house", "never twice")

-- EXTRAS Off: nothing queued, nothing rung; called once it is on.
local off = {}
local q = { badges = 2, gear = true }
Announce.seed(off, { badges = 0 }, false)
eq(#Announce.update(off, q, false), 0, "EXTRAS Off: nothing queued")
eq(Announce.ring(off, Phone, false), nil, "nor rung")
eq(table.concat(Announce.update(off, q, true), ","), "gear,wanderer", "EXTRAS on: both")

-- An old save: what is passed is told, silently; the house rings unowned.
local old = {}
local all = { gear = true, badges = 16, radio = true, hof = true, red = true }
Announce.seed(old, all, false)
eq(table.concat(Announce.update(old, all, true), ","), "house", "an old save: only the house, not owned")
local owner = {}
Announce.seed(owner, all, true)
eq(#Announce.update(owner, all, true), 0, "an old save with the house: silent")
Announce.seed(owner, { badges = 0 }, true)
check(Announce.record(owner).told.red, "seeded once")

-- The milestones.
check(Announce.reached("radio", { radio = true }) and not Announce.reached("radio", {}), "the Radio Tower")
check(Announce.reached("hof", { hof = true }) and Announce.reached("red", { red = true }), "the Hall of Fame, Red")
check(not Announce.reached("house", { badges = 3 }), "three badges: no house")

-- Super Fly (docs/dev/super-fly-plan.md): Celadon, only while Super Fly
-- is not learned; learned first, the call is dropped.
check(not Announce.reached("superfly", {}), "Celadon not visited: no call")
check(not Announce.reached("superfly", { kantoCities = 9 }), "other Kanto cities: no call")
check(Announce.reached("superfly", { celadon = true }), "Celadon: Amelia's call")
check(not Announce.reached("superfly", { celadon = true, superFly = true }), "Super Fly learned: no call")
do
  local s3 = {}
  Announce.seed(s3, { badges = 16 }, true)
  eq(table.concat(Announce.update(s3, { badges = 16, celadon = true }, true), ","), "superfly", "queued")
  eq(#Announce.update(s3, { badges = 16, celadon = true, superFly = true }, true), 0,
    "Amelia found before the call: dropped")
end

-- Mt. Silver: the League won with sixteen badges while Oak has not opened
-- it; Oak beaten first, the call is dropped; an old save still gets it.
check(not Announce.reached("silver", { hof = true, badges = 16 }), "one League win: no call")
check(Announce.reached("silver", { leagueAgain = true }), "the League again: Oak's call")
check(not Announce.reached("silver", { leagueAgain = true, silverOpen = true }), "Mt. Silver open: no call")
do
  local s4 = {}
  Announce.seed(s4, { badges = 16, hof = true }, true)
  eq(table.concat(Announce.update(s4, { badges = 16, hof = true, leagueAgain = true }, true), ","), "silver", "queued")
  eq(#Announce.update(s4, { badges = 16, hof = true, leagueAgain = true, silverOpen = true }, true), 0,
    "Oak beaten before the call: dropped")
  Announce.update(s4, { badges = 16, hof = true, leagueAgain = true }, true)
  local key2, lines2 = Announce.take(s4)
  eq(key2, "silver", "the call is Mt. Silver's")
  check(lines2:find("Prof.Oak", 1, true) and lines2:find("Pallet Town", 1, true), "Lyra sends you to Oak")
  eq(#Announce.update(s4, { badges = 16, hof = true, leagueAgain = true }, true), 0, "told once")
end

-- The Rainbow Wing: the three beasts caught after the League while the
-- Wing is not had (the sages' own test); the Wing taken first, dropped.
check(not Announce.reached("rainbow", { beasts = true }), "beasts before the League: no call")
check(not Announce.reached("rainbow", { league = true }), "the League alone: no call")
check(Announce.reached("rainbow", { league = true, beasts = true }), "the League and the beasts: the sages' call")
check(not Announce.reached("rainbow", { league = true, beasts = true, rainbowWing = true }), "the Wing had: no call")
do
  local s5 = {}
  Announce.seed(s5, { badges = 16, hof = true, league = true }, true)
  local p2 = { badges = 16, hof = true, league = true, beasts = true }
  eq(table.concat(Announce.update(s5, p2, false), ","), "", "EXTRAS Off: not queued")
  eq(table.concat(Announce.update(s5, p2, true), ","), "rainbow", "queued")
  eq(#Announce.update(s5, { badges = 16, hof = true, league = true, beasts = true, rainbowWing = true }, true), 0,
    "the Wing taken before the call: dropped")
  Announce.update(s5, p2, true)
  local key3, lines3 = Announce.take(s5)
  eq(key3, "rainbow", "the call is the Rainbow Wing's")
  check(lines3:find("Tin Tower", 1, true) and lines3:find("Ecruteak", 1, true), "Lyra sends you to the Tin Tower")
  eq(#Announce.update(s5, p2, true), 0, "told once")
  -- An old save that has the beasts already: seeded as told.
  local s6 = {}
  Announce.seed(s6, p2, true)
  eq(#Announce.update(s6, p2, true), 0, "an old save with the beasts: silent")
end

-- Kurt's GS Ball: the League won while Kurt has not shown it; a visit to
-- Kurt first drops it.  It rings after the Champion's call.
check(not Announce.reached("gsball", {}), "before the League: no GS Ball call")
check(Announce.reached("gsball", { league = true }), "the League: Kurt's call")
check(not Announce.reached("gsball", { league = true, gsBallShown = true }), "Kurt visited: no call")
-- The Unown door: the League opens it, unless the Unown did first.
check(not Announce.reached("doors", {}), "before the League: no door call")
check(Announce.reached("doors", { league = true }), "the League: the door's call")
check(not Announce.reached("doors", { league = true, unownDoll = true }), "the Unown opened it: no call")
-- The shrine: Celebi caught while the trip is not made.
check(not Announce.reached("shrine", {}), "no Celebi: no shrine call")
check(Announce.reached("shrine", { celebi = true }), "Celebi caught: the shrine's call")
check(not Announce.reached("shrine", { celebi = true, timeTravel = true }), "the trip made: no call")
do
  local order = table.concat(Announce.ORDER, ",")
  check(order:find("hof,.*gsball,doors,shrine$") ~= nil, "gsball, doors and shrine last, after hof (" .. order .. ")")
  local s7 = {}
  Announce.seed(s7, { badges = 8 }, true)
  local p3 = { badges = 16, hof = true, league = true }
  eq(table.concat(Announce.update(s7, p3, false), ","), "", "EXTRAS Off: not queued")
  eq(table.concat(Announce.update(s7, p3, true), ","), "hof,gsball,doors",
    "the Champion's call, Kurt's, the Unown door's")
  eq(table.concat(Announce.update(s7, { badges = 16, hof = true, league = true, gsBallShown = true }, true), ","),
    "hof,doors", "Kurt visited before the call: dropped")
  eq(table.concat(Announce.update(s7, { badges = 16, hof = true, league = true, gsBallShown = true,
    unownDoll = true }, true), ","), "hof", "the Unown Doll had before the call: dropped")
  local s8 = {}
  Announce.seed(s8, p3, true)
  Announce.update(s8, p3, true)
  eq(#Announce.update(s8, p3, true), 0, "an old save past the League: silent")
  local q2 = { badges = 16, hof = true, league = true, gsBallShown = true, celebi = true }
  eq(table.concat(Announce.update(s8, q2, true), ","), "shrine", "Celebi caught: queued")
  local key4, lines4 = Announce.take(s8)
  eq(key4, "shrine", "the call is the shrine's")
  check(lines4:find("Ilex Forest", 1, true) and lines4:find("Celebi", 1, true), "Lyra sends you to the shrine")
  eq(#Announce.update(s8, q2, true), 0, "told once")
  local s9 = {}
  Announce.seed(s9, { badges = 16, hof = true, league = true, gsBallShown = true }, true)
  Announce.update(s9, q2, true)
  eq(#Announce.update(s9, { badges = 16, hof = true, league = true, gsBallShown = true, celebi = true,
    timeTravel = true }, true), 0, "the trip made before the call: dropped")
  local s10 = {}
  Announce.seed(s10, { badges = 8 }, true)
  Announce.update(s10, p3, true)
  Announce.take(s10)
  local k2, l2 = Announce.take(s10)
  check(k2 == "gsball" and l2:find("Kurt", 1, true) and l2:find("Azalea Town", 1, true), "Lyra sends you to Kurt")
  local k3, l3 = Announce.take(s10)
  check(k3 == "doors" and l3:find("Ruins of Alph", 1, true) and l3:find("Route 47", 1, true),
    "Lyra sends you to the Ruins and Route 47")
end

-- Every line fits its box, Lyra's and Elm's.
for _, k in ipairs(Announce.ORDER) do
  for who, set in pairs({ Lyra = Announce.LINES, Elm = Announce.ELM_LINES }) do
    local text = set[k]
    check(text ~= nil, k .. ": " .. who .. "'s lines")
    local errs = Audit.checkBox(text or "")
    eq(#errs, 0, k .. " (" .. who .. ") fits (" .. tostring(errs[1]) .. ")")
  end
end

-- Playtest (2026-11-16): without Lyra's number, Elm calls, in his words;
-- with it, Lyra.
do
  local s2 = {}
  local fake = setmetatable({ hasContact = function() return false end }, { __index = Phone })
  Announce.seed(s2, { badges = 0 }, false)
  Announce.update(s2, { gear = true, badges = 0 }, true)
  eq(Announce.ring(s2, fake, true), "gear", "the Pokegear's call")
  eq(Phone.SPECIAL_CALLS[Announce.ID].contact, Announce.ELM, "rung from Elm's number")
  local k2, l2 = Announce.take(s2)
  check(k2 == "gear" and l2:find("PROF.ELM", 1, true) and l2:find("forgot", 1, true), "Elm's lines")
  Phone.clearSpecialCall(s2)
  local withLyra = setmetatable({ hasContact = function(_, id) return id == Announce.CONTACT end }, { __index = Phone })
  Announce.update(s2, { gear = true, badges = 2 }, true)
  eq(Announce.ring(s2, withLyra, true), "wanderer", "the next call")
  eq(Phone.SPECIAL_CALLS[Announce.ID].contact, Announce.CONTACT, "rung from Lyra's number")
  local _, l3 = Announce.take(s2)
  check(l3:find("Lyra", 1, true), "Lyra's lines")
  Phone.clearSpecialCall(s2)
end

S.finish()
