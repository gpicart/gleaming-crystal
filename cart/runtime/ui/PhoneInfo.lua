-- The phone list's SELECT page (docs/dev/pokegear-phone-plan.md, PR 2),
-- laid out as the plan's mock-up (pokegear-phone/mock-info.png):
--
--   +------+  Name                 the trainer class's battle pic (56x56)
--   | pic  |  Class (grey)         in a framed square, or the overworld
--   |      |  Place                sprite at double size for the five who
--   +------+  Rematch: Mon day     are not trainers; which of the
--             Battles: 2           trainer's teams was fought last; the
--             Team 2 of 5          battles are the cart's own tally
--   ---------------------------
--   (swords) Wants a rematch!     what waits, in the mark's colour; the
--   (present) Can give: Nugget    item the contact can give, grey
--   ---------------------------
--   Team [icon]Lv21 ...           the team last fought
--
-- Mom, Elm, Bill, Lyra and Buena have one line about what calling them does
-- instead of the marks, and no team.  SELECT on a number opens the page;
-- up and down go to the number above or below, B or SELECT goes back.
--
-- Plain Lua but for PhoneInfo.draw.
local MODULE = ...
local SmallFont = require((MODULE or "cart.runtime.ui.PhoneInfo"):gsub("PhoneInfo$", "SmallFont"))
local PhoneList = require((MODULE or "cart.runtime.ui.PhoneInfo"):gsub("PhoneInfo$", "PhoneList"))

local PhoneInfo = {}

-- The mock-up's places, moved down 7 px to the box under the strip's arrow.
PhoneInfo.FRAME = { 10, 33, 58, 58 }       -- x, y, w, h of the pic's frame
PhoneInfo.PIC_X, PhoneInfo.PIC_Y = 11, 34
PhoneInfo.TEXT_X, PhoneInfo.NAME_Y = 72, 35
PhoneInfo.ROWS_Y = 45
PhoneInfo.LINE_H = 9
PhoneInfo.RULE1_Y, PhoneInfo.RULE2_Y = 93, 118
PhoneInfo.MARKS_Y, PhoneInfo.MARK_LINE_H, PhoneInfo.MARK_LINES = 97, 11, 2
PhoneInfo.TEAM_Y = 119

-- The marks' lines' colours: the mark's own, or grey.
PhoneInfo.TEXT_COLOURS = { rematch = { 216, 48, 40 }, item = { 40, 136, 80 }, news = { 48, 112, 208 } }

PhoneInfo.DAYS = { [0] = "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
PhoneInfo.PERIODS = { morn = "morning", day = "day", nite = "night" }

-- What calling the five who are not trainers does, by the engine's
-- non-trainer number.
PhoneInfo.ABOUT = {
  [1] = "Keeps your savings",
  [3] = "Says how much box room is free",
  [4] = "Pokémon Prof., news on eggs",
  [5] = "Tells what she is up to",
  [6] = "Blue Card points at the Radio",
}

-- "Mon morning", "Mon day", "Mon night".
function PhoneInfo.dayText(day)
  if type(day) ~= "table" then return nil end
  local d, p = PhoneInfo.DAYS[day.weekday], PhoneInfo.PERIODS[day.period]
  if not (d and p) then return nil end
  return d .. " " .. p
end

-- The marks' lines: { kind, text } for what waits, then a grey one for an
-- item the contact can give that does not wait now.
function PhoneInfo.markLines(marks, flags)
  local out = {}
  for _, m in ipairs(marks or {}) do
    if m.kind == "rematch" then out[#out + 1] = { kind = "rematch", text = "Wants a rematch!" }
    elseif m.kind == "item" then
      out[#out + 1] = { kind = "item", text = m.item and ("Has a " .. m.item .. " for you!") or "Has a gift for you!" }
    elseif m.kind == "news" then
      -- A friend's tip (Tips.lua) says its whole text.
      out[#out + 1] = { kind = "news", text = m.whole and m.text or ((m.text or "News") .. " now!") }
    end
  end
  local waitingItem = false
  for _, m in ipairs(marks or {}) do if m.kind == "item" then waitingItem = true end end
  if #out == 0 and flags then out[1] = { kind = nil, text = "Nothing waiting", grey = true } end
  if flags and flags.item and not waitingItem then
    out[#out + 1] = { kind = "item", text = "Can give: " .. (flags.item.item or "an item"), grey = true }
  end
  return out
end

-- The team index for a fight count: the member's own number plus the count,
-- capped at the number of teams of that name.  `members` is the class's
-- trainer rows (id = "JOEY1"...).
function PhoneInfo.teamOf(member, count, rows)
  if type(member) ~= "string" then return nil end
  local stem, first = member:match("^(.-)(%d+)$")
  if not stem then return member, 1, 1 end
  local last = tonumber(first)
  for _, r in ipairs(rows or {}) do
    local s, n = tostring(r.id):match("^(.-)(%d+)$")
    if s == stem and tonumber(n) > last then last = tonumber(n) end
  end
  local n = math.max(tonumber(first), math.min(last, tonumber(first) + math.max(0, tonumber(count) or 0)))
  return stem .. n, n - tonumber(first) + 1, last - tonumber(first) + 1
end

-- The page's text, for a contact's facts `c`:
--   { name, className, place, day = { weekday, period }, count, battles, teamRows,
--     member, marks, flags (PhoneBook.index row), number, about }
-- Returns { name, rows = { small-font lines right of the pic }, marks,
--   team = { id, index, total }, about }.
function PhoneInfo.page(c)
  c = c or {}
  local page = { name = c.name or "", rows = {},
    marks = PhoneInfo.markLines(c.marks, c.member and (c.flags or {}) or nil) }
  local function add(text, mark)
    if text and text ~= "" then page.rows[#page.rows + 1] = { text = text, mark = mark } end
  end
  add(c.className)
  if page.rows[1] and c.className and c.className ~= "" then page.rows[1].grey = true end
  add(c.place)
  if c.member then
    local day = PhoneInfo.dayText(c.flags and c.flags.day)
    add(day and ("Rematch: " .. day))
    add("Battles: " .. tostring(tonumber(c.battles) or 0))
    local id, index, total = PhoneInfo.teamOf(c.member, c.count, c.teamRows)
    page.team = { id = id, index = index, total = total }
    if total and total > 1 then add(("Team %d of %d"):format(index, total)) end
  else
    page.about = c.about or PhoneInfo.ABOUT[c.number or -1]
  end
  return page
end

-- ------------------------------------------------------------ LOVE

local function text(str, px, py, paper, ink)
  local Chrome = require("src.ui.gen2.Chrome")
  love.graphics.push()
  love.graphics.translate(px, py)
  Chrome.printThrough(str, 0, 0, { paper, paper, paper, ink }, false, true)
  love.graphics.pop()
end

local function colour(c)
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
end

-- The team row: "Team" and each icon with "Lv21" for up to three mons, the
-- bare level for four, and from five the icons side by side with the
-- levels' range after them ("Lv25-30"), so six fit the row.  Returns
-- { label, x = { icon x }, text = { level text by icon }, range = { x, text } }.
function PhoneInfo.teamSlots(levels, width)
  width = width or SmallFont.width
  local n = #levels
  local x = PhoneList.X + 3
  local out = { label = n <= 4, x = {}, text = {} }
  if out.label then x = x + width("Team") + 4 end
  if n <= 4 then
    for i, level in ipairs(levels) do
      out.x[i] = x
      out.text[i] = (n <= 3 and "Lv" or "") .. tostring(level)
      x = x + 16 + width(out.text[i]) + 3
    end
    return out
  end
  local lo, hi = math.huge, -math.huge
  for i, level in ipairs(levels) do
    out.x[i] = x
    x = x + 17
    lo, hi = math.min(lo, level), math.max(hi, level)
  end
  out.range = { x = x + 1, text = "Lv" .. lo .. (hi > lo and ("-" .. hi) or "") }
  return out
end

-- `page` (PhoneInfo.page), `art` = { pic = function(x, y) draws the pic,
-- icons = { function(x, y) ... } per team mon, levels = { n } }.  The
-- list's colours (PhoneList.COLOURS).
function PhoneInfo.draw(page, art)
  local G = love.graphics
  local C = PhoneList.COLOURS
  local paper, grey, ink = C.paper, C.grey, C.ink
  art = art or {}
  colour(paper)
  G.rectangle("fill", PhoneList.X, PhoneList.Y - 1, PhoneList.W, PhoneList.ROWS * PhoneList.ROW_H + 3)
  local f = PhoneInfo.FRAME
  colour(C.rule)
  G.rectangle("line", f[1] + 0.5, f[2] + 0.5, f[3] - 1, f[4] - 1)
  if art.pic then
    G.setColor(1, 1, 1, 1)
    art.pic(PhoneInfo.PIC_X, PhoneInfo.PIC_Y)
  end
  local x = PhoneInfo.TEXT_X
  local max = PhoneList.X + PhoneList.W - x
  text(page.name, x, PhoneInfo.NAME_Y, paper, ink)
  local y = PhoneInfo.ROWS_Y
  for _, row in ipairs(page.rows) do
    SmallFont.print(SmallFont.fit(row.text, max), x, y, row.grey and grey or ink)
    y = y + PhoneInfo.LINE_H
  end
  colour(C.rule)
  G.rectangle("fill", PhoneInfo.FRAME[1], PhoneInfo.RULE1_Y, PhoneList.W - 4, 1)
  y = PhoneInfo.MARKS_Y
  local tx0 = PhoneList.X + 3
  if page.about then
    SmallFont.print(SmallFont.fit(page.about, PhoneList.W - 6), tx0, y, ink)
  end
  local markW = PhoneList.markWidth("rematch")
  local textX = tx0 + markW + 2
  for i, m in ipairs(page.marks) do
    if i > PhoneInfo.MARK_LINES then break end
    if m.kind then
      PhoneList.drawMark(m.kind, tx0 + math.floor((markW - PhoneList.markWidth(m.kind)) / 2), y, ink)
    end
    local c = m.grey and grey or PhoneInfo.TEXT_COLOURS[m.kind] or ink
    SmallFont.print(SmallFont.fit(m.text, PhoneList.X + PhoneList.W - textX - 1), textX, y, c)
    y = y + PhoneInfo.MARK_LINE_H
  end
  if not page.team then G.setColor(1, 1, 1, 1) return end
  colour(C.rule)
  G.rectangle("fill", PhoneInfo.FRAME[1], PhoneInfo.RULE2_Y, PhoneList.W - 4, 1)
  local slots = PhoneInfo.teamSlots(art.levels or {})
  if slots.label then SmallFont.print("Team", tx0, PhoneInfo.TEAM_Y + 5, grey) end
  for i, icon in ipairs(art.icons or {}) do
    local ix = slots.x[i]
    if ix then
      G.setColor(1, 1, 1, 1)
      icon(ix, PhoneInfo.TEAM_Y)
      if slots.text[i] then SmallFont.print(slots.text[i], ix + 16, PhoneInfo.TEAM_Y + 5, ink) end
    end
  end
  if slots.range then SmallFont.print(slots.range.text, slots.range.x, PhoneInfo.TEAM_Y + 5, ink) end
  G.setColor(1, 1, 1, 1)
end

return PhoneInfo
