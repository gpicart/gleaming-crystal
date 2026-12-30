-- The AGENDA card's body (docs/dev/pokegear-agenda-plan.md, "Drawing").
--
-- The card keeps the strip, the black fill and the phone card's box (tile
-- rows 3 to 17, ui/Pokegear.lua PHONE_BOX); inside it, in pixels over the
-- tile layer, as the phone's list (ui/PhoneList.lua: the same width, row
-- height, cursor and text column):
--
--   Wednesday        10:05 AM      the game's font
--   Morning     Lucky No. 01234    the small font (ui/SmallFont.lua)
--   ------------------------------
--   ▶ [icon] Outbreak           ✓  five rows of 17 px: a 16x16 icon
--            Yanma - Route 35      (ui/AgendaIcons.lua), the title, the
--                                  detail; a tick, a count or "2/5" over
--                                  a bar at the right
--
-- A row done today is greyed.  The page names go in the strip's free half
-- in the small font, the open one white, with ALL or TO DO under them.
--
-- Plain Lua but for AgendaList.draw and AgendaList.strip.
local MODULE = ...
local PhoneList = require((MODULE or "cart.runtime.ui.AgendaList"):gsub("AgendaList$", "PhoneList"))
local SmallFont = require((MODULE or "cart.runtime.ui.AgendaList"):gsub("AgendaList$", "SmallFont"))
local AgendaIcons = require((MODULE or "cart.runtime.ui.AgendaList"):gsub("AgendaList$", "AgendaIcons"))
local Agenda = require((MODULE or "cart.runtime.ui.AgendaList"):gsub("AgendaList$", "Agenda"))
local AgendaWeek = require((MODULE or "cart.runtime.ui.AgendaList"):gsub("ui%.AgendaList$", "AgendaWeek"))

local AgendaList = {}

AgendaList.X, AgendaList.W = PhoneList.X, PhoneList.W
AgendaList.RIGHT = PhoneList.X + PhoneList.W - 1
AgendaList.TOP, AgendaList.BOTTOM = 32, 136
AgendaList.HEAD_Y = 33
AgendaList.LINE_Y = 48
AgendaList.Y = 50
AgendaList.ROW_H = PhoneList.ROW_H
AgendaList.ROWS = 5
AgendaList.ICON_X = PhoneList.SPRITE_X
AgendaList.TEXT_X = PhoneList.TEXT_X
AgendaList.BAR_W = 20
AgendaList.TICK_W = 7
-- The strip's free half: the page names from here.
AgendaList.STRIP_X, AgendaList.STRIP_Y = 84, 4
AgendaList.EMPTY = { all = "Nothing on.", todo = "All done!", week = "Nothing fixed." }
-- The Week page: seven cells of 20 px over the line, the chosen day's
-- head under it, then lines of 12 px.
AgendaList.CELL_X, AgendaList.CELL_Y, AgendaList.CELL_W, AgendaList.CELL_H = 10, 34, 20, 13
AgendaList.DAY_Y = 50
AgendaList.WEEK_Y = 60
AgendaList.WEEK_ROW_H = 12
AgendaList.WEEK_ROWS = 6
AgendaList.LINE_X = 19

AgendaList.TICK = {
  "......#",
  ".....##",
  "#...##.",
  "##.##..",
  ".###...",
  "..#....",
  ".......",
}
AgendaList.TICK_COLOUR = { 56, 152, 56 }
AgendaList.STRIP_OFF = { 248, 248, 248 }

-- ------------------------------------------------------------ the rows

-- The game's font is eight pixels a glyph: `text` cut to `max` pixels.
function AgendaList.fitTitle(text, max)
  text = tostring(text or "")
  local n = math.max(0, math.floor(max / 8))
  if Agenda.width(text) <= n then return text end
  local out, i = {}, 0
  for c in SmallFont.chars(text) do
    i = i + 1
    if i > n then break end
    out[#out + 1] = c
  end
  return table.concat(out)
end

-- A row's title for `max` pixels, and whether it goes in the small font: one
-- too long for the game's font that fits there; a longer one is cut.
function AgendaList.titleFor(text, max)
  text = tostring(text or "")
  local small = 8 * Agenda.width(text) > max and SmallFont.width(text) <= max
  return small and text or AgendaList.fitTitle(text, max), small
end

-- What the right of a row shows: { kind = "tick" | "count" | "progress",
-- text, w } or nil.  A count or a progress beats the tick, so a done
-- mission still reads "3/3".
function AgendaList.mark(row)
  if row.progress then
    local text = ("%d/%d"):format(row.progress[1], row.progress[2])
    return { kind = "progress", text = text, w = math.max(8 * #text, AgendaList.BAR_W) }
  end
  if row.count then
    local text = tostring(row.count)
    return { kind = "count", text = text, w = 8 * #text }
  end
  if row.done then return { kind = "tick", w = AgendaList.TICK_W } end
  return nil
end

-- The rows in view, laid out: { icon, title, detail, mark, done, map }
-- for rows `scroll + 1` .. `scroll + ROWS`.
function AgendaList.rows(rows, scroll)
  local out = {}
  for i = 1, AgendaList.ROWS do
    local r = rows[(scroll or 0) + i]
    if not r then break end
    local mark = AgendaList.mark(r)
    local room = AgendaList.RIGHT + 1 - AgendaList.TEXT_X
    local titleMax = room - 2 - (mark and (mark.w + 2) or 0)
    local detailMax = room - 2 - ((mark and mark.kind == "progress") and (mark.w + 2) or 0)
    local detail = Agenda.fit(r, function(t) return SmallFont.width(t) <= detailMax end)
    local title, small = AgendaList.titleFor(r.title, titleMax)
    out[i] = { icon = r.icon, title = title, small = small,
      detail = SmallFont.fit(detail or "", detailMax), mark = mark, done = r.done and true or false,
      progress = r.progress, map = r.map }
  end
  return out
end

function AgendaList.rowY(i)
  return AgendaList.Y + (i - 1) * AgendaList.ROW_H
end

-- The head's two lines: { left, right } each, laid out to the box.
function AgendaList.head(head)
  head = head or {}
  return { top = { head.weekday or "", head.time or "" }, bottom = { head.period or "", head.note or "" } }
end

-- The strip's page names: { { text, x, w, on } }, a name and a gap of
-- five pixels each; TO DO adds a line under them.
function AgendaList.pages(pages, current)
  local out, x = {}, AgendaList.STRIP_X
  for i, id in ipairs(pages or {}) do
    local text = Agenda.PAGE_TITLE[id] or tostring(id)
    local w = SmallFont.width(text)
    out[#out + 1] = { text = text, x = x, w = w, on = i == current }
    x = x + w + 6
  end
  return out
end

-- ------------------------------------------------------------ the week

-- The strip's seven cells, Monday first: { weekday, x, text, today,
-- chosen, dots }.
function AgendaList.cells(week)
  local out = {}
  for i, w in ipairs(AgendaWeek.ORDER) do
    out[i] = { weekday = w, x = AgendaList.CELL_X + (i - 1) * AgendaList.CELL_W, text = AgendaWeek.SHORT[w],
      today = w == week.today, chosen = w == week.chosen, dots = (week.dots or {})[w] or 0 }
  end
  return out
end

-- A Week line laid out: the title in the game font (twelve letters at
-- most), the detail in the small font in what is left, right-aligned to
-- the box's last paper column.  A glyph's last column is blank, so the gap
-- after the title is 3 px past its cells.
function AgendaList.weekLine(line)
  local room = AgendaList.RIGHT - AgendaList.LINE_X + 1
  local title, small = AgendaList.titleFor(line.title, 96)
  local width = small and SmallFont.width(title) or 8 * Agenda.width(title) - 1
  local detailMax = room - width - 3
  return { icon = line.icon, title = title, small = small, map = line.map,
    detail = SmallFont.fit(tostring(line.detail or ""), detailMax) }
end

-- The lines in view: rows `scroll + 1` .. `scroll + WEEK_ROWS`.
function AgendaList.weekLines(lines, scroll)
  local out = {}
  for i = 1, AgendaList.WEEK_ROWS do
    local l = (lines or {})[(scroll or 0) + i]
    if not l then break end
    out[i] = AgendaList.weekLine(l)
  end
  return out
end

-- ------------------------------------------------------------ LOVE

local tickImage

local function setColour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The game's font at a pixel position, `ink` on `paper`.
local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

-- A laid out row's title, in the font AgendaList.titleFor gave it.
local function title(row, px, py, paper, ink)
  if row.small then return SmallFont.print(row.title, px, py + 1, ink) end
  text(row.title, px, py, paper, ink)
end

local function tick(x, y)
  if not tickImage then
    local data = love.image.newImageData(7, 7)
    local c = AgendaList.TICK_COLOUR
    for yy = 1, 7 do
      for xx = 1, 7 do
        if AgendaList.TICK[yy]:sub(xx, xx) == "#" then
          data:setPixel(xx - 1, yy - 1, c[1] / 255, c[2] / 255, c[3] / 255, 1)
        end
      end
    end
    tickImage = love.graphics.newImage(data)
    tickImage:setFilter("nearest", "nearest")
  end
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(tickImage, x, y)
end

-- `view` = { head (Agenda.head), rows (AgendaList.rows), cursor (0-based,
-- in view), filter }; `interface` the player's interface palette (light
-- to dark), for the weekday and the bars.  The colours are the phone
-- list's (PhoneList.COLOURS).
function AgendaList.draw(view, interface)
  local G = love.graphics
  local C = PhoneList.COLOURS
  local accent = interface and interface[3] or C.ink
  local fill = interface and interface[2] or AgendaList.TICK_COLOUR
  local R = AgendaList.RIGHT + 1
  setColour(C.paper)
  G.rectangle("fill", AgendaList.X, AgendaList.TOP, AgendaList.W, AgendaList.BOTTOM - AgendaList.TOP)
  local head = AgendaList.head(view.head)
  text(head.top[1], AgendaList.X + 2, AgendaList.HEAD_Y, C.paper, accent)
  text(head.top[2], R - 2 - 8 * Agenda.width(head.top[2]), AgendaList.HEAD_Y, C.paper, C.ink)
  SmallFont.print(head.bottom[1], AgendaList.X + 2, AgendaList.HEAD_Y + 8, C.grey)
  SmallFont.print(head.bottom[2], R - 2 - SmallFont.width(head.bottom[2]), AgendaList.HEAD_Y + 8, C.grey)
  setColour(C.ink)
  G.rectangle("fill", AgendaList.X + 2, AgendaList.LINE_Y, AgendaList.W - 4, 1)
  local rows = view.rows or {}
  if #rows == 0 then
    text(AgendaList.EMPTY[view.filter] or AgendaList.EMPTY.all, AgendaList.TEXT_X, AgendaList.Y + 5, C.paper, C.grey)
  end
  for i, row in ipairs(rows) do
    local y = AgendaList.rowY(i)
    local picked = (i - 1) == view.cursor
    local bg = picked and C.picked or C.paper
    local fg = row.done and C.grey or C.ink
    setColour(bg)
    G.rectangle("fill", AgendaList.X, y, AgendaList.W, AgendaList.ROW_H)
    if i < #rows then
      setColour(C.rule)
      G.rectangle("fill", AgendaList.X + 2, y + AgendaList.ROW_H - 1, AgendaList.W - 4, 1)
    end
    AgendaIcons.tile(row.icon, AgendaList.ICON_X, y)
    title(row, AgendaList.TEXT_X, y + 1, bg, fg)
    SmallFont.print(row.detail or "", AgendaList.TEXT_X, y + 9, C.grey)
    local mark = row.mark
    if mark and mark.kind == "tick" then
      tick(R - 2 - AgendaList.TICK_W, y + 4)
    elseif mark and mark.kind == "count" then
      text(mark.text, R - 2 - 8 * #mark.text, y + 1, bg, fg)
    elseif mark and mark.kind == "progress" then
      text(mark.text, R - 2 - 8 * #mark.text, y + 1, bg, fg)
      local bx, by = R - 2 - AgendaList.BAR_W, y + 10
      setColour(C.ink)
      G.rectangle("fill", bx, by, AgendaList.BAR_W, 4)
      setColour(C.paper)
      G.rectangle("fill", bx + 1, by + 1, AgendaList.BAR_W - 2, 2)
      local p = row.progress
      local n = p[2] > 0 and math.floor((AgendaList.BAR_W - 2) * math.min(p[1], p[2]) / p[2] + 0.5) or 0
      if n > 0 then
        setColour(fill)
        G.rectangle("fill", bx + 1, by + 1, n, 2)
      end
    end
  end
  G.setColor(1, 1, 1, 1)
end

-- The Week page: `view` = { week = { today, chosen, name, when, dots },
-- lines (AgendaList.weekLines), cursor (in view) }.
function AgendaList.drawWeek(view, interface)
  local G = love.graphics
  local C = PhoneList.COLOURS
  local accent = interface and interface[3] or C.ink
  local fill = interface and interface[2] or { 248, 160, 64 }
  local R = AgendaList.RIGHT + 1
  local week = view.week or {}
  setColour(C.paper)
  G.rectangle("fill", AgendaList.X, AgendaList.TOP, AgendaList.W, AgendaList.BOTTOM - AgendaList.TOP)
  for _, c in ipairs(AgendaList.cells(week)) do
    local cx, cy, cw, ch = c.x, AgendaList.CELL_Y, AgendaList.CELL_W, AgendaList.CELL_H
    if c.today then
      setColour(fill)
      G.rectangle("fill", cx + 1, cy, cw - 2, ch)
    end
    if c.chosen then
      setColour(C.ink)
      G.rectangle("line", cx + 1.5, cy + 0.5, cw - 3, ch - 1)
    end
    local ink = (c.today or c.chosen) and C.ink or C.grey
    SmallFont.print(c.text, cx + math.floor((cw - SmallFont.width(c.text)) / 2), cy + 2, ink)
    local n = c.dots
    if n > 0 then
      local dx = cx + math.floor((cw - (3 * n - 1)) / 2)
      setColour(ink)
      for d = 0, n - 1 do G.rectangle("fill", dx + 3 * d, cy + 10, 2, 1) end
    end
  end
  setColour(C.ink)
  G.rectangle("fill", AgendaList.X + 2, AgendaList.LINE_Y, AgendaList.W - 4, 1)
  text(week.name or "", AgendaList.X + 2, AgendaList.DAY_Y, C.paper, accent)
  SmallFont.print(week.when or "", R - 2 - SmallFont.width(week.when or ""), AgendaList.DAY_Y + 1, C.grey)
  local lines = view.lines or {}
  if #lines == 0 then
    text(AgendaList.EMPTY.week, AgendaList.LINE_X, AgendaList.WEEK_Y + 2, C.paper, C.grey)
  end
  for i, line in ipairs(lines) do
    local y = AgendaList.WEEK_Y + (i - 1) * AgendaList.WEEK_ROW_H
    local bg = (i - 1) == view.cursor and C.picked or C.paper
    setColour(bg)
    G.rectangle("fill", AgendaList.X, y, AgendaList.W, AgendaList.WEEK_ROW_H)
    AgendaIcons.small(line.icon, AgendaList.ICON_X, y + 2)
    title(line, AgendaList.LINE_X, y + 2, bg, C.ink)
    SmallFont.print(line.detail or "", R - SmallFont.width(line.detail or ""), y + 3, C.grey)
  end
  G.setColor(1, 1, 1, 1)
end

-- The page names over the strip's black, the open one on the interface's
-- colour; "To do" under them while TO DO is on.
function AgendaList.strip(pages, current, filter, interface)
  local G = love.graphics
  local C = PhoneList.COLOURS
  local on = interface and interface[2] or { 248, 160, 64 }
  for _, p in ipairs(AgendaList.pages(pages, current)) do
    if p.on then
      setColour(on)
      G.rectangle("fill", p.x - 2, AgendaList.STRIP_Y - 2, p.w + 4, SmallFont.HEIGHT + 3)
    end
    SmallFont.print(p.text, p.x, AgendaList.STRIP_Y, p.on and C.ink or AgendaList.STRIP_OFF)
  end
  if filter == "todo" and pages and pages[current] ~= "week" then
    SmallFont.print(Agenda.FILTER_TITLE.todo, AgendaList.STRIP_X, AgendaList.STRIP_Y + 9, AgendaList.STRIP_OFF)
  end
  G.setColor(1, 1, 1, 1)
end

return AgendaList
