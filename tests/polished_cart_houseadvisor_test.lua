-- The house advisor (cart/runtime/HouseAdvisor.lua,
-- docs/dev/house-advisor-plan.md, PR 1): her rows by progress, the state
-- line of each, the talk, and every line of hers within the text box.
--   luajit tests/polished_cart_houseadvisor_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house advisor")
local check, eq = S.check, S.eq

local House = require("cart.runtime.House")
local Services = require("cart.runtime.HouseServices")
local Advisor = require("cart.runtime.HouseAdvisor")

local function save(upgrades)
  return { [House.KEY] = { owned = true, plots = {}, upgrades = upgrades or {} } }
end
local function keys(rows)
  local out = {}
  for i, r in ipairs(rows) do out[i] = r.key end
  return table.concat(out, ",")
end
local function stateOf(rows, key)
  for _, r in ipairs(rows) do if r.key == key then return r.state end end
end

-- ---------------------------------------------------------------- the rows

-- Four badges (the house is sold at four): the upgrades of 0, 3 and 4.
local rows = Advisor.rows(save(), { badges = 4 })
eq(keys(rows), "record,dummy,daycare,tms,tutor,pen", "four badges: what is open, in the agent's order")
for _, r in ipairs(rows) do eq(r.state, "open", r.key .. ": open to buy") end
eq(rows[#rows].label, "GARDEN PEN", "the pen's three levels are one row")

-- Five: the garden and the gardener.  Six: the catalogue and BOUTIQUE.
-- Seven: CANDY.  The Hall of Fame: the trainer.
eq(keys(Advisor.rows(save(), { badges = 5 })), "record,dummy,daycare,garden,tms,tutor,gardener,pen", "five badges")
rows = Advisor.rows(save(), { badges = 6 })
eq(keys(rows), "record,dummy,daycare,garden,shop,tms,tutor,gardener,boutique,pen", "six badges")
eq(stateOf(rows, "boutique"), "needs", "BOUTIQUE before the catalogue: needs it")
rows = Advisor.rows(save(), { badges = 7 })
eq(stateOf(rows, "candy"), "needs", "CANDY before the catalogue: needs it")
rows = Advisor.rows(save({ shop = true }), { badges = 7 })
eq(stateOf(rows, "shop"), "bought", "the catalogue bought")
eq(stateOf(rows, "candy"), "open", "CANDY with the catalogue: open")
eq(stateOf(rows, "boutique"), "open", "BOUTIQUE with the catalogue: open")
check(not stateOf(rows, "trainer"), "no trainer before the Hall of Fame")
rows = Advisor.rows(save(), { badges = 16, hof = true })
eq(#rows, 12, "the Hall of Fame: every row (the pen as one)")
eq(stateOf(rows, "trainer"), "open", "the trainer after the Hall of Fame")

-- The pen: bought once its third level is.
eq(stateOf(Advisor.rows(save({ pen1 = true }), { badges = 4 }), "pen"), "open", "pen level 1 alone: more to buy")
eq(stateOf(Advisor.rows(save({ pen1 = true, pen2 = true }), { badges = 4 }), "pen"), "open", "two levels: more to buy")
eq(stateOf(Advisor.rows(save({ pen1 = true, pen2 = true, pen3 = true }), { badges = 4 }), "pen"), "bought",
  "all three levels: bought")

-- Every upgrade but the pen's levels has a row of its own, and every row
-- an explanation.
local named = {}
for _, key in ipairs(Services.ORDER) do
  if not key:match("^pen%d$") then named[#named + 1] = key end
end
named[#named + 1] = "pen"
for _, key in ipairs(named) do check(Advisor.ABOUT[key], key .. ": she explains it") end

-- The line after each state.
eq(Advisor.stateLine({ state = "bought" }), "You already have\nthis one!", "bought")
eq(Advisor.stateLine({ state = "open" }), "My colleague can\nset it up today!", "open")
eq(Advisor.stateLine({ state = "needs" }), "It needs the\nCATALOGUE first.", "needs the catalogue")

-- ---------------------------------------------------------------- the texts

eq(Advisor.lines("a / b / c // d / e"), "a\nb\vc\fd\ne", "the plan's slashes into the text box's codes")
eq(Advisor.TEXT.hello, "Hi! I'm the house\nadvisor. Ask me\vabout any upgrade!", "her hello")

local function glyphs(line)
  local _, n = line:gsub("[^\128-\191]", "")
  return n
end
local function within(name, text)
  for line in (text:gsub("[\n\v\f]", "\0") .. "\0"):gmatch("(%Z*)%z") do
    check(glyphs(line) <= 18, ("%s: %q fits 18 glyphs"):format(name, line))
  end
  check(not text:find("¥"), name .. ": no price")
end
for k, v in pairs(Advisor.TEXT) do within(k, v) end
for k, v in pairs(Advisor.ABOUT) do within("about " .. k, v) end
for _, label in ipairs({ Advisor.PEN_LABEL }) do check(#label <= 12, "the pen's label fits the menu") end

-- ---------------------------------------------------------------- the talk

local function vm()
  local v = { shown = {} }
  function v:showRaw(text) self.shown[#self.shown + 1] = text end
  return v
end

-- No house yet: the hello and the "buy it first", no menu.
local v = vm()
local menus = 0
local what = Advisor.talk(v, { save = {}, owned = function() return false end,
  progress = function() return { badges = 4 } end, menu = function() menus = menus + 1 return 0 end })
eq(what, "nohouse", "no house: she says so")
eq(menus, 0, "no house: no menu")
eq(v.shown[2], Advisor.TEXT.noHouse, "no house: her line")

-- Owned: two rows, then B.
v = vm()
local picks, prompts, seenLabels = { 2, 6, 0 }, {}, nil
local n = 0
local seen
what, seen = Advisor.talk(v, { save = save({ dummy = true }), owned = function() return true end,
  progress = function() return { badges = 4 } end,
  menu = function(text, labels)
    n = n + 1
    prompts[n], seenLabels = text, labels
    return picks[n]
  end })
eq(what, "bye", "owned: the talk ends with her goodbye")
eq(table.concat(seen, ","), "dummy,pen", "the two rows explained")
eq(prompts[1], Advisor.TEXT.menu, "the first question")
eq(prompts[2], Advisor.TEXT.more, "then: anything else")
eq(seenLabels[#seenLabels], "CANCEL", "CANCEL last")
eq(v.shown[1], Advisor.TEXT.hello, "her hello first")
eq(v.shown[2], Advisor.ABOUT.dummy, "the dummy explained")
eq(v.shown[3], Advisor.TEXT.bought, "the dummy is already bought")
eq(v.shown[4], Advisor.ABOUT.pen, "the pen explained")
eq(v.shown[5], Advisor.TEXT.open, "the pen is open to buy")
eq(v.shown[#v.shown], Advisor.TEXT.bye, "her goodbye last")

-- She is there when the agent is.
local Options = require("cart.runtime.Options")
local extrasOn = Options.extrasOn
Options.extrasOn = function() return false end
eq(Advisor.provider({ game = { save = save() } }, Advisor.PERSON.map), nil, "EXTRAS Off: no advisor")
Options.extrasOn = extrasOn
eq(Advisor.provider({ game = { save = save() } }, "GOLDENROD_DEPT_STORE_2F"), nil, "another map: no advisor")

S.finish()
