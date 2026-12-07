-- Polished Crystal 3.2.3's held items in battle (PR 6a: the
-- passive ones and the move locks).
--
-- Every rule is read from Polished's code (tag v3.2.3); the routine is
-- named next to each.  Items are read by their held effect's name, the
-- way the cache carries it (`heldEffect`, `heldParameter`).
--
--   damage      BattleCommand_damagecalc's item arm (type, category and
--               Choice boosts, Metronome, Punching Glove, Life Orb, Assault
--               Vest), Expert Belt after the matchup, Eviolite in
--               damagestats                          (Rules.damage asks)
--   speed       GetSpeed: Quick Powder, Iron Ball, Choice Scarf
--                                                    (Rules.speed asks)
--   order       CheckMoveSpeed: Quick Claw and Lagging Tail
--                                                    (held_item.trigger)
--   locks       CheckUsableMove: Choice items, Assault Vest, Gorilla
--               Tactics          (Battle.moveDisabled, hasUsableMoves)
--   guards      Safety Goggles, Covert Cloak, Protective Pads and the
--               Punching Glove (contact), Clear Amulet
--   hits        Loaded Dice; King's Rock, Razor Fang and Stench
--
-- The reactive items (Focus Sash, Rocky Helmet, Life Orb's recoil, the
-- herbs...) are HeldItems2.lua (PR 6b), the berries PR 6c.
local Util = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Util")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BASE = MODULE:match("^(.-)[^%.]+$")
local Damage = require(BASE .. "Damage")
local Moves = require(BASE .. "Moves")
local A = require(BASE .. "Abilities")

local H = {}

H.state = {
  -- Species whose own entry lists an evolution (Eviolite).
  canEvolve = {},
  stats = { quickClaw = 0, laggingTail = 0, locked = 0, flinched = 0, guarded = 0, loadedDice = 0 },
}
local st = H.state

-- CheckMoveSpeed answers once per orderOf; the engine asks the player's
-- item, then the enemy's.
local PENDING = setmetatable({}, { __mode = "k" })

local alive = Util.alive
local function opponent(b, mon) return mon == b.player and b.enemy or b.player end
local function roll(b, n) return b:roller()(n) end
local function say(b, label, user, target, value)
  b:emit({ kind = "message", text = b:romText(label, user, target, value) })
end
local function category(id) return Moves.state.categories[id] or "status" end

-- GetUserItem: the held effect and its parameter.  (Unnerve only hides
-- berries: PR 6c.)
function H.held(b, mon)
  if not (b and mon and mon.item) then return nil, 0 end
  return b:heldEffect(mon, "check")
end

function H.itemName(b, mon)
  local def = mon and mon.item and b:itemDef(mon.item)
  return (def and def.name) or tostring(mon and mon.item)
end

-- --------------------------------------------------------------- damage
-- The attacker's item after the critical, the defender's Assault Vest,
-- Expert Belt after the matchup, Eviolite in damagestats.
--
-- `moveType` is the type after the AteAbilities; `boostType(param)` names
-- the type a HELD_TYPE_BOOST parameter stands for.  Returns { itemMods,
-- boosts (defense x1.5 more), expertBelt }.
function H.damage(b, user, target, def, moveId, moveType, boostType)
  local out = { itemMods = {}, boosts = 0, expertBelt = false }
  local function mul(n, d) out.itemMods[#out.itemMods + 1] = { n, d } end
  local cat = category(moveId)
  local physical, special = cat == "physical", cat == "special"
  local psystrike = def.effect == "EFFECT_PSYSTRIKE"
  local effect, param = H.held(b, user)
  if effect == "HELD_TYPE_BOOST" then
    if boostType(param) == moveType then mul(6, 5) end
  elseif effect == "HELD_CATEGORY_BOOST" then
    -- Muscle Band 0 (PHYSICAL), Wise Glasses 1 (SPECIAL).
    if (param == 0 and physical) or (param == 1 and special) then mul(11, 10) end
  elseif effect == "HELD_CHOICE" then
    -- ATTACK 0 (Band) on a physical move, SP_ATTACK 3 (Specs) on a
    -- special one; the Scarf (SPEED 2) is GetSpeed's.
    if (param == 0 and physical) or (param == 3 and special) then mul(3, 2) end
  elseif effect == "HELD_METRONOME" then
    -- (5 + n) / 5, n the consecutive uses before this one, up to 5.
    local n = b:volatile(user).cartMetronome or 0
    if n > 0 then mul(5 + n, 5) end
  elseif effect == "HELD_PUNCHING_GLOVE" then
    if A.PUNCHING_MOVES[moveId] then mul(11, 10) end
  elseif effect == "HELD_LIFE_ORB" then
    mul(13, 10)
  elseif effect == "HELD_EXPERT_BELT" then
    out.expertBelt = true
  end
  -- ApplySpecialDefenseDamageMod: special moves, not Psystrike.
  if special and not psystrike and H.held(b, target) == "HELD_ASSAULT_VEST" then mul(2, 3) end
  -- UnevolvedEviolite: the party mon's species (not a Transform's) has an
  -- evolution; every category.
  if target.item == "EVIOLITE" then
    local species = (b:volatile(target).preTransform or target).species
    if st.canEvolve[species] then out.boosts = out.boosts + 1 end
  end
  return out
end

-- ---------------------------------------------------------------- speed
-- GetSpeed's items, after ApplySpeedAbilities.
function H.speed(b, mon, v)
  local effect, param = H.held(b, mon)
  if effect == "HELD_QUICK_POWDER" then
    if Damage.validItem(mon.item, mon.species) then return v * 2 end
  elseif effect == "HELD_IRON_BALL" then
    return math.floor(v / 2)
  elseif effect == "HELD_CHOICE" and param == 2 then
    return math.floor(v * 3 / 2)
  end
  return v
end

-- ---------------------------------------------------------------- order
-- CheckMoveSpeed (priority tied): each side, the faster first, adds to d:
-- a Quick Claw that rolls under its parameter (out of 100) lets its
-- holder go first, with its line; a Lagging Tail gives the foe priority.
-- d > 0 is the player first, d < 0 the enemy, 0 the speed check.
local function fastestFirst(b)
  local p, e = b:effectiveSpeed(b.player), b:effectiveSpeed(b.enemy)
  if e > p or (e == p and roll(b, 2) == 1) then return { b.enemy, b.player } end
  return { b.player, b.enemy }
end

function H.moveOrder(b)
  local d = 0
  local function first(mon) if mon == b.player then d = d + 1 else d = d - 1 end end
  for _, mon in ipairs(fastestFirst(b)) do
    if alive(mon) then
      local effect, param = H.held(b, mon)
      if effect == "HELD_QUICK_CLAW" then
        if roll(b, 100) < (param or 0) then
          st.stats.quickClaw = st.stats.quickClaw + 1
          say(b, "BattleText_UserItemLetItMoveFirst", mon, opponent(b, mon), H.itemName(b, mon))
          first(mon)
        end
      elseif effect == "HELD_CUSTAP_BERRY" then
        -- The Custap Berry in a pinch (the berries, PR 6c).
        if H.custap and H.custap(b, mon) then first(mon) end
      elseif effect == "HELD_LAGGING_TAIL" then
        st.stats.laggingTail = st.stats.laggingTail + 1
        first(opponent(b, mon))
      end
    end
  end
  return d
end

-- The engine's orderOf asks `held_item.trigger` "priority" for the player,
-- then the enemy, and lets a HELD_QUICK_CLAW whose roll (out of 256)
-- passes go first: the side d names gets one with 256, the other none.
function H.priorityAnswer(b, mon)
  local d
  if mon == b.player or PENDING[b] == nil then
    d = H.moveOrder(b)
    PENDING[b] = d
  else
    d = PENDING[b]
  end
  if mon == b.enemy then PENDING[b] = nil end
  if (mon == b.player and d > 0) or (mon == b.enemy and d < 0) then return "HELD_QUICK_CLAW", 256 end
  return nil, 0
end

-- ---------------------------------------------------------------- locks
local function slotOf(mon, moveId)
  for i, move in ipairs(mon.moves or {}) do
    if move.id == moveId then return i end
  end
  return nil
end

-- SetChoiceLock: the slot of every move chosen, whatever the item (a
-- Choice item that arrives by Trick locks the move already chosen).  The
-- volatile area, which a switch clears, holds it.
function H.choose(b, mon, moveId)
  if not mon or not moveId or moveId == "STRUGGLE" then return end
  local slot = slotOf(mon, moveId)
  if slot then b:volatile(mon).cartChoiceSlot = slot end
end

-- CheckUsableMove's item and ability arms: why a move cannot be picked
-- ("choice", "vest", "gorilla"), or nil.
function H.lockOf(b, mon, moveId)
  if not mon or not moveId then return nil end
  local effect = H.held(b, mon)
  local slot = b:volatile(mon).cartChoiceSlot
  local locked = slot ~= nil and slotOf(mon, moveId) ~= slot
  if locked and effect == "HELD_CHOICE" then return "choice" end
  if effect == "HELD_ASSAULT_VEST" and category(moveId) == "status" then return "vest" end
  if locked and A.get(b, mon) == "GORILLA_TACTICS" then return "gorilla" end
  return nil
end

-- -------------------------------------------------------------- flinch
-- BattleCommand_posthiteffects' .flinch_up: Stench (10) or a
-- HELD_FLINCH_UP item (its parameter), out of 100, twice with Serene
-- Grace; not through Shield Dust, not on a move that flinches already,
-- not on a fainted target.
function H.flinch(b, ctx)
  local attacker, defender, def = ctx.attacker, ctx.defender, ctx.def
  if not defender or attacker == defender or (ctx.dealt or 0) <= 0 then return end
  if not alive(defender) or (b:volatile(defender).substitute or 0) > 0 then return end
  local chance
  -- A move's own flinch chance (the fangs, Moves.MOVE_FLINCH) is the one
  -- roll: the King's Rock and Stench do not add another.  Sheer Force takes
  -- it away with the move's status chance.
  local own = ctx.moveId and Moves.MOVE_FLINCH[ctx.moveId]
  if own then
    if A.sheerForce(b, attacker, def) then return end
    chance = own
  elseif A.get(b, attacker) == "STENCH" then
    chance = 10
  else
    local effect, param = H.held(b, attacker)
    if effect == "HELD_FLINCH_UP" then chance = param or 0 end
  end
  if not chance then return end
  if A.against(b, attacker, defender) == "SHIELD_DUST" then return end
  if b:moveScriptHas(def.effect, "flinchtarget") then return end
  if A.get(b, attacker) == "SERENE_GRACE" then chance = chance * 2 end
  if roll(b, 100) < chance then
    st.stats.flinched = st.stats.flinched + 1
    b:flinch(defender, true)
  end
end

-- IncreaseMetronomeCount (DoMove): the same move as last time counts one
-- more (up to 5), another starts over; Struggle starts over without
-- becoming the last move; the second turn of a charge does not count.
function H.countUse(b, mon, moveId)
  local v = b:volatile(mon)
  if v.chargeMove and v.chargeMove == moveId then return end
  if moveId == "STRUGGLE" then
    v.cartMetronome = 0
  elseif v.cartLastMove == moveId then
    v.cartMetronome = math.min(5, (v.cartMetronome or 0) + 1)
  else
    v.cartLastMove, v.cartMetronome = moveId, 0
  end
end

-- --------------------------------------------------------------- patches
function H.patch(Battle, Effects)
  -- The move the side chose this turn (canAct is asked with it, ahead of
  -- the move: ParsePlayerAction and ParseEnemyAction's SetChoiceLock).
  local canAct = Patch.original(Battle, "canAct")
  Patch.wrap(Battle, "canAct", function(self, mon, moveId)
    H.choose(self, mon, moveId)
    return canAct(self, mon, moveId)
  end)

  -- The menu, the AI's pool and Struggle read the locks; inside a move
  -- (Sleep Talk's pick) only Disable counts, as in Polished.
  local moveDisabled = Patch.original(Battle, "moveDisabled")
  Patch.wrap(Battle, "moveDisabled", function(self, mon, moveId)
    if moveDisabled(self, mon, moveId) then return true end
    if #A.state.stack > 0 then return false end
    if H.lockOf(self, mon, moveId) then
      st.stats.locked = st.stats.locked + 1
      return true
    end
    return false
  end)
  Patch.replace(Battle, "hasUsableMoves", function(self, mon)
    for _, move in ipairs((mon and mon.moves) or {}) do
      if (move.pp or 0) > 0 and not self:moveDisabled(mon, move.id) then return true end
    end
    return false
  end)

  -- The outermost move: the Metronome item's count.
  local useMove = Patch.original(Battle, "useMove")
  Patch.wrap(Battle, "useMove", function(self, attacker, defender, moveId)
    if #A.state.stack == 0 and attacker and moveId then H.countUse(self, attacker, moveId) end
    return useMove(self, attacker, defender, moveId)
  end)

  -- BattleCommand_effectchance: the Covert Cloak, like Shield Dust (not
  -- on the user's own boosts).
  local effectChanceFailed = Patch.original(Battle, "effectChanceFailed")
  Patch.wrap(Battle, "effectChanceFailed", function(self, def, defender)
    local ctx = A.state.stack[#A.state.stack]
    local attacker = ctx and ctx.attacker
    if attacker and attacker ~= defender and H.held(self, defender) == "HELD_COVERT_CLOAK" then
      local onHit = Effects.STAT_CHANGES_ON_HIT[def.effect]
      if not (onHit and onHit[3] == "self") then
        st.stats.guarded = st.stats.guarded + 1
        return true
      end
    end
    return effectChanceFailed(self, def, defender)
  end)

  -- FarChangeStat's .check_item: after Mist and the guarding abilities,
  -- the Clear Amulet refuses a drop the foe causes.
  local againstMist = Patch.original(Battle, "changeStageAgainstMist")
  Patch.wrap(Battle, "changeStageAgainstMist", function(self, attacker, target, stat, n)
    if attacker and attacker ~= target and alive(target) and H.held(self, target) == "HELD_CLEAR_AMULET" then
      local theirs = A.against(self, attacker, target)
      local drop = (theirs == "CONTRARY" and -(n or 0)) or (n or 0)
      local guard = A.STAT_GUARD[theirs]
      if drop < 0 and not self:volatile(target).mist and not self:statDropBlocked(target)
          and not (guard == true or guard == stat) then
        st.stats.guarded = st.stats.guarded + 1
        say(self, "ProtectedByItemText", attacker, target, H.itemName(self, target))
        return false
      end
    end
    return againstMist(self, attacker, target, stat, n)
  end)

  -- Loaded Dice: 4 or 5 hits (BattleRandom and 1, plus 4) after Skill Link.
  local hitCount = Patch.original(Effects, "hitCount")
  Patch.wrap(Effects, "hitCount", function(effect, random)
    local ctx = A.state.stack[#A.state.stack]
    if effect == "EFFECT_MULTI_HIT" and ctx and ctx.battle and A.get(ctx.battle, ctx.attacker) ~= "SKILL_LINK"
        and H.held(ctx.battle, ctx.attacker) == "HELD_LOADED_DICE" then
      st.stats.loadedDice = st.stats.loadedDice + 1
      return 4 + (random or function(n) return math.random(0, n - 1) end)(2)
    end
    return hitCount(effect, random)
  end)
end

local function hooks()
  local h = Moves.hooks
  -- _CheckTypeMatchup: Safety Goggles make the powders miss, ahead of the
  -- Grass types.
  local statusMatchup = h.statusMatchup
  h.statusMatchup = function(b, mon, moveId, source)
    if A.POWDER_MOVES[moveId] and H.held(b, mon) == "HELD_SAFETY_GOGGLES" then return "immune" end
    if statusMatchup then return statusMatchup(b, mon, moveId, source) end
    return "none"
  end
  -- HandleWeather: no hail or sandstorm damage with Safety Goggles.
  local weatherHurts = Patch.original(h, "weatherHurts")
  Patch.wrap(h, "weatherHurts", function(b, mon, weather)
    if H.held(b, mon) == "HELD_SAFETY_GOGGLES" then return false end
    return weatherHurts(b, mon, weather)
  end)
  -- _CheckContactMove: Protective Pads, and the Punching Glove on a
  -- punching move.
  h.contactBlocked = function(b, mon, moveId)
    local effect = H.held(b, mon)
    if effect == "HELD_PROTECTIVE_PADS" then return true end
    return effect == "HELD_PUNCHING_GLOVE" and A.PUNCHING_MOVES[moveId] == true
  end
  -- After the move: the hit items of PR 6b (H.posthit: the Air Balloon,
  -- the Rocky Helmet), then the flinch items.
  local hit = A.ext.hit
  A.ext.hit = function(b, ctx)
    if hit then hit(b, ctx) end
    if H.posthit then H.posthit(b, ctx) end
    H.flinch(b, ctx)
  end
end

function H.apply(mod, cache, Log)
  for id, mon in pairs(cache:data("pokemon") or {}) do
    if type(mon) == "table" and type(mon.evolutions) == "table" and #mon.evolutions > 0 then
      st.canEvolve[id] = true
    end
  end
  hooks()
  H.patch(require("src.battle.gen2.Battle"), require("src.battle.gen2.Effects"))
  mod.hooks:wrap("held_item.trigger", function(nextFn, c)
    if c.trigger == "priority" and c.battle and c.mon then return H.priorityAnswer(c.battle, c.mon) end
    return nextFn(c)
  end, HookOrder.of("held_item.trigger", "HeldItems"))
  if Log then Log.say("held items: damage, speed, Quick Claw, the locks and the guards on") end
end

return H
