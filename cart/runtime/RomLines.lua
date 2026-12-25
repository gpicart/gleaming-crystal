-- The ROM's own lines for the scenes the cart scripts itself (phase 16,
-- PR 1b, docs/dev/audit.md).
--
-- The Battle Tower's menus, Mr. Hyper's training, Bill's PC's refusals, the
-- Move Reminder's and the mint tea lady's lines used to be written here as
-- Lua literals: Polished Crystal's text in the cart's own files.  They are
-- read out of the player's cache instead, from one of two places:
--
--   * a label of rom_text.lua ("BTText_SameItem", "BillsPC_LastPartyMon"),
--     which the extractor decodes from the manifest's `textLabels` (the
--     code-side ones are make_polished_manifest.py's CODE_TEXT_LABELS);
--   * a map text's key ("bank:address"), which text.lua has for every text a
--     map script prints; RomPlaces.lua gives it by label.
--
-- RomLines.table(sources, own) builds a module's line table: the keys in
-- `sources` resolve through the cache when read; `own` holds the cart's own
-- lines (gpicart's, the menus' short labels) as they are.  A source can also be
-- { source, after = "{PROMPT}" } (the line and what follows it), or a
-- function returning the line, for a line that puts the ROM's text inside
-- the cart's.  Without a cache (the unit tests) a line reads as "[source]",
-- which keeps a test from depending on Polished's wording.
local RomLines = {}

RomLines.romText = nil
RomLines.text = nil

-- The cache's two tables (main.lua, after DataRouting).
function RomLines.bind(romText, text)
  RomLines.romText = type(romText) == "table" and romText or nil
  RomLines.text = type(text) == "table" and text or nil
end

-- The line without the {PROMPT} or {DONE} that closes it: the cart's text
-- boxes wait (or not) on their own.
function RomLines.strip(line)
  return (line:gsub("{PROMPT}$", ""):gsub("{DONE}$", ""))
end

-- The line for `source`, or nil when the cache has none.
function RomLines.get(source)
  local line = RomLines.romText and RomLines.romText[source]
  if type(line) ~= "string" then line = RomLines.text and RomLines.text[source] end
  if type(line) ~= "string" then return nil end
  return RomLines.strip(line)
end

-- The line for `source`, or the stand-in.
function RomLines.line(source)
  return RomLines.get(source) or ("[" .. tostring(source) .. "]")
end

-- {STRBUF} slots as string.format's %s (for the screens that format).
function RomLines.format(line)
  return (line:gsub("%%", "%%%%"):gsub("{STRBUF}", "%%s"))
end

-- A line's slots filled in order: {STRBUF} takes the next value.
function RomLines.fill(line, ...)
  local values, i = { ... }, 0
  return (line:gsub("{STRBUF}", function()
    i = i + 1
    local v = values[i]
    return v ~= nil and tostring(v) or nil
  end))
end

-- A three-line text (lines split by \n and \v) as the two boxes the
-- scrolling box shows: lines 1-2, then lines 2-3.
function RomLines.scrollPages(line)
  local rows = {}
  for row in (line:gsub("\v", "\n") .. "\n"):gmatch("([^\n]*)\n") do rows[#rows + 1] = row end
  if #rows < 3 then return { line } end
  return { rows[1] .. "\n" .. rows[2], rows[2] .. "\n" .. rows[3] }
end

function RomLines.table(sources, own)
  local t = {}
  for k, v in pairs(own or {}) do t[k] = v end
  return setmetatable(t, {
    __index = function(_, key)
      local source = sources[key]
      if type(source) == "function" then return source() end
      if type(source) == "table" then return RomLines.line(source[1]) .. (source.after or "") end
      if source ~= nil then return RomLines.line(source) end
      return nil
    end,
  })
end

return RomLines
