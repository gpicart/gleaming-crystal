-- Phase 29, PR 6: the economy's table (tools/economy.lua) against the modules.
--   luajit tests/polished_cart_economy_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart economy")
local check, eq = S.check, S.eq

local Economy = dofile("tools/economy.lua")
local function row(rows, key)
  for _, r in ipairs(rows) do if r.key == key then return r end end
end

local bp = Economy.bpSources()
eq(row(bp, "missions").amount, require("cart.runtime.Missions").COUNT * require("cart.runtime.Missions").BP, "missions")
eq(row(bp, "wanderer").amount, require("cart.runtime.Wanderer").BP, "the wanderer")
eq(row(bp, "visitors").amount, require("cart.runtime.HouseVisitors").BP, "the visitors")
eq(row(bp, "heist").amount, require("cart.runtime.Heist").BP, "the heist")
eq(row(bp, "cup").amount, require("cart.runtime.Cup").BP_CUP, "the cup")
eq(row(bp, "challenger").amount, require("cart.runtime.Challenger").BP, "the challenger")
eq(row(bp, "finale").amount, require("cart.runtime.RivalsFinale").BP_WEEK, "the summit")
eq(row(bp, "prizes").amount, 330,
  "COMPLETION's prizes: the total's 50, Decor 10 + 20 + 30 + 50, Facility 20 + 50, Pokedex 100")

local sinks, all = Economy.moneySinks()
local House, Services = require("cart.runtime.House"), require("cart.runtime.HouseServices")
local want = House.PRICE
for _, key in ipairs(Services.ORDER) do want = want + Services.UPGRADES[key].price end
eq(all, want, "the house with every upgrade")
local labels = 0
for _, r in ipairs(sinks) do if r.what:find("^Upgrade: ") then labels = labels + 1 end end
eq(labels, #Services.ORDER, "one row an upgrade")

-- The day's sums grow along the story.
local last = -1
for _, point in ipairs(Economy.POINTS) do
  local day, week = Economy.perDay(bp, point.open)
  check(day > last and week >= day * 7, point.name .. ": " .. day .. " a day")
  last = day
end
local md = Economy.markdown()
check(md:find("### BP sources", 1, true) and md:find("### Money sinks", 1, true), "the Markdown")

-- Phase 30: CASUAL's column.
eq(Economy.casual({ what = "The house", amount = 60000 }), 0, "CASUAL: the house given")
eq(Economy.casual({ what = "Upgrade: DUMMY", amount = 20000 }), 10000, "CASUAL: half")
eq(Economy.casual({ what = "Day Care fees", amount = 500, from = "ROM" }), 500, "CASUAL: the ROM's untouched")
check(md:find("CASUAL ¥", 1, true), "the CASUAL column")

S.finish()
