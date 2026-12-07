-- Alphas and legendaries with an AI (ai-wild plan, PR 3).
--
-- A wild battle has no trainer, so the engine's Ai.flagsOf answers 0 and
-- the wild Pokemon picks a random move (Battle:vanillaEnemyMove).  Two
-- kinds of wild battle get an AI word here instead:
--
--   * the daily alpha (Alpha.lua, under EXTRAS), on every difficulty: it
--     is the cart's own, with every DV at 15, its hidden ability and an
--     item, and a random move wasted all that;
--   * the static one-off battles, met through a script's `loadwildmon` +
--     `startbattle` on a species of WildAi.STATICS (Polished's legendaries,
--     the Red Gyarados, Sudowoodo, Snorlax), on Hard and Ultra only, so
--     Normal stays Polished's.
--
-- Roamers (the engine's roam roll, never `loadwildmon`), grass, water,
-- rod, tree and rock encounters, the honey tree, the grottoes and the
-- house's dummy never get one.
--
-- The word is Polished's Basic, Types, Smart, Status and Aggressive, plus
-- the badge layers a trainer gets (Ai.withBadges).  On Hard and Ultra
-- AiSharp.active answers true for these battles, so the lethal layer and
-- the smart branches of the roll sites apply too (a wild Pokemon has no
-- switch and no bag: those paths stop at `b.wild` before they read them).
--
-- A wild AI never picks Explosion, Self-Destruct, Memento, Roar, Whirlwind
-- or Teleport while another move is usable: the first three take the
-- catch away from the player, the last three end the battle.  The WILD
-- layer dismisses them (+80, AI_Basic's own "never"); a Pokemon whose only
-- moves are those still acts.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local WildAi = {}

WildAi.STATICS = {
  ARTICUNO = true, ZAPDOS = true, MOLTRES = true, MEWTWO = true, MEW = true,
  RAIKOU = true, ENTEI = true, SUICUNE = true, LUGIA = true, HO_OH = true, CELEBI = true,
  GYARADOS = true, SUDOWOODO = true, SNORLAX = true,
}

WildAi.LAYERS = { "BASIC", "TYPES", "SMART", "STATUS", "AGGRESSIVE" }

WildAi.AVOID_EFFECTS = { EFFECT_EXPLOSION = true, EFFECT_SELFDESTRUCT = true, EFFECT_MEMENTO = true,
  EFFECT_ROAR = true, EFFECT_TELEPORT = true }
WildAi.AVOID_MOVES = { EXPLOSION = true, SELFDESTRUCT = true, SELF_DESTRUCT = true, MEMENTO = true,
  ROAR = true, WHIRLWIND = true, TELEPORT = true }
WildAi.DISMISS = 80

WildAi.state = { pending = nil, Options = nil, alphaMon = nil, stats = { alphas = 0, statics = 0 } }
local st = WildAi.state

local function hard(save)
  local Options = st.Options
  local d = Options and Options.get(save, "difficulty") or "normal"
  return d == "hard" or d == "ultra"
end

-- "alpha", "static" or nil for a battle.  `alphaMon` is the alpha's mon
-- when one is out (Alpha.state.battle); `pending` the species a script's
-- `loadwildmon` named before this battle.
function WildAi.kind(b, alphaMon, pending)
  if type(b) ~= "table" or not b.wild or b.trainer then return nil end
  if b.cartWildAi ~= nil then return b.cartWildAi or nil end
  local enemy = b.enemy
  local kind = false
  if enemy and alphaMon and enemy == alphaMon then
    kind = "alpha"
  elseif enemy and pending and WildAi.STATICS[enemy.species] and hard(b.save) then
    kind = "static"
  end
  b.cartWildAi = kind
  return kind or nil
end

-- The battle's mark as already decided (battle.started), or nil.
function WildAi.marked(b)
  return type(b) == "table" and b.wild and b.cartWildAi or nil
end

-- The flag word for a marked battle.
function WildAi.flags(Ai, b)
  if not WildAi.marked(b) then return nil end
  local EngineAi = require("src.battle.gen2.Ai")
  local flags = 0
  for _, name in ipairs(WildAi.LAYERS) do flags = flags + EngineAi.FLAGS[name] end
  return Ai.withBadges(flags, Ai.badges(b.save))
end

function WildAi.avoided(def, id)
  if WildAi.AVOID_MOVES[id] then return true end
  return def ~= nil and WildAi.AVOID_EFFECTS[def.effect] == true
end

-- The WILD layer's record: no flag, so it runs wherever an AI runs; a
-- no-op outside a marked wild battle.
function WildAi.record(Ai)
  return { kind = "layer",
    score = function(view, def, score)
      local b = Ai.state.battle
      if not WildAi.marked(b) then return score end
      local move = view and view.move
      local id = move and move.id
      def = def or (id and b.moveDef and b:moveDef(id))
      if WildAi.avoided(def, id) then return score + WildAi.DISMISS end
      return score
    end }
end

function WildAi.install(Ai, Options)
  st.Options = Options or st.Options
  Ai.wild = function(b) return WildAi.flags(Ai, b) end
end

function WildAi.apply(mod, Ai, Options, Log)
  WildAi.install(Ai, Options)
  local registry = mod.content and mod.content.ai_classes
  if registry then
    local exists = registry.get and registry:get("WILD") ~= nil
    local ok, err = pcall(exists and registry.override or registry.register, registry, "WILD",
      WildAi.record(Ai))
    if not ok and Log then Log.say("ai: WILD refused: %s", tostring(err)) end
  end
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    if op == "loadwildmon" then
      st.pending = true
    elseif op == "randomwildmon" or op == "loadtrainer" or op == "loadtemptrainer" then
      st.pending = nil
    end
    return nextFn(ctx, op, args, cmd)
  end, HookOrder.of("script.command", "WildAi"))
  mod.events:on("battle.started", function(p)
    local b = p and p.battle
    if not (b and b.wild) then return end
    local okA, Alpha = pcall(require, BASE:gsub("battle%.$", "") .. "Alpha")
    local alphaMon = okA and type(Alpha) == "table" and Alpha.state and Alpha.state.battle or nil
    local kind = WildAi.kind(b, alphaMon, st.pending)
    st.pending = nil
    if kind == "alpha" then st.stats.alphas = st.stats.alphas + 1
    elseif kind == "static" then st.stats.statics = st.stats.statics + 1 end
    if kind and Log then Log.say("ai: wild %s %s with an AI", kind, tostring(b.enemy and b.enemy.species)) end
  end)
  mod.events:on("battle.ended", function() st.pending = nil end)
  if Log then Log.say("ai: wild AI for the alpha (always) and %d statics (Hard and Ultra)",
    (function() local n = 0 for _ in pairs(WildAi.STATICS) do n = n + 1 end return n end)()) end
end

return WildAi
