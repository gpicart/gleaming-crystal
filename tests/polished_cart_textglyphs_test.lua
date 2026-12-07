-- The text box's "%" (cart/runtime/TextGlyphs.lua): Polished's font sheet
-- registered as a font page of the cart's own.
--
-- Without LOVE: the page record built from a synthetic cache font, and what
-- apply registers.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TextGlyphs = require("cart.runtime.TextGlyphs")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local font = {
  image = "gfx/font/font.png", mainBase = 0x80, glyphsPerRow = 16,
  charmap = { { seq = "A", code = 0x80 }, { seq = "%", code = 0xdd } },
}

eq(TextGlyphs.codeOf(font, "%"), 0xdd, "Polished's code for %")
eq(TextGlyphs.codeOf(font, "~"), nil, "no code for a missing character")

local page = TextGlyphs.page(font, "/cache/gfx/font/font.png")
check(page ~= nil, "a page")
eq(page.image, "/cache/gfx/font/font.png", "the sheet's path as given")
eq(page.base, TextGlyphs.BASE, "the page's own base")
check(page.base > 0xff, "above the engine's pages")
eq(page.glyphsPerRow, 16, "the sheet's row width")
eq(#page.charmap, 1, "one row")
eq(page.charmap[1].seq, "%", "for %")
-- The engine draws quads[code - base]: the sheet's own tile index.
eq(page.charmap[1].code - page.base, 0xdd - 0x80, "the % tile on Polished's sheet")

local none, why = TextGlyphs.page({ image = "x.png", charmap = {} }, "x.png")
check(none == nil and why ~= nil, "nothing to register without the glyph")
check(TextGlyphs.page(nil, nil) == nil, "nothing without a font")

-- apply: one page in the font registry.
local registered = {}
local mod = { content = { font = { register = function(_, id, rec) registered[id] = rec end } } }
local cache = {
  data = function(_, name) return name == "font" and font or nil end,
  assetPath = function(_, p) return "/cache/" .. p end,
}
check(TextGlyphs.apply(mod, cache, nil), "apply registers")
local rec = registered[TextGlyphs.PAGE]
check(rec ~= nil and rec.image == "/cache/gfx/font/font.png", "the registered page reads the cache's sheet")
local bad = { data = function() error("no cache") end, assetPath = function() return "" end }
registered = {}
check(not TextGlyphs.apply(mod, bad, nil) and next(registered) == nil, "a missing cache registers nothing")

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
