-- The cart's small font (docs/dev/pokegear-phone-plan.md, "The font").
--
-- The game's font is the ROM's 8x8 tiles and the engine ships no smaller
-- one, so the Pokegear's phone list writes its second line ("class -
-- place") in this one: seven pixels high, capitals five high, lower case
-- four with a pixel over it for ascenders and two under it for descenders.
-- Letters are up to five pixels wide (i, l and the stops are narrower) with
-- one pixel between them.  The cart's drawings, made with AI as the
-- README's "Use of AI" section covers.
--
-- A glyph is its rows ('#' ink, anything else clear), all of one width.
-- A character with no glyph prints as a space and is logged once.
--
-- Plain Lua but for SmallFont.print (LOVE).
local SmallFont = {}

SmallFont.HEIGHT = 7
SmallFont.SPACING = 1
SmallFont.SPACE = 2

local G = {}
SmallFont.GLYPHS = G

local function rows(...) return { ... } end

-- Capitals: rows 0-4.
G.A = rows(".##.", "#..#", "####", "#..#", "#..#", "....", "....")
G.B = rows("###.", "#..#", "###.", "#..#", "###.", "....", "....")
G.C = rows(".###", "#...", "#...", "#...", ".###", "....", "....")
G.D = rows("###.", "#..#", "#..#", "#..#", "###.", "....", "....")
G.E = rows("####", "#...", "###.", "#...", "####", "....", "....")
G.F = rows("####", "#...", "###.", "#...", "#...", "....", "....")
G.G = rows(".###", "#...", "#.##", "#..#", ".###", "....", "....")
G.H = rows("#..#", "#..#", "####", "#..#", "#..#", "....", "....")
G.I = rows("###", ".#.", ".#.", ".#.", "###", "...", "...")
G.J = rows("...#", "...#", "...#", "#..#", ".##.", "....", "....")
G.K = rows("#..#", "#.#.", "##..", "#.#.", "#..#", "....", "....")
G.L = rows("#...", "#...", "#...", "#...", "####", "....", "....")
G.M = rows("#...#", "##.##", "#.#.#", "#...#", "#...#", ".....", ".....")
G.N = rows("#...#", "##..#", "#.#.#", "#..##", "#...#", ".....", ".....")
G.O = rows(".##.", "#..#", "#..#", "#..#", ".##.", "....", "....")
G.P = rows("###.", "#..#", "###.", "#...", "#...", "....", "....")
G.Q = rows(".##.", "#..#", "#..#", "#.#.", ".#.#", "....", "....")
G.R = rows("###.", "#..#", "###.", "#.#.", "#..#", "....", "....")
G.S = rows(".###", "#...", ".##.", "...#", "###.", "....", "....")
G.T = rows("###", ".#.", ".#.", ".#.", ".#.", "...", "...")
G.U = rows("#..#", "#..#", "#..#", "#..#", ".##.", "....", "....")
G.V = rows("#...#", "#...#", ".#.#.", ".#.#.", "..#..", ".....", ".....")
G.W = rows("#...#", "#...#", "#.#.#", "##.##", "#...#", ".....", ".....")
G.X = rows("#...#", ".#.#.", "..#..", ".#.#.", "#...#", ".....", ".....")
G.Y = rows("#...#", ".#.#.", "..#..", "..#..", "..#..", ".....", ".....")
G.Z = rows("####", "...#", ".##.", "#...", "####", "....", "....")

-- Lower case: the body on rows 1-4, ascenders from row 0, descenders to 6.
G.a = rows("....", ".###", "#..#", "#..#", ".###", "....", "....")
G.b = rows("#...", "###.", "#..#", "#..#", "###.", "....", "....")
G.c = rows("...", ".##", "#..", "#..", ".##", "...", "...")
G.d = rows("...#", ".###", "#..#", "#..#", ".###", "....", "....")
G.e = rows("....", ".##.", "####", "#...", ".###", "....", "....")
G.f = rows(".##", "#..", "###", "#..", "#..", "...", "...")
G.g = rows("....", ".###", "#..#", "#..#", ".###", "...#", ".##.")
G.h = rows("#...", "###.", "#..#", "#..#", "#..#", "....", "....")
G.i = rows("#", ".", "#", "#", "#", ".", ".")
G.j = rows(".#", "..", ".#", ".#", ".#", ".#", "#.")
G.k = rows("#..", "#.#", "##.", "#.#", "#.#", "...", "...")
G.l = rows("#.", "#.", "#.", "#.", ".#", "..", "..")
G.m = rows(".....", "####.", "#.#.#", "#.#.#", "#.#.#", ".....", ".....")
G.n = rows("....", "###.", "#..#", "#..#", "#..#", "....", "....")
G.o = rows("....", ".##.", "#..#", "#..#", ".##.", "....", "....")
G.p = rows("....", "###.", "#..#", "#..#", "###.", "#...", "#...")
G.q = rows("....", ".###", "#..#", "#..#", ".###", "...#", "...#")
G.r = rows("...", "#.#", "##.", "#..", "#..", "...", "...")
G.s = rows("....", ".###", "##..", "..##", "###.", "....", "....")
G.t = rows("#..", "###", "#..", "#..", ".##", "...", "...")
G.u = rows("....", "#..#", "#..#", "#..#", ".###", "....", "....")
G.v = rows("...", "#.#", "#.#", "#.#", ".#.", "...", "...")
G.w = rows(".....", "#...#", "#.#.#", "#.#.#", ".#.#.", ".....", ".....")
G.x = rows("....", "#..#", ".##.", ".##.", "#..#", "....", "....")
G.y = rows("....", "#..#", "#..#", "#..#", ".###", "...#", ".##.")
G.z = rows("....", "####", "..#.", ".#..", "####", "....", "....")

-- The accents Polished's names use (Pokémon, Pokéfan, Pokémaniac).
G["é"] = rows("..#.", ".##.", "####", "#...", ".###", "....", "....")
G["É"] = rows("####", "#...", "###.", "#...", "####", "....", "....")

-- Digits: rows 0-4.
G["0"] = rows(".##.", "#..#", "#..#", "#..#", ".##.", "....", "....")
G["1"] = rows(".#.", "##.", ".#.", ".#.", "###", "...", "...")
G["2"] = rows("###.", "...#", ".##.", "#...", "####", "....", "....")
G["3"] = rows("###.", "...#", ".##.", "...#", "###.", "....", "....")
G["4"] = rows("#..#", "#..#", "####", "...#", "...#", "....", "....")
G["5"] = rows("####", "#...", "###.", "...#", "###.", "....", "....")
G["6"] = rows(".##.", "#...", "###.", "#..#", ".##.", "....", "....")
G["7"] = rows("####", "...#", "..#.", ".#..", ".#..", "....", "....")
G["8"] = rows(".##.", "#..#", ".##.", "#..#", ".##.", "....", "....")
G["9"] = rows(".##.", "#..#", ".###", "...#", ".##.", "....", "....")

-- Stops and marks.
G["."] = rows(".", ".", ".", ".", "#", ".", ".")
G[","] = rows("..", "..", "..", "..", ".#", "#.", "..")
G[":"] = rows(".", "#", ".", "#", ".", ".", ".")
G["-"] = rows("...", "...", "###", "...", "...", "...", "...")
G["!"] = rows("#", "#", "#", ".", "#", ".", ".")
G["?"] = rows("###.", "...#", ".##.", "....", ".#..", "....", "....")
G["'"] = rows("#", "#", ".", ".", ".", ".", ".")
G['"'] = rows("#.#", "#.#", "...", "...", "...", "...", "...")
-- The Pokedex's entries and evolution lines (pokedex-restyle-plan.md).
G["“"] = rows("#.#", "#.#", "...", "...", "...", "...", "...")
G["”"] = rows("#.#", "#.#", "...", "...", "...", "...", "...")
G["…"] = rows(".....", ".....", ".....", ".....", "#.#.#", ".....", ".....")
G["→"] = rows("..#..", "...#.", "#####", "...#.", "..#..", ".....", ".....")
G["/"] = rows("..#", "..#", ".#.", "#..", "#..", "...", "...")
G["&"] = rows(".#..", "#.#.", ".#.#", "#.#.", ".#.#", "....", "....")
G["("] = rows(".#", "#.", "#.", "#.", ".#", "..", "..")
G[")"] = rows("#.", ".#", ".#", ".#", "#.", "..", "..")
G["+"] = rows("...", ".#.", "###", ".#.", "...", "...", "...")
-- The party menu's genders (docs/dev/party-summary-plan.md), the
-- size of a capital with a stroke under the line.
G["♂"] = rows("..###", "...##", "..#.#", ".##..", "#..#.", "#..#.", ".##..")
G["♀"] = rows(".###.", "#...#", "#...#", ".###.", "..#..", ".###.", "..#..")
-- CATCH RATE's (ui/CatchRate.lua) on the bag's cards and grid.
G["%"] = rows("##..#", "##.#.", "..#..", ".#.##", "#..##", ".....", ".....")
G["★"] = rows("..#..", "#####", ".###.", ".#.#.", "#...#", ".....", ".....")
-- The DexNav's footer ("Met ×3", "Chain ×10").
G["×"] = rows("...", "#.#", ".#.", "#.#", "...", "...", "...")
-- The mart's quantity panel and the sell tags ("¥200 each", "¥100") and the trainer
-- card's money.
G["¥"] = rows("#.#", ".#.", "###", ".#.", ".#.", "...", "...")
-- The decorations' kinds ("3 ›": docs/dev/services-plan.md).
G["\xe2\x80\xba"] = rows("#..", ".#.", "..#", ".#.", "#..", "...", "...")
-- The Day-Care card's bond pill.
G["\xe2\x99\xa5"] = rows(".....", ".#.#.", "#####", "#####", ".###.", "..#..", ".....")

-- The characters of `text`, one UTF-8 character at a time.
function SmallFont.chars(text)
  return tostring(text or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*")
end

local missing = {}
SmallFont.missing = missing

local function glyph(c)
  local g = G[c]
  if g then return g end
  if c ~= " " and not missing[c] then
    missing[c] = true
    if SmallFont.log then SmallFont.log("small font: no glyph for %q, a space", c) end
  end
  return nil
end

-- The width in pixels of `text`: each glyph's width with one pixel after
-- it but the last.
function SmallFont.width(text)
  local w, n = 0, 0
  for c in SmallFont.chars(text) do
    local g = glyph(c)
    w = w + (g and #g[1] or SmallFont.SPACE)
    n = n + 1
  end
  if n == 0 then return 0 end
  return w + (n - 1) * SmallFont.SPACING
end

-- `text` cut so it fits `max` pixels, with a "." at the end when cut.
function SmallFont.fit(text, max)
  text = tostring(text or "")
  if SmallFont.width(text) <= max then return text end
  local out = {}
  for c in SmallFont.chars(text) do
    out[#out + 1] = c
    if SmallFont.width(table.concat(out) .. ".") > max then
      out[#out] = nil
      break
    end
  end
  return (table.concat(out):gsub("%s+$", "")) .. "."
end

-- The pixels of `text`, for tests and the sheet: a list of rows of '#' and
-- '.', HEIGHT high.
function SmallFont.render(text)
  local lines = {}
  for y = 1, SmallFont.HEIGHT do lines[y] = {} end
  local first = true
  for c in SmallFont.chars(text) do
    if not first then
      for y = 1, SmallFont.HEIGHT do lines[y][#lines[y] + 1] = ("."):rep(SmallFont.SPACING) end
    end
    first = false
    local g = glyph(c)
    for y = 1, SmallFont.HEIGHT do
      lines[y][#lines[y] + 1] = g and g[y]:gsub("[^#]", ".") or ("."):rep(SmallFont.SPACE)
    end
  end
  for y = 1, SmallFont.HEIGHT do lines[y] = table.concat(lines[y]) end
  return lines
end

-- ------------------------------------------------------------ LOVE

local atlas, quads, widths

-- Every glyph in one white image, a quad each.
local function build()
  if atlas then return end
  local list = {}
  for c, g in pairs(G) do list[#list + 1] = { c = c, g = g } end
  table.sort(list, function(a, b) return a.c < b.c end)
  local w = 0
  for _, e in ipairs(list) do w = w + #e.g[1] + 1 end
  local data = love.image.newImageData(w, SmallFont.HEIGHT)
  quads = {}
  local x = 0
  for _, e in ipairs(list) do
    local gw = #e.g[1]
    for y = 1, SmallFont.HEIGHT do
      local row = e.g[y]
      for i = 1, gw do
        if row:sub(i, i) == "#" then data:setPixel(x + i - 1, y - 1, 1, 1, 1, 1) end
      end
    end
    quads[e.c] = { x = x, w = gw }
    x = x + gw + 1
  end
  atlas = love.graphics.newImage(data)
  atlas:setFilter("nearest", "nearest")
  widths = {}
  for c, q in pairs(quads) do widths[c] = q.w end
  for c, wd in pairs(widths) do
    quads[c] = love.graphics.newQuad(quads[c].x, 0, wd, SmallFont.HEIGHT, w, SmallFont.HEIGHT)
  end
end

-- Prints `text` at pixel (x, y) in `colour` ({ r, g, b } 0-255, or 0-1
-- floats); returns the x after it.
function SmallFont.print(text, x, y, colour)
  build()
  local G2 = love.graphics
  if colour then
    local s = (colour[1] > 1 or colour[2] > 1 or colour[3] > 1) and 255 or 1
    G2.setColor(colour[1] / s, colour[2] / s, colour[3] / s, 1)
  end
  local first = true
  for c in SmallFont.chars(text) do
    if not first then x = x + SmallFont.SPACING end
    first = false
    local q = glyph(c) and quads[c]
    if q then
      G2.draw(atlas, q, x, y)
      x = x + widths[c]
    else
      x = x + SmallFont.SPACE
    end
  end
  return x
end

return SmallFont
