-- A Pokémon's front picture and its party mini, for the screens that show
-- one outside the party and the PC (docs/dev/services-plan.md: the
-- contest's cards, the Day-Care's card, the letter's holder).
--
-- The same loaders as Bill's PC (ui/BillsPC.lua): the summary's picture
-- (forms, Unown, shininess), the icons' mini, in the mon's colours varied
-- by its DVs.  Needs LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.MonPic"):gsub("ui%.MonPic$", "")
local Util = require(ROOT .. "Util")
local VaryColors = require(ROOT .. "ui.VaryColors")
local Forms = require(ROOT .. "Forms")

local MonPic = {}
MonPic.__index = MonPic

local WHITE, BLACK = Util.rgb(31, 31, 31), Util.rgb(0, 0, 0)

local function paint(colours, body)
  local GbcPalette = require("src.render.GbcPalette")
  if GbcPalette.available() then GbcPalette.with(colours, body) else body() end
end

function MonPic.new(game, cache)
  local self = setmetatable({}, MonPic)
  self.game, self.cache = game, cache
  self.data = (game and game.data) or {}
  local okI, icons = pcall(cache.data, cache, "icons")
  self.icons = okI and icons or {}
  local okS, summary = pcall(cache.data, cache, "summary_ui")
  self.eggPic = okS and summary and summary.eggPic or nil
  self.images = {}
  return self
end

function MonPic:image(path)
  local cached = self.images[path]
  if cached == nil then
    local ok, image = pcall(love.graphics.newImage, self.cache:assetPath(path))
    cached = ok and image or false
    if cached then cached:setFilter("nearest", "nearest") end
    self.images[path] = cached
  end
  return cached or nil
end

function MonPic:colours(mon)
  local Palettes = require("src.world.gen2.Palettes")
  local egg = Util.isEgg(mon)
  local species = egg and "EGG" or mon.species
  local c = Palettes.monColors(self.data.gen2Palettes, species, mon.shiny) or {}
  if not egg then c = Forms.colors(self.data, mon, c) or c end
  return VaryColors.vary(c, mon.dvs, species, VaryColors.paint) or c
end

-- The 56x56 front picture, its top left at (x, y), on `paper` (white).
function MonPic:pic(mon, x, y, paper)
  if not mon then return end
  local G = love.graphics
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  self.picHost = self.picHost or { game = self.game, pokemon = self.data.pokemon, picCache = {} }
  local path, trueColor
  if Util.isEgg(mon) then
    path = self.eggPic
  else
    local ok, p, t = pcall(SummaryMenu.picPath, self.picHost, mon)
    if ok then path, trueColor = p, t end
  end
  local image = path and SummaryMenu.picImage(self.picHost, path)
  if not image then return end
  local c = self:colours(mon)
  G.push()
  G.translate(x, y)
  SummaryMenu.drawPicBlock(self.picHost, image, { paper or WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }, nil, nil,
    trueColor)
  G.pop()
  G.setColor(1, 1, 1, 1)
end

-- The 16x16 mini (the icons' first frame), its top left at (x, y).
function MonPic:mini(mon, x, y, paper)
  if not mon then return end
  local icons = self.icons
  local entry
  if Util.isEgg(mon) then
    entry = icons.species and icons.species.EGG
  else
    local forms = icons.forms and icons.forms[mon.species]
    entry = (forms and mon.form and forms[mon.form]) or (icons.species and icons.species[mon.species])
  end
  local path = entry and (entry.mini or entry.icon)
  local image = path and self:image(path)
  if not image then return end
  local G = love.graphics
  local c = self:colours(mon)
  local iw, ih = image:getDimensions()
  self.quad = self.quad or G.newQuad(0, 0, 16, 16, iw, ih)
  self.quad:setViewport(0, 0, 16, 16, iw, ih)
  G.setColor(1, 1, 1, 1)
  paint({ paper or WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }, function() G.draw(image, self.quad, x, y) end)
end

return MonPic
