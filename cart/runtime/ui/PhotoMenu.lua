-- Polished's photo menu (InitGender, GenderMenu in engine/menus/intro_menu.asm):
-- "Which photo is on your Trainer Card?" over the four players' pics (CalPic,
-- CarriePic, JackyPic, EunaPic since 3.3.0), the others faded toward white
-- (ApplyWhiteTransparency), Left and Right to move, A to take it.
-- Then the chosen player's pic and "So this is you?": No asks again.
--
-- Drawn as four licence cards under the new game's bar
-- (docs/dev/last-screens-plan.md, decision 7): the player's picture and
-- the default name on each, the band in their own colour, the chosen one raised with a gold edge, Elm's
-- tab on the question's box.
local Chrome = require("src.ui.gen2.Chrome")
local CommonText = require("src.core.gen2.CommonText")
local GbcPalette = require("src.render.GbcPalette")
local Assets = require("src.render.Assets")
local Palettes = require("src.world.gen2.Palettes")

local PhotoMenu = {}
PhotoMenu.__index = PhotoMenu
PhotoMenu.isOpaque = true

PhotoMenu.WHITE = { { 255, 255, 255 }, { 255, 255, 255 }, { 255, 255, 255 }, { 0, 0, 0 } }

-- ApplyWhiteTransparency on one 8-bit colour: in five bits, (c & 30) / 2 + 16.
function PhotoMenu.whiten(rgb)
  local out = {}
  for i = 1, 3 do
    local c5 = math.floor((rgb[i] or 0) * 31 / 255 + 0.5)
    local w5 = math.floor((c5 - c5 % 2) / 2) + 16
    out[i] = math.floor(w5 * 255 / 31 + 0.5)
  end
  return out
end

-- The other photos keep white and black; their two colours fade.
function PhotoMenu.faded(colors)
  if not colors then return nil end
  return { colors[1], PhotoMenu.whiten(colors[2]), PhotoMenu.whiten(colors[3]), colors[4] }
end

-- Left and Right stop at the ends (GenderMenu's .d_right / left arms).
function PhotoMenu.move(index, key, count)
  if key == "left" then return math.max(1, index - 1) end
  if key == "right" then return math.min(count, index + 1) end
  return index
end

function PhotoMenu.lines(text)
  local plain = CommonText.plain(text or "")
  local out = {}
  for line in (plain .. "\n"):gmatch("(.-)\n") do
    if line ~= "" then out[#out + 1] = line end
  end
  return out
end

function PhotoMenu:wantsFillScale() return true end
function PhotoMenu:drawsWidescreen() return true end

function PhotoMenu.new(game, opts)
  local self = setmetatable({}, PhotoMenu)
  self.game = game
  self.opts = opts
  self.genders = opts.genders
  self.index = opts.index or 1
  self.lines = PhotoMenu.lines(opts.text)
  local palettes = game and game.data and game.data.gen2Palettes
  self.pics, self.colors = {}, {}
  for i, gender in ipairs(self.genders) do
    local ok, img = pcall(Assets.image, opts.pics[gender])
    self.pics[i] = ok and img or nil
    self.colors[i] = Palettes.trainerColors(palettes, opts.classes[gender])
  end
  self.speech = opts.speech
  return self
end

function PhotoMenu:update()
  local input = self.game and self.game.input
  if not input then return end
  for _, key in ipairs({ "left", "right" }) do
    if input:wasPressed(key) then self.index = PhotoMenu.move(self.index, key, #self.genders) end
  end
  if input:wasPressed("a") then
    if self.opts.onDone then self.opts.onDone(self.genders[self.index]) end
  end
end

-- The licences (docs/dev/last-screens-plan.md, decision 7):
-- { x, y, w, h, picked } each.  The picked one is raised a pixel.
PhotoMenu.CARD_W, PhotoMenu.CARD_H, PhotoMenu.CARD_Y, PhotoMenu.CARD_GAP = 37, 71, 23, 2
-- Where a card's picture starts in the 56 pixels of the trainer's: the
-- widest player (Crys, arm out) stands between 9 and 46.
PhotoMenu.CUT_X, PhotoMenu.PIC_H = 9, 56
function PhotoMenu.cards(index, count)
  local out = {}
  local step = PhotoMenu.CARD_W + PhotoMenu.CARD_GAP
  local x0 = math.floor((160 - count * step + PhotoMenu.CARD_GAP) / 2)
  for i = 1, count do
    local picked = i == index
    out[i] = { x = x0 + (i - 1) * step, y = PhotoMenu.CARD_Y - (picked and 1 or 0),
      w = PhotoMenu.CARD_W, h = PhotoMenu.CARD_H, picked = picked }
  end
  return out
end

PhotoMenu.COL = {
  back = { 32, 36, 56 }, paper = { 248, 248, 248 }, faded = { 200, 206, 220 }, gold = { 240, 184, 40 },
  bandOff = { 104, 116, 148 }, ink = { 24, 24, 32 }, grey = { 150, 156, 172 },
  rule = { 200, 208, 220 }, key = { 240, 128, 32 },
}
-- The band by player: the colour each one wears on the map.
PhotoMenu.BANDS = {
  male = { 224, 72, 48 }, female = { 72, 96, 224 }, enby = { 48, 160, 72 }, beta = { 152, 72, 184 },
}
PhotoMenu.HINT = "A Choose"

-- One licence: the gold edge, the paper, the band, the picture, the name.
local function licence(out, c, i, name, band, SmallFont)
  local C = PhotoMenu.COL
  if c.picked then out[#out + 1] = { rect = C.gold, x = c.x - 2, y = c.y - 2, w = c.w + 4, h = c.h + 4, r = 5 } end
  out[#out + 1] = { rect = c.picked and C.paper or C.faded, x = c.x, y = c.y, w = c.w, h = c.h, r = 3 }
  band = c.picked and band or C.bandOff
  out[#out + 1] = { rect = band, x = c.x, y = c.y, w = c.w, h = 5, r = 3 }
  out[#out + 1] = { rect = band, x = c.x, y = c.y + 3, w = c.w, h = 2 }
  out[#out + 1] = { call = "pic", index = i, x = c.x, y = c.y + 5, w = c.w }
  out[#out + 1] = { small = name, x = c.x + math.floor((c.w - SmallFont.width(name)) / 2), y = c.y + 63,
    colour = c.picked and C.ink or C.grey }
end

-- The screen's draw list (ui/MonCard.lua's format): the bar, the
-- licences with a { call = "pic", i } each, the default names.  `players`
-- is the players' keys in order.
function PhotoMenu.list(index, players, names)
  local MomentView = require(PhotoMenu.ROOT .. "ui.MomentView")
  local SmallFont = require(PhotoMenu.ROOT .. "ui.SmallFont")
  local C = PhotoMenu.COL
  local out = {}
  out[#out + 1] = { rect = C.back, x = 0, y = 0, w = 160, h = 144 }
  local label = "New game"
  out[#out + 1] = { rect = MomentView.COL.barRule, x = 0, y = MomentView.BAR_H - 1, w = 160, h = 1 }
  out[#out + 1] = { tile = "NEW_GAME", x = MomentView.TILE_X, y = MomentView.TILE_Y, w = MomentView.tileWidth(label),
    open = true, label = label }
  -- "A Choose" where the other moments put their note.
  local hx = MomentView.NOTE_RIGHT - SmallFont.width(PhotoMenu.HINT)
  out[#out + 1] = { small = "A", x = hx, y = MomentView.NOTE_Y, colour = C.key }
  out[#out + 1] = { small = "Choose", x = hx + SmallFont.width("A "), y = MomentView.NOTE_Y,
    colour = MomentView.COL.note }
  for i, c in ipairs(PhotoMenu.cards(index, #players)) do
    licence(out, c, i, (names or {})[i] or "", PhotoMenu.BANDS[players[i]] or C.bandOff, SmallFont)
  end
  return out
end
PhotoMenu.ROOT = ((...) or "cart.runtime.ui.PhotoMenu"):gsub("ui%.PhotoMenu$", "")

-- A card's picture, in its own colours or faded behind a veil of paper.
function PhotoMenu:drawPic(d)
  local G = love.graphics
  local img = self.pics[d.index]
  if not img then return end
  local iw, ih = img:getDimensions()
  self.quad = self.quad or G.newQuad(PhotoMenu.CUT_X, 0, d.w, PhotoMenu.PIC_H, iw, ih)
  local picked = d.index == self.index
  local colors = picked and self.colors[d.index] or PhotoMenu.faded(self.colors[d.index])
  G.setColor(1, 1, 1, 1)
  if colors and GbcPalette.available() then
    GbcPalette.with(colors, function() G.draw(img, self.quad, d.x, d.y) end)
  else
    G.draw(img, self.quad, d.x, d.y)
  end
  if picked then return end
  local f = PhotoMenu.COL.faded
  G.setColor(f[1] / 255, f[2] / 255, f[3] / 255, 0.45)
  G.rectangle("fill", d.x, d.y, d.w, PhotoMenu.PIC_H)
end

function PhotoMenu:drawPanel()
  local G = love.graphics
  local MomentView = require(PhotoMenu.ROOT .. "ui.MomentView")
  local names = {}
  for i, gender in ipairs(self.genders) do names[i] = (self.opts.names or {})[gender] or "" end
  MomentView.draw(PhotoMenu.list(self.index, self.genders, names), {
    pic = function(d) self:drawPic(d) end,
  })
  G.setColor(1, 1, 1, 1)
  Chrome.paletteBox(0, 12, 20, 6, PhotoMenu.WHITE)
  for i, line in ipairs(self.lines) do
    Chrome.printThrough(line, 1, 12 + i * 2, PhotoMenu.WHITE)
  end
  local ok, SpeakerTab = pcall(require, PhotoMenu.ROOT .. "ui.SpeakerTab")
  if ok then pcall(SpeakerTab.draw, { boxTx = 0, boxTy = 12 }, self.opts.speaker or "Elm") end
  G.setColor(1, 1, 1, 1)
end

function PhotoMenu:draw()
  Chrome.withClip(function() self:drawPanel() end)
end

function PhotoMenu:drawWidescreen(winW, winH)
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

-- The whole beat for the speech: the menu, then "So this is you?".
function PhotoMenu.run(speech, data, NewGame, done)
  local game = speech.game
  local save = game and game.save
  if not (game and game.stack and save) then return done() end
  local current = NewGame.gender(save)
  local index = 1
  for i, g in ipairs(NewGame.GENDERS) do if g == current then index = i end end
  speech.busy = true
  local menu = PhotoMenu.new(game, {
    genders = NewGame.GENDERS,
    index = index,
    text = data.whichPhoto,
    pics = data.playerPics,
    classes = NewGame.PIC_CLASS,
    speech = speech,
    names = NewGame.DEFAULT_NAMES,
    speaker = NewGame.SPEAKER,
  })
  menu.opts.onDone = function(gender)
    game.stack:pop()
    save.player.gender = gender
    -- InitName: the default name, kept if the naming screen ends empty.
    save.player.name = NewGame.DEFAULT_NAMES[gender]
    speech.pic, speech.picColors = speech:playerPicNow()
    speech.picFlip = false
    speech:reveal("rotate", function()
      speech:sayText(data.soThisIsYou or "So this is you?", nil, {
        instant = true,
        choice = function(yes)
          if yes then
            speech.busy = false
            speech:recordAnswer({ saveKey = "gender" }, index, gender, gender)
            return done()
          end
          speech.pic = nil
          PhotoMenu.run(speech, data, NewGame, done)
        end,
      })
    end)
  end
  game.stack:push(menu)
end

return PhotoMenu
