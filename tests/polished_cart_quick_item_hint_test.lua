-- SELECT's item on the battle menu (docs/dev/quick-item-hint-plan.md):
-- QuickItem.hint's gates, the cards' chip (one line, two lines, none) and
-- its room in the 3D layout, the classic box's left part.  Without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local QuickItem = require("cart.runtime.battle.QuickItem")
local BattleCards = require("cart.runtime.ui.BattleCards")
local Hud = require("cart.runtime.ui.Hud")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function find(list, key)
  for _, d in ipairs(list or {}) do if d[key] ~= nil then return d end end
  return nil
end

-- ------------------------------------------------------------ the hint

local function screen(over)
  local s = {
    phase = "menu",
    save = { gleamingLastItem = "POTION", inventory = { POTION = 3 } },
    game = { data = { items = { POTION = { name = "Potion" } } } },
    battle = { wild = true },
    bottomUIVisible = function() return true end,
  }
  for k, v in pairs(over or {}) do s[k] = v end
  return s
end

local h = QuickItem.hint(screen())
eq(h and h.name, "Potion", "the last item's name as the bag writes it")
eq(h and h.count, 3, "and how many are left")
eq(QuickItem.hint(screen({ save = { inventory = { POTION = 3 } } })), nil, "no item used yet: nothing")
eq(QuickItem.hint(screen({ save = { gleamingLastItem = "POTION", inventory = { POTION = 0 } } })), nil,
  "none left: nothing")
eq(QuickItem.hint(screen({ tutorial = true })), nil, "not in the tutorial")
eq(QuickItem.hint(screen({ contest = true })), nil, "not in the Bug Contest")
eq(QuickItem.hint(screen({ message = "Park Ball x20" })), nil, "not with a message on the menu")
eq(QuickItem.hint(screen({ phase = "moves" })), nil, "not on the move list")
eq(QuickItem.hint(screen({ phase = "resolving" })), nil, "not while the turn plays")
eq(QuickItem.hint(screen({ slideFrame = 3, cartSlideFrames = 20 })), nil, "not during the intro slide")
eq(QuickItem.hint(screen({ bottomUIVisible = function() return false end })), nil, "not with the bottom hidden")
eq(QuickItem.hint(screen({ battle = { inBattleTowerBattle = true } })), nil, "not in the Battle Tower")
local noName = QuickItem.hint(screen({ save = { gleamingLastItem = "ULTRA_BALL", inventory = { ULTRA_BALL = 1 } } }))
eq(noName and noName.name, "ULTRA BALL", "no item record: the id with its underscores opened")

-- The other modules' locks, read only when they are loaded.
package.loaded["cart.runtime.Rogue"] = { state = { noItems = true } }
eq(QuickItem.hint(screen()), nil, "Trial Isle's locked bag")
package.loaded["cart.runtime.Rogue"] = { state = { noItems = false } }
check(QuickItem.hint(screen()) ~= nil, "Trial Isle's bag open")
package.loaded["cart.runtime.Rogue"] = nil
package.loaded["cart.runtime.challenge.Runs"] = { noItems = function() return true end }
eq(QuickItem.hint(screen({ battle = {} })), nil, "No Items in a trainer battle")
check(QuickItem.hint(screen()) ~= nil, "No Items leaves wild battles alone")
package.loaded["cart.runtime.challenge.Runs"] = nil

-- ------------------------------------------------------------ the cards' chip

local short = { name = "Potion", count = 3 }
local longest = { name = "Hyper Potion", count = 999 }
local list, w, hgt = BattleCards.quickChip(short, 120, 10, 20)
eq(hgt, BattleCards.QUICK_H, "a short name: one line")
local key, name, count = find(list, "key"), find(list, "name"), find(list, "count")
check(key and name and count, "the key cap, the name and the count")
eq(find(list, "small").small, "SELECT", "the key cap says SELECT")
eq(count.small, "\195\1513", "the count as ×3")
check(key.x + key.w <= name.x and name.x + SmallFont.width(name.small) < count.x, "cap, name, count left to right")
check(count.x + SmallFont.width(count.small) <= 10 + w - 4, "the count inside the chip")
eq(name.y, count.y, "on one row")

local one = BattleCards.quickSize(longest, 200)
eq(one, "one", "the longest name with a three-digit count fits one line at 16:9")
local _, oneW = BattleCards.quickSize(longest, 200)
check(oneW <= 120, "within the 16:9 room (" .. tostring(oneW) .. ")")
local two = BattleCards.quickSize(longest, oneW - 1)
eq(two, "two", "one pixel short: two lines")
local list2, w2, h2 = BattleCards.quickChip(longest, oneW - 1, 0, 0)
eq(h2, BattleCards.QUICK_H2, "two lines are QUICK_H2 tall")
local n2, c2 = find(list2, "name"), find(list2, "count")
check(n2.y > c2.y, "the name under the key cap and the count")
check(n2.x + SmallFont.width(n2.small) <= w2 - 4, "the name inside the chip")
eq(BattleCards.quickSize(longest, 30), nil, "no room: nothing")
eq(BattleCards.quickChip(longest, 30, 0, 0), nil, "and no draws")
eq(BattleCards.quickChip(nil, 200, 0, 0), nil, "no hint: no chip")

-- The room in the 3D layout: 16:9 (256x144), 4:3 at 1024x768 (204x153),
-- the bare 160 wide.
local L = BattleCards.layout3d(256, 144)
eq(L.quick.right, L.buttons.x - BattleCards.QUICK_GAP, "the chip ends 4 px before the buttons")
local x, y, cw, ch = BattleCards.quickAt(L, short)
eq(x + cw, L.quick.right, "right-aligned against the Bag button")
check(x >= BattleCards.MARGIN, "inside the left margin")
local bagY = L.buttons.y + BattleCards.BUTTON_H + BattleCards.BUTTON_GAP
check(y >= bagY and y + ch <= bagY + BattleCards.BUTTON_H, "on the Bag row")
local _, oy = BattleCards.quickAt(L, longest)
eq(oy, y, "the longest name: one line at 16:9")

local N = BattleCards.layout3d(204, 153)
local nx, ny, nw, nh = BattleCards.quickAt(N, longest)
eq(nh, BattleCards.QUICK_H2, "4:3, the longest name: two lines")
check(nx >= BattleCards.MARGIN and nx + nw <= N.buttons.x, "between the margin and the buttons")
local nbag = N.buttons.y + BattleCards.BUTTON_H + BattleCards.BUTTON_GAP
eq(ny + nh, nbag + BattleCards.BUTTON_H, "its bottom on the Bag row's")
check(ny >= N.player.y + BattleCards.PLAYER_H, "under the player's card's row")
local sx = BattleCards.quickAt(N, short)
check(sx, "4:3, a short name fits")
eq(BattleCards.quickAt(BattleCards.layout3d(160, 144), short), nil, "160 wide: no room, no chip")

-- ------------------------------------------------------------ the classic box

local col = { cap = { 1, 1, 1 }, ink = { 2, 2, 2 }, grey = { 3, 3, 3 }, paper = { 4, 4, 4 } }
local classic, room = Hud.quickLayout({ name = "Ultra Ball", count = 12 }, 0, col)
eq(room, 52, "the left part's room")
local ck, cn, cc = find(classic, "key"), find(classic, "name"), find(classic, "count")
eq(cn.small, "Ultra Ball", "a name that fits is whole")
check(ck.y + ck.h <= cn.y, "the name under the key cap")
check(cc and cc.x + SmallFont.width(cc.small) <= Hud.QUICK_X + room, "the count beside the key cap")
check(cn.y + SmallFont.HEIGHT <= 136, "inside the box")
local cut = Hud.quickLayout({ name = "Hyper Potion Extra", count = 99 }, 0, col)
local cutName = find(cut, "name").small
check(cutName:sub(-1) == "." and SmallFont.width(cutName) <= room, "a longer name is cut: " .. cutName)
check(find(cut, "count") ~= nil, "×99 still fits")
local _, wide = Hud.quickLayout({ name = "Potion", count = 1 }, 6, col)
eq(wide, 52 + 48, "the wide screen's columns widen it")
local pal = Hud.quickColours({ { 255, 255, 255 }, { 1, 1, 1 }, { 2, 2, 2 }, { 0, 0, 0 } }, "gbc",
  { { 255, 255, 255 }, { 1, 1, 1 }, { 2, 2, 2 }, { 0, 0, 0 } })
eq(pal.cap, BattleCards.COL.bar, "white and black text box: the navy key cap")
eq(pal.ink[1], 0, "black ink")
local dmg = Hud.quickColours(nil, "dmg", { { 224, 248, 208 }, { 136, 192, 112 }, { 52, 104, 86 }, { 8, 24, 32 } })
eq(dmg.cap[1], 8, "DMG shades: the darkest for the key cap")

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
