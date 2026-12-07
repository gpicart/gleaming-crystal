-- The START menu as a phone (docs/dev/phone-menu-plan.md).
--
-- Registered over the engine's Gen2StartMenu.  With START MENU on PHONE (the
-- default) START opens a phone on the right of the screen, over the map:
--
--   frame     88x124 px at (72, 10), against the right edge, a dark body
--             with a lighter rim
--   bar       the day and the game's clock (no AM/PM, as phones do), white
--             on dark, a border under it
--   title     the name of the icon under the cursor, centred
--   grid      three icons a row (ui/PhoneIcons.lua), three rows in view (two in the Bug Contest,
--             whose status takes the third's place); a row at a time scrolls,
--             ▲ / ▼ when there is more
--   cursor    a yellow frame round the icon; blue and lifted while SELECT
--             moves it (save.gleamingPhoneOrder keeps the order)
--
-- With LIST it is the engine's own menu, with Polished's two-tile "Poké"
-- ligature in "Pokégear" so the row fits its box.
--
-- The menu object IS the engine's StartMenu (built by StartMenu.new, so the
-- rows come from the same `ui.start_menu.items` hook and the choice, the
-- Quit and contest confirmations and StartMenu.lastIndex are the engine's);
-- only its `list` is a PhoneGrid and its draw is the phone.
local MODULE = ...
local PhoneGrid = require((MODULE:gsub("PhoneMenu$", "PhoneGrid")))
local PhoneIcons = require((MODULE:gsub("PhoneMenu$", "PhoneIcons")))
local ROOT = MODULE:gsub("ui%.PhoneMenu$", "")

local PhoneMenu = {}
PhoneMenu.__index = PhoneMenu
PhoneMenu.isOpaque = false
PhoneMenu.dockSelf = true
PhoneMenu.isPhoneMenu = true

-- Polished's "Pokégear" on the LIST (engine/menus/start_menu.asm
-- .PokegearString "<PO><KE>gear@"): six tiles, so it fits the box's seven.
PhoneMenu.LIST_POKEGEAR = "<PO><KE>gear"
-- The box shown while an icon is moved.
PhoneMenu.MOVE_HINT = "Move"

-- ------------------------------------------------------------ layout (px)
PhoneMenu.X, PhoneMenu.Y, PhoneMenu.W, PhoneMenu.H = 72, 10, 88, 124
local SX0, SX1, SY0, SY1 = 78, 153, 16, 125 -- the screen, inclusive
local BAR_H = 14
local TITLE_Y = 34
local RULE_Y = 45
local TILE, GAP, PITCH = 20, 4, 24
local GRID_Y = 50
local CONTEST_Y = 49

PhoneMenu.COLOURS = {
  body = { 24, 24, 32 }, rim = { 64, 72, 96 }, screen = { 232, 240, 248 },
  bar = { 40, 48, 72 }, barText = { 248, 248, 248 }, line = { 160, 168, 184 },
  text = { 24, 24, 32 }, cursor = { 248, 200, 48 }, home = { 96, 104, 128 },
  default = { 136, 136, 144 }, glyph = { 248, 248, 248 }, moving = { 88, 200, 248 },
}
local COL = PhoneMenu.COLOURS

-- ------------------------------------------------------------ pure parts

-- The key a row is known by (its icon, its saved place): the engine's id,
-- else its label.
function PhoneMenu.keyOf(item)
  if type(item) ~= "table" then return nil end
  if item.value ~= nil then return tostring(item.value) end
  if item.label ~= nil then return tostring(item.label) end
  return nil
end

-- The first character of the label, upper case (one UTF-8 character), for
-- the default tile.
function PhoneMenu.initial(label)
  label = tostring(label or "")
  label = label:gsub("^<PO><KE>", "P"):gsub("^<[^>]*>", "")
  local c = label:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
  return #c == 1 and c:upper() or c
end

-- The bar's text: three letters of the day and the clock, 24-hour
-- (gpicart, 2026-11-27: the 12-hour clock's AM sun / PM moon read wrong,
-- a moon beside "1:07" in the afternoon).
PhoneMenu.DAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
function PhoneMenu.clockText(weekday, hour, minute)
  local day = PhoneMenu.DAYS[((weekday or 1) - 1) % 7 + 1]
  return day, ("%d:%02d"):format(math.floor(hour or 0) % 24, math.floor(minute or 0) % 60)
end

-- The rows in the saved order (save.gleamingPhoneOrder, a list of keys):
-- the rows it names first, in its order, then the others in the hook's
-- order, so a row that appears later (the Pokedex, a mod's) lands at the
-- end and nothing already placed moves.  Returns a new list.
function PhoneMenu.applyOrder(items, order)
  local byKey, used, out = {}, {}, {}
  for _, item in ipairs(items or {}) do
    local key = PhoneMenu.keyOf(item)
    if key and byKey[key] == nil then byKey[key] = item end
  end
  for _, key in ipairs(type(order) == "table" and order or {}) do
    local item = type(key) == "string" and byKey[key]
    if item and not used[item] then
      out[#out + 1] = item
      used[item] = true
    end
  end
  for _, item in ipairs(items or {}) do
    if not used[item] then out[#out + 1] = item end
  end
  return out
end

-- The order to save after the player moved icons: the saved order with the
-- rows not shown today (the Bug Contest's Bag, a mod switched off) left in
-- their places, and the shown ones, in their new order, in the places the
-- shown ones had.
function PhoneMenu.mergeOrder(order, items)
  local full = {}
  local shown = {}
  for _, item in ipairs(items or {}) do
    local key = PhoneMenu.keyOf(item)
    if key then shown[#shown + 1] = key end
  end
  local isShown = {}
  for _, key in ipairs(shown) do isShown[key] = true end
  local seen = {}
  for _, key in ipairs(type(order) == "table" and order or {}) do
    if type(key) == "string" and not seen[key] then
      full[#full + 1] = key
      seen[key] = true
    end
  end
  for _, key in ipairs(shown) do
    if not seen[key] then
      full[#full + 1] = key
      seen[key] = true
    end
  end
  local out, next_ = {}, 1
  for i, key in ipairs(full) do
    if isShown[key] then
      out[i] = shown[next_]
      next_ = next_ + 1
    else
      out[i] = key
    end
  end
  return out
end

-- Moves the item at `from` to `to` in `items` (the others shift).
function PhoneMenu.moveItem(items, from, to)
  if from == to or not items[from] or to < 1 or to > #items then return end
  local item = table.remove(items, from)
  table.insert(items, to, item)
end

-- True for the START menu in either shape (DexNavMenu.closeAll, drivers).
function PhoneMenu.isStartMenu(screen)
  if type(screen) ~= "table" then return false end
  if screen.isPhoneMenu then return true end
  local StartMenu = package.loaded["src.ui.gen2.StartMenu"]
  return StartMenu ~= nil and getmetatable(screen) == StartMenu
end

-- True while the save screen sits right on top of `screen` (SAVE from the
-- START menu): the START menu, phone or list, does not draw under it, so no
-- clock or cursor shows between the save screen's cards (ui/SaveView.lua).
function PhoneMenu.coveredBySave(screen)
  local SaveMenu = package.loaded["src.ui.gen2.SaveMenu"]
  local stack = type(screen) == "table" and type(screen.game) == "table" and screen.game.stack
  if SaveMenu == nil or type(stack) ~= "table" or type(stack.states) ~= "table" then return false end
  local states = stack.states
  for i = #states, 2, -1 do
    if states[i - 1] == screen then return getmetatable(states[i]) == SaveMenu end
  end
  return false
end

-- ------------------------------------------------------------ the screen

local function engineMenu()
  local StartMenu = require("src.ui.gen2.StartMenu")
  if getmetatable(PhoneMenu) == nil then setmetatable(PhoneMenu, { __index = StartMenu }) end
  return StartMenu
end

function PhoneMenu.new(game, opts)
  local StartMenu = engineMenu()
  local self = setmetatable(StartMenu.new(game, opts), PhoneMenu)
  local order = self.save and self.save.gleamingPhoneOrder
  local ordered = PhoneMenu.applyOrder(self.items, order)
  for i = 1, #ordered do self.items[i] = ordered[i] end
  self.list = PhoneGrid.new({
    items = self.items,
    index = self.list and self.list.index or 1,
    rows = self.contest and 2 or 3,
    onChoose = function(value, index) self:choose(value, index) end,
    onCancel = function() self:close() end,
  })
  self.cols = self.list.cols
  return self
end

-- ------------------------------------------------------------ moving icons
--
-- SELECT picks the icon under the cursor up; the arrows move it (the others
-- shift); SELECT or A puts it down and saves the order; B puts everything
-- back as it was.

function PhoneMenu:startMove()
  self.moving = { index = self.list.index, items = {} }
  for i, item in ipairs(self.items) do self.moving.items[i] = item end
  self:playSfx("Sfx_ReadText2")
end

function PhoneMenu:dropMove()
  self.moving = nil
  if self.save then
    self.save.gleamingPhoneOrder = PhoneMenu.mergeOrder(self.save.gleamingPhoneOrder, self.items)
  end
  local StartMenu = engineMenu()
  StartMenu.lastIndex = self.list.index
  self:playSfx("Sfx_ReadText2")
end

function PhoneMenu:cancelMove()
  local was = self.moving
  self.moving = nil
  for i, item in ipairs(was.items) do self.items[i] = item end
  self.list.index = was.index
  self.list:ensureVisible()
end

function PhoneMenu:updateMove(input)
  if input:wasPressed("select") or input:wasPressed("a") then return self:dropMove() end
  if input:wasPressed("b") then return self:cancelMove() end
  for _, dir in ipairs({ "up", "down", "left", "right" }) do
    if input:wasPressed(dir) then
      local to = self.list:target(dir)
      if to and to ~= self.list.index then
        PhoneMenu.moveItem(self.items, self.list.index, to)
        self.list.index = to
        self.list:ensureVisible()
      end
      return
    end
  end
end

function PhoneMenu:update(dt)
  local input = self.game and self.game.input
  if input and not self.phase then
    if self.moving then return self:updateMove(input) end
    if input:wasPressed("select") and #self.items > 1 then return self:startMove() end
  end
  return engineMenu().update(self, dt)
end

function PhoneMenu:clockParts()
  local world = self.game and self.game.world
  local save = self.save
  if world and world.hour then
    return (world:weekday() % 7) + 1, world:hour(), world:minute()
  end
  local okC, Clock = pcall(require, "src.core.gen2.Clock")
  if okC and Clock.hour then
    return Clock.weekday(save) + 1, Clock.hour(save), Clock.minute(save)
  end
  return 1, 0, 0
end

-- ------------------------------------------------------------ drawing

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

local function fill(c, x, y, w, h, r)
  setColour(c)
  if r then love.graphics.rectangle("fill", x, y, w, h, r, r)
  else love.graphics.rectangle("fill", x, y, w, h) end
end

-- Text at a pixel position, `ink` on `paper`, in the game's font.
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local function width(str)
  local Font = require("src.render.Font")
  return Font.width(str)
end

local function centred(str, y, paper, ink)
  local w = width(str)
  text(str, math.floor((SX0 + SX1 + 1 - w) / 2), y, paper, ink)
end

-- The tile for item `item` at (x, y): a rounded square in its colour with a
-- darker foot, and its drawing (ui/PhoneIcons.lua) or, for a row with none,
-- its letter on grey.
function PhoneMenu.drawIcon(_, item, x, y)
  local icon = PhoneIcons.lookup(item)
  local c = icon.colour
  local dark = { math.floor(c[1] * 0.6), math.floor(c[2] * 0.6), math.floor(c[3] * 0.6) }
  fill(dark, x, y, TILE, TILE, 3)
  fill(c, x, y, TILE, TILE - 2, 3)
  local img = icon.rows and PhoneIcons.image(icon)
  if img then
    setColour(COL.glyph)
    love.graphics.draw(img, x + 2, y + 1)
  else
    text(PhoneMenu.initial(item.label), x + 6, y + 5, c, COL.glyph)
  end
end

function PhoneMenu.drawCursor(_, x, y, moving)
  love.graphics.setLineWidth(1)
  setColour(moving and COL.moving or COL.cursor)
  love.graphics.rectangle("line", x - 1.5, y - 1.5, TILE + 3, TILE + 3, 4, 4)
end

local function arrow(cx, y, up)
  setColour(COL.text)
  if up then
    love.graphics.polygon("fill", cx - 4, y + 3, cx + 4, y + 3, cx, y - 1)
  else
    love.graphics.polygon("fill", cx - 4, y - 3, cx + 4, y - 3, cx, y + 1)
  end
end

function PhoneMenu:drawContest()
  local BugContest = require("src.core.gen2.BugContest")
  local mon = BugContest.caughtMon(self.save)
  local name = mon and (mon.nickname or mon.name or mon.species)
    or self:romText("StartMenu_PrintBugContestStatus.NoneString")
  local balls = self:romText("StartMenu_PrintBugContestStatus.BallsString")
  local second = tostring(balls) .. " " .. tostring(BugContest.ballsLeft(self.save))
  if mon then
    local withLevel = ("L%d %s"):format(mon.level or 1, second)
    if width(withLevel) <= SX1 - SX0 - 4 then second = withLevel end
  end
  text(tostring(name), SX0 + 1, CONTEST_Y, COL.screen, COL.text)
  text(second, SX0 + 1, CONTEST_Y + 9, COL.screen, COL.text)
end

function PhoneMenu:drawPhone()
  local X, Y, W, H = PhoneMenu.X, PhoneMenu.Y, PhoneMenu.W, PhoneMenu.H
  fill(COL.body, X, Y, W, H, 7)
  fill(COL.rim, X + 1, Y + 1, W - 2, H - 2, 6)
  fill(COL.body, X + 3, Y + 3, W - 6, H - 6, 5)
  fill(COL.screen, SX0, SY0, SX1 - SX0 + 1, SY1 - SY0 + 1)
  -- The bar.
  fill(COL.bar, SX0, SY0, SX1 - SX0 + 1, BAR_H)
  fill(COL.body, SX0, SY0 + BAR_H, SX1 - SX0 + 1, 1)
  fill(COL.line, SX0, SY0 + BAR_H + 1, SX1 - SX0 + 1, 1)
  local day, clock = PhoneMenu.clockText(self:clockParts())
  text(day, SX0 + 3, SY0 + 3, COL.bar, COL.barText)
  text(clock, SX1 - 2 - width(clock), SY0 + 3, COL.bar, COL.barText)
  -- The home bar under the screen.
  fill(COL.home, X + W / 2 - 8, SY1 + 4, 16, 1)
  -- The title.
  local item = self.list:current()
  if item then centred(tostring(item.label or ""), TITLE_Y, COL.screen, COL.text) end
  fill(COL.line, SX0 + 6, RULE_Y, SX1 - SX0 - 11, 1)
  -- The grid.
  local top = GRID_Y
  if self.contest then
    self:drawContest()
    top = GRID_Y + 21
  end
  local selected
  for _, v in ipairs(self.list:visible()) do
    local x = SX0 + GAP + v.col * (TILE + GAP)
    local y = top + v.row * PITCH
    local it = self.items[v.index]
    if v.index == self.list.index then selected = { it, x, y }
    else self:drawIcon(it, x, y) end
  end
  if selected then
    local lift = self.moving and 2 or 0
    self:drawIcon(selected[1], selected[2], selected[3] - lift)
    self:drawCursor(selected[2], selected[3] - lift, self.moving ~= nil)
  end
  local cx = math.floor((SX0 + SX1 + 1) / 2)
  if self.list:moreBelow() then arrow(cx, SY1 - 2, false) end
  if self.list:moreAbove() then arrow(cx, top - 3, true) end
  love.graphics.setColor(0, 0, 0, 1)
end

function PhoneMenu:draw()
  if PhoneMenu.coveredBySave(self) then return end
  local Chrome = require("src.ui.gen2.Chrome")
  local prompting = self.phase == "confirmContest" or self.phase == "confirm"
  local docked = Chrome.dockPush("topright", prompting and 12 or nil)
  self:drawPhone()
  Chrome.dockPop(docked)
  if self.moving then
    -- The hint at the bottom left, clear of the phone.
    docked = Chrome.dockPush("bottom")
    Chrome.box(0, 15, 7, 3)
    Chrome.print(PhoneMenu.MOVE_HINT, 1, 16)
    Chrome.dockPop(docked)
  end
  if not prompting then return end
  docked = Chrome.dockPush("bottom")
  self:drawPrompt()
  Chrome.dockPop(docked)
  if self:promptTyping() then return end
  -- The engine's yes/no boxes: (14,7) for the contest (home/menu.asm:418),
  -- (0,7) for Quit (SaveTheGame_yesorno's).
  local contest = self.phase == "confirmContest"
  local bx = contest and 14 or 0
  docked = Chrome.dockPush(contest and "topright" or "bottom")
  Chrome.box(bx, 7, 6, 5)
  Chrome.print(self:romText("YesNoMenuHeader.MenuData#1"), bx + 2, 8)
  Chrome.print(self:romText("YesNoMenuHeader.MenuData#2"), bx + 2, 10)
  Chrome.cursor(bx + 1, self.confirmChoice == 1 and 8 or 10)
  Chrome.dockPop(docked)
end

-- ------------------------------------------------------------ the LIST

-- The engine's list with the ligature in "Pokégear".
function PhoneMenu.listMenu(game, opts)
  local StartMenu = require("src.ui.gen2.StartMenu")
  local menu = StartMenu.new(game, opts)
  for _, item in ipairs(menu.items or {}) do
    if item.value == "pokegear" then item.label = PhoneMenu.LIST_POKEGEAR end
  end
  return menu
end

function PhoneMenu.apply(mod, Log)
  local Options = require(ROOT .. "Options")
  mod.content.screens:register("Gen2StartMenu", {
    new = function(game, opts)
      local save = (opts and opts.save) or (game and game.save)
      if Options.get(save, "startMenu") == "list" then return PhoneMenu.listMenu(game, opts) end
      return PhoneMenu.new(game, opts)
    end,
  })
  if Log then Log.say("start menu: the phone (START MENU: LIST for the engine's)") end
end

return PhoneMenu
