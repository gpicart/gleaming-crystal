-- Phase 11, PR 2: Polished's boot, without the ROM.  The real run is
-- cart/tests/drivers/title.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The boot is the engine's again.
local Boot = dofile("cart/runtime/Boot.lua")
local hooks = { wrap = function() end }
local game = {}
eq(Boot.apply({ game = game, hooks = hooks }), true, "Boot applies")
eq(rawget(game, "showCopyright"), nil, "the copyright card is not skipped")
eq(rawget(game, "showOakSpeech"), nil, "nor the new game's speech (PR 3)")

-- Polished's title and movie replace Crystal's, with their images rebased.
local cache = { root = "mods/x/cache/", data = function(_, file)
  if file == "title" then return { engine = "polished", image = "assets/generated/title/crystal_logo.png" } end
  if file == "intro" then return { engine = "polished" } end
end }
local g = { titleData = { engine = nil }, data = { gen2Intro = { crystal = true } } }
local routed = Boot.routeMovie(g, cache, function(v, root) v.root = root return v end)
eq(#routed, 2, "the title and the intro routed")
eq(g.titleData.engine, "polished", "Polished's title")
eq(g.titleData.root, "mods/x/cache/", "rebased to the cart's cache")
eq(g.data.gen2Intro.engine, "polished", "Polished's movie")
local empty = { data = function() return {} end }
local g2 = { titleData = { crystal = true }, data = {} }
eq(#Boot.routeMovie(g2, empty), 0, "an empty cache routes nothing")
eq(g2.titleData.crystal, true, "Crystal's title stays")

-- The copyright card from the decompressed tiles: CrystalMovie reads the
-- symbol's bytes as they are, an LZ stream on Polished's ROM.
local Movie = dofile("src/polished/Movie.lua")
local tiles = {}
for i = 1, 30 * 16 do tiles[i] = i % 256 end
local written
local fake = setmetatable({
  movieView = function() return { copyrightTiles = function() return tiles end } end,
  write2bpp = function(_, raw, w, h, path) written = { raw = raw, w = w, h = h, path = path } end,
  save = function() end,
}, { __index = Movie })
eq(Movie.rewriteCopyright(fake), true, "the copyright is rewritten")
eq(written and written.raw, tiles, "from the decompressed tiles")
eq(written and written.w, 240, "30 tiles wide")
eq(written and written.path, "title/copyright.png", "into the title's copyright")
local short = setmetatable({
  movieView = function() return { copyrightTiles = function() return { 1, 2, 3 } end } end,
  write2bpp = function() error("no write for a short stream") end,
}, { __index = Movie })
eq(Movie.rewriteCopyright(short), false, "a short stream is left alone")

local function gleaming()
  -- Gleaming Crystal's credit line under Rangi42's (cart/runtime/TitleCredit.lua).
  local TitleCredit = dofile("cart/runtime/TitleCredit.lua")
  local function fakeImage()
    local px = {}
    local img = {}
    function img.getDimensions() return 160, 144 end
    function img.getPixel(_, x, y) local c = px[y * 160 + x] or { 0, 0, 0, 0 } return c[1], c[2], c[3], c[4] end
    function img.setPixel(_, x, y, r, gr, b, a) px[y * 160 + x] = { r, gr, b, a } end
    return img
  end
  local img = fakeImage()
  -- A stand-in for Rangi42's strip: ink on line 137, one edge pixel.
  for x = 24, 60 do img:setPixel(x, 137, 1, 1, 1, 1) end
  img:setPixel(23, 137, 0.35, 0.35, 0.6, 1)
  eq(TitleCredit.edit(img), true, "the credit is drawn")
  eq(select(4, img:getPixel(30, 129)), 1, "Rangi42's line moved up a row")
  eq(select(4, img:getPixel(23, 129)), 1, "with its edge pixels")
  eq(select(4, img:getPixel(24, 137)), 0,
    "the old row is cleared where the new line has no ink")
  local inked = 0
  for y = 136, 143 do for x = 0, 159 do if select(4, img:getPixel(x, y)) > 0 then inked = inked + 1 end end end
  eq(inked > 100, true, "the new line has ink on row 17")
  local w = TitleCredit.width(TitleCredit.TEXT)
  eq(w <= 160 - 16, true, "the line fits the screen with a margin")
  eq(TitleCredit.edit(fakeImage()), false, "a screen with no strip is left alone")

  -- The version (gpicart, 2026-12-07): after the name, from the manifest.
  eq(TitleCredit.text("1.0.0"), "GLEAMING v1.0.0 BY GPICART", "the version after the name")
  eq(TitleCredit.text(nil), TitleCredit.TEXT, "no version, the plain line")
  eq(TitleCredit.text("1.0.0-beta"), TitleCredit.TEXT, "a version the glyphs cannot draw is left out")
  eq(TitleCredit.text("10000000.10000000.1"), TitleCredit.TEXT, "one too wide is left out")
  eq(TitleCredit.width(TitleCredit.text("1.0.0")) <= TitleCredit.MAX_WIDTH, true, "v1.0.0 fits")
  for ch in ("v.0123456789"):gmatch(".") do
    local glyph = TitleCredit.GLYPHS[ch]
    local ok = glyph and #glyph == 5
    for _, line in ipairs(glyph or {}) do ok = ok and #line == #glyph[1] end
    eq(ok, true, "glyph " .. ch .. " is 5 even rows")
  end
  local manifest = io.open("cart/manifest.json"):read("*a")
  local version = manifest:match('"version"%s*:%s*"([^"]+)"')
  eq(TitleCredit.text(version) ~= TitleCredit.TEXT, true, "the manifest's version is drawn")
  for ch in TitleCredit.TEXT:gmatch(".") do
    local glyph = TitleCredit.GLYPHS[ch]
    local ok = glyph and #glyph == 5
    for _, line in ipairs(glyph or {}) do ok = ok and #line == #glyph[1] end
    eq(ok, true, "glyph " .. ch .. " is 5 even rows")
  end

  local composed = {}
  local fakeAssets = {
    compose = function(path, build) composed[path] = build end,
    imageData = function() local i = fakeImage() i:setPixel(30, 137, 1, 1, 1, 1) return i end,
  }
  local t = { engine = "polished", layout = "crystal_title", screen = "c/s.png", screenGray = "c/g.png",
    suicuneY = 80, entrance = { hideBelow = 136 } }
  eq(TitleCredit.apply(t, fakeAssets, "1.0.0"), true, "the title takes the credit")
  eq(t.screen, "gleaming/title/screen.png", "the colour screen is the edited one")
  eq(t.screenGray, "gleaming/title/screenGray.png", "and the grey one")
  eq(t.entrance.hideBelow, 128, "the band starts a row higher")
  eq(t.suicuneY, 72, "Suicune runs a row higher")
  eq(select(4, composed[t.screen]():getPixel(30, 129)), 1, "the composed screen is edited")
  TitleCredit.apply(t, fakeAssets)
  eq(t.suicuneY, 72, "applying twice moves nothing twice")
  eq(TitleCredit.apply({ layout = "gold_title" }, fakeAssets), false, "another title is left alone")

  -- The wordmark: GLEAMING where POLISHED was.
  local art = TitleCredit.wordmark()
  eq(#art, 8, "the wordmark is 8 rows")
  eq(TitleCredit.WORD_RIGHT - #art[1] + 1, 29, "it starts clear of the P's leg")
  eq(#art[8], #art[2], "the wordmark's rows are even")
  local logo = fakeImage()
  for x = 41, 84 do for y = 64, 71 do logo:setPixel(x, y, 1, 0.03, 0.42, 1) end end
  for x = 42, 70 do logo:setPixel(x, 66, 1, 1, 1, 1) end
  logo:setPixel(86, 66, 0, 1, 0, 1)   -- CRYSTAL's first and last columns
  logo:setPixel(126, 66, 0, 0, 1, 1)
  logo:setPixel(76, 63, 0.2, 0.5, 0.7, 1)  -- the crystal above the ribbon
  logo:setPixel(141, 66, 0.9, 0.7, 0, 1)   -- the TM
  eq(TitleCredit.drawWordmark(logo, true), true, "the wordmark is drawn")
  local strokes = TitleCredit.strokes()
  local p1 = strokes[#strokes]
  local r, gr, b = logo:getPixel(p1[1], p1[2])
  eq(r == 1 and gr < 1 and b < 0.5, true, "the bottom strokes are gold on the colour screen")
  eq(select(2, logo:getPixel(77, 66)), 1, "CRYSTAL moved left with it")
  eq(select(3, logo:getPixel(117, 66)), 1, "whole")
  eq(select(3, logo:getPixel(76, 70)), 0.7, "the crystal shows between the two words")
  eq(select(4, logo:getPixel(118, 66)), 0, "a gap before the number")
  local number = TitleCredit.wordmark(TitleCredit.NUMBER)
  local last = TitleCredit.NUMBER_X + #number[1] - 1
  eq(select(4, logo:getPixel(TitleCredit.NUMBER_X, 64)), 1, "the number's plate is drawn")
  eq(select(1, logo:getPixel(141, 66)) == 0.9 and last < 140, true, "clear of the TM")
  eq(version:match("^%d+"), TitleCredit.NUMBER:match("^%d+"), "the number is the manifest's line")
  local grey = fakeImage()
  for x = 41, 84 do for y = 64, 71 do grey:setPixel(x, y, 0.3, 0.3, 0.3, 1) end end
  for x = 42, 70 do grey:setPixel(x, 66, 0.6, 0.6, 0.6, 1) end
  TitleCredit.drawWordmark(grey, false)
  eq(select(1, grey:getPixel(p1[1], p1[2])), 0.6, "the grey screen keeps its own stroke colour")
  eq(TitleCredit.drawWordmark(fakeImage(), true), false, "no logo, no wordmark")
  -- The glint crosses, then the sparkle, then nothing.
  eq(#TitleCredit.glint(10, strokes) > 0, true, "the glint is on the word early in the period")
  local sparkled = false
  for f = 0, TitleCredit.PERIOD - 1 do
    for _, q in ipairs(TitleCredit.glint(f, strokes)) do if q[3] == 3 then sparkled = true end end
  end
  eq(sparkled, true, "the sparkle comes after the glint")
  eq(#TitleCredit.glint(TitleCredit.PERIOD - 1, strokes), 0, "and the rest of the period is still")
end
gleaming()

print(("polished_cart_title_test: %d/%d"):format(passed, total))
os.exit(passed == total and 0 or 1)
