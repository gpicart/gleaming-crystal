-- The Nuzlocke: a start row NUZLOCKE, asked at NEW GAME
-- only (default Off).  The rules, each a function below:
--
--   * One catch per map.  The first wild Pokemon met on a map (the Safari
--     Zone's areas count as one map) is the only one that may be caught
--     there; a ball thrown at any other is refused, not spent and the turn
--     not taken.  Static battles (the legendaries, the Red Gyarados,
--     Sudowoodo) are encounters like any wild battle; gifts, eggs and trades
--     are not.
--   * Dupes clause.  A first encounter whose evolution line is already
--     caught (the Pokedex's caught marks, by base form) does not count; the
--     next one does.
--   * Shiny clause.  A shiny may always be caught and does not count.
--   * Nicknames.  The naming screen opens for every caught, gift and hatched
--     Pokemon, the starter too, with no Yes/No question.
--   * Fainted is gone.  At the end of a battle every fainted party Pokemon
--     is released after a line naming it, and goes to the memorial
--     (save.gleamingNuzlocke.fallen).  Not on the facilities' maps (the
--     Battle Tower, the Factory and every map of the cart's: Trial Isle, the
--     annex) nor in a link battle.
--   * The run ends on a loss with no healthy Pokemon left in the party and
--     none in the boxes: the party is kept, the row turns itself Off and the
--     game goes on as a normal game.  A loss with a reserve in the boxes
--     releases the party and brings the first boxed Pokemon to the party, so
--     the game always has one.  The run is completed when the Hall of Fame
--     is entered with the row On.
--
-- Mechanisms: battle.started (the encounter), a link on `item.use` (the
-- refusal; the Bug-Catching Contest's Park Ball goes through it too),
-- pokemon.caught, battle.ended (the releases, the run's end), map.entered
-- (the completion), the nickname questions skipped (BattleState.askNickname,
-- Specials.askNickname for gifts and the contest, World.askYesNo on the
-- hatch's question).  The lines are shown on the overworld once it is
-- settled (Snapshot.onStep).
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or ""):gsub("Nuzlocke$", "")
local HookOrder = require(ROOT .. "HookOrder")

local Nuzlocke = {}

Nuzlocke.REFUSED = "The first Pokémon here was %s. Nuzlocke!"
Nuzlocke.REFUSED_DUPE = "You already own its kind. Nuzlocke!"
Nuzlocke.REFUSED_NONE = "Only the first Pokémon met here can be caught. Nuzlocke!"
Nuzlocke.GONE = "%s is gone…"
Nuzlocke.JOINED = "%s left\nthe PC to help."
Nuzlocke.ENDED = "Your Nuzlocke run\nhas ended."
Nuzlocke.COMPLETED = "Your Nuzlocke run\nis complete!"

Nuzlocke.state = { options = nil, pending = {} }

-- ------------------------------------------------------------ the rules

function Nuzlocke.on(save)
  local Options = Nuzlocke.state.options
  return Options ~= nil and Options.get(save, "nuzlocke") == true
end

function Nuzlocke.record(save)
  save.gleamingNuzlocke = save.gleamingNuzlocke or {}
  local r = save.gleamingNuzlocke
  r.maps = r.maps or {}
  r.fallen = r.fallen or {}
  return r
end

-- The map an encounter belongs to: the Safari Zone's areas are one.
function Nuzlocke.mapKey(mapId)
  if type(mapId) ~= "string" then return nil end
  if mapId:find("^SAFARI_ZONE") then return "SAFARI_ZONE" end
  return mapId
end

-- Maps whose battles are their own (no releases, no encounters).
function Nuzlocke.excludedMap(mapId)
  return require(ROOT .. "Snapshot").excludedMap(mapId)
end

local function baseOf(data, species, baseForm)
  local ok, base = pcall(baseForm, data, species)
  return ok and base or species
end

-- Whether a Pokemon of `species`'s evolution line has been caught.
function Nuzlocke.owned(save, data, species, baseForm)
  local caught = type(save) == "table" and save.pokedex and save.pokedex.caught
  if type(caught) ~= "table" then return false end
  baseForm = baseForm or require("src.core.gen2.Breeding").baseForm
  local base = baseOf(data, species, baseForm)
  for id, yes in pairs(caught) do
    if yes and (id == species or baseOf(data, id, baseForm) == base) then return true end
  end
  return false
end

-- A wild encounter on `mapKey`: "counts" (the map's), "shiny", "dupe" or
-- "taken" (the map already has its encounter).
function Nuzlocke.firstEncounter(save, mapKey, species, shiny, owned)
  local r = Nuzlocke.record(save)
  if shiny then return "shiny" end
  if r.maps[mapKey] then return "taken" end
  if owned then return "dupe" end
  r.maps[mapKey] = { species = species }
  return "counts"
end

function Nuzlocke.mayCatch(verdict)
  return verdict == nil or verdict == "counts" or verdict == "shiny"
end

function Nuzlocke.refusal(verdict, firstName)
  if verdict == "dupe" then return Nuzlocke.REFUSED_DUPE end
  if firstName then return Nuzlocke.REFUSED:format(firstName) end
  return Nuzlocke.REFUSED_NONE
end

local isEgg = Util.isEgg

local function healthy(mon)
  return type(mon) == "table" and not isEgg(mon) and (tonumber(mon.hp) or 0) > 0
end

-- The fainted party Pokemon, taken out of the party and into the memorial.
-- `name(mon)` gives the line's name; `toBag(item)`, when given, puts a held
-- item back in the bag (it was destroyed with the Pokemon).  Returns the
-- fallen, newest last.
function Nuzlocke.release(save, name, when, toBag)
  local r = Nuzlocke.record(save)
  local party = save.party or {}
  local fallen = {}
  for i = #party, 1, -1 do
    local mon = party[i]
    if type(mon) == "table" and not isEgg(mon) and (tonumber(mon.hp) or 0) <= 0 then
      table.remove(party, i)
      if mon.item and toBag then pcall(toBag, mon.item) end
      local Mail = package.loaded["src.core.gen2.Mail"]
      if Mail and Mail.removeSlot then pcall(Mail.removeSlot, save, i) end
      table.insert(fallen, 1, { name = name(mon), species = mon.species, level = mon.level, time = when })
    end
  end
  for _, f in ipairs(fallen) do r.fallen[#r.fallen + 1] = f end
  return fallen
end

-- The first healthy, non-egg Pokemon in the boxes, in box order: box, slot.
-- A boxed Pokemon with no HP recorded counts as healthy.
function Nuzlocke.reserve(save)
  local boxes = type(save) == "table" and type(save.boxes) == "table" and save.boxes or {}
  local order = {}
  for b in pairs(boxes) do
    if type(b) == "number" then order[#order + 1] = b end
  end
  table.sort(order)
  for _, b in ipairs(order) do
    local box = boxes[b]
    if type(box) == "table" then
      for s, mon in ipairs(box) do
        if type(mon) == "table" and not isEgg(mon) and (mon.hp == nil or (tonumber(mon.hp) or 0) > 0) then
          return b, s
        end
      end
    end
  end
end

-- No healthy Pokemon in the party and none in the boxes.
function Nuzlocke.runOver(save)
  for _, mon in ipairs(save.party or {}) do
    if healthy(mon) then return false end
  end
  return Nuzlocke.reserve(save) == nil
end

-- A battle's end.  `ctx`: name(mon), now, withdraw(save, box, slot),
-- toBag(item) (optional).
-- Returns the lines to show.
function Nuzlocke.afterBattle(save, result, ctx)
  local r = Nuzlocke.record(save)
  local lines = {}
  if result == "lose" and Nuzlocke.runOver(save) then
    r.ended = ctx.now
    local Options = Nuzlocke.state.options
    if Options then Options.set(save, "nuzlocke", false) end
    lines[1] = Nuzlocke.ENDED
    return lines
  end
  for _, f in ipairs(Nuzlocke.release(save, ctx.name, ctx.now, ctx.toBag)) do
    lines[#lines + 1] = Nuzlocke.GONE:format(f.name)
  end
  -- No one left to fight (an empty party, or eggs only): a reserve.
  local fighter = false
  for _, mon in ipairs(save.party or {}) do
    if healthy(mon) then fighter = true break end
  end
  if not fighter then
    local b, s = Nuzlocke.reserve(save)
    if b then
      local ok, mon = ctx.withdraw(save, b, s)
      if ok and mon then lines[#lines + 1] = Nuzlocke.JOINED:format(ctx.name(mon)) end
    end
  end
  return lines
end

-- The Hall of Fame entered with the row On.
function Nuzlocke.checkCompleted(save, hallOfFame, now)
  if not (Nuzlocke.on(save) and hallOfFame) then return false end
  local r = Nuzlocke.record(save)
  if r.completed then return false end
  r.completed = now
  return true
end

-- ------------------------------------------------------------ the wiring

local function monName(game, mon)
  local data = game and game.data
  local def = data and data.pokemon and data.pokemon[mon.species]
  return mon.nickname or (def and def.name) or tostring(mon.species)
end

local function shiny(mon)
  return type(mon) == "table" and (mon.shiny == true or (type(mon.dvs) == "table" and mon.dvs.shiny == true))
end

function Nuzlocke.say(line)
  Nuzlocke.state.pending[#Nuzlocke.state.pending + 1] = line
end

-- One pending line each time the overworld is settled.
function Nuzlocke.step(game)
  local pending = Nuzlocke.state.pending
  if #pending == 0 or Nuzlocke.state.showing then return end
  local Snapshot = require(ROOT .. "Snapshot")
  if not Snapshot.settled(game) then return end
  local world = game.world
  if not (world and world.showText) then return end
  local line = table.remove(pending, 1)
  Nuzlocke.state.showing = true
  world:showText(line, function() Nuzlocke.state.showing = false end)
end

-- The battle screen `self` refuses the ball `itemId`: the line is shown and
-- true comes back.
function Nuzlocke.refuses(self, itemId)
  local battle = self and self.battle
  local save = self and self.save
  if not (battle and battle.wild and not self.tutorial and self.cartNuzlocke and Nuzlocke.on(save)) then
    return false
  end
  local data = self.game and self.game.data or {}
  local def = data.items and data.items[itemId]
  if not (def and def.pocket == "BALL" and not Nuzlocke.mayCatch(self.cartNuzlocke)) then return false end
  local first = self.cartNuzlockeMap and Nuzlocke.record(save).maps[self.cartNuzlockeMap]
  local firstName
  if first and first.species then
    local d = data.pokemon and data.pokemon[first.species]
    firstName = (d and d.name) or first.species
  end
  self.message = Nuzlocke.refusal(self.cartNuzlocke, firstName)
  self.messageTimer = 48
  self.phase = "resolving"
  return true
end

function Nuzlocke.patch(BattleState, World, Specials, mod)
  if BattleState.cartNuzlocke then return end
  BattleState.cartNuzlocke = true
  -- The ball refused on a route already used, on the battle's `item.use`
  -- (it wrapped BattleState.useItem before).  The engine
  -- skips the hook in the tutorial; a link that does not call through
  -- cancels the use.
  if mod and mod.hooks then
    mod.hooks:wrap("item.use", function(nextFn, game, self, itemId, target, pack)
      if Nuzlocke.refuses(self, itemId) then return end
      return nextFn(game, self, itemId, target, pack)
    end, HookOrder.of("item.use", "Nuzlocke"))
  end
  -- Nicknames without the question.  Not on `catch.nickname`: the hook
  -- answers ask (true), skip (false) or a name, and the Nuzlocke opens the
  -- naming screen without the question, which none of the three is.
  local askNickname = Patch.original(BattleState, "askNickname")
  Patch.wrap(BattleState, "askNickname", function(self, mon)
    if Nuzlocke.on(self.save) and mon then
      self.nicknameMon = mon
      return self:answerNickname(true)
    end
    return askNickname(self, mon)
  end)
  local giftNickname = Patch.original(Specials, "askNickname")
  Patch.wrap(Specials, "askNickname", function(vm, mon)
    local S = Specials.shared
    local save = S and S.save and S.save(vm)
    if not (Nuzlocke.on(save) and mon) then return giftNickname(vm, mon) end
    local h = S.hooks(vm)
    local name = h.renameMon and Specials.block(vm, function(done)
      h.renameMon(mon, done, { blank = true })
    end)
    if name and name:gsub(" ", "") ~= "" then mon.nickname = name end
  end)
  -- A hatched egg's question (World:hatchEggs), which no hook reaches
  -- (`catch.nickname` is the battle's): recognised by the ROM's own line,
  -- _BreedAskNicknameText up to the name, as the engine printed it.
  local askYesNo = Patch.original(World, "askYesNo")
  Patch.wrap(World, "askYesNo", function(self, onChoose, ...)
    local save = self.game and self.game.save
    if Nuzlocke.on(save) and onChoose and Nuzlocke.isHatchQuestion(self) then
      return onChoose(true)
    end
    return askYesNo(self, onChoose, ...)
  end)
end

-- Whether the world's last line is the hatch's nickname question.
function Nuzlocke.isHatchQuestion(world)
  local last = world and world.lastText
  if type(last) ~= "string" then return false end
  local ok, body = pcall(function()
    return require("src.core.gen2.CommonText").get(world.text, "_BreedAskNicknameText")
  end)
  body = ok and body or nil
  local prefix = type(body) == "string" and body:match("^(.-){STRBUF}")
  if not prefix or prefix == "" then return false end
  return last:sub(1, #prefix) == prefix
end

function Nuzlocke.apply(mod, Options, Log)
  Nuzlocke.state.options = Options
  local BattleState = require("src.ui.gen2.BattleState")
  local World = require("src.world.gen2.World")
  local Specials = require("src.script.gen2.Specials")
  Nuzlocke.patch(BattleState, World, Specials, mod)
  local function game() return mod.game end
  mod.events:on("battle.started", function(p)
    local g = game()
    local save = g and g.save
    local state = p and p.battle
    if not (save and state and p.kind == "wild" and Nuzlocke.on(save)) then return end
    if state.tutorial then return end
    local mapId = g.world and g.world.map and g.world.map.id
    if Nuzlocke.excludedMap(mapId) then return end
    local key = Nuzlocke.mapKey(mapId)
    local enemy = state.battle and state.battle.enemy
    if not (key and enemy) then return end
    local owned = Nuzlocke.owned(save, g.data, enemy.species)
    state.cartNuzlocke = Nuzlocke.firstEncounter(save, key, enemy.species, shiny(enemy), owned)
    state.cartNuzlockeMap = key
    Nuzlocke.state.last = state.cartNuzlocke
  end)
  mod.events:on("pokemon.caught", function(p)
    local g = game()
    local save = g and g.save
    if not (save and Nuzlocke.on(save)) then return end
    local mapId = g.world and g.world.map and g.world.map.id
    local key = Nuzlocke.mapKey(mapId)
    local m = key and Nuzlocke.record(save).maps[key]
    if m and p and p.species == m.species then m.caught = true end
  end)
  mod.events:on("battle.ended", function(p)
    local g = game()
    local save = g and g.save
    local state = p and p.battle
    if not (save and state and Nuzlocke.on(save)) then return end
    if state.link or (state.battle and state.battle.inBattleTowerBattle) then return end
    local mapId = g.world and g.world.map and g.world.map.id
    if Nuzlocke.excludedMap(mapId) then return end
    local Boxes = require("src.core.gen2.Boxes")
    local lines = Nuzlocke.afterBattle(save, p.result, {
      name = function(mon) return monName(g, mon) end,
      now = os.time(),
      withdraw = Boxes.withdraw,
      toBag = function(item) return require("src.inventory.Bag").add(save, item, 1, g.data) end,
    })
    for _, line in ipairs(lines) do Nuzlocke.say(line) end
  end)
  mod.events:on("map.entered", function()
    local g = game()
    local save = g and g.save
    if not save then return end
    local okH, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
    local hof = okH and HallOfFame.hasEntered and HallOfFame.hasEntered(save)
    if Nuzlocke.checkCompleted(save, hof, os.time()) then Nuzlocke.say(Nuzlocke.COMPLETED) end
  end)
  mod.events:on("save.loaded", function() Nuzlocke.state.pending = {} Nuzlocke.state.showing = false end)
  require(ROOT .. "Snapshot").onStep(Nuzlocke.step)
  if Log then Log.say("nuzlocke: the start row NUZLOCKE (one catch a map, dupes, shinies, nicknames, releases)") end
end

return Nuzlocke
