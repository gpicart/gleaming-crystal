-- The battle cards (cart/runtime/ui/BattleCards.lua, docs/dev/battle-hud-plan.md).
--
-- Without LOVE: each card's layout for long names, level 100, 999/999 HP,
-- every status and no gender; the HP colour at the thresholds; the stat
-- tags' cells; the 3D layout at several frame widths (nothing off the
-- frame, nothing overlapping); the option and the mod draw's fall back.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BattleCards = require("cart.runtime.ui.BattleCards")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Every draw inside the card's box (the badge may rise over the top,
-- the shadow 2 px under and 1 px right).
local function inside(list, x, y, w, h, label)
  for _, d in ipairs(list) do
    local dw = d.w or (d.text and BattleCards.measure(d.text)) or (d.small and 1) or 7
    local dh = d.h or 8
    local x0, y0, x1, y1 = d.x, d.y, d.x + dw, d.y + dh
    if not (x0 >= x and y0 >= y - BattleCards.BADGE_RISE - 1 and x1 <= x + w + 1 and y1 <= y + h + 2) then
      check(false, ("%s: a draw off the card (%s at %d,%d %dx%d)"):format(label,
        tostring(d.text or d.small or (d.rect and "rect") or (d.hp and "hp") or "?"), x0, y0, dw, dh))
      return
    end
  end
  check(true, label .. ": every draw on the card")
end

local function find(list, key, value)
  for _, d in ipairs(list) do
    if d[key] ~= nil and (value == nil or d[key] == value) then return d end
  end
  return nil
end

-- The HP colour.
eq(BattleCards.hpColour(48), "green", "full HP is green")
eq(BattleCards.hpColour(25), "green", "25 of 48 is still green")
eq(BattleCards.hpColour(24), "yellow", "24 of 48 is yellow")
eq(BattleCards.hpColour(10), "yellow", "10 of 48 is yellow")
eq(BattleCards.hpColour(9), "red", "9 of 48 is red")
eq(BattleCards.hpColour(0), "red", "no HP is red")

-- The enemy's card: a ten-letter name with gender and star fits the bar.
local W = BattleCards.W
local long = { name = "CHARMELEON", level = 100, gender = "female", shiny = true, status = "PAR",
  caught = true, pixels = 48 }
local enemy = BattleCards.enemyCard(long, 4, 4)
inside(enemy, 4, 4, W, BattleCards.ENEMY_H, "enemy, ten letters, level 100")
local star = find(enemy, "star")
check(star and star.x + 7 <= 4 + W - 1, "the star inside the bar")
eq(find(enemy, "small", "Lv100") ~= nil, true, "level 100 under the name")
check(find(enemy, "ball") ~= nil, "the caught ball")
local hp = find(enemy, "hp")
check(hp and hp.w >= 40, "the HP bar is at least 40 px wide (" .. tostring(hp and hp.w) .. ")")
eq(find(enemy, "badge", "PAR") ~= nil, true, "the PAR badge")
-- Playtest: the badge covered a nine-letter name's star.  It stays over the
-- bar's text row.
local rim = find(enemy, "badge", "PAR")
check(rim.y + rim.h <= 4 + 2, "the badge clear of the name, gender and star")

-- No gender, no star, no status, not caught, hidden level.
local plain = BattleCards.enemyCard({ name = "DITTO", level = 5, pixels = 0, showLevel = false }, 0, 0)
eq(find(plain, "gender"), nil, "no gender sign")
eq(find(plain, "star"), nil, "no star")
eq(find(plain, "badge"), nil, "no badge")
eq(find(plain, "ball"), nil, "no ball")
eq(find(plain, "small"), nil, "no level when it is hidden")
eq(find(plain, "hp").hp, 0, "an empty bar")

-- The player's card: 999/999 at level 100, every status.
for _, key in ipairs({ "PSN", "PAR", "SLP", "BRN", "FRZ", "TOX", "FNT" }) do
  local p = BattleCards.playerCard({ name = "FERALIGATR", level = 100, gender = "male", shiny = true,
    status = key, pixels = 48, hp = 999, maxHp = 999, exp = 1 }, 96, 50)
  inside(p, 96, 50, W, BattleCards.PLAYER_H, "player " .. key)
  check(find(p, "badge", key) ~= nil, "the " .. key .. " badge")
end
local p = BattleCards.playerCard({ name = "QUILAVA", level = 30, pixels = 30, hp = 48, maxHp = 78, exp = 0.5 }, 0, 0)
eq(find(p, "small", "48/78") ~= nil, true, "the HP numbers")
local bar, nums = find(p, "hp"), find(p, "small", "48/78")
check(bar.x + bar.w < nums.x, "the bar ends before the numbers")
eq(nums.x + require("cart.runtime.ui.SmallFont").width("48/78"), W - 5, "the numbers right-aligned")
local expFill
for _, d in ipairs(p) do if d.rect == BattleCards.COL.exp then expFill = d end end
check(expFill and expFill.w == math.floor((W - 11) * 0.5 + 0.5), "half the exp line")
local none = BattleCards.playerCard({ name = "X", level = 5, pixels = 48, hp = 1, maxHp = 20, exp = 0 }, 0, 0)
local emptyExp = false
for _, d in ipairs(none) do if d.rect == BattleCards.COL.exp then emptyExp = true end end
eq(emptyExp, false, "no exp fill at 0")

-- The trainer's balls: a short card, the balls centred.
local balls = BattleCards.ballsCard("enemy", 4, 4)
local b = find(balls, "balls")
eq(b.x, 4 + (W - 48) / 2, "the six balls centred")

-- The stat tags: four under the enemy's card, four over the player's,
-- clear of the badge.
local cells = BattleCards.tagCells("enemy", 4, 4)
eq(#cells, 4, "four enemy cells")
eq(cells[1][2], 4 + BattleCards.ENEMY_H + 4, "under the enemy's card")
local pc = BattleCards.tagCells("player", 96, 50)
check(pc[4][1] + 15 <= 96 + W - 4 - 24, "the player's tags left of the badge")
eq(pc[1][2], 50 - 9, "over the player's card")

-- The 3D layout at 160, 204, 256 and 336 GB pixels wide.
for _, size in ipairs({ { 160, 144 }, { 204, 153 }, { 256, 144 }, { 336, 144 } }) do
  local w, h = size[1], size[2]
  local L = BattleCards.layout3d(w, h)
  local label = ("%dx%d"):format(w, h)
  check(L.enemy.x >= 0 and L.enemy.y >= 0, label .. ": the enemy's card on the frame")
  check(L.player.x >= 0 and L.player.x + W <= w, label .. ": the player's card on the frame")
  check(L.player.y + BattleCards.PLAYER_H <= L.bottomTop, label .. ": the player's card over the bottom zone")
  check(L.enemy.y + BattleCards.ENEMY_H < L.playerMoves.y - 9, label .. ": the cards apart (with the player's tags)")
  eq(L.player.y + BattleCards.PLAYER_H + BattleCards.STACK_GAP, L.buttons.y,
    label .. ": the card right over the buttons")
  check(L.bottom.x >= 0 and L.bottom.x + 160 <= w, label .. ": the bottom layer inside the frame")
  check(L.bottom.y + 144 <= h, label .. ": the bottom layer's last row on the frame")
  check(L.weather.x + BattleCards.CHIP <= w, label .. ": the weather chip on the frame")
end
local wide = BattleCards.layout3d(256, 144)
eq(wide.bottom.x, 48, "the message box centred at 256")
eq(wide.player.x, 256 - 4 - W, "the player's card 4 px from the right")

-- The option, and the replacement of the mod's draw.
eq(BattleCards.value(), "3d", "3D without an options module")
BattleCards.state.options = { get = function(_, key) return key == "battleHud" and "classic" or nil end,
  current = function(key) return key == "battleHud" and "classic" or nil end }
eq(BattleCards.value({}), "classic", "the save's value")
eq(BattleCards.on({}), false, "the cards are off outside the 3D draw")

local calls = {}
local H = {
  layout = function() return { scale = 1 } end,
  draw = function() calls[#calls + 1] = "mod" return "mod layout" end,
}
local V = { require = function(name) assert(name == "GoldBattleHud") return H end }
local said = {}
local Log = { say = function(fmt, ...) said[#said + 1] = fmt:format(...) end }
BattleCards.state.options = nil
BattleCards.state.hud = nil
eq(BattleCards.installVoxel(V, nil, Log), true, "the mod's draw is replaced")
eq(BattleCards.installVoxel(V, nil, Log), false, "once")
eq(H.draw({}, {}, {}, 1, 1, function() end), "mod layout", "no HUD art: the mod's own draw")
BattleCards.state.hud = {}
local original = BattleCards.draw3d
BattleCards.draw3d = function() error("boom") end
eq(H.draw({}, {}, {}, 1, 1, function() end), "mod layout", "an error: the mod's draw that frame")
eq(BattleCards.state.failed, true, "and from then on")
eq(#said, 1, "logged once")
BattleCards.draw3d = function() return "cart layout" end
eq(H.draw({}, {}, {}, 1, 1, function() end), "mod layout", "still the mod's after a failure")
BattleCards.state.failed = false
eq(H.draw({}, {}, {}, 1, 1, function() end), "cart layout", "the cart's draw while 3D")
BattleCards.state.options = { current = function() return "classic" end }
eq(H.draw({}, {}, {}, 1, 1, function() end), "mod layout", "CLASSIC: the mod's draw")
BattleCards.draw3d = original
local missing = { draw = function() end }
eq(BattleCards.installVoxel({ require = function() return missing end }, nil, Log), false,
  "no layout in GoldBattleHud: not replaced")


-- PR 2: the buttons and the move list.
local function buttonsAndList()
local labels = BattleCards.buttonLabels({ "Fight", "PKMN", "Bag", "Run" }, false)
eq(labels[2], "Pok\195\169mon", "Pokémon written out")
eq(labels[1] .. labels[3] .. labels[4], "FightBagRun", "the other labels the engine's")
local contest = BattleCards.buttonLabels({ "Fight", "PKMN", "PARKBALL\195\15120", "Run" }, true)
eq(contest[3], "Ball\195\15120", "the contest's balls as Ball×20")
eq(contest[2], "PKMN", "the contest keeps its own second label")
for _, l in ipairs(contest) do check(BattleCards.measure(l) <= BattleCards.BUTTON_W - 4, "fits a button: " .. l) end
local buttons = BattleCards.buttons(labels, 3, 100, 100)
eq(find(buttons, "picked").picked, 3, "the picked button outlined")
local b4 = find(buttons, "button", 4)
eq(b4.x, 100 + 64, "Run on the right")
eq(b4.y, 100 + 23, "Run on the second row")
for _, d in ipairs(buttons) do
  check(d.x >= 98 and d.x + (d.w or 0) <= 100 + BattleCards.BUTTONS_W + 2, "buttons inside their block")
end

-- The move list.
local rows = {
  { name = "Tackle", colour = { 1, 1, 1 }, pp = 35, maxPp = 35 },
  { name = "Swift", colour = { 2, 2, 2 }, pp = 20, maxPp = 20 },
  { name = "Smokescreen", colour = { 3, 3, 3 }, pp = 0, maxPp = 20, grey = true },
  { name = "Flame Wheel", colour = { 4, 4, 4 }, pp = 25, maxPp = 25,
    mark = { text = "\226\150\178\226\150\178", colour = "up" } },
}
local list = BattleCards.moveList(rows, 2, 4, { category = "SPECIAL", type = "NORMAL", power = 60 }, 50, 100)
eq(find(list, "row").row, 2, "the picked row highlighted")
eq(find(list, "code", BattleCards.CURSOR).y, 100 + 2 + 10 + 1, "the cursor on the picked row")
eq(find(list, "code", BattleCards.CURSOR_HOLLOW).y, 100 + 2 + 30 + 1, "the swap marker on the held row")
eq(find(list, "grey").text, "Smokescreen", "no PP: grey")
eq(find(list, "power").power, "60", "the tab's power")
eq(find(list, "accuracy").accuracy, "--", "never misses: --")
check(find(list, "mark") ~= nil, "EFFECTIVENESS's mark on its row")
local tab = find(list, "tab")
eq(tab.y, 100 - BattleCards.TAB_LIFT, "the tab rides over the list")
local stripes = 0
for _, d in ipairs(list) do if d.stripe then stripes = stripes + 1 end end
eq(stripes, 4, "a type stripe on each row")
for _, d in ipairs(list) do
  if d.small and not d.power and not d.accuracy and d.y > 100 then
    check(d.x + require("cart.runtime.ui.SmallFont").width(d.small) <= 50 + BattleCards.LIST_W - 5,
      "PP inside the card: " .. d.small)
  end
end
local disabled = BattleCards.moveList(rows, 1, nil, { category = "PHYSICAL", type = "NORMAL", disabled = true }, 0, 20)
eq(find(disabled, "small", "Disabled!") ~= nil, true, "a disabled move says so on the tab")
eq(find(disabled, "power"), nil, "and no power")
-- A twelve-letter name ends before the PP and the mark.
local longRow = BattleCards.moveList({ { name = "DynamicPunch", pp = 5, maxPp = 5,
  mark = { text = "\226\150\178", colour = "up" } } }, 1, nil, nil, 0, 20)
local name, m = find(longRow, "text", "DynamicPunch"), find(longRow, "mark")
check(name.x + BattleCards.measure(name.text) <= m.x, "a long name ends before the mark")

-- The 3D places of the buttons and the list.
for _, size in ipairs({ { 160, 144 }, { 204, 153 }, { 256, 144 }, { 336, 144 } }) do
  local L = BattleCards.layout3d(size[1], size[2])
  local label = ("%dx%d"):format(size[1], size[2])
  check(L.buttons.x >= 0 and L.buttons.y + BattleCards.BUTTONS_H <= size[2], label .. ": the buttons on the frame")
  check(L.moves.x >= 0 and L.moves.y + BattleCards.LIST_H <= size[2], label .. ": the list on the frame")
  check(L.playerMoves.y + BattleCards.PLAYER_H + 2 <= L.moves.y - BattleCards.TAB_LIFT,
    label .. ": the player's card clear of the tab")
  check(L.player.y + BattleCards.PLAYER_H + 2 <= L.buttons.y - 2, label .. ": the player's card clear of the buttons")
end
end
buttonsAndList()

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
