-- The cart beside Papermon's Battle Scenes (Nexhas28/papermon, the mod
-- `papermon_battles`): battles in its 3D arenas with the cart's own HUD and
-- Polished's own Pokemon (docs/dev/papermon.md).
--
-- Papermon draws its own cards, buttons and message box.  They have no
-- power, accuracy or category, their icons are Crystal's 251, and their
-- pictures know nothing of Polished's species and forms.  Five things
-- change, all in Papermon's own tables, none in its files:
--
--   * the HUD: its card module's functions draw ui/BattleCards.lua's pieces
--     (BATTLE HUD: 3D) or its own as they are (CLASSIC);
--   * on its own cards (CLASSIC), Polished's icon, the form's own, and the
--     cart's data (PapermonClassic.lua);
--   * the Pokemon's sizes, gaps and animated sprites (PapermonPics.lua);
--   * the scene of the maps Polished adds (PapermonVenues.lua);
--   * the colours of the moves' flashes and bubbles (PapermonFx.lua).
--
-- Papermon exports nothing for battles, so its tables are found as upvalues
-- of the engine function it replaces (BattleState.drawScene), at the first
-- battle.  Not found, or an error while drawing: one log line and Papermon's
-- own HUD.
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local HookOrder = require(ROOT .. "HookOrder")
local BattleCards = require(ROOT .. "ui.BattleCards")
local InfoCards = require(ROOT .. "ui.InfoCards")
local InfoPanel = require(ROOT .. "battle.InfoPanel")
local PapermonClassic = require(ROOT .. "compat.PapermonClassic")
local PapermonFx = require(ROOT .. "compat.PapermonFx")
local PapermonPics = require(ROOT .. "compat.PapermonPics")
local PapermonVenues = require(ROOT .. "compat.PapermonVenues")
local Papermon = {}

Papermon.MOD_ID = "papermon_battles"
-- The version it was checked on.
Papermon.TESTED = "1.15.2"
-- The 1280x720 scene its arenas are framed in, and the HUD's pixels in it.
-- Three keeps the player's card under the foe's feet with the list open.
Papermon.SCENE_W, Papermon.SCENE_H = 1280, 720
Papermon.HUD_SCALE = 3

Papermon.state = { find = nil, cache = nil, Log = nil, tried = false, attached = false, failed = false }

-- ------------------------------------------------------------ finding its tables

-- Calls `visit(value)` on the upvalues of `fn`, and of the functions among
-- them, until it answers something.
local function eachUpvalue(fn, visit, seen)
  if type(fn) ~= "function" or seen[fn] then return nil end
  seen[fn] = true
  local i = 1
  while true do
    local name, value = debug.getupvalue(fn, i)
    if not name then return nil end
    local got = visit(value) or eachUpvalue(value, visit, seen)
    if got ~= nil then return got end
    i = i + 1
  end
end

local function has(t, names)
  if type(t) ~= "table" then return false end
  for _, name in ipairs(names) do
    if type(rawget(t, name)) ~= "function" then return false end
  end
  return true
end

-- The table with functions `names` among the upvalues of `fn`, or nil.
function Papermon.tableIn(fn, names)
  return eachUpvalue(fn, function(value) return has(value, names) and value or nil end, {})
end

Papermon.SCENE_FNS = { "prepare", "compose", "hudHook" }
Papermon.CARD_FNS = { "begin", "card", "team", "commands", "moves", "message", "messageText" }
Papermon.SIZE_FNS = { "height", "fit", "tall" }
Papermon.VENUE_FNS = { "venue", "forState" }

-- Papermon's modules from the engine's drawScene: the scene, its cards and
-- what its pictures need (each nil if not there); nil and why without a
-- scene or cards.
function Papermon.modules(drawScene)
  local scene = Papermon.tableIn(drawScene, Papermon.SCENE_FNS)
  if not scene then return nil, "its scene is not there" end
  local cards = Papermon.tableIn(scene.compose, Papermon.CARD_FNS)
  if not cards then return nil, "its cards are not there" end
  local animated = eachUpvalue(scene.prepare, function(value)
    if type(value) ~= "table" then return nil end
    return has(rawget(value, "own"), { "update" }) and has(rawget(value, "foe"), { "update" }) and value or nil
  end, {})
  local cutouts = eachUpvalue(scene.cutoutImage, function(value)
    return type(value) == "table" and type(rawget(value, true)) == "table"
      and type(rawget(value, false)) == "table" and value or nil
  end, {})
  return { scene = scene, cards = cards, animated = animated, cutouts = cutouts,
    size = Papermon.tableIn(scene.compose, Papermon.SIZE_FNS),
    venues = Papermon.tableIn(scene.prepare, Papermon.VENUE_FNS) }
end

-- ------------------------------------------------------------ the layout

-- The whole scale of a `w` x `h` window (pixels) and the frame in HUD
-- pixels.  Rounded down from .6 up, so a card never grows over the foe.
function Papermon.frame(w, h)
  local fit = math.min(w / Papermon.SCENE_W, h / Papermon.SCENE_H)
  local s = math.max(1, math.floor(fit * Papermon.HUD_SCALE + 0.4))
  return s, math.floor(w / s), math.floor(h / s)
end

-- BattleCards.layout3d with the message box at the bottom right, away from
-- the player's Pokemon, and the player's card clear over it.
function Papermon.layout(w, h)
  local L = BattleCards.layout3d(w, h)
  local lift = BattleCards.BOTTOM_H - BattleCards.BUTTONS_H
  L.player = { x = L.player.x, y = L.player.y - lift }
  L.message = { x = w - BattleCards.MARGIN - 160, y = L.bottomTop }
  return L
end

-- ------------------------------------------------------------ drawing

local canvases = {}
local function canvasFor(name, w, h)
  local c = canvases[name]
  if c and c:getWidth() == w and c:getHeight() == h then return c end
  if c then c:release() end
  c = love.graphics.newCanvas(w, h, { dpiscale = 1 })
  c:setFilter("nearest", "nearest")
  canvases[name] = c
  return c
end

-- The part of the window Papermon draws in (its scissor in a tall window),
-- inside the safe area, in window units.
local function windowRect()
  local G = love.graphics
  local x, y, w, h = G.getScissor()
  if not x then x, y, w, h = 0, 0, G.getDimensions() end
  local sx, sy, sw, sh = require("src.core.SafeArea").windowRect()
  local x2, y2 = math.min(x + w, sx + sw), math.min(y + h, sy + sh)
  x, y = math.max(x, sx), math.max(y, sy)
  return x, y, x2 - x, y2 - y
end

-- Draws `body(layout)` on the HUD's pixel grid over Papermon's picture.
local function paint(name, body)
  local G = love.graphics
  local dpi = G.getDPIScale()
  local x, y, w, h = windowRect()
  local s, gw, gh = Papermon.frame(w * dpi, h * dpi)
  local canvas = canvasFor(name, gw, gh)
  G.push("all")
  local ok, err = pcall(function()
    G.setCanvas(canvas)
    G.origin()
    G.setScissor()
    G.setShader()
    G.clear(0, 0, 0, 0)
    G.setBlendMode("alpha", "alphamultiply")
    G.setColor(1, 1, 1, 1)
    body(Papermon.layout(gw, gh))
  end)
  G.pop()
  if not ok then error(err, 0) end
  G.push("all")
  G.origin()
  G.setShader()
  G.setColor(1, 1, 1, 1)
  G.setBlendMode("alpha", "premultiplied")
  G.draw(canvas, x + (w - gw * s / dpi) / 2, y + (h - gh * s / dpi) / 2, 0, s / dpi, s / dpi)
  G.pop()
end

-- Both Pokemon's cards, or a trainer's six balls.
function Papermon.drawCards(state)
  paint("cards", function(L)
    BattleCards.drawEnemy(state, L.enemy.x, L.enemy.y)
    local at = state.phase == "moves" and L.playerMoves or L.player
    BattleCards.drawPlayer(state, at.x, at.y)
  end)
end

function Papermon.drawMenu(state)
  paint("action", function(L)
    BattleCards.drawWeather(state, L.weather.x, L.weather.y)
    if InfoPanel.isOpen(state) then return BattleCards.drawList(InfoCards.beside(InfoPanel.model(state), L)) end
    BattleCards.drawMenu(state, L.buttons.x, L.buttons.y)
    local hint = BattleCards.quickHint(state)
    local x, y = BattleCards.quickAt(L, hint)
    if x then BattleCards.drawList((BattleCards.quickChip(hint, L.quick.room, x, y))) end
    if InfoPanel.hint(state) then
      local out = {}
      InfoCards.chip(out, "Info", L.quick.right, (y or L.quick.row + 19) - 16)
      BattleCards.drawList(out)
    end
  end)
end

function Papermon.drawMoves(state)
  state.moveSwapIndex = Papermon.state.held
  local ok, err = pcall(paint, "action", function(L) BattleCards.drawMoves(state, L.moves.x, L.moves.y) end)
  state.moveSwapIndex = nil
  if not ok then error(err, 0) end
end

-- The game's message box and its text, as the 2D screen draws them.
function Papermon.drawMessage(state)
  local Chrome = require("src.ui.gen2.Chrome")
  paint("action", function(L)
    love.graphics.translate(L.message.x, L.message.y - 96)
    Chrome.paletteBox(0, 12, 20, 6, state:textboxPalette())
    state:printMessage(0)
  end)
end

-- ------------------------------------------------------------ the icon on its own cards

-- Polished's icon of `mon` as the tables its drawIcon reads, and its
-- colours; nil without one.
function Papermon.iconTables(state, mon)
  local MonIconObjects = require(ROOT .. "MonIconObjects")
  local polished = MonIconObjects.polished or {}
  local entry = MonIconObjects.monEntry(polished.icons, mon)
  if not (entry and entry.icon and polished.assetPath) then return nil end
  local Palettes = require("src.world.gen2.Palettes")
  local colours = Palettes.monColors(state.palettes, mon.species, mon.shiny)
  colours = require(ROOT .. "Forms").colors(state.game and state.game.data, mon, colours) or colours
  local icons = { GLEAMING = { image = polished.assetPath(entry.icon) } }
  return { species = { [mon.species] = "GLEAMING" }, icons = icons }, colours
end

-- Its `card` with Polished's icon for the length of the call.
function Papermon.withIcon(card, state, side, ...)
  local mon = state.activeMon and state:activeMon(side)
  local icons, colours
  if mon then icons, colours = Papermon.iconTables(state, mon) end
  if not icons then return card(state, side, ...) end
  local oldIcons, oldPalettes = state.icons, state.palettes
  state.icons = icons
  if colours then state.palettes = setmetatable({ partyMenu = { colours } }, { __index = oldPalettes }) end
  local ok, err = pcall(card, state, side, ...)
  state.icons, state.palettes = oldIcons, oldPalettes
  if not ok then error(err, 0) end
end

-- ------------------------------------------------------------ installing

-- Whether the cart's cards draw now.
function Papermon.on()
  return not Papermon.state.failed and BattleCards.state.hud ~= nil and BattleCards.value() == "3d"
end

local function fail(err)
  Papermon.state.failed = true
  local Log = Papermon.state.Log
  if Log then Log.say("papermon: its own battle HUD for this session (%s)", tostring(err)) end
end

-- cards[name] = `mine(state, ...)` while the cart's HUD is on, else its own.
local function replace(cards, name, mine)
  local own = cards[name]
  cards[name] = function(...)
    if Papermon.on() then
      local ok, err = pcall(mine, ...)
      if ok then return end
      fail(err)
    end
    return own(...)
  end
end

-- PapermonClassic[name](...) over its own cards, until one fails.
function Papermon.extra(name, ...)
  local st = Papermon.state
  if not PapermonClassic.state.tools then return false end
  local G = love.graphics
  local depth = G.getStackDepth()
  G.push("all")
  local ok, err = pcall(PapermonClassic[name], ...)
  while G.getStackDepth() > depth do G.pop() end
  if ok then return true end
  PapermonClassic.state.tools = nil
  if st.Log then st.Log.say("papermon: its own cards without the cart's data (%s)", tostring(err)) end
  return false
end

-- The cart's data on its own cards (CLASSIC); under `replace`, so it only
-- draws while the cart's HUD does not.
function Papermon.installClassic(cards)
  PapermonClassic.state.tools = PapermonClassic.toolsOf(cards.moves)
  local team, commands, moves = cards.team, cards.commands, cards.moves
  local left
  cards.team = function(party, visible, edge, top, player)
    if player then left = edge elseif left and Papermon.state.battle then
      Papermon.extra("weather", Papermon.state.battle, left, edge, Papermon.state.cardTop or 24)
    end
    return team(party, visible, edge, top, player)
  end
  cards.commands = function(state, x, y)
    if InfoPanel.isOpen(state) and Papermon.extra("back", state, x, y) then return end
    commands(state, x, y)
    Papermon.extra("quick", state, x, y)
    Papermon.extra("start", state, x, y)
  end
  cards.moves = function(state, x, y)
    -- Its cards are two by two; the cart's list (3D) is a column.
    Papermon.state.grid = state
    if not Papermon.extra("moves", state, x, y, cards.typeColor, Papermon.state.held) then moves(state, x, y) end
  end
end

function Papermon.installCards(cards)
  if cards.gleaming then return false end
  cards.gleaming = true
  Papermon.installClassic(cards)
  local ownCard = cards.card
  cards.card = function(state, side, ...)
    -- Called just before `team`, once a side: `team` draws both cards.
    Papermon.state.battle, Papermon.state.cardTop = state, select(2, ...)
    if Papermon.on() then return end
    Papermon.withIcon(ownCard, state, side, ...)
    Papermon.extra("overCard", state, side, ...)
  end
  replace(cards, "team", function(_, _, _, _, player)
    if player and Papermon.state.battle then Papermon.drawCards(Papermon.state.battle) end
  end)
  replace(cards, "commands", Papermon.drawMenu)
  replace(cards, "moves", Papermon.drawMoves)
  replace(cards, "message", function() end)
  replace(cards, "messageText", Papermon.drawMessage)
  return true
end

-- Polished's maps and Pokemon in its scenes: each part it finds the table of.
function Papermon.installScenes(modules)
  local st = Papermon.state
  local formOf = require(ROOT .. "Forms").of
  local function monOf(side)
    local battle = st.battle
    return battle and battle.activeMon and battle:activeMon(side) or nil
  end
  if modules.venues then PapermonVenues.install(modules.venues) end
  if modules.animated then PapermonPics.installSprites(modules.animated, formOf) end
  if modules.cutouts then PapermonPics.installGaps(modules.cutouts, function() return st.battle end) end
  if modules.size and st.cache then
    PapermonPics.installSizes(modules.size, st.cache:data("pokedex"), monOf, formOf)
  end
end

-- Whether the cart draws the move list: on its HUD, or on Papermon's.
function Papermon.ownsMoves()
  return Papermon.on() or PapermonClassic.state.tools ~= nil
end

-- With a move held for a swap (SELECT) Papermon shows Crystal's own list in
-- the corner; the cart's lists mark the held row (`state.held`), so the scene
-- draws without knowing of it.
function Papermon.installSwap(scene)
  if type(scene.prepare) ~= "function" or type(scene.compose) ~= "function" then return end
  for _, name in ipairs({ "prepare", "compose" }) do
    local own = scene[name]
    scene[name] = function(...)
      local st, battle = Papermon.state, name == "prepare" and (...) or Papermon.state.battle
      if type(battle) ~= "table" or battle.phase ~= "moves" or not Papermon.ownsMoves() then return own(...) end
      st.held, battle.moveSwapIndex = battle.moveSwapIndex, nil
      local result = { pcall(own, ...) }
      battle.moveSwapIndex, st.held = st.held, nil
      if not result[1] then error(result[2], 0) end
      return unpack(result, 2)
    end
  end
end

-- Finds Papermon's tables once, at the first battle it could draw.
function Papermon.attach()
  local st = Papermon.state
  if st.tried then return st.attached end
  st.tried = true
  local modules, why = Papermon.modules(require("src.ui.gen2.BattleState").drawScene)
  if not modules then
    fail(why)
    return false
  end
  Papermon.installCards(modules.cards)
  Papermon.installSwap(modules.scene)
  local ok, err = pcall(Papermon.installScenes, modules)
  if not ok and st.Log then st.Log.say("papermon: its scenes as they are (%s)", tostring(err)) end
  ok, err = pcall(PapermonFx.install, modules.scene)
  if not ok and st.Log then st.Log.say("papermon: its move colours as they are (%s)", tostring(err)) end
  st.attached = true
  if st.Log then st.Log.say("papermon: the cart's battle HUD in its scenes") end
  return true
end

-- Whether Papermon's Battle Scenes is on (the BATTLE HUD row asks).
function Papermon.present()
  local find = Papermon.state.find
  if type(find) ~= "function" then return false end
  local ok, handle = pcall(find, Papermon.MOD_ID)
  return ok and handle ~= nil
end

-- Whether `state`'s moves were last drawn two by two, so that each arrow goes
-- its own way.  The engine walks them as a list unless a mod says so, and
-- Papermon does not.
function Papermon.gridMoves(state)
  return state ~= nil and Papermon.state.grid == state
end

-- Whether an open INFO panel would show nowhere: its scenes draw, on its own
-- cards, without the cart's tools.
function Papermon.noInfo()
  return Papermon.state.attached and not Papermon.on() and PapermonClassic.state.tools == nil
end

function Papermon.apply(mod, Options, cache, Log)
  InfoPanel.state.veto = Papermon.noInfo
  local st = Papermon.state
  st.find, st.cache, st.Log = mod.find, cache, Log
  BattleCards.state.options = BattleCards.state.options or Options
  -- The scene asks this before it prepares a frame: the last moment to
  -- reach its tables, whatever the load order.
  mod.hooks:wrap("battle.status_hud_visible", function(nextHud, state)
    if not st.tried and Papermon.present() then Papermon.attach() end
    st.battle = state
    -- A new frame: its cards say again whether they draw the moves.
    st.grid = nil
    return nextHud(state)
  end, HookOrder.of("battle.status_hud_visible", "Papermon"))
  mod.hooks:wrap("battle.move_grid_navigation", function(nextGrid, state)
    return Papermon.gridMoves(state) or nextGrid(state)
  end, HookOrder.of("battle.move_grid_navigation", "Papermon"))
end

return Papermon
