-- The cart's hints in Polished's NPC lines (cart/runtime/NpcHints.lua).
--   luajit tests/polished_cart_npc_hints_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local YELLOW = PLACE["YellowForestYellowGoodbyeText"]

local S = require("tests.harness").suite("polished cart npc hints")
local check, eq = S.check, S.eq

local NpcHints = require("cart.runtime.NpcHints")

-- Every row's line fits the box: 18 characters a line, and ends the text.
for _, row in ipairs(NpcHints.ROWS) do
  local body = row.text:gsub("{DONE}$", "")
  check(row.text:sub(-6) == "{DONE}", row.key .. " ends with {DONE}")
  for line in (body .. "\n"):gmatch("([^\n\11\12]*)[\n\11\12]") do
    local len = #line:gsub("\195\169", "e"):gsub("\226\128\166", ".")
    check(len <= 18, row.key .. ": '" .. line .. "' fits 18 (" .. len .. ")")
  end
end

-- Route 48's nurse names the surfing Pikachu.
local text = {
  [PLACE["Route48NurseText2"]] = "I like to relax\nhere by the forest{DONE}",
  ["4d:7c43"] = "I saw your battle{DONE}",
}
eq(NpcHints.patchTexts(text), 1, "one line changed")
check(text[PLACE["Route48NurseText2"]]:find("Surfs", 1, true) ~= nil, "the nurse's line names the surfer")
eq(text["4d:7c43"], "I saw your battle{DONE}", "her first line stays")

-- The Game Corner's man by the slots hints at the Galarian birds' trainers.
do
  local t = { [PLACE["CeladonGymGuyText"]] = "Hey! Champ in\nmaking!{DONE}" }
  eq(NpcHints.patchTexts(t), 1, "the Game Corner line changed")
  check(t[PLACE["CeladonGymGuyText"]]:find("behind that poster", 1, true) ~= nil, "he names the poster")
  check(t[PLACE["CeladonGymGuyText"]]:find("At night", 1, true) ~= nil, "and the time")
end

-- Chuck's Storm Badge line says how Fly is used.
local chuck = { [PLACE["ChuckExplainBadgeText"]] = "The Storm Badge\nlets your Pokémon{DONE}" }
eq(NpcHints.patchTexts(chuck), 1, "Chuck's badge line changed")
check(chuck[PLACE["ChuckExplainBadgeText"]]:find("Pokégear's map", 1, true) ~= nil, "it names the Pokegear's map")
check(chuck[PLACE["ChuckExplainBadgeText"]]:find("Here, take this", 1, true) ~= nil, "and still hands over the TM")

-- Yellow names her Dojo rematch.
local yellow = { [YELLOW] = "Yellow: Give that\nLight Ball to a{DONE}" }
eq(NpcHints.patchTexts(yellow), 1, "Yellow's line changed")
check(yellow[YELLOW]:find("Fighting Dojo", 1, true) ~= nil, "Yellow names the Dojo")
check(yellow[YELLOW]:find("Light Ball", 1, true) ~= nil, "and still explains the Light Ball")

-- Mr. Fuji sends the Silph Scope 2 to Violet Outskirts' ghost.
local fuji = { [PLACE["MrFujiUseThisText"]] = "You may use that\nto help ease the{DONE}" }
eq(NpcHints.patchTexts(fuji), 1, "Mr. Fuji's line changed")
check(fuji[PLACE["MrFujiUseThisText"]]:find("north of\11Violet City", 1, true) ~= nil, "it names the place")
check(fuji[PLACE["MrFujiUseThisText"]]:find("not at rest", 1, true) ~= nil, "and what the scope is for")

-- A ROM that moved its text keeps its own words.
local moved = { [PLACE["Route48NurseText2"]] = "Something else.{DONE}" }
eq(NpcHints.patchTexts(moved), 0, "a moved line is left alone")
eq(moved[PLACE["Route48NurseText2"]], "Something else.{DONE}", "and keeps its words")
eq(NpcHints.patchTexts(nil), 0, "no text, nothing to do")

-- apply reads the cache's text.
local mod = { game = { data = { gen2Text = { [PLACE["Route48NurseText2"]] = "I like to relax{DONE}" } } } }
NpcHints.apply(mod, nil)
check(mod.game.data.gen2Text[PLACE["Route48NurseText2"]]:find("pond", 1, true) ~= nil, "apply patches gen2Text")

S.finish()
