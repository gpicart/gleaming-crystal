-- START on the battle menu: what the HUD leaves out.
--
-- Not Polished's.  For each Pokemon in the battle its ability (the foe's once
-- it has shown), every changed stat, the effects on it and on its side, with
-- the turns left where the game tells them, and the turns the weather and
-- Trick Room have left.  START, A or B close it.  Counts the game keeps to
-- itself (confusion, Encore, Disable, a trap) are not given away.
--
-- This file reads the battle and opens and closes the panel; ui/InfoCards.lua
-- draws it in 2D and on the cart's cards, compat/PapermonInfo.lua on
-- Papermon's.
--
-- Mechanisms: BattleState.update wrapped (START, and the menu takes no key
-- while the panel is open); Abilities.banner tells which abilities showed.
-- The flag is on the battle screen, never in the save.
local ROOT = ((...) or "cart.runtime.battle.InfoPanel"):match("^(.-runtime%.)") or "cart.runtime."
local Patch = require(ROOT .. "Patch")
local Abilities = require(ROOT .. "battle.Abilities")
local InfoPanel = {}

InfoPanel.SIDES = { "enemy", "player" }
InfoPanel.STATS = {
  { "attack", "Atk" }, { "defense", "Def" }, { "specialAttack", "SpA" }, { "specialDefense", "SpD" },
  { "speed", "Spe" }, { "accuracy", "Acc" }, { "evasion", "Eva" },
}

local PURPLE, LEAF, DARK, BLUE = { 120, 96, 200 }, { 72, 150, 64 }, { 72, 64, 96 }, { 56, 116, 208 }
local ORANGE, PINK, BROWN, SLATE = { 208, 112, 32 }, { 216, 88, 136 }, { 150, 104, 64 }, { 100, 108, 132 }
local TEAL, VIOLET = { 40, 136, 136 }, { 144, 72, 152 }
-- What a Pokemon's volatile table says of it; `turns`: a count everybody sees.
InfoPanel.VOLATILES = {
  { key = "confuseCount", text = "Confused", colour = PURPLE },
  { key = "attract", text = "In love", colour = PINK },
  { key = "leechSeed", text = "Leech Seed", colour = LEAF },
  { key = "cursed", text = "Curse", colour = DARK },
  { key = "nightmare", text = "Nightmare", colour = DARK },
  { key = "perish", text = "Perish", colour = DARK, turns = true },
  { key = "wrapCount", text = "Trapped", colour = BROWN },
  { key = "encoreTurns", text = "Encore", colour = ORANGE },
  { key = "disabledTurns", text = "Disable", colour = ORANGE },
  { key = "identified", text = "Foresight", colour = SLATE },
  { key = "substitute", text = "Substitute", colour = SLATE },
  { key = "focusEnergy", text = "Focus Energy", colour = ORANGE },
  { key = "flashFire", text = "Flash Fire", colour = ORANGE },
  { key = "mist", text = "Mist", colour = BLUE },
}
InfoPanel.SCREENS = {
  { key = "reflect", text = "Reflect", colour = BLUE },
  { key = "lightScreen", text = "Light Screen", colour = BLUE },
  { key = "safeguard", text = "Safeguard", colour = TEAL },
}
InfoPanel.NO_ESCAPE = { text = "Can't escape", colour = BROWN }
-- Layers on a side (Moves.hazards).
InfoPanel.HAZARDS = {
  { key = "spikes", text = "Spikes", colour = BROWN },
  { key = "toxic", text = "Toxic Spikes", colour = VIOLET },
}
InfoPanel.WEATHER = { rain = "Rain", sun = "Sun", sandstorm = "Sandstorm", hail = "Hail" }
-- A map's own weather starts at 255 turns: it does not end.
InfoPanel.ENDLESS = 100

-- ------------------------------------------------------------ the model

local function lasting(value)
  if type(value) == "number" then return value > 0 end
  return value ~= nil and value ~= false
end

local function whole(value) return math.max(0, math.floor(tonumber(value) or 0)) end

-- The changed stats of `stages`: { { label, stage } }.
function InfoPanel.stats(stages)
  local out = {}
  for _, stat in ipairs(InfoPanel.STATS) do
    local stage = tonumber((stages or {})[stat[1]]) or 0
    if stage ~= 0 then out[#out + 1] = { label = stat[2], stage = stage } end
  end
  return out
end

local function addVolatiles(out, battle, side)
  local mon, other = battle[side], battle[side == "enemy" and "player" or "enemy"]
  local state = mon and mon.volatile or {}
  for _, e in ipairs(InfoPanel.VOLATILES) do
    if lasting(state[e.key]) then
      out[#out + 1] = { text = e.text, colour = e.colour, turns = e.turns and whole(state[e.key]) or nil }
    end
  end
  if other and other.volatile and other.volatile.trapsTarget then out[#out + 1] = InfoPanel.NO_ESCAPE end
end

local function addSide(out, battle, side)
  local screens = (battle.screens or {})[side] or {}
  for _, e in ipairs(InfoPanel.SCREENS) do
    local turns = whole(screens[e.key])
    if turns > 0 then out[#out + 1] = { text = e.text, colour = e.colour, turns = turns } end
  end
  local laid = (battle.cartHazards or {})[side] or { spikes = (battle.spikes or {})[side] and 1 or 0 }
  for _, e in ipairs(InfoPanel.HAZARDS) do
    local layers = whole(laid[e.key])
    if layers > 0 then out[#out + 1] = { text = e.text, colour = e.colour, layers = layers } end
  end
end

-- The effects on `side`: { { text, colour, turns or layers } }.
function InfoPanel.effects(battle, side)
  local out = {}
  addVolatiles(out, battle, side)
  addSide(out, battle, side)
  return out
end

-- What a pill of `effect` says: its turns, or its layers from the second on.
function InfoPanel.count(effect)
  if effect.turns then return tostring(effect.turns) end
  if (effect.layers or 0) > 1 then return "x" .. effect.layers end
  return nil
end

-- `side`'s ability by name and true; nil and false for a foe's that has not
-- shown; nil and true for a Pokemon without one.
function InfoPanel.ability(battle, side)
  local mon = battle[side]
  local id = mon and Abilities.raw(battle, mon)
  if not id or id == "NO_ABILITY" then return nil, true end
  if side == "enemy" and not Abilities.seen(mon, id) then return nil, false end
  return Abilities.name(id), true
end

-- The weather and Trick Room: { { id, name, turns } }, no turns when the
-- weather does not end.
function InfoPanel.field(battle)
  local out = {}
  local name = InfoPanel.WEATHER[battle.weather or ""]
  if name then
    local turns = whole(battle.weatherTurns)
    out[1] = { id = "weather", name = name, turns = turns < InfoPanel.ENDLESS and turns or nil }
  end
  if whole(battle.trickRoom) > 0 then
    out[#out + 1] = { id = "trickRoom", name = "Trick Room", turns = whole(battle.trickRoom) }
  end
  return out
end

function InfoPanel.turnsText(turns)
  if not turns then return "No end" end
  return ("%d more turn%s"):format(turns, turns == 1 and "" or "s")
end

-- The two lines of the message box in 2D.
function InfoPanel.lines(field)
  if #field == 0 then return { "No weather." } end
  if #field == 1 then
    local f = field[1]
    return { f.name .. ":", f.turns and InfoPanel.turnsText(f.turns) .. "." or "It does not end." }
  end
  local out = {}
  for i, f in ipairs(field) do out[i] = f.turns and ("%s: %d left"):format(f.name, f.turns) or f.name end
  return out
end

-- Everything the panel shows on the battle screen `state`.
function InfoPanel.model(state)
  local battle = state.battle
  local model = { field = InfoPanel.field(battle) }
  for _, side in ipairs(InfoPanel.SIDES) do
    local mon = battle[side] or {}
    local ability, known = InfoPanel.ability(battle, side)
    model[side] = {
      name = state.name and state:name(mon) or mon.nickname or mon.species or "?",
      gender = mon.gender, shiny = mon.shiny, ability = ability, known = known,
      stats = InfoPanel.stats((battle.stages or {})[side]), effects = InfoPanel.effects(battle, side),
    }
  end
  return model
end

-- `items` in rows of at most `room`: { { item, x, w } } a row, `gap` between
-- two; `width(item)` measures.
function InfoPanel.flow(items, width, room, gap)
  local rows, x = {}, 0
  for _, item in ipairs(items) do
    local w = width(item)
    if #rows == 0 or x + w > room then
      rows[#rows + 1] = {}
      x = 0
    end
    local row = rows[#rows]
    row[#row + 1] = { item = item, x = x, w = w }
    x = x + w + gap
  end
  return rows
end

-- ------------------------------------------------------------ open and close

InfoPanel.state = { veto = nil, opened = 0 }

function InfoPanel.isOpen(state)
  return state ~= nil and rawget(state, "cartInfoOpen") == true
end

-- Whether START opens the panel on `state` now: the battle menu at rest with
-- both Pokemon out, not in the tutorial nor the Bug Contest.  `state.veto`
-- says no where nothing would draw it.
function InfoPanel.ready(state)
  if type(state) ~= "table" or state.phase ~= "menu" or state.tutorial or state.contest then return false end
  local battle = state.battle
  if not (battle and battle.player and battle.enemy) or battle.over then return false end
  if state.message ~= nil and state.message ~= "" then return false end
  if (state.slideFrame or 0) < (state.cartSlideFrames or 0) then return false end
  if state.bottomUIVisible and not state:bottomUIVisible() then return false end
  return not (InfoPanel.state.veto and InfoPanel.state.veto(state))
end

-- Whether the menu shows START's hint.
function InfoPanel.hint(state)
  return not InfoPanel.isOpen(state) and InfoPanel.ready(state)
end

local function toggle(state, open)
  state.cartInfoOpen = open or nil
  if open then InfoPanel.state.opened = InfoPanel.state.opened + 1 end
  if state.playSfx then state:playSfx("Sfx_ReadText2") end
end

-- `update(self, ...)` with no key pressed: the pictures and the music go on.
local function idle(update, self, ...)
  local game = self.game
  local input = game.input
  local function no() return false end
  game.input = setmetatable({ wasPressed = no, isDown = no }, { __index = input })
  local ok, err = pcall(update, self, ...)
  game.input = input
  if not ok then error(err, 0) end
end

function InfoPanel.update(update, self, ...)
  local input = self.game and self.game.input
  if not InfoPanel.isOpen(self) then
    if input and self.phase == "menu" and input:wasPressed("start") and InfoPanel.ready(self) then
      return toggle(self, true)
    end
    return update(self, ...)
  end
  if not (input and InfoPanel.ready(self)) then
    self.cartInfoOpen = nil
    return update(self, ...)
  end
  if input:wasPressed("start") or input:wasPressed("a") or input:wasPressed("b") then return toggle(self, false) end
  return idle(update, self, ...)
end

function InfoPanel.patch(BattleState)
  if BattleState.cartInfoPanel then return end
  BattleState.cartInfoPanel = true
  local update = Patch.original(BattleState, "update")
  Patch.wrap(BattleState, "update", function(self, ...) return InfoPanel.update(update, self, ...) end)
end

function InfoPanel.apply(Log)
  local ok, BattleState = Patch.require("src.ui.gen2.BattleState")
  if not ok then return false end
  InfoPanel.patch(BattleState)
  if Log then Log.say("info panel: START on the battle menu") end
  return true
end

return InfoPanel
