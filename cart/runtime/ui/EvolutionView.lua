-- The evolution screen (docs/dev/moment-screens-plan.md, PR 2).
--
-- The engine's EvolutionAnim keeps its phases, its timings, the flashing
-- swaps, the balls of light, the new Pokémon's own animation, the sounds,
-- the move learning and the record it writes.  The cart:
--
--   * draws it on a stage: the "Evolution" bar ("B Stop" at its right while
--     B can still stop it, never on a forced evolution), the purple tint,
--     the spotlight and the shadow; the picture moved from the engine's
--     (56,16) to (52,30); the text box as the engine prints it;
--   * closes it on a result card, after the texts and after any move it
--     learns (decision 9): the new picture and name, the old mini beside
--     "evolved!", the types, the level and ability, the six stats with what
--     each gained, and the moves learned.  A or B closes it.  A stopped
--     evolution ends as before, with no card;
--   * after the card, opens the new Pokédex entry when the evolution
--     registered a species (or a variant form) the player had not caught,
--     the way a catch does (NewPokedexEntry).  Only with the Pokédex in hand.
--
-- The stats are read before and after the engine's own `commit`; nothing is
-- changed.  A patch of an engine module: docs/dev/cart-seams.md.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.EvolutionView"):gsub("ui%.EvolutionView$", "")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local EvolutionView = {}

EvolutionView.LABELS = { evolved = "evolved!", lv = "Lv", learned = "Learned %s", stop = "B Stop" }
local TEXT = EvolutionView.LABELS
EvolutionView.STATS = {
  { key = "hp", name = "HP" }, { key = "attack", name = "Attack" }, { key = "defense", name = "Defense" },
  { key = "specialAttack", name = "Sp.Atk" }, { key = "specialDefense", name = "Sp.Def" },
  { key = "speed", name = "Speed" },
}
-- The engine's picture box (PIC_TILE_X, PIC_TILE_Y) and the stage's.
EvolutionView.SHIFT_X, EvolutionView.SHIFT_Y = -4, 14
EvolutionView.LEARNED_W = 112

-- The phases B can still stop (EvolutionAnim.cancelPressed is read in the
-- flash; the two before it lead there).
EvolutionView.STOPPABLE = { evolving = true, cry = true, flash = true }

function EvolutionView.stopHint(phase, force)
  return (not force) and EvolutionView.STOPPABLE[phase] == true
end

-- The six rows: { name, value, gain } from the stats before and after.
function EvolutionView.statRows(before, after)
  local out = {}
  before, after = before or {}, after or {}
  for _, s in ipairs(EvolutionView.STATS) do
    local v = tonumber(after[s.key]) or 0
    out[#out + 1] = { name = s.name, value = v, gain = v - (tonumber(before[s.key]) or v) }
  end
  return out
end

-- "+20", "-3", "+0".
function EvolutionView.gainText(gain)
  return (gain < 0 and "-" or "+") .. tostring(math.abs(gain))
end

-- The moves learned on one line, cut to `max` pixels.
function EvolutionView.learnedLine(names, max)
  if not names or #names == 0 then return nil end
  return MonCard.fit(TEXT.learned:format(table.concat(names, ", ")), max or EvolutionView.LEARNED_W)
end

-- The card.  view: name, types, typeColours, level, ability, stats (rows),
-- learned (names).
function EvolutionView.card(view)
  local out = {}
  local C, R = MomentView.COL, MomentView.RESULT
  MomentView.result(out, "evolve")
  local x = R.textX
  out[#out + 1] = { text = view.name or "", x = x, y = 24, paper = C.paper, ink = C.ink }
  out[#out + 1] = { call = "mini", x = x, y = 35 }
  out[#out + 1] = { small = TEXT.evolved, x = x + 18, y = 40, colour = C.grey }
  MonCard.typePills(out, view.types or {}, view.typeColours or {}, x, 54, 156)
  local lv = TEXT.lv .. tostring(view.level or 1)
  out[#out + 1] = { small = lv, x = x, y = 70, colour = C.ink }
  if view.ability then
    local ax = x + SmallFont.width(lv) + 8
    out[#out + 1] = { small = MonCard.fit(view.ability, 156 - ax), x = ax, y = 70, colour = C.grey }
  end
  for i, row in ipairs(view.stats or {}) do
    local sx, sy = 6 + ((i - 1) % 2) * 78, 93 + math.floor((i - 1) / 2) * 9
    out[#out + 1] = { small = row.name, x = sx, y = sy, colour = C.grey }
    local v = tostring(row.value)
    out[#out + 1] = { small = v, x = sx + 50 - SmallFont.width(v), y = sy, colour = C.ink }
    out[#out + 1] = { small = EvolutionView.gainText(row.gain), x = sx + 54, y = sy,
      colour = row.gain < 0 and MonCard.COL.red or MonCard.COL.green }
  end
  local line = EvolutionView.learnedLine(view.learned)
  if line then out[#out + 1] = { small = line, x = 6, y = R.footY, colour = C.ink } end
  return out
end

-- Whether the evolution registered a new Pokédex entry: the Pokédex in
-- hand, and the new species not caught before the commit, or caught only in
-- other forms (DexForms.newForm, as a catch asks).  `knew` is the species'
-- caught flag read before the engine's commit set it.
function EvolutionView.newDexEntry(save, evolved, knew)
  if type(save) ~= "table" or save.pokedexReceived ~= true then return false end
  if type(evolved) ~= "table" or not evolved.species then return false end
  if not knew then return true end
  local ok, DexForms = pcall(require, ROOT .. "DexForms")
  return ok and DexForms.newForm(save, evolved) or false
end

-- The species' name in mixed case.
local function mixed(s)
  s = tostring(s or "")
  if s:upper() ~= s then return s end
  return (s:lower():gsub("^%l", string.upper))
end

-- The ability's name for a mon, or nil.
function EvolutionView.abilityName(ctx, mon)
  local ability = ctx.Identity and ctx.Identity.abilityOf(mon)
  if not ability then return nil end
  local names = ctx.names and ctx.names.abilities or {}
  local index = ctx.abilityIndex and ctx.abilityIndex[ability] or 0
  return mixed(names[index] or ability)
end

-- The card's view from the screen after its commit.
function EvolutionView.view(ctx, anim)
  local mon = anim.evolved or {}
  local data = anim.data or {}
  local def = data.pokemon and data.pokemon[mon.species] or {}
  local view = { name = mixed(anim.newName or def.name or mon.species), level = mon.level or 1 }
  view.types = {}
  for _, t in ipairs(mon.types or def.types or {}) do
    if t ~= view.types[1] then view.types[#view.types + 1] = t end
  end
  view.typeColours = (ctx.battleUi or {}).types or {}
  view.ability = EvolutionView.abilityName(ctx, mon)
  local after = {}
  for k, v in pairs(mon.stats or {}) do after[k] = v end
  after.hp = mon.maxHp or after.hp
  view.stats = EvolutionView.statRows(anim.cartBefore, after)
  view.learned = {}
  for _, id in ipairs(anim.learned or {}) do
    local m = (ctx.moves or {})[id] or (data.moves or {})[id] or {}
    view.learned[#view.learned + 1] = mixed(m.name or id)
  end
  return view
end

function EvolutionView.apply(_mod, cache, Log)
  local okE, EvolutionAnim = Patch.require("src.ui.gen2.EvolutionAnim")
  if not (okE and type(EvolutionAnim) == "table") then
    if Log then Log.say("evolution screen: no EvolutionAnim in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local Summary = require(ROOT .. "ui.Summary")
  local Party = require(ROOT .. "ui.Party")
  local runtime = ROOT
  local ctx, party

  local function context()
    if ctx then return ctx end
    ctx = Summary.context(cache, nil)
    local okI, Identity = pcall(require, runtime .. "battle.Identity")
    ctx.Identity = okI and Identity or nil
    return ctx
  end

  local commit = Patch.original(EvolutionAnim, "commit")
  Patch.wrap(EvolutionAnim, "commit", function(self, ...)
    local before = {}
    for k, v in pairs(self.mon and self.mon.stats or {}) do before[k] = v end
    before.hp = (self.mon and self.mon.maxHp) or before.hp
    self.cartBefore = before
    local save = self.save
    local dex = type(save) == "table" and type(save.pokedex) == "table" and save.pokedex or {}
    local knew = (dex.caught or {})[self.newSpecies] and true or false
    local results = { commit(self, ...) }
    if self.evolved then
      local okN, isNew = pcall(EvolutionView.newDexEntry, save, self.evolved, knew)
      self.cartNewDex = okN and isNew or false
      local okD, DexForms = pcall(require, runtime .. "DexForms")
      if okD then pcall(DexForms.markMon, save, self.evolved, "caught") end
    end
    return unpack(results, 1, table.maxn(results))
  end)

  -- The new entry over the evolution screen; its close lets the engine's
  -- done run (the callers' onDone pops the top of the stack: the dex is
  -- popped first).
  local function openDex(self)
    local okS, Screens = pcall(require, "src.ui.Screens")
    local stack = self.game and self.game.stack
    if not (okS and stack) then return false end
    local okF, DexForms = pcall(require, runtime .. "DexForms")
    local ok, err = pcall(Screens.push, self.game, "Gen2PokedexMenu", {
      entrySpecies = self.evolved.species,
      entryForm = okF and DexForms.formOf(self.evolved) or nil,
      newEntry = true,
      onClose = function()
        stack:pop()
        self:setPhase("done")
      end,
    })
    if not ok and Log then Log.say("evolution: no Pokédex entry: %s", tostring(err)) end
    return ok
  end

  local setPhase = Patch.original(EvolutionAnim, "setPhase")
  Patch.wrap(EvolutionAnim, "setPhase", function(self, phase, ...)
    if phase == "done" and self.evolved and not self.canceled and not self.cartCarded then
      self.cartCarded = true
      local ok, view = pcall(EvolutionView.view, context(), self)
      if ok then
        self.cartCardView = view
        self.phase, self.timer, self.lines = "card", 0, nil
        return
      end
      if Log then Log.say("evolution card: %s", tostring(view)) end
    end
    if phase == "done" and self.phase == "card" and self.cartNewDex and not self.cartDexShown then
      self.cartDexShown = true
      self.phase = "dex"
      if openDex(self) then return end
    end
    return setPhase(self, phase, ...)
  end)

  local update = Patch.original(EvolutionAnim, "update")
  Patch.wrap(EvolutionAnim, "update", function(self, dt, ...)
    if self.phase == "dex" then return end
    if self.phase == "card" then
      local input = self.game and self.game.input
      if input and (input:wasPressed("a") or input:wasPressed("b")) then self:setPhase("done") end
      return
    end
    return update(self, dt, ...)
  end)

  Patch.replace(EvolutionAnim, "drawPanel", function(self)
    local G = love.graphics
    Chrome.clear()
    local data = self.data or {}
    if self.phase == "card" and self.cartCardView then
      party = party or Party.context(cache)
      MomentView.draw(EvolutionView.card(self.cartCardView), {
        pic = function(d)
          local image, trueColor = self:pic(self.newSpecies)
          local colours = self:picColors(self.newSpecies)
          local okF, Forms = pcall(require, runtime .. "Forms")
          if okF and Forms.colors and self.evolved then
            colours = Forms.colors(data, self.evolved, colours) or colours
          end
          MomentView.drawPic(image, nil, nil, colours, trueColor, d.x, d.y)
        end,
        mini = function(d)
          if self.mon then Party.drawMini(party, self.mon, self.palettes, data, d.x, d.y) end
        end,
      })
      G.setColor(1, 1, 1, 1)
      return
    end
    local out = {}
    MomentView.bar(out, "evolve", nil, EvolutionView.stopHint(self.phase, self.force) and TEXT.stop or nil)
    MomentView.stage(out, "evolve")
    MomentView.draw(out)
    if self.phase ~= "evolving" and self.phase ~= "learn" then
      G.push()
      G.translate(EvolutionView.SHIFT_X, EvolutionView.SHIFT_Y)
      self:drawPic()
      self:drawBalls()
      G.pop()
    end
    if self.lines then
      Chrome.box(0, 12, 20, 6)
      for index, line in ipairs(self.lines) do Chrome.print(line, 1, 14 + (index - 1) * 2) end
    end
    G.setColor(1, 1, 1, 1)
  end)

  if Log then Log.say("evolution screen: the stage, the result card") end
  return true
end

return EvolutionView
