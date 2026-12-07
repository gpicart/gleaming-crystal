-- Amelia and Super Fly (docs/dev/super-fly-plan.md, PR 2): her class, her
-- object and the Lady's line, the scene (a loss tried again, a win teaches
-- Super Fly), the lines' widths.  The real run is
-- cart/tests/drivers/amelia.lua.
--   luajit tests/polished_cart_amelia_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart amelia")
local check, eq = S.check, S.eq

local Amelia = require("cart.runtime.Amelia")
local PG = require("cart.runtime.ui.Pokegear")
local Scaling = require("cart.runtime.battle.Scaling")
local Audit = dofile("tools/text_audit.lua")

eq(Amelia.KEY, PG.SUPER_FLY, "the Fly screen reads the mark she sets")

-- The class.
local trainers = { classes = { COOLTRAINERF = { id = "COOLTRAINERF", index = 70, name = "Cooltrainer",
  ai = { "x" }, pic = "pic/cooltrainerf", baseMoney = 60 } }, palettes = { COOLTRAINERF = { 1, 2 } } }
check(Amelia.prepare(trainers), "prepared")
local c = trainers.classes.AMELIA
eq(c and c.index, Amelia.INDEX, "her class index")
check(c and c.boss and Scaling.isBoss(c), "a boss")
eq(c and c.pic, "pic/cooltrainerf", "the Cooltrainer's picture")
eq(c and c.name, "Cooltrainer", "the Cooltrainer's class name")
eq(trainers.palettes.AMELIA, trainers.palettes.COOLTRAINERF, "and palette")
local party = c and c.trainers[1].party or {}
eq(#party, 6, "six Pokémon")
eq(party[6] and party[6].species, "PIDGEOT", "Pidgeot the ace")
eq(party[6] and party[6].level, 62, "at 62")
eq(c and c.trainers[1].name, "Amelia", "her name")

-- The map.
local maps = { [Amelia.MAP] = { objects = {
  { x = 2, y = 3, sprite = "SPRITE_POKEMANIAC", scriptKey = "cart:obj:R16:1" },
  { x = 5, y = 4, sprite = "SPRITE_LADY", scriptKey = "cart:obj:R16:2" } } } }
local scripts, text = {}, {}
local obj = Amelia.install(maps, scripts, text, { SPRITE_ACE_TRAINER_F = { index = 81 } })
local objects = maps[Amelia.MAP].objects
eq(obj, 3, "her object, last")
eq(objects[3].x .. "," .. objects[3].y, "6,3", "at (6, 3)")
eq(objects[3].spriteId, 81, "the cooltrainer's sprite")
eq(objects[2].scriptKey, Amelia.key("lady"), "the Lady's new line")
eq(objects[1].scriptKey, "cart:obj:R16:1", "the Pokémaniac untouched")
eq(Amelia.install(maps, scripts, text, {}), 3, "twice: once")
eq(#objects, 3, "no second Amelia")
check(scripts[Amelia.key("talk")] and scripts[Amelia.key("lady")], "the scripts")
check(text[Amelia.key("first")]:find("{DONE}", 1, true), "the lines")

-- The scene.
local function play(save, lost)
  local ops = {}
  local result = Amelia.scene(function(op, row)
    ops[#ops + 1] = op .. (row.text and (":" .. row.text:gsub("^cart:amelia:", "")) or "")
  end, { save = save, aborted = function() return false end, lost = function() return lost end })
  return result, table.concat(ops, " ")
end
local save = {}
local r, ops = play(save, true)
eq(r, "lost", "a loss")
check(ops:find("showtext:first", 1, true) and ops:find("loadvar", 1, true) and ops:find("reloadmap", 1, true),
  "her first line, a can-lose battle (" .. ops .. ")")
check(ops:find("special", 1, true), "the party healed")
check(not PG.hasSuperFly(save), "a loss teaches nothing")
r, ops = play(save, false)
eq(r, "won", "the second try won")
check(ops:find("showtext:again", 1, true) and ops:find("showtext:taught", 1, true), "her line again, then Super Fly")
check(PG.hasSuperFly(save), "Super Fly learned")
r, ops = play(save, false)
eq(r, "after", "afterwards")
check(not ops:find("startbattle", 1, true) and ops:find("showtext:after", 1, true), "only her last line")

-- Every line fits its box.
for what, line in pairs(Amelia.LINES) do
  local errs = Audit.checkBox(line)
  eq(#errs, 0, what .. " fits (" .. tostring(errs[1]) .. ")")
end

S.finish()
