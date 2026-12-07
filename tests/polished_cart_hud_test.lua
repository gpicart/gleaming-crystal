-- Polished's battle HUD layouts (cart/runtime/ui/Hud.lua, phase 5, PR 2).
--
-- Without LOVE: the tile ids and coordinates each layout puts down, against
-- DrawEnemyHUD, DrawPlayerHUD, PrintPlayerHUD, PlaceExpBar, the party icon
-- borders and MoveInfoBox; and the colour lookups on a synthetic battle_ui.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Hud = require("cart.runtime.ui.Hud")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function at(layout, x, y, kind)
  for _, d in ipairs(layout) do
    if d.x == x and d.y == y and (kind == nil or d[kind] ~= nil) then return d end
  end
  return nil
end

-- The level.
eq(Hud.levelText(5, 5), "<LV>5", "a one-digit level")
eq(Hud.levelText(100, 15), "100", "a three-digit level eats the <LV>")

-- HP bar: badge, six cells, end cap.
local bar = Hud.hpBar({}, 1, 2, 48)
eq(#bar, 9, "nine tiles in the HP bar")
eq(bar[1].tile, Hud.HP1, "HP1 first")
eq(bar[2].tile, Hud.HP2, "HP2 second")
for i = 3, 8 do eq(bar[i].tile, Hud.FULLHP, "full cell " .. i) end
eq(bar[9].tile, Hud.HPEND, "the end cap")
eq(bar[9].x, 9, "the end cap at column 9")
bar = Hud.hpBar({}, 1, 2, 13)
eq(bar[3].tile, Hud.FULLHP, "13 px: first cell full")
eq(bar[4].tile, Hud.NOHP + 5, "13 px: second cell five")
eq(bar[5].tile, Hud.NOHP, "13 px: third cell empty")
eq(Hud.hpBar({}, 1, 2, -3)[3].tile, Hud.NOHP, "a negative fill is empty")

-- Exp bar: 7 cells at 12..18 left to right, badge at 10-11, cap at 19.
local exp = Hud.expBar({}, 20)
eq(exp[1].x, 12, "the first exp cell at 12")
eq(exp[1].tile, Hud.FULLXP, "20 px: first full")
eq(exp[2].tile, Hud.FULLXP, "20 px: second full")
eq(exp[3].tile, Hud.NOXP + 4, "20 px: third four")
eq(exp[7].tile, Hud.NOXP, "20 px: the last empty")
eq(exp[7].x, 18, "the last exp cell at 18")
check(at(exp, 10, 11).tile == Hud.XP1 and at(exp, 11, 11).tile == Hud.XP2, "the exp badge")
eq(at(exp, 19, 11).tile, Hud.XPEND, "the exp end cap")
eq(at(exp, 12, 11).pal, "exp", "the cells in the exp palette")
eq(at(exp, 10, 11).pal, "hp", "the badge in the HP palette")

-- Enemy HUD.
local enemy = Hud.enemyLayout({ name = "PIDGEY", level = 5, gender = "female", shiny = true,
  status = 2, caught = true, pixels = 48 })
eq(at(enemy, 1, 0, "text").text, "PIDGEY", "the enemy name at (1,0)")
eq(at(enemy, 1, 1, "tile").tile, Hud.BALL, "the caught ball at (1,1)")
eq(at(enemy, 2, 1, "status").status, 2, "the status icon at (2,1)")
check(at(enemy, 2, 1, "status").enemy, "the enemy's icon")
eq(at(enemy, 5, 1, "text").text, "<LV>5", "the level at (5,1)")
eq(at(enemy, 8, 1, "tile").tile, Hud.FEMALE, "the gender at (8,1)")
eq(at(enemy, 9, 1, "tile").tile, Hud.STAR, "the star at (9,1)")
eq(at(enemy, 1, 2, "tile").tile, Hud.HP1, "the HP bar at (1,2)")
check(at(enemy, 1, 3) == nil, "no frame under the enemy HUD")
local plain = Hud.enemyLayout({ name = "RATTATA", level = 3, pixels = 48, showLevel = false })
check(at(plain, 1, 1, "tile") == nil, "no ball when not caught")
check(at(plain, 5, 1, "text") == nil, "no level when hidden")
check(at(plain, 8, 1) == nil and at(plain, 9, 1) == nil, "no gender or star")

-- Player HUD.
local player = Hud.playerLayout({ name = "CYNDAQUIL", level = 30, gender = "male", shiny = true,
  status = 4, pixels = 30, hp = 45, maxHp = 80, expPixels = 56 })
eq(at(player, 11, 7, "text").text, "CYNDAQUIL", "the player name at (11,7)")
eq(at(player, 12, 8, "status").status, 4, "the status icon at (12,8)")
eq(at(player, 15, 8, "text").text, "<LV>30", "the level at (15,8)")
eq(at(player, 18, 8, "tile").tile, Hud.MALE, "the gender at (18,8)")
eq(at(player, 19, 8, "tile").tile, Hud.STAR, "the star at (19,8)")
eq(at(player, 11, 9, "tile").tile, Hud.HP1, "the HP bar at (11,9)")
eq(at(player, 12, 10, "text").text, " 45/ 80", "the HP digits at (12,10)")
eq(at(player, 18, 11, "tile").tile, Hud.FULLXP, "a full exp bar")
local long = Hud.playerLayout({ name = "FERALIGATR", level = 5, pixels = 48, hp = 1, maxHp = 1 })
eq(at(long, 10, 7, "text").text, "FERALIGATR", "a ten-letter name starts at (10,7)")

-- Party icon borders.
local mine = Hud.partyBorder(false)
eq(#mine, 11, "eleven border tiles")
eq(mine[1].x, 19, "the player border starts at 19")
eq(mine[11].x, 9, "and ends at 9")
eq(mine[11].tile, Hud.BORDER_LEFT, "with the left corner")
check(mine[1].y == 11 and mine[1].tile == Hud.BORDER_BAR, "the player's bar on row 11")
local theirs = Hud.partyBorder(true)
check(theirs[1].x == 0 and theirs[1].y == 3, "the enemy border starts at (0,3)")
check(theirs[11].x == 10 and theirs[11].tile == Hud.BORDER_RIGHT, "and ends at 10 with the right corner")

-- Move info box.
local box = Hud.moveInfoLayout({ category = "PHYSICAL", type = "NORMAL", power = 40, accuracy = 100,
  pp = 35, maxPp = 35 })
check(box[1].icons and box[1].x == 1 and box[1].y == 9, "the icons at (1,9)")
local texts = {}
for _, d in ipairs(box) do if d.text then texts[#texts + 1] = d.x .. "," .. d.y .. "=" .. d.text end end
local joined = table.concat(texts, "|")
check(joined:find("1,10=   <BOLDP>/   %", 1, true), "the power/accuracy frame: " .. joined)
check(joined:find("1,10= 40", 1, true), "the power: " .. joined)
check(joined:find("6,10=100", 1, true), "the accuracy: " .. joined)
check(joined:find("2,11=<BOLDP><BOLDP>", 1, true), "the PP label: " .. joined)
check(joined:find("5,11=35/35", 1, true), "the PP: " .. joined)
box = Hud.moveInfoLayout({ category = "STATUS", type = "NORMAL", power = 0, neverMiss = true, pp = 5, maxPp = 30 })
texts = {}
for _, d in ipairs(box) do if d.text then texts[#texts + 1] = d.x .. "," .. d.y .. "=" .. d.text end end
joined = table.concat(texts, "|")
check(joined:find("1,10=---", 1, true), "no power: " .. joined)
check(joined:find("6,10=---", 1, true), "never misses: " .. joined)
check(joined:find("5,11= 5/30", 1, true), "the PP padded: " .. joined)

-- <BOLDP> is drawn by the cart, the rest by the engine's font.
local parts = Hud.splitGlyphs("   <BOLDP>/   %", 1)
eq(#parts, 4, "four parts")
check(parts[1].text == "   " and parts[1].x == 1, "the spaces first")
check(parts[2].glyph == 0xd7 and parts[2].x == 4, "the bold P at column 4")
check(parts[3].text == "/   " and parts[3].x == 5, "the slash and the gap after it")
check(parts[4].glyph == 0xdd and parts[4].x == 9, "the % at column 9")
parts = Hud.splitGlyphs("<BOLDP><BOLDP>", 2)
check(#parts == 2 and parts[2].x == 3, "two bold Ps side by side")
parts = Hud.splitGlyphs("<LV>5", 5)
check(#parts == 1 and parts[1].text == "<LV>5", "a glyph the engine knows stays text")

-- Colours.
local R, G, B = { 255, 0, 0 }, { 0, 255, 0 }, { 0, 0, 255 }
local ui = {
  hpBar = { green = { R, G }, yellow = { G, B }, red = { B, R } },
  expGender = { R, B },
  status = { OK = G, PSN = R, BRN = B },
  categories = { PHYSICAL = { R, G } },
  types = { FIRE = B },
}
local c = Hud.hpColors(ui, "yellow")
check(c[2] == G and c[3] == B, "the yellow HP colours")
check(Hud.hpColors(ui, "nope") == nil, "no colours for an unknown key")
c = Hud.expColors(ui)
check(c[2] == R and c[3] == B, "the exp/gender colours")
c = Hud.statusColors(ui, 4, 1)
check(c[2] == B and c[3] == R, "the player's status colour then the enemy's")
c = Hud.typeCatColors(ui, "PHYSICAL", "FIRE")
check(c[2] == R and c[3] == G and c[4] == B, "the category's colours and the type's")
check(Hud.typeCatColors(ui, "SPECIAL", "FIRE") == nil, "no colours for a missing category")

-- The weather icon beside the enemy's name, clear of SELECT's item in the
-- bottom box: after the star's column, a column further for ten letters.
local wx, wy = Hud.weatherAt("Moltres")
check(wy + 16 <= 3 * 8 and wy + 16 <= Hud.QUICK_Y, "the icon over the HP bar's row, far from the bottom box")
check(wx >= 10 * 8, "the icon right of the level's row (star at column 9)")
check(wx >= 1 * 8 + 7 * 8, "the icon after a seven-letter name")
local lx = Hud.weatherAt("Feraligatr")
check(lx >= 1 * 8 + 10 * 8, "the icon after a ten-letter name")
check(lx + 16 <= 12 * 8 + 8, "at most a column over the enemy's picture")

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
