-- The OPTIONS screens, drawn in pixels (docs/dev/options-plan.md, PR 1).
--
-- The engine's OptionsMenu (src/ui/gen2/OptionsMenu.lua) keeps the model:
-- the rows, the cursor, the input, the values, the sounds and saving.  This
-- module draws it, the top level and every page under it (the engine's and
-- the cart's, ui/OptionPages.lua):
--
--   the bar     20 px, the bag's dark bar: the screen's tile (OPTIONS' gear,
--               a page's own tile in its colour) with its name, and the
--               cursor's place at the right ("4/13")
--   the rows    one line each from y 21: 14 px on a page (seven a screen),
--               13 px on the top level, which has a tile before each label
--               and a 9 px header over each section (Gleaming, System,
--               Other) when there is more than one.  The label is the
--               game's font at the left, the value the small font at the
--               right: a switch for On and Off, a lock for a row set at
--               New Game, orange arrows on the picked row's value, an
--               orange dot when the value is not the default, "›" on a row
--               that opens a page.  The scroll is by pixels, so the picked
--               row is always whole
--   the footer  from y 120: the picked row's description in two lines of
--               the small font, "Default: X" at the right of the second
--
-- The pure parts (the order of the top level, what a row shows, the rows'
-- places, the scroll, the footer) work without LOVE, for the tests.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.OptionsView"):gsub("ui%.OptionsView$", "")
local OptionIcons = require(ROOT .. "ui.OptionIcons")
local SmallFont = require(ROOT .. "ui.SmallFont")

local OptionsView = {}

OptionsView.W, OptionsView.H = 160, 144
OptionsView.BAR_H = 20
OptionsView.LIST_Y, OptionsView.FOOT_Y = 21, 120
OptionsView.ROW_H, OptionsView.TOP_ROW_H, OptionsView.HEADER_H = 14, 13, 9
OptionsView.LABEL_X, OptionsView.TILE_LABEL_X, OptionsView.TILE_X = 9, 26, 10
OptionsView.RIGHT = 155
OptionsView.FOOT_W = 150
OptionsView.VALUE_MAX = 70

OptionsView.COLOURS = {
  paper = { 248, 248, 248 }, ink = { 24, 24, 32 }, grey = { 120, 128, 144 },
  rule = { 200, 208, 220 }, picked = { 255, 232, 160 }, panel = { 236, 240, 246 },
  bar = { 32, 36, 56 }, barRule = { 72, 78, 104 }, white = { 248, 248, 248 },
  label = { 176, 184, 208 }, orange = { 248, 128, 16 }, green = { 48, 184, 72 },
  off = { 168, 174, 188 },
}
local COL = OptionsView.COLOURS

-- ------------------------------------------------------------ the top level

OptionsView.SECTIONS = { "Gleaming", "System", "Other" }

-- The engine's own top-level row ids (gen1recomp v0.4.7's
-- src/ui/gen2/OptionsMenu.lua ROWS and GROUPS, the touch rows, PRINT),
-- and, should a group ever be shown loose, its members.  Any other id is
-- "Other" (decision 4).
OptionsView.SYSTEM = {}
for _, id in ipairs({
  "group.speed", "controls", "group.video", "group.graphics", "group.audio", "performance",
  "group.battle", "group.extras", "menuAccount", "print", "touchControls", "touchLayout",
  "haptics", "hotbar", "mods",
  "textSpeed", "speed", "uiLayout", "videoMode", "orientation", "faithfulRes", "screenPos", "fpsCap",
  "vsync", "logicClock", "color", "uiLetterbox", "shaderfx", "shaderfx2", "frame", "sound", "musicVol",
  "sfxVol", "musicFilter", "audioMode", "battleScene", "battleStyle", "battleLayout", "battleHud",
  "battleFit", "battleBg", "zoom", "voidFill", "tilt",
}) do OptionsView.SYSTEM[id] = true end

function OptionsView.isSystem(id)
  return type(id) == "string" and (OptionsView.SYSTEM[id] or id:match("^pipeline:") ~= nil) or false
end

-- A top-level row's section: "Gleaming" (the cart's, marked by
-- Options.apply), "System", "Other", or "Back" for the cancel row.
function OptionsView.section(row)
  if type(row) ~= "table" then return "Other" end
  if row.cancel then return "Back" end
  if row.section == "Gleaming" then return "Gleaming" end
  if OptionsView.isSystem(row.id) then return "System" end
  return "Other"
end

local RANK = { Gleaming = 1, System = 2, Other = 3, Back = 4 }

-- Sorts the top level, in place: Gleaming, System, Other, Back, the
-- engine's order kept inside each.
function OptionsView.order(view)
  if type(view) ~= "table" then return view end
  local keyed = {}
  for i, row in ipairs(view) do keyed[i] = { row = row, rank = RANK[OptionsView.section(row)], at = i } end
  table.sort(keyed, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.at < b.at
  end)
  for i, k in ipairs(keyed) do view[i] = k.row end
  return view
end

-- ------------------------------------------------------------ descriptions

-- The engine's top-level rows' descriptions (decision 9), by row id.
OptionsView.ENGINE_DESC = {
  ["group.speed"] = "How fast text and the game run.",
  controls = "The buttons and keys for each action.",
  ["group.video"] = "The window, its size and the frame rate.",
  ["group.graphics"] = "Colours, the text box frame and screen effects.",
  ["group.audio"] = "Music and sound volume, filter and mode.",
  performance = "How much the graphics ask of your device.",
  ["group.battle"] = "Battle animations, style, layout and HUD.",
  ["group.extras"] = "Zoom, the map's edge and the tilt.",
  menuAccount = "The START list's description box.",
  -- The rows inside the engine's pages (PR 2), by id (the row's key).
  textSpeed = "How fast text is typed. Instant puts a page up whole.",
  speed = "How fast the game runs.",
  uiLayout = "Menus centred, or spread over a wide screen.",
  videoMode = "A window or the full screen.",
  orientation = "Which way the screen turns on a phone.",
  faithfulRes = "Keeps the Game Boy's shape when scaled.",
  screenPos = "Where the game sits on the screen.",
  fpsCap = "The most frames a second drawn.",
  vsync = "Waits for the display before each frame.",
  logicClock = "How the game keeps its pace with the display.",
  color = "The palette, or a colour of your own.",
  uiLetterbox = "What fills the sides of a wide screen.",
  shaderfx = "A screen effect, as a CRT or an LCD.",
  shaderfx2 = "A second screen effect over the first.",
  frame = "The text box's frame. Gleaming is the card.",
  sound = "Mono or stereo sound.",
  musicVol = "The music's volume.",
  sfxVol = "The sound effects' volume.",
  musicFilter = "Softens the music's high notes.",
  audioMode = "The game's music, music from outside, or both.",
  battleScene = "Move animations in battle.",
  battleStyle = "Shift: switch when a foe faints. Set: no switch.",
  battleLayout = "The battle screen: the original or wide.",
  battleHud = "A wide battle's HUD: standard or extended.",
  battleFit = "The battle screen fixed, or filling the window.",
  battleBg = "The battle's background.",
  zoom = "How close the map is drawn.",
  voidFill = "What shows past the map's edge.",
  tilt = "Tilts the view of the map.",
  tapToMove = "Tap a place on the map to walk there.",
  print = "How dark the Printer prints.",
  touchControls = "The on-screen buttons.",
  touchLayout = "Moves and sizes the on-screen buttons.",
  haptics = "How the on-screen buttons buzz.",
  hotbar = "The bar of keys on the touch screen.",
}

-- An engine row's default, where the cart changed it: FRAME is the cart's
-- card (ui/BoxCard.lua, BoxCard.GLEAMING).
OptionsView.DEFAULTS = { frame = 0 }

-- `text` in lines of the small font: the first `widths[1]` pixels wide, the
-- next `widths[2]`, and so on (the last width for any line after).
function OptionsView.wrap(text, widths)
  local lines, cur = {}, ""
  local function width() return widths[math.min(#lines + 1, #widths)] end
  for word in tostring(text or ""):gmatch("%S+") do
    local t = cur == "" and word or (cur .. " " .. word)
    if SmallFont.width(t) > width() and cur ~= "" then
      lines[#lines + 1] = cur
      cur = word
    else
      cur = t
    end
  end
  if cur ~= "" then lines[#lines + 1] = cur end
  return lines
end

-- The footer: { lines (two at most), default ("Default: X" or nil), fits }.
-- The second line leaves room for the default at its right; `right`, when
-- given, is printed there instead (the play style screen's "SELECT: more").
function OptionsView.footer(desc, defaultText, right)
  local default = right or (defaultText and ("Default: " .. defaultText)) or nil
  local second = OptionsView.FOOT_W - (default and SmallFont.width(default) + 6 or 0)
  local lines = OptionsView.wrap(desc, { OptionsView.FOOT_W, second })
  local fits = #lines <= 2
  for i, line in ipairs(lines) do
    if SmallFont.width(line) > (i == 1 and OptionsView.FOOT_W or second) then fits = false end
  end
  if #lines > 2 then
    lines[2] = SmallFont.fit(table.concat(lines, " ", 2), second)
    for i = #lines, 3, -1 do lines[i] = nil end
  end
  return { lines = lines, default = default, fits = fits }
end

-- ------------------------------------------------------------ the rows

local function Options() return require(ROOT .. "Options") end

local function strings(text)
  local ok, S = pcall(require, "src.core.Strings")
  if ok and S and text ~= nil then
    local done, out = pcall(S, text)
    if done and out ~= nil then return tostring(out) end
  end
  return text ~= nil and tostring(text) or nil
end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local function hasValue(row)
  return (row.frame or row.text or row.values or type(row.value) == "function") and true or false
end

-- An engine row's value text as the engine's drawPanel prints it, read
-- from `options` (the menu's, or a copy with the default in it).
function OptionsView.engineText(row, options, game)
  options = options or {}
  if row.frame then return tostring(options.frame or 1) end
  if type(row.text) == "function" then
    local ok, text = pcall(row.text, options)
    return ok and text ~= nil and trim(text) or "?"
  end
  if row.values then
    local value = options[row.key]
    local shown = row.display and row.display[value]
    if shown ~= nil then return trim(row.romDisplay and shown or strings(shown)) end
    return trim(tostring(value))
  end
  if type(row.value) == "function" then
    local ok, text = pcall(row.value, game)
    return ok and text ~= nil and trim(text) or "?"
  end
  return nil
end

local function isSwitchText(text) return text == "On" or text == "Off" end

-- A cart row is a switch when its two values show as On and Off.
local function cartSwitch(def)
  if #def.values ~= 2 then return false end
  local seen = {}
  for _, v in ipairs(def.values) do seen[Options().capsValue(def.key, v)] = true end
  return seen.On == true and seen.Off == true
end

-- What a row shows: { label, kind, text, on, changed, locked, default,
-- desc }.  `kind` is "page" (opens a page: "›"), "link" (a value that A
-- opens, as COLOR: the value and "›"), "switch", "value", "locked" or
-- "plain" (Back).
function OptionsView.describe(row, menu)
  menu = menu or {}
  local game = menu.game
  local label = row.romLabel and row.label or strings(row.label) or tostring(row.id or "")
  local out = { label = label, desc = row.desc }
  if row.cancel then
    out.kind = "plain"
    return out
  end
  -- A cart row (Options' pageRow, "gleaming.<key>"); not the section's
  -- page rows, whose ids may share a key's name ("gleaming.exp").
  local key = not row.activate and type(row.id) == "string" and row.id:match("^gleaming%.(.+)$")
  local def = key and Options().BY_KEY[key]
  if def then
    local O = Options()
    local save = game and game.save
    local value = O.get(save, key)
    out.text = O.capsValue(key, value)
    out.desc = O.describe(key, value) or out.desc
    out.default = O.capsValue(key, O.default(key))
    out.changed = value ~= O.default(key)
    out.locked = (not def.page) or O.locked(save, key)
    if out.locked then out.kind = "locked"
    elseif cartSwitch(def) then out.kind = "switch"; out.on = out.text == "On"
    else out.kind = "value" end
    return out
  end
  if row.group or (row.activate and not hasValue(row)) then
    out.kind = "page"
    return out
  end
  if not hasValue(row) then
    out.kind = "plain"
    return out
  end
  local options = menu.options or {}
  out.text = OptionsView.engineText(row, options, game)
  if row.activate then out.kind = "link"
  elseif isSwitchText(out.text) then out.kind = "switch"; out.on = out.text == "On"
  else out.kind = "value" end
  -- The default, where the engine (or the cart) has one for the row's key
  -- and the row reads the options table (not the game, as a Gen 1 row).
  local okey = row.key or (row.frame and "frame") or nil
  local default = okey and OptionsView.DEFAULTS[okey]
  if default == nil and okey then
    local ok, Save = pcall(require, "src.core.gen2.Save")
    default = ok and Save.DEFAULT_OPTIONS and Save.DEFAULT_OPTIONS[okey]
  end
  if default ~= nil and options[okey] ~= nil and (row.frame or row.text or row.values) then
    local copy = {}
    for k, v in pairs(options) do copy[k] = v end
    copy[okey] = default
    out.default = OptionsView.engineText(row, copy, game)
    out.changed = options[okey] ~= default
  end
  return out
end

-- A row as `menu` describes it: a screen that is not the engine's (the
-- play style screen) answers its own rows with menu:describeRow.
function OptionsView.describeIn(menu, row)
  if menu.describeRow then return menu:describeRow(row) end
  return OptionsView.describe(row, menu)
end

-- ------------------------------------------------------------ the layout

local function rows(menu)
  return (menu.visible and menu:visible()) or menu.view or menu.rows or {}
end

-- The rows' and headers' places in the list, from 0 (before the scroll):
-- { { header = "System", y, h } or { index, row, y, h, section } }, and
-- the list's height.
function OptionsView.places(menu)
  local list = rows(menu)
  local top = not menu.sub
  local h = top and OptionsView.TOP_ROW_H or OptionsView.ROW_H
  local sections = {}
  if top then
    for _, row in ipairs(list) do
      local s = OptionsView.section(row)
      if s ~= "Back" then sections[s] = true end
    end
  end
  local n = 0
  for _ in pairs(sections) do n = n + 1 end
  local headers = n > 1
  local out, y, last = {}, 0, nil
  for i, row in ipairs(list) do
    local s = top and OptionsView.section(row) or nil
    if headers and s ~= "Back" and s ~= last then
      out[#out + 1] = { header = s, y = y, h = OptionsView.HEADER_H }
      y = y + OptionsView.HEADER_H
    end
    if s ~= "Back" then last = s end
    out[#out + 1] = { index = i, row = row, y = y, h = h, section = s }
    y = y + h
  end
  return out, y
end

OptionsView.AREA = OptionsView.FOOT_Y - OptionsView.LIST_Y - 1

-- The scroll (pixels) that keeps the picked row whole, from `scroll`: up
-- to the row (with its section's header when the header is right above
-- it), or down until its bottom shows.
function OptionsView.scrollFor(menu, scroll)
  local places, total = OptionsView.places(menu)
  local area = OptionsView.AREA
  scroll = scroll or 0
  for k, p in ipairs(places) do
    if p.index == menu.index then
      local top = p.y
      local above = places[k - 1]
      if above and above.header then top = above.y end
      if k == 1 or (k == 2 and above and above.header) then top = 0 end
      if top < scroll then scroll = top end
      if p.y + p.h > scroll + area then scroll = p.y + p.h - area end
      break
    end
  end
  return math.max(0, math.min(scroll, math.max(0, total - area)))
end

-- The screen's title and tile: a page knows its own (cartTitle,
-- cartTileId, set when it opens); the top level is OPTIONS.
function OptionsView.title(menu)
  if menu.sub and menu.cartTitle then
    return tostring(menu.cartTitle), OptionIcons.lookup(menu.cartTileId)
  end
  if menu.sub then return "Options", OptionIcons.lookup(nil) end
  return "Options", OptionIcons.lookup(nil)
end

-- The whole screen, without LOVE: { title, tile, index, count, scroll,
-- items = { header or row entries with y on screen, hot, and describe's
-- fields }, more, footer }.
function OptionsView.model(menu)
  local list = rows(menu)
  local places, total = OptionsView.places(menu)
  local scroll = OptionsView.scrollFor(menu, menu.cartScroll or 0)
  local title, tile = OptionsView.title(menu)
  local top = not menu.sub
  local out = { title = title, tile = tile, index = menu.index or 1, count = #list, scroll = scroll,
    items = {}, top = top }
  local first = true
  for _, p in ipairs(places) do
    local y = OptionsView.LIST_Y + p.y - scroll
    if y + p.h > OptionsView.LIST_Y and y < OptionsView.LIST_Y + OptionsView.AREA then
      if p.header then
        out.items[#out.items + 1] = { header = p.header, y = y }
      else
        local d = OptionsView.describeIn(menu, p.row)
        d.index, d.y, d.h, d.hot, d.row = p.index, y, p.h, p.index == menu.index, p.row
        d.first = first
        if top and not p.row.cancel then d.tile = OptionIcons.lookup(p.row.id) end
        out.items[#out.items + 1] = d
        first = false
      end
    else
      first = false
    end
  end
  out.more = scroll + OptionsView.AREA < total
  local picked = list[menu.index or 1]
  local d = picked and OptionsView.describeIn(menu, picked) or {}
  local desc = d.desc or (picked and OptionsView.ENGINE_DESC[picked.id]) or nil
  out.footer = OptionsView.footer(desc, d.default, menu.footerRight)
  return out
end

-- Where a row's value starts (its left edge, before the dot) and the
-- label's room in characters of the game's font.
function OptionsView.valueLeft(item)
  local xe = OptionsView.RIGHT
  local kind = item.kind
  local w = item.text and SmallFont.width(OptionsView.fitValue(item.text)) or 0
  if kind == "switch" then return xe - 22 - w end
  if kind == "locked" then return xe - 9 - w end
  -- The arrows take room only on the picked row (where the label scrolls).
  if kind == "value" then return xe - (item.hot and 13 or 7) - w end
  if kind == "link" then return xe - 12 - w end
  if kind == "page" then return xe - 9 end
  return xe
end

function OptionsView.fitValue(text)
  return SmallFont.fit(text, OptionsView.VALUE_MAX)
end

function OptionsView.labelRoom(item, top)
  local x = (top and item.tile) and OptionsView.TILE_LABEL_X or OptionsView.LABEL_X
  if item.kind == "plain" and top then x = OptionsView.TILE_LABEL_X end
  local left = OptionsView.valueLeft(item) - (item.changed and 6 or 0)
  return math.max(1, math.floor((left - 3 - x) / 8)), x
end

-- Whether a label goes in the small font: the game's font has no room for
-- it (counted as on the picked row, so that it does not change under the
-- cursor) and the small one has.
function OptionsView.smallLabel(item, top)
  local hot = setmetatable({ hot = true }, { __index = item })
  local room = OptionsView.labelRoom(hot, top)
  local _, n = tostring(item.label):gsub("[^\128-\191]", "")
  return n > room and SmallFont.width(item.label) <= room * 8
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

-- The game's font at a pixel position, `ink` on `paper`.
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local function glyph(name, x, y, colour)
  local img = OptionIcons.image(name)
  if not img then return end
  setColour(colour)
  love.graphics.draw(img, x, y)
end

local function smallRight(str, right, y, colour)
  SmallFont.print(str, right - SmallFont.width(str), y, colour)
end

-- A tile, `w` wide, 14 high, its glyph at (x+2, y+2), as the bag's.
local function barTile(tile, x, y, w)
  local c = tile.colour
  fill({ math.floor(c[1] * 2 / 3), math.floor(c[2] * 2 / 3), math.floor(c[3] * 2 / 3) }, x, y, w, 14, 3)
  fill(c, x, y, w, 13, 3)
  glyph(tile.glyph, x + 2, y + 2, COL.white)
end

function OptionsView.drawBar(model)
  fill(COL.bar, 0, 0, OptionsView.W, OptionsView.BAR_H)
  fill(COL.barRule, 0, OptionsView.BAR_H - 1, OptionsView.W, 1)
  local w = SmallFont.width(model.title) + 20
  barTile(model.tile, 3, 3, w)
  SmallFont.print(model.title, 17, 6, COL.white)
  smallRight(model.right or ("%d/%d"):format(model.index, model.count), 156, 6, COL.label)
end

local function triangle(x, y, left, colour)
  setColour(colour)
  if left then love.graphics.polygon("fill", x + 3, y, x + 3, y + 7, x - 0.5, y + 3.5)
  else love.graphics.polygon("fill", x, y, x, y + 7, x + 3.5, y + 3.5) end
end

local function cursor(x, y)
  setColour(COL.ink)
  love.graphics.polygon("fill", x + 1, y, x + 1, y + 7, x + 5, y + 3.5)
end

local function chevron(x, y, colour)
  setColour(colour)
  for i = 0, 2 do love.graphics.rectangle("fill", x + i, y + i, 1, 1) end
  love.graphics.rectangle("fill", x + 2, y + 3, 1, 1)
  for i = 0, 2 do love.graphics.rectangle("fill", x + 2 - i, y + 4 + i, 1, 1) end
end

local function switch(xe, y, on)
  local x = xe - 17
  fill(on and COL.green or COL.off, x, y, 18, 9, 4)
  setColour(COL.white)
  local kx = on and xe - 7 or x + 1
  love.graphics.circle("fill", kx + 3.5, y + 4.5, 3.5)
end

-- A row's label: a long one in the small font, or cut (it scrolls while
-- picked) when it does not fit there either.
local function drawLabel(item, top, ty, paper)
  local room, x = OptionsView.labelRoom(item, top)
  local ink = item.kind == "locked" and COL.grey or COL.ink
  if OptionsView.smallLabel(item, top) then return SmallFont.print(item.label, x, ty + 1, ink) end
  local Marquee = require("src.ui.Marquee")
  local key = tostring(item.row and (item.row.id or item.row.label) or item.label)
  text(item.hot and Marquee.scroll(item.label, room, key) or Marquee.clip(item.label, room), x, ty, paper, ink)
end

-- One row.  `item` is a model entry.
function OptionsView.drawRow(item, top)
  local y, h = item.y, item.h
  local paper = item.hot and COL.picked or COL.paper
  if item.hot then
    fill(COL.picked, 0, y, OptionsView.W, h)
    cursor(0, y + 3)
  elseif not item.first then
    fill(COL.rule, 8, y, 144, 1)
  end
  if item.tile then
    fill(item.tile.colour, OptionsView.TILE_X, y + 1, 12, 11, 3)
    glyph(item.tile.glyph, OptionsView.TILE_X + 1, y + 1, COL.white)
  end
  local ty = y + math.floor((h - 8) / 2) + 1
  drawLabel(item, top, ty, paper)
  local xe, vy = OptionsView.RIGHT, ty + 1
  local value = item.text and OptionsView.fitValue(item.text)
  local valueInk = item.hot and COL.ink or COL.grey
  local kind = item.kind
  if kind == "switch" then
    switch(xe, vy - 1, item.on)
    smallRight(value, xe - 21, vy, valueInk)
  elseif kind == "locked" then
    setColour(COL.grey)
    love.graphics.draw(OptionIcons.image("lock"), xe - 5, vy)
    smallRight(value, xe - 8, vy, COL.grey)
  elseif kind == "value" then
    local w = SmallFont.width(value)
    if item.hot then
      triangle(xe - 3, vy, false, COL.orange)
      triangle(xe - w - 12, vy, true, COL.orange)
    end
    smallRight(value, xe - 6, vy, valueInk)
  elseif kind == "link" then
    smallRight(value, xe - 7, vy, valueInk)
    chevron(xe - 4, vy, COL.grey)
  elseif kind == "page" then
    chevron(xe - 4, vy, COL.grey)
  end
  if item.changed then
    local dx = OptionsView.valueLeft(item) - 5
    fill(COL.orange, dx + 1, vy + 2, 1, 3)
    fill(COL.orange, dx, vy + 3, 3, 1)
  end
end

function OptionsView.drawFooter(model)
  local y0 = OptionsView.FOOT_Y
  fill(COL.panel, 0, y0, OptionsView.W, OptionsView.H - y0)
  fill(COL.rule, 0, y0, OptionsView.W, 1)
  for i, line in ipairs(model.footer.lines) do SmallFont.print(line, 5, y0 + 4 + (i - 1) * 9, COL.ink) end
  if model.footer.default then smallRight(model.footer.default, OptionsView.RIGHT, y0 + 14, COL.grey) end
end

-- The whole screen, in place of the engine's panel.
function OptionsView.draw(menu)
  local model = OptionsView.model(menu)
  menu.cartScroll = model.scroll
  fill(COL.paper, 0, 0, OptionsView.W, OptionsView.H)
  for _, item in ipairs(model.items) do
    if item.header then
      fill(COL.panel, 0, item.y, OptionsView.W, OptionsView.HEADER_H)
      SmallFont.print(item.header, 5, item.y + 1, COL.grey)
    else
      OptionsView.drawRow(item, model.top)
    end
  end
  if model.more then
    setColour(COL.ink)
    love.graphics.polygon("fill", 1, 115, 7, 115, 4, 118)
  end
  -- Over the rows that run past the list's ends.
  OptionsView.drawBar(model)
  OptionsView.drawFooter(model)
  love.graphics.setColor(1, 1, 1, 1)
  return model
end

-- The engine's screen drawn by this view (Options.apply): drawPanel
-- replaced, ensureVisible followed by the pixel scroll.  Input, values,
-- saving and sounds stay the engine's.
function OptionsView.patch(OptionsMenu, Patch)
  if OptionsMenu.cartOptionsView then return end
  OptionsMenu.cartOptionsView = true
  local ensure = Patch.original(OptionsMenu, "ensureVisible")
  Patch.wrap(OptionsMenu, "ensureVisible", function(self, ...)
    local a, b = ensure(self, ...)
    self.cartScroll = OptionsView.scrollFor(self, self.cartScroll or 0)
    return a, b
  end)
  Patch.replace(OptionsMenu, "drawPanel", function(self) OptionsView.draw(self) end)
end

return OptionsView
