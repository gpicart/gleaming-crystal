-- The egg hatching (docs/dev/moment-screens-plan.md, PR 2).
--
-- The engine's EggHatchAnim keeps the wobble, the cracks, the shell pieces,
-- the music, the cry and its timings.  The cart:
--
--   * draws it on a stage under an "Egg" bar (green), the egg and the
--     newborn moved with the same offset so their places to each other stay
--     the engine's;
--   * closes it on the newborn's card before "came out of its egg" and the
--     nickname question, which stay the world's (decision 10): picture,
--     name, gender and shiny star, where it hatched, types, ball, level,
--     ability, nature with its raised and lowered stat, its moves, and how
--     many of them are egg moves (decision 11; left out when none).  A or B
--     closes it.
--
-- A patch of an engine module: docs/dev/cart-seams.md.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.HatchView"):gsub("ui%.HatchView$", "")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local SmallFont = require(ROOT .. "ui.SmallFont")
local MonCard = require(ROOT .. "ui.MonCard")
local MomentView = require(ROOT .. "ui.MomentView")

local HatchView = {}

HatchView.LABELS = {
  hatchedOn = "Hatched on %s", hatched = "Hatched from an Egg", lv = "Lv", nature = "nature",
  moves = "Moves", eggMoves = "Egg moves: %d",
}
local TEXT = HatchView.LABELS
HatchView.SHIFT_X, HatchView.SHIFT_Y = -4, 6
HatchView.NATURE_SHORT = { attack = "Atk", defense = "Def", specialAttack = "Sp.Atk",
  specialDefense = "Sp.Def", speed = "Spe" }
HatchView.BALL = { "..###..", ".#rrr#.", "#rrrrr#", "###.###", "#..#..#", ".#...#.", "..###.." }

-- How many of `moves` (ids) are in `eggMoves` (ids).
function HatchView.eggMoveCount(moves, eggMoves)
  local set, n = {}, 0
  for _, id in ipairs(eggMoves or {}) do set[id] = true end
  for _, id in ipairs(moves or {}) do if set[id] then n = n + 1 end end
  return n
end

local function mixed(s)
  s = tostring(s or "")
  if s:upper() ~= s then return s end
  return (s:lower():gsub("^%l", string.upper))
end
HatchView.mixed = mixed

-- The card.  view: name, gender, shiny, place, types, typeColours, level,
-- ballColours, ability, natureName, natureUp, natureDown, moves (names),
-- eggMoves (a count).
function HatchView.card(view)
  local out = {}
  local C, R = MomentView.COL, MomentView.RESULT
  MomentView.result(out, "egg")
  local x = R.textX
  local BattleCards = require(ROOT .. "ui.BattleCards")
  out[#out + 1] = { text = view.name or "", x = x, y = 24, paper = C.paper, ink = C.ink }
  local nx = x + BattleCards.measure(view.name or "")
  local mark, markColour = MonCard.gender(view.gender)
  if mark then
    out[#out + 1] = { small = mark, x = nx + 1, y = 25, colour = markColour }
    nx = nx + 1 + SmallFont.width(mark)
  end
  if view.shiny then out[#out + 1] = { star = true, x = nx + 2, y = 24 } end
  local where = view.place and TEXT.hatchedOn:format(view.place) or TEXT.hatched
  out[#out + 1] = { small = MonCard.fit(where, 156 - x), x = x, y = 35, colour = C.grey }
  MonCard.typePills(out, view.types or {}, view.typeColours or {}, x, 45, 156)
  out[#out + 1] = { small = TEXT.lv .. tostring(view.level or 1), x = x, y = 61, colour = C.ink }
  local ball = view.ballColours or {}
  out[#out + 1] = { glyph = HatchView.BALL, x = 149, y = 61, colour = C.ink,
    inks = { r = ball[2] or ball[1] or MonCard.COL.red } }
  if view.ability then
    out[#out + 1] = { small = MonCard.fit(view.ability, 156 - x), x = x, y = 70, colour = C.grey }
  end
  local nature = view.natureName and (mixed(view.natureName) .. " " .. TEXT.nature) or ""
  out[#out + 1] = { small = nature, x = 6, y = 93, colour = C.ink }
  local nxt = 6 + SmallFont.width(nature) + 6
  if view.natureUp then
    local s = "+" .. (HatchView.NATURE_SHORT[view.natureUp] or view.natureUp)
    out[#out + 1] = { small = s, x = nxt, y = 93, colour = MonCard.COL.red }
    nxt = nxt + SmallFont.width(s) + 4
  end
  if view.natureDown then
    out[#out + 1] = { small = "-" .. (HatchView.NATURE_SHORT[view.natureDown] or view.natureDown), x = nxt, y = 93,
      colour = MonCard.COL.male }
  end
  out[#out + 1] = { small = TEXT.moves, x = 6, y = 104, colour = C.grey }
  for i, name in ipairs(view.moves or {}) do
    if i > 4 then break end
    out[#out + 1] = { small = MonCard.fit(name, 58), x = 38 + ((i - 1) % 2) * 62,
      y = 104 + math.floor((i - 1) / 2) * 9, colour = C.ink }
  end
  if (view.eggMoves or 0) > 0 then
    out[#out + 1] = { small = TEXT.eggMoves:format(view.eggMoves), x = 6, y = R.footY, colour = C.grey }
  end
  return out
end

-- The moves' names and ids.
function HatchView.moveNames(ctx, data, entries)
  local names, ids = {}, {}
  for _, entry in ipairs(entries or {}) do
    if type(entry) == "table" and entry.id then
      ids[#ids + 1] = entry.id
      local m = (ctx.moves or {})[entry.id] or (data.moves or {})[entry.id] or {}
      names[#names + 1] = mixed(m.name or entry.id)
    end
  end
  return names, ids
end

-- The card's view from the hatchling's record.  ctx: Summary's context with
-- Stats, Identity and CaughtData; eggMoves(data, mon) answers the species'
-- egg move list.
function HatchView.view(ctx, mon, data, eggMoves)
  local Summary = require(ROOT .. "ui.Summary")
  local Mon = require("src.battle.gen2.Mon")
  data = data or {}
  local def = data.pokemon and data.pokemon[mon.species] or {}
  local view = {
    name = Mon.displayName(mon), gender = mon.gender, shiny = mon.shiny and true or false,
    level = mon.level or 1, typeColours = (ctx.battleUi or {}).types or {},
  }
  local caught = ctx.CaughtData and ctx.CaughtData.of(mon) or nil
  local traits = {}
  Summary.traitsView(traits, ctx, ctx.ui or {}, mon, def, caught)
  view.place = traits.metPlace
  view.types = traits.types
  view.ability = traits.abilityName and mixed(traits.abilityName) or nil
  view.natureName, view.natureUp, view.natureDown = traits.natureName, traits.natureUp, traits.natureDown
  local ballId = (caught and caught.ball) or mon.caughtBall or "POKE_BALL"
  view.ballColours = ((ctx.ui or {}).itemColors or {})[ballId]
  local ids
  view.moves, ids = HatchView.moveNames(ctx, data, Mon.partyMoves(mon))
  view.eggMoves = HatchView.eggMoveCount(ids, eggMoves and eggMoves(data, mon) or {})
  return view
end

function HatchView.apply(_mod, cache, Log)
  local okE, EggHatchAnim = Patch.require("src.ui.gen2.EggHatchAnim")
  if not (okE and type(EggHatchAnim) == "table") then
    if Log then Log.say("hatch screen: no EggHatchAnim in the engine") end
    return false
  end
  local Chrome = require("src.ui.gen2.Chrome")
  local Summary = require(ROOT .. "ui.Summary")
  local ctx

  local function context()
    if ctx then return ctx end
    ctx = Summary.context(cache, nil)
    for key, name in pairs({ Stats = "battle.Stats", Identity = "battle.Identity", CaughtData = "CaughtData" }) do
      local ok, m = pcall(require, ROOT .. name)
      if ok then ctx[key] = m end
    end
    return ctx
  end
  local function eggMoves(data, mon)
    local ok, EggTutor = pcall(require, ROOT .. "EggTutor")
    if ok and EggTutor.eggMoves then return EggTutor.eggMoves(data, mon) end
    return {}
  end

  local finish = Patch.original(EggHatchAnim, "finish")
  Patch.wrap(EggHatchAnim, "finish", function(self, ...)
    if not self.cartCarded and type(self.mon) == "table" then
      self.cartCarded = true
      local ok, view = pcall(HatchView.view, context(), self.mon, self.data, eggMoves)
      if ok then
        self.cartCardView = view
        self.done = true
        return
      end
      if Log then Log.say("hatch card: %s", tostring(view)) end
    end
    return finish(self, ...)
  end)

  local update = Patch.original(EggHatchAnim, "update")
  Patch.wrap(EggHatchAnim, "update", function(self, dt, ...)
    if self.cartCardView and not self.cartCardClosed then
      local input = self.game and self.game.input
      if input and (input:wasPressed("a") or input:wasPressed("b")) then
        self.cartCardClosed = true
        finish(self)
      end
      return
    end
    return update(self, dt, ...)
  end)

  Patch.replace(EggHatchAnim, "drawPanel", function(self)
    local G = love.graphics
    Chrome.clear()
    if self.cartCardView then
      MomentView.draw(HatchView.card(self.cartCardView), {
        pic = function(d)
          local image, trueColor = self:pic()
          local colours = self:picColors()
          local okF, Forms = pcall(require, ROOT .. "Forms")
          if okF and Forms.colors then colours = Forms.colors(self.data, self.mon, colours) or colours end
          MomentView.drawPic(image, nil, nil, colours, trueColor, d.x, d.y)
        end,
      })
      G.setColor(1, 1, 1, 1)
      return
    end
    local out = {}
    MomentView.bar(out, "egg")
    MomentView.stage(out, "egg")
    MomentView.draw(out)
    G.push()
    G.translate(HatchView.SHIFT_X - (self.shakeX or 0), HatchView.SHIFT_Y)
    self:drawPic()
    self:drawSprites()
    G.pop()
    G.setColor(1, 1, 1, 1)
  end)

  if Log then Log.say("hatch screen: the stage, the newborn's card") end
  return true
end

return HatchView
