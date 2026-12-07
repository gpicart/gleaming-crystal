-- The information unlocks (cart/runtime/InfoUnlocks.lua,
-- docs/dev/info-unlocks-plan.md): the seven key items' records, `has` by
-- item and by INFO All, the grant for a save already past a giver, the
-- gifts in the givers' scripts, and the screens that ask (the summary's
-- Stats tab, Hidden Power's type, the Wing Case's EVs, Goldenrod's two men).
--   luajit tests/polished_cart_info_unlocks_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart info unlocks")
local check, eq = S.check, S.eq

local InfoUnlocks = require("cart.runtime.InfoUnlocks")
local Options = require("cart.runtime.Options")
local Items = require("cart.runtime.Items")

-- ------------------------------------------------------------ the items
local polished = {
  SCOPE_LENS = { index = 1, name = "Scope Lens", price = 4000, pocket = "ITEM" },
  UPGRADE = { index = 2, name = "Up-Grade", price = 2000, pocket = "ITEM" },
  PORTRAITMAIL = { index = 3, name = "Portraitmail", price = 50, pocket = "MAIL" },
  MAGNET = { index = 4, name = "Magnet", price = 1000, pocket = "ITEM" },
  NEVERMELTICE = { index = 5, name = "NeverMeltIce", price = 1000, pocket = "ITEM" },
  DUBIOUS_DISC = { index = 6, name = "Dubious Disc", price = 2000, pocket = "ITEM" },
  ELECTIRIZER = { index = 7, name = "Electirizer", price = 2000, pocket = "ITEM" },
  ZOOM_LENS = { index = 8, name = "Zoom Lens", price = 1000, pocket = "ITEM" },
  keyItems = { BICYCLE = { index = 1, name = "Bicycle" } },
}
local records = {}
for _, e in ipairs(Items.records(polished, {}, function() return nil end)) do records[e.id] = e.record end
eq(#InfoUnlocks.ITEMS, 8, "eight items (the TM Radar, the eighth)")
for _, row in ipairs(InfoUnlocks.ITEMS) do
  local r = records[row.id]
  check(r ~= nil, row.id .. " is registered")
  if r then
    eq(r.pocket, "KEY_ITEM", row.id .. " in Key Items")
    eq(r.canToss, false, row.id .. " cannot be tossed")
    eq(r.fieldMenu, "ITEMMENU_NOUSE", row.id .. " has no use from the bag")
    check(#r.name <= 12, row.id .. "'s name fits")
    for line in r.description:gmatch("[^\n]+") do
      check(#line:gsub("[\128-\191]", "") <= 18, row.id .. " description line fits: " .. line)
    end
  end
  -- The giver's two lines fit the box.
  for _, text in ipairs({ row.intro, row.after }) do
    for line in text:gsub("{PLAYER}", "PLAYERXX"):gsub("{%u+}", ""):gmatch("[^\n\11\12]+") do
      check(#line:gsub("[\128-\191]", "") <= 18, row.id .. " line fits: " .. line)
    end
  end
end

-- ------------------------------------------------------------ the rule
local save = { inventory = {} }
eq(InfoUnlocks.has(save, "STAT_SCOPE"), false, "nothing without the item")
save.inventory.STAT_SCOPE = 1
eq(InfoUnlocks.has(save, "STAT_SCOPE"), true, "the item in the bag")
eq(InfoUnlocks.has(save, "TYPE_PRISM"), false, "one item opens its own information only")
eq(Options.get(save, "info"), "story", "INFO is Story by default")
Options.set(save, "info", "all")
eq(InfoUnlocks.has(save, "TYPE_PRISM"), true, "INFO All opens everything")
eq(InfoUnlocks.owned(save, "TYPE_PRISM"), false, "INFO All gives no item")
eq(InfoUnlocks.has(nil, "STAT_SCOPE"), false, "no save")
eq(Options.BY_KEY.info.group, "comfort", "INFO is on the Comfort page")
check(Options.BY_KEY.info.desc ~= nil, "INFO has a description")

-- ------------------------------------------------------------ the grant
local events = { [10] = true, [11] = true, [15] = true }
local function isSet(n) return events[n] == true end
local added = {}
local function add(s, id)
  added[#added + 1] = id
  s.inventory[id] = 1
  return true
end
local late = { inventory = { EVO_CHIP = 1 } }
local given = InfoUnlocks.grant(late, isSet, add)
eq(#given, 2, "the givers passed and missing: Whitney's and Clair's")
eq(given[1], "STAT_SCOPE", "Whitney's first")
eq(given[2], "MOVE_CHIP", "then Clair's")
eq(#InfoUnlocks.grant(late, isSet, add), 0, "once")
eq(#InfoUnlocks.grant({ inventory = {} }, function() return false end, add), 0, "nothing before any giver")

-- ------------------------------------------------------------ the gifts
local link = {
  machine = function(n) return n, ({ [44] = "TM_ATTRACT", [58] = "TM_DRAGON_PULSE" })[n] end,
  keyItem = function(n) return n, ({ [7] = "S_S_TICKET" })[n] end,
}
local scripts = {
  -- Whitney: the TM, its event, the text that ends the talk.
  ["whitney"] = {
    { op = "writetext", text = "a" }, { op = "promptbutton" },
    { op = "verbosegivetmhm", args = { 44 } }, { op = "setevent", event = 10 },
    { op = "jumpthisopenedtext", text = "attract" },
  },
  -- Clair: the TM, its event, two texts and a closetext.
  ["clair"] = {
    { op = "opentext" }, { op = "verbosegivetmhm", args = { 58 } }, { op = "setevent", event = 15 },
    { op = "writetext", text = "pulse" }, { op = "promptbutton" }, { op = "writetext", text = "league" },
    { op = "waitbutton" }, { op = "closetext" }, { op = "applymovement" }, { op = "end" },
  },
  ["elm"] = {
    { op = "writetext", text = "t1" }, { op = "promptbutton" },
    { op = "verbosegivekeyitem", args = { 7 } }, { op = "writetext", text = "t2" }, { op = "waitbutton" },
    { op = "closetext" }, { op = "showemote" },
  },
}
local text = {}
local placed = InfoUnlocks.patchScripts(scripts, text, link)
eq(placed.STAT_SCOPE, true, "Whitney's gift placed")
eq(placed.MOVE_CHIP, true, "Clair's gift placed")
eq(placed.NAV_BOOSTER, true, "Elm's gift placed")
eq(placed.EVO_CHIP, nil, "Morty's script is not in this set")
local w = scripts.whitney
eq(w[5].op, "writetext", "Whitney's TM text first")
eq(w[5].text, "attract", "her own line")
eq(w[7].text, "cart:info_unlock_intro_STAT_SCOPE", "then her gift line")
eq(w[9].op, InfoUnlocks.GIVE_OP, "the item")
eq(w[9].unlock, "STAT_SCOPE", "the Stat Scope")
eq(w[10].text, "cart:info_unlock_after_STAT_SCOPE", "what it does")
eq(w[#w].op, "end", "the talk still ends")
local c = scripts.clair
local give
for i, row in ipairs(c) do if row.op == InfoUnlocks.GIVE_OP then give = i end end
check(give ~= nil and c[give + 3].op == "closetext", "Clair's gift before her closetext")
eq(c[#c].op, "end", "her scene goes on after it")
local e = scripts.elm
eq(e[4].text, "t2", "Elm's ticket line stays")
local eg
for i, row in ipairs(e) do if row.op == InfoUnlocks.GIVE_OP then eg = i end end
check(eg ~= nil and eg > 4, "Elm's gift after the ticket")
check(text["cart:info_unlock_intro_STAT_SCOPE"] ~= nil, "the lines are written")
local before = #w
InfoUnlocks.patchScripts(scripts, text, link)
eq(#scripts.whitney, before, "patched once")

-- ------------------------------------------------------------ the screens
local Summary = require("cart.runtime.ui.Summary")
local Stats = require("cart.runtime.battle.Stats")
local dvs = Stats.fromBytes(0xff, 0xff, 0xff)
local mon = { dvs = dvs }
eq(Summary.hiddenPowerType("HIDDEN_POWER", nil, mon, Stats, false), "UNKNOWN_T",
  "Hidden Power is ??? without the prism")
eq(Summary.hiddenPowerType("HIDDEN_POWER", nil, mon, Stats, true), Stats.hiddenPowerType(dvs),
  "the mon's own type with it")
eq(Summary.hiddenPowerType("TACKLE", { effect = "EFFECT_NORMAL_HIT" }, mon, Stats, true), nil,
  "other moves keep theirs")
eq(require("cart.runtime.ui.MonCard").typeName("UNKNOWN_T"), "???", "UNKNOWN_T reads ???")

local SummaryView = require("cart.runtime.ui.SummaryView")
local function texts(view)
  local out = {}
  SummaryView.stats(out, view)
  local seen = {}
  for _, d in ipairs(out) do if d.small then seen[d.small] = true end end
  return seen
end
local base = { stats = { attack = 50 }, ivs = { attack = 31 }, evs = { attack = 252 }, evTotal = 252,
  evMode = "modern", hp = 10, maxHp = 10 }
local shown = texts(base)
check(shown.IV and shown.EV, "with the Stat Scope: the IV and EV columns")
base.statsHidden = true
local hidden = texts(base)
check(not hidden.IV and not hidden.EV, "without it: no IV or EV column")
check(not hidden["252"], "no EV number")
for k in pairs(hidden) do check(not k:find("EV total"), "no EV total") end

local EVPanel = require("cart.runtime.ui.EVPanel")
local out = EVPanel.layout({}, { evs = { attack = 100 }, total = 100, limit = 510, hidden = true })
for _, d in ipairs(out) do check(d.small ~= "100" and d.small ~= "100/510", "the Wing Case hides the EVs") end

local People = require("cart.runtime.GoldenrodPeople")
for _, key in ipairs({ "hyperScope", "effScope" }) do
  for line in People.TEXT[key]:gmatch("[^\n\v\f]+") do
    check(#line <= 18, key .. " fits: " .. line)
  end
end

-- ------------------------------------------------------------ the Pokedex (PR 2)
local Pokedex = require("cart.runtime.ui.Pokedex")
local EntryView = require("cart.runtime.ui.pokedex.EntryView")
local DexEvolution = require("cart.runtime.ui.DexEvolution")
local SmallFont = require("cart.runtime.ui.SmallFont")
local dexSave = { inventory = {}, party = { { level = 12 }, { level = 31 }, { level = 50, isEgg = true } } }
Options.state.save = dexSave
eq(Pokedex.partyLevel(dexSave), 31, "the party's highest level, eggs left out")
eq(Pokedex.needsCatch("moves"), true, "no Move Chip: Moves only for a caught species")
eq(Pokedex.needsCatch("bio"), false, "Bio for every seen species")
dexSave.inventory.MOVE_CHIP = 1
eq(Pokedex.needsCatch("moves"), false, "with the Move Chip: Moves for every seen species")
eq(Pokedex.needsCatch("stats"), true, "Stats still needs a catch")
dexSave.inventory.MOVE_CHIP = nil
Options.state.save = nil
local footer = EntryView.LABELS and EntryView.LABELS.moveChip
local foot = {}
EntryView.moves(foot, { moves = { { level = 1, name = "Tackle", type = "NORMAL" } }, moveCount = 1, moveFirst = 1,
  moveCap = 100, movesHidden = 4, moreMoves = true }, {})
local said
for _, d in ipairs(foot) do if d.small and d.small:find("Move Chip") then said = d.small end end
check(said ~= nil, "the footer names the Move Chip")
check(said and SmallFont.width(said) <= 124, "and leaves room for A More: " .. tostring(said))
check(footer == nil or footer:find("%%d"), "the footer's label")

local rows = { { method = "EVOLVE_LEVEL", level = 16, species = "CHARMELEON" } }
check(DexEvolution.conditionOf(rows, { hidden = true }) == "???", "no Evo Chip: the condition is ???")
check(DexEvolution.conditionOf(rows, {}) ~= "???", "with it: the condition")

S.finish()
