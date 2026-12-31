-- The text audit (phase 27, PR 6): every string of the cart's that reaches
-- a text box, checked against the box.
--
--   luajit tools/text_audit.lua            the report; exit 1 on a finding
--   POKEPORT_POLISHED_CACHE=<cache> ...    also every glyph against the font
--
-- What it reads:
--   * box     every string literal under cart/runtime with a \n, \f or \v
--             in it (the cart writes its text box lines that way), and every
--             string of a module's TEXT table and of the visitors' LINES;
--   * a few lists with a width of their own (MENUS below): the GUIDE's
--             titles, the missions' AGENDA rows.
--
-- What it checks:
--   * a line (between \n, \v and \f) at most 18 glyphs in a box, the
--     list's width elsewhere;
--   * at most two lines between \f and \v breaks (what the box shows at
--     once);
--   * with a cache, every glyph in the font's charmap (the same longest-match
--     the engine's text uses).
--
-- A format directive is filled before it is measured: %s with the longest
-- name the game allows (10, a Pokemon's nickname) unless FILL names the
-- string's own (7 for a player's name, 12 for an item's ...), %d with three
-- digits unless FILL says more.  A string the tool cannot judge (a format
-- built at run time) goes in SKIP with its reason.
local Audit = {}

Audit.WIDTH = 18
Audit.NAME = 10
Audit.DIGITS = 3
Audit.ROOT = "cart/runtime"

-- Fills for strings whose %s is not a Pokemon's name: file -> { [the
-- string's start] = { s = n or { n, n, ... } (one per %s, in
-- order), d = n } }.  Each says whose name it is.
Audit.FILL = {
  ["cart/runtime/HouseLot.lua"] = {
    ["%s received\n%s."] = { s = { 7, 12 } },                 -- the player, an item
  },
  ["cart/runtime/Heist.lua"] = {
    ["%s received\n%s%s!"] = { s = { 7, 3, 12 } },            -- the player, "n ", an item
    ["%s received\n%s!"] = { s = { 7, 10 } },                  -- the player, a Pokemon
  },
  ["cart/runtime/HoneyTree.lua"] = {
    ["%s:\n¥%s. Spread it?"] = { s = { 13, 5 } },             -- a honey (Starter Honey), a price
    ["The %s\nhas %d %s left."] = { s = { 13, 6 }, d = 1 },     -- a honey, 1-3 "visits"
  },
  ["cart/runtime/HouseServices.lua"] = {
    ["%s\nin the basement:\v¥%s."] = { s = { 16, 7 } },     -- an upgrade's name, a price
    ["Four more plots\nin the g"] = { s = { 7 } },           -- a price
    ["A Day Care in a\nsecond b"] = { s = { 7 } },         -- a price
    ["A record player\nfor yo"] = { s = { 7 } },         -- a price
    ["Stones and held\nitems f"] = { s = { 7 } },        -- a price
    ["Candies for your\nclerk"] = { s = { 7 } },         -- a price
    ["A gardener for\nyour b"] = { s = { 7 } },          -- a price
  },
  ["cart/runtime/battle/HeldItems2.lua"] = {
    ["%s went\nback to %s!"] = { s = { 10, 7 } },             -- a Pokemon, the player
  },
  ["cart/runtime/challenge/Runs.lua"] = {
    ["Only %s-type\nPokémon. Mo"] = { s = { 8 } },           -- a type
    ["Your %s run\nis complete!"] = { s = { 8 } },            -- a challenge's name
  },
  ["cart/runtime/DayCareBox.lua"] = {
    ["%s was\nsent to %s."] = { s = { 10, 8 } },              -- a Pokemon, a box's name
  },
  ["cart/runtime/HouseVisitors.lua"] = {
    ["Visitor: %s"] = { s = { 8 } },                           -- a visitor's name (PROF.ELM)
  },
}

-- Strings the audit leaves alone: file -> { [prefix] = reason }.
Audit.SKIP = {
  ["cart/runtime/ui/Summary.lua"] = {
    ["Attack\nDefense\nSp.Atk\nS"] = "the stat names' column on the summary, not a box",
  },
  ["cart/runtime/HouseDayCare.lua"] = {
    ["Home: %s +%d"] = "an AGENDA row, wrapped in two by Agenda.wrap (its test checks the rows)",
  },
  ["cart/runtime/RomTextFixes.lua"] = {
    ["Attack\nDefense\nSp.Atk\nS"] = "the stat names' column on the stats page, not a box",
  },
  ["cart/runtime/Magikarp.lua"] = {
    ["Current Record\012{STRBUF}"] = "the ROM's line, a fallback when the cache lacks it",
  },
}

-- Files whose strings are not the cart's writing: the engine's own ids
-- mapped to the ROM's labels, whose text comes from the player's ROM.
Audit.SKIP_FILES = {
  ["cart/runtime/FieldMoveRules.lua"] = "the engine's field-move ids, mapped to the ROM's labels",
  ["cart/runtime/BattleTexts.lua"] = "the engine's battle ids, mapped to the ROM's labels",
  ["cart/runtime/RadioTexts.lua"] = "the engine's radio lines, mapped to the ROM's labels",
  ["cart/runtime/voxel/HouseScan.lua"] = "the house scan's report for tools/voxel_houses.lua, never shown in the game",
  ["cart/runtime/audio/CapSongs.lua"] = "Cap's songs in note notation (audio/CrystalSong.lua), never shown",
  ["cart/runtime/audio/LaserSongs.lua"] = "Laser's songs in note notation (audio/CrystalSong.lua), never shown",
}

-- Files whose lines another reader pages two at a time, whatever the
-- breaks: only their widths are checked.
Audit.PAGED = {
  ["cart/runtime/MysteryGift.lua"] = "Gift.pages: two lines a page in the PC's own box",
}

-- "#" prints as POKé (the engine's Font MACRO_TEXT, as Crystal's charmap).
-- The engine's and the cart's {TOKENS}: the glyphs each one stands for at
-- most (a player 7, a Pokemon 10, an item 12, a number 3; DONE and PROMPT
-- print nothing).
Audit.TOKENS = {
  PLAYER = 7, RIVAL = 7, MON = 10, STRBUF = 10, PRICE = 7, USER = 10, TARGET = 10, ITEM = 12, NUM = 3, N = 3,
  BP = 3, WINS = 3, DONE = 0, PROMPT = 0, TYPE = 8, PLURAL = 1, LEADER = 10, GYM = 10, KIND = 10,
  BADGE = 11, WHO = 10, LV = 3, BEST = 2, RUNS = 4, NOBAG = 4, MOSTBP = 5, D1 = 10, D2 = 10, D3 = 10,
}

-- ------------------------------------------------------------ the lexer

local ESC = { n = "\n", f = "\f", v = "\v", t = "\t", r = "\r", a = "\a", b = "\b",
  ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }

-- The short string literals of a Lua source: { text, line, raw } in order.
-- Comments and long strings are skipped.
function Audit.literals(src)
  local out, i, n, line = {}, 1, #src, 1
  while i <= n do
    local c = src:sub(i, i)
    if c == "\n" then
      line = line + 1
      i = i + 1
    elseif src:sub(i, i + 1) == "--" then
      local eq = src:match("^%[(=*)%[", i + 2)
      if eq then
        local close = src:find("]" .. eq .. "]", i, true) or n
        for _ in src:sub(i, close):gmatch("\n") do line = line + 1 end
        i = close + #eq + 2
      else
        local e = src:find("\n", i, true) or n + 1
        i = e
      end
    elseif c == "[" and src:match("^%[=*%[", i) then
      local eq = src:match("^%[(=*)%[", i)
      local close = src:find("]" .. eq .. "]", i, true) or n
      for _ in src:sub(i, close):gmatch("\n") do line = line + 1 end
      i = close + #eq + 2
    elseif c == '"' or c == "'" then
      local q, j, buf, start = c, i + 1, {}, line
      while j <= n do
        local d = src:sub(j, j)
        if d == q then break end
        if d == "\\" then
          local e = src:sub(j + 1, j + 1)
          if e:match("%d") then
            local digits = src:match("^%d%d?%d?", j + 1)
            buf[#buf + 1] = string.char(tonumber(digits) % 256)
            j = j + 1 + #digits
          elseif e == "x" then
            buf[#buf + 1] = string.char(tonumber(src:sub(j + 2, j + 3), 16) or 0)
            j = j + 4
          elseif e == "z" then
            j = j + 2
            while src:sub(j, j):match("%s") do j = j + 1 end
          else
            buf[#buf + 1] = ESC[e] or e
            if e == "\n" then line = line + 1 end
            j = j + 2
          end
        else
          buf[#buf + 1] = d
          j = j + 1
        end
      end
      out[#out + 1] = { text = table.concat(buf), line = start }
      i = j + 1
    else
      i = i + 1
    end
  end
  return out
end

-- ------------------------------------------------------------ the checks

local function utf8chars(s)
  local out = {}
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = ch end
  return out
end

function Audit.width(s) return #utf8chars(s) end

-- The string with its directives filled.
function Audit.fill(text, fill)
  fill = fill or {}
  local digits = string.rep("8", fill.d or Audit.DIGITS)
  local nth = 0
  local function name()
    nth = nth + 1
    local n = fill.s
    if type(n) == "table" then n = n[nth] end
    return string.rep("W", n or Audit.NAME)
  end
  text = text:gsub("{([A-Z_0-9]+)}", function(t) return string.rep("W", Audit.TOKENS[t] or Audit.NAME) end)
  -- "#" prints as POKé; a <PK>-style glyph is one tile.
  text = text:gsub("#", "POKe"):gsub("<[A-Z]+>", "W")
  return (text:gsub("%%(%-?%d*)([sd%%])", function(w, k)
    if k == "%" then return "%" end
    local width = tonumber(w)
    if k == "s" then
      if width then return string.rep("W", math.abs(width)) end
      return name()
    end
    return width and string.rep("8", math.abs(width)) or digits
  end))
end

-- An encoder over a charmap ({ seq, code }): text -> list of codes or false.
function Audit.encoder(charmap)
  local bySeq, longest = {}, 1
  for _, e in ipairs(charmap or {}) do
    if e.seq and e.code then
      bySeq[e.seq] = e.code
      longest = math.max(longest, #e.seq)
    end
  end
  bySeq[" "] = bySeq[" "] or 0x7f
  return function(text)
    local missing, i = {}, 1
    while i <= #text do
      local len
      for k = math.min(longest, #text - i + 1), 1, -1 do
        if bySeq[text:sub(i, i + k - 1)] then len = k break end
      end
      if not len then
        local b = text:byte(i)
        len = (b >= 0xf0 and 4) or (b >= 0xe0 and 3) or (b >= 0xc0 and 2) or 1
        missing[#missing + 1] = text:sub(i, i + len - 1)
      end
      i = i + len
    end
    return missing
  end
end

-- The findings for one box text: { problem } strings.
function Audit.checkBox(text, opts)
  opts = opts or {}
  local width = opts.width or Audit.WIDTH
  local found = {}
  local filled = Audit.fill(text, opts.fill)
  -- A run between \f and \v breaks is what the box shows at once: two lines.
  local lines = 0
  for piece, sep in (filled .. "\0"):gmatch("([^\n\v\f%z]*)([\n\v\f%z])") do
    if Audit.width(piece) > width then
      found[#found + 1] = ("line %q is %d wide (%d)"):format(piece, Audit.width(piece), width)
    end
    lines = lines + 1
    local most = opts.lines or 2
    if lines > most then
      found[#found + 1] = ("%q is line %d of a box of %d"):format(piece, lines, most)
    end
    if sep == "\f" or (sep == "\v" and not opts.lines) then lines = 0 end
  end
  if opts.encode then
    local bare = text:gsub("{[A-Z_0-9]+}", ""):gsub("#", "POK\195\169"):gsub("%%%-?%d*[sd]", ""):gsub("%%%%", "%%"):gsub("[\n\f\v]", "")
    local missing = opts.encode(bare)
    if #missing > 0 then
      found[#found + 1] = ("glyphs not in the font: %s"):format(table.concat(missing, " "))
    end
  end
  return found
end

-- ------------------------------------------------------------ the sources

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- The cart's Lua files under `root`, sorted.
function Audit.files(root)
  root = root or Audit.ROOT
  local p = io.popen(('find "%s" -name "*.lua" | sort'):format(root))
  local out = {}
  for line in p:lines() do out[#out + 1] = line end
  p:close()
  return out
end

-- Whether a literal is a text box's: a break in it, words, and nothing of a
-- Lua pattern or a format other than %s, %d and %%.
function Audit.isText(text)
  if not text:find("[\n\f\v]") then return false end
  if not text:find("%a%a") then return false end
  if text:find("[%[%]%^%$]") then return false end
  for spec in text:gmatch("%%(.)") do
    if not spec:match("[sd%%%-%d]") then return false end
  end
  return true
end

-- The entry of `map[file]` whose key starts `text`.
local function lookup(map, file, text)
  for key, v in pairs(map[file] or {}) do
    if text:sub(1, #key) == key then return v end
  end
  return nil
end

-- Every text to check: { file, line, text, opts }.
function Audit.collect(opts)
  opts = opts or {}
  local items, seen = {}, {}
  local function add(file, line, text, o)
    local key = file .. "\0" .. text
    if seen[key] or Audit.SKIP_FILES[file] then return end
    seen[key] = true
    if lookup(Audit.SKIP, file, text) then return end
    o = o or {}
    o.fill = o.fill or lookup(Audit.FILL, file, text)
    if Audit.PAGED[file] and not o.lines then o.lines = math.huge end
    items[#items + 1] = { file = file, line = line, text = text, opts = o }
  end
  -- The literals with a box's breaks in them.
  for _, file in ipairs(Audit.files(opts.root)) do
    local src = readFile(file) or ""
    for _, lit in ipairs(Audit.literals(src)) do
      if Audit.isText(lit.text) then add(file, lit.line, lit.text) end
    end
  end
  -- The TEXT tables and the visitors' lines, one string at a time.
  local function walk(file, t, seenT)
    seenT = seenT or {}
    if seenT[t] then return end
    seenT[t] = true
    for _, v in pairs(t) do
      -- A ROM label ("_DeleterIntroText") is the ROM's text, not a line.
      -- A script key ("cart:heist:gruntwin") is not a line either.
      if type(v) == "string" and not v:match("^[%w_]+$") and not v:match("^cart:") then add(file, 0, v)
      elseif type(v) == "table" then walk(file, v, seenT) end
    end
  end
  for _, file in ipairs(Audit.files(opts.root)) do
    local src = readFile(file) or ""
    if src:find("%.TEXT = {") or src:find("%.LINES = {") then
      local name = file:gsub("%.lua$", ""):gsub("/", ".")
      local ok, m = pcall(require, name)
      if ok and type(m) == "table" then
        if type(m.TEXT) == "table" then walk(file, m.TEXT) end
        if file:find("HouseVisitors") and type(m.LINES) == "table" then walk(file, m.LINES) end
      end
    end
  end
  -- The lists with their own widths.
  -- (The options' descriptions are the OPTIONS footer's, in the small
  -- font: tests/polished_cart_optionsview_test.lua checks they fit.)
  local okG, Guide = pcall(require, "cart.runtime.Guide")
  if okG then
    for _, e in ipairs(Guide.ENTRIES) do
      add("cart/runtime/Guide.lua", 0, e.title, { width = 16, lines = 1 })
      for _, l in ipairs(Guide.page(e, 17)) do add("cart/runtime/Guide.lua", 0, l, { width = 17, lines = 1 }) end
    end
  end
  local okM, Missions = pcall(require, "cart.runtime.Missions")
  if okM then
    for _, k in pairs(Missions.KINDS) do
      -- The AGENDA's row: the label (a type's name, 8 at most) and "n/n",
      -- and the board's line, with the kind's largest count.
      local most = 0
      for _, n in ipairs(k.ns or {}) do most = math.max(most, n) end
      local label = k.label:gsub("%%s", "ELECTRIC")
      add("cart/runtime/Missions.lua", 0, ("%s %d/%d"):format(label, most, most), { lines = 1 })
      add("cart/runtime/Missions.lua", 0, k.line, { lines = 1, fill = { s = 8, d = #tostring(most) } })
    end
  end
  return items
end

-- The charmap from a cache, or nil.
function Audit.charmap(cacheDir)
  if not cacheDir or cacheDir == "" then return nil end
  local ok, font = pcall(dofile, cacheDir .. "/data/generated/font.lua")
  return ok and type(font) == "table" and font.charmap or nil
end

-- The findings: { file, line, text, problem }.
function Audit.run(opts)
  opts = opts or {}
  local charmap = opts.charmap
  if charmap == nil then charmap = Audit.charmap(os.getenv("POKEPORT_POLISHED_CACHE")) end
  local encode = charmap and Audit.encoder(charmap) or nil
  local out = {}
  local items = Audit.collect(opts)
  for _, it in ipairs(items) do
    it.opts.encode = encode
    for _, problem in ipairs(Audit.checkBox(it.text, it.opts)) do
      out[#out + 1] = { file = it.file, line = it.line, text = it.text, problem = problem }
    end
  end
  return out, #items, encode ~= nil
end

function Audit.report(findings)
  local lines = {}
  for _, f in ipairs(findings) do
    lines[#lines + 1] = ("%s:%d: %s"):format(f.file, f.line, f.problem)
  end
  return table.concat(lines, "\n")
end

if arg and arg[0] and arg[0]:find("text_audit%.lua$") and not ... then
  package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
  local findings, n, glyphs = Audit.run()
  if #findings > 0 then print(Audit.report(findings)) end
  print(("text audit: %d texts, %d findings%s"):format(n, #findings, glyphs and "" or " (no cache: glyphs not checked)"))
  os.exit(#findings == 0 and 0 or 1)
end

return Audit
