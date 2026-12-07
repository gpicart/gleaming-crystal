-- The practice dummy.
--
-- Not Polished's: the cart's.  A fourth upgrade at the estate agent
-- (HouseServices.lua: DUMMY, three badges, ¥5,000) puts a practice dummy in
-- the house's basement.  A on it: a list of the species the player has seen
-- (the Pokedex's order), then a battle against that species at the level of
-- the party's highest Pokemon:
--
--   * the target: DVs 15, no EVs, a neutral nature (Hardy), its first
--     ability, no item, never shiny;
--   * it never acts: its turn is a line of the cart's ("The dummy stands
--     still."), and its HP are refilled at the end of every turn.  A hit that
--     would knock it out leaves it on 1 HP; the line after each hit gives the
--     damage the hit did, uncapped, and its share of the target's HP
--     ("123 damage, 45%"); a multi-hit move gets a total at the turn's end.
--     Status moves, weather and stat stages work as in any battle;
--   * RUN always leaves; a ball is refused and kept ("It's only a dummy!");
--   * the battle can be lost (BATTLETYPE_CANLOSE: no white-out);
--   * nothing the game counts changes: the save is copied before the battle
--     and put back after it, in place, everything but the clock (playTime,
--     rtc, meta), so the party's HP, PP, status, items, happiness and EVs,
--     the bag, the money, the Pokedex, RECORDS, the missions and every
--     counter are as they were.
--
-- Mechanisms: the agent's upgrade and the person's place are
-- HouseServices'; the battle is `loadwildmon` + `startbattle` with
-- BATTLETYPE_CANLOSE, as the visitors' (loadtrainer) are; the target's
-- identity through battle/Identity.lua's wildBonus/afterWild (the alpha's
-- way); the battle's behaviour through wraps of the engine's Battle methods
-- (enemyTrySwitchOrItem, dealDamage, resolveFaints, tryRun, takeTurn) and
-- a link on `item.use`, each a no-op unless the battle is the dummy's
-- (cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseDummy"):gsub("HouseDummy$", "")

local HookOrder = require(ROOT .. "HookOrder")
local Dummy = {}

Dummy.OP = "cart_house_dummy"
Dummy.VAR_BATTLETYPE, Dummy.BATTLETYPE_CANLOSE = 0x03, 1
Dummy.DV = 15
Dummy.NATURE = "HARDY"
-- The save's keys a dummy battle may change and keeps: the clock.
Dummy.KEEP = { playTime = true, rtc = true, meta = true }

Dummy.TEXT = {
  hello = "A practice dummy.\nTrain on it?",
  title = "Choose a target",
  none = "You haven't seen\nany Pokémon yet.",
  still = "The dummy stands\nstill.",
  hit = "%d damage, %d%%",
  total = "In all: %d, %d%%",
  ball = "It's only a\ndummy!",
  done = "The dummy is as\ngood as new.",
}

Dummy.state = {}

-- ------------------------------------------------------------ the target

-- The seen species in the Pokedex's order (the species' index).
function Dummy.targets(save, pokemon)
  local seen = type(save) == "table" and type(save.pokedex) == "table" and save.pokedex.seen or {}
  local out = {}
  for id, yes in pairs(seen) do
    local def = pokemon and pokemon[id]
    if yes and type(def) == "table" and def.index then out[#out + 1] = id end
  end
  table.sort(out, function(a, b)
    local ia, ib = pokemon[a].index, pokemon[b].index
    if ia ~= ib then return ia < ib end
    return tostring(a) < tostring(b)
  end)
  return out
end

-- The level of the party's highest Pokemon (eggs left out), 5 at least.
function Dummy.level(party)
  local top = 0
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" and not mon.isEgg then top = math.max(top, tonumber(mon.level) or 0) end
  end
  return math.max(5, math.min(100, top))
end

-- The target's DVs and personality, on the table Identity rolled.
function Dummy.dress(dvs)
  if type(dvs) ~= "table" then return dvs end
  for _, key in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    dvs[key] = Dummy.DV
  end
  dvs.special = Dummy.DV
  dvs.nature = Dummy.NATURE
  dvs.abilitySlot = 1
  dvs.shiny = false
  return dvs
end

-- The line after a hit: damage and its share of `maxHp`.
function Dummy.hitLine(damage, maxHp, total)
  local pct = math.floor((damage or 0) * 100 / math.max(1, maxHp or 1))
  return (total and Dummy.TEXT.total or Dummy.TEXT.hit):format(damage or 0, pct)
end

-- ------------------------------------------------------------ the save

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end
Dummy.copy = copy

-- `dst` made equal to `src` in place: its tables are kept (other code holds
-- them: the party's mons, the inventory), their contents rewritten.
function Dummy.restoreInto(dst, src)
  for k in pairs(dst) do
    if src[k] == nil then dst[k] = nil end
  end
  for k, v in pairs(src) do
    local d = dst[k]
    if type(v) == "table" and type(d) == "table" then
      Dummy.restoreInto(d, v)
    else
      dst[k] = copy(v)
    end
  end
  return dst
end

function Dummy.snapshot(save)
  local out = {}
  for k, v in pairs(save or {}) do
    if not Dummy.KEEP[k] then out[k] = copy(v) end
  end
  return out
end

-- Puts `save` back as `snap` was, but the keys in Dummy.KEEP.
function Dummy.restore(save, snap)
  if type(save) ~= "table" or type(snap) ~= "table" then return false end
  for k in pairs(save) do
    if not Dummy.KEEP[k] and snap[k] == nil then save[k] = nil end
  end
  for k, v in pairs(snap) do
    if type(v) == "table" and type(save[k]) == "table" then
      Dummy.restoreInto(save[k], v)
    else
      save[k] = copy(v)
    end
  end
  return true
end

-- ------------------------------------------------------------ the battle

-- The wraps on the engine's Battle (a table of its methods) and
-- BattleState; each is a no-op unless `self.cartDummy`.
function Dummy.patch(Battle, BattleState, mod)
  -- The ball, on the battle's `item.use` (it wrapped
  -- BattleState.useItem before).
  if mod and mod.hooks and not Dummy.linked then
    Dummy.linked = true
    mod.hooks:wrap("item.use", function(nextFn, game, self, itemId, target, pack)
      if Dummy.refuses(self, itemId) then return end
      return nextFn(game, self, itemId, target, pack)
    end, HookOrder.of("item.use", "HouseDummy"))
  end
  if Battle.cartDummyPatched then return end
  Battle.cartDummyPatched = true
  local T = Dummy.TEXT
  local new = Patch.original(Battle, "new")
  Patch.wrap(Battle, "new", function(...)
    local b = new(...)
    if type(b) == "table" and Dummy.state.pending then
      b.cartDummy = true
      Dummy.state.battle = b
    end
    return b
  end)
  local switchOrItem = Patch.original(Battle, "enemyTrySwitchOrItem")
  Patch.wrap(Battle, "enemyTrySwitchOrItem", function(self, ...)
    if self.cartDummy then return true end
    return switchOrItem(self, ...)
  end)
  local dealDamage = Patch.original(Battle, "dealDamage")
  Patch.wrap(Battle, "dealDamage", function(self, attacker, defender, damage, opts)
    if not (self.cartDummy and defender == self.enemy) then
      return dealDamage(self, attacker, defender, damage, opts)
    end
    local state = self:volatile(defender)
    if (state.substitute or 0) > 0 then return dealDamage(self, attacker, defender, damage, opts) end
    local raw = math.max(0, math.floor(damage or 0))
    local hp = defender.hp or 0
    local dealt = dealDamage(self, attacker, defender, math.min(raw, math.max(0, hp - 1)), opts)
    self.cartDummyHits = self.cartDummyHits or {}
    table.insert(self.cartDummyHits, raw)
    local maxHp = defender.maxHp or (defender.stats and defender.stats.hp) or 1
    local line = Dummy.hitLine(raw, maxHp)
    self:emit({ kind = "message", text = line })
    Dummy.state.lines = Dummy.state.lines or {}
    table.insert(Dummy.state.lines, line)
    return dealt
  end)
  local resolveFaints = Patch.original(Battle, "resolveFaints")
  Patch.wrap(Battle, "resolveFaints", function(self, ...)
    if self.cartDummy and self.enemy and (self.enemy.hp or 0) <= 0 then self.enemy.hp = 1 end
    return resolveFaints(self, ...)
  end)
  local tryRun = Patch.original(Battle, "tryRun")
  Patch.wrap(Battle, "tryRun", function(self, ...)
    if not self.cartDummy then return tryRun(self, ...) end
    self.runRefused = nil
    self:emit({ kind = "run", text = "Got away safely!" })
    self:endBattle("run")
    return true
  end)
  local takeTurn = Patch.original(Battle, "takeTurn")
  Patch.wrap(Battle, "takeTurn", function(self, ...)
    if self.cartDummy then self.cartDummyHits = {} end
    local events = takeTurn(self, ...)
    if not self.cartDummy or self.over then return events end
    local hits = self.cartDummyHits or {}
    local enemy = self.enemy
    local maxHp = enemy and (enemy.maxHp or (enemy.stats and enemy.stats.hp)) or 1
    if #hits > 1 then
      local sum = 0
      for _, d in ipairs(hits) do sum = sum + d end
      self:emit({ kind = "message", text = Dummy.hitLine(sum, maxHp, true) })
    end
    self:emit({ kind = "message", text = T.still })
    if enemy and (enemy.hp or 0) < maxHp then self:heal(enemy, maxHp - (enemy.hp or 0)) end
    self.cartDummyHits = {}
    local more = self:takeEvents() or {}
    if type(events) ~= "table" then events = {} end
    for _, e in ipairs(more) do events[#events + 1] = e end
    return events
  end)
end

-- The battle screen `self` refuses a ball thrown at the dummy: its line,
-- and true.
function Dummy.refuses(self, itemId)
  local b = self and self.battle
  local data = self and self.game and self.game.data or {}
  local def = data.items and data.items[itemId]
  if not (b and b.cartDummy and def and def.pocket == "BALL") then return false end
  self.message = Dummy.TEXT.ball
  self.messageTimer = 90
  self.phase = "resolving"
  Dummy.state.refused = (Dummy.state.refused or 0) + 1
  return true
end

-- ------------------------------------------------------------ the talk

-- The scene, inside the dummy's one-command script.  `env`: save, pokemon,
-- yesNo(text), choose(ids) -> id or nil, before() -> snapshot,
-- after(snapshot).
function Dummy.talk(vm, run, env)
  local T = Dummy.TEXT
  if not env.yesNo(T.hello) then return "no" end
  local ids = Dummy.targets(env.save, env.pokemon)
  if #ids == 0 then vm:showRaw(T.none) return "none" end
  run("closetext", {})
  local id = env.choose(ids)
  if not id then return "cancel" end
  local def = env.pokemon[id]
  local level = Dummy.level(env.save.party)
  local snap = Dummy.snapshot(env.save)
  Dummy.state.pending = { species = id, level = level }
  Dummy.state.last = { species = id, level = level }
  Dummy.state.lines = {}
  run("loadvar", { args = { Dummy.VAR_BATTLETYPE, Dummy.BATTLETYPE_CANLOSE } })
  run("loadwildmon", { species = def.index, level = level, args = { def.index, level }, engineSpecies = true })
  run("startbattle", {})
  Dummy.state.pending = nil
  Dummy.state.battle = nil
  Dummy.restore(env.save, snap)
  if vm.aborted then return "aborted" end
  local lost = vm.battleOutcome == "lose"
  run(lost and "reloadmap" or "reloadmapafterbattle", {})
  Dummy.restore(env.save, snap)
  if vm.aborted then return "aborted" end
  return "fought:" .. id
end

function Dummy.apply(mod, link, Log, Identity, cache)
  local okB, Battle = Patch.require("src.battle.gen2.Battle")
  local okS, BattleState = Patch.require("src.ui.gen2.BattleState")
  if okB then Dummy.patch(Battle, okS and BattleState or nil, mod) end
  if Identity and Identity.state then
    local wildBonus = Identity.state.wildBonus
    Identity.state.wildBonus = function(species, dvs, opts, save)
      local b = wildBonus and wildBonus(species, dvs, opts, save)
      local p = Dummy.state.pending
      if p and p.species == species then
        Dummy.dress(dvs)
        b = b or {}
        b.dummy = true
      end
      return b
    end
    local afterWild = Identity.state.afterWild
    Identity.state.afterWild = function(mon, b, data)
      if afterWild then afterWild(mon, b, data) end
      if b and b.dummy and type(mon) == "table" then
        mon.item = nil
        mon.shiny = false
      end
    end
  end
  Dummy.state.ctx = nil
  local People = require(ROOT .. "GoldenrodPeople")
  local S = function() return require("src.script.gen2.Specials").shared end
  Dummy.handler = function(vm, run)
    local g = mod.game
    if not (vm and g and g.save) then return nil end
    if cache and not Dummy.state.ctx then
      Dummy.state.ctx = require(ROOT .. "ui.StarterList").context(cache)
    end
    Dummy.state.result = Dummy.talk(vm, run, {
      save = g.save,
      pokemon = g.data and g.data.pokemon or {},
      yesNo = function(text)
        S().showRawHeld(vm, text)
        return coroutine.yield({ kind = "yesorno" }) and true or false
      end,
      choose = function(ids)
        if not (Dummy.state.ctx and g.stack) then return ids[1] end
        return S().block(vm, function(done)
          local List = require(ROOT .. "ui.StarterList")
          local list
          list = List.new(Dummy.state.ctx, g, {
            species = ids, title = Dummy.TEXT.title,
            onChoose = function(id)
              if g.stack:top() == list then g.stack:pop() end
              done(id)
            end,
            onCancel = function()
              if g.stack:top() == list then g.stack:pop() end
              done(false)
            end,
          })
          g.stack:push(list)
        end) or nil
      end,
    })
    return nil
  end
  if Log then Log.say("house dummy: a practice target in the basement, nothing counted") end
  return okB
end

return Dummy
