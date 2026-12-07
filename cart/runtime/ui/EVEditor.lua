-- Mr. Efficient's EV editor.  There is no ROM screen to match: Polished
-- has no EV editor.  Drawn in the extras' look (docs/dev/extras-plan.md,
-- PR 1): the bar with the EV training tile and the Pokémon at the right, the
-- six-stat panel (ui/EVPanel.lua) with the stat the EVs give in the last
-- column (green with its gain while it differs from the mon's own), and the
-- help in the footer.
--
-- Up and down move the cursor (wrapping, in the panel's order: HP, Attack,
-- Defense, Sp.Atk, Sp.Def, Speed); left and right take or add 4, repeating
-- while held; SELECT sets the stat to 0.  A hands the edited EVs back (nil
-- when nothing changed); B hands back nil.  Nothing is written to the mon
-- here: the talk asks for the money first (GoldenrodPeople).
local MODULE = ...
local Party = require((MODULE:gsub("EVEditor$", "Party")))
local ExtrasBar = require((MODULE:gsub("EVEditor$", "ExtrasBar")))
local EVPanel = require((MODULE:gsub("EVEditor$", "EVPanel")))
local ROOT = MODULE:gsub("ui%.EVEditor$", "")

local EVEditor = {}
EVEditor.__index = EVEditor
EVEditor.isOpaque = true

EVEditor.REPEAT_DELAY, EVEditor.REPEAT_RATE = 16, 3
EVEditor.HELP = { "Left/Right: 4 EVs   SELECT: to 0", "A: done   B: quit" }
EVEditor.HEADS = { ev = "EV", right = "Stat" }

local function People() return require(ROOT .. "GoldenrodPeople") end
local function Stats() return require(ROOT .. "battle.Stats") end

-- view: { name, level, evs (six keys), stats (preview), base (the stats
-- the mon has now), cursor (1-6, EVPanel.ORDER), mode ("modern" |
-- "classic") }.  The draw list (ui/MonCard.lua's format).
function EVEditor.layout(view)
  local out = {}
  ExtrasBar.paper(out)
  local evs, stats, base = view.evs or {}, view.stats or {}, view.base or view.stats or {}
  local right, gains = {}, {}
  for _, key in ipairs(EVPanel.ORDER) do
    local g = EVPanel.gain(stats[key], base[key])
    right[key] = { text = tostring(stats[key] or 0), colour = g and g.colour or nil }
    gains[key] = g
  end
  EVPanel.layout(out, {
    evs = evs, cursor = view.cursor, total = Stats().evTotal(evs),
    limit = view.mode == "modern" and Stats().EV_LIMIT or nil,
    heads = EVEditor.HEADS, right = right, gains = gains, arrows = true,
  })
  ExtrasBar.title(out, "X_EV")
  ExtrasBar.mon(out, { name = view.name, level = view.level })
  ExtrasBar.footer(out, EVEditor.HELP)
  return out
end

function EVEditor:wantsFillScale() return true end
function EVEditor:drawsWidescreen() return true end

-- opts: mon, mode (default: the save's EV option), onDone(evs | nil)
function EVEditor.new(ctx, game, opts)
  opts = opts or {}
  local self = setmetatable({}, EVEditor)
  self.ctx = ctx
  self.game = game
  self.mon = opts.mon
  self.mode = opts.mode or People().evMode()
  self.onDone = opts.onDone
  self.start = People().evsOf(self.mon or {})
  self.evs = People().evsOf(self.mon or {})
  self.cursor = 1
  self.clock = 0
  self.held, self.heldFor = nil, 0
  self.base = People().preview(self.mon or {}, self.start, game and game.data)
  return self
end

function EVEditor:view()
  local mon = self.mon or {}
  local data = self.game and self.game.data
  return {
    name = mon.nickname or mon.name or mon.species or "?", level = mon.level,
    evs = self.evs, stats = People().preview(mon, self.evs, data), base = self.base,
    cursor = self.cursor, mode = self.mode,
  }
end

function EVEditor:playSfx(name)
  local world = self.game and self.game.world
  if world and world.playSfxNamed then world:playSfxNamed(name) end
end

function EVEditor:finish(evs)
  if self.done then return end
  self.done = true
  if self.onDone then self.onDone(evs) end
end

-- One key: the edit it makes.  Returns true when something moved.
function EVEditor:press(key)
  local order = EVPanel.ORDER
  if key == "up" then
    self.cursor = (self.cursor - 2) % #order + 1
    return true
  elseif key == "down" then
    self.cursor = self.cursor % #order + 1
    return true
  end
  local stat = order[self.cursor]
  local before = self.evs[stat]
  if key == "left" then
    People().step(self.evs, stat, -People().EV_STEP, self.mode)
  elseif key == "right" then
    People().step(self.evs, stat, People().EV_STEP, self.mode)
  elseif key == "select" then
    self.evs[stat] = 0
  end
  return self.evs[stat] ~= before
end

function EVEditor:update(_dt)
  self.clock = self.clock + 1
  if self.done then return end
  local input = self.game and self.game.input
  if not input then return end
  if input:wasPressed("a") then
    self:playSfx("Sfx_ReadText2")
    if People().sameEVs(self.evs, self.start) then return self:finish(nil) end
    return self:finish(self.evs)
  elseif input:wasPressed("b") then
    self:playSfx("Sfx_ReadText2")
    return self:finish(nil)
  end
  for _, key in ipairs({ "up", "down", "left", "right", "select" }) do
    if input:wasPressed(key) then
      self.held, self.heldFor = key, 0
      self:press(key)
      return
    end
  end
  -- Left and right repeat while held.
  local held = self.held
  if (held == "left" or held == "right") and input.isDown and input:isDown(held) then
    self.heldFor = self.heldFor + 1
    if self.heldFor >= EVEditor.REPEAT_DELAY
        and (self.heldFor - EVEditor.REPEAT_DELAY) % EVEditor.REPEAT_RATE == 0 then
      self:press(held)
    end
  else
    self.held, self.heldFor = nil, 0
  end
end

function EVEditor:drawPanel()
  local mon = self.mon
  local data = self.game and self.game.data
  ExtrasBar.draw(EVEditor.layout(self:view()), {
    mini = function(d) Party.drawMini(self.ctx, mon, data and data.gen2Palettes, data, d.x, d.y) end,
  })
end

function EVEditor:draw()
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withClip(function() self:drawPanel() end)
end

function EVEditor:drawWidescreen(winW, winH)
  local Chrome = require("src.ui.gen2.Chrome")
  Chrome.withPanel(winW, winH, 1, 1, 1, function() self:drawPanel() end)
end

function EVEditor.apply(mod, cache, Log)
  local ctx = Party.context(cache)
  mod.content.screens:register("GleamingEVEditor", {
    new = function(game, opts)
      return EVEditor.new(ctx, game, opts)
    end,
  })
  if Log then Log.say("ev editor: Mr. Efficient's screen") end
end

return EVEditor
