-- Polished's battle HUD and move info box.
--
-- Polished redrew Crystal's HUD (engine/battle/core.asm DrawEnemyHUD,
-- DrawPlayerHUD, PrintPlayerHUD; engine/battle/trainer_huds.asm): no frame
-- under either HUD, the level, gender and shiny star moved, the status as a
-- coloured two-tile icon instead of a three-letter tag, an "HP" badge and a
-- bar with rounded ends, a seven-tile exp bar with its own "EXP" badge that
-- fills left to right, and the HP digits in two fixed three-column fields.
-- The move info box (MoveInfoBox) shows the category and type icons, power
-- and accuracy, and the PP.
--
-- Everything drawn here is the player's ROM: the tiles are BattleExtrasGFX
-- (vTiles2 $5f..$7e, constants/charmap.asm; the cache's sheet starts with
-- the gender signs and the star the game loads before it), StatusIconGFX and
-- EnemyStatusIconGFX, TypeIconGFX and CategoryIconGFX, the weather icons,
-- all from the cache's menu_gfx catalogue; the colours are the cache's
-- battle_ui.lua (HPBarInteriorPals, GenderAndExpBarPals, StatusIconPals,
-- CategoryIconPals, TypeIconPals), laid over the screen the way
-- _CGB_FinishBattleScreenLayout's attribute map does.
--
-- Mechanism: BattleState:drawEnemyHud, drawPlayerHud and drawMoveInfoBox are
-- replaced (patches, in docs/dev/cart-seams.md).  They keep the
-- engine's own state (the chased HP and exp, the cleared-HUD flags, the
-- ball rows) and its helpers (Chrome, Font, BattleHud's ball row).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Hud = {}

-- The stat tags (ui/StatTags.lua), drawn after each HUD.
Hud.StatTags = require((...):match("^(.-)[^%.]+$") .. "StatTags")
-- The battle cards (ui/BattleCards.lua), drawn in place of this HUD while
-- they are on.
Hud.Cards = require((...):match("^(.-)[^%.]+$") .. "BattleCards")
local SmallFont = require((...):match("^(.-)[^%.]+$") .. "SmallFont")
local BoxCard = require((...):match("^(.-)[^%.]+$") .. "BoxCard")
-- START on the menu: the INFO panel over the scene.
local InfoCards = require((...):match("^(.-)[^%.]+$") .. "InfoCards")
local InfoPanel = require((...):match("^(.-)ui%.[^%.]+$") .. "battle.InfoPanel")

-- Tile ids, as constants/charmap.asm names them (BATTLEEXTRA_GFX_START $5f).
Hud.FIRST = 0x5f
Hud.MALE, Hud.FEMALE, Hud.STAR, Hud.BALL = 0x5f, 0x60, 0x61, 0x62
Hud.HP1, Hud.HP2, Hud.NOHP, Hud.FULLHP, Hud.HPEND = 0x63, 0x64, 0x65, 0x6d, 0x6e
Hud.BORDER_LEFT, Hud.BORDER_BAR, Hud.BORDER_RIGHT = 0x6f, 0x70, 0x71
Hud.XP1, Hud.XP2, Hud.NOXP, Hud.FULLXP, Hud.XPEND = 0x73, 0x74, 0x75, 0x7d, 0x7e

Hud.HP_CELLS = 6       -- HP_BAR_LENGTH
Hud.EXP_CELLS = 7      -- PlaceExpBar: ld c, 7
Hud.EXP_PIXELS = 56    -- CalcExpBar: 7 tiles * 8 px

-- GetStatusConditionIndex (engine/pokemon/mon_stats.asm).
Hud.STATUS_INDEX = { poison = 1, paralyze = 2, sleep = 3, burn = 4, freeze = 5, toxic = 6 }
Hud.STATUS_KEY = { [0] = "OK", "PSN", "PAR", "SLP", "BRN", "FRZ", "TOX", "FNT" }

-- LoadWeatherIconSprite: the graphic and its object palette.
Hud.WEATHER = {
  rain = { "WeatherRainIconGFX", "PAL_BATTLE_OB_BLUE" },
  sun = { "WeatherSunIconGFX", "PAL_BATTLE_OB_YELLOW" },
  sandstorm = { "WeatherSandstormIconGFX", "PAL_BATTLE_OB_BROWN" },
  hail = { "WeatherHailIconGFX", "PAL_BATTLE_OB_GRAY" },
}
-- .WeatherIconOAMData: OAM (y $80, x $14), so screen pixel (12, 112).
Hud.WEATHER_X, Hud.WEATHER_Y = 0x14 - 8, 0x80 - 16
-- gpicart (2026-12-07): Polished's spot is where SELECT's item is now, so
-- the icon goes up beside the enemy's name, as the 3D chip by its card:
-- after the shiny star's column (tile 10) on the name's and the level's
-- rows, a column further for a ten-letter name.
Hud.WEATHER_TOP_X, Hud.WEATHER_TOP_Y = 80, 0

-- Where the weather icon goes beside an enemy named `name`.
function Hud.weatherAt(name)
  local x = Hud.WEATHER_TOP_X
  if name and #name >= 10 then x = x + 8 end
  return x, Hud.WEATHER_TOP_Y
end

local WHITE, BLACK = { 255, 255, 255 }, { 0, 0, 0 }

-- ------------------------------------------------------------ SELECT's item
--
-- The classic menu's bottom box: the message box across, the menu's box
-- over it from the engine's MENU_BOX_X (tile 8, plus the wide screen's extra
-- columns).  On the menu the message is blank, so the left part is free:
-- the key cap and the count on its first text row, the name on its second
-- (docs/dev/quick-item-hint-plan.md).
Hud.MENU_BOX_X = 8
Hud.QUICK_X, Hud.QUICK_Y, Hud.QUICK_NAME_Y = 8, 105, 120

-- The draws (ui/BattleCards.lua's records) for `hint` = { name, count } in
-- the left part, `ox` extra columns; `col` = { cap, ink, grey, paper }.
function Hud.quickLayout(hint, ox, col)
  local x = Hud.QUICK_X
  local room = (Hud.MENU_BOX_X + (ox or 0)) * 8 - x - 4
  local key = "SELECT"
  local keyW = SmallFont.width(key) + 6
  local out = {}
  out[#out + 1] = { rect = col.cap, x = x, y = Hud.QUICK_Y, w = keyW, h = 9, r = 3, key = true }
  out[#out + 1] = { small = key, x = x + 3, y = Hud.QUICK_Y + 1, colour = col.paper }
  local count = "\195\151" .. tostring(hint.count)
  if keyW + 3 + SmallFont.width(count) <= room then
    out[#out + 1] = { small = count, x = x + keyW + 3, y = Hud.QUICK_Y + 1, colour = col.grey, count = true }
  end
  out[#out + 1] = { small = SmallFont.fit(hint.name, room), x = x, y = Hud.QUICK_NAME_Y, colour = col.ink,
    name = true }
  return out, room
end

-- The colours from the text box's palette (BoxCard's card): the key cap in
-- its outline, the name in its ink, the count in its shadow.
function Hud.quickColours(palette, mode, resolved)
  local c = BoxCard.colours(palette, nil, mode, resolved)
  local ink = (type(resolved) == "table" and resolved[4]) or c.outline
  return { cap = c.outline, ink = ink, grey = c.shadow, paper = c.fill }
end

-- Draws `layout(colours)` with the text box's colours, flat.
local function drawInBox(state, layout)
  local GbcPalette = require("src.render.GbcPalette")
  local Chrome = require("src.ui.gen2.Chrome")
  local palette = state:textboxPalette() or Chrome.DEFAULT_BOX_PALETTE
  local mode = GbcPalette.customRamp and "custom" or GbcPalette.mode
  local G = love.graphics
  local shader = G.getShader()
  G.setShader()
  Hud.Cards.drawList((layout(Hud.quickColours(palette, mode, GbcPalette.resolve(palette)))))
  G.setShader(shader)
end

function Hud.drawQuick(state, hint, ox)
  drawInBox(state, function(col) return Hud.quickLayout(hint, ox, col) end)
end

-- START's hint, under SELECT's item.
Hud.INFO_Y = 128
function Hud.drawInfoKey(state)
  drawInBox(state, function(col)
    local out = {}
    InfoCards.key(out, "Info", Hud.QUICK_X + InfoCards.keyWidth("Info"), Hud.INFO_Y, col)
    return out
  end)
end

-- ------------------------------------------------------------ pure layout
--
-- Each function returns a list of draws, so the layout is checked without
-- LOVE: { tile = id, x, y, pal = "hp" | "exp" | "status" } for a BattleExtras
-- tile, { status = index, enemy = bool, x, y } for a status icon, and
-- { text = s, x, y } for font text.

-- PrintLevel: <LV> at the coordinate and the digits left-aligned after it;
-- a three-digit level overwrites the <LV>.
function Hud.levelText(level, tx)
  level = math.floor(tonumber(level) or 1)
  if level >= 100 then return tostring(level), tx end
  return "<LV>" .. tostring(level), tx
end

-- DrawBattleHPBar: <HP1><HP2>, six cells from <NOHP> + pixels, <HPEND>.
function Hud.hpBar(out, tx, ty, pixels)
  out[#out + 1] = { tile = Hud.HP1, x = tx, y = ty, pal = "hp" }
  out[#out + 1] = { tile = Hud.HP2, x = tx + 1, y = ty, pal = "hp" }
  local left = math.max(0, math.min(Hud.HP_CELLS * 8, pixels or 0))
  for cell = 0, Hud.HP_CELLS - 1 do
    local fill = math.max(0, math.min(8, left - cell * 8))
    out[#out + 1] = { tile = Hud.NOHP + fill, x = tx + 2 + cell, y = ty, pal = "hp" }
  end
  out[#out + 1] = { tile = Hud.HPEND, x = tx + 2 + Hud.HP_CELLS, y = ty, pal = "hp" }
  return out
end

-- PlaceExpBar: seven cells from (12,11) left to right, full ones first, then
-- the remainder as <NOXP> + pixels, then empty ones.
function Hud.expBar(out, pixels)
  local left = math.max(0, math.min(Hud.EXP_PIXELS, pixels or 0))
  for cell = 0, Hud.EXP_CELLS - 1 do
    local fill = math.max(0, math.min(8, left - cell * 8))
    out[#out + 1] = { tile = Hud.NOXP + fill, x = 12 + cell, y = 11, pal = "exp" }
  end
  -- DrawPlayerHUD: the badge and the end cap, in the player HP block's palette.
  out[#out + 1] = { tile = Hud.XP1, x = 10, y = 11, pal = "hp" }
  out[#out + 1] = { tile = Hud.XP2, x = 11, y = 11, pal = "hp" }
  out[#out + 1] = { tile = Hud.XPEND, x = 19, y = 11, pal = "hp" }
  return out
end

local function genderTile(gender)
  if gender == "male" then return Hud.MALE end
  if gender == "female" then return Hud.FEMALE end
  return nil
end

-- DrawEnemyHUD.  `m` = { name, level, gender, shiny, status (index), caught,
-- pixels, showLevel }.
function Hud.enemyLayout(m)
  local out = {}
  out[#out + 1] = { text = m.name or "?", x = 1, y = 0 }
  -- DrawEnemyHUDBorder: the caught ball at (1,1), PAL_BATTLE_BG_EXP_GENDER.
  if m.caught then out[#out + 1] = { tile = Hud.BALL, x = 1, y = 1, pal = "exp" } end
  if m.shiny then out[#out + 1] = { tile = Hud.STAR, x = 9, y = 1, pal = "hp" } end
  local g = genderTile(m.gender)
  if g then out[#out + 1] = { tile = g, x = 8, y = 1, pal = "exp" } end
  if m.showLevel ~= false then
    local text, x = Hud.levelText(m.level, 5)
    out[#out + 1] = { text = text, x = x, y = 1 }
  end
  Hud.hpBar(out, 1, 2, m.pixels)
  -- LoadEnemyStatusIcon: tiles $57/$58 at (2,1), always placed (index 0 is
  -- the blank icon).
  out[#out + 1] = { status = m.status or 0, enemy = true, x = 2, y = 1 }
  return out
end

-- DrawPlayerHUD and PrintPlayerHUD.  `m` adds hp, maxHp and expPixels.
function Hud.playerLayout(m)
  local out = {}
  -- A ten-letter name starts a column earlier (`dec hl`).
  local name = m.name or "?"
  out[#out + 1] = { text = name, x = (#name >= 10) and 10 or 11, y = 7 }
  if m.shiny then out[#out + 1] = { tile = Hud.STAR, x = 19, y = 8, pal = "hp" } end
  local g = genderTile(m.gender)
  if g then out[#out + 1] = { tile = g, x = 18, y = 8, pal = "exp" } end
  if m.showLevel ~= false then
    local text, x = Hud.levelText(m.level, 15)
    out[#out + 1] = { text = text, x = x, y = 8 }
  end
  Hud.hpBar(out, 11, 9, m.pixels)
  -- DrawPlayerHP: PrintNum 3 digits at (12,10), "/", 3 digits at (16,10).
  out[#out + 1] = { text = ("%3d/%3d"):format(m.hp or 0, m.maxHp or 0), x = 12, y = 10 }
  Hud.expBar(out, m.expPixels)
  out[#out + 1] = { status = m.status or 0, enemy = false, x = 12, y = 8 }
  return out
end

-- DrawPlayerPartyIconHUDBorder / DrawEnemyPartyIconHUDBorder:
-- PlaceHUDBorderTiles from (19,11) leftward with "—"x10 then "◢", and from
-- (0,3) rightward with "—"x10 then "◣".
function Hud.partyBorder(enemy)
  local out = {}
  local x, y, step = 19, 11, -1
  if enemy then x, y, step = 0, 3, 1 end
  for _ = 1, 10 do
    out[#out + 1] = { tile = Hud.BORDER_BAR, x = x, y = y, pal = "hp" }
    x = x + step
  end
  out[#out + 1] = { tile = enemy and Hud.BORDER_RIGHT or Hud.BORDER_LEFT, x = x, y = y, pal = "hp" }
  return out
end

-- MoveInfoBox: the icons at (1,9) (category $59-$5a, type $5b-$5e), power
-- at (1,10) or "---", <BOLDP>/ at (4,10), accuracy at (6,10) or "---", "%"
-- at (9,10); PP as <BOLDP><BOLDP> at (2,11), current at (5,11), "/" and
-- max at (7,11).
function Hud.moveInfoLayout(move)
  local out = {}
  out[#out + 1] = { icons = true, category = move.category, type = move.type, x = 1, y = 9 }
  local power = tonumber(move.power) or 0
  out[#out + 1] = { text = "   <BOLDP>/   %", x = 1, y = 10 }
  out[#out + 1] = { text = power >= 2 and ("%3d"):format(power) or "---", x = 1, y = 10 }
  local acc = tonumber(move.accuracy)
  -- cp -1: an accuracy byte of 255 (100% after the build's conversion) is
  -- the moves that never miss; the cache keeps the percentage.
  local never = move.neverMiss or acc == nil
  out[#out + 1] = { text = never and "---" or ("%3d"):format(acc), x = 6, y = 10 }
  out[#out + 1] = { text = "<BOLDP><BOLDP>", x = 2, y = 11 }
  out[#out + 1] = { text = ("%2d/%2d"):format(move.pp or 0, move.maxPp or 0), x = 5, y = 11 }
  return out
end

-- The engine's font is Crystal's, which has no <BOLDP> and no "%"
-- (Polished's charmap $d7 and $dd).  A text is split into runs the engine prints and the glyphs the cart
-- draws from Polished's own font sheet; every other character in these
-- layouts is one column.
Hud.GLYPHS = { ["<BOLDP>"] = 0xd7, ["%"] = 0xdd }
function Hud.splitGlyphs(text, tx)
  local out, run, runX, x, i = {}, {}, tx, tx, 1
  local function flush()
    if #run > 0 then out[#out + 1] = { text = table.concat(run), x = runX } end
    run = {}
  end
  while i <= #text do
    local seq = text:match("^<%u+>", i) or text:sub(i, i)
    if seq and Hud.GLYPHS[seq] then
      flush()
      out[#out + 1] = { glyph = Hud.GLYPHS[seq], x = x }
      i = i + #seq
      x = x + 1
      runX = x
    else
      run[#run + 1] = text:sub(i, i)
      i = i + 1
      x = x + 1
    end
  end
  flush()
  return out
end

-- ------------------------------------------------------------ colours

-- GetHPPal (home/tilemap.asm): green from 25 pixels of 48, yellow from 10.
-- The engine's HpBar.palette turns green at 24, one pixel early.
function Hud.hpPalette(pixels)
  pixels = pixels or 0
  if pixels >= 25 then return "green" end
  if pixels >= 10 then return "yellow" end
  return "red"
end

local function four(c1, c2, c3)
  return { WHITE, c1 or WHITE, c2 or BLACK, c3 or BLACK }
end

-- PAL_BATTLE_BG_*_HP: white, HPBarInteriorPals' two colours, black.
function Hud.hpColors(ui, key)
  local pal = ui and ui.hpBar and ui.hpBar[key or "green"]
  if not pal then return nil end
  return four(pal[1], pal[2])
end

-- PAL_BATTLE_BG_EXP_GENDER: white, red (female), blue (male, exp), black.
function Hud.expColors(ui)
  local pal = ui and ui.expGender
  if not pal then return nil end
  return four(pal[1], pal[2])
end

-- PAL_BATTLE_BG_STATUS: white, the player's status colour, the enemy's, black.
function Hud.statusColors(ui, playerIndex, enemyIndex)
  local s = ui and ui.status
  if not s then return nil end
  return four(s[Hud.STATUS_KEY[playerIndex or 0]], s[Hud.STATUS_KEY[enemyIndex or 0]])
end

-- PAL_BATTLE_BG_TYPE_CAT after LoadCategoryAndTypePals: white, the
-- category's two colours, the type's colour as colour 3 (the 1bpp type icon
-- draws in it).
function Hud.typeCatColors(ui, category, moveType)
  local cat = ui and ui.categories and ui.categories[category or "PHYSICAL"]
  local t = ui and ui.types and ui.types[moveType or "NORMAL"]
  if not (cat and t) then return nil end
  return { WHITE, cat[1], cat[2], t }
end

-- ------------------------------------------------------------ drawing

function Hud.new(cache, ui, graphics)
  local self = setmetatable({ cache = cache, ui = ui, graphics = graphics or {}, images = {}, quads = {} },
    { __index = Hud })
  return self
end

-- `clear`: an object's graphic, whose colour 0 (white in the cache's
-- grayscale sheet) is transparent.
function Hud:image(label, clear)
  local cached = self.images[label]
  if cached == nil then
    local record = self.graphics[label]
    cached = false
    if record and record.image then
      local ok, image = pcall(function()
        local data = love.image.newImageData(self.cache:assetPath(record.image))
        if clear then
          data:mapPixel(function(_, _, r, g, b, a)
            if r >= 0.99 then return r, g, b, 0 end
            return r, g, b, a
          end)
        end
        return love.graphics.newImage(data)
      end)
      if ok then cached = image end
    end
    self.images[label] = cached
  end
  return cached or nil
end

function Hud:quad(image, col, row)
  local key = image
  local byImage = self.quads[key]
  if not byImage then byImage = {}; self.quads[key] = byImage end
  local id = row * 64 + col
  local q = byImage[id]
  if not q then
    local w, h = image:getDimensions()
    q = love.graphics.newQuad(col * 8, row * 8, 8, 8, w, h)
    byImage[id] = q
  end
  return q
end

-- One glyph of Polished's font sheet (font.lua: mainBase, glyphsPerRow),
-- black ink on a clear ground.
function Hud:drawGlyph(code, tx, ty)
  local font = self.font
  if not (font and font.image) then return false end
  if self.fontImage == nil then
    local ok, image = pcall(love.graphics.newImage, self.cache:assetPath(font.image))
    self.fontImage = ok and image or false
  end
  if not self.fontImage then return false end
  local index = code - (font.mainBase or 128)
  local perRow = font.glyphsPerRow or 16
  local q = self:quad(self.fontImage, index % perRow, math.floor(index / perRow))
  love.graphics.setColor(0, 0, 0, 1)
  love.graphics.draw(self.fontImage, q, tx * 8, ty * 8)
  love.graphics.setColor(1, 1, 1, 1)
  return true
end

function Hud:available()
  return self.ui ~= nil and self:image("BattleExtrasGFX") ~= nil
end

local GbcPalette
local function shaded(colors, body)
  GbcPalette = GbcPalette or require("src.render.GbcPalette")
  local G = love.graphics
  G.setColor(1, 1, 1, 1)
  if colors and GbcPalette.available() then
    local previous = G.getShader and G.getShader() or nil
    GbcPalette.use(colors)
    body()
    G.setShader(previous)
  else
    body()
  end
end

-- One tile of an image laid out `perRow` tiles a row.
function Hud:drawTileOf(label, index, perRow, tx, ty, colors)
  local image = self:image(label)
  if not image then return false end
  local q = self:quad(image, index % perRow, math.floor(index / perRow))
  shaded(colors, function() love.graphics.draw(image, q, tx * 8, ty * 8) end)
  return true
end

function Hud:drawExtra(tile, tx, ty, colors)
  return self:drawTileOf("BattleExtrasGFX", tile - Hud.FIRST, 16, tx, ty, colors)
end

-- Draws a layout.  `pals` = { hp = colors, exp = colors, status = colors,
-- typeCat = colors }; `print(text, x, y)` puts font text.
function Hud:draw(layout, pals, print)
  for _, d in ipairs(layout) do
    if d.tile then
      self:drawExtra(d.tile, d.x, d.y, pals[d.pal])
    elseif d.status then
      local label = d.enemy and "EnemyStatusIconGFX" or "StatusIconGFX"
      -- 16x64: two tiles a row, one status a row.
      self:drawTileOf(label, d.status * 2, 2, d.x, d.y, pals.status)
      self:drawTileOf(label, d.status * 2 + 1, 2, d.x + 1, d.y, pals.status)
    elseif d.icons then
      local cats = { PHYSICAL = 0, SPECIAL = 1, STATUS = 2 }
      local c = cats[d.category or "PHYSICAL"] or 0
      self:drawTileOf("CategoryIconGFX", c * 2, 2, d.x, d.y, pals.typeCat)
      self:drawTileOf("CategoryIconGFX", c * 2 + 1, 2, d.x + 1, d.y, pals.typeCat)
      local t = d.typeIndex or 0
      for i = 0, 3 do
        self:drawTileOf("TypeIconGFX", t * 4 + i, 4, d.x + 2 + i, d.y, pals.typeCat)
      end
    elseif d.text then
      print(d.text, d.x, d.y)
    end
  end
end

-- At (x, y), Polished's spot by default.
function Hud:drawWeather(weather, battleObjects, x, y)
  local w = weather and Hud.WEATHER[weather]
  if not w then return false end
  local image = self:image(w[1], true)
  if not image then return false end
  local colors = battleObjects and battleObjects[w[2]]
  shaded(colors, function() love.graphics.draw(image, x or Hud.WEATHER_X, y or Hud.WEATHER_Y) end)
  return true
end

-- ------------------------------------------------------------ the patches

local function statusIndex(state, mon, side)
  if not mon then return 0 end
  local s = state:hudStatus(mon, side)
  return Hud.STATUS_INDEX[s or ""] or 0
end

-- The exp fill on Polished's 56 pixels, from the engine's chased value on its
-- own 64.
local function expPixels(state)
  local BattleHud = require("src.ui.gen2.BattleHud")
  local shown = state.shownExp or 0
  return math.floor(shown * Hud.EXP_PIXELS / BattleHud.EXP_LENGTH_PX)
end

function Hud.patch(BattleState, hud, Log)
  local Chrome = require("src.ui.gen2.Chrome")
  local Font = require("src.render.Font")
  local LevelDisplay = require("src.ui.LevelDisplay")
  local originalEnemy = Patch.original(BattleState, "drawEnemyHud")
  local originalPlayer = Patch.original(BattleState, "drawPlayerHud")
  local originalInfo = BattleState.drawMoveInfoBox
  local function print(text, x, y)
    for _, part in ipairs(Hud.splitGlyphs(text, x)) do
      if part.glyph then
        hud:drawGlyph(part.glyph, part.x, y)
      else
        Chrome.printThrough(part.text, part.x, y, Chrome.DEFAULT_BOX_PALETTE)
      end
    end
  end
  local function pals(state, pixels)
    local player = state:activeMon("player")
    local enemy = state:activeMon("enemy")
    return {
      hp = Hud.hpColors(hud.ui, Hud.hpPalette(pixels)),
      exp = Hud.expColors(hud.ui),
      status = Hud.statusColors(hud.ui, statusIndex(state, player, "player"), statusIndex(state, enemy, "enemy")),
    }
  end

  Patch.wrap(BattleState, "drawEnemyHud", function(self)
    if not hud:available() then return originalEnemy(self) end
    -- gen1recomp v0.4.7: no HUD while the screen is captured (the naming
    -- screen's and the dex pic's backdrops, a cleared screen).
    if self.captureScreen then return end
    if Hud.Cards.on(self) then
      return Hud.Cards.drawEnemy(self, Hud.Cards.CAPTURE_X, Hud.Cards.CAPTURE_Y)
    end
    local wasBattle = Font.useBattleExtra(true)
    local enemy = self:activeMon("enemy")
    local showStatus = self:statusHUDVisible()
    if showStatus and enemy and self.showEnemyHud and not self:hudCleared("enemy") then
      local pixels = self:hudHpPixels(enemy, "enemy")
      hud:draw(Hud.enemyLayout({
        name = self:name(enemy), level = enemy.level, gender = enemy.gender, shiny = enemy.shiny,
        status = statusIndex(self, enemy, "enemy"), caught = self:caughtMarkerVisible(),
        pixels = pixels, showLevel = LevelDisplay.visible(enemy, "battle.enemy", self.game),
      }), pals(self, pixels), print)
      -- The stat tags under the HUD.
      Hud.StatTags.draw(self, "enemy", hud.ui)
    end
    if showStatus and self.ballRows.enemy then
      hud:draw(Hud.partyBorder(true), pals(self, 48), print)
      self.hud:drawBallRow(self.battle and self.battle.enemyParty, 8, 2, -1)
    end
    Font.useBattleExtra(wasBattle)
  end)

  Patch.wrap(BattleState, "drawPlayerHud", function(self)
    if not hud:available() then return originalPlayer(self) end
    -- gen1recomp v0.4.7: no HUD while the screen is captured (the naming
    -- screen's and the dex pic's backdrops, a cleared screen).
    if self.captureScreen then return end
    if Hud.Cards.on(self) then
      return Hud.Cards.drawPlayer(self, Hud.Cards.CAPTURE_X, Hud.Cards.CAPTURE_Y)
    end
    local wasBattle = Font.useBattleExtra(true)
    local player = self:activeMon("player")
    local showStatus = self:statusHUDVisible()
    if showStatus and self.ballRows.player then
      hud:draw(Hud.partyBorder(false), pals(self, 48), print)
      self.hud:drawBallRow(self.battle and self.battle.party, 11, 10, 1)
    end
    if showStatus and player and self.showPlayerHud and not self:hudCleared("player") then
      local pixels = self:hudHpPixels(player, "player")
      hud:draw(Hud.playerLayout({
        name = self:name(player), level = self.shownLevel or player.level, gender = player.gender,
        shiny = player.shiny, status = statusIndex(self, player, "player"), pixels = pixels,
        hp = self:hudHp(player, "player"), maxHp = player.maxHp or (player.stats and player.stats.hp) or 0,
        expPixels = expPixels(self), showLevel = LevelDisplay.visible(player, "battle.player", self.game),
      }), pals(self, pixels), print)
      Hud.StatTags.draw(self, "player", hud.ui)
    end
    Font.useBattleExtra(wasBattle)
  end)

  -- LoadWeatherIconSprite runs as the battle menu opens; the icon is an OAM
  -- sprite over the message box, so it goes on after the bottom is drawn.
  local originalBottom = Patch.original(BattleState, "drawBottom")
  Patch.wrap(BattleState, "drawBottom", function(self, ox, ...)
    -- The cards draw the menu's buttons and the move list themselves.
    if Hud.Cards.on(self) and Hud.Cards.action(self) then return Hud.Cards.drawBottomAround(self, ox) end
    local result = originalBottom(self, ox, ...)
    if InfoPanel.isOpen(self) then
      InfoCards.draw(self, ox)
      return result
    end
    -- The cards put the weather on a chip of their own; here it goes beside
    -- the enemy's name (Hud.weatherAt).
    if self.phase == "menu" and self.battle and hud:available() and self:bottomUIVisible()
        and not Hud.Cards.on(self) then
      local enemy = self:activeMon("enemy")
      local wx, wy = Hud.weatherAt(enemy and self:name(enemy))
      hud:drawWeather(self.battle.weather, self.palettes and self.palettes.battleObjects, wx, wy)
    end
    -- SELECT's item in the box's empty left half, in 2D only: the voxel
    -- mod's classic HUD shows the menu's box alone, so it would float.
    if self.phase == "menu" and not Hud.Cards.on(self) and not (self.bgMode and self:bgMode() == "voxel") then
      local hint = Hud.Cards.quickHint(self)
      if hint then Hud.drawQuick(self, hint, ox) end
      if InfoPanel.hint(self) then Hud.drawInfoKey(self) end
    end
    return result
  end)

  Patch.replace(BattleState, "drawMoveInfoBox", function(self, move)
    if not (move and hud:available()) then return originalInfo(self, move) end
    local data = self.game and self.game.data
    -- The cache's record keeps the ROM's accuracy byte and category.
    local def = (hud.moves and hud.moves[move.id]) or (data and data.moves and data.moves[move.id]) or {}
    local Mon = require("src.battle.gen2.Mon")
    local category = def.category and tostring(def.category):upper() or "PHYSICAL"
    -- Hidden Power: its own type with the Type Prism, "???" without.
    local battle = self.battle
    local typeName = Hud.Cards.moveType(battle, battle and battle.player, move.id, def.type or "NORMAL")
    local layout = Hud.moveInfoLayout({
      category = category, type = typeName, power = def.power, accuracy = def.accuracy,
      neverMiss = def.ignoresAccuracy or def.accuracyRaw == 255 or def.accuracy == nil,
      pp = move.pp, maxPp = move.maxPp or Mon.maxPpOf(move, data),
    })
    local types = hud.ui.typeIndex or {}
    layout[1].typeIndex = types[typeName] or 0
    local wasBattle = Font.useBattleExtra(true)
    hud:draw(layout, { typeCat = Hud.typeCatColors(hud.ui, category, typeName) }, print)
    Font.useBattleExtra(wasBattle)
  end)
  if Log then Log.say("battle HUD: Polished's (%s)", hud:available() and "drawn" or "the engine's until the art loads") end
end

-- Polished's PlayDanger (audio/engine.asm) counts the alarm in
-- wLowHealthAlarm's high bits: four two-tone cycles of 30 frames, then
-- $ff, which it never plays and CheckDanger's `set 7` leaves alone, so the
-- beep stops and comes back only once the bar has left the red
-- (CheckDanger's .no_danger zeroes it).  Crystal beeps for as long as the
-- bar is red.  The cart keeps Polished's rule at three seconds, six cycles
-- (gpicart, playtest 2026-11-16: "cut it off after 3 seconds").
Hud.ALARM_FRAMES = 6 * 30

function Hud.patchAlarm(BattleState)
  if BattleState.cartAlarmLimit then return end
  BattleState.cartAlarmLimit = true
  local active = Patch.original(BattleState, "lowHealthAlarmActive")
  Patch.wrap(BattleState, "lowHealthAlarmActive", function(self, ...)
    local on = active(self, ...)
    if not on then
      self.cartAlarmFrames = nil
      return on
    end
    self.cartAlarmFrames = (self.cartAlarmFrames or 0) + 1
    return self.cartAlarmFrames <= Hud.ALARM_FRAMES
  end)
end

function Hud.apply(_mod, cache, Log)
  pcall(function() Hud.patchAlarm(require("src.ui.gen2.BattleState")) end)
  local ok, ui = pcall(cache.data, cache, "battle_ui")
  if not ok then
    Log.say("battle HUD stays the engine's: %s", tostring(ui))
    return false
  end
  ui.typeIndex = {}
  local constants = cache:data("constants")
  for name, index in pairs((constants and constants.types) or {}) do ui.typeIndex[name] = index end
  local graphics = (cache:data("menu_gfx") or {}).graphics or {}
  local hud = Hud.new(cache, ui, graphics)
  hud.moves = cache:data("moves")
  hud.font = cache:data("font")
  Hud.Cards.state.hud = hud
  local BattleState = require("src.ui.gen2.BattleState")
  Hud.patch(BattleState, hud, Log)
  return true
end

return Hud
