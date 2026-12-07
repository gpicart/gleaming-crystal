-- Polished's Poke Balls in battle.
--
-- Polished does not keep Crystal's catch: it replaces the whole routine, not
-- only the balls.  engine/items/poke_balls.asm GetModifiedCaptureRate is the
-- Gen 5 formula
--
--   rate = ((3M - 2H) * ball * r * status) / 3M
--
-- (M the max HP, H the HP, r the species rate, the status x2.5 for sleep and
-- freeze, x1.5 for poison, burn and paralysis), worked in the cartridge's
-- integer steps; CheckCriticalCapture rolls a critical capture by the Pokedex
-- count and the Catch Charm; and engine/battle_anims/pokeball_wobble.asm
-- GetPokeBallWobble decides the catch itself: four checks against
-- WobbleProbabilities, and the ball holds only if all of them pass.  A
-- critical capture is Gleaming's, not Polished's: Polished (and the official
-- games from Gen 5) make one check after a critical, which can still fail;
-- here a critical always holds (gpicart, 2026-11-27), since the cart announces
-- it with stars and a line.  Crystal's single roll against the rate is gone, so even a
-- plain Poke Ball catches at Polished's odds here.
--
-- Every rule below is read from those two files.  Two quirks are kept
-- because they are the cartridge's: the Heavy Ball writes its change into
-- wEnemyMonCatchRate, so it stays for the rest of the battle and for every
-- later ball; and the Pokedex thresholds of the critical capture are "at most",
-- not "less than" as their comment says.
--
-- Mechanisms (docs/dev/cart-seams.md): the `catch.rate` hook (the whole
-- roll), patches of BattleState.pokeballWobble and ballFailureText (the wobble
-- count and the line follow the roll made at the throw), of
-- BattleState.pushCaught (the Heal Ball's heal), and the engine's
-- FRIEND_BALL_HAPPINESS constant (Polished's 150, not Crystal's 200).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local Balls = {}

Balls.FRIEND_BALL_HAPPINESS = 150 -- constants/pokemon_data_constants.asm

-- BallMultiplierFunctionTable's flat rows, as MultiplyAndDivide's x/y.  The
-- balls with no row (Poke, Friend, Heal, Luxury, Premier, Cherish) are x1.
Balls.FLAT = {
  GREAT_BALL = { 3, 2 }, PARK_BALL = { 3, 2 },
  ULTRA_BALL = { 2, 1 }, SAFARI_BALL = { 2, 1 },
}

-- CheckCriticalCapture's .multipliers: the first row the owned count does not
-- pass picks d, and the roll is under rate * d / 12 (/ 6 with the charm).
Balls.CRITICAL_ROWS = { 30, 100, 150, 200, 250, 65535 }

-- WobbleProbabilities: catch rate, then the byte a roll must come in under.
Balls.WOBBLE = {
  { 1, 90 }, { 2, 103 }, { 3, 111 }, { 4, 117 }, { 5, 122 }, { 6, 126 },
  { 7, 130 }, { 8, 133 }, { 9, 136 }, { 10, 139 }, { 11, 141 }, { 12, 144 },
  { 13, 146 }, { 14, 148 }, { 15, 150 }, { 16, 152 }, { 17, 154 }, { 18, 155 },
  { 19, 157 }, { 20, 158 }, { 21, 160 }, { 22, 161 }, { 23, 163 }, { 24, 164 },
  { 25, 165 }, { 26, 166 }, { 27, 168 }, { 28, 169 }, { 29, 170 }, { 30, 171 },
  { 31, 172 }, { 32, 173 }, { 33, 174 }, { 34, 175 }, { 35, 176 }, { 36, 177 },
  { 37, 178 }, { 38, 179 }, { 39, 180 }, { 41, 181 }, { 42, 182 }, { 43, 183 },
  { 44, 184 }, { 46, 185 }, { 47, 186 }, { 48, 187 }, { 50, 188 }, { 51, 189 },
  { 52, 190 }, { 54, 191 }, { 55, 192 }, { 57, 193 }, { 59, 194 }, { 60, 195 },
  { 62, 196 }, { 64, 197 }, { 65, 198 }, { 67, 199 }, { 69, 200 }, { 71, 201 },
  { 73, 202 }, { 75, 203 }, { 76, 204 }, { 78, 205 }, { 81, 206 }, { 83, 207 },
  { 85, 208 }, { 87, 209 }, { 89, 210 }, { 91, 211 }, { 94, 212 }, { 96, 213 },
  { 99, 214 }, { 101, 215 }, { 104, 216 }, { 106, 217 }, { 109, 218 }, { 111, 219 },
  { 114, 220 }, { 117, 221 }, { 120, 222 }, { 123, 223 }, { 126, 224 }, { 129, 225 },
  { 132, 226 }, { 135, 227 }, { 138, 228 }, { 141, 229 }, { 145, 230 }, { 148, 231 },
  { 151, 232 }, { 155, 233 }, { 158, 234 }, { 162, 235 }, { 166, 236 }, { 170, 237 },
  { 173, 238 }, { 177, 239 }, { 181, 240 }, { 185, 241 }, { 189, 242 }, { 194, 243 },
  { 198, 244 }, { 202, 245 }, { 207, 246 }, { 211, 247 }, { 216, 248 }, { 220, 249 },
  { 225, 250 }, { 230, 251 }, { 235, 252 }, { 240, 253 }, { 245, 254 }, { 250, 255 },
  { 255, 255 },
}

local floor = math.floor
local function muldiv(v, x, y) return floor(v * x / y) end

-- HeavyBallMultiplier: the species rate after the weight's change.  The
-- weight is PokemonBodyData's, in hectograms; the bands compare its high byte
-- (HIGH(1024) and the .WeightsTable rows), so they end at 230.3, 332.7 and
-- 435.1 kg, not at the comment's 204.8, 307.2 and 409.6.
function Balls.heavyRate(rate, weight)
  local high = floor((weight or 0) / 256)
  if high < 4 then
    rate = rate - 20
    if rate < 0 then rate = 1 end -- `sub 20 / ret nc / ld [hl], 1`
    return rate
  end
  local boost
  if high <= 8 then boost = 0 elseif high <= 12 then boost = 20
  elseif high <= 16 then boost = 30 else boost = 40 end
  return math.min(255, rate + boost)
end

-- The conditional rows of BallMultiplierFunctionTable on v.  `c` carries what
-- each one reads (see Balls.conditions).
local CONDITIONAL = {
  LEVEL_BALL = function(v, c)
    local player, level = c.playerLevel or 0, c.level or 0
    for _ = 1, 3 do
      if level >= player then break end
      v = v * 2
      player = floor(player / 2)
    end
    return v
  end,
  LURE_BALL = function(v, c) return c.fishing and v * 5 or v end,
  MOON_BALL = function(v, c) return c.moonStone and v * 4 or v end,
  FAST_BALL = function(v, c) return (c.baseSpeed or 0) >= 100 and v * 4 or v end,
  LOVE_BALL = function(v, c) return c.loveMatch and v * 8 or v end,
  REPEAT_BALL = function(v, c) return c.caughtBefore and muldiv(v, 7, 2) or v end,
  TIMER_BALL = function(v, c)
    local t = math.min(40, ((c.turns or 1) - 1) * 3 + 10)
    return muldiv(v, t, 10)
  end,
  NEST_BALL = function(v, c)
    local level = c.level or 0
    if level >= 36 then return v end
    return muldiv(v, 41 - level, 5)
  end,
  NET_BALL = function(v, c) return (c.types.WATER or c.types.BUG) and muldiv(v, 7, 2) or v end,
  DIVE_BALL = function(v, c) return (c.surfing or c.fishing) and muldiv(v, 7, 2) or v end,
  QUICK_BALL = function(v, c) return (c.turns or 1) == 1 and v * 5 or v end,
  DUSK_BALL = function(v, c)
    local dusk = c.cave or c.timeOfDay == "EVE" or c.timeOfDay == "NITE"
    return dusk and v * 3 or v
  end,
  DREAM_BALL = function(v, c) return c.status == "sleep" and v * 4 or v end,
}
Balls.CONDITIONAL = CONDITIONAL

local STATUS = {
  freeze = { 5, 2 }, sleep = { 5, 2 },
  paralyze = { 3, 2 }, burn = { 3, 2 }, poison = { 3, 2 }, toxic = { 3, 2 },
}

-- GetModifiedCaptureRate, in its own integer steps.  `c`: ball, hp, maxHp,
-- status, catchRate (wEnemyMonCatchRate, the Heavy Ball's change already in),
-- tutorial, and the conditions.  Returns 1..255.
function Balls.modifiedRate(c)
  if c.tutorial or c.ball == "MASTER_BALL" then return 255 end
  local maxHp = math.max(1, floor(c.maxHp or 1))
  local hp = math.max(0, math.min(floor(c.hp or maxHp), maxHp))
  local v = 3 * maxHp - 2 * hp
  local flat = Balls.FLAT[c.ball]
  if flat then
    v = muldiv(v, flat[1], flat[2])
  elseif CONDITIONAL[c.ball] then
    v = CONDITIONAL[c.ball](v, c)
  end
  v = v * (c.catchRate or 0)
  if v >= 0x1000000 then return 255 end -- CheckBallOverflow
  local st = STATUS[c.status or ""]
  if st then
    v = muldiv(v, st[1], st[2])
    if v >= 0x1000000 then return 255 end
  end
  v = floor(v / 3)
  local m = maxHp
  while m > 255 do
    m = floor(m / 2)
    v = floor(v / 2)
  end
  local q = floor(v / m)
  if q > 255 then return 255 end
  if q == 0 then return 1 end
  return q
end

-- CheckCriticalCapture's threshold: a roll of 0..255 under it is critical.
function Balls.criticalThreshold(rate, owned, charm)
  local d = #Balls.CRITICAL_ROWS - 1
  for i, row in ipairs(Balls.CRITICAL_ROWS) do
    if row >= (owned or 0) then d = i - 1 break end
  end
  return floor(rate * d / (charm and 6 or 12))
end

-- The byte one wobble check must come in under, for a rate below 255.
function Balls.wobbleChance(rate)
  local previous = Balls.WOBBLE[1][2]
  for _, row in ipairs(Balls.WOBBLE) do
    if row[1] == rate then return row[2] end
    if row[1] > rate then return previous end
    previous = row[2]
  end
  return 255
end

-- The throw: the critical roll, then GetPokeBallWobble's checks.  `random(n)`
-- answers 0..n-1.  Returns caught, and the throw's record: `wobbles` (how many
-- times the ball rocks before the verdict), `shakes` (wBuffer2 at the end,
-- which picks the failure line) and `critical`.  A critical capture always
-- holds (Gleaming's rule): its one wobble check is still rolled, so the
-- rolls that follow stay where Polished has them, but it cannot fail; the
-- ball rocks once, as Polished's critical throw does.
function Balls.roll(rate, random, owned, charm)
  local critical = random(256) < Balls.criticalThreshold(rate, owned, charm)
  if critical then
    if rate < 255 then random(256) end
    return true, { critical = true, caught = true, wobbles = 1, shakes = 3 }
  end
  local chance = rate < 255 and Balls.wobbleChance(rate) or nil
  local passed = 0
  for _ = 1, 4 do
    if chance and random(256) >= chance then break end
    passed = passed + 1
  end
  local caught = passed == 4
  local throw = { critical = false, caught = caught }
  throw.wobbles = caught and 3 or passed
  throw.shakes = passed
  return caught, throw
end

-- Phase 24, PR 1 (CATCH RATE): the chance that Balls.roll catches at
-- `rate`, multiplied out of the same bytes the roll compares against: a
-- critical (a sure catch) or four checks, each passing on `random(256) <
-- chance`.  Returns the probability (0..1) and whether it is certain.
function Balls.probability(rate, owned, charm)
  if rate >= 255 then return 1, true end
  local p = Balls.wobbleChance(rate) / 256
  local c = math.min(256, Balls.criticalThreshold(rate, owned, charm)) / 256
  local chance = c + (1 - c) * p ^ 4
  return chance, chance >= 1
end

-- ------------------------------------------------------------- battle side

local function cacheData(name)
  return Balls.cache and Balls.cache:data(name) or nil
end

local function bodyOf(species, form)
  local dex = cacheData("pokedex")
  if not dex then return nil end
  local forms = form and dex.forms and dex.forms[species]
  return (forms and forms[form]) or (dex.entries and dex.entries[species])
end

local function rawMon(species)
  local mons = cacheData("pokemon")
  return mons and mons[species]
end

local function countCaught(save)
  local n = 0
  for _, caught in pairs(save and save.pokedex and save.pokedex.caught or {}) do
    if caught then n = n + 1 end
  end
  return n
end

local function opposite(a, b)
  if not a or not b then return false end
  if a == "unknown" or b == "unknown" then return false end
  return a ~= b
end

-- The engine's wTimeOfDay ids (World:timeOfDayId), which is what it stores
-- in battle.timeOfDay: MORN 0, DAY 1, NITE 2, DARK 3.  The engine has no
-- evening, so the id is only the fallback when there is no world clock.
Balls.ENGINE_PERIOD = { [0] = "MORN", [1] = "DAY", [2] = "NITE", [3] = "NITE" }

-- Polished's period now ("MORN", "DAY", "EVE" or "NITE"): the world's clock
-- through MapPalettes' four periods, else the battle's own id.
function Balls.period(battle, world)
  local hour = world and world.hour and select(2, pcall(world.hour, world))
  if type(hour) == "number" then
    local MapPalettes = require(((MODULE or "cart.runtime.battle.Balls"):gsub("battle%.Balls$", "")) .. "MapPalettes")
    return MapPalettes.clockDaytime(hour)
  end
  local tod = battle and battle.timeOfDay
  if type(tod) == "string" then return tod end
  return Balls.ENGINE_PERIOD[tod]
end

-- What the conditional balls read, out of the battle and the world.
function Balls.conditions(battle, ball, mon, def, o)
  o = o or {}
  local save = (battle and battle.save) or (Balls.game and Balls.game.save)
  local player = battle and battle.player
  local types = {}
  for _, t in ipairs((def and def.types) or {}) do types[t] = true end
  local raw = mon and rawMon(mon.species)
  local first = raw and raw.evolutions and raw.evolutions[1]
  local world = Balls.game and Balls.game.world
  local mapDef = world and world.map and world.map.def
  local FieldMoves = require("src.world.gen2.FieldMoves")
  local Battle = require("src.battle.gen2.Battle")
  return {
    ball = ball, hp = mon and mon.hp, maxHp = o.maxHp or (mon and (mon.maxHp or (mon.stats and mon.stats.hp))),
    status = mon and mon.status,
    level = mon and mon.level, playerLevel = player and player.level,
    fishing = battle and battle.battleType == Battle.BATTLETYPE_FISH,
    surfing = save and FieldMoves.isSurfing(save.playerState) or false,
    cave = mapDef and mapDef.environment == "CAVE" or false,
    timeOfDay = Balls.period(battle, world),
    turns = math.min(255, ((battle and battle.turn) or 0) + 1),
    types = types,
    baseSpeed = def and def.baseStats and def.baseStats.speed,
    moonStone = first and first.method == "EVOLVE_ITEM" and first.item == "MOON_STONE" or false,
    loveMatch = player and mon and player.species == mon.species and opposite(player.gender, mon.gender) or false,
    caughtBefore = save and mon and save.pokedex and save.pokedex.caught
      and save.pokedex.caught[mon.species] and true or false,
    owned = countCaught(save),
    charm = save and save.inventory and (save.inventory.CATCH_CHARM or 0) > 0 or false,
  }
end

-- The species rate the battle holds for this mon (wEnemyMonCatchRate): the
-- base rate, then whatever a Heavy Ball wrote into it.
function Balls.heldRate(battle, mon, def)
  battle.cartCatchRates = battle.cartCatchRates or setmetatable({}, { __mode = "k" })
  local held = battle.cartCatchRates[mon]
  if not held then
    held = (def and def.catchRate) or 45
    battle.cartCatchRates[mon] = held
  end
  return held
end

-- What a throw of `ball` would do now, without throwing: the modified
-- rate, the probability and whether it is certain.  The Heavy Ball's change
-- is worked out but not written to the battle (only a real throw writes it).
function Balls.preview(battle, ball, mon, def, o)
  local c = Balls.conditions(battle, ball, mon, def, o)
  local held = Balls.heldRate(battle, mon, def)
  if ball == "HEAVY_BALL" then
    local body = bodyOf(mon.species, mon.form)
    held = Balls.heavyRate(held, body and body.weight)
  end
  c.catchRate = held
  local rate = Balls.modifiedRate(c)
  local chance, certain = Balls.probability(rate, c.owned, c.charm)
  return { rate = rate, chance = chance, certain = certain }
end

-- The `catch.rate` body: caught and the modified rate, and the throw's record
-- on the battle for the wobble and the line.
function Balls.attempt(battle, ball, mon, def, o)
  local c = Balls.conditions(battle, ball, mon, def, o)
  local held = Balls.heldRate(battle, mon, def)
  if ball == "HEAVY_BALL" then
    local body = bodyOf(mon.species, mon.form)
    held = Balls.heavyRate(held, body and body.weight)
    battle.cartCatchRates[mon] = held
  end
  c.catchRate = held
  local rate = Balls.modifiedRate(c)
  local random = (o and o.random) or (battle and battle.random) or function(n) return math.random(n) - 1 end
  local caught, throw = Balls.roll(rate, random, c.owned, c.charm)
  throw.rate = rate
  battle.cartBallThrow = throw
  Balls.last = { ball = ball, rate = rate, caught = caught, critical = throw.critical,
    shakes = throw.shakes, species = mon and mon.species }
  return caught, rate
end

function Balls.patch(BattleState, Catching, Mon)
  local wobble = Patch.original(BattleState, "pokeballWobble")
  Patch.wrap(BattleState, "pokeballWobble", function(self, ...)
    local cart = self.battle and self.battle.cartBallThrow
    local throw = self.ballThrow
    if not (cart and throw) then return wobble(self, ...) end
    throw.wobble = (throw.wobble or 0) + 1
    if throw.wobble <= cart.wobbles then return 0 end
    return cart.caught and 1 or 2
  end)
  local failure = Patch.original(BattleState, "ballFailureText")
  Patch.wrap(BattleState, "ballFailureText", function(self, ...)
    local cart = self.battle and self.battle.cartBallThrow
    local throw = self.ballThrow
    if not (cart and throw) then return failure(self, ...) end
    local wobbleWas = throw.wobble
    throw.wobble = cart.shakes + 1
    local text = failure(self, ...)
    throw.wobble = wobbleWas
    return text
  end)
  -- PokeBallEffect's .SkipPartyMonFriendBall / HEAL_BALL: the Heal Ball heals
  -- the caught mon when it joins the party (HealPartyMon), not in the box.
  local pushCaught = Patch.original(BattleState, "pushCaught")
  Patch.wrap(BattleState, "pushCaught", function(self, enemy, itemId, ...)
    Balls.announceCritical(self)
    local party = self.save and self.save.party
    if itemId == "HEAL_BALL" and enemy and party and #party < 6 then
      enemy.hp = enemy.maxHp or (enemy.stats and enemy.stats.hp) or enemy.hp
      enemy.status = nil
      local data = self.game and self.game.data
      pcall(Mon.restoreAllPp, enemy, data)
    end
    return pushCaught(self, enemy, itemId, ...)
  end)
  -- The failed throw's line comes from a "ball-result" event (pushed by
  -- useItem before the ball flies); a critical capture's line goes first.
  local push = Patch.original(BattleState, "push")
  Patch.wrap(BattleState, "push", function(self, event, ...)
    if type(event) == "table" and event.kind == "ball-result" then Balls.announceCritical(self) end
    return push(self, event, ...)
  end)
  Catching.FRIEND_BALL_HAPPINESS = Balls.FRIEND_BALL_HAPPINESS
end

-- The critical capture's line (Gleaming, not the ROM's: Polished marks a
-- critical capture only by Sfx_CriticalCapture and the single shake, and
-- the official games print nothing either).  One line per throw, after the
-- ball has played out and before "Gotcha!" (a critical always holds now; the
-- broke-free arm stays for a throw record that says otherwise).
Balls.CRITICAL_LINE = "A critical capture!"

function Balls.announceCritical(state)
  local throw = state and state.battle and state.battle.cartBallThrow
  if not (throw and throw.critical) or throw.announced then return false end
  throw.announced = true
  state:push({ kind = "message", text = Balls.CRITICAL_LINE })
  return true
end

-- PokeBallEffect's two arms the engine lacks.
--
--   `ld a, [wEnemySubStatus3] / and 1 << SUBSTATUS_FLYING | 1 <<
--   SUBSTATUS_UNDERGROUND / jmp nz, Ball_MonIsHiddenMessage`: a ball at a foe
--   in the middle of Fly or Dig is not thrown, not spent, and the turn is
--   not taken (ItemWasntUsedMessage writes wItemEffectSucceeded = 2).
--
--   `ld a, [wBattleMode] / and a / jmp z, Ball_ReplacePartyMonCaughtBall`:
--   a ball used from the field pack puts a party mon in it.  The mon must be
--   the player's own (CheckIfMonIsYourOT: the OT's name and ID; the
--   TRADED_AS_OT initial option is off by default), not in that ball already,
--   and the ball is spent.
Balls.HIDDEN_LINE = "The #mon can't\nbe seen!"
Balls.REPLACED_LINE = "Put %s in\nthe %s."
Balls.SAME_LINE = "Your #mon is in\nthat Ball already."
Balls.TRADED_LINE = "You can't change\nthe Ball a traded\v#mon is in."

-- Is `mon` the player's own (CheckIfMonIsYourOT)?
function Balls.isOwnOT(mon, player)
  if type(mon) ~= "table" or type(player) ~= "table" then return false end
  if mon.traded then return false end
  local ot = mon.otName or mon.ot
  if ot ~= nil and player.name ~= nil and ot ~= player.name then return false end
  if mon.otId ~= nil and player.id ~= nil and mon.otId ~= player.id then return false end
  return true
end

-- The ball a mon is in (CaughtData's), and the write.
function Balls.caughtBall(mon)
  if type(mon) ~= "table" then return nil end
  if type(mon.caught) == "table" and mon.caught.ball then return mon.caught.ball end
  return mon.caughtBall or "POKE_BALL"
end

function Balls.setCaughtBall(mon, ball)
  if type(mon.caught) == "table" then mon.caught.ball = ball end
  mon.caughtBall = ball
end

-- Ball_ReplacePartyMonCaughtBall on a chosen mon: { used, text }.
function Balls.replaceBall(mon, ball, ballName, player, line)
  line = line or function(text) return text end
  if type(mon) ~= "table" or mon.isEgg then return { used = false, text = line(Balls.SAME_LINE) } end
  if not Balls.isOwnOT(mon, player) then return { used = false, text = line(Balls.TRADED_LINE) } end
  if Balls.caughtBall(mon) == ball then return { used = false, text = line(Balls.SAME_LINE) } end
  Balls.setCaughtBall(mon, ball)
  local name = mon.nickname or mon.name or mon.species
  return { used = true, text = line(Balls.REPLACED_LINE):format(tostring(name), tostring(ballName or ball)) }
end

-- A ball at a foe in Fly or Dig, on the battle's `item.use` (phase 36,
-- PR 3; it wrapped BattleState.useItem before), the innermost of the cart's
-- refusals as the wrap was.
function Balls.refusesHidden(BattleState, self, itemId, line)
  local data = self and self.game and self.game.data or {}
  local def = data.items and data.items[itemId]
  local battle = self and self.battle
  if def and def.pocket == "BALL" and battle and battle.wild and not self.tutorial
      and BattleState.isVanished and BattleState.isVanished(battle.enemy) then
    self.message = line(Balls.hiddenLine or Balls.HIDDEN_LINE)
    self.messageTimer = 48
    self.phase = "resolving"
    return true
  end
  return false
end

function Balls.patchHidden(BattleState, line, mod)
  if not (mod and mod.hooks) then return end
  mod.hooks:wrap("item.use", function(nextFn, game, self, itemId, target, pack)
    if Balls.refusesHidden(BattleState, self, itemId, line) then return end
    return nextFn(game, self, itemId, target, pack)
  end, HookOrder.of("item.use", "Balls"))
end

function Balls.apply(mod, cache, Log)
  Balls.cache = cache
  Balls.patch(require("src.ui.gen2.BattleState"), require("src.battle.gen2.Catching"),
    require("src.battle.gen2.Mon"))
  -- "#mon" is how the ROM spells Pokemon ("Pokémon" once drawn).
  local function line(text) return (text:gsub("#mon", "Pokémon")) end
  -- Text_MonIsHiddenFromBall, from the ROM.
  local okT, romText = pcall(cache.data, cache, "rom_text")
  local hidden = okT and romText and romText.Text_MonIsHiddenFromBall
  if type(hidden) == "string" then Balls.hiddenLine = (hidden:gsub("{PROMPT}", ""):gsub("{DONE}", "")) end
  Balls.patchHidden(require("src.ui.gen2.BattleState"), line, mod)
  local Items = require(MODULE:match("^(.-)battle%.[^%.]+$") .. "Items")
  local effects = mod.content.item_effects
  local ballsAdded = 0
  for id, item in pairs(cache:data("items") or {}) do
    if type(item) == "table" and item.pocket == "BALL" and id ~= "PARK_BALL" then
      local engineId = Items.engineId(id)
      local record = {
        action = "ball", field = true, needsTarget = true,
        use = function(ctx)
          local mon = ctx.mon or ctx.target
          local game = mod.game
          local player = game and game.save and game.save.player
          return Balls.replaceBall(mon, engineId, item.name, player, line)
        end,
      }
      local exists = effects:get(engineId) ~= nil
      local ok = pcall(exists and effects.override or effects.register, effects, engineId, record)
      if ok then ballsAdded = ballsAdded + 1 end
    end
  end
  mod.events:on("game.ready", function() Balls.game = mod.game end)
  mod.events:on("battle.started", function() Balls.game = mod.game end)
  mod.hooks:wrap("catch.rate", function(nextFn, ball, mon, def, o)
    local battle = o and o.battle
    if not (battle and mon) then return nextFn(ball, mon, def, o) end
    return Balls.attempt(battle, ball, mon, def, o)
  end, HookOrder.of("catch.rate", "Balls"))
  if Log then
    Log.say("balls: Polished's capture (GetModifiedCaptureRate, the critical capture, four wobble checks)")
    Log.say("balls: refused at a foe in Fly or Dig; %d balls put a party mon in them from the pack", ballsAdded)
  end
  return true
end

return Balls
