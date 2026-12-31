-- The title screen's credit lines (gpicart, 2026-11-17).
--
-- Polished's title prints one line on the window band at the bottom,
-- "(c)2026 RANGI42 v3.3.0" (TitleVersionGFX, a row of 20 tiles on the
-- window, engine/movie/title.asm).  The cart adds a second
-- line under it, Gleaming Crystal's own credit, and keeps Rangi42's first:
--
--   * Rangi42's line moves up one row (16) and the cart's goes on row 17.
--   * The band (the pal-7 window, `entrance.hideBelow`) starts a row higher,
--     at 128, so both lines sit on it.
--   * Suicune runs one row higher (suicuneY 80 -> 72), against the logo: its last
--     row ended where the band started and still does, so all of it shows.
--
-- The new line is drawn in the version strip's own 5-pixel font (the
-- RANGI42 letters are copied from it; the rest are drawn in the same
-- strokes), in the strip's own two colours, read back from the screen so
-- the colour and grey screens both get theirs.  Nothing is written to the
-- cache: the edited screens are Assets.compose images under paths of their
-- own, built from the cached ones when the title first draws them.
--
-- The logo's wordmark reads GLEAMING CRYSTAL (gpicart, 2026-11-17): "POLISHED"
-- is a strip of 8 letters on the logo's last row, white strokes in a pink
-- outline; "GLEAMING" has 8 letters too and is drawn in the same strokes
-- (L, E, I and A as Polished's; G, M and N new).  Since 1.2 (gpicart,
-- 2026-12-25) the ribbon reads GLEAMING CRYSTAL 1.2: GLEAMING and Polished's
-- own CRYSTAL sit SHIFT pixels further left and a plate with the number
-- follows them, clear of the TM.  On the colour screen the letters of GLEAMING
-- and the number fade from white to gold top to bottom, and once the entrance
-- has landed a glint crosses GLEAMING every few seconds and ends in a sparkle (TitleCredit.patchTitle).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local TitleCredit = {}

TitleCredit.TEXT = "GLEAMING BY GPICART"
TitleCredit.NAME, TitleCredit.BY = "GLEAMING", "BY GPICART"
TitleCredit.ROW_Y = 136          -- row 17, where Rangi42's line is on the ROM
TitleCredit.MOVE_UP = 8          -- one tile row
TitleCredit.BAND_TOP = 128

-- 5 rows each: '#' ink, '+' the strip's edge colour, anything else clear.
TitleCredit.GLYPHS = {
  A = { "+###+", "##.##", "#####", "##.##", "##.##" },
  B = { "####+", "##.##", "####.", "##.##", "####+" },
  C = { "+####", "##...", "##...", "##...", "+####" },
  E = { "####", "##..", "###.", "##..", "####" },
  G = { "+####", "##...", "##.##", "##.##", "+####" },
  I = { "####", ".##.", ".##.", ".##.", "####" },
  L = { "##..", "##..", "##..", "##..", "####" },
  M = { "######+", "##.#.##", "##.#.##", "##.#.##", "##.#.##" },
  N = { "####+", "##.##", "##.##", "##.##", "##.##" },
  P = { "####+", "##.##", "####+", "##...", "##..." },
  R = { "#####", "##.##", "####.", "##.##", "##.+#" },
  T = { "######", "..##..", "..##..", "..##..", "..##.." },
  Y = { "##.##", "##.##", "+####", "...##", "####+" },
  [" "] = { "..", "..", "..", "..", ".." },
  -- The version (gpicart, 2026-12-07: "GLEAMING v1.0.0 BY GPICART"), a
  -- lower-case v as Rangi42's "v3.3.0", the digits and the dot, in the
  -- same strokes.
  v = { ".....", "##.##", "##.##", ".###.", "..#.." },
  ["."] = { "..", "..", "..", "..", "##" },
  ["0"] = { "+###+", "##.##", "##.##", "##.##", "+###+" },
  ["1"] = { ".##.", "###.", ".##.", ".##.", "####" },
  ["2"] = { "####+", "...##", "+###+", "##...", "#####" },
  ["3"] = { "####+", "...##", ".###.", "...##", "####+" },
  ["4"] = { "##.##", "##.##", "+####", "...##", "...##" },
  ["5"] = { "#####", "##...", "####+", "...##", "####+" },
  ["6"] = { "+###.", "##...", "####+", "##.##", "+###+" },
  ["7"] = { "#####", "...##", "..##.", ".##..", ".##.." },
  ["8"] = { "+###+", "##.##", "+###+", "##.##", "+###+" },
  ["9"] = { "+###+", "##.##", "+####", "...##", ".###+" },
}

-- The wordmark: 6 rows inside a 1-pixel outline, '.' a stroke, '#' outline.
TitleCredit.WORD = "GLEAMING"
TitleCredit.WORD_Y = 64          -- the logo's last row on the screen
TitleCredit.WORD_CLEAR = { 37, 85 }     -- the columns POLISHED takes on the ROM's logo
TitleCredit.CRYSTAL_SPAN = { 86, 126 }  -- and CRYSTAL
TitleCredit.SHIFT = 9                   -- both go this far left, for the number
TitleCredit.WORD_RIGHT = 84 - TitleCredit.SHIFT  -- GLEAMING's last outline column
TitleCredit.NUMBER = "1.2"
TitleCredit.NUMBER_X = 119              -- the number's first outline column
TitleCredit.WORD_GLYPHS = {
  G = { "#....", "..###", "..#..", "..#..", "..##.", "#...." },
  L = { "..##", "..##", "..##", "..##", "..##", "...." },
  E = { "....", "..##", "..##", "....", "..##", "...." },
  A = { "#...#", "..#..", "..#..", ".....", "..#..", "..#.." },
  M = { "..#.#..", "...#...", ".......", "..#.#..", "..###..", "..###.." },
  I = { "..", "..", "..", "..", "..", ".." },
  N = { "..##..", "...#..", "..#...", "..##..", "..##..", "..##.." },
  ["1"] = { "#.#", "..#", "#.#", "#.#", "#.#", "..." },
  ["2"] = { "....#", "###..", "##..#", "#..##", "..###", "....." },
  ["0"] = { "#...#", "..#..", "..#..", "..#..", "..#..", "#...#" },
  ["."] = { "##", "##", "##", "##", "..", ".." },
}
-- Stroke colours by row on the colour screen: white to gold.
TitleCredit.GOLD_ROWS = {
  { 255, 255, 255 }, { 255, 255, 255 }, { 255, 240, 170 },
  { 255, 240, 170 }, { 255, 214, 66 }, { 255, 214, 66 },
}

-- The wordmark as rows of characters, outline included.
function TitleCredit.wordmark(word)
  word = word or TitleCredit.WORD
  local rows = { {}, {}, {}, {}, {}, {} }
  for i = 1, #word do
    local glyph = TitleCredit.WORD_GLYPHS[word:sub(i, i)]
    if not glyph then error("no wordmark glyph for " .. word:sub(i, i)) end
    for r = 1, 6 do
      rows[r][#rows[r] + 1] = "#"
      rows[r][#rows[r] + 1] = glyph[r]
    end
  end
  local out = {}
  for r = 1, 6 do out[r + 1] = table.concat(rows[r]) .. "#" end
  out[1] = ("#"):rep(#out[2])
  out[8] = out[1]
  return out
end

-- The stroke pixels' screen positions ({ x, y }, left to right), for the glint.
function TitleCredit.strokes(word)
  local art = TitleCredit.wordmark(word)
  local x0 = TitleCredit.WORD_RIGHT - #art[1] + 1
  local out = {}
  for col = 1, #art[1] do
    for row = 1, #art do
      if art[row]:sub(col, col) == "." then
        out[#out + 1] = { x0 + col - 1, TitleCredit.WORD_Y + row - 1 }
      end
    end
  end
  return out
end

local function width(text)
  local w = 0
  for i = 1, #text do
    local glyph = TitleCredit.GLYPHS[text:sub(i, i)]
    if not glyph then error("no title glyph for " .. text:sub(i, i)) end
    w = w + #glyph[1] + 1
  end
  return w - 1
end
TitleCredit.width = width

-- The credit line with the cart's version after the name ("GLEAMING v1.0.0
-- BY GPICART", the manifest's version; gpicart picked it 2026-12-07).  Without a version, or with one the
-- glyphs cannot draw or the screen's 160 pixels cannot hold, the line
-- without it.
TitleCredit.MAX_WIDTH = 156
function TitleCredit.text(version)
  if type(version) ~= "string" or not version:match("^[%d%.]+$") then return TitleCredit.TEXT end
  local text = TitleCredit.NAME .. " v" .. version .. " " .. TitleCredit.BY
  if width(text) > TitleCredit.MAX_WIDTH then return TitleCredit.TEXT end
  return text
end

local function same(a, b)
  return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

-- The strip's ink and edge colours: the most and second most common opaque
-- colours on rows y .. y+7 (ink 267 pixels, edge 43 on Polished's ROM).
function TitleCredit.inks(image, y)
  local counts = {}
  local w = image:getDimensions()
  for py = y, y + 7 do
    for px = 0, w - 1 do
      local c = { image:getPixel(px, py) }
      if c[4] > 0 then
        local found
        for _, entry in ipairs(counts) do
          if same(entry.color, c) then found = entry break end
        end
        if found then found.n = found.n + 1 else counts[#counts + 1] = { color = c, n = 1 } end
      end
    end
  end
  table.sort(counts, function(a, b) return a.n > b.n end)
  if not counts[1] then return nil end
  return counts[1].color, (counts[2] or counts[1]).color
end

-- The ribbon's outline and stroke colours, read back from POLISHED: the most
-- and second most common opaque ones on its rows.  Nil without a logo.
local function ribbonColours(image)
  local y, clear = TitleCredit.WORD_Y, TitleCredit.WORD_CLEAR
  local counts, list = {}, {}
  for py = y, y + 7 do
    for px = clear[1] + 4, clear[2] - 1 do
      local c = { image:getPixel(px, py) }
      if c[4] > 0 then
        local key = table.concat(c, ",")
        if not counts[key] then
          counts[key] = { color = c, n = 0 }
          list[#list + 1] = counts[key]
        end
        counts[key].n = counts[key].n + 1
      end
    end
  end
  table.sort(list, function(a, b) return a.n > b.n end)
  if not list[2] then return nil end
  return list[1].color, list[2].color
end

-- Moves CRYSTAL SHIFT pixels left and clears what POLISHED and it covered.
-- The one column left open between the two words shows the crystal behind
-- them, whose colour there is the one just above the ribbon.
local function moveCrystal(image)
  local y, span, shift = TitleCredit.WORD_Y, TitleCredit.CRYSTAL_SPAN, TitleCredit.SHIFT
  local gap = TitleCredit.WORD_RIGHT + 1
  for py = y, y + 7 do
    local row = {}
    for px = span[1], span[2] do row[px] = { image:getPixel(px, py) } end
    for px = TitleCredit.WORD_CLEAR[1], span[2] do image:setPixel(px, py, 0, 0, 0, 0) end
    for px = span[1], span[2] do
      local c = row[px]
      image:setPixel(px - shift, py, c[1], c[2], c[3], c[4])
    end
    image:setPixel(gap, py, image:getPixel(gap, y - 1))
  end
end

-- Draws `word` in the ribbon's letters from column `x0`; `gold` colours the
-- strokes by row.
local function stamp(image, word, x0, outline, stroke, gold)
  for row, line in ipairs(TitleCredit.wordmark(word)) do
    for col = 1, #line do
      local c = outline
      if line:sub(col, col) == "." then
        local g = gold and TitleCredit.GOLD_ROWS[row - 1]
        c = g and { g[1] / 255, g[2] / 255, g[3] / 255, 1 } or stroke
      end
      image:setPixel(x0 + col - 1, TitleCredit.WORD_Y + row - 1, c[1], c[2], c[3], c[4])
    end
  end
end

-- Redraws the ribbon on `image` as GLEAMING CRYSTAL 1.2, in its own colours,
-- with gold rows when `gold` (the colour screen).  False without a logo.
function TitleCredit.drawWordmark(image, gold, word)
  local outline, stroke = ribbonColours(image)
  if not outline then return false end
  word = word or TitleCredit.WORD
  moveCrystal(image)
  stamp(image, word, TitleCredit.WORD_RIGHT - #TitleCredit.wordmark(word)[1] + 1, outline, stroke, gold)
  stamp(image, TitleCredit.NUMBER, TitleCredit.NUMBER_X, outline, stroke, gold)
  return true
end

-- Edits `image` (a 160x144 ImageData-like: getDimensions, getPixel,
-- setPixel) in place: Rangi42's row up one, the cart's line under it.
function TitleCredit.edit(image, text)
  text = text or TitleCredit.TEXT
  local w = image:getDimensions()
  local y, up = TitleCredit.ROW_Y, TitleCredit.MOVE_UP
  local ink, edge = TitleCredit.inks(image, y)
  if not ink then return false end
  for py = y, y + 7 do
    for px = 0, w - 1 do
      image:setPixel(px, py - up, image:getPixel(px, py))
      image:setPixel(px, py, 0, 0, 0, 0)
    end
  end
  local x = math.floor((w - width(text)) / 2)
  for i = 1, #text do
    local glyph = TitleCredit.GLYPHS[text:sub(i, i)]
    for row, line in ipairs(glyph) do
      for col = 1, #line do
        local ch = line:sub(col, col)
        local c = ch == "#" and ink or ch == "+" and edge or nil
        if c then image:setPixel(x + col - 1, y + row, c[1], c[2], c[3], c[4]) end
      end
    end
    x = x + #glyph[1] + 1
  end
  return true
end

-- Points `title` (the routed title data) at the edited screens and moves
-- the band and Suicune.  `Assets` is src.render.Assets (passed for tests);
-- `version` the cart's (mod.version), printed at the credit's end.
function TitleCredit.apply(title, Assets, version)
  if type(title) ~= "table" or title.layout ~= "crystal_title" or title.engine ~= "polished" then
    return false
  end
  if title.gleamingCredit then return true end
  for _, key in ipairs({ "screen", "screenGray" }) do
    local source = title[key]
    if type(source) == "string" then
      local path = "gleaming/title/" .. key .. ".png"
      Assets.compose(path, function()
        local image = Assets.imageData(source)
        TitleCredit.drawWordmark(image, key == "screen")
        TitleCredit.edit(image, TitleCredit.text(version))
        return image
      end)
      title[key] = path
    end
  end
  if type(title.entrance) == "table" then title.entrance.hideBelow = TitleCredit.BAND_TOP end
  title.suicuneY = (tonumber(title.suicuneY) or 80) - TitleCredit.MOVE_UP
  title.gleamingCredit = true
  return true
end

-- The glint: every PERIOD frames a diagonal band crosses the strokes
-- (SPEED pixels a frame), then a sparkle blinks at the word's top right.
TitleCredit.PERIOD = 300
TitleCredit.SPEED = 1.5
TitleCredit.BAND = 4
TitleCredit.SPARKLE = { 77, 63 }
TitleCredit.SPARKLE_FRAMES = 24

-- What the glint draws at `frame` of its period: { x, y, shade } with
-- shade 1 (pale) or 2 (gold) for the band, 3 for the sparkle.
function TitleCredit.glint(frame, strokes)
  local out = {}
  local x0 = TitleCredit.WORD_RIGHT - #TitleCredit.wordmark()[1] + 1
  local t = frame * TitleCredit.SPEED - 8
  local span = #TitleCredit.wordmark()[1] + 8
  if t < span then
    for _, p in ipairs(strokes) do
      local d = (p[1] - x0) + (p[2] - TitleCredit.WORD_Y) - t
      if d >= 0 and d < TitleCredit.BAND then
        out[#out + 1] = { p[1], p[2], (d == 1 or d == 2) and 2 or 1 }
      end
    end
  else
    local since = frame - math.ceil((span + 8) / TitleCredit.SPEED)
    if since < TitleCredit.SPARKLE_FRAMES and since % 8 < 5 then
      local sx, sy = TitleCredit.SPARKLE[1], TitleCredit.SPARKLE[2]
      out[#out + 1] = { sx, sy, 3 }
      local arm = since % 8 < 3 and 2 or 1
      for a = 1, arm do
        out[#out + 1] = { sx + a, sy, 3 }
        out[#out + 1] = { sx - a, sy, 3 }
        out[#out + 1] = { sx, sy + a, 3 }
        out[#out + 1] = { sx, sy - a, 3 }
      end
    end
  end
  return out
end

-- White on the gold rows (the band shows where the letters are gold).
local SHADES = { { 1, 1, 0.85 }, { 1, 1, 1 }, { 1, 1, 1 } }

-- Draws the glint on the title once its entrance has landed, colour screen
-- only.  Patched once; a title without the cart's wordmark draws as before.
function TitleCredit.patchTitle(TitleState)
  if TitleState.cartGlintPatched then return end
  TitleState.cartGlintPatched = true
  local strokes = TitleCredit.strokes()
  local update = Patch.original(TitleState, "update")
  Patch.wrap(TitleState, "update", function(self, ...)
    self.cartGlintFrame = ((self.cartGlintFrame or 0) + 1) % TitleCredit.PERIOD
    return update(self, ...)
  end)
  local drawContent = Patch.original(TitleState, "drawContent")
  Patch.wrap(TitleState, "drawContent", function(self, ...)
    local result = drawContent(self, ...)
    if self.crystal and self.title and self.title.gleamingCredit and (self.entranceScx or 0) <= 0
        and not (self.gray and self:gray()) and love and love.graphics then
      local G = love.graphics
      for _, p in ipairs(TitleCredit.glint(self.cartGlintFrame or 0, strokes)) do
        local c = SHADES[p[3]]
        G.setColor(c[1], c[2], c[3], 1)
        G.rectangle("fill", p[1], p[2], 1, 1)
      end
      G.setColor(1, 1, 1, 1)
    end
    return result
  end)
end

return TitleCredit
