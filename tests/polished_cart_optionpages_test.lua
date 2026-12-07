-- Phase 27, PR 5: the GLEAMING options in pages (cart/runtime/Options.lua,
-- cart/runtime/ui/OptionPages.lua): every page row on exactly one page,
-- every row of the cart's with a description that fits the OPTIONS footer
-- (docs/dev/options-plan.md), the Gleaming section's rows, MODES's
-- locked rows, no key, value or default changed.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local groups = {}
for _, g in ipairs(Options.GROUPS) do groups[g.id] = g end
eq(#Options.GROUPS, 4, "four pages")

local OptionsView = require("cart.runtime.ui.OptionsView")
-- Each description fits the footer's two lines of the small font, the
-- second beside the row's "Default: X" (the longest default is used).
local function fits(desc, label, default)
  check(type(desc) == "string" and #desc > 0, label .. ": a description")
  check(not tostring(desc):find("[\n\f\v]"), label .. ": one string, wrapped by the footer")
  local f = OptionsView.footer(desc, default)
  check(f.fits, ("%s: %q fits two lines (%s)"):format(label, tostring(desc), table.concat(f.lines, " | ")))
  local SmallFont = require("cart.runtime.ui.SmallFont")
  for c in SmallFont.chars(desc) do
    check(c == " " or SmallFont.GLYPHS[c] ~= nil, ("%s: %q is in the small font"):format(label, c))
  end
end
-- Every row the GLEAMING screens show: on one page, with a description.
for _, row in ipairs(Options.ROWS) do
  if row.page or row.group then
    check(row.group and groups[row.group], row.key .. " on a page")
    fits(row.desc, row.key, Options.capsValue(row.key, row.default))
  end
end
for _, g in ipairs(Options.GROUPS) do fits(g.desc, g.id) end
fits(Options.GUIDE_DESC, "GUIDE")

-- The pages' rows partition the page rows (MODES adds the run's).
local save = { gleamingOptions = { challenge = "monotype" } }
local game = { save = save }
local seen, count = {}, 0
local byGroup = {}
for _, g in ipairs(Options.GROUPS) do
  local keys = {}
  for _, r in ipairs(Options.groupRows(game, g.id)) do
    local key = r.id:gsub("^gleaming%.", "")
    check(not seen[key], key .. " on one page only")
    seen[key] = true
    count = count + 1
    keys[#keys + 1] = key
    check(r.desc ~= nil, key .. ": the row carries its description")
  end
  byGroup[g.id] = table.concat(keys, ",")
end
for _, row in ipairs(Options.rowsFor("page", save)) do check(seen[row.key], row.key .. " shown on a page") end
eq(byGroup.exp, "expShare,expRate", "EXP")
eq(byGroup.modes, "casual,rematch,dayLength,nuzlocke,randomizer,starter,challenge,challengeType",
  "MODES with Monotype (CASUAL first, phase 30; REMATCH; DAY LENGTH, the game clock)")
eq(byGroup.rules, "difficulty,levelScaling,wildScaling,scaleFrom,effectiveness,retryBosses,levelCap,catchRate,movesets",
  "RULES (MOVESETS last, gpicart 2026-11-17)")
check(not byGroup.rules:find("shinyOdds"), "SHINY ODDS is a comfort")
check(byGroup.comfort:find("^shinyOdds,extras"), "COMFORT starts with SHINY ODDS and EXTRAS")
check(byGroup.comfort:find("rideMusic,freeHms", 1, true), "FREE HMS is a comfort, after RIDE MUSIC")
eq(Options.get({}, "freeHms"), false, "FREE HMS is off by default")

-- MODES's start-only rows do not move; a page row does.
for _, r in ipairs(Options.groupRows(game, "modes")) do
  if r.id == "gleaming.nuzlocke" then
    r.step(game, 1)
    eq(Options.get(save, "nuzlocke"), false, "NUZLOCKE does not move on MODES")
  end
end
for _, r in ipairs(Options.groupRows(game, "exp")) do
  if r.id == "gleaming.expRate" then
    r.step(game, 1)
    eq(Options.get(save, "expRate"), 75, "EXP RATE steps on EXP")
  end
end

-- The Gleaming section of OPTIONS: the GUIDE, then the four.
local labels = {}
for _, r in ipairs(Options.menuRows(game)) do
  labels[#labels + 1] = r.label
  check(type(r.activate) == "function", r.label .. " opens something")
end
eq(table.concat(labels, ","), "Guide,Rules,Exp.,Modes,Comfort", "the menu")

-- The page rows themselves are as before (no key, value or default moved).
eq(#Options.pageRows({ save = { gleamingOptions = {} } }), 29,
  "twenty-nine page rows (DAY LENGTH; INFO; PIC LOOP; MOVESETS; CASUAL, phase 30; FREE HMS; DEX UNITS; " ..
  "START MENU; REMATCH; " ..
  "CHEAP IMPROVEMENTS)")
check(Options.GROUP_OF.cheapImprovements == "comfort" and Options.default("cheapImprovements") == false,
  "CHEAP IMPROVEMENTS: a comfort, Off by default")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
