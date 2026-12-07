-- The challenges: the start row CHALLENGE, asked at NEW
-- GAME only (default Off), with TYPE after it for Monotype; both shown
-- read-only on the GLEAMING page.  Not Polished's.  The rules, each a
-- function below (docs/extras.md lists them for the player):
--
--   * Monotype.  The starter is free.  After it, a wild Pokemon may be
--     caught only when its evolution line (any stage, and its own form's
--     types) has the TYPE; a ball at another is refused, not spent and the
--     turn not taken.  A gift, a trade or a hatched Pokemon of another
--     line goes to a box as soon as the overworld is settled ("X went to
--     the PC. Monotype!"), and the PC refuses to put one in the party.
--   * Solo.  The party's lead at the first battle is the solo (marked on
--     the mon).  In battle only the solo may be sent out; the battle is
--     lost when it faints, whoever else stands (the engine's "first healthy
--     Pokemon" answers the solo or nobody); only the solo gets experience.
--     Outside battle the party is free.  A solo released or deposited makes
--     the next battle's lead the solo.
--   * No Items.  In a trainer battle the bag's items are refused (held
--     items are allowed).
--   * Hardcore.  NUZLOCKE On, LEVEL CAP On and No Items, the three locked
--     (until the Nuzlocke run ends), and the engine's BATTLE STYLE locked
--     at SET.
--   * Inverse.  Every battle is fought on the inverse
--     chart (Inver.lua's, which the EFFECTIVENESS arrows read too); the
--     battle type a script asks for is kept for everything else.
--   Each run that enters the Hall of Fame with its row On marks
--   save.gleamingChallenge.completed[kind] (RECORDS 2).
--
-- Mechanisms: Options.FORCED (the rows Hardcore sets), a link on `item.use`
-- and BattleState.openParty wrapped (the refusals), Battle.firstHealthy
-- wrapped (Solo's loss), the `battle.exp_award` hook (Solo's experience),
-- Storage.swap wrapped (the PC), the `ui.options.rows` hook (BATTLE STYLE),
-- Snapshot.onStep (Monotype's box moves and the lines), `battle.started`,
-- `save.loaded`, `map.entered`.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.challenge.Runs"):gsub("challenge%.Runs$", "")

local Runs = {}

Runs.KEY = "gleamingChallenge"
Runs.KINDS = { "off", "monotype", "solo", "noItems", "hardcore", "inverse" }
-- Polished's type order (constants/type_constants.asm), Normal first.
Runs.TYPES = { "NORMAL", "FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL",
  "FIRE", "WATER", "GRASS", "ELECTRIC", "PSYCHIC", "ICE", "DRAGON", "DARK", "FAIRY" }

Runs.REFUSED_TYPE = "Only %s-type\nPokémon. Monotype!"
Runs.BOXED = "%s went to\nthe PC. Monotype!"
Runs.PC_REFUSED = "It is not\n%s-type."
Runs.SOLO_REFUSED = "Only %s\nfights. Solo!"
Runs.NO_ITEMS = "No items in\ntrainer battles!"
Runs.COMPLETED = "Your %s run\nis complete!"
Runs.NAMES = { monotype = "Monotype", solo = "Solo", noItems = "No Items", hardcore = "Hardcore", inverse = "Inverse" }

Runs.state = { options = nil, families = nil, pending = {} }

-- ------------------------------------------------------------ the rows

function Runs.kind(save)
  local Options = Runs.state.options
  return Options and Options.get(save, "challenge") or "off"
end

function Runs.on(save, kind) return Runs.kind(save) == kind end

function Runs.noItems(save)
  local k = Runs.kind(save)
  return k == "noItems" or k == "hardcore"
end

function Runs.type(save)
  local Options = Runs.state.options
  return Options and Options.get(save, "challengeType") or "NORMAL"
end

function Runs.record(save)
  local r = save[Runs.KEY]
  if type(r) ~= "table" then
    r = {}
    save[Runs.KEY] = r
  end
  r.completed = r.completed or {}
  return r
end

-- The rows Hardcore sets: on until the Nuzlocke run ends.
function Runs.forced(save, key)
  if Runs.kind(save) ~= "hardcore" then return nil end
  if key == "nuzlocke" then
    local n = type(save) == "table" and save.gleamingNuzlocke
    if type(n) == "table" and n.ended then return nil end
    return true
  end
  if key == "levelCap" then return true end
  return nil
end

-- "FLYING" -> "Flying".
function Runs.typeName(t)
  t = tostring(t or "")
  return t:sub(1, 1) .. t:sub(2):lower()
end

-- ------------------------------------------------------------ Monotype

-- species -> { type -> true } over its whole evolution line, from the
-- cache's rows (`evolutions[].into`, `types`).
function Runs.families(pokemon)
  local parent, children = {}, {}
  for id, def in pairs(pokemon or {}) do
    if type(def) == "table" then
      for _, row in ipairs(def.evolutions or {}) do
        if row.into and row.into ~= id then
          parent[row.into] = parent[row.into] or id
          children[id] = children[id] or {}
          children[id][row.into] = true
        end
      end
    end
  end
  local out = {}
  local function root(id)
    local seen = {}
    while parent[id] and not seen[id] do
      seen[id] = true
      id = parent[id]
    end
    return id
  end
  local lines = {}
  for id, def in pairs(pokemon or {}) do
    if type(def) == "table" then
      local r = root(id)
      lines[r] = lines[r] or {}
      lines[r][#lines[r] + 1] = id
    end
  end
  for _, members in pairs(lines) do
    local types = {}
    for _, id in ipairs(members) do
      for _, t in ipairs(pokemon[id].types or {}) do types[t] = true end
    end
    for _, id in ipairs(members) do out[id] = types end
  end
  return out
end

-- Whether `mon` (or a species) fits a Monotype run of `t`.
function Runs.fits(mon, t, families, data)
  local species = type(mon) == "table" and mon.species or mon
  local line = families and families[species]
  if line and line[t] then return true end
  local own = type(mon) == "table" and mon.types
  if not own then
    local def = data and data.pokemon and data.pokemon[species]
    own = def and def.types
  end
  for _, x in ipairs(own or {}) do
    if x == t then return true end
  end
  return false
end

local isEgg = Util.isEgg

-- Monotype's box moves: the party's off-type Pokemon (not the starter, not
-- an egg) go to a box, keeping at least one Pokemon that is not an egg in
-- the party.  `toBox(index)` moves one (true when done).  The first
-- Pokemon ever in the party is marked the starter.  Returns the moved.
function Runs.sweep(save, t, families, data, toBox)
  local r = Runs.record(save)
  local party = save.party or {}
  if not r.starterMarked and party[1] then
    party[1].gleamingStarter = true
    r.starterMarked = true
  end
  local moved = {}
  for i = #party, 1, -1 do
    local mon = party[i]
    if type(mon) == "table" and not isEgg(mon) and not mon.gleamingStarter
        and not Runs.fits(mon, t, families, data) then
      local others = 0
      for j, m in ipairs(party) do
        if j ~= i and not isEgg(m) then others = others + 1 end
      end
      if others > 0 and toBox(i) then table.insert(moved, 1, mon) end
    end
  end
  return moved
end

-- ------------------------------------------------------------ Solo

-- The solo's index in `party`, or nil when no Pokemon there is marked.
function Runs.soloIndex(party)
  for i, mon in ipairs(party or {}) do
    if type(mon) == "table" and mon.gleamingSolo then return i end
  end
  return nil
end

-- Marks the solo at a battle's start: the marked one if it is in the party,
-- else the first healthy Pokemon.
function Runs.markSolo(party)
  local at = Runs.soloIndex(party)
  if at then return at end
  for i, mon in ipairs(party or {}) do
    if type(mon) == "table" and not isEgg(mon) and (tonumber(mon.hp) or 0) > 0 then
      mon.gleamingSolo = true
      return i
    end
  end
  return nil
end

-- Battle.firstHealthy for a Solo party: the solo, if it can fight.
function Runs.soloFirstHealthy(party)
  local at = Runs.soloIndex(party)
  if not at then return false end
  local mon = party[at]
  if (tonumber(mon.hp) or 0) > 0 and not isEgg(mon) then return at end
  return nil
end

-- ------------------------------------------------------------ the HoF

function Runs.checkCompleted(save, hallOfFame)
  local kind = Runs.kind(save)
  if kind == "off" or not hallOfFame then return nil end
  local r = Runs.record(save)
  if r.completed[kind] then return nil end
  r.completed[kind] = true
  return kind
end

-- ------------------------------------------------------------ the wiring

function Runs.say(line) Runs.state.pending[#Runs.state.pending + 1] = line end

local function monName(game, mon)
  local def = game and game.data and game.data.pokemon and game.data.pokemon[mon.species]
  return mon.nickname or (def and def.name) or tostring(mon.species)
end

function Runs.step(game)
  local save = game and game.save
  if not save then return end
  local Snapshot = require(ROOT .. "Snapshot")
  if not Snapshot.settled(game) then return end
  if Runs.on(save, "monotype") and Runs.state.families then
    local Storage = require(ROOT .. "Storage")
    local moved = Runs.sweep(save, Runs.type(save), Runs.state.families, game.data, function(i)
      for b = 1, Storage.NUM_BOXES do
        if Storage.firstFree(save, b) then
          local status = Storage.swap(save, { box = 0, slot = i }, { box = b, slot = 0 }, game.data)
          return status == Storage.OK
        end
      end
      return false
    end)
    for _, mon in ipairs(moved) do Runs.say(Runs.BOXED:format(monName(game, mon))) end
  end
  local pending = Runs.state.pending
  if #pending == 0 or Runs.state.showing then return end
  local world = game.world
  if not (world and world.showText) then return end
  local line = table.remove(pending, 1)
  Runs.state.showing = true
  world:showText(line, function() Runs.state.showing = false end)
end

-- The battle screen `self` refuses the item: its line, and true.
function Runs.refuses(self, itemId)
  local battle = self and self.battle
  local save = self and self.save
  if not (battle and not self.tutorial) then return false end
  local data = self.game and self.game.data or {}
  if not battle.wild and Runs.noItems(save) then
    self.message = Runs.NO_ITEMS
    self.messageTimer = 48
    self.phase = "resolving"
    return true
  end
  local def = data.items and data.items[itemId]
  if battle.wild and def and def.pocket == "BALL" and Runs.on(save, "monotype") and Runs.state.families
      and not Runs.fits(battle.enemy, Runs.type(save), Runs.state.families, data) then
    self.message = Runs.REFUSED_TYPE:format(Runs.typeName(Runs.type(save)))
    self.messageTimer = 48
    self.phase = "resolving"
    return true
  end
  return false
end

function Runs.patch(BattleState, Battle, Storage, mod)
  if BattleState.cartRuns then return end
  BattleState.cartRuns = true
  local function game() return mod.game end
  -- No Items and Monotype's ball, on the battle's `item.use` (phase 36,
  -- PR 3; it wrapped BattleState.useItem before), outermost of the cart's
  -- battle links as the wrap was.
  if mod and mod.hooks then
    mod.hooks:wrap("item.use", function(nextFn, game2, self, itemId, target, pack)
      if Runs.refuses(self, itemId) then return end
      return nextFn(game2, self, itemId, target, pack)
    end, HookOrder.of("item.use", "Runs"))
  end
  local openParty = Patch.original(BattleState, "openParty")
  Patch.wrap(BattleState, "openParty", function(self, forced, ...)
    local opened = openParty(self, forced, ...)
    local save = self.save
    local stack = self.game and self.game.stack
    local list = stack and stack:top()
    if opened and list and list.onChoose and Runs.on(save, "solo") and not self.link then
      local choose = Patch.original(list, "onChoose")
      Patch.wrap(list, "onChoose", function(index, mon, ...)
        local party = (self.battle and self.battle.party) or save.party
        local at = Runs.soloIndex(party)
        if at and mon ~= party[at] and not isEgg(mon) and list.refuse then
          return list:refuse(Runs.SOLO_REFUSED:format(monName(self.game, party[at])))
        end
        return choose(index, mon, ...)
      end)
    end
    return opened
  end)
  local firstHealthy = Patch.original(Battle, "firstHealthy")
  Patch.wrap(Battle, "firstHealthy", function(party, ...)
    local g = game()
    if Runs.on(g and g.save, "solo") then
      local answer = Runs.soloFirstHealthy(party)
      if answer ~= false then return answer end
    end
    return firstHealthy(party, ...)
  end)
  local swap = Patch.original(Storage, "swap")
  Patch.wrap(Storage, "swap", function(save, from, to, data, ...)
    if Runs.on(save, "monotype") and Runs.state.families and (from.box == 0) ~= (to.box == 0) then
      local boxSide = from.box ~= 0 and from or to
      local incoming = boxSide.slot and boxSide.slot ~= 0 and Storage.get(save, boxSide)
      if incoming and not isEgg(incoming) and not incoming.gleamingStarter
          and not Runs.fits(incoming, Runs.type(save), Runs.state.families, data) then
        return Runs.PC_REFUSED:format(Runs.typeName(Runs.type(save)))
      end
    end
    return swap(save, from, to, data, ...)
  end)
end

local function forceSet(save)
  if Runs.kind(save) == "hardcore" and type(save) == "table" then
    save.options = save.options or {}
    save.options.battleStyle = "SET"
  end
end

-- The battle.exp_award link: on a Solo run only the solo is paid, and
-- nothing when it fainted.
function Runs.expAward(nextFn, ctx, save)
  local battle = ctx and ctx.battle
  if not (battle and Runs.on(save, "solo")) then return nextFn(ctx) end
  local at = Runs.soloIndex(battle.party)
  if not at then return nextFn(ctx) end
  local mon = battle.party[at]
  if (tonumber(mon.hp) or 0) <= 0 then return end
  -- Outside Experience's link (HookOrder.lua), which pays the party by
  -- the cart's rules and never calls next: the award goes on to it with
  -- the solo as its only recipient (ctx.only), so EXP RATE, the level cap
  -- and the experience formula still apply.  Phase 34, PR 1: this link
  -- sat inside Experience's and never ran, so EXP SHARE paid the bench.
  local only = {}
  for k, v in pairs(ctx) do only[k] = v end
  only.recipients, only.participants, only.only = { at }, 1, at
  return nextFn(only)
end

function Runs.apply(mod, Options, cache, Log)
  Runs.state.options = Options
  Options.FORCED = Options.FORCED or {}
  Options.FORCED.nuzlocke = function(save) return Runs.forced(save, "nuzlocke") end
  Options.FORCED.levelCap = function(save) return Runs.forced(save, "levelCap") end
  local okP, pokemon = pcall(cache.data, cache, "pokemon")
  pokemon = okP and type(pokemon) == "table" and (pokemon.pokemon or pokemon) or {}
  Runs.state.families = Runs.families(pokemon)
  Runs.patch(require("src.ui.gen2.BattleState"), require("src.battle.gen2.Battle"), require(ROOT .. "Storage"), mod)
  local function game() return mod.game end
  mod.events:on("battle.started", function(p)
    local g = game()
    local save = g and g.save
    local screen = p and p.battle
    if not (save and type(screen) == "table" and type(screen.battle) == "table") then return end
    forceSet(save)
    if screen.tutorial or screen.link or not Runs.on(save, "solo") then return end
    Runs.markSolo(screen.battle.party or save.party)
  end)
  mod.hooks:wrap("battle.exp_award", function(nextFn, ctx)
    local g = game()
    return Runs.expAward(nextFn, ctx, g and g.save)
  end, HookOrder.of("battle.exp_award", "Runs"))
  mod.hooks:wrap("ui.options.rows", function(nextFn, g, rows)
    rows = nextFn(g, rows) or rows
    if not (g and Runs.kind(g.save) == "hardcore") then return rows end
    forceSet(g.save)
    local out = {}
    for i, row in ipairs(rows) do
      if type(row) == "table" and row.key == "battleStyle" then
        local copy = {}
        for k, v in pairs(row) do copy[k] = v end
        copy.step = function() return true end
        out[i] = copy
      else
        out[i] = row
      end
    end
    return out
  end, HookOrder.of("ui.options.rows", "Runs"))
  mod.events:on("save.loaded", function(p)
    Runs.state.pending, Runs.state.showing = {}, false
    forceSet(p and p.save or (game() and game().save))
  end)
  mod.events:on("map.entered", function()
    local g = game()
    local save = g and g.save
    if not save then return end
    local okH, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
    local kind = Runs.checkCompleted(save, okH and HallOfFame.hasEntered and HallOfFame.hasEntered(save))
    if kind then Runs.say(Runs.COMPLETED:format(Runs.NAMES[kind] or kind)) end
  end)
  require(ROOT .. "Snapshot").onStep(Runs.step)
  -- Inverse turns Inver's chart on for every battle.
  require(ROOT .. "Inver").always = function()
    local g = game()
    return g and g.save and Runs.kind(g.save) == "inverse" or false
  end
  if Log then Log.say("challenges: the start rows CHALLENGE and TYPE (Monotype, Solo, No Items, Hardcore, Inverse)") end
end

return Runs
