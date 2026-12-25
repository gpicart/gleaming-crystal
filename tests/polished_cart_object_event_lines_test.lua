-- The people Polished left on ObjectEvent (cart/runtime/ObjectEventLines.lua).
--   luajit tests/polished_cart_object_event_lines_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys

local S = require("tests.harness").suite("polished cart object event lines")
local check, eq = S.check, S.eq

local Lines = require("cart.runtime.ObjectEventLines")
local Rivals = require("cart.runtime.Rivals")

local function world()
  return {
    NOISY_FOREST = {
      objects = {
        { index = 1, x = 19, y = 36, sprite = "SPRITE_AROMA_LADY", scriptKey = PLACE["ObjectEvent"], eventFlag = 385 },
        { index = 2, x = 24, y = 31, sprite = "SPRITE_MON_ICON", scriptKey = "2b:6471" },
      },
    },
    BATTLE_TOWER_OUTSIDE = {
      objects = {
        { index = 1, x = 15, y = 7, sprite = "SPRITE_ANABEL", scriptKey = "x" },
        { index = 5, x = 12, y = 24, sprite = "SPRITE_PICNICKER", scriptKey = PLACE["ObjectEvent"] },
      },
    },
    ROUTE_30 = {
      objects = { { index = 3, x = 5, y = 25, sprite = "SPRITE_RATTATA_BACK", scriptKey = PLACE["ObjectEvent"] } },
    },
  }
end

local maps = world()
local scripts = {
  [PLACE["ObjectEvent"]] = { { op = "faceplayer" }, { op = "farjumptext", text = "7d:7bc7" } },
}
local text = { ["7d:7bc7"] = "Object event{DONE}" }
eq(Lines.install(maps, scripts, text), 3, "three changes")

-- The shared script: no debug line left.
local base = scripts[PLACE["ObjectEvent"]]
eq(base[1].op, "faceplayer", "ObjectEvent turns to the player")
eq(base[2].op, "end", "and ends")
for _, row in ipairs(base) do check(row.op ~= "farjumptext", "no 'Object event' line") end
eq(maps.ROUTE_30.objects[1].scriptKey, PLACE["ObjectEvent"], "a scene's actor keeps the ROM's pointer")

-- The Pikablu's owner in Noisy Forest: no lines of his own, hidden behind the cart's flag
-- until the Pikablu's script makes her appear.
local owner = maps.NOISY_FOREST.objects[1]
eq(owner.scriptKey, PLACE["ObjectEvent"], "she keeps the quiet ObjectEvent script")
eq(owner.eventFlag, Lines.HIDE_EVENT, "she hides behind the cart's flag")
check(Lines.HIDE_EVENT >= 4000 and Lines.HIDE_EVENT <= 4159, "a flag of the cart's that the save keeps")
eq(maps.NOISY_FOREST.objects[2].scriptKey, "2b:6471", "the Pikablu's script stays")
check(scripts["cart:objectevent:pikabluboy"] == nil, "no story script for her")

-- Arriving in the forest hides her; another map leaves the flag alone.
local flags = {}
local events = { set = function(_, k, v) flags[k] = v end }
eq(Lines.arrive({ events = events }, "NOISY_FOREST"), true, "arrival in the forest")
eq(flags[Lines.HIDE_EVENT], true, "the flag is set")
flags = {}
eq(Lines.arrive({ events = events }, "ROCKY_BEACH"), false, "another map")
eq(flags[Lines.HIDE_EVENT], nil, "flag untouched")

-- The picnicker.
local girl = maps.BATTLE_TOWER_OUTSIDE.objects[2]
eq(girl.scriptKey, Lines.PICNICKER.key, "the picnicker has her own script")
eq(scripts[Lines.PICNICKER.key][1].op, "jumptextfaceplayer", "one line, facing the player")
eq(maps.BATTLE_TOWER_OUTSIDE.objects[1].scriptKey, "x", "Anabel untouched")

-- Each line fits the text box.
for _, who in ipairs({ Lines.PICNICKER }) do
  local errs = Rivals.lineErrors(who.text)
  eq(#errs, 0, who.key .. " fits 18 glyphs a line" .. (errs[1] and (": " .. tostring(errs[1])) or ""))
  check(text[who.key]:sub(-6) == "{DONE}", who.key .. " ends with {DONE} in the table")
end

-- Once.
eq(Lines.install(maps, scripts, text), 0, "a second call changes nothing")
eq(scripts[PLACE["ObjectEvent"]][1].op, "faceplayer", "still the quiet script")

-- A ROM whose owner moved is left alone.
local moved = world()
moved.NOISY_FOREST.objects[1].x = 18
local sc = { [PLACE["ObjectEvent"]] = { { op = "faceplayer" } } }
eq(Lines.install(moved, sc, {}), 2, "the owner not found: the other two")
eq(moved.NOISY_FOREST.objects[1].eventFlag, 385, "and she keeps the ROM's flag")
eq(Lines.install(nil, nil, nil), 0, "no tables")

S.finish()
