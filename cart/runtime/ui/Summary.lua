-- The summary (docs/dev/party-summary-plan.md, PR 2).
--
-- The engine's SummaryMenu keeps the model: the pic and its animation, the
-- cry, the mon switch and the move swap.  This module registers it as
-- Gen2SummaryMenu (a subclass), builds the view of one mon (`Summary.view`:
-- every value the tabs print, from the mon and the cache) and draws it
-- through ui/SummaryView.lua: three tabs, Info, Stats and Moves, and the
-- egg's screen.
--
--   left/right   the tab (wraps); up/down the mon, as before
--   A on Moves   the cursor on the moves: up/down a move, A picks one to
--                swap and A again swaps (not in battle), B leaves the moves
--   START        the species' Pokédex entry on its Moves tab (not in
--                battle, not for an egg, only once the player has the
--                Pokédex); B there comes back here
--
-- Until this plan the screen was Polished's five tile pages (phase 5, and
-- the cart's IV/EV page); their texts are in the tabs: nature,
-- characteristic and met line on Info, IVs, EVs and Hyper Training on
-- Stats.  The MOVE row of the party submenu (moveScreen) keeps the engine's
-- screen.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local MODULE = ...
local SummaryView = require((MODULE:gsub("Summary$", "SummaryView")))
local MonCard = require((MODULE:gsub("Summary$", "MonCard")))
local Party = require((MODULE:gsub("Summary$", "Party")))
local VaryColors = require((MODULE:gsub("Summary$", "VaryColors")))
local Forms = require((MODULE:gsub("ui%.Summary$", "Forms")))

local Summary = {}

Summary.INFO, Summary.STATS, Summary.MOVES = 0, 1, 2
Summary.PAGES = 3

-- RGB 0-31 the way the cache's palettes are scaled.
local rgb = Util.rgb
local WHITE, BLACK = rgb(31, 31, 31), rgb(0, 0, 0)

-- GetStatusConditionIndex.
Summary.STATUS_INDEX = { psn = 1, par = 2, slp = 3, brn = 4, frz = 5, toxic = 6 }
Summary.STATUS_KEY = { [0] = "OK", "PSN", "PAR", "SLP", "BRN", "FRZ", "TOX", "FNT" }
local STATUS_CLASS = {
  psn = "psn", poison = "psn", brn = "brn", burn = "brn", frz = "frz", freeze = "frz",
  par = "par", paralysis = "par", paralyze = "par", slp = "slp", sleep = "slp",
}
Summary.EVOLVE_MARK = "↑"

function Summary.statusIndex(status)
  if not status then return 0 end
  local key = tostring(status):lower()
  if key == "toxic" or key == "tox" then return Summary.STATUS_INDEX.toxic end
  return Summary.STATUS_INDEX[STATUS_CLASS[key] or ""] or 0
end

-- GetHPPal (home/tilemap.asm), the same thresholds as Hud.hpPalette.
function Summary.hpPalette(pixels)
  pixels = pixels or 0
  if pixels >= 25 then return "green" end
  if pixels >= 10 then return "yellow" end
  return "red"
end

-- MostStatNames' order, and the keys the stats are kept under.
Summary.STAT_KEYS = { "attack", "defense", "specialAttack", "specialDefense", "speed" }
Summary.STAT_NAMES = "Attack\nDefense\nSp.Atk\nSp.Def\nSpeed"

-- CalcExpBar: 56 minus the remaining exp's share of the level's span.
function Summary.expPixels(exp, atLevel, atNext)
  local span = (atNext or 0) - (atLevel or 0)
  if span <= 0 then return 56 end
  local remaining = math.max(0, math.min(span, atNext - (exp or 0)))
  return 56 - math.floor(remaining * 56 / span)
end

-- .TN_PrintCharacteristics: the best DV, ties to the first of Attack, HP,
-- Speed, Defense, Sp.Def, Sp.Atk; then 5 * stat + (2 * DV + 1) % 5, the
-- stat counted HP 0, Atk 1, Def 2, SAt 3, SDf 4, Spe 5 (the table's order).
local CHARACTER_ORDER = {
  { "attack", 1 }, { "hp", 0 }, { "speed", 5 }, { "defense", 2 },
  { "specialDefense", 4 }, { "specialAttack", 3 },
}
function Summary.characteristic(dvs)
  dvs = dvs or {}
  local best, stat = -1, 1
  for _, entry in ipairs(CHARACTER_ORDER) do
    local value = math.floor(tonumber(dvs[entry[1]]) or 0)
    if value > best then best, stat = value, entry[2] end
  end
  return stat * 5 + (best * 2 + 1) % 5
end

-- The met line's two parts: the time and level (row 14), the place (row 17).
function Summary.metLine(caught, landmarkName)
  if type(caught) ~= "table" then return nil, nil end
  local time = Summary.TIME_NAMES[(tonumber(caught.time) or 0) % 4]
  local level = tonumber(caught.level) or 0
  local how
  if level == 255 then how = "from Egg"
  elseif level == 0 then how = "by trade"
  else how = level end
  local place
  local location = tonumber(caught.location) or 0
  if location == 255 then place = "Event Pokémon"
  elseif location ~= 0 then place = landmarkName end
  return { time = time, how = how }, place
end
Summary.TIME_NAMES = { [0] = "Evening", "Morning", "Day", "Night" }

Summary.IVEV_KEYS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }

local isEgg = Util.isEgg

function Summary.context(cache, data)
  local ctx = { cache = cache, data = data }
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  ctx.ui = load("summary_ui") or {}
  ctx.battleUi = load("battle_ui") or {}
  ctx.font = load("font") or {}
  ctx.names = load("names") or {}
  ctx.constants = load("constants") or {}
  ctx.moves = load("moves") or {}
  ctx.items = load("items") or {}
  ctx.graphics = (load("menu_gfx") or {}).graphics or {}
  ctx.landmarks = load("landmarks") or {}
  local dex = load("pokedex") or {}
  ctx.dex = {}
  for i, species in ipairs(dex.newOrder or {}) do ctx.dex[species] = i end
  ctx.abilityIndex = {}
  for i, id in ipairs(ctx.constants.abilityOrder or {}) do ctx.abilityIndex[id] = i - 1 end
  ctx.itemIndex = {}
  for i, id in ipairs(((ctx.constants.items or {}).itemOrder) or {}) do ctx.itemIndex[id] = i - 1 end
  ctx.typeIndex = {}
  for name, index in pairs(ctx.constants.types or {}) do ctx.typeIndex[name] = index end
  ctx.categoryIndex = {}
  for i, key in ipairs(ctx.constants.moveCategoryOrder or { "PHYSICAL", "SPECIAL", "STATUS" }) do
    ctx.categoryIndex[key] = i - 1
  end
  return ctx
end

-- The IV/EV page's values: the DV each stat reads (15 under PERFECT STATS)
-- as DV x 2 + 1; a stat a Bottle Cap trained reads 15 (31), as Stats.calc
-- counts it, and keeps its mark; PERFECT STATS shows 31 everywhere),
-- the EVs and their total, and the EV GAIN mode.
function Summary.ivevView(view, Stats, mon)
  local settings = (Stats.settings and Stats.settings()) or Stats.DEFAULT_SETTINGS or {}
  local d = Stats.view(mon.dvs)
  local e = Stats.evView(mon.statExp)
  local trained = type(d.hyperTrained) == "table" and d.hyperTrained or {}
  view.ivs, view.evs, view.hyper = {}, {}, {}
  view.evMode = settings.evs or "modern"
  local total = 0
  for _, key in ipairs(Summary.IVEV_KEYS) do
    local dv = (settings.perfectStats or trained[key]) and 15 or (d[key] or 0)
    view.ivs[key] = dv * 2 + 1
    view.hyper[key] = trained[key] and true or nil
    view.evs[key] = e[key] or 0
    total = total + (e[key] or 0)
  end
  view.evTotal = total
end

-- SummaryScreen_Egg's ladder on the cycles left: below 6, 11, 41.
function Summary.eggView(view, ui, menu, mon)
  local Palettes = require("src.world.gen2.Palettes")
  local cycles = tonumber(mon.eggSteps) or 0
  local status = ui.eggStatus or {}
  view.egg = true
  view.eggStatus = status[cycles < 6 and 1 or cycles < 11 and 2 or cycles < 0x29 and 3 or 4]
  local c = Palettes.monColors(menu.palettes, "EGG", mon.shiny)
  view.colors = { pokemon = c and { WHITE, c[2], c[3], BLACK } or nil }
  view.ball = 1
  return view
end

-- The first page's numbers: level, marks, ball, trainer, EXP and HP.
function Summary.infoView(view, ctx, menu, mon, def, caught)
  local Mon = require("src.battle.gen2.Mon")
  local HpBar = require("src.battle.gen2.HpBar")
  local Pokerus = require("src.core.gen2.Pokerus")
  view.level = mon.level or 1
  view.nextLevel = math.min(Mon.MAX_LEVEL, view.level + 1)
  view.gender = mon.gender
  view.shiny = mon.shiny and true or false
  -- The "can evolve" mark.
  view.canEvolve = ctx.canEvolve and ctx.canEvolve(mon) and true or false
  if Pokerus.isInfected(mon) then view.pokerus = "infected"
  elseif Pokerus.isImmune(mon) then view.pokerus = "immune" end
  view.dex = ctx.dex[mon.species] or 0
  view.nickname = Mon.displayName(mon)
  view.speciesName = def.name or mon.species
  local ball = (caught and caught.ball) or mon.caughtBall or "POKE_BALL"
  view.ball = ball == "PARK_BALL" and 0 or (ctx.itemIndex[ball] or 1)
  view.ot = menu:otName()
  view.id = menu:otId()
  view.status = Summary.statusIndex(mon.status)
  view.exp = mon.experience or 0
  view.expToNext = menu:expToNext()
  local growth = menu:growth()
  if growth and view.level < Mon.MAX_LEVEL then
    view.expPixels = Summary.expPixels(view.exp, Mon.experienceForLevel(growth, view.level),
      Mon.experienceForLevel(growth, view.level + 1))
  else
    view.expPixels = 0
  end
  view.hp = mon.hp or 0
  view.maxHp = mon.maxHp or (mon.stats and mon.stats.hp) or 0
  view.hpPixels = HpBar.pixels(view.hp, view.maxHp)
  view.hpPal = Summary.hpPalette(view.hpPixels)
  view.stats = mon.stats or {}
end

-- Nature, characteristic, IVs and EVs, where it was met, ability and types.
-- The name of a caught mon's place: its landmark's, or a place of the
-- cart's own with no landmark (Trial Isle's prizes, `caught.place`).
function Summary.placeName(caught, landmarks)
  if not caught then return nil end
  if type(caught.place) == "string" then return caught.place end
  local order = landmarks and landmarks.order or {}
  local record = (landmarks and landmarks.landmarks or {})[order[(tonumber(caught.location) or 0) + 1] or ""]
  return record and record.name and (record.name:gsub("\n", " ")) or nil
end

function Summary.traitsView(view, ctx, ui, mon, def, caught)
  local dvs = mon.dvs or {}
  if ctx.Stats and dvs.nature then
    view.natureUp, view.natureDown = ctx.Stats.natureStats(dvs.nature)
    local n = 0
    for i, name in ipairs(ctx.Stats.NATURES) do if name == dvs.nature then n = i - 1 end end
    view.natureName = (ctx.names.natures or {})[n]
  end
  view.characteristic = (ui.characteristics or {})[Summary.characteristic(dvs)]
  if ctx.Stats then Summary.ivevView(view, ctx.Stats, mon) end
  view.met, view.metPlace = Summary.metLine(caught, Summary.placeName(caught, ctx.landmarks))
  local ability = ctx.Identity and ctx.Identity.abilityOf(mon)
  if ability then
    view.abilityName = (ctx.names.abilities or {})[ctx.abilityIndex[ability] or 0] or ability
    view.abilityDesc = (ui.abilities or {})[ability]
  end
  view.abilitySlot = dvs.abilitySlot or 1
  local types = (mon.types or def.types) or {}
  view.type1 = ctx.typeIndex[types[1] or "NORMAL"] or 0
  view.type2 = ctx.typeIndex[types[2] or types[1] or "NORMAL"] or view.type1
  view.types = Summary.typeList(types)
end

-- The pills' types: a single type listed twice is one.
function Summary.typeList(types)
  local out = {}
  for _, t in ipairs(types or {}) do
    if t ~= out[1] then out[#out + 1] = t end
  end
  return out
end

-- Hidden Power's type as the menus show it (docs/dev/info-unlocks-plan.md,
-- decision 9): the mon's own with the Type Prism (or INFO All), UNKNOWN_T
-- ("???") without it.  nil for any other move.
function Summary.hiddenPowerType(id, def, mon, Stats, prism)
  local effect = type(def) == "table" and def.effect
  if id ~= "HIDDEN_POWER" and effect ~= "EFFECT_HIDDEN_POWER" then return nil end
  if not prism then return "UNKNOWN_T" end
  if not (Stats and type(mon) == "table" and mon.dvs) then return nil end
  local ok, t = pcall(Stats.hiddenPowerType, mon.dvs)
  return ok and t or nil
end

-- One move's row: name, PP, type, category, power, accuracy, description.
-- `typeName` overrides the move's type (Hidden Power's).
function Summary.moveView(ctx, data, entry, typeName)
  local Mon = require("src.battle.gen2.Mon")
  local m = ctx.moves[entry.id] or {}
  local engineDef = data.moves and data.moves[entry.id] or {}
  typeName = typeName or m.type or engineDef.type or "NORMAL"
  return {
    id = entry.id, name = m.name or engineDef.name or entry.id,
    pp = entry.pp or 0, maxPp = Mon.maxPpOf(entry, data),
    type = ctx.typeIndex[typeName] or 0,
    typeName = typeName,
    category = m.category and tostring(m.category):upper() or "PHYSICAL",
    power = m.power or engineDef.power, accuracy = m.accuracy,
    neverMiss = m.ignoresAccuracy or m.accuracyRaw == 255 or m.accuracy == nil,
    desc = m.description,
  }
end

-- The held item and the moves page.
function Summary.itemMovesView(view, ctx, ui, menu, mon, data)
  local Mon = require("src.battle.gen2.Mon")
  if mon.item then
    local item = ctx.items[mon.item] or (data.items and data.items[mon.item]) or {}
    view.item = true
    view.itemName = item.name or mon.item
    view.itemDesc = item.description
    view.itemIcon = (ui.itemIcons or {})[item.cartIconFrom or mon.item]
    if not view.itemIcon then view.item = false end
  end
  view.moves = {}
  local count = 0
  local prism = Summary.unlocked(menu, "TYPE_PRISM")
  for _, entry in ipairs(Mon.partyMoves(mon)) do
    if type(entry) == "table" and entry.id then
      count = count + 1
      local hp = Summary.hiddenPowerType(entry.id, data.moves and data.moves[entry.id], mon, ctx.Stats, prism)
      view.moves[count] = Summary.moveView(ctx, data, entry, hp)
      -- In battle, how the move fares against the foe on the field
      -- (docs/dev/switch-effectiveness-plan.md).
      if view.inBattle and ctx.Chevrons then
        view.moves[count].mark, view.moves[count].markColour = ctx.Chevrons.forParty(menu.game, mon, entry.id)
      end
    end
  end
  view.moveCount = count
  view.moveInfo = menu.polishedInfo
  view.categoryIndex = ctx.categoryIndex
end

-- The page colours.
function Summary.colorsView(view, ctx, ui, bui, menu, mon, data)
  local Palettes = require("src.world.gen2.Palettes")
  local itemOrder = ((ctx.constants.items or {}).itemOrder) or {}
  local typeColors = {}
  for name, index in pairs(ctx.typeIndex) do typeColors[index] = (bui.types or {})[name] end
  view.colors = {
    -- VaryBGPal1ByTempMonDVs.
    pokemon = VaryColors.vary(Forms.colors(data, mon, Palettes.monColors(menu.palettes, mon.species, mon.shiny))
      or Palettes.monColors(menu.palettes, mon.species, mon.shiny), mon.dvs, mon.species, VaryColors.paint),
    item = mon.item and ((data.items and data.items[mon.item] or {}).cartColors
      or (ui.itemColors or {})[mon.item]) or nil,
    ball = (ui.itemColors or {})[itemOrder[view.ball + 1] or "POKE_BALL"],
    genderExp = bui.expGender,
    status = bui.status,
    types = typeColors,
    categories = bui.categories,
  }
  if view.colors.pokemon then
    local c = view.colors.pokemon
    view.colors.pokemon = { WHITE, c[2], c[3], BLACK }
  end
  view.typeColours = bui.types or {}
  view.ballColours = view.colors.ball
end

-- Whether the save on screen has `id`'s information (InfoUnlocks.has).
function Summary.unlocked(menu, id)
  local InfoUnlocks = require((MODULE:gsub("ui%.Summary$", "InfoUnlocks")))
  return InfoUnlocks.has(menu and menu.game and menu.game.save, id)
end

-- The view of one mon: every value a page prints, from the mon and the
-- cart's data.  `menu` is the screen (the engine's SummaryMenu helpers).
function Summary.view(ctx, menu)
  local mon = menu.mon or {}
  local data = (menu.game and menu.game.data) or ctx.data or {}
  local def = menu:speciesDef() or {}
  local ui, bui = ctx.ui or {}, ctx.battleUi or {}
  local view = { page = menu.polishedPage or 0, log = ctx.log, inBattle = Summary.inBattle(menu.game) }
  if isEgg(mon) then return Summary.eggView(view, ui, menu, mon) end
  view.statusKey = MonCard.statusKey(mon.status, mon.hp)
  local caught = ctx.CaughtData and ctx.CaughtData.of(mon) or nil
  Summary.infoView(view, ctx, menu, mon, def, caught)
  Summary.traitsView(view, ctx, ui, mon, def, caught)
  -- Without the Stat Scope the Stats tab has no IV and EV columns
  -- (docs/dev/info-unlocks-plan.md, decision 6).
  view.statsHidden = not Summary.unlocked(menu, "STAT_SCOPE")
  -- The mon's Hidden Power type on the Stats tab, known move or not
  -- ("???" without the Type Prism).
  view.hiddenPower = Summary.hiddenPowerType("HIDDEN_POWER", nil, mon, ctx.Stats,
    Summary.unlocked(menu, "TYPE_PRISM"))
  Summary.itemMovesView(view, ctx, ui, menu, mon, data)
  Summary.colorsView(view, ctx, ui, bui, menu, mon, data)
  -- START's hint at the foot when it opens the Pokédex.
  view.dexHint = Summary.canOpenDex(menu.game, mon) or nil
  return view
end

-- The screen: the engine's SummaryMenu, with Polished's pages and input.
local Screen = {}

local function sfx(menu, name)
  local data = menu.game and menu.game.data
  local ok, Sound = pcall(require, "src.core.Sound")
  if ok and data and Sound and Sound.play then pcall(Sound.play, data, name) end
end

function Summary.inBattle(game)
  local states = game and game.stack and game.stack.states or {}
  for _, state in ipairs(states) do
    if type(state) == "table" and state.battle then return true end
  end
  return false
end

-- SummaryScreen_GetAnimationParam: a fainted, frozen or asleep mon is
-- neither animated nor heard.
function Screen:playCry()
  local mon = self.mon
  if not isEgg(mon) and mon then
    local status = Summary.statusIndex(mon.status)
    if (mon.hp or 0) <= 0 or status == 3 or status == 5 then
      self.picAnim = nil
      return
    end
  end
  return self.base.playCry(self)
end

-- The pic in the view's colours: VaryBGPal1ByTempMonDVs over the mon's
-- palette, a variant form's own (the engine's drawPic reads the species').
function Screen:drawPic()
  local mon = self.mon
  local colors = self.cartView and self.cartView.colors and self.cartView.colors.pokemon
  if not (mon and colors) then return self.base.drawPic(self) end
  local image, trueColor = self:picFor(mon)
  if not image then return end
  local sheet, quad, size = self:picAnimFrame()
  if sheet then
    return self:drawPicBlock(sheet, colors, quad, size, self.picAnim.trueColor)
  end
  self:drawPicBlock(image, colors, nil, nil, trueColor)
end

function Screen:switchMon(delta)
  local moved = self.base.switchMon(self, delta)
  if moved then self.dirty = true end
  return moved
end

function Screen:updateMoveInfo(input)
  local info = self.polishedInfo
  local count = math.max(1, #(Summary.view(self.ctx, self).moves))
  if input:wasPressed("b") then
    sfx(self, "Sfx_ReadText2")
    if info.swap ~= nil then
      info.swap = nil
    else
      self.polishedInfo = nil
    end
    self.dirty = true
  elseif input:wasPressed("a") or input:wasPressed("select") then
    -- Not in battle (wBattleMode).
    if Summary.inBattle(self.game) then return end
    if info.swap == nil then
      sfx(self, "Sfx_ReadText2")
      info.swap = info.index
    else
      if info.swap ~= info.index and self:swapMoves(info.swap + 1, info.index + 1) then
        self:playSwapSfxTwice()
      else
        self:playSwapSfx()
      end
      info.swap = nil
    end
    self.dirty = true
  elseif input:wasPressed("up") then
    info.index = info.index > 0 and info.index - 1 or count - 1
    self.dirty = true
  elseif input:wasPressed("down") then
    info.index = info.index < count - 1 and info.index + 1 or 0
    self.dirty = true
  end
end

-- Whether START opens the Pokédex: a mon (not an egg), out of battle, with
-- the Pokédex in hand (ENGINE_POKEDEX; ScriptLink writes it to
-- save.pokedexReceived, the start menu's own test).
function Summary.canOpenDex(game, mon)
  if type(mon) ~= "table" or not mon.species or isEgg(mon) then return false end
  if Summary.inBattle(game) then return false end
  local save = game and game.save
  return type(save) == "table" and save.pokedexReceived == true
end

-- The Pokédex's options for the mon: its species and form, on Moves.
function Summary.dexOptions(mon, onClose)
  local DexForms = require((MODULE:gsub("ui%.Summary$", "DexForms")))
  return {
    pinned = { species = mon.species, form = DexForms.formOf(mon), page = "moves" },
    onClose = onClose,
  }
end

-- START: the species' entry over the summary; its B pops it, and the
-- summary is as it was left.
function Screen:openDex()
  local game = self.game
  if not Summary.canOpenDex(game, self.mon) then return false end
  local Screens = require("src.ui.Screens")
  local ok, err = pcall(Screens.push, game, "Gen2PokedexMenu", Summary.dexOptions(self.mon, function()
    game.stack:pop()
    self.dirty = true
  end))
  if not ok then
    if self.ctx and self.ctx.log then self.ctx.log("summary: no Pokédex: %s", tostring(err)) end
    return false
  end
  sfx(self, "Sfx_ReadText2")
  -- Lyra's summary tip is found (Tips.lua).
  pcall(function() require((MODULE:gsub("ui%.Summary$", "Tips"))).use(game.save, "sumdex") end)
  return true
end

-- SummaryScreenLoop's .Joypad, over three tabs.
function Screen:update(_dt)
  self:stepPicAnim()
  local input = self.game and self.game.input
  if not input then return end
  if self:tickRepeatSfx() then return end
  if self.polishedInfo then return self:updateMoveInfo(input) end
  local egg = isEgg(self.mon)
  if input:wasPressed("b") then
    self:close()
  elseif egg and not (input:wasPressed("up") or input:wasPressed("down")) then
    -- An egg's joypad mask is up, down and B.
    return
  elseif input:wasPressed("left") then
    self.polishedPage = (self.polishedPage + Summary.PAGES - 1) % Summary.PAGES
    self.dirty = true
  elseif input:wasPressed("right") then
    self.polishedPage = (self.polishedPage + 1) % Summary.PAGES
    self.dirty = true
  elseif input:wasPressed("start") then
    self:openDex()
  elseif input:wasPressed("a") then
    if self.polishedPage == Summary.MOVES then
      sfx(self, "Sfx_ReadText2")
      self.polishedInfo = { index = 0 }
      self.dirty = true
    end
  elseif input:wasPressed("up") then
    self:switchMon(-1)
  elseif input:wasPressed("down") then
    self:switchMon(1)
  end
end

-- Polished's egg: the 5x5 EggPic one tile in and two down in the 7x7 block,
-- mirrored like every summary pic (wBoxAlignment), measured on the ROM.  The
-- pic is summary_ui.eggPic (Polished's cache has no menu_gfx.eggHatch, which
-- the engine's drawEggPic reads), coloured by the EGG row.
function Screen:drawPolishedEggPic()
  local path = self.ctx.ui and self.ctx.ui.eggPic
  local image = path and self:cachePic(path)
  if not image then return self:drawEggPic() end
  local Palettes = require("src.world.gen2.Palettes")
  local GbcPalette = require("src.render.GbcPalette")
  local colors = Palettes.monColors(self.palettes, "EGG", self.mon and self.mon.shiny)
  local G = love.graphics
  G.setColor(1, 1, 1, 1)
  local function body() G.draw(image, 8 + image:getWidth(), 16, 0, -1, 1) end
  if colors and GbcPalette.available() then
    GbcPalette.with({ WHITE, colors[2], colors[3], BLACK }, body)
  else
    body()
  end
  G.setColor(1, 1, 1, 1)
end

-- A picture from the cache (the egg's).
function Screen:cachePic(path)
  self.cachePics = self.cachePics or {}
  local cached = self.cachePics[path]
  if cached == nil then
    local ok, image = pcall(love.graphics.newImage, self.ctx.cache:assetPath(path))
    cached = ok and image or false
    if cached then cached:setFilter("nearest", "nearest") end
    self.cachePics[path] = cached
  end
  return cached or nil
end

function Screen:drawPanel()
  local G = love.graphics
  if self.dirty or not self.cartView then
    self.cartView = Summary.view(self.ctx, self)
    self.dirty = false
  end
  local view = self.cartView
  MonCard.draw(SummaryView.layout(view), {
    pic = function(d)
      G.push()
      G.translate(d.x, d.y)
      if view.egg then self:drawPolishedEggPic() else self:drawPic() end
      G.pop()
    end,
    icon = function(d)
      Party.drawMini(self.ctx, self.mon, self.palettes, self.game and self.game.data, d.x, d.y)
    end,
  })
  G.setColor(1, 1, 1, 1)
end

function Summary.new(ctx, game, opts)
  local SummaryMenu = require("src.ui.gen2.SummaryMenu")
  opts = opts or {}
  if opts.moveScreen then return SummaryMenu.new(game, opts) end
  -- The engine's constructor plays the cry; ours decides whether it plays.
  -- A swap for the constructor's call only, put back at once: not a
  -- Patch (it runs on every screen, and Patch refuses a second one).
  local playCry = SummaryMenu.playCry
  SummaryMenu.playCry = function() end
  local ok, self = pcall(SummaryMenu.new, game, opts)
  SummaryMenu.playCry = playCry
  if not ok then error(self, 0) end
  local class = setmetatable({ base = SummaryMenu }, { __index = SummaryMenu })
  for k, v in pairs(Screen) do class[k] = v end
  class.__index = class
  setmetatable(self, class)
  self.ctx = ctx
  self.polishedPage = Summary.INFO
  self.dirty = true
  self:playCry()
  return self
end

-- Registers the screen, and records the ball a mon is caught in
-- (PokeBallEffect writes wEnemyMonCaughtBall; the engine keeps no ball).
function Summary.apply(mod, cache, Log)
  local ok, ui = pcall(cache.data, cache, "summary_ui")
  if not (ok and ui) then
    Log.say("summary stays the engine's: %s", tostring(ui))
    return false
  end
  local runtime = MODULE:gsub("ui%.Summary$", "")
  local ctx = Summary.context(cache, nil)
  ctx.log = Log and Log.say
  local okIcons, icons = pcall(cache.data, cache, "icons")
  ctx.icons = okIcons and icons or {}
  ctx.Stats = require(runtime .. "battle.Stats")
  ctx.Identity = require(runtime .. "battle.Identity")
  ctx.Chevrons = require(runtime .. "battle.Chevrons")
  ctx.CaughtData = require(runtime .. "CaughtData")
  local Evolutions = require(runtime .. "Evolutions")
  ctx.canEvolve = function(mon) return Evolutions.canNowInGame(mon) ~= nil end
  mod.content.screens:register("Gen2SummaryMenu", {
    new = function(game, opts) return Summary.new(ctx, game, opts) end,
  })
  Log.say("summary: the cart's (Info, Stats, Moves, the egg)")
  return true
end

return Summary
