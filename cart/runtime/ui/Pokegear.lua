-- Polished's Pokegear: engine/pokegear/pokegear.asm and
-- phone.asm, drawn the way the ROM lays them into VRAM.
--
-- The engine's screen (src/ui/gen2/Pokegear.lua) keeps the state: the cards
-- the player owns, the map cursor, the phone list and its calls, the radio's
-- shows.  This module patches it in three places:
--
--   drawPanel   every card through ui/Gbc.lua from the cache's pokegear_ui:
--               InitPokegearTilemap's '<BLACK>' fill, the card (the
--               radio's RLE tilemap; the clock, phone and AGENDA in pixels
--               over a box, ui/GearHome.lua for the clock; the Johto, Kanto or Orange
--               map), TownMapPals and the map's flips, then the sprites
--               (the map cursor, the day icons); the map card's bar
--               (ui/MapBar.lua) and every card's title bar in place of
--               Crystal's icon strip and its arrow (ui/GearApps.lua) in
--               pixels over the tiles
--   update      Polished's buttons: no strip to page from, so B (and on the
--               clock A, START or SELECT) leaves; on the map the four
--               directions move a free cursor a square at a time
--               (ui/MapCells.lua, docs/dev/pokegear-free-cursor-plan.md),
--               START picks among a square's places, and A flies when the
--               cursor is on a visited flypoint and the party can Fly
--   the map     the Orange islands, their limits and the hidden Navel Rock
--               and Faraway Island (SkipHiddenOrangeIslandsUp/Down), and
--               Polished's Flypoints table for the Fly screen (_FlyMap),
--               drawn in the map card's layout with a title and a ring on
--               every place (docs/dev/last-screens-plan.md)
--
-- VRAM, as Pokegear_LoadGFX leaves it:
--   BG $00-$44   TownMapGFX (69 tiles)
--   BG $50-$75   PokegearGFX (38 tiles)
--   BG $80-$ff   the font; '<BLACK>' $f7 is its solid tile, the textbox
--                frame the options' one at $f8
--   OBJ $00-$0c  PokegearSpritesGFX: the arrow $00-$03, the cursor $04-$07,
--                the knob $08, the Fly sign $09-$0c
-- The player's icon (OBJ $10-$17, GetPlayerIcon) and the Fly screen's mon
-- (TownMapMon) are the engine's sprites, drawn over the screen in the ROM's
-- OBJ palettes.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local Gbc = require((MODULE:gsub("Pokegear$", "Gbc")))
local MapCells = require((MODULE:gsub("Pokegear$", "MapCells")))

local PG = {}

PG.BLACK, PG.SPACE = 0xf7, 0x7f
PG.FRAME = 0xf8
PG.W, PG.H = 20, 18

-- The strip's icons are gone (docs/dev/pokegear-app-plan.md): a title
-- bar in pixels (ui/GearApps.lua) takes the first two rows.  AGENDA's icon
-- (the cart's, ui/Agenda.lua) stays loaded at BG $45 for its neighbours.
PG.AGENDA_TILE = 0x45
PG.DAY_ICON_TILE = 0x20
PG.DAY_ICON_COUNT = 10
-- The daytime of the object palettes the Pokegear's own sprites take (the
-- phone's contacts and team icons, the Fly cursor's mon): always DAY, since
-- the clock's NITE and EVE sets are for the map, not a menu.
PG.MENU_DAYTIME = "DAY"
PG.ARROW_UPDOWN = 0x44
-- TownMapBubble's corners.
PG.BUBBLE = { 0x40, 0x41, 0x42, 0x43 }
-- .PlacePhoneBars.
PG.BARS = { 0x68, 0x69, 0x6a, 0x6b }
-- PokegearPhoneContactSubmenu's two menus: the string's coordinates, the
-- rows, the entries.
PG.SUBMENUS = {
  callDeleteCancel = { x = 10, y = 6, entries = { "Call", "Delete", "Cancel" } },
  callCancel = { x = 10, y = 8, entries = { "Call", "Cancel" } },
}

-- The landmark ids the region rules compare against
-- (constants/landmark_constants.asm): looked up by name in landmarks.lua.
PG.MARKS = { "NEW_BARK_TOWN", "SILVER_CAVE", "PALLET_TOWN", "ROUTE_27", "ROUTE_28",
  "SHAMOUTI_ISLAND", "NAVEL_ROCK", "FARAWAY_ISLAND" }

-- ------------------------------------------------------------ rules

-- PokegearMap_CheckRegion over the player's landmark index.
function PG.region(index, marks)
  index = index or 0
  if marks.SHAMOUTI_ISLAND and index >= marks.SHAMOUTI_ISLAND then return "orange" end
  if marks.PALLET_TOWN and index >= marks.PALLET_TOWN then return "kanto" end
  return "johto"
end

-- Whether the Hall of Fame has been entered: the engine's record
-- (save.hallOfFame).  Nothing ever writes save.flags.HALL_OF_FAME, so
-- reading only that kept Kanto's map at Indigo Plateau's corner after the
-- League, and Fly could not reach any Kanto city (gpicart, 2026-12-02).
function PG.hofEntered(save)
  if type(save) ~= "table" then return false end
  if type(save.flags) == "table" and save.flags.HALL_OF_FAME == true then return true end
  local ok, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
  return ok and type(HallOfFame) == "table" and HallOfFame.hasEntered ~= nil
    and HallOfFame.hasEntered(save) and true or false
end

-- TownMap_Get*LandmarkLimits: d (the last) and e (the first).
function PG.limits(region, marks, hallOfFame)
  if region == "orange" then return marks.FARAWAY_ISLAND, marks.SHAMOUTI_ISLAND end
  if region == "kanto" then
    return marks.ROUTE_28, hallOfFame and marks.PALLET_TOWN or marks.ROUTE_27
  end
  return marks.SILVER_CAVE, marks.NEW_BARK_TOWN
end

-- .DPad with SkipHiddenOrangeIslandsUp/Down.  `visited(name)` answers
-- EVENT_VISITED_NAVEL_ROCK and EVENT_VISITED_FARAWAY_ISLAND.
function PG.step(cursor, delta, region, marks, hallOfFame, visited)
  local last, first = PG.limits(region, marks, hallOfFame)
  local function hidden(name) return cursor == marks[name] and not visited(name) end
  if delta > 0 then
    if cursor >= last then cursor = first - 1 end
    cursor = cursor + 1
    if hidden("NAVEL_ROCK") then cursor = cursor + 1 end
    if hidden("FARAWAY_ISLAND") then cursor = cursor + 1 end
    if marks.FARAWAY_ISLAND and cursor == marks.FARAWAY_ISLAND + 1 then cursor = marks.SHAMOUTI_ISLAND end
  else
    if cursor == first then cursor = last + 1 end
    cursor = cursor - 1
    if hidden("FARAWAY_ISLAND") then cursor = cursor - 1 end
    if hidden("NAVEL_ROCK") then cursor = cursor - 1 end
  end
  return cursor
end

-- The free cursor (docs/dev/pokegear-free-cursor-plan.md): one square in a
-- direction, held at the map's edges, the pick back on the first place.
function PG.moveCell(cell, dx, dy)
  local x = math.max(0, math.min(MapCells.W - 1, (cell and cell.x or 0) + (dx or 0)))
  local y = math.max(0, math.min(MapCells.H - 1, (cell and cell.y or 0) + (dy or 0)))
  return { x = x, y = y, pick = 1 }
end

-- A held direction: a step on the press (frame 0), the next after
-- PG.REPEAT_DELAY frames, then one every PG.REPEAT_EVERY.
PG.REPEAT_DELAY, PG.REPEAT_EVERY = 16, 4
function PG.repeatStep(frames)
  if frames == 0 then return true end
  return frames >= PG.REPEAT_DELAY and (frames - PG.REPEAT_DELAY) % PG.REPEAT_EVERY == 0
end

-- The direction the cursor takes this frame and the hold's frame count.
-- `pressed(btn)` and `down(btn)` the input's; `hold` the last answer
-- ({ dir, frames }) or nil.  Answers dx, dy (0, 0 for no step) and the hold.
PG.DIRECTIONS = { { "up", 0, -1 }, { "down", 0, 1 }, { "left", -1, 0 }, { "right", 1, 0 } }
function PG.heldStep(pressed, down, hold)
  for _, d in ipairs(PG.DIRECTIONS) do
    if pressed(d[1]) then return d[2], d[3], { dir = d[1], frames = 0 } end
  end
  if hold and down(hold.dir) then
    local frames = hold.frames + 1
    for _, d in ipairs(PG.DIRECTIONS) do
      if d[1] == hold.dir and PG.repeatStep(frames) then return d[2], d[3], { dir = d[1], frames = frames } end
    end
    return 0, 0, { dir = hold.dir, frames = frames }
  end
  return 0, 0, nil
end

-- PrintHoursMins as the game shows it: "hh:mm", 24-hour, a space before
-- one digit.
function PG.hoursMins(hour, minute)
  return ("%2d:%02d"):format(hour, minute)
end

-- ------------------------------------------------------------ layout

local function textbox(screen, x, y, rows, cols)
  local bg = "bg"
  screen:put(bg, x, y, PG.FRAME)
  screen:fill(bg, x + 1, y, cols, 1, PG.FRAME + 1)
  screen:put(bg, x + cols + 1, y, PG.FRAME + 2)
  screen:fill(bg, x, y + 1, 1, rows, PG.FRAME + 3)
  screen:fill(bg, x + 1, y + 1, cols, rows, PG.SPACE)
  screen:fill(bg, x + cols + 1, y + 1, 1, rows, PG.FRAME + 4)
  screen:put(bg, x, y + rows + 1, PG.FRAME + 5)
  screen:fill(bg, x + 1, y + rows + 1, cols, 1, PG.FRAME + 6)
  screen:put(bg, x + cols + 1, y + rows + 1, PG.FRAME + 7)
end
PG.textbox = textbox

-- PrintText's two lines in the bottom box.
local function boxText(screen, text)
  local line = 14
  for part in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
    if line <= 16 and part ~= "" then screen:print("bg", 1, line, part) end
    line = line + 2
  end
end

-- FillOrangeMap: Faraway Island is sea ($0a) until it was visited.
-- `dy` the map card's shift in tiles (PG.MAP_DY / 8), 0 on the Fly screen.
local function hideFaraway(screen, dy)
  for _, cell in ipairs({ { 1, 12 }, { 2, 12 }, { 3, 12 }, { 4, 12 }, { 5, 12 }, { 5, 13 },
      { 2, 14 }, { 3, 14 }, { 5, 14 }, { 2, 15 }, { 3, 15 }, { 5, 15 }, { 5, 16 } }) do
    screen:put("bg", cell[1], cell[2] + (dy or 0), 0x0a)
  end
end

-- The clock card as the gear's home (docs/dev/pokegear-clock-plan.md):
-- the phone's box (tile rows 3 to 17) and nothing else on the tile layer;
-- the sky, the bar, the clock and the counts in pixels over it
-- (ui/GearHome.lua, drawn by drawPanel).
local function clockCard(screen)
  local box = PG.PHONE_BOX
  textbox(screen, box[1], box[2], box[3], box[4])
end

-- The map card (docs/dev/pokegear-map-radio-plan.md): the town map's
-- inside (tile rows 3 to 16, columns 1 to 18) one row higher, black where
-- its thick frame was, the bar's two rows white; the thin line round it,
-- the bar and the region's name are drawn in pixels (ui/MapBar.lua).
-- Everything placed on the map (the cursor, the player, the day icons)
-- moves with it by PG.MAP_DY.
PG.MAP_DY = -8
PG.MAP_ROWS = { first = 3, last = 16 }
PG.MAP_COLS = { first = 1, last = 18 }

-- The map's cells (tiles or flips) moved for the card: cell (x, y) of the
-- bin at (x, y + dy), only the inside; 0 elsewhere.
function PG.shiftMap(map, dy)
  local out = {}
  for i = 1, PG.W * PG.H do out[i] = 0 end
  for y = PG.MAP_ROWS.first, PG.MAP_ROWS.last do
    for x = PG.MAP_COLS.first, PG.MAP_COLS.last do
      out[(y + dy) * PG.W + x + 1] = (map and map[y * PG.W + x + 1]) or 0
    end
  end
  return out
end
local shifted = setmetatable({}, { __mode = "k" })
local function shiftedMap(map)
  if not map then return nil end
  shifted[map] = shifted[map] or PG.shiftMap(map, PG.MAP_DY / 8)
  return shifted[map]
end

local function mapCard(screen, ui, view)
  local dy = PG.MAP_DY / 8
  local map = ui.maps[view.region]
  for y = PG.MAP_ROWS.first, PG.MAP_ROWS.last do
    for x = PG.MAP_COLS.first, PG.MAP_COLS.last do
      local b = (map and map[y * PG.W + x + 1]) or 0
      screen:put("bg", x, y + dy, b % 0x40)
    end
  end
  if view.region == "orange" and not view.farawayVisited then hideFaraway(screen, dy) end
  screen:fill("bg", 0, PG.MAP_ROWS.last + dy + 1, PG.W, PG.H - (PG.MAP_ROWS.last + dy + 1), PG.SPACE)
end

-- The phone card (docs/dev/pokegear-phone-plan.md): one box under
-- the strip and its arrow (tile rows 3 to 17), the signal bars beside the strip, the list in pixels over the
-- box (ui/PhoneList.lua, drawn by drawPanel), ▲ and ▼ on the box's right
-- edge, and the text box only while a call is up.
PG.PHONE_BOX = { 0, 3, 13, 18 }
PG.CALL_BOX = { 0, 12, 4, 18 }

local function phoneCard(screen, _, view)
  local box = PG.PHONE_BOX
  textbox(screen, box[1], box[2], box[3], box[4])
  local b = PG.BARS
  screen:put("bg", 17, 0, b[1])
  screen:put("bg", 18, 0, b[2])
  screen:put("bg", 17, 1, b[3])
  if view.phone and view.phone.service then screen:put("bg", 18, 1, b[4]) end
  local phone = view.phone or {}
  if phone.info then return end
  if (phone.scroll or 0) > 0 then screen:print("bg", 19, 4, "▲") end
  if (phone.scroll or 0) + #(phone.rows or {}) < (phone.count or 0) then screen:print("bg", 19, 16, "▼") end
  if phone.call then
    local c = PG.CALL_BOX
    textbox(screen, c[1], c[2], c[3], c[4])
    boxText(screen, view.boxText)
  end
  local menu = phone.submenu and PG.SUBMENUS[phone.submenu]
  if menu then
    textbox(screen, menu.x - 1, menu.y - 2, #menu.entries * 2, 8)
    for i, label in ipairs(menu.entries) do
      screen:print("bg", menu.x + 1, menu.y + (i - 1) * 2, label)
    end
    screen:print("bg", menu.x, menu.y + (phone.submenuCursor or 0) * 2, "▶")
  end
end

-- The tile boxes drawn again over the pixel list: the call's, the menu's.
function PG.phoneOverlays(phone)
  local out = {}
  if phone and phone.call then
    local c = PG.CALL_BOX
    out[#out + 1] = { c[1], c[2], c[4] + 2, c[3] + 2 }
  end
  local menu = phone and phone.submenu and PG.SUBMENUS[phone.submenu]
  if menu then out[#out + 1] = { menu.x - 1, menu.y - 2, 10, #menu.entries * 2 + 2 } end
  return out
end

-- The AGENDA card (docs/dev/pokegear-agenda-plan.md): the phone's box
-- (tile rows 3 to 17), the head and the rows in pixels over it
-- (ui/AgendaList.lua, drawn by drawPanel), ▲ and ▼ on the box's right edge.
local function agendaCard(screen, view)
  local box = PG.PHONE_BOX
  textbox(screen, box[1], box[2], box[3], box[4])
  local a = view.agendaView or {}
  if (a.scroll or 0) > 0 then screen:print("bg", 19, a.week and 8 or 6, "▲") end
  if (a.scroll or 0) + #(a.lines or a.rows or {}) < (a.count or 0) then screen:print("bg", 19, 16, "▼") end
end

-- The radio card (docs/dev/pokegear-map-radio-plan.md): a box for the
-- dial (tile rows 3 to 11), drawn in pixels over it (ui/RadioDial.lua),
-- and the text box with the show's two lines as before.
PG.DIAL_BOX = { 0, 3, 7, 18 }

local function radioCard(screen, _, view)
  local d = PG.DIAL_BOX
  textbox(screen, d[1], d[2], d[3], d[4])
  textbox(screen, 0, 12, 4, 18)
  local radio = view.radio or {}
  if radio.top and radio.top ~= "" then screen:print("bg", 1, 14, radio.top) end
  if radio.bottom and radio.bottom ~= "" then screen:print("bg", 1, 16, radio.bottom) end
end

-- TownMapPals, then TownMapFlips for a map.
local function attributes(screen, ui, flips)
  for y = 0, PG.H - 1 do
    for x = 0, PG.W - 1 do
      local tile = screen:tile("bg", x, y)
      local attr = 0
      if tile < 0x40 then attr = ui.palMap[tile + 1] or 0 end
      if flips then
        local raw = flips[y * PG.W + x + 1] or 0
        attr = attr + math.floor(raw / 0x40) % 4 * 0x20
      end
      screen:attr("bg", x, y, attr)
    end
  end
end

-- A 2x2 sprite of .OAMData_RedWalk's shape at anim (y, x), OAM space.
local function twoByTwo(screen, slot, y, x, tile, attr)
  screen:sprite(slot, y - 8, x - 8, tile, attr)
  screen:sprite(slot + 1, y - 8, x, tile + 1, attr)
  screen:sprite(slot + 2, y, x - 8, tile + 2, attr)
  screen:sprite(slot + 3, y, x, tile + 3, attr)
end

function PG.palettes(ui, screen, gender)
  for i = 0, 7 do
    if ui.bgPals[i + 1] then screen.bgPals[i] = ui.bgPals[i + 1] end
  end
  local interface = ui.interface and ui.interface[gender]
  if interface then screen.bgPals[0] = interface end
  for i = 0, 3 do
    if ui.obPals[i + 1] then screen.obPals[i] = ui.obPals[i + 1] end
  end
end

function PG.loadVram(screen)
  screen:load(0, 0x00, "townmap", 0, 69)
  screen:load(0, 0x50, "gear", 0, 38)
  screen:load(0, 0x80, "font", 0, 128)
  screen:load(0, PG.FRAME, "frame", 0, 8)
  screen:loadObj(0, 0x00, "sprites", 0, 13)
  screen:load(0, PG.AGENDA_TILE, "agenda", 0, 4)
  -- The map's day icons (ui/DayIcons.lua).
  screen:loadObj(0, PG.DAY_ICON_TILE, "dayicons", 0, PG.DAY_ICON_COUNT)
end

-- The map's day icons from OAM `slot` on; the "Today" panel hides the
-- ones under it.
local function dayIconSprites(screen, view, slot)
  for i, pal in pairs(view.iconPals or {}) do screen.obPals[i] = pal end
  local box = view.todayBox
  for _, icon in ipairs(view.icons) do
    if slot > 39 then break end
    local y = icon.y + PG.MAP_DY
    local under = box and icon.x + 7 >= box[1] and icon.x <= box[3] and y + 7 >= box[2] and y <= box[4]
    if not under then
      screen:sprite(slot, y + 16, icon.x + 8, icon.tile, icon.pal or 0)
      slot = slot + 1
    end
  end
end

-- The whole screen for a view of the engine's state (PG.view).  Plain Lua.
function PG.layout(ui, view, screen)
  screen = screen or Gbc.new()
  screen:reset()
  screen.windowOn = false
  if view.charmap then screen:setCharmap(view.charmap) end
  PG.loadVram(screen)
  PG.palettes(ui, screen, view.gender)
  screen:fill("bg", 0, 0, PG.W, PG.H, PG.BLACK)
  local flips
  if view.fly then
    -- The map card's layout (docs/dev/last-screens-plan.md, Fly): the
    -- shifted map, the frame, the bar and the title in pixels.
    mapCard(screen, ui, view)
    flips = shiftedMap(ui.maps[view.region])
  else
    local card = view.card
    if card == "map" then
      mapCard(screen, ui, view)
      flips = shiftedMap(ui.maps[view.region])
    elseif card == "phone" then
      phoneCard(screen, ui, view)
    elseif card == "radio" then
      radioCard(screen, ui, view)
    elseif card == "agenda" then
      agendaCard(screen, view)
    else
      clockCard(screen)
    end
    -- The first two rows stay black: the title bar is drawn over them in
    -- pixels (ui/GearApps.lua).
  end
  attributes(screen, ui, flips)

  -- The sprites, in the order the ROM's anims take their OAM.
  local slot = 0
  -- The cursor; the Fly sign is the bar's wing now (ui/MapBar.lua).
  if view.card == "map" and not view.fly and view.cursor then
    twoByTwo(screen, slot, view.cursor.y + 16 + PG.MAP_DY, view.cursor.x + 8, 0x04, 0)
    slot = slot + 4
  end
  -- The day icons, under the cursor.
  if (view.card == "map" or view.fly) and view.icons then dayIconSprites(screen, view, slot) end
  return screen
end

-- A string that changes whenever the tilemap, the attributes or the sprites
-- do, so the screen only redraws its canvases then.
function PG.signature(screen)
  local parts = {}
  for y = 0, PG.H - 1 do
    local t, a = screen.bg.t[y], screen.bg.a[y]
    for x = 0, PG.W - 1 do parts[#parts + 1] = string.char(t[x] % 256, a[x] % 256) end
  end
  return table.concat(parts)
end

-- ------------------------------------------------------------ the engine's state

local function playerIndex(gear)
  local current = gear:playerLandmark()
  return current and current.index or 0
end

-- The numbers the phone card lists: the save's book with its holes taken
-- out first (in place, keeping the order; the engine's Delete counts slots
-- by the row), then the `phone.contact_list` hook's list without its
-- empty slots.
function PG.phoneNumbers(gear)
  local Phone = require("src.core.gen2.Phone")
  local PhoneBook = require((MODULE:gsub("ui%.Pokegear$", "PhoneBook")))
  if gear.save then
    local st = Phone.state(gear.save)
    local held = PhoneBook.compact(st.list)
    for slot = 1, Phone.CONTACT_LIST_SIZE do st.list[slot] = held[slot] or 0 end
  end
  return PhoneBook.compact(gear:phoneList())
end

function PG.phoneClamp(gear, count)
  local PhoneBook = require((MODULE:gsub("ui%.Pokegear$", "PhoneBook")))
  return PhoneBook.clamp(gear.phoneCursor, gear.phoneScroll, count)
end

-- What PG.layout draws, read off the engine's screen.
function PG.view(state, gear)
  local view = { charmap = state.charmap, gender = state.gender(gear.save) }
  view.cards = {}
  for _, card in ipairs(gear.cards or {}) do view.cards[#view.cards + 1] = card.id end
  local card = gear:card()
  view.card = card and card.id or "clock"
  view.fly = gear.fly ~= nil
  view.region = gear.polishedRegion and gear:polishedRegion() or "johto"
  if gear.fly and gear.flyRegion then view.region = gear.flyRegion end
  -- Super Fly on the map card: START showed another region.
  if not gear.fly and gear.mapRegion then view.region = gear.mapRegion end
  view.farawayVisited = state.visited(gear, "FARAWAY_ISLAND")
  if view.card == "map" or view.fly then
    local mark = gear:mapLandmark()
    view.cursorName = mark and (mark.plate or mark.name) or ""
    if mark then view.cursor = { x = mark.x, y = mark.y } end
    -- The map card's free cursor sits on its square, named or not; a
    -- square with several places says which one ("1/3").
    local cell = state.cell and state.cell(gear)
    if cell then
      local cx, cy = MapCells.centre(cell.x, cell.y)
      view.cursor = { x = cx, y = cy }
      local keys = state.cellKeys(gear, cell)
      -- On Fly a square picks its flypoint itself (state.flyPick): no "1/3".
      if #keys > 1 and not view.fly then view.stack = { index = cell.pick, count = #keys } end
    end
    -- Super Fly on the map card: the region START goes to, when START is
    -- not picking among a square's places.
    if not view.fly and not view.stack and state.mapNext then view.mapNext = state.mapNext(gear) end
    view.flySign = (not view.fly) and state.flyHere(gear) ~= nil
    if state.dayIcons then
      view.icons, view.iconPals, view.dayMarks = state.dayIcons(gear, view.region)
    end
    -- The landmark's completion marks (MapMarks.lua).
    if mark and state.marks then
      local ok, rows, counts = pcall(state.marks, gear, mark.index)
      if ok then view.marks, view.counts = rows, counts end
    end
    -- The bar under the map (ui/MapBar.lua).
    local DayIcons = require((MODULE:gsub("Pokegear$", "DayIcons")))
    local MapBar = require((MODULE:gsub("Pokegear$", "MapBar")))
    view.events = mark and DayIcons.at(view.dayMarks, mark.index) or {}
    view.bar = MapBar.view(view.cursorName, view.events, view.counts, view.flySign, view.stack)
    if view.fly then
      -- Fly's title and its rings (docs/dev/last-screens-plan.md).
      -- docs/dev/pokegear-free-cursor-plan.md, PR 2: "A Fly" only over a
      -- ring, the ring under the cursor brighter, the title the region's.
      local _, here = gear:flyRow()
      view.bar.flyHint = here ~= nil
      view.title = MapBar.title(view.region, state.flyNext and state.flyNext(gear) or nil)
      view.rings = MapBar.rings(gear.fly, (gear.landmarks or {}).landmarks, here, PG.MAP_DY)
    else
      -- SELECT's "Today" panel (ui/MapToday.lua).
      if gear.mapToday then
        local MapToday = require((MODULE:gsub("Pokegear$", "MapToday")))
        view.today = MapToday.view(gear.mapToday)
        view.todayBox = { MapToday.box(view.today) }
      end
    end
  end
  if view.card == "clock" then
    local hour, minute, weekday = gear:clockParts()
    view.clock = { hour = hour, minute = minute, weekday = (weekday - 1) % 7,
      daytime = state.daytime(hour) }
    if state.home then view.home = state.home(gear, view.clock, view.region) end
  elseif view.card == "phone" then
    local list = PG.phoneNumbers(gear)
    local PhoneList = require((MODULE:gsub("Pokegear$", "PhoneList")))
    gear.phoneCursor, gear.phoneScroll = PG.phoneClamp(gear, #list)
    local Phone = require("src.core.gen2.Phone")
    view.phone = { rows = PhoneList.rows(list, gear.phoneScroll, function(id)
        return state.phoneInfo and state.phoneInfo(gear, id) or nil
      end), count = #list, scroll = gear.phoneScroll, cursor = gear.phoneCursor,
      submenu = gear.phoneSubmenu, submenuCursor = gear.phoneSubmenuCursor,
      call = gear.call ~= nil, service = Phone.mapHasService(gear:phoneContext()) }
    if gear.phoneInfo and Phone.CONTACTS[gear.phoneInfo] and state.phoneInfo then
      local facts = state.phoneInfo(gear, gear.phoneInfo)
      local PhoneInfo = require((MODULE:gsub("Pokegear$", "PhoneInfo")))
      view.phone.info = { id = gear.phoneInfo, facts = facts, page = PhoneInfo.page(facts) }
    else
      gear.phoneInfo = nil
    end
    if gear.call then
      view.boxText = gear.call.text or state.text("_GearEllipseText")
    end
  elseif view.card == "agenda" then
    local hour, minute, weekday = gear:clockParts()
    local page = state.agenda and state.agenda(gear, hour, minute, (weekday - 1) % 7, gear.agendaPage) or {}
    local Agenda = require((MODULE:gsub("Pokegear$", "Agenda")))
    local AgendaList = require((MODULE:gsub("Pokegear$", "AgendaList")))
    local week = page.week
    local rows = week and week.lines or page.rows or {}
    local visible = week and AgendaList.WEEK_ROWS or AgendaList.ROWS
    gear.agendaCursor, gear.agendaScroll = Agenda.bound(#rows, gear.agendaCursor, gear.agendaScroll, visible)
    gear.agendaRows = rows
    -- The rows' one-line form, for the drivers and the log.
    view.agenda = {}
    for i, r in ipairs(rows) do
      view.agenda[i] = week and (r.title .. ((r.detail or "") ~= "" and (": " .. r.detail) or "")) or Agenda.text(r)
    end
    view.agendaView = { head = page.head, rows = not week and AgendaList.rows(rows, gear.agendaScroll) or nil,
      count = #rows, scroll = gear.agendaScroll, cursor = gear.agendaCursor - gear.agendaScroll, filter = page.filter,
      page = gear.agendaPage or 1, pages = Agenda.PAGES, week = week,
      lines = week and AgendaList.weekLines(rows, gear.agendaScroll) or nil }
  elseif view.card == "radio" then
    gear:ensureTuned()
    local station = gear:currentStation()
    local radio = gear.radio
    view.radio = { knob = gear.tuningKnob or 0,
      name = (radio and radio.stationName) or (station and station.station and station.name) or "",
      top = radio and station and station.station and radio.top or "",
      bottom = radio and station and station.station and radio.bottom or "" }
    -- The cart's stations print the song and the A line.
    if station and station.cart and state.stationLines then
      view.radio.top, view.radio.bottom = state.stationLines(gear)
    end
    -- The dial (ui/RadioDial.lua).
    local RadioDial = require((MODULE:gsub("Pokegear$", "RadioDial")))
    view.radio.dial = RadioDial.view(gear:stations(), gear.tuningKnob or 0)
  end
  return view
end

-- ------------------------------------------------------------ Polished's flypoints

-- data/maps/flypoints.asm from the cache, as FieldMoves.FLYPOINTS rows: the
-- landmark and spawn keys, and the spawn's ENGINE_FLYPOINT_* flag (the id the
-- map scripts' `setflag` writes).  data/events/engine_flags.asm lists one
-- flag per spawn, in spawn order, but SPAWN_FAST_SHIP has none, so the
-- Orange Islands' flags are one behind their spawns: the flag is found by
-- its name, never as PLAYERS_HOUSE + spawn (which gave Shamouti Valencia's).
PG.FLYPOINT_FLAG_NAMES = {
  SPAWN_HOME = "ENGINE_FLYPOINT_PLAYERS_HOUSE",
  SPAWN_INDIGO = "ENGINE_FLYPOINT_INDIGO_PLATEAU",
  SPAWN_SNOWTOP = "ENGINE_FLYPOINT_SNOWTOP_MOUNTAIN",
  SPAWN_MT_SILVER = "ENGINE_FLYPOINT_SILVER_CAVE",
}

function PG.flypointFlagName(spawn)
  return PG.FLYPOINT_FLAG_NAMES[spawn] or ("ENGINE_FLYPOINT_" .. spawn:gsub("^SPAWN_", ""))
end

function PG.flypoints(ui, landmarks, engineFlagOrder)
  local byIndex, spawnByIndex = {}, {}
  for key, entry in pairs(landmarks.landmarks or {}) do byIndex[entry.index] = key end
  for key, entry in pairs(landmarks.spawns or {}) do spawnByIndex[entry.index] = key end
  local flagByName = {}
  for i, name in pairs(engineFlagOrder or {}) do flagByName[name] = i - 1 end
  local rows = {}
  for _, fp in ipairs(ui.flypoints or {}) do
    local landmark, spawn = byIndex[fp.landmark], spawnByIndex[fp.spawn]
    local name = spawn and PG.flypointFlagName(spawn)
    local flag = name and flagByName[name]
    if landmark and spawn and flag then
      rows[#rows + 1] = { landmark = landmark, spawn = spawn, flag = flag,
        name = name, landmarkIndex = fp.landmark }
    end
  end
  return rows
end

-- FlyMap's three halves: Johto from New Bark to Silver Cave, Kanto from
-- Pallet to Indigo Plateau (only once Indigo Plateau was visited; Johto's
-- otherwise), the Orange Islands from Shamouti to Navel Rock.
function PG.flyRange(rows, region, marks, visitedIndigo)
  local kanto, orange = #rows + 1, #rows + 1
  for i = #rows, 1, -1 do
    local index = rows[i].landmarkIndex
    if marks.SHAMOUTI_ISLAND and index >= marks.SHAMOUTI_ISLAND then orange = i end
    if marks.PALLET_TOWN and index >= marks.PALLET_TOWN and index < (marks.SHAMOUTI_ISLAND or 1e9) then kanto = i end
  end
  if region == "orange" then return orange, #rows, "orange" end
  if region == "kanto" and visitedIndigo then return kanto, orange - 1, "kanto" end
  return 1, kanto - 1, "johto"
end

-- ------------------------------------------------------------ Super Fly

-- Super Fly (docs/dev/super-fly-plan.md): Amelia's win sets
-- save.gleamingSuperFly, and START on the Fly screen goes to the next
-- region in this order that has a visited flypoint.
PG.SUPER_FLY = "gleamingSuperFly"
PG.FLY_ORDER = { "johto", "kanto", "orange" }

function PG.hasSuperFly(save)
  return type(save) == "table" and save[PG.SUPER_FLY] == true
end

-- The region after `current` for which `has(region)` is true, or nil
-- (only `current` has one).
function PG.nextFlyRegion(current, has)
  local at = 1
  for i, r in ipairs(PG.FLY_ORDER) do
    if r == current then at = i end
  end
  for k = 1, #PG.FLY_ORDER - 1 do
    local r = PG.FLY_ORDER[(at - 1 + k) % #PG.FLY_ORDER + 1]
    if has(r) then return r end
  end
  return nil
end

-- Super Fly's other way across (gpicart, 2026-12-02): a fresh press against
-- the map's edge toward a region goes to it, as the regions lie: Kanto
-- east of Johto, the Orange Islands south of Kanto.
PG.EDGE_REGIONS = {
  johto = { right = "kanto" },
  kanto = { left = "johto", down = "orange" },
  orange = { up = "kanto" },
}
function PG.edgeRegion(region, dx, dy)
  local dir = (dx > 0 and "right") or (dx < 0 and "left") or (dy > 0 and "down") or (dy < 0 and "up") or nil
  local t = PG.EDGE_REGIONS[region or ""]
  return dir and t and t[dir] or nil
end
-- The square the cursor enters `region` on: the far edge from the one it
-- was pushed against, on the same row or column.
function PG.edgeEntry(cell, dx, dy)
  local x, y = cell.x, cell.y
  if dx > 0 then x = 0 elseif dx < 0 then x = MapCells.W - 1 end
  if dy > 0 then y = 0 elseif dy < 0 then y = MapCells.H - 1 end
  return { x = x, y = y, pick = 1 }
end

-- ------------------------------------------------------------ apply

-- PG.apply's flypoints and Fly from the map.
function PG.applyFly(K)
  local ui, landmarks, constants, FieldMoves, World = K.ui, K.landmarks, K.constants, K.FieldMoves, K.World
  local marks, state, Log = K.marks, K.state, K.Log
  -- Polished's Flypoints.
  local rows = PG.flypoints(ui, landmarks, constants.engineFlagOrder)
  if #rows > 0 then
    FieldMoves.FLYPOINTS = rows
    -- gen1recomp v0.4.2 rebinds FLYPOINTS from data.gen2Landmarks.flypoints
    -- (the `fly_points` registry) on every map load; Polished's three halves
    -- are not that registry's two regions, so the cart's rows stay.
    if FieldMoves.bindFlypoints then
      local bindFlypoints = Patch.original(FieldMoves, "bindFlypoints")
      Patch.wrap(FieldMoves, "bindFlypoints", function(...)
        bindFlypoints(...)
        FieldMoves.FLYPOINTS = rows
        return rows
      end)
    end
    local bySpawn = {}
    for _, row in ipairs(rows) do bySpawn[row.spawn] = row end
    -- A Polished flypoint is visited when its ENGINE_FLYPOINT_* flag is set,
    -- and only then.  The engine's own answer must not be asked for these:
    -- it reads the flag numbers of Crystal's registry, which in Polished's
    -- order are other flypoints (Crystal's Ecruteak is Polished's New Bark),
    -- so visiting New Bark offered Ecruteak (gpicart's playtest, 2026-11-18).
    local hasVisitedSpawn = Patch.original(FieldMoves, "hasVisitedSpawn")
    Patch.wrap(FieldMoves, "hasVisitedSpawn", function(save, spawn, ...)
      local row = bySpawn[spawn]
      if row then
        local engine = type(save) == "table" and save.engineFlags
        return type(engine) == "table" and engine[row.flag] == true
      end
      return hasVisitedSpawn(save, spawn, ...)
    end)
    Patch.replace(FieldMoves, "flyPoints", function(save, lm, region)
      local first, last, shown = PG.flyRange(rows, region, marks, FieldMoves.hasVisitedSpawn(save, "SPAWN_INDIGO"))
      local out = {}
      local entries = lm and lm.landmarks
      for i = first, last do
        local row = rows[i]
        if FieldMoves.hasVisitedSpawn(save, row.spawn) then
          local entry = entries and entries[row.landmark]
          out[#out + 1] = { landmark = row.landmark, spawn = row.spawn,
            index = entry and entry.index or row.landmarkIndex,
            name = entry and entry.name or row.landmark }
        end
      end
      return out, shown
    end)
    Patch.replace(World, "flyPoints", function(self)
      local id = self.currentLandmarkId and self:currentLandmarkId()
      local entry = id and (self.landmarks or {}).landmarks and self.landmarks.landmarks[id]
      return FieldMoves.flyPoints(self.game and self.game.save, self.landmarks,
        PG.region(entry and entry.index, marks))
    end)
  end
  state.rows = rows

  -- Super Fly: a region's visited flypoints, as FieldMoves.flyPoints gives
  -- them to the Fly screen; none when that region's half is not shown
  -- (Kanto before Indigo Plateau).
  function state.flyRows(gear, region)
    local out, shown = FieldMoves.flyPoints(gear.save, gear.landmarks, region)
    if shown ~= region then return {} end
    return out or {}
  end
  -- The region START goes to on this Fly screen, or nil.
  function state.flyNext(gear)
    if not (gear.fly and PG.hasSuperFly(gear.save)) then return nil end
    return PG.nextFlyRegion(gear.flyRegion or "johto", function(r) return #state.flyRows(gear, r) > 0 end)
  end
  -- The same on the Pokegear's map card (gpicart, 2026-12-02): the region
  -- START shows next, or nil.  The card opens on the player's region;
  -- gear.mapRegion is the one START moved it to.
  function state.mapNext(gear)
    if gear.fly or not PG.hasSuperFly(gear.save) then return nil end
    local shown = gear.mapRegion or gear:polishedRegion()
    return PG.nextFlyRegion(shown, function(r) return #state.flyRows(gear, r) > 0 end)
  end
  -- START on the map card: that region, the cursor on the player's square
  -- (back home) or the region's first visited flypoint.
  function state.mapSwitch(gear)
    local r = state.mapNext(gear)
    if not r then return false end
    gear.mapRegion = (r ~= gear:polishedRegion()) and r or nil
    gear.mapCell, gear.mapToday = nil, nil
    if Log then Log.say("pokegear: Super Fly, the map shows %s", r) end
    return true
  end
  -- A fresh press against the edge, on the map card or the Fly screen:
  -- the region that way, if Super Fly offers it (a visited flypoint), the
  -- cursor coming in from the facing edge.  Answers whether it went.
  function state.edgeSwitch(gear, cell, dx, dy)
    if not PG.hasSuperFly(gear.save) then return false end
    local r = PG.edgeRegion(state.cellRegion(gear), dx, dy)
    if not r then return false end
    local offered = state.flyRows(gear, r)
    if #offered == 0 then return false end
    if gear.fly then
      gear.fly, gear.flyRegion, gear.flyIndex = offered, r, 1
    else
      gear.mapRegion = (r ~= gear:polishedRegion()) and r or nil
      gear.mapToday = nil
    end
    gear.mapCell = PG.edgeEntry(cell, dx, dy)
    if Log then Log.say("pokegear: Super Fly, the edge goes to %s", r) end
    return true
  end

  -- AnimateTownMapFly: the cursor's flypoint, if it was visited and the
  -- party can Fly from here (TownMap_InitFlyPossible).
  function state.flyHere(gear)
    if not gear.polishedCanFly then return nil end
    local mark = gear:mapLandmark()
    if not mark then return nil end
    for _, row in ipairs(rows) do
      if row.landmarkIndex == mark.index then
        if FieldMoves.hasVisitedSpawn(gear.save, row.spawn) then return row end
        return nil
      end
    end
    return nil
  end

  -- TownMap_InitFlyPossible: a mon with Fly, the Storm Badge, an outdoor map
  -- (CheckFlyAllowedOnMap; the Orange Islands want Shamouti visited).
  local function canFly(gear)
    local game = gear.game
    local world = game and game.world
    local save = gear.save
    if not (world and save) then return nil end
    local user = FieldMoves.partyMoveUser(save.party or {}, "FLY", { save = save, data = game.data })
    if not user then return nil end
    if not FieldMoves.hasBadge(save, FieldMoves.BADGE.FLY) then return nil end
    local def = world.map and world.map.def
    local env = def and def.environment
    if env ~= "ROUTE" and env ~= "TOWN" then return nil end
    if gear:polishedRegion() == "orange" and not FieldMoves.hasVisitedSpawn(save, "SPAWN_SHAMOUTI") then
      return nil
    end
    return user
  end
  K.rows, K.canFly = rows, canFly
end

-- The map card's free cursor on a landmark's square (its own, MapCells'
-- home), with the pick on it.  `landmark` an index or a key.  Answers
-- whether it moved.  For the "Today" panel, the AGENDA's jump, drivers.
function PG.cursorTo(gear, landmark)
  local state = PG.state
  return state ~= nil and state.cursorTo ~= nil and state.cursorTo(gear, landmark) or false
end

-- PG.apply's free cursor (docs/dev/pokegear-free-cursor-plan.md).
-- gear.mapCell = { x, y, pick } is what the buttons move: a square of the
-- 18 x 14 map and which of its places is chosen.  The landmark index the
-- rest of the cart reads (gear:mapCursorIndex(), gear:mapLandmark()) is
-- derived from it: the picked place, nil on an empty square.
function PG.applyCursor(K)
  local ui, marks, state, Pokegear = K.ui, K.marks, K.state, K.Pokegear
  local entries = (K.landmarks or {}).landmarks or {}
  local byIndex = {}
  for key, e in pairs(entries) do
    if e.index then byIndex[e.index] = key end
  end
  local tables = {}
  -- A region's coverage table, built once from its tilemap: every
  -- landmark of the region (the Hall of Fame's limits), hidden or not.
  function state.cellTable(region)
    if not tables[region] then
      local last, first = PG.limits(region, marks, true)
      tables[region] = MapCells.forRegion(ui, entries, region, first, last)
    end
    return tables[region]
  end
  -- The region the cursor walks: the Fly screen's half, else the
  -- player's.
  function state.cellRegion(gear)
    if gear.fly then return gear.flyRegion or gear:polishedRegion() end
    return gear.mapRegion or gear:polishedRegion()
  end
  -- A place the card shows now: inside the region's limits (Kanto's
  -- narrower before the Hall of Fame), Navel Rock and Faraway Island once
  -- visited (PG.step's tests).
  function state.shown(gear, key)
    local e = entries[key]
    if not (e and e.index) then return false end
    local last, first = PG.limits(state.cellRegion(gear), marks, PG.hofEntered(gear.save))
    if not (first and last and e.index >= first and e.index <= last) then return false end
    if (key == "NAVEL_ROCK" or key == "FARAWAY_ISLAND") and not state.visited(gear, key) then return false end
    return true
  end
  -- The places a square names now, in order.
  function state.cellKeys(gear, cell)
    local t = state.cellTable(state.cellRegion(gear))
    return MapCells.visible(t, cell.x, cell.y, function(k) return state.shown(gear, k) end)
  end
  function state.cursorTo(gear, landmark)
    local key = type(landmark) == "number" and byIndex[landmark] or landmark
    local e = key and entries[key]
    if not e then return false end
    local h = state.cellTable(state.cellRegion(gear)).home[key]
    local x, y
    if h then x, y = h.x, h.y else x, y = MapCells.cellOf(e.x, e.y) end
    if not x then return false end
    local cell = { x = x, y = y, pick = 1 }
    for i, k in ipairs(state.cellKeys(gear, cell)) do
      if k == key then cell.pick = i end
    end
    gear.mapCell = cell
    return true
  end
  -- The cursor's square: the player's the first time (on the Fly screen
  -- of another region, the place the engine's list opened on).  A
  -- landmark index written to gear.mapCursor (the engine's own field, set
  -- by a mod or a driver) moves the cursor there once.  nil on the wall's
  -- Town Map, which keeps the engine's cursor.
  function state.cell(gear)
    if gear.townMap then return nil end
    if gear.mapCursor then
      local index = gear.mapCursor
      gear.mapCursor = nil
      state.cursorTo(gear, index)
    end
    if not gear.mapCell then
      local region = state.cellRegion(gear)
      local _, first = PG.limits(region, marks, PG.hofEntered(gear.save))
      local listed = gear.fly and gear.fly[gear.flyIndex or 1]
      if not gear.fly and region ~= gear:polishedRegion() and state.flyRows then
        listed = state.flyRows(gear, region)[1]
      end
      local here = gear.currentLandmark and region == gear:polishedRegion()
      if not (here and state.cursorTo(gear, gear.currentLandmark)) then
        if not (listed and state.cursorTo(gear, listed.landmark or listed.index)) then
          if not (first and state.cursorTo(gear, first)) then gear.mapCell = { x = 0, y = 0, pick = 1 } end
        end
      end
    end
    return gear.mapCell
  end
  local mapCursorIndex = Patch.original(Pokegear, "mapCursorIndex")
  Patch.replace(Pokegear, "mapCursorIndex", function(self, ...)
    local cell = state.cell(self)
    if not cell then return mapCursorIndex(self, ...) end
    local keys = state.cellKeys(self, cell)
    if self.fly then cell.pick = state.flyPick(self, keys) or cell.pick end
    if (cell.pick or 1) > #keys or (cell.pick or 1) < 1 then cell.pick = 1 end
    local key = keys[cell.pick]
    return key and entries[key].index or nil
  end)
  -- Fly: no two of Polished's flypoints share a square (super-fly-plan.md),
  -- so a square's pick on the Fly screen is its flypoint, when it has one
  -- offered: the position in `keys`, or nil.
  function state.flyPick(gear, keys)
    for i, key in ipairs(keys) do
      local e = entries[key]
      for _, row in ipairs(gear.fly or {}) do
        if e and row.index == e.index then return i end
      end
    end
    return nil
  end
  -- Fly (PR 2): the row of the place under the cursor, if it has a ring;
  -- and its row number.  The engine's list order no longer moves.
  Patch.replace(Pokegear, "flyRow", function(self)
    if not self.fly then return nil end
    local index = self:mapCursorIndex()
    if not index then return nil end
    for i, row in ipairs(self.fly) do
      if row.index == index then return row, i end
    end
    return nil
  end)
  -- _FlyMap's loop with the free cursor: the directions as on the card (no
  -- paging), A flies only over a ring (SFX_WRONG elsewhere), B answers as
  -- the engine's.  START does not cycle a square's places here: the
  -- flypoint is picked (state.flyPick).
  Patch.replace(Pokegear, "updateFlyMap", function(self, input)
    local rows = self.fly or {}
    if #rows == 0 or input:wasPressed("b") then
      if self.onClose then self.onClose() end
      return
    end
    if input:wasPressed("a") then
      local row, i = self:flyRow()
      if row and self.onFly then
        self.flyIndex = i
        self.onFly(row.spawn)
      else
        local world = self.game and self.game.world
        if world and world.playSfxNamed then pcall(world.playSfxNamed, world, "Sfx_Wrong") end
      end
      return
    end
    if input:wasPressed("start") then
      -- Super Fly: the next region's flypoints, the cursor re-seeded on
      -- the player's square (their own region) or the first ring.
      local r = state.flyNext and state.flyNext(self)
      if r then
        self.fly, self.flyRegion, self.flyIndex = state.flyRows(self, r), r, 1
        self.mapCell = nil
      end
      return
    end
    state.mapButtons(self, input)
    local _, i = self:flyRow()
    if i then self.flyIndex = i end
  end)
  -- The map card's buttons besides A, B and SELECT: the four directions
  -- (held, they repeat) and START on a square with several places.
  function state.mapButtons(gear, input)
    local cell = state.cell(gear)
    if not cell then return end
    if input:wasPressed("start") then
      local n = #state.cellKeys(gear, cell)
      if n > 1 then
        cell.pick = (cell.pick or 1) % n + 1
      elseif not gear.fly and state.mapSwitch then
        state.mapSwitch(gear)
      end
      return
    end
    local dx, dy, hold = PG.heldStep(function(b) return input:wasPressed(b) end,
      function(b) return input.isDown ~= nil and input:isDown(b) end, gear.polishedHold)
    gear.polishedHold = hold
    if dx ~= 0 or dy ~= 0 then
      local moved = PG.moveCell(cell, dx, dy)
      if moved.x ~= cell.x or moved.y ~= cell.y then
        gear.mapCell = moved
      elseif hold and hold.frames == 0 and state.edgeSwitch and state.edgeSwitch(gear, cell, dx, dy) then
        return
      elseif dx ~= 0 and hold and hold.frames == 0 and not gear.fly then
        -- A fresh press against the left or right edge pages the gear as
        -- the engine's map card did (PokegearMap's .left and .right):
        -- right the PHONE or the RADIO, left the CLOCK.  A held direction
        -- never does.
        if dx > 0 then gear:switchCard("phone", "radio") else gear:switchCard("clock") end
      end
    end
  end
end

-- PG.apply's region, cursor, stations and cards.
function PG.applyCards(K)
  local Log, ui, Pokegear, marks, state = K.Log, K.ui, K.Pokegear, K.marks, K.state
  -- The region and the cursor.
  Patch.add(Pokegear, "polishedRegion", function(self)
    return PG.region(playerIndex(self), marks)
  end)
  local region = Patch.original(Pokegear, "region")
  Patch.wrap(Pokegear, "region", function(self, ...)
    -- The radio's and the engine's own tests want Johto or Kanto; Orange
    -- counts as away from Johto.
    local r = PG.region(playerIndex(self), marks)
    if r == "orange" then return "kanto" end
    return region(self, ...)
  end)
  Patch.replace(Pokegear, "cursorLimits", function(self)
    return PG.limits(self:polishedRegion(), marks, PG.hofEntered(self.save))
  end)
  Patch.replace(Pokegear, "stepMapCursor", function(self, delta)
    self.mapCursor = PG.step(self:mapCursorIndex(), delta, self:polishedRegion(), marks,
      PG.hofEntered(self.save), function(name) return state.visited(self, name) end)
  end)
  PG.applyCursor(K)

  -- The stations' names (LoadStation_*).
  local stationName = Patch.original(Pokegear, "stationName")
  Patch.wrap(Pokegear, "stationName", function(self, station, ...)
    local name = station and (ui.stations or {})[station]
    if name then return name end
    return stationName(self, station, ...)
  end)

  -- Polished's buttons.
  -- The AGENDA card, after the engine's four.
  local Agenda = require((MODULE:gsub("Pokegear$", "Agenda")))
  local visibleCards = Patch.original(Pokegear, "visibleCards")
  Patch.wrap(Pokegear, "visibleCards", function(self, ...)
    local out = visibleCards(self, ...)
    out[#out + 1] = Agenda.CARD
    return out
  end)
  -- A step right that finds none of its cards (the cards after it are not
  -- owned) lands on AGENDA; a step left always names the CLOCK.
  local switchCard = Patch.original(Pokegear, "switchCard")
  Patch.wrap(Pokegear, "switchCard", function(self, ...)
    if switchCard(self, ...) then return true end
    for _, id in ipairs({ ... }) do
      if id == "clock" or id == "agenda" then return false end
    end
    return switchCard(self, "agenda")
  end)
  -- The weekday's name from the ROM's stems ("Tues" .. "day").
  function state.weekdayName(weekday)
    local stem = (ui.days or {})[(weekday or 0) + 1]
    return stem and (stem .. (ui.texts.day or "day")) or nil
  end
  -- The clock the AGENDA's head shows.
  function state.agendaClock(_gear, hour, minute, weekday)
    return {
      weekdayName = state.weekdayName(weekday),
      time = (PG.hoursMins(hour or 0, minute or 0):gsub("^%s+", "")),
      periodName = (ui.times or {})[state.daytime(hour)],
    }
  end
  function state.agenda(gear, hour, minute, weekday, page)
    local clock = state.agendaClock(gear, hour, minute, weekday)
    local id = Agenda.PAGES[page or 1] or Agenda.PAGES[1]
    local filter = Agenda.filter(gear.save or (gear.game and gear.game.save))
    local ok, out = pcall(function()
      if id == "week" then
        local contacts = state.weekContacts and state.weekContacts(gear) or {}
        return { week = Agenda.week(weekday, gear.agendaDay or weekday, Agenda.weekContext(gear, contacts)),
          filter = filter }
      end
      local info = Agenda.gather(gear, { clock = clock })
      local all = Agenda.rows(info, id, "all")
      return { head = Agenda.head(info, id, all), rows = filter == "todo" and Agenda.rows(info, id, filter) or all,
        filter = filter }
    end)
    if ok then return out end
    if Log then Log.say("agenda: %s", tostring(out)) end
    return { head = { weekday = clock.weekdayName, time = clock.time }, rows = {}, filter = filter }
  end
  -- A on an AGENDA row with a place: the map card with its cursor on the
  -- place's landmark.  Only a landmark the map card can show now (the
  -- player's region, inside its limits); otherwise nothing, logged.
  function state.agendaToMap(gear, mapId)
    local owned = false
    for _, c in ipairs(gear.cards or {}) do
      if c.id == "map" then owned = true end
    end
    local rd = gear.radioData and select(2, pcall(gear.radioData, gear))
    local index = owned and type(rd) == "table" and rd.mapLandmark and rd.mapLandmark[mapId] or nil
    local shown = gear:polishedRegion()
    local last, first = PG.limits(shown, marks, PG.hofEntered(gear.save))
    local inside = first and last and index and index >= first and index <= last
    if index == nil or PG.region(index, marks) ~= shown or not inside then
      if Log then
        Log.say("agenda: no map for %s (%s)", tostring(mapId), owned and "not on this map" or "no map card")
      end
      return false
    end
    gear.mapRegion = nil
    PG.cursorTo(gear, index)
    gear:switchCard("map")
    if Log then Log.say("agenda: the map on %s (landmark %d)", tostring(mapId), index) end
    return true
  end
  -- The map's day icons.
  local DayIcons = require((MODULE:gsub("Pokegear$", "DayIcons")))
  function state.dayIcons(gear, dayRegion)
    local ok, icons, all = pcall(DayIcons.forGear, gear, dayRegion, function(index) return PG.region(index, marks) end)
    if not ok then
      if Log then Log.say("day icons: %s", tostring(icons)) end
      return nil
    end
    return icons, DayIcons.PALETTES, all
  end
  -- The clock card's home (ui/GearHome.lua): the clock's part every frame;
  -- the dock's two counts (the phone's and the AGENDA's bubbles), each the
  -- card's own number, once when the card opens and again when the day or
  -- the period changes while it is open.  A card the player does not own
  -- has no count and no button (docs/dev/pokegear-app-plan.md).
  local GearHome = require((MODULE:gsub("Pokegear$", "GearHome")))
  local function owns(gear, id)
    for _, c in ipairs(gear.cards or {}) do
      if c.id == id then return true end
    end
    return false
  end
  local function count(label, f)
    local ok, n = pcall(f)
    if ok then return n end
    if Log then Log.say("home: %s: %s", label, tostring(n)) end
    return nil
  end
  function state.homeCounts(gear, hour, minute, weekday)
    local counts = {}
    -- Calls: the phone list's rows with a mark (a rematch, an item, news).
    if owns(gear, "phone") then
      counts.calls = count("calls", function()
        local n = 0
        for _, id in ipairs(PG.phoneNumbers(gear)) do
          local info = state.phoneInfo and state.phoneInfo(gear, id)
          -- A friend's tip (Tips.lua) is not a thing to do: not counted.
          local marked = false
          for _, m in ipairs(info and info.marks or {}) do if not m.tip then marked = true end end
          if marked then n = n + 1 end
        end
        return n
      end)
    end
    -- To do: the rows not done on the AGENDA's You page (its head's number).
    counts.todo = count("to do", function()
      local info = Agenda.gather(gear, { clock = state.agendaClock(gear, hour, minute, weekday) })
      local n = 0
      for _, r in ipairs(Agenda.rows(info, "you", "all")) do
        if not r.done then n = n + 1 end
      end
      return n
    end)
    return counts
  end
  -- The dock's owned apps, and its cursor: the first owned when the gear
  -- opens (GearHome.dockStart).
  function state.dockOwned(gear)
    local owned = {}
    for _, c in ipairs(gear.cards or {}) do owned[c.id] = true end
    return owned
  end
  function state.dockCursor(gear)
    local owned = state.dockOwned(gear)
    if not (gear.polishedDock and owned[gear.polishedDock]) then
      gear.polishedDock = GearHome.dockStart(owned)
    end
    return gear.polishedDock, owned
  end
  function state.home(gear, clock, shown)
    local key = ("%d:%s:%s"):format(clock.weekday or 0, (GearHome.period(clock.hour)), tostring(shown))
    local fresh = gear.polishedHomeKey ~= key
    if fresh then
      gear.polishedHomeKey = key
      gear.polishedHomeCounts = state.homeCounts(gear, clock.hour, clock.minute, clock.weekday)
    end
    local cursor, owned = state.dockCursor(gear)
    local v = GearHome.view({ hour = clock.hour, minute = clock.minute,
      weekdayName = state.weekdayName(clock.weekday) }, gear.polishedHomeCounts, { owned = owned, cursor = cursor })
    if (fresh or gear.polishedDockLogged ~= cursor) and Log then Log.say("home: %s", GearHome.line(v)) end
    gear.polishedDockLogged = cursor
    return v
  end
  K.Agenda, K.DayIcons, K.GearHome = Agenda, DayIcons, GearHome
  K.AgendaWeek = require((MODULE:gsub("ui%.Pokegear$", "AgendaWeek")))
end

-- PG.apply's phone list (docs/dev/pokegear-phone-plan.md): the rows'
-- facts, the cart's own updatePhone (six rows, no limit), the selection.
-- A cart's own phone row answers its own facts: Cap's and Laser's
-- (RivalPhone.lua) and the estate agent's (HouseAgentPhone.lua). Nil for the rest.
local function cartRowInfo(gear, contact, facts)
  local name = (contact.cartRival and "RivalPhone") or (contact.cartAgent and "HouseAgentPhone")
  if not name then return nil end
  return require((MODULE:gsub("ui%.Pokegear$", name))).info(gear.game, contact, facts)
end

function PG.applyPhone(K)
  local Pokegear, state, constants, Log = K.Pokegear, K.state, K.constants, K.Log
  local Phone = require("src.core.gen2.Phone")
  local PhoneBook = require((MODULE:gsub("ui%.Pokegear$", "PhoneBook")))
  local PhoneList = require((MODULE:gsub("Pokegear$", "PhoneList")))
  local Agenda = require((MODULE:gsub("Pokegear$", "Agenda")))
  local flagIndex = PhoneBook.index(constants.engineFlagOrder or {})
  state.phoneFlags = flagIndex
  local maps
  local spriteByKey = {}
  -- The trainer's object on the contact's map: "CLASS:MEMBER" -> its sprite.
  local function trainerSprite(contact)
    local key = tostring(contact.class) .. ":" .. tostring(contact.member)
    if spriteByKey[key] ~= nil then return spriteByKey[key] or nil end
    spriteByKey[key] = false
    if maps == nil then
      local ok, m = pcall(K.cache.data, K.cache, "maps")
      maps = ok and type(m) == "table" and (m.maps or m) or {}
    end
    local order = constants.trainerClassOrder or {}
    local members = constants.trainerClassMembers or {}
    local def = contact.map and maps[contact.map]
    for _, o in ipairs(def and def.objects or {}) do
      local t = o.trainer
      local class = t and order[(t.class or -1) + 1]
      local member = class and (members[class] or {})[t.id]
      if class == contact.class and member == contact.member then
        spriteByKey[key] = { name = o.sprite, palette = o.paletteId }
        break
      end
    end
    return spriteByKey[key] or nil
  end
  function state.phoneSprite(contact)
    if type(contact) ~= "table" then return nil end
    if contact.class then return trainerSprite(contact) end
    local name = PhoneList.NON_TRAINER_SPRITES[contact.number or -1]
    return name and { name = name } or nil
  end
  function state.phoneFlagSet(gear)
    local world = gear.game and gear.game.world
    local flags = (gear.save and gear.save.engineFlags) or {}
    return function(name)
      local ok, id = pcall(world.engineFlagId, world, name)
      return ok and id ~= nil and flags[id] == true
    end
  end
  -- The numbers held that have a day of their own (the Week page):
  -- { name, map, weekday, period }.
  function state.weekContacts(gear)
    local out = {}
    for _, id in ipairs(PG.phoneNumbers(gear)) do
      local contact = Phone.CONTACTS[id]
      local row = contact and flagIndex[PhoneBook.key(contact) or ""]
      if row and row.day then
        local name = Phone.contactName(id, gear.trainers)
        out[#out + 1] = { name = name, map = contact.map, weekday = row.day.weekday, period = row.day.period }
      end
    end
    return out
  end
  -- { name, className, place, sprite, marks } for a number.
  function state.phoneInfo(gear, id)
    local contact = Phone.CONTACTS[id]
    if not contact then return nil end
    local name, className = Phone.contactName(id, gear.trainers)
    local rd = gear.radioData and select(2, pcall(gear.radioData, gear))
    local place = contact.map and Agenda.placeName(type(rd) == "table" and rd or nil, contact.map) or nil
    if place == contact.map then place = nil end
    local world = gear.game and gear.game.world
    local marks = world and world.engineFlagId and PhoneBook.marks(contact, flagIndex, state.phoneFlagSet(gear)) or {}
    local key = PhoneBook.key(contact)
    local classRow = contact.class and gear.trainers and gear.trainers.classes and gear.trainers.classes[contact.class]
    local about
    if contact.number == 1 then
      local mom = gear.save and gear.save.mom
      if mom and mom.savingMoney then about = ("Saving your money: ¥%d"):format(tonumber(mom.savedMoney) or 0)
      elseif mom then about = "Not saving your money" end
    end
    local facts = { name = name, className = className, place = place, sprite = state.phoneSprite(contact),
      marks = marks, member = contact.member, class = contact.class, number = contact.number,
      flags = key and flagIndex[key], count = PhoneBook.fightCount(gear.save, key),
      battles = PhoneBook.battles(gear.save, key), teamRows = classRow and classRow.trainers,
      classRow = classRow, about = about }
    -- Cap's and Laser's rows (RivalPhone.lua) and the estate agent's
    -- (HouseAgentPhone.lua) answer their own facts.
    local cart = cartRowInfo(gear, contact, facts)
    if cart then return cart end
    -- Lyra's row (Polished's contact 5): the news mark while she has a tip.
    local Tips = require((MODULE:gsub("ui%.Pokegear$", "Tips")))
    if id == Tips.CONTACT.lyra then pcall(Tips.lyraMark, gear.game, facts.marks) end
    return facts
  end

  -- The cursor walks the numbers held; the scroll follows it.  A opens Call
  -- / Delete / Cancel, as the engine's.
  Patch.replace(Pokegear, "updatePhone", function(self, input)
    if self.call then
      if input:wasPressed("a") or input:wasPressed("b") then self:hangUp() end
      return
    end
    if self.phoneSubmenu then
      self:updatePhoneSubmenu(input)
      return
    end
    local count = #PG.phoneNumbers(self)
    self.phoneCursor, self.phoneScroll = PhoneBook.clamp(self.phoneCursor, self.phoneScroll, count)
    -- The SELECT page (ui/PhoneInfo.lua): B or SELECT back to the list,
    -- up and down the number above or below.
    if self.phoneInfo then
      if input:wasPressed("b") or input:wasPressed("select") then
        self.phoneInfo = nil
      elseif input:wasPressed("up") or input:wasPressed("down") then
        local d = input:wasPressed("up") and -1 or 1
        self.phoneCursor, self.phoneScroll = PhoneBook.step(self.phoneCursor, self.phoneScroll, d, count)
        self.phoneInfo = self:phoneSelection()
      end
      return
    end
    if input:wasPressed("select") then
      local id = self:phoneSelection()
      if id ~= 0 then self.phoneInfo = id end
      return
    end
    if input:wasPressed("a") then
      if self:phoneSelection() ~= 0 then self:openPhoneSubmenu() end
      return
    end
    if input:wasPressed("up") then
      self.phoneCursor, self.phoneScroll = PhoneBook.step(self.phoneCursor, self.phoneScroll, -1, count)
    elseif input:wasPressed("down") then
      self.phoneCursor, self.phoneScroll = PhoneBook.step(self.phoneCursor, self.phoneScroll, 1, count)
    end
  end)
  Patch.replace(Pokegear, "phoneSelection", function(self)
    return PG.phoneNumbers(self)[self.phoneScroll + self.phoneCursor + 1] or 0
  end)
  if Log then Log.say("pokegear: the phone list (six rows, %d slots)", Phone.CONTACT_LIST_SIZE) end
end

-- PG.apply's update and close.
function PG.applyClose(K)
  local Log, Pokegear, state, canFly, Agenda = K.Log, K.Pokegear, K.state, K.canFly, K.Agenda
  local update = Pokegear.update
  local function close(self)
    if self.polishedClosed then return end
    self.polishedClosed = true
    self:stopRadio()
    if self.onClose then self.onClose() end
  end
  -- B on an app (map, phone, radio, AGENDA) goes back to the home, the
  -- dock's cursor on that app; only the home's B closes the gear
  -- (gpicart, 2026-11-27).  No clock card owned: B closes, as before.
  local function home(self)
    self:stopRadio()
    if self:switchCard("clock") then
      if Log then Log.say("pokegear: B back to the home") end
      return
    end
    return close(self)
  end
  local RadioDial = require((MODULE:gsub("Pokegear$", "RadioDial")))
  local MapToday = require((MODULE:gsub("Pokegear$", "MapToday")))
  -- SELECT on the map: the "Today" panel's state, its first pick on the
  -- cursor (MapToday.open).
  function state.mapToday(gear)
    local _, _, marks = state.dayIcons(gear, gear:polishedRegion())
    local rd = gear.radioData and select(2, pcall(gear.radioData, gear))
    local function placeOf(index)
      local entry = type(rd) == "table" and rd.landmarks and rd.landmarks[index]
      return entry and entry.name and (tostring(entry.name):gsub("\n", " ")) or ""
    end
    local t = MapToday.open(MapToday.rows(marks, placeOf), gear:mapCursorIndex())
    -- B puts the cursor back on this square.
    local cell = gear.mapCell
    t.backCell = cell and { x = cell.x, y = cell.y, pick = cell.pick } or nil
    local landmark = MapToday.move(t, 0)
    if landmark then PG.cursorTo(gear, landmark) end
    if Log then Log.say("pokegear: today's marks, %d", #t.rows) end
    -- Lyra's Today tip is found (Tips.lua).
    pcall(function() require((MODULE:gsub("ui%.Pokegear$", "Tips"))).use(gear.save, "today") end)
    return t
  end
  Patch.replace(Pokegear, "update", function(self, dt, ...)
    if self.fly or self.townMap then return update(self, dt, ...) end
    local input = self.game and self.game.input
    if self.polishedCanFly == nil then self.polishedCanFly = canFly(self) or false end
    self.mode = "card"
    local card = self:card()
    local id = card and card.id
    if id ~= "radio" then self.radioSnapped = nil end
    if id ~= "map" then self.mapToday, self.mapRegion = nil, nil end
    -- Back on the home from a card: the dock's cursor on that card.
    if id == "clock" and self.polishedLastCard and self.polishedLastCard ~= "clock" then
      self.polishedDock = self.polishedLastCard
    end
    self.polishedLastCard = id
    if input and id == "clock" then
      -- The home is the launcher: left and right move the dock's cursor
      -- over the owned apps, A opens the one under it; B, START and
      -- SELECT close the gear.
      self.iconTimer = ((self.iconTimer or 0) + 1) % 32
      if input:wasPressed("b") or input:wasPressed("start") or input:wasPressed("select") then
        return close(self)
      end
      local cursor, owned = state.dockCursor(self)
      local delta = (input:wasPressed("left") and -1) or (input:wasPressed("right") and 1) or 0
      if delta ~= 0 then
        self.polishedDock = K.GearHome.dockMove(owned, cursor, delta)
      elseif input:wasPressed("a") and cursor then
        if self:switchCard(cursor) then
          self.polishedLastCard = cursor
          if Log then Log.say("pokegear: the dock opens %s", cursor) end
        end
      end
      return
    elseif input and id == "map" and self.mapToday then
      -- The "Today" panel owns the buttons (ui/MapToday.lua).
      local t = self.mapToday
      if input:wasPressed("b") then
        if t.backCell then self.mapCell = t.backCell end
        self.mapToday = nil
      elseif input:wasPressed("a") or input:wasPressed("select") then
        self.mapToday = nil
      elseif input:wasPressed("up") or input:wasPressed("down") then
        local landmark = MapToday.move(t, input:wasPressed("up") and -1 or 1)
        if landmark then PG.cursorTo(self, landmark) end
      end
      self.iconTimer = ((self.iconTimer or 0) + 1) % 32
      return
    elseif input and id == "map" then
      if input:wasPressed("b") then return home(self) end
      if input:wasPressed("select") then
        -- "Today" lists the player's region.
        if self.mapRegion then self.mapRegion, self.mapCell = nil, nil end
        self.mapToday = state.mapToday(self)
        return
      end
      if input:wasPressed("a") then
        local row = state.flyHere(self)
        if row then
          local game = self.game
          local world = game.world
          world.queuedFieldMove = { ok = true, action = "fly", flySpawn = row.spawn, mon = self.polishedCanFly }
          if world.exitMenusFadeForFly then world:exitMenusFadeForFly() end
          if game.stack and game.stack.clear then game.stack:clear() end
          if Log then Log.say("pokegear: fly to %s from the map", row.spawn) end
        end
        return
      end
      -- The free cursor and START (PG.applyCursor).
      state.mapButtons(self, input)
      self.iconTimer = ((self.iconTimer or 0) + 1) % 32
      return
    elseif input and id == "radio" then
      if input:wasPressed("b") then return home(self) end
      -- docs/dev/pokegear-map-radio-plan.md: the card opens on a
      -- station (the nearest, from dead air), and up and down jump from
      -- station to station.
      if not self.radioSnapped then
        self.radioSnapped = true
        local knob = RadioDial.snap(self:stations(), self.tuningKnob)
        if knob and knob ~= self.tuningKnob then
          self.tuningKnob = knob
          self:tuneRadio()
        end
      end
      local delta = (input:wasPressed("up") and 1) or (input:wasPressed("down") and -1) or 0
      if delta ~= 0 then
        local knob = RadioDial.step(self:stations(), self.tuningKnob, delta)
        if knob ~= self.tuningKnob then
          self.tuningKnob = knob
          self:tuneRadio()
        end
        self.iconTimer = ((self.iconTimer or 0) + 1) % 32
        return
      end
      -- A on one of the cart's stations skips the song.
      if input:wasPressed("a") and self.cartStation and self:cartStation() and state.nextSong then
        state.nextSong(self)
        return
      end
      -- Right on the RADIO goes to AGENDA.
      if input:wasPressed("right") then
        if self:switchCard("agenda") then self:stopRadio() end
        return
      end
    elseif id == "phone" and self.phoneInfo then
      -- The SELECT page owns B (back to the list) and stays on the card.
      if input then self:updatePhone(input) end
      self.iconTimer = ((self.iconTimer or 0) + 1) % 32
      return
    elseif input and id == "phone" and not self.call and not self.phoneSubmenu and input:wasPressed("b") then
      -- The list's B (the engine's closed the gear); a call or the
      -- Call/Delete menu keep theirs.
      return home(self)
    elseif id == "agenda" then
      if input and input:wasPressed("b") then return home(self) end
      -- Left and right turn the pages first; left on the
      -- first page leaves for the card before, right on the last stays.
      local page = self.agendaPage or 1
      local function reset() self.agendaCursor, self.agendaScroll = 0, 0 end
      local onWeek = Agenda.PAGES[page] == "week"
      -- On Week left and right move the chosen day first; left on Monday
      -- goes back to the page before, right on Sunday stays.
      local AgendaWeek = K.AgendaWeek
      if onWeek and self.agendaDay == nil then
        local _, _, weekday = self:clockParts()
        self.agendaDay = (weekday - 1) % 7
      end
      local slot = onWeek and AgendaWeek.slot(self.agendaDay)
      if onWeek and input and input:wasPressed("left") and slot > 1 then
        reset()
        self.agendaDay = AgendaWeek.ORDER[slot - 1]
      elseif onWeek and input and input:wasPressed("right") then
        if slot < #AgendaWeek.ORDER then
          reset()
          self.agendaDay = AgendaWeek.ORDER[slot + 1]
        end
      elseif input and input:wasPressed("left") then
        reset()
        if page > 1 then
          self.agendaPage = page - 1
        else
          self:switchCard("radio", "phone", "map", "clock")
        end
      elseif input and input:wasPressed("right") and page < #Agenda.PAGES then
        reset()
        self.agendaPage = page + 1
        if Agenda.PAGES[page + 1] == "week" then
          local _, _, weekday = self:clockParts()
          self.agendaDay = (weekday - 1) % 7
        end
      end
      -- SELECT switches ALL and TO DO (Week has no filter).
      if input and input:wasPressed("select") and not onWeek then
        Agenda.toggle(self.save or (self.game and self.game.save))
        reset()
      end
      -- Up and down move the cursor (bounded by the next view).
      if input and input:wasPressed("down") then self.agendaCursor = (self.agendaCursor or 0) + 1 end
      if input and input:wasPressed("up") then self.agendaCursor = math.max(0, (self.agendaCursor or 0) - 1) end
      -- A on a row with a place: the map card on it.
      if input and input:wasPressed("a") then
        local row = (self.agendaRows or {})[(self.agendaCursor or 0) + 1]
        if row and row.map and state.agendaToMap then state.agendaToMap(self, row.map) end
      end
      self.iconTimer = ((self.iconTimer or 0) + 1) % 32
      return
    end
    return update(self, dt, ...)
  end)
end

-- PG.apply's drawing.
function PG.applyDraw(K)
  local cache, ui, graphics, font, Pokegear, state = K.cache, K.ui, K.graphics, K.font, K.Pokegear, K.state
  local Agenda, DayIcons = K.Agenda, K.DayIcons
  local agendaIcon
  local dayIconSheet
  -- The drawing.
  local assetPath = function(p) return cache:assetPath(p) end
  local frameOf = function(save)
    local frame = (save and save.options and tonumber(save.options.frame) or 1) - 1
    return frame > 0 and ("Frames+%d"):format(frame * 64) or "Frames"
  end
  local function source(screen, name, path, perRow)
    screen.sources = screen.sources or {}
    if screen.sources[name] or not path then return end
    screen:addSource(name, path, perRow, assetPath)
  end
  local function sprites(gear)
    local G = love.graphics
    local view = gear.polishedView
    local player = gear:playerLandmark()
    local showPlayer = (view.card == "map" or view.fly) and view.region == gear:polishedRegion()
    local box = view.todayBox
    if box and player and player.x and player.x + 8 >= box[1] and player.x - 8 <= box[3] then showPlayer = false end
    if showPlayer and player and player.x then
      gear:loadPlayerIcon()
      if gear.playerIcon and not gear.polishedIconPal then
        local index = ({ male = 1, female = 2, enby = 3 })[view.gender] or 1
        local pal = ui.obPals[index]
        if pal then gear.playerIcon:setObjPalette(pal, "polished:gear:" .. index) end
        gear.polishedIconPal = true
      end
      gear:drawPlayerIcon(player.x, player.y + PG.MAP_DY)
    end
    if view.fly and view.cursor then gear:drawFlyMonCursor(view.cursor.x, view.cursor.y + PG.MAP_DY) end
    G.setColor(1, 1, 1, 1)
  end

  -- The phone's rows over the box (ui/PhoneList.lua), then the call's and
  -- the menu's boxes again over them.
  local PhoneList = require((MODULE:gsub("Pokegear$", "PhoneList")))
  local SpriteRenderer = require("src.render.SpriteRenderer")
  local Palettes = require("src.world.gen2.Palettes")
  -- The phone is a menu, not the map: its sprites and icons always take the
  -- DAY object palettes (the clock's NITE/EVE sets made them dull at night).
  local daytime = PG.MENU_DAYTIME
  local function phoneSprite(gear, row)
    local sp = row.sprite
    if not (sp and sp.name) then return nil end
    gear.polishedPhoneSprites = gear.polishedPhoneSprites or {}
    local key = sp.name .. ":" .. tostring(sp.palette) .. ":" .. tostring(daytime)
    local hit = gear.polishedPhoneSprites[key]
    if hit ~= nil then return hit or nil end
    gear.polishedPhoneSprites[key] = false
    local def = gear.sprites and gear.sprites[sp.name]
    if not (def and def.image) then return nil end
    local ok, r = pcall(SpriteRenderer.new, def, "phone:" .. sp.name)
    if not (ok and r) then return nil end
    local obj = sp.palette and sp.palette ~= 0 and { palette = sp.palette } or nil
    local colors = gear.palettes and Palettes.spritePalette(gear.palettes, daytime, def, obj)
    if colors then
      r:setObjPalette(colors, ("gen2:%s:%s"):format(tostring(daytime), tostring(sp.palette or def.paletteId or 0)))
    end
    gear.polishedPhoneSprites[key] = r
    return r
  end
  local PhoneInfo = require((MODULE:gsub("Pokegear$", "PhoneInfo")))
  local SmallFont = require((MODULE:gsub("Pokegear$", "SmallFont")))
  local Assets = require("src.render.Assets")
  local GbcPalette = require("src.render.GbcPalette")
  -- The trainer class's battle pic through its two colours.
  local pics = {}
  local cacheTrainers
  local function picImage(path)
    if pics[path] ~= nil then return pics[path] or nil end
    -- The routed table's path is the cache's own; the raw one is relative.
    local ok, image = pcall(Assets.image, path)
    if not (ok and image) then ok, image = pcall(Assets.image, cache:assetPath(path)) end
    pics[path] = ok and image or false
    if not pics[path] and K.Log then K.Log.say("phone page: no pic at %s", tostring(path)) end
    return pics[path] or nil
  end
  local function trainerPic(classRow)
    local path = classRow and classRow.pic
    if not path then return nil end
    local image = picImage(path)
    if not image then return nil end
    -- The class's two colours: the routed row's, else the cache's table.
    local pair = classRow.palette
    if type(pair) ~= "table" then
      cacheTrainers = cacheTrainers or (select(2, pcall(cache.data, cache, "trainers")))
      local row = type(cacheTrainers) == "table" and cacheTrainers.classes and cacheTrainers.classes[classRow.id]
      pair = row and row.palette
    end
    local colors
    if type(pair) == "table" and type(pair[1]) == "table" and type(pair[2]) == "table" then
      colors = { PhoneList.COLOURS.paper, pair[1], pair[2], { 0, 0, 0 } }
    end
    return function(x, y)
      love.graphics.setColor(1, 1, 1, 1)
      local function body() love.graphics.draw(image, x, y) end
      if colors and GbcPalette.available() then GbcPalette.with(colors, body) else body() end
    end
  end
  -- A party icon facing down, in PAL_OW_RED as the engine's Fly screen mon.
  local function monIcon(gear, species)
    local icons = gear.icons
    local iconId = icons and icons.species and icons.species[species]
    local entry = iconId and icons.icons and icons.icons[iconId]
    if not (entry and entry.image) then return nil end
    gear.polishedPhoneIcons = gear.polishedPhoneIcons or {}
    local r = gear.polishedPhoneIcons[iconId]
    if r == nil then
      local def = { id = "SPRITE_PHONE_MON", image = entry.image, frames = 2, walker = false,
        spriteType = "POKEMON_SPRITE", palette = "PAL_OW_RED", paletteId = 0, species = species, icon = iconId }
      local ok, made = pcall(SpriteRenderer.new, def, "phonemon")
      r = ok and made or false
      if r then
        local colors = gear.palettes and Palettes.spritePalette(gear.palettes, daytime, def)
        if colors then r:setObjPalette(colors, ("gen2:%s:0"):format(tostring(daytime))) end
      end
      gear.polishedPhoneIcons[iconId] = r
    end
    if not r then return nil end
    return function(x, y)
      r:draw(x, y, 0, -4, "down", 0, false, false, false, math.floor((gear.iconTimer or 0) / 8) % 2)
    end
  end
  local function phoneInfo(gear, info)
    local facts, page = info.facts or {}, info.page
    local art = { icons = {}, levels = {} }
    art.pic = trainerPic(facts.classRow)
    if not art.pic then
      local sp = phoneSprite(gear, { sprite = facts.sprite })
      if sp then
        art.pic = function(x, y)
          love.graphics.push()
          love.graphics.translate(x + 12, y + 12)
          love.graphics.scale(2, 2)
          sp:draw(0, 0, 0, -4, "down", 0, false)
          love.graphics.pop()
        end
      end
    end
    local id = page.team and page.team.id
    for _, row in ipairs(facts.teamRows or {}) do
      if row.id == id then
        for i, mon in ipairs(row.party or {}) do
          if i > 6 then break end
          local icon = monIcon(gear, mon.species)
          art.icons[#art.icons + 1] = icon or function() end
          art.levels[#art.levels + 1] = mon.level
        end
      end
    end
    PhoneInfo.draw(page, art)
  end
  -- The call's own box ("Prof.Elm: ......" while it rings, and again under
  -- the last page) as the dialogue box's card: the callee's pages ride
  -- TextBox over this card in BoxCard's style, and the tile box left after
  -- them was the old white frame (gpicart's playtest, 2026-11-17).  Same
  -- rectangle, paper and font as TextBox:draw; FRAME 1-8 keep the tiles.
  local BoxCard = require((MODULE:gsub("Pokegear$", "BoxCard")))
  local function callCard(gear, view)
    gear.polishedCallCard = BoxCard.on()
    if not gear.polishedCallCard then return end
    local Chrome = require("src.ui.gen2.Chrome")
    local c = PG.CALL_BOX
    local paper = gear.paperColor and gear:paperColor() or nil
    local base = paper and { paper, paper, paper, { 0, 0, 0 } } or Chrome.DEFAULT_BOX_PALETTE
    Chrome.paletteBox(c[1], c[2], c[4] + 2, c[3] + 2, base)
    local y = (c[2] + 2) * 8
    for part in (tostring(view.boxText or "") .. "\n"):gmatch("(.-)\n") do
      if y <= (c[2] + c[3]) * 8 and part ~= "" then
        love.graphics.push()
        love.graphics.translate(8, y)
        Chrome.printThrough(part, 0, 0, base, false, true)
        love.graphics.pop()
      end
      y = y + 16
    end
    love.graphics.setColor(1, 1, 1, 1)
  end
  local function phoneList(gear, view, screen)
    local phone = view.phone or {}
    -- The hint over the strip's black, as the mock-up's "SEL:Info".
    SmallFont.print(phone.info and "B: Back" or "SELECT: Info", 84, 5, { 248, 248, 248 })
    if phone.info then return phoneInfo(gear, phone.info) end
    PhoneList.draw({ rows = phone.rows, cursor = phone.cursor,
      hideBelow = phone.call and PG.CALL_BOX[2] * 8 or nil }, function(row) return phoneSprite(gear, row) end)
    PhoneList.overlays(screen, PG.phoneOverlays(phone))
    if phone.call then callCard(gear, view) end
  end

  -- The AGENDA's head and rows over the box, its page names over the strip.
  local AgendaList = require((MODULE:gsub("Pokegear$", "AgendaList")))
  local MapBar = require((MODULE:gsub("Pokegear$", "MapBar")))
  local RadioDial = require((MODULE:gsub("Pokegear$", "RadioDial")))
  local MapToday = require((MODULE:gsub("Pokegear$", "MapToday")))
  -- The map card's thin frame, its bar and the region's name.
  local GearApps = require((MODULE:gsub("Pokegear$", "GearApps")))
  local function mapBar(view)
    MapBar.frame(GearApps.bar("map").lineFrom)
    MapBar.strip(view.region, view.today and "SEL: close" or "SEL: today", view.mapNext)
    MapBar.draw(view.bar)
    if view.today then MapToday.draw(view.today) end
  end
  local function agendaList(view, screen)
    local interface = screen.bgPals[0]
    local a = view.agendaView
    if a.week then AgendaList.drawWeek(a, interface) else AgendaList.draw(a, interface) end
    AgendaList.strip(a.pages, a.page, a.filter, interface)
  end

  -- The home's body over the box; the dock's buttons are the apps'
  -- (ui/GearApps.lua).
  local GearHome = K.GearHome
  local function home(view)
    GearHome.draw(view.home, GearApps.drawTile)
  end

  Patch.replace(Pokegear, "drawPanel", function(self)
    local view = PG.view(state, self)
    self.polishedView = view
    self.polishedGbc = self.polishedGbc or Gbc.new()
    local screen = self.polishedGbc
    local sourcesBefore = screen.sources
    PG.layout(ui, view, screen)
    screen.sources = sourcesBefore
    source(screen, "townmap", graphics.TownMapGFX.image, 16)
    source(screen, "gear", graphics.PokegearGFX.image, 16)
    source(screen, "sprites", graphics.PokegearSpritesGFX.image, 16)
    if not (screen.sources and screen.sources.dayicons) then
      dayIconSheet = dayIconSheet or DayIcons.sheetFile()
      screen:addSource("dayicons", "dayicons", PG.DAY_ICON_COUNT, function() return dayIconSheet end)
    end
    if not (screen.sources and screen.sources.agenda) then
      agendaIcon = agendaIcon or Agenda.iconFile()
      screen:addSource("agenda", "agenda", 2, function() return agendaIcon end)
    end
    source(screen, "font", font.image, font.glyphsPerRow or 16)
    local frame = graphics[frameOf(self.save)] or graphics.Frames
    source(screen, "frame", frame and frame.image, math.floor(((frame and frame.width) or 32) / 8))
    local sig = PG.signature(screen)
    if sig ~= self.polishedSig then
      screen:refresh(18, 1)
      self.polishedSig = sig
    end
    love.graphics.setColor(1, 1, 1, 1)
    local overlay
    if view.card == "phone" and not view.fly then
      overlay = function() phoneList(self, view, screen) end
    elseif view.card == "agenda" and not view.fly and view.agendaView then
      overlay = function() agendaList(view, screen) end
    elseif view.card == "clock" and not view.fly and view.home then
      overlay = function() home(view) end
    elseif view.card == "map" and not view.fly and view.bar then
      overlay = function() mapBar(view) end
    elseif view.fly and view.bar then
      overlay = function()
        MapBar.frame(view.title.lineFrom)
        MapBar.drawRings(view.rings)
        MapBar.draw(view.bar)
        MapBar.drawTitle(view.title)
      end
    elseif view.card == "radio" and not view.fly and view.radio and view.radio.dial then
      overlay = function() RadioDial.draw(view.radio.dial, screen.bgPals[0] and screen.bgPals[0][1]) end
    end
    -- The title bar over every card (docs/dev/pokegear-app-plan.md).
    if not view.fly then
      local body = overlay
      overlay = function()
        if body then body() end
        GearApps.drawBar(view.card)
      end
    end
    screen:render(overlay)
    sprites(self)
    love.graphics.setColor(1, 1, 1, 1)
  end)
  local blackOf = function()
    local pal = ui.bgPals[1]
    return pal and pal[4] or { 0, 0, 0 }
  end
  Patch.replace(Pokegear, "groundColor", function() return blackOf() end)
end

function PG.apply(mod, cache, Log)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local ui = load("pokegear_ui")
  local graphics = (load("menu_gfx") or {}).graphics or {}
  local font = load("font") or {}
  local landmarks = load("landmarks") or {}
  local constants = load("constants") or {}
  local romText = load("rom_text") or {}
  if not (ui and ui.maps and ui.maps.johto and ui.cards and ui.cards.clock
      and graphics.TownMapGFX and graphics.PokegearGFX and graphics.PokegearSpritesGFX and font.image) then
    if Log then Log.say("pokegear: the engine's (no pokegear_ui or its graphics in the cache)") end
    return false
  end
  local Pokegear = require("src.ui.gen2.Pokegear")
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local World = require("src.world.gen2.World")
  local MapPalettes = require((MODULE:gsub("ui%.Pokegear$", "MapPalettes")))

  local marks = {}
  for _, name in ipairs(PG.MARKS) do
    local entry = (landmarks.landmarks or {})[name]
    marks[name] = entry and entry.index
  end

  local state = { ui = ui, marks = marks, charmap = font.charmap }
  PG.state = state
  function state.gender(save)
    local g = save and save.player and save.player.gender
    if g == "female" or g == "enby" then return g end
    return "male"
  end
  function state.daytime(hour)
    return (MapPalettes.clockDaytime(hour) or "DAY"):lower()
  end
  function state.text(key)
    return ((romText[key] or ""):gsub("{PROMPT}", ""):gsub("{DONE}", ""):gsub("%s+$", ""))
  end
  -- EVENT_VISITED_NAVEL_ROCK / _FARAWAY_ISLAND: the cart has no Orange
  -- Islands yet, so both stay unvisited unless a save says otherwise.
  function state.visited(gear, name)
    local save = gear and gear.save
    local v = save and save.polishedVisited
    return type(v) == "table" and v[name] == true
  end
  -- The locals the parts share (PG.applyFly and the rest).
  local K = { mod = mod, cache = cache, Log = Log, ui = ui, graphics = graphics, font = font,
    landmarks = landmarks, constants = constants, romText = romText, Pokegear = Pokegear,
    FieldMoves = FieldMoves, World = World, MapPalettes = MapPalettes, marks = marks, state = state }
  PG.applyFly(K)
  PG.applyCards(K)
  PG.applyPhone(K)
  PG.applyClose(K)
  PG.applyDraw(K)

  if Log then
    Log.say("pokegear: Polished's cards, maps (Johto, Kanto, Orange), buttons and %d flypoints", #K.rows)
  end
  return true
end

return PG
