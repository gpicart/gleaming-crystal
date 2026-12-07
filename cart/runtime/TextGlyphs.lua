-- Glyphs Polished's text has and the engine's font does not.
--
-- The engine prints every text box with Crystal's font, whose charmap has
-- no "%" (Polished's charmap puts it at $dd).  A character the charmap does
-- not know prints as a blank (src/render/Font.lua, encodeUncached), so
-- "You beat 25% of the trainers!" read "You beat 25  of".  The engine's
-- `font` registry takes a page of a mod's own: Polished's font sheet from
-- the cache is registered as one, at a base of its own far above the
-- engine's pages, with a charmap row for each character listed here.  The
-- engine then prints those characters from Polished's sheet like any other.

local TextGlyphs = {}

-- The page's id in the font registry and the code its first tile answers
-- to.  The engine's pages sit at $60 and $80; a registered page may take any
-- range above them (the schema's kana example uses $100).
TextGlyphs.PAGE = "gleaming_polished_font"
TextGlyphs.BASE = 0x1000

-- The characters taken from Polished's sheet.
TextGlyphs.CHARS = { "%" }

-- Polished's code for `seq` in the cache's font.lua charmap, or nil.
function TextGlyphs.codeOf(font, seq)
  for _, entry in ipairs(type(font) == "table" and font.charmap or {}) do
    if type(entry) == "table" and entry.seq == seq then return entry.code end
  end
  return nil
end

-- The page record for the registry, or nil and why.  `imagePath` is the
-- sheet's path as the engine's Assets.image will open it.
function TextGlyphs.page(font, imagePath)
  if type(font) ~= "table" or not font.image then return nil, "no font in the cache" end
  local mainBase = font.mainBase or 0x80
  local charmap = {}
  for _, seq in ipairs(TextGlyphs.CHARS) do
    local code = TextGlyphs.codeOf(font, seq)
    if code and code >= mainBase then
      charmap[#charmap + 1] = { seq = seq, code = TextGlyphs.BASE + code - mainBase }
    end
  end
  if #charmap == 0 then return nil, "Polished's charmap has none of the glyphs" end
  return {
    image = imagePath,
    base = TextGlyphs.BASE,
    glyphsPerRow = font.glyphsPerRow or 16,
    charmap = charmap,
  }
end

function TextGlyphs.apply(mod, cache, Log)
  local ok, font = pcall(cache.data, cache, "font")
  local page, why = TextGlyphs.page(ok and font or nil, ok and type(font) == "table" and font.image
    and cache:assetPath(font.image) or nil)
  if not page then
    if Log then Log.say("text glyphs: none (%s)", tostring(why)) end
    return false
  end
  mod.content.font:register(TextGlyphs.PAGE, page)
  if Log then Log.say("text glyphs: %d from Polished's font sheet", #page.charmap) end
  return true
end

return TextGlyphs
