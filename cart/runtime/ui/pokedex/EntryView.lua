-- The Pokedex's entry, redrawn (docs/dev/pokedex-restyle-plan.md,
-- PR 2).  ui/Pokedex.lua builds the view (Pokedex.entryView); this module
-- turns it into a draw list in ui/MonCard.lua's format, without LOVE:
--
--   the bar    the summary's tab bar with five tabs (Info pink, Stats blue,
--              Bio orange, Moves green, Area teal; the open one 42 px with
--              its name, a tab the species cannot show dimmed), the number
--              and the mini at the right ("New" on a pill in place of the
--              number for the new entry after a catch)
--   Info       the picture, the name in the game's font, the ball, the
--              category, the type pills and the footprint, Height and
--              Weight; under a rule the whole entry text on one page; the
--              keys that apply in the footer
--   Stats      the picture; the six base stats with a bar each and their
--              total, the EVs it gives as a gold "+n"; the abilities as
--              pills (the picked one navy) with its description
--   Bio        catch rate, base experience, growth, egg groups, hatch and
--              the gender ratio as a bar; under a rule the evolution line
--              (the minis and what evolves each stage, or a list A pages
--              for a branched line); the Met counter
--   Moves      the level-up moves, eleven a page: level, name, type,
--              category, power, with the type's stripe; A the next eleven
--
-- The picture, the minis and the footprint are { call = ... } entries the
-- screen draws.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.pokedex.EntryView"):gsub("ui%.pokedex%.EntryView$", "")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")

local EntryView = {}

EntryView.W, EntryView.H, EntryView.BAR_H = 160, 144, 20
EntryView.TABS = {
  { page = "info", tile = "S_INFO" }, { page = "stats", tile = "S_STATS" }, { page = "bio", tile = "D_BIO" },
  { page = "moves", tile = "S_MOVES" }, { page = "area", tile = "D_AREA" },
}
EntryView.TAB_X, EntryView.TAB_Y, EntryView.TAB_W, EntryView.OPEN_W, EntryView.TAB_H = 3, 3, 14, 42, 14
EntryView.PORTRAIT = { x = 4, y = 24, size = 60, pic = 2 }
EntryView.COLUMN, EntryView.RIGHT, EntryView.LEFT = 68, 156, 6
EntryView.RULE_Y, EntryView.TEXT_Y, EntryView.FOOT_RULE, EntryView.FOOT_Y = 88, 93, 129, 133
EntryView.TEXT_LINES, EntryView.TEXT_H, EntryView.TEXT_W = 4, 9, 148
EntryView.MOVE_ROWS, EntryView.MOVE_Y, EntryView.MOVE_H = 11, 21, 10
EntryView.EVO_ROWS, EntryView.EVO_Y = 4, 83
EntryView.BAR_FULL = 130
EntryView.PILLS_Y = 91
-- Height's line, and where it goes under two lines of type pills.
EntryView.HEIGHT_Y, EntryView.HEIGHT_Y_LOW = 61, 69

EntryView.LABELS = {
  pokemon = " Pok\xc3\xa9mon", height = "Height", weight = "Weight", unknown = "?????", none = "---",
  shiny = "SEL Shiny", form = "START Form", baseStats = "Base stats", total = "Total %d",
  evGives = "+1 EV it gives", nextAbility = "A Next ability", hidden = "Hidden", catchRate = "Catch rate",
  baseExp = "Base Exp", growth = "Growth", eggGroups = "Egg groups", hatch = "Hatch", gender = "Gender",
  genderless = "Unknown", met = "Met in the wild", more = "A More", movesOf = "Level-up moves %d-%d of %d",
  noMoves = "No level-up moves", moveChip = "To Lv%d. The rest: Move Chip", noEvolution = "Does not evolve.",
  new = "New",
  phys = "Phys", spec = "Spec", stat = "Stat",
}
local TEXT = EntryView.LABELS

EntryView.STAT_ROWS = {
  { key = "hp", name = "HP" }, { key = "attack", name = "Attack" }, { key = "defense", name = "Defense" },
  { key = "specialAttack", name = "Sp.Atk" }, { key = "specialDefense", name = "Sp.Def" },
  { key = "speed", name = "Speed" },
}

local C = MonCard.COL
EntryView.COLOURS = {
  paper = C.paper, ink = C.ink, grey = C.grey, rule = C.rule, bar = C.bar, barRule = C.barRule,
  tabLabel = C.tabLabel, white = C.white, picked = C.picked, panel = C.panel, gold = { 255, 200, 64 },
  orange = C.outline, green = { 48, 184, 72 }, yellow = { 232, 184, 40 }, male = C.male, female = C.female,
  navy = C.bar, hidden = { 112, 88, 152 }, new = { 216, 56, 48 }, dimTab = { 56, 62, 86 },
}
local COL = EntryView.COLOURS
EntryView.BALL = { "..###..", ".#rrr#.", "#rrrrr#", "###w###", "#ww#ww#", ".#www#.", "..###.." }
EntryView.BALL_INKS = { r = { 224, 72, 56 }, w = C.white }

local function right(out, text, x, y, colour)
  out[#out + 1] = { small = text, x = x - SmallFont.width(text), y = y, colour = colour }
end

local function rule(out, y)
  out[#out + 1] = { rect = COL.rule, x = 4, y = y, w = 152, h = 1 }
end

-- ------------------------------------------------------------ pure parts

-- The tabs' places: { page, tile, x, w, open, shown }.  `can(page)` says
-- whether the species can show a page.
function EntryView.barLayout(page, can)
  local out, x = {}, EntryView.TAB_X
  for _, t in ipairs(EntryView.TABS) do
    local open = t.page == page
    local w = open and EntryView.OPEN_W or EntryView.TAB_W
    out[#out + 1] = { page = t.page, tile = t.tile, x = x, w = w, open = open, shown = open or not can or can(t.page) }
    x = x + w + 2
  end
  return out
end

-- The entry's text on one page (decision 2): both of Polished's pages
-- joined and wrapped again in the small font.
function EntryView.textLines(text, text2, width)
  local all = ((text or "") .. " " .. (text2 or "")):gsub("\n", " "):gsub("%s+", " ")
  all = all:gsub("^ ", ""):gsub(" $", "")
  local out, line = {}, ""
  for word in all:gmatch("%S+") do
    local try = line == "" and word or (line .. " " .. word)
    if SmallFont.width(try) <= (width or EntryView.TEXT_W) or line == "" then
      line = try
    else
      out[#out + 1] = line
      line = word
    end
  end
  if line ~= "" then out[#out + 1] = line end
  return out
end

-- A base stat's bar colour: green from 80, yellow from 60, orange under.
function EntryView.statColour(value)
  if value >= 80 then return COL.green end
  if value >= 60 then return COL.yellow end
  return COL.orange
end

-- The gender ratio: the male share (0-1) or nil for a genderless species.
EntryView.FEMALE_SHARE = {
  GENDER_F0 = 0, GENDER_F12_5 = 0.125, GENDER_F25 = 0.25, GENDER_F50 = 0.5, GENDER_F75 = 0.75,
  GENDER_F100 = 1,
}
function EntryView.maleShare(gender)
  local f = EntryView.FEMALE_SHARE[gender or ""]
  if not f then return nil end
  return 1 - f
end

local function percent(share)
  local p = share * 100
  if p == math.floor(p) then return ("%d%%"):format(p) end
  return ("%.1f%%"):format(p)
end

-- The move category's short name.
function EntryView.categoryShort(category)
  local key = tostring(category or ""):upper()
  if key == "SPECIAL" then return TEXT.spec end
  if key == "STATUS" then return TEXT.stat end
  return TEXT.phys
end

-- A condition cut into at most two lines of `width` pixels ("Lv. 16" is
-- "Lv16"; "use Fire Stone" the item's name).
function EntryView.conditionLines(text, width)
  text = tostring(text or ""):gsub("Lv%. ", "Lv"):gsub("^use ", "")
  local lines = EntryView.textLines(text, nil, width)
  local out = {}
  for i = 1, math.min(2, #lines) do
    local line = lines[i]
    if i == 2 and #lines > 2 then line = line .. " .." end
    out[i] = MonCard.fit(line, width)
  end
  return out
end

-- ------------------------------------------------------------ the bar and pieces

function EntryView.bar(out, view)
  out[#out + 1] = { rect = COL.bar, x = 0, y = 0, w = EntryView.W, h = EntryView.BAR_H }
  out[#out + 1] = { rect = COL.barRule, x = 0, y = EntryView.BAR_H - 1, w = EntryView.W, h = 1 }
  for _, t in ipairs(EntryView.barLayout(view.page, view.can)) do
    if t.shown then
      out[#out + 1] = { tile = t.tile, x = t.x, y = EntryView.TAB_Y, w = t.w, open = t.open }
    else
      out[#out + 1] = { rect = COL.dimTab, x = t.x, y = EntryView.TAB_Y, w = t.w, h = EntryView.TAB_H - 1, r = 3 }
    end
  end
  out[#out + 1] = { call = "mini", path = view.mini, colors = view.miniColors, x = 141, y = 2 }
  if view.newEntry then
    local w = SmallFont.width(TEXT.new) + 8
    out[#out + 1] = { rect = COL.new, x = 139 - w, y = 4, w = w, h = MonCard.PILL_H, r = 4 }
    out[#out + 1] = { small = TEXT.new, x = 139 - w + 4, y = 6, colour = COL.white }
  else
    right(out, ("%03d"):format((view.number or 0) % 1000), 139, 6, COL.tabLabel)
  end
end

function EntryView.page(out)
  out[#out + 1] = { rect = COL.paper, x = 0, y = EntryView.BAR_H, w = EntryView.W, h = EntryView.H - EntryView.BAR_H }
end

function EntryView.portrait(out, view)
  local p = EntryView.PORTRAIT
  out[#out + 1] = { rect = COL.rule, x = p.x, y = p.y, w = p.size, h = p.size, r = 4 }
  out[#out + 1] = { rect = COL.panel, x = p.x + 1, y = p.y + 1, w = p.size - 2, h = p.size - 2, r = 3 }
  out[#out + 1] = { call = "pic", x = p.x + p.pic, y = p.y + p.pic, species = view.species, form = view.form,
    colors = view.picColors }
end

local function footer(out, leftText, leftColour, rightText, rightColour)
  rule(out, EntryView.FOOT_RULE)
  if leftText then
    out[#out + 1] = { small = leftText, x = EntryView.LEFT, y = EntryView.FOOT_Y, colour = leftColour or COL.grey }
  end
  if rightText then right(out, rightText, EntryView.RIGHT, EntryView.FOOT_Y, rightColour or COL.grey) end
end

-- ------------------------------------------------------------ Info

function EntryView.info(out, view, colours)
  EntryView.portrait(out, view)
  local x = EntryView.COLUMN
  out[#out + 1] = { text = view.name or "", x = x, y = 24, paper = COL.paper, ink = COL.ink }
  if view.caught then
    out[#out + 1] = { glyph = EntryView.BALL, x = 149, y = 24, colour = COL.ink, inks = EntryView.BALL_INKS }
  end
  local kind = view.caught and view.kind or nil
  local category = TEXT.unknown
  if kind then
    category = kind .. TEXT.pokemon
    if SmallFont.width(category) > EntryView.RIGHT - x then category = MonCard.fit(kind, EntryView.RIGHT - x) end
  end
  out[#out + 1] = { small = category, x = x, y = 35, colour = COL.grey }
  -- Height and Weight move down under a second line of pills (two types
  -- too wide to share a line with the footprint).
  local hy = EntryView.HEIGHT_Y
  if view.caught then
    local under, firstEnd = MonCard.typePills(out, view.types, colours, x, 45, EntryView.RIGHT - 18)
    if view.footprint then out[#out + 1] = { call = "footprint", path = view.footprint, x = firstEnd + 3, y = 43 } end
    if under > 45 + MonCard.PILL_H then hy = EntryView.HEIGHT_Y_LOW end
  end
  out[#out + 1] = { small = TEXT.height, x = x, y = hy, colour = COL.grey }
  right(out, view.caught and view.height or TEXT.unknown, EntryView.RIGHT, hy, COL.ink)
  out[#out + 1] = { small = TEXT.weight, x = x, y = hy + 9, colour = COL.grey }
  right(out, view.caught and view.weight or TEXT.unknown, EntryView.RIGHT, hy + 9, COL.ink)
  rule(out, EntryView.RULE_Y)
  if view.caught then
    for i, line in ipairs(view.lines or {}) do
      if i > EntryView.TEXT_LINES then break end
      out[#out + 1] = { small = line, x = EntryView.LEFT, y = EntryView.TEXT_Y + (i - 1) * EntryView.TEXT_H,
        colour = COL.ink }
    end
  end
  if view.newEntry then
    rule(out, EntryView.FOOT_RULE)
  else
    footer(out, view.charm and TEXT.shiny or nil, COL.grey, view.otherForms and TEXT.form or nil, COL.grey)
  end
end

-- ------------------------------------------------------------ Stats

-- The abilities' pills: { label, colour, ink, x, y, w } from (6, 91),
-- on a second line when they do not fit one.  The picked one navy, the
-- others grey; the hidden one (slot 3) is followed by a "Hidden" tag.
-- Returns the pills and the y under them.
function EntryView.abilityPills(view)
  local names, slots = {}, {}
  for slot, name in ipairs(view.abilities or {}) do
    local seen = false
    for _, n in ipairs(names) do if n == name then seen = true end end
    if not seen then names[#names + 1] = name; slots[#slots + 1] = slot end
  end
  local picked = (view.abilities or {})[(view.abilitySlot or 0) + 1]
  local out, x, y = {}, EntryView.LEFT, EntryView.PILLS_Y
  for i, n in ipairs(names) do
    local label = MonCard.fit(n, EntryView.RIGHT - EntryView.LEFT - 8)
    local w = MonCard.pillWidth(label)
    local hidden = slots[i] == 3 and #names > 1
    local need = w + (hidden and (2 + MonCard.pillWidth(TEXT.hidden)) or 0)
    if x > EntryView.LEFT and x + need > EntryView.RIGHT then x, y = EntryView.LEFT, y + MonCard.PILL_H end
    local colour, ink = COL.rule, COL.grey
    if n == picked then colour, ink = COL.navy, COL.white end
    out[#out + 1] = { label = label, colour = colour, ink = ink, x = x, y = y, w = w }
    x = x + w + 3
    if hidden then
      out[#out + 1] = { label = TEXT.hidden, colour = COL.hidden, ink = COL.white, x = x - 1, y = y,
        w = MonCard.pillWidth(TEXT.hidden), tag = true }
      x = x + MonCard.pillWidth(TEXT.hidden) + 2
    end
  end
  return out, y + MonCard.PILL_H
end

function EntryView.stats(out, view)
  EntryView.portrait(out, view)
  local x = EntryView.COLUMN
  local stats = view.stats or {}
  local sum = 0
  for _, row in ipairs(EntryView.STAT_ROWS) do sum = sum + (tonumber(stats[row.key]) or 0) end
  out[#out + 1] = { small = TEXT.baseStats, x = x, y = 24, colour = COL.grey }
  right(out, TEXT.total:format(sum), EntryView.RIGHT, 24, COL.grey)
  for i, row in ipairs(EntryView.STAT_ROWS) do
    local y = 34 + (i - 1) * 8
    local value = tonumber(stats[row.key]) or 0
    out[#out + 1] = { small = row.name, x = x, y = y, colour = COL.ink }
    right(out, tostring(value), 116, y, COL.ink)
    out[#out + 1] = { rect = COL.rule, x = 120, y = y + 2, w = 28, h = 3 }
    local fill = math.max(1, math.floor(28 * math.min(value, EntryView.BAR_FULL) / EntryView.BAR_FULL + 0.5))
    out[#out + 1] = { rect = EntryView.statColour(value), x = 120, y = y + 2, w = fill, h = 3 }
    local ev = tonumber((view.evs or {})[row.key]) or 0
    if ev > 0 then out[#out + 1] = { small = "+" .. ev, x = 150, y = y, colour = COL.gold } end
  end
  rule(out, EntryView.RULE_Y)
  local pills, under = EntryView.abilityPills(view)
  local several = 0
  for _, p in ipairs(pills) do
    out[#out + 1] = { rect = p.colour, x = p.x, y = p.y, w = p.w, h = MonCard.PILL_H, r = 4 }
    out[#out + 1] = { small = p.label, x = p.x + 4, y = p.y + 2, colour = p.ink }
    if not p.tag then several = several + 1 end
  end
  -- The description under the pills: 9 px lines under one line of pills,
  -- 8 px under two.
  local two = under > EntryView.PILLS_Y + MonCard.PILL_H
  local step, top = two and 8 or 9, under + (two and 2 or 4)
  local i = 0
  for line in tostring(view.abilityDesc or ""):gmatch("[^\n]+") do
    i = i + 1
    if i > 2 then break end
    out[#out + 1] = { small = line, x = EntryView.LEFT, y = top + (i - 1) * step, colour = COL.ink }
  end
  several = several > 1
  footer(out, TEXT.evGives, COL.gold, several and TEXT.nextAbility or nil, COL.orange)
end

-- ------------------------------------------------------------ Bio

EntryView.FACTS = {
  { key = "catchRate", label = "catchRate" }, { key = "baseExp", label = "baseExp" },
  { key = "growth", label = "growth" }, { key = "eggGroups", label = "eggGroups" }, { key = "hatch", label = "hatch" },
}

-- The straight line's cells: { cx, stage } for up to three stages.
function EntryView.stageCells(stages)
  local n = #stages
  local out = {}
  for i, st in ipairs(stages) do
    local cx = n == 1 and 28 or (28 + (i - 1) * 52)
    out[#out + 1] = { cx = cx, stage = st }
  end
  return out
end

function EntryView.evolution(out, view)
  local evo = view.evolution or {}
  if evo.stages then
    local cells = EntryView.stageCells(evo.stages)
    for i, c in ipairs(cells) do
      local st, cx = c.stage, c.cx
      if st.current then
        out[#out + 1] = { rect = COL.picked, x = cx - 24, y = 83, w = 49, h = 32, r = 4 }
      end
      if st.seen then
        out[#out + 1] = { call = "mini", path = st.mini, colors = st.colors, x = cx - 8, y = 86 }
        local label = MonCard.fit(st.label or "", 48)
        out[#out + 1] = { small = label, x = cx - math.floor(SmallFont.width(label) / 2), y = 105, colour = COL.ink }
      else
        out[#out + 1] = { text = "?", x = cx - 4, y = 90, paper = st.current and COL.picked or COL.paper,
          ink = COL.rule }
        out[#out + 1] = { small = TEXT.unknown, x = cx - math.floor(SmallFont.width(TEXT.unknown) / 2), y = 105,
          colour = COL.grey }
      end
      if i > 1 and st.condition then
        local bx = cx - 26
        for j, line in ipairs(EntryView.conditionLines(st.condition, 32)) do
          out[#out + 1] = { small = line, x = bx - math.floor(SmallFont.width(line) / 2), y = 86 + (j - 1) * 8,
            colour = COL.orange }
        end
      end
    end
    if #cells == 1 then
      out[#out + 1] = { small = TEXT.noEvolution, x = 60, y = 96, colour = COL.grey }
    end
    return
  end
  for i, line in ipairs(evo.lines or {}) do
    local y = EntryView.EVO_Y + (i - 1) * 8
    if line.mark then out[#out + 1] = { rect = COL.picked, x = 4, y = y - 1, w = 152, h = 8 } end
    out[#out + 1] = { small = line.text, x = EntryView.LEFT, y = y, colour = COL.ink }
  end
end

function EntryView.bio(out, view)
  for i, f in ipairs(EntryView.FACTS) do
    local y = 24 + (i - 1) * 9
    out[#out + 1] = { small = TEXT[f.label], x = EntryView.LEFT, y = y, colour = COL.grey }
    local value = view.caught and view[f.key] ~= nil and tostring(view[f.key]) or TEXT.unknown
    if not view.caught or value == "" then value = view.caught and TEXT.none or TEXT.unknown end
    right(out, MonCard.fit(value, 90), EntryView.RIGHT, y, COL.ink)
  end
  out[#out + 1] = { small = TEXT.gender, x = EntryView.LEFT, y = 69, colour = COL.grey }
  local share = view.caught and EntryView.maleShare(view.gender) or nil
  if not view.caught then
    right(out, TEXT.unknown, EntryView.RIGHT, 69, COL.ink)
  elseif not share then
    right(out, TEXT.genderless, EntryView.RIGHT, 69, COL.grey)
  else
    out[#out + 1] = { rect = COL.female, x = 60, y = 71, w = 60, h = 4 }
    if share > 0 then out[#out + 1] = { rect = COL.male, x = 60, y = 71, w = math.floor(60 * share + 0.5), h = 4 } end
    if share > 0 then
      right(out, percent(share) .. " \xe2\x99\x82", EntryView.RIGHT, 69, COL.male)
    else
      right(out, percent(1) .. " \xe2\x99\x80", EntryView.RIGHT, 69, COL.female)
    end
  end
  rule(out, 80)
  EntryView.evolution(out, view)
  rule(out, 118)
  out[#out + 1] = { small = TEXT.met, x = EntryView.LEFT, y = 122, colour = COL.grey }
  right(out, "\xc3\x97" .. tostring(view.met or 0), EntryView.RIGHT, 122, COL.ink)
  local evo = view.evolution or {}
  if evo.more then right(out, TEXT.more, EntryView.RIGHT, EntryView.FOOT_Y, COL.orange) end
end

-- ------------------------------------------------------------ Moves

function EntryView.moves(out, view, colours)
  local rows = view.moves or {}
  for i, m in ipairs(rows) do
    local y = EntryView.MOVE_Y + (i - 1) * EntryView.MOVE_H
    if i > 1 then out[#out + 1] = { rect = COL.rule, x = 8, y = y, w = 144, h = 1 } end
    local tc = colours[m.type] or COL.grey
    out[#out + 1] = { rect = tc, x = 0, y = y + (i > 1 and 1 or 0), w = 4, h = i > 1 and 9 or 10 }
    right(out, "Lv" .. tostring(m.level or 1), 24, y + 2, COL.grey)
    out[#out + 1] = { small = MonCard.fit(m.name or "", 54), x = 29, y = y + 2, colour = COL.ink }
    out[#out + 1] = { small = MonCard.typeName(m.type), x = 86, y = y + 2, colour = tc }
    right(out, EntryView.categoryShort(m.category), 138, y + 2, COL.grey)
    local power = tonumber(m.power) or 0
    right(out, power < 2 and TEXT.none or tostring(power), EntryView.RIGHT, y + 2, COL.ink)
  end
  out[#out + 1] = { rect = COL.panel, x = 0, y = 131, w = EntryView.W, h = 13 }
  out[#out + 1] = { rect = COL.rule, x = 0, y = 131, w = EntryView.W, h = 1 }
  local label
  if (view.moveCount or 0) == 0 then
    label = TEXT.noMoves
  else
    label = TEXT.movesOf:format(view.moveFirst or 1, (view.moveFirst or 1) + #rows - 1, view.moveCount)
  end
  -- Without the Move Chip: how far the list goes, and what opens the rest.
  if view.moveCap and (view.movesHidden or 0) > 0 then label = TEXT.moveChip:format(view.moveCap) end
  out[#out + 1] = { small = label, x = EntryView.LEFT, y = 134, colour = COL.grey }
  if view.moreMoves then right(out, TEXT.more, EntryView.RIGHT, 134, COL.orange) end
end

-- ------------------------------------------------------------ the page

EntryView.PAGES = { info = EntryView.info, stats = EntryView.stats, bio = EntryView.bio, moves = EntryView.moves }

-- The whole page's draw list; `colours` are the types' (battle_ui.types).
function EntryView.list(view, colours)
  local out = {}
  EntryView.page(out)
  local body = EntryView.PAGES[view.page or "info"]
  if body then body(out, view, colours or {}) end
  EntryView.bar(out, view)
  return out
end

return EntryView
