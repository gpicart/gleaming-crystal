-- The party menu (docs/dev/party-summary-plan.md, PR 1).
--
-- The engine's PartyMenu keeps the model: the cursor, the switch, the
-- submenu, the item and TM modes, the icons' animation.  This module
-- registers it as Gen2PartyMenu, a subclass that keeps all of its input and
-- actions, builds the view (`Party.view`) and draws it through
-- ui/PartyView.lua: the bar with the prompt, the list of six rows, the
-- picked Pokémon's card.  On top of it, the engine's boxes: the text box
-- while a message is up (an item's result) and the submenu, over the card.
--
--   PartyMenu.count     the party alone: no Cancel row (B leaves, as in
--   PartyMenu.isCancel  the bag); an empty party's A leaves too
--
-- The icons are Polished's (icons.lua's `mini`: one per species and form,
-- the egg's), drawn with the engine's frame and bob; the held item or mail
-- mark takes the icon's bottom-left tile.  The icon's colours move with the
-- mon's DVs (VaryColorsByDVs, ui/VaryColors.lua), a fainted one's are
-- grey, and an egg shakes faster the closer it is to hatching.
--
-- Until this plan the screen was Polished's tile layout (phase 5);
-- `Party.context` and `Party.MARK_COLORS` stay for the other screens.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local VaryColors = require((MODULE:gsub("Party$", "VaryColors")))
local Forms = require((MODULE:gsub("ui%.Party$", "Forms")))
local Teachables = require((MODULE:gsub("ui%.Party$", "Teachables")))
local MonCard = require((MODULE:gsub("Party$", "MonCard")))
local HeldMark = require((MODULE:gsub("Party$", "HeldMark")))
local PartyView = require((MODULE:gsub("Party$", "PartyView")))
local MiniKey = require((MODULE:gsub("Party$", "MiniKey")))

local Party = {}

local rgb = Util.rgb
local WHITE, BLACK = rgb(31, 31, 31), rgb(0, 0, 0)

-- A fainted mon's icon.
Party.FAINT_COLORS = { WHITE, rgb(22, 22, 23), rgb(13, 13, 15), BLACK }
-- PartyMenuOBPals: the red of the item and mail marks.
Party.MARK_COLORS = { WHITE, rgb(31, 19, 10), rgb(31, 7, 1), BLACK }

-- GetStatusConditionIndex's order; PlaceStatusString's strings.
Party.STATUS = { psn = "Psn", par = "Par", slp = "Slp", brn = "Brn", frz = "Frz", tox = "Tox" }
local STATUS_CLASS = {
  psn = "psn", poison = "psn", brn = "brn", burn = "brn", frz = "frz", freeze = "frz",
  par = "par", paralysis = "par", paralyze = "par", slp = "slp", sleep = "slp",
  tox = "tox", toxic = "tox",
}
function Party.statusString(status)
  if not status then return nil end
  return Party.STATUS[STATUS_CLASS[tostring(status):lower()] or ""]
end

-- GetHPPal: green from 25 of 48 pixels, yellow from 10.
function Party.hpPalette(pixels)
  if pixels >= 25 then return "green" end
  if pixels >= 10 then return "yellow" end
  return "red"
end

-- PartyMenuStrings, MonMenuOptionStrings, the battle's .MenuData.
Party.PROMPTS = {
  choose = "Choose a Pokémon.", useItem = "Use on which <PK><MN>?", which = "Which <PK><MN>?",
  teach = "Teach which <PK><MN>?", moveTo = "Move to where?", toWhich = "To which <PK><MN>?",
  none = "You have no <PK><MN>!",
}
Party.LABELS = {
  STATS = "Summary", SWITCH = "Switch", ITEM = "Item", MAIL = "Mail", CANCEL = "Cancel", MOVE = "Move",
}
Party.TMHM = { able = "Able", notAble = "Not able", learned = "Learned" }

-- ------------------------------------------------------------ pieces


-- The mark for a mon that can evolve now, and the question
-- (`Party.canEvolve(mon)`, set by Party.apply from Evolutions.canNow).
Party.EVOLVE_MARK = "↑"

-- ------------------------------------------------------------ the screen

local isEgg = Util.isEgg

function Party.context(cache)
  local ctx = { cache = cache }
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  ctx.font = load("font") or {}
  ctx.icons = load("icons") or {}
  ctx.battleUi = load("battle_ui") or {}
  ctx.graphics = (load("menu_gfx") or {}).graphics or {}
  return ctx
end

-- The name a row and the card show.
function Party.monName(mon)
  return mon.nickname or mon.name or mon.species or "?"
end

-- One row of the list: { name, egg, hp, maxHp, hpPixels, level, gender,
-- status, fainted, tmhm (the label in place of the numbers), canEvolve }.
function Party.rowView(menu, i, mon)
  if isEgg(mon) then return { name = "Egg", egg = true } end
  local HpBar = require("src.battle.gen2.HpBar")
  local hp = menu:shownHpFor(i, mon) or 0
  local maxHp = mon.maxHp or (mon.stats and mon.stats.hp) or 0
  local row = {
    name = Party.monName(mon),
    hp = hp, maxHp = maxHp, hpPixels = (hp > 0) and HpBar.pixels(hp, maxHp) or 0,
    level = mon.level or 1, gender = mon.gender,
    status = MonCard.statusKey(mon.status, hp), fainted = hp <= 0,
  }
  if menu.cartLabel then
    -- PlacePartyMonBattleTower: Banned, Able, First, ...
    row.tmhm = menu.cartLabel(i, mon)
  elseif menu.tmhm then
    row.tmhm = Party.tmhmLabel(menu, mon)
  elseif menu.relearner then
    -- PlacePartyMonRemindable: GetForgottenMoves' count (Relearn.lua).
    row.tmhm = menu.relearner(mon) and Party.TMHM.able or Party.TMHM.notAble
  end
  if not row.tmhm and Party.canEvolve and Party.canEvolve(mon) then row.canEvolve = true end
  return row
end

-- The bar's prompt: the switch's, Softboiled's, the builtin one's in
-- Polished's words, or the caller's own.
function Party.promptOf(menu, count)
  local key = (menu.switchFrom and "moveTo") or (menu.softboiledFrom and "useItem")
  if count == 0 then key = "none" end
  if key == "moveTo" and menu.switchPrompt then
    -- BT_SwapRentals prints its own line over the second pick too.
    return menu.switchPrompt
  elseif key then
    return Party.PROMPTS[key]
  elseif menu.promptIsBuiltin then
    return Party.PROMPTS[menu.promptKey or "choose"] or Party.PROMPTS.choose
  end
  return menu.prompt
end

-- The view of the menu as it stands: { rows, cursor, held, hollow, prompt,
-- result, submenu, card, typeColours }.
function Party.view(ctx, menu)
  local view = { rows = {} }
  for i, mon in ipairs(menu.party or {}) do view.rows[i] = Party.rowView(menu, i, mon) end
  view.cursor = menu.index
  view.held = menu.switchFrom
  view.prompt = Party.promptOf(menu, #view.rows)
  if menu.itemResult and menu.itemResult.text and not menu:itemResultClimbing() then
    view.result = {}
    for part in tostring(menu.itemResult.text):gmatch("[^\n]+") do view.result[#view.result + 1] = part end
  end
  if menu.submenu then
    local items = {}
    for r, item in ipairs(menu.submenu.items or {}) do
      items[r] = { label = Party.LABELS[item.id] or item.label }
    end
    view.submenu = { items = items, index = menu.submenu.index, battle = menu.submenu.battle,
      left = menu.submenu.left, top = menu.submenu.top, prompt = menu.submenu.prompt }
    -- The picked row stays lit under the submenu; the box's own question
    -- (the Battle Tower's "Enter battle?") takes the bar.
    view.hollow = true
    if menu.submenu.prompt then view.prompt = menu.submenu.prompt end
  end
  view.card = Party.card(ctx, menu, menu.party and menu.party[menu.index])
  view.typeColours = (ctx.battleUi or {}).types
  return view
end

-- An egg's card: the summary's hatch line (Summary.eggView's thresholds).
function Party.eggCard(ctx, mon)
  local cycles = tonumber(mon.eggSteps) or 0
  local status = (ctx.summaryUi or {}).eggStatus or {}
  local text = status[cycles < 6 and 1 or cycles < 11 and 2 or cycles < 0x29 and 3 or 4]
  local BagView = require((MODULE:gsub("Party$", "BagView")))
  return { name = "Egg", egg = true, eggText = text and BagView.plain(text) or "" }
end

-- EFFECTIVENESS's colour for the card's last move, in battle.
function Party.moveColour(ctx, menu, mon, moveId, card)
  if not ctx.Chevrons then return end
  local _, colour = ctx.Chevrons.forParty(menu.game, mon, moveId)
  if not colour then return end
  card.moveColours = card.moveColours or {}
  card.moveColours[#card.moves] = ctx.Chevrons.COLORS[colour]
end

-- The card of the picked mon (MonCard.card's): { name, gender, egg,
-- eggText, level, shiny, types, itemName, moves, moveColours }.  In
-- battle `moveColours[j]` is the ink of the j-th move by how it fares
-- against the foe on the field (EFFECTIVENESS, battle/Chevrons.lua): the
-- colour alone, the card has no room for the arrows.
function Party.card(ctx, menu, mon)
  if not mon then return nil end
  if isEgg(mon) then return Party.eggCard(ctx, mon) end
  local def = menu.pokemon and menu.pokemon[mon.species] or {}
  local card = { name = Party.monName(mon), gender = mon.gender,
    level = mon.level, shiny = mon.shiny and true or false, types = {}, moves = {} }
  -- A single-typed species lists its type twice.
  for _, t in ipairs(mon.types or def.types or {}) do
    if t ~= card.types[1] then card.types[#card.types + 1] = t end
  end
  if mon.item then
    local item = menu.items and menu.items[mon.item]
    card.itemName = (item and item.name) or tostring(mon.item)
  end
  for _, entry in ipairs(mon.moves or {}) do
    if type(entry) == "table" and entry.id then
      -- Polished's name (the cache's moves, as the summary's), else the engine's.
      local move = (ctx.moves and ctx.moves[entry.id]) or (menu.moves and menu.moves[entry.id])
      card.moves[#card.moves + 1] = (move and move.name) or tostring(entry.id)
      Party.moveColour(ctx, menu, mon, entry.id, card)
    end
  end
  return card
end

-- PlacePartyMonTMHMCompatibility: known, learnable or not.
function Party.tmhmLabel(menu, mon)
  local move = menu.tmhm and menu.tmhm.move
  for _, entry in ipairs(mon.moves or {}) do
    if type(entry) == "table" and entry.id == move then return Party.TMHM.learned end
  end
  local base = menu:tmhmAble(mon)
  if base == nil then return nil end
  -- A form with lists of its own reads them (a tutor's menu: its TMs and
  -- its tutor moves, as the tutor's species view merges them).
  local def = Teachables.defFor(nil, mon)
  if def and def ~= (menu.pokemon and menu.pokemon[mon.species]) and def.form then
    if Teachables.learns(nil, mon, move, "tmhm") or Teachables.learns(nil, mon, move, "tutorMoves") then
      return Party.TMHM.able
    end
    return Party.TMHM.notAble
  end
  local species = menu.pokemon and menu.pokemon[mon.species]
  for _, id in ipairs((species and species.tmhm) or {}) do
    if id == move then return Party.TMHM.able end
  end
  return Party.TMHM.notAble
end

local Screen = {}

-- The engine's submenu, but Polished's rows: no MOVE (the summary swaps
-- moves), and an egg's Summary, Switch, Cancel.
function Screen:submenuItems(mon)
  local items = self.base.submenuItems(self, mon)
  local out = {}
  for _, item in ipairs(items) do
    if item.id ~= "MOVE" then out[#out + 1] = item end
  end
  return out
end

-- Polished's icon: icons.lua's own per species (the egg's for an egg), in
-- the mon's two colours.
function Screen:polishedIcon(mon)
  local icons = self.ctx.icons
  local entry
  if isEgg(mon) then
    entry = icons.species and icons.species.EGG
  else
    local forms = icons.forms and icons.forms[mon.species]
    entry = (forms and mon.form and forms[mon.form]) or (icons.species and icons.species[mon.species])
  end
  -- The ROM's party menu loads the first of MiniIconPointers' three
  -- pictures (the importer's `mini`, white inside); the third (`icon`) is
  -- the same art with the inside filled.  Checked against the ROM's VRAM.
  local path = entry and (entry.mini or entry.icon)
  if not path then return nil end
  return self:picImage(path)
end

function Screen:picImage(path)
  self.polishedImages = self.polishedImages or {}
  local cached = self.polishedImages[path]
  if cached == nil then
    local ok, image = pcall(love.graphics.newImage, self.ctx.cache:assetPath(path))
    cached = ok and image or false
    if cached then cached:setFilter("nearest", "nearest") end
    self.polishedImages[path] = cached
  end
  return cached or nil
end

function Screen:drawIcon(mon, px, py)
  local image = self:polishedIcon(mon)
  if not image then return self.base.drawIcon(self, mon, px, py) end
  local G = love.graphics
  local GbcPalette = require("src.render.GbcPalette")
  local Palettes = require("src.world.gen2.Palettes")
  local c = Palettes.monColors(self.palettes, isEgg(mon) and "EGG" or mon.species, mon.shiny) or {}
  -- A variant form's own colours (the red Gyarados), phase 9.
  if not isEgg(mon) then c = Forms.colors(self.game and self.game.data, mon, c) or c end
  -- InitPartyMenuOBPals: every icon's colours varied by its DVs, eggs too.
  c = VaryColors.vary(c, mon.dvs, not isEgg(mon) and mon.species or "EGG", VaryColors.paint) or c
  local colors = { WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }
  -- A fainted mon's icon in greys, as its row.
  if not isEgg(mon) and (tonumber(mon.hp) or 0) <= 0 then colors = Party.FAINT_COLORS end
  local frame = self:iconFrame(mon)
  local iw, ih = image:getDimensions()
  self.polishedQuads = self.polishedQuads or {}
  local function quad(key, x, y, w, h, sw, sh)
    local q = self.polishedQuads[key]
    if q then q:setViewport(x, y, w, h, sw, sh) else
      q = G.newQuad(x, y, w, h, sw, sh)
      self.polishedQuads[key] = q
    end
    return q
  end
  local markerRow = not isEgg(mon) and self.HELD_ROW(mon) or nil
  local marker = markerRow and self:picImage((self.ctx.icons.heldItem or {}).image or "")
  local function paint(pal, body)
    if GbcPalette.available() then
      local previous = G.getShader()
      GbcPalette.use(pal)
      body()
      G.setShader(previous)
    else
      body()
    end
  end
  G.setColor(1, 1, 1, 1)
  paint(colors, function()
    if marker then
      G.draw(image, quad("tl", 0, frame * 16, 8, 8, iw, ih), px, py)
      G.draw(image, quad("tr", 8, frame * 16, 8, 8, iw, ih), px + 8, py)
      G.draw(image, quad("br", 8, frame * 16 + 8, 8, 8, iw, ih), px + 8, py + 8)
    else
      G.draw(image, quad("all", 0, frame * 16, 16, 16, iw, ih), px, py)
    end
  end)
  if marker then
    local mw, mh = marker:getDimensions()
    paint(Party.MARK_COLORS, function()
      G.draw(marker, quad("mark", 0, markerRow * 8, 8, 8, mw, mh), px, py + 8)
    end)
  end
end

-- The picked mon's picture on the card: the summary's (SummaryMenu's
-- loader, so forms, Unown and shininess are its), still, in the mon's
-- colours varied by its DVs; an egg's is the summary's egg.
function Screen:drawCardPic(x, y)
  local mon = self.party and self.party[self.index]
  if not mon then return end
  local G = love.graphics
  local GbcPalette = require("src.render.GbcPalette")
  local Palettes = require("src.world.gen2.Palettes")
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  local paper = MonCard.COL.paper
  local host = self.picHost
  if not host then
    host = { game = self.game, pokemon = self.pokemon, picCache = {} }
    self.picHost = host
  end
  G.push()
  G.translate(x, y)
  if isEgg(mon) then
    local path = self.ctx.summaryUi and self.ctx.summaryUi.eggPic
    local image = path and self:picImage(path)
    local c = Palettes.monColors(self.palettes, "EGG", mon.shiny) or {}
    if image then
      local colours = { paper, c[2] or paper, c[3] or BLACK, BLACK }
      local iw, ih = image:getDimensions()
      local function body() G.draw(image, math.floor((56 - iw) / 2), math.floor((56 - ih) / 2) + 4) end
      G.setColor(1, 1, 1, 1)
      if GbcPalette.available() then GbcPalette.with(colours, body) else body() end
    end
  else
    local ok, path, trueColor = pcall(SummaryMenu.picPath, host, mon)
    local image = ok and SummaryMenu.picImage(host, path) or nil
    if image then
      local data = self.game and self.game.data
      local base = Palettes.monColors(self.palettes, mon.species, mon.shiny)
      local c = VaryColors.vary(Forms.colors(data, mon, base) or base, mon.dvs, mon.species, VaryColors.paint)
        or base or {}
      SummaryMenu.drawPicBlock(host, image, { paper, c[2] or paper, c[3] or BLACK, BLACK }, nil, nil, trueColor)
    end
  end
  G.pop()
  G.setColor(1, 1, 1, 1)
end

-- The engine's submenu box, placed by PartyView.submenuBox.
function Party.drawSubmenu(menu)
  local Chrome = require("src.ui.gen2.Chrome")
  local b = PartyView.submenuBox(menu)
  Chrome.box(b.left, b.top, b.w, b.h)
  for r, item in ipairs(menu.items or {}) do
    local ty = b.firstY + (r - 1) * 2
    if r == menu.index then Chrome.cursor(b.labelX - 1, ty) end
    Chrome.print(item.label or "", b.labelX, ty)
  end
end

function Screen:drawPanel()
  local view = Party.view(self.ctx, self)
  self.polishedView = view
  local list = PartyView.layout(view, self.ctx.log)
  MonCard.draw(list, {
    icon = function(d)
      local mon = self.party[d.slot]
      if mon then self:drawIcon(mon, d.x, d.y + self:iconBob(d.slot, mon)) end
    end,
    pic = function(d) self:drawCardPic(d.x, d.y) end,
  })
  local Chrome = require("src.ui.gen2.Chrome")
  if view.result then
    -- PrintPartyMenuActionText's box, as the engine places it, only while
    -- the message is up.
    Chrome.textbox(0, 12, 18, 4)
    for i, line in ipairs(view.result) do
      if i <= 2 then Chrome.print(line, 1, 12 + i * 2) end
    end
  end
  if view.submenu then Party.drawSubmenu(view.submenu) end
  love.graphics.setColor(1, 1, 1, 1)
end

function Party.new(ctx, game, opts)
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  local self = PartyMenu.new(game, opts)
  local class = setmetatable({ base = PartyMenu, HELD_ROW = PartyMenu.heldMarkerRow }, { __index = PartyMenu })
  for k, v in pairs(Screen) do class[k] = v end
  class.__index = class
  setmetatable(self, class)
  self.ctx = ctx
  -- PARTYMENUACTION_MOVE_RELEARNER's column (Relearn.lua).
  self.relearner = opts and opts.relearner or nil
  -- Which of PartyMenuStrings the engine's prompt is.
  for key, source in pairs(PartyMenu.PROMPTS) do
    if self.prompt == source then self.promptKey = key end
  end
  return self
end

-- A mon's mini (icons.lua's, its form's or the egg's) at (x, y), cut out
-- by its mask (ui/MiniKey.lua) so it sits on any colour, in the mon's
-- colours varied by its DVs: the summary's bar.  `ctx` has the cache and
-- icons.
function Party.miniImage(ctx, mon)
  local icons = ctx.icons
  local entry
  if isEgg(mon) then
    entry = icons.species and icons.species.EGG
  else
    local forms = icons.forms and icons.forms[mon.species]
    entry = (forms and mon.form and forms[mon.form]) or (icons.species and icons.species[mon.species])
  end
  local path = entry and (entry.mini or entry.icon)
  if not path then return nil end
  return MiniKey.image(function(p) return ctx.cache:assetPath(p) end, path)
end

function Party.drawMini(ctx, mon, palettes, data, x, y)
  if not (mon and ctx and ctx.cache and ctx.icons) then return end
  local img = Party.miniImage(ctx, mon)
  if not img then return end
  local Palettes = require("src.world.gen2.Palettes")
  local GbcPalette = require("src.render.GbcPalette")
  local species = isEgg(mon) and "EGG" or mon.species
  local c = Palettes.monColors(palettes, species, mon.shiny) or {}
  if not isEgg(mon) then c = Forms.colors(data, mon, c) or c end
  c = VaryColors.vary(c, mon.dvs, species, VaryColors.paint) or c
  local colours = { WHITE, c[2] or WHITE, c[3] or BLACK, BLACK }
  local G = love.graphics
  local iw, ih = img:getDimensions()
  Party.miniQuad = Party.miniQuad or G.newQuad(0, 0, 16, 16, iw, ih)
  Party.miniQuad:setViewport(0, 0, 16, 16, iw, ih)
  G.setColor(1, 1, 1, 1)
  local function body() G.draw(img, Party.miniQuad, x, y) end
  if GbcPalette.available() then GbcPalette.with(colours, body) else body() end
end

-- SetPartyMonMiniAnimSpeed (engine/gfx/mon_icons.asm): an egg's icon
-- moves at the speed of an HP band picked by the cycles left, with the
-- summary's thresholds (below 6 the full-HP speed, below 11 the yellow
-- one, else the red one), so an egg close to hatching shakes fast.  The
-- engine picks the band from the HP for every icon (PartyMenu.iconHpBand,
-- which the frame duration and the bob both read).  A patch of an engine
-- module: docs/dev/cart-seams.md.
function Party.eggBand(cycles)
  cycles = tonumber(cycles) or 0
  if cycles < 6 then return "green" end
  if cycles < 11 then return "yellow" end
  return "red"
end

function Party.patchEggSpeed(PartyMenu)
  local band = Patch.original(PartyMenu, "iconHpBand")
  Patch.wrap(PartyMenu, "iconHpBand", function(mon, ...)
    if type(mon) == "table" and (mon.isEgg == true or mon.species == "EGG") then
      return Party.eggBand(mon.eggSteps)
    end
    return band(mon, ...)
  end)
end

-- No Cancel row (party-summary plan, decision 3): the list is the party,
-- and A on an empty one leaves as B does.  On the engine's PartyMenu (the
-- class every Gen2PartyMenu inherits); no LOVE needed.
function Party.patchCancel(PartyMenu)
  if PartyMenu.cartNoCancel then return end
  PartyMenu.cartNoCancel = true
  Patch.replace(PartyMenu, "count", function(self) return math.max(1, #(self.party or {})) end)
  Patch.replace(PartyMenu, "isCancel", function(self) return #(self.party or {}) == 0 end)
end

-- The Move Tutor's party list (docs/dev/move-screens-plan.md,
-- decision 9): the engine's MoveTutor:buildList calls PartyMenu.new
-- itself, past the screens registry, so its list was the engine's.  The
-- same options through Party.new; "Able / Not able / Learned" comes from
-- Party.tmhmLabel over the tutor's species view (TM/HM and tutor moves).
function Party.patchMoveTutor(MoveTutor, ctx)
  Party.tutorCtx = ctx
  if MoveTutor.cartPartyList then return end
  MoveTutor.cartPartyList = true
  Patch.replace(MoveTutor, "buildList", function(self)
    return Party.new(Party.tutorCtx, self.game, {
      prompt = "teach",
      tmhm = { move = self.move },
      pokemon = self.view,
      onChoose = function(_, mon) self:picked(mon) end,
      onCancel = function() self:finish(false) end,
    })
  end)
end

function Party.apply(mod, cache, Log)
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  Party.patchEggSpeed(PartyMenu)
  local ctx = Party.context(cache)
  if not ctx.font.image then
    Log.say("party menu stays the engine's: no font in the cache")
    return false
  end
  Party.patchCancel(PartyMenu)
  Patch.replace(PartyMenu, "heldMarkerRow", function(mon)
    local data = mod.game and mod.game.data
    return HeldMark.monRow(mon, data and data.items)
  end)
  local ok, summaryUi = pcall(cache.data, cache, "summary_ui")
  ctx.summaryUi = ok and summaryUi or nil
  local okMoves, moves = pcall(cache.data, cache, "moves")
  ctx.moves = okMoves and moves or nil
  ctx.log = Log and Log.say
  ctx.Chevrons = require((MODULE:gsub("ui%.Party$", "battle.Chevrons")))
  local Evolutions = require((MODULE:gsub("ui%.Party$", "Evolutions")))
  Party.canEvolve = function(mon) return Evolutions.canNowInGame(mon) ~= nil end
  mod.content.screens:register("Gen2PartyMenu", {
    new = function(game, opts) return Party.new(ctx, game, opts) end,
  })
  local okTutor, MoveTutor = pcall(require, "src.ui.gen2.MoveTutor")
  if okTutor and type(MoveTutor) == "table" then Party.patchMoveTutor(MoveTutor, ctx) end
  Log.say("party menu: the cart's (the list and the card)")
  return true
end

return Party
