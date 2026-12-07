-- The Type Chart look-up (cart/runtime/ui/TypeChart.lua,
-- docs/dev/last-screens-plan.md, PR 1), without LOVE: the lists by
-- multiplier, the board's walk, the draw list.  The real run is
-- cart/tests/drivers/typechart.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TypeChart = require("cart.runtime.ui.TypeChart")
local SmallFont = require("cart.runtime.ui.SmallFont")
local BagIcons = require("cart.runtime.ui.BagIcons")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- A piece of Polished's TypeMatchups (data/types/type_matchups.asm).
local function m(a, d, x) return { attacker = a, defender = d, multiplier = x } end
local chart = { matchups = {
  m("FIRE", "FIRE", 5), m("FIRE", "WATER", 5), m("FIRE", "GRASS", 20), m("FIRE", "ICE", 20),
  m("FIRE", "BUG", 20), m("FIRE", "ROCK", 5), m("FIRE", "DRAGON", 5), m("FIRE", "STEEL", 20),
  m("FIGHTING", "STEEL", 20), m("GROUND", "STEEL", 20), m("POISON", "STEEL", 0), m("NORMAL", "STEEL", 5),
  m("GHOST", "NORMAL", 0), m("NORMAL", "GHOST", 0), m("GHOST", "GHOST", 20), m("GHOST", "PSYCHIC_TYPE", 20),
  m("GHOST", "DARK", 5), m("FAIRY", "DRAGON", 20), m("FAIRY", "FIRE", 5), m("DRAGON", "FAIRY", 0),
} }
local function join(list) return table.concat(list, ",") end

local fire = TypeChart.rows(chart, "FIRE", true)
eq(join(fire.double), "BUG,STEEL,GRASS,ICE", "Fire's double, in Polished's order")
eq(join(fire.half), "ROCK,FIRE,WATER,DRAGON", "Fire's half")
eq(#fire.none, 0, "Fire hits everything")
local steel = TypeChart.rows(chart, "STEEL", false)
eq(join(steel.double), "FIGHTING,GROUND,FIRE", "what hits Steel for double")
eq(join(steel.half), "NORMAL", "and for half")
eq(join(steel.none), "POISON", "and not at all")
local ghost = TypeChart.rows(chart, "GHOST", true)
eq(join(ghost.double), "GHOST,PSYCHIC_TYPE", "Ghost's double")
eq(join(ghost.none), "NORMAL", "Ghost does not touch Normal")
eq(join(TypeChart.rows(chart, "GHOST", false).none), "NORMAL", "Normal does not touch Ghost")
eq(join(TypeChart.rows(chart, "FAIRY", false).none), "DRAGON", "Dragon does not touch Fairy")
eq(#TypeChart.rows(nil, "FIRE", true).double, 0, "no chart: empty lists")

-- The board: 6 by 3, wrapping.
eq(#TypeChart.ORDER, 18, "eighteen types")
eq(TypeChart.move(1, "left"), 6, "left wraps in the row")
eq(TypeChart.move(6, "right"), 1, "right wraps in the row")
eq(TypeChart.move(1, "up"), 13, "up wraps to the bottom row")
eq(TypeChart.move(13, "down"), 1, "down wraps to the top row")
eq(TypeChart.move(10, "left"), 9, "Fire, left: Steel")
for _, id in ipairs(TypeChart.ORDER) do
  check(#TypeChart.SHORT[id] == 3 and SmallFont.width(TypeChart.SHORT[id]) + 2 <= TypeChart.TAG_W,
    id .. ": a three-letter tag that fits")
end
eq(TypeChart.fullName("PSYCHIC_TYPE"), "Psychic", "the full name for the panel")
check(BagIcons.valid(BagIcons.lookup("TYPES").rows), "the bar's tile")

-- The bar fits: the tile and the two tabs end before the screen's edge.
do
  local right = 0
  for _, d in ipairs((TypeChart.list({ index = 1, attacking = true, chart = chart }))) do
    if d.y and d.y < TypeChart.BAR_H and d.w and d.w < TypeChart.W then right = math.max(right, d.x + d.w) end
  end
  check(right > 100 and right <= 157, "the bar's tile and tabs fit (" .. right .. ")")
end
eq(TypeChart.colour({ PSYCHIC = { 1, 2, 3 } }, "PSYCHIC_TYPE")[1], 1, "Psychic's colour under battle_ui's key")

-- The draw list.
local list, bottom = TypeChart.list({ index = 10, attacking = true, chart = chart })
local found = {}
for _, d in ipairs(list) do if d.small then found[d.small] = true end end
check(found.attacks and found.Fire and found.Attacking and found.Defending, "the panel's head and the tabs")
check(found["2×"] and found["1/2×"] and found["0×"] and found.None, "the three lines, None when empty")
check(found.SEL, "the hint when there is room")
check(bottom <= TypeChart.HINT_Y, "Fire's lists end above the hint")
local _, y = TypeChart.list({ index = 9, attacking = false, chart = chart })
check(y <= 144, "Steel defending fits")
-- Ten tags on one line wrap.
local many = { matchups = {} }
for i = 1, 10 do many.matchups[i] = m(TypeChart.ORDER[i], "STEEL", 5) end
local _, wrapped = TypeChart.list({ index = 9, attacking = false, chart = many })
eq(wrapped, TypeChart.LIST_Y + 4 * TypeChart.LINE_H, "ten tags take two lines")

print(("polished_cart_typechart_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
