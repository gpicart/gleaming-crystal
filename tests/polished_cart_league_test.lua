-- Phase 10, PR 5: the credits roll's Gleaming Crystal act (cart/runtime/
-- Credits.lua), on a stand-in of the engine's script.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Credits = dofile("cart/runtime/Credits.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The engine's shape: commands counting down from $ff, ids from 0, a roll
-- ending on `COPYRIGHT, 0, WAIT, 20, WAIT, 19, THEEND, WAIT, 20, END`.
local function engine()
  local C = { END = 0xff, WAIT = 0xfe, SCENE = 0xfd, CLEAR = 0xfc, THEEND = 0xf9, STRINGS = {},
    ID = { BRYANTHABOI = 0, STAFF = 1, PRODUCER = 2, COPYRIGHT = 3 } }
  C.SCRIPT = { C.CLEAR, 1, 0, C.WAIT, 8, C.SCENE, 3, 2, 0, 0, 1, C.WAIT, 12,
    3, 0, C.WAIT, 20, C.WAIT, 19, C.THEEND, C.WAIT, 20, C.END }
  return C
end

local C = engine()
eq(Credits.tailIndex(C), 14, "the tail starts at the copyright")
eq(Credits.patch(C), true, "the roll is patched")
eq(C.ID.GLEAMING_GLEAMING, 4, "the new strings come past the engine's last id")
eq(C.STRINGS[4], "GLEAMING CRYSTAL 1.2", "the act's heading")
eq(C.STRINGS[C.ID.GLEAMING_RANGI], "      RANGI42", "Rangi42 credited")
eq(C.SCRIPT[14], C.WAIT, "the act opens with the blank wait")
eq(C.SCRIPT[16], C.CLEAR, "and a cleared banner")
eq(C.SCRIPT[18], 1, "")
eq(C.SCRIPT[19], C.SCENE, "then a scene")
eq(C.SCRIPT[21], 4, "the first group: Gleaming Crystal on row 0")
eq(C.SCRIPT[22], 0, "")
local tail = Credits.tailIndex(C)
eq(C.SCRIPT[tail], 3, "the copyright still follows")
eq(C.SCRIPT[#C.SCRIPT], C.END, "and the roll still ends")
eq(#C.SCRIPT, 23 + 7 + 3 * 2 + 2 + 4 * (4 * 2 + 2), "seven bytes of cue and five groups added")
do
  local words = {}
  for _, key in ipairs({ "G1R_BASED", "G1R_POKEMON", "G1R_RECOMP", "G1R_PROJECT", "G1R_BOIS" }) do
    words[#words + 1] = (Credits.LINES[key]:gsub("^ +", ""))
  end
  eq(table.concat(words, " "), "BASED ON THE POKEMON GEN 1 RECOMPILATION PROJECT BY BOIS CLUB GAMES, LLC",
    "gen1recomp's sentence, whole")
  eq((Credits.LINES.G1R_URL1 .. Credits.LINES.G1R_URL2 .. Credits.LINES.G1R_URL3):gsub(" ", ""),
    "GITHUB.COM/BRYANTHABOI/GEN1RECOMP", "and its address")
  eq((Credits.LINES.PAPERMON_BASED .. Credits.LINES.PAPERMON):gsub(" +", " "),
    "BASED ON NEXHAS28'S PAPERMON", "Papermon's sentence, whole")
  eq((Credits.LINES.PAPERMON_URL1 .. Credits.LINES.PAPERMON_URL2):gsub(" ", ""),
    "GITHUB.COM/NEXHAS28/PAPERMON", "and its address")
end
for _, line in pairs(Credits.LINES) do
  total = total + 1
  if #line <= 20 then passed = passed + 1 else print("FAIL: line over 20 tiles: " .. line) end
end
eq(Credits.patch(C), false, "a second patch is a no-op")
eq(Credits.patch({ SCRIPT = { 1, 2 }, STRINGS = {}, ID = { COPYRIGHT = 9 } }), false, "no tail: left as it is")

-- The phone's non-trainer names (cart/runtime/PhoneNames.lua), on the
-- engine's own Phone module.
local PhoneNames = dofile("cart/runtime/PhoneNames.lua")
dofile("tests/phone_events.lua") -- the engine's phone tables (v0.4.7: from events.lua)
local Phone = require("src.core.gen2.Phone")
eq(PhoneNames.wrap(Phone), true, "contactName wrapped")
eq(PhoneNames.wrap(Phone), false, "once")
local name, sub = Phone.contactName(Phone.PHONECONTACT_ELM)
eq(name, "Prof.Elm", "Elm: Polished's name")
eq(sub, "Pokémon Prof.", "and the line under it")
name, sub = Phone.contactName(Phone.PHONECONTACT_MOM)
eq(name, "Mom", "Mom")
eq(sub, nil, "with nothing under it")
eq((Phone.contactName(Phone.PHONECONTACT_BIKESHOP)), "Miracle Cycle", "the bike shop")
eq((select(2, Phone.contactName(Phone.PHONECONTACT_BILL))), "Pokémaniac", "Bill's line")
-- Phase 36: Crystal's name over Polished's line (the contact built from
-- one dataset, the titles read from the other) still gets Polished's name.
local savedTitle = Phone.NON_TRAINER_TITLES[4]
Phone.NON_TRAINER_TITLES[4] = "Pokémon Prof."
name, sub = Phone.contactName(Phone.PHONECONTACT_ELM)
eq(name, "Prof.Elm", "Crystal's name over Polished's line: Polished's name")
eq(sub, "Pokémon Prof.", "and its line")
Phone.NON_TRAINER_TITLES[4] = savedTitle
local saved = Phone.CONTACTS[Phone.PHONECONTACT_ELM].name
Phone.CONTACTS[Phone.PHONECONTACT_ELM].name = "ELM SAN"
eq((Phone.contactName(Phone.PHONECONTACT_ELM)), "ELM SAN", "a name a mod set stays")
Phone.CONTACTS[Phone.PHONECONTACT_ELM].name = saved
local trainerName, trainerClass = Phone.contactName(10, { classes = {} })
eq(trainerName ~= "Prof.Elm" and trainerName ~= nil, true,
  "a trainer contact is untouched (" .. tostring(trainerName) .. "/" .. tostring(trainerClass) .. ")")

-- RespawnOneOffs' one-offs (cart/runtime/Beasts.lua).
local Beasts = dofile("cart/runtime/Beasts.lua")
local flags = {}
local events = { get = function(_, n) return flags[n] end, set = function(_, n, v) flags[n] = v or nil end }
flags[1477] = true                      -- Flannery beaten at the facility
flags[2200] = true; flags[1884] = true  -- Steven's gift taken; he stands at spot 2
flags[1738] = true                      -- Sudowoodo gone from Route 36 (beaten)
flags[1813] = true; flags[672] = true   -- Lugia fought, not caught
flags[1812] = true; flags[671] = true   -- Ho-Oh fought and caught
local back = Beasts.respawnOneOffs(events, function(name2) return name2 == "HO_OH" end)
eq(flags[1477], nil, "the facility's rematch resets")
eq(flags[1883], true, "Steven back at the Embedded Tower")
eq(flags[1884], nil, "and gone from the other spot")
eq(flags[1880], nil, "Cynthia's gift not taken: no change")
eq(flags[1738], nil, "Sudowoodo back on Route 36")
eq(flags[1813], nil, "Lugia back in its chamber")
eq(flags[672], nil, "and not fought")
eq(flags[1812], true, "a caught Ho-Oh stays gone")
eq(#back, #Beasts.ONE_OFFS.caught - 1, "every one-off but Ho-Oh is back")

print(("polished_cart_league_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
