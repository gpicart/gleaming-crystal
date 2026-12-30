-- The OPTIONS screens redrawn (docs/dev/options-plan.md, PR 1):
-- cart/runtime/ui/OptionsView.lua's pure parts and ui/OptionIcons.lua.
-- The top level in sections (two, three with a row the cart does not
-- know, one on the title screen), a scroll that crosses a header, a page
-- of switches, locked rows, a picked value row, a changed and an unchanged
-- row, a long label beside a long value, an unknown mod row and an unknown
-- page, Back, each kind of engine row, and the footer.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Options = require("cart.runtime.Options")
local OptionsView = require("cart.runtime.ui.OptionsView")
local OptionIcons = require("cart.runtime.ui.OptionIcons")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The engine's top level at v0.4.7 (after its groupView), the cart's
-- five, and Back.
local function engineTop()
  return {
    { id = "group.speed", label = "Speed", group = true, activate = function() end },
    { id = "controls", label = "Controls", activate = function() end },
    { id = "group.video", label = "Video", group = true, activate = function() end },
    { id = "group.graphics", label = "Graphics", group = true, activate = function() end },
    { id = "group.audio", label = "Audio", group = true, activate = function() end },
    { id = "performance", label = "Performance", value = function() return "Auto" end, step = function() end },
    { id = "group.battle", label = "Battle options", group = true, activate = function() end },
    { id = "group.extras", label = "Extras", group = true, activate = function() end },
    { id = "menuAccount", key = "menuAccount", label = "Menu account", values = { false, true },
      display = { [false] = "Off", [true] = "On" } },
    { id = "cancel", label = "Back", cancel = true },
  }
end

local function top(extra, withCart, index)
  local view = engineTop()
  for _, row in ipairs(extra or {}) do view[#view + 1] = row end
  if withCart ~= false then
    for _, row in ipairs(Options.menuRows({ save = {} })) do view[#view + 1] = row end
  end
  OptionsView.order(view)
  return { view = view, index = index or 1, game = { save = {} },
    options = { menuAccount = true } }
end

local function ids(menu)
  local out = {}
  for _, row in ipairs(menu.view) do out[#out + 1] = row.id end
  return table.concat(out, ",")
end

local function headers(menu)
  local out = {}
  for _, p in ipairs(OptionsView.places(menu)) do
    if p.header then out[#out + 1] = p.header end
  end
  return table.concat(out, ",")
end

-- 1. The top level: Gleaming, then System, Back last; two headers.
do
  local menu = top()
  eq(ids(menu), "gleaming.guide,gleaming.rules,gleaming.exp,gleaming.modes,gleaming.comfort,"
    .. "group.speed,controls,group.video,group.graphics,group.audio,performance,group.battle,group.extras,"
    .. "menuAccount,cancel", "the cart's five first, the engine's, Back")
  eq(headers(menu), "Gleaming,System", "two sections, two headers")
  local places = OptionsView.places(menu)
  eq(places[1].header, "Gleaming", "the list opens on the Gleaming header")
  eq(places[2].y, OptionsView.HEADER_H, "the first row under it")
  eq(places[2].h, OptionsView.TOP_ROW_H, "top-level rows are 13 px")
  eq(places[7].header, "System", "System after the five")
  eq(places[#places].row.id, "cancel", "Back last, under no header of its own")
  local m = OptionsView.model(menu)
  eq(m.title, "Options", "the bar says Options")
  eq(m.tile.glyph, "gear", "with the gear")
  eq(m.count, 15, "the place counts every row")
  eq(m.items[1].header, "Gleaming", "the first item drawn is the header")
  eq(m.items[2].kind, "page", "Guide opens something")
  eq(m.items[2].tile.glyph, "book", "Guide's tile is the book")
  eq(m.items[3].tile.colour[1], 216, "Rules in red")
  eq(m.items[4].kind, "page", "Exp. is a page, not the EXPERIENCE row (its key is exp too)")
  check(m.more, "more rows below")
  eq(table.concat(m.footer.lines, " "), Options.GUIDE_DESC, "the footer: the Guide's description")
  eq(m.footer.default, nil, "a page row has no default")
end

-- 2. A row the cart does not know goes last, under "Other", before Back
-- (gpicart, 2026-11-17); its tile is the gear; it steps like any row.
do
  local stepped = 0
  local jukebox = { id = "jukebox", label = "Jukebox", value = function() return "Track 3" end,
    step = function() stepped = stepped + 1 return true end }
  local page = { id = "modpage", label = "My mod", activate = function() end }
  local menu = top({ jukebox, page })
  eq(ids(menu):match("group%.extras,menuAccount,(.*)$"), "jukebox,modpage,cancel",
    "the unknown rows after System, Back last")
  eq(headers(menu), "Gleaming,System,Other", "three sections")
  menu.index = #menu.view - 2
  local d = OptionsView.describe(jukebox, menu)
  eq(d.kind, "value", "the mod's row shows its value")
  eq(d.text, "Track 3", "as the row answers it")
  eq(d.default, nil, "no default")
  eq(d.changed, nil, "and no dot")
  eq(OptionsView.describe(page, menu).kind, "page", "the mod's page opens")
  eq(OptionIcons.lookup("jukebox").glyph, "gear", "the gear tile")
  eq(OptionIcons.lookup("modpage").colour, OptionIcons.SLATE, "in slate")
  local m = OptionsView.model(menu)
  local hot
  for _, item in ipairs(m.items) do if item.hot then hot = item end end
  check(hot and hot.row == jukebox, "the scroll brings the mod's row into view")
  check(hot.y >= OptionsView.LIST_Y and hot.y + hot.h <= OptionsView.FOOT_Y, "whole")
  eq(#m.footer.lines, 0, "an empty footer")
  jukebox.desc = "The mod's own words."
  eq(table.concat(OptionsView.model(menu).footer.lines, " "), "The mod's own words.", "unless the row brings a desc")
  -- The row steps through the engine's own cycle: the cart only draws it.
  local OptionsMenu = require("src.ui.gen2.OptionsMenu")
  OptionsMenu.cycle({ game = {}, options = {} }, jukebox, 1)
  eq(stepped, 1, "the engine steps the mod's row")
end

-- 3. One section only (the title screen's OPTIONS has no save, so no
-- Gleaming rows): no header.
do
  local menu = top(nil, false)
  eq(headers(menu), "", "System alone: no header")
  eq(OptionsView.places(menu)[1].y, 0, "the first row at the top")
end

-- 4. The scroll: by pixels, the picked row always whole; up onto the
-- first row of a section brings its header too.
do
  local menu = top()
  local places = OptionsView.places(menu)
  for i = 1, #menu.view do
    menu.index = i
    menu.cartScroll = OptionsView.scrollFor(menu, menu.cartScroll or 0)
    for _, p in ipairs(places) do
      if p.index == i then
        local y = p.y - menu.cartScroll
        check(y >= 0 and y + p.h <= OptionsView.AREA, ("row %d whole (y %d)"):format(i, y))
      end
    end
  end
  check(menu.cartScroll > 0, "down to Back scrolls")
  -- Up to Speed, the first of System: its header shows.
  menu.index = 6
  menu.cartScroll = OptionsView.scrollFor(menu, menu.cartScroll)
  local header
  for _, p in ipairs(places) do if p.header == "System" then header = p end end
  eq(menu.cartScroll, header.y, "the System header comes into view with Speed")
  menu.index = 1
  eq(OptionsView.scrollFor(menu, menu.cartScroll), 0, "back on Guide: the Gleaming header too")
end

-- 5. A page of switches (Comfort), as the mock-up: On/Off rows are
-- switches, SHINY ODDS a value, a changed row has its dot, the footer
-- says the default.
do
  local save = { gleamingOptions = { statTags = false, shinyOdds = 512, quickHeal = true } }
  local game = { save = save }
  local rows = Options.groupRows(game, "comfort")
  rows[#rows + 1] = { label = "Back", cancel = true, id = "cancel" }
  local menu = { view = rows, index = 4, sub = true, game = game, options = {}, cartTitle = "Comfort",
    cartTileId = "gleaming.comfort" }
  local m = OptionsView.model(menu)
  eq(m.title, "Comfort", "the page's title")
  eq(m.tile.glyph, "heart", "and its tile")
  eq(m.tile.colour[2], 168, "in green")
  eq(m.items[1].h, OptionsView.ROW_H, "page rows are 14 px")
  eq(#m.items, 7, "seven rows a screen")
  local byLabel = {}
  for _, item in ipairs(m.items) do byLabel[item.label] = item end
  local shiny, stat, extras = byLabel["Shiny odds"], byLabel["Stat tags"], byLabel["Extras"]
  eq(shiny.kind, "value", "SHINY ODDS is a value")
  eq(shiny.text, "1/512", "its text")
  check(shiny.changed, "and it is changed")
  eq(stat.kind, "switch", "STAT TAGS is a switch")
  eq(stat.on, false, "off")
  check(stat.changed and stat.hot, "changed, picked")
  eq(extras.on, true, "EXTRAS on")
  check(not extras.changed, "unchanged: no dot")
  eq(m.footer.default, "Default: On", "the footer's default")
  eq(table.concat(m.footer.lines, " "), Options.DESC.statTags, "and the description")
  check(m.more, "more below")
  eq(m.items[1].tile, nil, "no tiles on a page")
end

-- 6. Locked rows (Modes): set at New Game, grey with a lock.
do
  local save = { gleamingOptions = { nuzlocke = true, randomizer = "wild", challenge = "monotype",
    challengeType = "FIRE", starter = "any" } }
  local game = { save = save }
  local rows = Options.groupRows(game, "modes")
  local menu = { view = rows, index = 1, sub = true, game = game, options = {} }
  local m = OptionsView.model(menu)
  eq(m.items[1].kind, "switch", "CASUAL is a switch")
  eq(m.items[2].kind, "switch", "REMATCH is a switch")
  check(m.items[3].kind ~= "locked", "DAY LENGTH changes mid-game (game-clock-plan.md, PR 4)")
  eq(m.items[3].text, "72 min", "Day length: 72 min")
  for k = 4, #m.items do
    eq(m.items[k].kind, "locked", m.items[k].label .. " is locked")
  end
  check(m.more, "TYPE below, a row down now that DAY LENGTH is on the page")
  eq(rows[#rows].key or rows[#rows].id, "gleaming.challengeType", "TYPE is the last row")
  eq(m.items[7].text, "Monotype", "Challenge: Monotype")
end

-- 7. A picked value row, a long label, a long value.
do
  local item = { kind = "value", text = "Party+Box", hot = true }
  check(OptionsView.valueLeft(item) < OptionsView.RIGHT - SmallFont.width("Party+Box"), "the arrows' room")
  local long = { kind = "value", text = "A value far too long for the row's room", label = "A long label" }
  check(SmallFont.width(OptionsView.fitValue(long.text)) <= OptionsView.VALUE_MAX, "a long value is cut")
  local room, x = OptionsView.labelRoom(long, false)
  check(x + room * 8 <= OptionsView.valueLeft(long), "the label stops before the value")
  check(room >= 1, "and keeps some room")
  local function small(label, text, hot)
    return OptionsView.smallLabel({ kind = "link", label = label, text = text, hot = hot }, false)
  end
  check(not small("Suicune", "Not yet"), "a short label in the game's font")
  check(small("Raikou and Entei", "Not yet"), "a long one in the small font")
  check(small("Raikou and Entei", "Not yet", true), "also while picked")
  check(not small(("A label "):rep(9), "Not yet"), "one too long for both is cut and scrolls")
  local plain = { kind = "plain" }
  eq(select(2, OptionsView.labelRoom(plain, true)), OptionsView.TILE_LABEL_X, "Back lines up with the tiled labels")
end

-- 8. The engine's rows: each kind.
do
  local options = { textSpeed = "FAST", musicVol = 4, sfxVol = 7, battleScene = true, frame = 3,
    battleLayout = "og", palette = "" }
  local menu = { options = options, game = {} }
  local textSpeed = { key = "textSpeed", label = "Text speed", values = { "FAST", "MID", "SLOW" },
    display = { FAST = "Fast", MID = "Mid", SLOW = "Slow" }, romDisplay = {} }
  local d = OptionsView.describe(textSpeed, menu)
  eq(d.kind, "value", "TEXT SPEED is a value")
  eq(d.text, "Fast", "from its display")
  eq(d.default, "Mid", "default MID (Save.DEFAULT_OPTIONS)")
  check(d.changed, "changed")
  local music = { key = "musicVol", label = "Music vol", cycle = function() end,
    text = function(o) return tostring(o.musicVol) end }
  d = OptionsView.describe(music, menu)
  eq(d.text, "4", "a text row reads the options")
  eq(d.default, "7", "its default through the same text")
  check(d.changed, "changed from 7")
  local scene = { key = "battleScene", label = "Battle scene", values = { true, false },
    display = { [true] = "On", [false] = "Off" }, romDisplay = {} }
  d = OptionsView.describe(scene, menu)
  eq(d.kind, "switch", "On/Off text: a switch")
  check(d.on and not d.changed, "on, the default")
  local layout = { key = "battleLayout", label = "Battle layout", values = { "og", "wide" },
    display = { og = "OG  ", wide = "Wide" } }
  eq(OptionsView.describe(layout, menu).text, "OG", "the engine's padding trimmed")
  local color = { key = "color", label = "Color", text = function() return "GBC" end, activate = function() end }
  eq(OptionsView.describe(color, menu).kind, "link", "COLOR: a value that A opens")
  local frame = { key = "frame", label = "Frame", cycle = function() end,
    text = function(o) return o.frame == 0 and "Gleaming" or ("Type " .. o.frame) end }
  d = OptionsView.describe(frame, menu)
  eq(d.default, "Gleaming", "FRAME's default is the cart's card")
  check(d.changed, "Type 3 is changed")
  local gen1 = { id = "performance", label = "Performance", value = function() return "Auto" end,
    step = function() end }
  d = OptionsView.describe(gen1, menu)
  eq(d.text, "Auto", "a Gen 1 row reads its value(game)")
  eq(d.default, nil, "no known default")
  eq(OptionsView.describe({ id = "controls", label = "Controls", activate = function() end }, menu).kind, "page",
    "CONTROLS opens a screen")
  eq(OptionsView.describe({ id = "cancel", cancel = true, label = "Back" }, menu).kind, "plain", "Back")
  local broken = { label = "Broken", text = function() error("boom") end }
  eq(OptionsView.describe(broken, menu).text, "?", "a row that errors shows ?")
end

-- 9. Every top-level row the engine has a description for fits; the cart's
-- pages' descriptions are checked in polished_cart_optionpages_test.lua.
for id, desc in pairs(OptionsView.ENGINE_DESC) do
  check(OptionsView.footer(desc).fits, id .. ": the engine row's description fits")
end
do
  local f = OptionsView.footer(("word "):rep(40), "Something")
  check(not f.fits, "a description too long is reported")
  eq(#f.lines, 2, "and cut to two lines")
end

-- 10. The tiles: every drawing 10x10, every engine id known.
for name, rows in pairs(OptionIcons.GLYPHS) do check(OptionIcons.valid(rows), name .. " is 10x10") end
for id in pairs(OptionIcons.ROWS) do
  check(OptionIcons.GLYPHS[OptionIcons.lookup(id).glyph], id .. " has a drawing")
end
eq(OptionIcons.lookup("pipeline:crt").glyph, "brush", "a pipeline row: the brush")
check(OptionsView.isSystem("pipeline:crt"), "and System")
eq(OptionsView.section({ id = "jukebox" }), "Other", "an unknown id is Other")

print(("polished cart options view: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
