-- The naming screen (docs/dev/naming-plan.md), drawn over the engine's
-- Gen 2 screen: its input, cursor and callers stay, the cart replaces the
-- boards (Polished's), the lengths (in glyphs) and the drawing.
--
--   the bar      20 px, the bag's dark bar: a tile saying what is being named
--                (red for a Pokémon, blue for a person, the box's theme
--                colour for a box), "SEL" and the board's case on a pill at
--                the right
--   the subject  the icon in a small white box (the mini, the walking sprite,
--                the box's glyph), the species with its gender and shiny star
--                or the box's current name, and "5/10" at the right
--   the field    the letters typed, an orange underline on the next slot,
--                grey ones on the rest
--   the board    Polished's nine by five, each cell a white key; the picked
--                one in the bag grid's highlight
--   the buttons  "SEL Shift", "B Del", "START OK" (green), still cursor
--                targets as the engine's bottom row
--
-- Every board cell is one glyph ("é", "'d", "<PK>"), so the length counts
-- glyphs, not bytes.  Naming.state, Naming.layout and Naming.cursorRect are
-- pure (tested without LOVE); Naming.draw walks the list with ui/MonCard.lua.
local MODULE = ...
local RUNTIME = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".")
local ROOT = MODULE and MODULE:gsub("ui%.Naming$", "") or (RUNTIME .. ".")
local Patch = require(ROOT .. "Patch")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local BagIcons = require(ROOT .. "ui.BagIcons")
local Font = require("src.render.Font")
local Runtime = require("src.mods.Runtime")
local Strings = require("src.core.Strings")

local Naming = {}

local function cells(text)
  local out = {}
  for ch in text:gmatch("%S+") do out[#out + 1] = ch end
  return out
end

-- NameInputUpper / NameInputLower.  The blank ninth cell of the third upper
-- row is a space, as in the ROM's tilemap.
Naming.UPPER = {
  cells("A B C D E F G H I"),
  cells("J K L M N O P Q R"),
  { "S", "T", "U", "V", "W", "X", "Y", "Z", " " },
  cells("/ ( ) ¥ <PK> <MN> ★ ♥ ♪"),
  cells("? ! ♂ ♀ . , : & %"),
}
Naming.LOWER = {
  cells("a b c d e f g h i"),
  cells("j k l m n o p q r"),
  cells("s t u v w x y z -"),
  cells("é 'd 'l 'm 'r 's 't 'v 0"),
  cells("1 2 3 4 5 6 7 8 9"),
}

-- The bar tile's label by the kind of name (decision 5); a caller's own
-- prompt is used as it is.
Naming.LABELS = {
  nickname = "Nickname", player = "Your name", rival = "Rival's name",
  mom = "Mom's name", box = "Box name",
}
Naming.PEOPLE = { player = true, rival = true, mom = true }
-- The walking icon's OBJ palette (row of PokegearOBPals) by the player.
Naming.PLAYER_OBJ = { male = 1, female = 2, enby = 3 }
Naming.PLAYER_SPRITE = { male = "SPRITE_CHRIS", female = "SPRITE_KRIS", enby = "SPRITE_CRYS" }

local COL = MonCard.COL
Naming.COLOURS = {
  paper = COL.panel, key = COL.paper, keyLine = { 206, 212, 226 }, rule = COL.rule,
  navy = { 44, 52, 84 }, ink = COL.ink, grey = COL.grey, picked = COL.picked,
  outline = COL.outline, bar = COL.bar, barRule = COL.barRule, tabLabel = COL.tabLabel,
  pill = { 232, 152, 32 }, white = COL.white, gold = COL.gold,
  ok = { 56, 160, 88 }, okHint = { 220, 236, 224 },
  mon = { 216, 56, 48 }, person = { 48, 144, 216 }, box = { 58, 150, 84 },
}
local C = Naming.COLOURS

-- Places, in pixels (the plan's "Design").
Naming.W, Naming.H = 160, 144
Naming.BAR_H, Naming.TILE_X, Naming.TILE_Y = 20, 3, 3
Naming.TILE_PAD = 20 -- the glyph and the margins around the label
Naming.PILL_RIGHT, Naming.PILL_Y, Naming.PILL_H = 157, 5, 10
Naming.ICON_BOX = { x = 8, y = 23, s = 22 }
Naming.ICON_X, Naming.ICON_Y = 11, 26
Naming.SUBJECT_X, Naming.SUBJECT_Y, Naming.COUNTER_RIGHT = 34, 22, 151
Naming.FIELD_X, Naming.FIELD_Y, Naming.FIELD_H = 34, 30, 16
Naming.SLOT, Naming.FIELD_RIGHT = 10, 156
Naming.RULE_Y = 47
Naming.KEY_X, Naming.KEY_Y, Naming.KEY_W, Naming.KEY_H = 9, 50, 14, 13
Naming.KEY_DX, Naming.KEY_DY = 16, 15
Naming.KEYS_BOTTOM = 125 -- a hooked board with more rows squeezes into this
Naming.BUTTON_Y, Naming.BUTTON_H, Naming.BUTTON_W = 127, 13, 46
Naming.BUTTON_X = { 9, 57, 105 }
Naming.BUTTONS = {
  { label = "Shift", hint = "SEL" },
  { label = "Del", hint = "B" },
  { label = "OK", hint = "START", colour = C.ok },
}
Naming.SEL = "SEL"

-- The box's glyph in the icon box: the bar tile's (BagIcons.POCKETS.N_BOX).
Naming.BOX_GLYPH = BagIcons.POCKETS.N_BOX.rows

-- The OBJ rows of the cache's naming palettes (the player's walking icon).
function Naming.palettes(naming)
  local objects = naming and naming.objects
  local function obj(row)
    if not (objects and objects[row * 4 - 3]) then return nil end
    return { objects[row * 4 - 3], objects[row * 4 - 2], objects[row * 4 - 1], objects[row * 4] }
  end
  return { object = obj }
end

-- The glyphs of a name, one per board cell.
function Naming.glyphs(text)
  local out = {}
  local spans = Font.split(text or "")
  for i, span in ipairs(spans) do
    local nextFrom = spans[i + 1] and spans[i + 1].from or (#text + 1)
    out[#out + 1] = text:sub(span.from, nextFrom - 1)
  end
  return out
end

function Naming.length(text) return #Naming.glyphs(text) end

-- Everything but the last glyph.
function Naming.dropLast(text)
  local glyphs = Naming.glyphs(text)
  glyphs[#glyphs] = nil
  return table.concat(glyphs)
end

-- ------------------------------------------------------------ pure parts

-- What the layout needs from the engine's screen.
function Naming.state(screen)
  local onBottom = screen:onBottomRow()
  return {
    kind = screen.cartType or "player",
    label = screen.cartLabel,
    text = screen.text or "",
    maxLength = screen.maxLength or 7,
    lower = screen.lower and true or false,
    rows = screen:rows(),
    row = screen.row or 0,
    col = screen.col or 0,
    bottom = onBottom and screen:bottomTarget() or nil,
    monName = screen.mon and (screen.monName or "") or nil,
    gender = screen.monGender,
    shiny = screen.mon and screen.mon.shiny and true or false,
    boxName = screen.cartBoxName,
    tileColour = screen.cartTileColour,
    icon = screen.iconImage ~= nil,
  }
end

-- The tile's label: the kind's, or the caller's prompt.
function Naming.label(state)
  return state.label or Naming.LABELS[state.kind] or "Name"
end

function Naming.tileColour(state)
  if state.kind == "box" then return state.tileColour or C.box end
  if state.kind == "nickname" or state.monName then return C.mon end
  return C.person
end

-- The rows' pitch and the keys' height: five rows as the plan has them, a
-- hooked board with more rows squeezed into the same room.
function Naming.rowPitch(n)
  if n <= 5 then return Naming.KEY_DY, Naming.KEY_H end
  local pitch = math.max(4, math.floor((Naming.KEYS_BOTTOM - Naming.KEY_Y) / n))
  return pitch, math.max(3, pitch - 2)
end

-- The slots' pitch in the field: 10 px, less when a long maximum would run
-- past the right edge.
function Naming.slotPitch(maxLength)
  local room = Naming.FIELD_RIGHT - Naming.FIELD_X - 6
  return math.max(6, math.min(Naming.SLOT, math.floor(room / math.max(1, maxLength))))
end

-- The rectangle of a key or a button: { x, y, w, h }.
function Naming.keyRect(col, row, nRows)
  local pitch, h = Naming.rowPitch(nRows or 5)
  return { x = Naming.KEY_X + col * Naming.KEY_DX, y = Naming.KEY_Y + row * pitch, w = Naming.KEY_W, h = h }
end
function Naming.buttonRect(target)
  return { x = Naming.BUTTON_X[target], y = Naming.BUTTON_Y, w = Naming.BUTTON_W, h = Naming.BUTTON_H }
end

-- The picked key's or button's rectangle, from the engine's row, col and
-- bottomTarget (state.bottom, nil on a letter row).
function Naming.cursorRect(state)
  if state.bottom then return Naming.buttonRect(state.bottom) end
  return Naming.keyRect(state.col, state.row, #(state.rows or {}))
end

-- A rounded box with a 1 px outline (shared: ui/MailView.lua's letter).
function Naming.box(out, x, y, w, h, fill, line, r)
  if line then
    out[#out + 1] = { rect = line, x = x, y = y, w = w, h = h, r = r }
    out[#out + 1] = { rect = fill, x = x + 1, y = y + 1, w = w - 2, h = h - 2, r = math.max(0, r - 1) }
  else
    out[#out + 1] = { rect = fill, x = x, y = y, w = w, h = h, r = r }
  end
end
local box = Naming.box

-- One key at rectangle `k` with the glyph `ch` (a space key shows a bar,
-- nil an empty key); picked in the bag grid's highlight.  Shared with the
-- mail's board.
function Naming.key(out, k, ch, picked)
  local paper = picked and C.picked or C.key
  box(out, k.x, k.y, k.w, k.h, paper, picked and C.outline or C.keyLine, 3)
  if ch == nil then return end
  if ch == " " then
    out[#out + 1] = { rect = C.grey, x = k.x + 4, y = k.y + k.h - 5, w = 6, h = 1, space = true }
  else
    out[#out + 1] = { call = "glyph", ch = ch, x = k.x + math.floor((k.w - 8) / 2),
      y = k.y + math.floor((k.h - 8) / 2), paper = paper, ink = C.ink, key = ch }
  end
end

-- One button at rectangle `r`: `b` = { label, hint, colour, hintColour }.
-- A coloured button has no outline and white words.  Shared with the mail.
function Naming.button(out, r, b, picked)
  local fill = picked and C.picked or b.colour or C.key
  local line = picked and C.outline or (not b.colour and C.keyLine or nil)
  box(out, r.x, r.y, r.w, r.h, fill, line, 4)
  local onColour = b.colour and not picked
  local tw = SmallFont.width(b.hint) + 3 + SmallFont.width(b.label)
  local tx = r.x + math.floor((r.w - tw) / 2)
  local ty = r.y + math.floor((r.h - SmallFont.HEIGHT) / 2)
  out[#out + 1] = { small = b.hint, x = tx, y = ty, colour = onColour and (b.hintColour or C.okHint) or C.grey }
  out[#out + 1] = { small = b.label, x = tx + SmallFont.width(b.hint) + 3, y = ty,
    colour = onColour and C.white or C.ink, button = b.label }
end

function Naming.bar(out, state)
  out[#out + 1] = { rect = C.bar, x = 0, y = 0, w = Naming.W, h = Naming.BAR_H }
  out[#out + 1] = { rect = C.barRule, x = 0, y = Naming.BAR_H - 1, w = Naming.W, h = 1 }
  local case = state.lower and "abc" or "ABC"
  local pw = SmallFont.width(case) + 8
  local px = Naming.PILL_RIGHT - pw
  out[#out + 1] = { rect = C.pill, x = px, y = Naming.PILL_Y, w = pw, h = Naming.PILL_H, r = 4 }
  out[#out + 1] = { small = case, x = px + 4, y = Naming.PILL_Y + 2, colour = C.white, pill = case }
  local selX = px - 4 - SmallFont.width(Naming.SEL)
  out[#out + 1] = { small = Naming.SEL, x = selX, y = Naming.PILL_Y + 2, colour = C.tabLabel }
  local room = selX - 4 - Naming.TILE_X - Naming.TILE_PAD
  local label = MonCard.fit(Naming.label(state), room)
  out[#out + 1] = { tile = state.kind == "box" and "N_BOX" or "N_PEN", x = Naming.TILE_X, y = Naming.TILE_Y,
    w = SmallFont.width(label) + Naming.TILE_PAD, colour = Naming.tileColour(state), label = label }
end

function Naming.subject(out, state)
  local hasBox = state.kind ~= "trendy" and (state.icon or state.kind == "box")
  if hasBox then
    local b = Naming.ICON_BOX
    box(out, b.x, b.y, b.s, b.s, C.key, C.keyLine, 4)
    if state.kind == "box" then
      out[#out + 1] = { glyph = Naming.BOX_GLYPH, x = b.x + 6, y = b.y + 6, colour = Naming.tileColour(state) }
    else
      out[#out + 1] = { call = "icon", x = Naming.ICON_X, y = Naming.ICON_Y }
    end
  end
  local line = state.monName or (state.kind == "box" and state.boxName) or nil
  local counter = ("%d/%d"):format(Naming.length(state.text), state.maxLength)
  local counterX = Naming.COUNTER_RIGHT - SmallFont.width(counter)
  out[#out + 1] = { small = counter, x = counterX, y = Naming.SUBJECT_Y, colour = C.grey, counter = counter }
  if not line or line == "" then return end
  local mark, markColour = MonCard.gender(state.gender)
  local tail = (mark and SmallFont.width(mark) + 2 or 0) + (state.shiny and SmallFont.width("★") + 2 or 0)
  line = MonCard.fit(line, counterX - 4 - Naming.SUBJECT_X - tail)
  out[#out + 1] = { small = line, x = Naming.SUBJECT_X, y = Naming.SUBJECT_Y, colour = C.grey, subject = line }
  local x = Naming.SUBJECT_X + SmallFont.width(line) + 2
  if mark then
    out[#out + 1] = { small = mark, x = x, y = Naming.SUBJECT_Y, colour = markColour, gender = mark }
    x = x + SmallFont.width(mark) + 2
  end
  if state.shiny then
    out[#out + 1] = { small = "★", x = x, y = Naming.SUBJECT_Y, colour = C.gold, shiny = true }
  end
end

function Naming.field(out, state)
  local n = state.maxLength
  local pitch = Naming.slotPitch(n)
  local x, y = Naming.FIELD_X, Naming.FIELD_Y
  box(out, x, y, n * pitch + 6, Naming.FIELD_H, C.key, C.navy, 3)
  local glyphs = Naming.glyphs(state.text)
  for i = 1, n do
    local sx = x + 4 + (i - 1) * pitch
    if glyphs[i] then
      out[#out + 1] = { call = "glyph", ch = glyphs[i], x = sx, y = y + 3, paper = C.key, ink = C.ink }
    elseif i == #glyphs + 1 then
      out[#out + 1] = { rect = C.outline, x = sx, y = y + 11, w = 7, h = 2, next = i }
    else
      out[#out + 1] = { rect = C.rule, x = sx, y = y + 12, w = 7, h = 1 }
    end
  end
  out[#out + 1] = { rect = C.rule, x = 0, y = Naming.RULE_Y, w = Naming.W, h = 1 }
end

function Naming.board(out, state)
  local rows = state.rows or {}
  for r, line in ipairs(rows) do
    for c = 1, 9 do
      local ch = line[c]
      if ch ~= nil and ch ~= "" then
        local picked = not state.bottom and state.row == r - 1 and state.col == c - 1
        Naming.key(out, Naming.keyRect(c - 1, r - 1, #rows), ch, picked)
      end
    end
  end
end

function Naming.buttons(out, state)
  for t, b in ipairs(Naming.BUTTONS) do
    Naming.button(out, Naming.buttonRect(t), b, state.bottom == t)
  end
end

-- The whole screen as a draw list (ui/MonCard.lua's format, plus
-- { call = "glyph", ch, x, y, paper, ink } for the game's font).
function Naming.layout(state)
  local out = {}
  out[#out + 1] = { rect = C.paper, x = 0, y = 0, w = Naming.W, h = Naming.H }
  Naming.bar(out, state)
  Naming.subject(out, state)
  Naming.field(out, state)
  Naming.board(out, state)
  Naming.buttons(out, state)
  return out
end

-- ------------------------------------------------------------ the engine

function Naming.apply(mod, cache, Log)
  local game = mod.game
  if not game then return false end
  local NamingScreen = require("src.ui.gen2.NamingScreen")
  local Chrome = require("src.ui.gen2.Chrome")
  local title = cache:data("title") or {}
  local pals = Naming.palettes(title.naming)
  local data = game.data or {}
  local font = Naming.fontFallback(cache)
  if font then font.root = cache.root or "" end

  local function sameGrid(grid) return grid end

  local function spriteImage(name)
    local def = data.gen2Sprites and data.gen2Sprites[name]
    if not (def and def.image) then return nil end
    local ok, img = pcall(require("src.render.Assets").image, def.image)
    return ok and img or nil
  end

  local new = Patch.original(NamingScreen, "new")
  Patch.wrap(NamingScreen, "new", function(g, opts)
    local self = new(g, opts)
    opts = opts or {}
    self.cartType = opts.type or "player"
    self.cartLabel = opts.prompt and Strings(opts.prompt) or nil
    self.cartBoxName = opts.boxName
    self.cartTileColour = opts.tileColour
    self.cartFont = font
    if self.cartType == "player" then
      -- _GetPlayerIcon and the walk by the player: Crys too.
      local gender = self.gender or "male"
      self.iconImage = spriteImage(Naming.PLAYER_SPRITE[gender] or "SPRITE_CHRIS") or self.iconImage
      self.iconColors = pals.object(Naming.PLAYER_OBJ[gender] or 1) or self.iconColors
    elseif self.cartType == "rival" then
      self.iconColors = pals.object(1) or self.iconColors
    elseif self.cartType == "mom" and not self.iconImage then
      self.iconImage = spriteImage("SPRITE_MOM")
      self.iconColors = self.iconColors or pals.object(1)
    end
    if self.mon and Naming.monIcon then Naming.monIcon(self, cache) end
    return self
  end)

  Patch.replace(NamingScreen, "rows", function(self)
    local base = self.lower and Naming.LOWER or Naming.UPPER
    if not Runtime.wantsHook("ui.naming.grid") then return base end
    local hooked = Runtime.call("ui.naming.grid", sameGrid, base, {
      lower = self.lower and true or false, title = self.prompt,
      maxLen = self.maxLength, box = self.isBox, game = self.game,
    })
    if type(hooked) ~= "table" or #hooked == 0 then return base end
    return hooked
  end)

  -- NamingScreen_TryAddCharacter: full is full, in glyphs; the first letter
  -- switches to lower case.
  Patch.replace(NamingScreen, "addCharacter", function(self, ch)
    if not ch then return false end
    if Naming.length(self.text) >= self.maxLength then return false end
    self.text = self.text .. ch
    if Naming.length(self.text) >= self.maxLength then
      -- .start: the cursor parks on OK.
      self.row = self:bottomRow()
      self.col = 6
    elseif not self.lower and Naming.length(self.text) == 1 then
      self.lower = true
    end
    return true
  end)

  -- NamingScreen_DeleteCharacter, then .b: nothing left switches to upper case.
  Patch.replace(NamingScreen, "deleteCharacter", function(self)
    if #self.text == 0 then return end
    self.text = Naming.dropLast(self.text)
    if self.lower and #self.text == 0 then self.lower = false end
  end)

  local update = Patch.original(NamingScreen, "update")
  Patch.wrap(NamingScreen, "update", function(self, dt)
    -- The engine's own "full" check counts bytes; addCharacter parks the
    -- cursor itself, so a multi-byte glyph must not trip it early.
    local input = self.game and self.game.input
    if input and input:wasPressed("a") and not self:onBottomRow() then
      self.clock = (self.clock or 0) + 1
      self:addCharacter(self:characterAt(self.col, self.row))
      return
    end
    return update(self, dt)
  end)

  -- Decision 7: the neutral paper, inside the 160 px and around it.
  Patch.replace(NamingScreen, "paperColor", function(_self)
    return { C.paper[1], C.paper[2], C.paper[3] }
  end)

  Patch.replace(NamingScreen, "drawPanel", function(self) Naming.draw(self) end)

  Patch.replace(NamingScreen, "drawWidescreen", function(self, winW, winH)
    Chrome.withPanel(winW, winH, C.paper[1] / 255, C.paper[2] / 255, C.paper[3] / 255,
      function() Naming.draw(self) end)
  end)

  if Log then Log.say("naming: the cart's naming screen") end
  return true
end

-- The mon's mini in its own colours (LoadNamingScreenMonMini, OBJ 2+).
function Naming.monIcon(self, cache)
  local ok, icons = pcall(cache.data, cache, "icons")
  icons = ok and icons or {}
  local mon = self.mon
  local forms = icons.forms and icons.forms[mon.species]
  local entry = (forms and mon.form and forms[mon.form]) or (icons.species and icons.species[mon.species])
  local path = entry and (entry.mini or entry.icon)
  if path then
    local loaded, img = pcall(love.graphics.newImage, cache:assetPath(path))
    if loaded then
      img:setFilter("nearest", "nearest")
      self.iconImage = img
      self.iconTrueColor = false
    end
  end
  local Palettes = require("src.world.gen2.Palettes")
  local data = self.game and self.game.data or {}
  local c = Palettes.monColors(data.gen2Palettes, mon.species, mon.shiny)
  local WHITE, BLACK = { 255, 255, 255 }, { 0, 0, 0 }
  if not c then
    local okP, pokemon = pcall(cache.data, cache, "pokemon")
    local def = okP and pokemon and pokemon[mon.species]
    local pair = def and def.palettes and ((mon.shiny and def.palettes.shiny) or def.palettes.normal)
    if pair and pair[1] and pair[2] then c = { WHITE, pair[1], pair[2], BLACK } end
  end
  if c then self.iconColors = { WHITE, c[2], c[3], BLACK } end
end

-- The engine's font is Crystal's, which has no "★", "♥", "♪" or "%": those
-- cells draw from Polished's own font sheet (the cache's font.lua charmap).
function Naming.fontFallback(cache)
  local ok, font = pcall(cache.data, cache, "font")
  if not (ok and type(font) == "table" and font.charmap and font.image) then return nil end
  local codes = {}
  for _, entry in ipairs(font.charmap) do
    if entry.seq and entry.code and codes[entry.seq] == nil then codes[entry.seq] = entry.code end
  end
  return {
    codes = codes, path = font.image, base = font.mainBase or 128,
    perRow = font.glyphsPerRow or 16, count = font.glyphs or 0,
  }
end

-- True when the engine's font draws `ch` as a blank.
function Naming.missing(ch)
  if ch == " " or ch == "" then return false end
  local ok, codes = pcall(Font.encode, ch)
  if not ok or not codes then return false end
  for _, code in ipairs(codes) do
    if code ~= 127 then return false end
  end
  return true
end

-- ------------------------------------------------------------ drawing

local function withPalette(colors, fn)
  local GbcPalette = require("src.render.GbcPalette")
  if colors and GbcPalette.available() then GbcPalette.with(colors, fn) else fn() end
end

-- One board glyph at pixel (x, y), `ink` on `paper`: the engine's font, or
-- Polished's sheet for what the engine's lacks (decision 9).
function Naming.drawGlyph(self, ch, x, y, paper, ink)
  local G = love.graphics
  local Chrome = require("src.ui.gen2.Chrome")
  local palette = { paper, paper, paper, ink }
  local fb = self.cartFont
  local code = fb and fb.codes[ch]
  local index = code and code - fb.base
  if fb and index and index >= 0 and index < fb.count and Naming.missing(ch) then
    if fb.image == nil then
      local ok, img = pcall(require("src.render.Assets").image, fb.root .. fb.path)
      fb.image = ok and img or false
    end
    if fb.image then
      fb.quads = fb.quads or {}
      local q = fb.quads[index]
      if not q then
        local w, h = fb.image:getDimensions()
        q = G.newQuad((index % fb.perRow) * 8, math.floor(index / fb.perRow) * 8, 8, 8, w, h)
        fb.quads[index] = q
      end
      withPalette(palette, function()
        G.setColor(1, 1, 1, 1)
        G.draw(fb.image, q, x, y)
      end)
      return
    end
  end
  G.push()
  G.translate(x, y)
  Chrome.printThrough(ch, 0, 0, palette, false, true)
  G.pop()
end

function Naming.drawIcon(self, x, y)
  local G = love.graphics
  local img = self.iconImage
  if not img then return end
  local GbcPalette = require("src.render.GbcPalette")
  local w, h = img:getDimensions()
  local frameY = self:iconFrame() * 16
  if frameY + 16 > h then frameY = 0 end
  self.cartIconQuad = self.cartIconQuad or G.newQuad(0, 0, 16, 16, w, h)
  self.cartIconQuad:setViewport(0, frameY, math.min(16, w), math.min(16, h), w, h)
  G.setColor(1, 1, 1, 1)
  if self.iconColors and GbcPalette.available() and not (self.iconTrueColor and GbcPalette.mode == "gbc") then
    GbcPalette.with(self.iconColors, function() G.draw(img, self.cartIconQuad, x, y) end)
  else
    G.draw(img, self.cartIconQuad, x, y)
  end
end

function Naming.draw(self)
  MonCard.draw(Naming.layout(Naming.state(self)), {
    icon = function(d) Naming.drawIcon(self, d.x, d.y) end,
    glyph = function(d) Naming.drawGlyph(self, d.ch, d.x, d.y, d.paper, d.ink) end,
  })
  love.graphics.setColor(1, 1, 1, 1)
end

return Naming
