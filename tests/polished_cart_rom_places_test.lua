-- The ROM's places by label: cart/runtime/RomPlaces.lua and the tools that
-- write it (tools/rom_labels.lua, tools/rom_places.lua).  With
-- POKEPORT_POLISHED_CACHE set, every place is looked up in the cache and
-- every change the cart makes by place has to find what it changes: the run
-- that says what a new version of Polished broke.
--   luajit tests/polished_cart_rom_places_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart rom places")
local check, eq = S.check, S.eq

local RomLabels = require("tools.rom_labels")
local Tool = require("tools.rom_places")
local RomPlaces = require("cart.runtime.RomPlaces")

-- ------------------------------------------------------------ the labels
local SYM = {
  "; a comment", "00:c100 wRam", "1b:4000 Talk", "1b:4020 Talk.After", "1b:4028 Talk.thisasm_u17",
  "1b:4040 Other", "1c:4000 Elsewhere",
}
local function lines(list)
  local i = 0
  return function()
    i = i + 1
    return list[i]
  end
end
local labels = RomLabels.parse(lines(SYM), {
  ["1b:4010"] = "one", ["1b:4018"] = "two", ["1b:4030"] = "three", ["1b:4040"] = "four",
  ["1c:3fff"] = "before any label", SomeText = "not a place",
})
eq(labels.keyOf.Talk, "1b:4000", "a label's key")
eq(labels.keyOf["Talk#1"], "1b:4010", "the first text without a label")
eq(labels.keyOf["Talk#2"], "1b:4018", "the second")
eq(labels.keyOf["Talk.After#1"], "1b:4030", "a name the assembler made up does not count")
eq(labels.labelOf["1b:4040"], "Other", "a text with a label goes by it")
eq(labels.labelOf["1b:4028"], nil, "and the made-up name names nothing")
eq(labels.labelOf["1c:3fff"], nil, "no label before it, no name")

-- ------------------------------------------------------------ the tool
local source = 'x = {\n  ["Talk#2"] = "", -- a note\n  ["Gone"] = "11:4000",\n}\nf = {\n  ENGINE_B = 0, -- B\n}\n'
local values = { keys = Tool.keys(labels, { ["1b:4018"] = "two" }, {}), flags = Tool.flags({ "ENGINE_A", "ENGINE_B" }) }
local new, missing = Tool.rewrite(source, values)
check(new:find('["Talk#2"] = "1b:4018", -- a note', 1, true) ~= nil, "the key is written, the comment stays")
check(new:find("ENGINE_B = 1, -- B", 1, true) ~= nil, "the flag's number, from 0")
eq(table.concat(missing, ","), "Gone", "a label the version does not have is reported")
eq(values.keys.Talk, nil, "a label the cache has nothing at is no place")

-- ------------------------------------------------------------ the table
eq(pcall(function() return RomPlaces.keys.NoSuchText end), false, "a label that is not in the table stops the load")
eq(pcall(function() return RomPlaces.flags.ENGINE_NOTHING end), false, "and so does a flag")
for label, key in pairs(RomPlaces.keys) do
  check(key:match("^%x%x:%x%x%x%x$") ~= nil, label .. " has its key")
end

local file = assert(io.open("tools/rom_manifest_polishedcrystal_3_3_0.json"))
local constants = require("src.link.Json").decode(file:read("*a")).constants
file:close()
local order = Tool.flags(constants.engineFlagOrder)
for flag, id in pairs(RomPlaces.flags) do eq(id, order[flag], flag) end

-- ------------------------------------------------------------ the cache
-- What each module changes by place, on the ROM's own data.
local function checkChanges(text, scripts, maps, items)
  local function runtime(name) return require("cart.runtime." .. name) end
  local free = runtime("FreeTutors")
  local count = 0
  for _ in pairs(free.TEXTS) do count = count + 1 end
  eq(free.patchTexts(text), count, "every tutor's line named a leaf")
  eq(runtime("NpcHints").patchTexts(text), #runtime("NpcHints").ROWS, "every hint's line opens as expected")
  eq(runtime("NoCableClub").patchTexts(text), #runtime("NoCableClub").TEXTS, "the lines about the upstairs rooms")
  eq(runtime("KurtGsBall").patchTexts(text), #runtime("KurtGsBall").TEXTS, "Kurt's two lines")
  eq(select(2, runtime("OaksAides").apply(scripts, text, items)), 1, "the aide's explanation")
  eq(runtime("TreeMallet").patchScripts(scripts, text), true, "the Ilex Forest tutor's offer")
  eq(runtime("UnownDoor").patchScript(scripts), true, "the Ruins of Alph's scientist")
  eq(select(2, runtime("WideScenes").apply(maps, scripts))[1], nil, "Lyra's walk into New Bark")
  eq(runtime("ObjectEventLines").install(maps, scripts, text), 3,
    "ObjectEvent's script, the Pikablu's owner and the picnicker")
end

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local cached = root and io.open(root .. "/data/generated/text.lua")
if cached then
  cached:close()
  local function data(name) return dofile(root .. "/data/generated/" .. name .. ".lua") end
  local text, scripts = data("text"), data("scripts")
  for label, key in pairs(RomPlaces.keys) do
    check(text[key] or scripts[key] or scripts.movements[key], label .. " is in the cache")
  end
  checkChanges(text, scripts, data("maps"), data("items"))
else
  print("no POKEPORT_POLISHED_CACHE: the places not looked up in the ROM")
end

S.finish()
