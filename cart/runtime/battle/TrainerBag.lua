-- The trainer's items follow the team's level.
--
-- A trainer class carries up to two bag items (the TRNATTR_ITEM slots of
-- data/trainers/attributes.asm) that AI_TryItem reaches for, and some rows
-- hold an Oran Berry.  Both belong to the class, not to the battle: Silver
-- healed with a Super Potion at level 49, Proton with a Hyper Potion at
-- level 14, and a team LEVEL SCALING raised to 50 still drank a Potion.
-- In every trainer battle (AI and difficulty plan, PR 4; every DIFFICULTY):
--
--   * The healing potions are the tier of the team's highest level, up or
--     down: a Potion under 20, a Super Potion from 20, a Hyper Potion from
--     40, a Max Potion from 55, a Full Restore from 60 (the cart's own
--     rivals, rivals/Cap.lua and Laser.lua, follow the same steps).  The
--     Elite Four, Lance, Red, Leaf and Blue keep their rows (TrainerBag.KEEP).
--     Full Heal, the X items, Dire Hit and Guard Spec stay.
--   * On Hard and Ultra a boss with an empty bag (Lyra, Prof. Elm) carries
--     one potion of its tier (AiSharp's full bag makes it two).
--   * The lab's day battles carry no bag at all, on every DIFFICULTY:
--     Lyra's in Elm's lab and Silver's in Cherrygrove (TrainerBag.EMPTY,
--     gpicart's playtest, 2026-12-08).
--   * An Oran Berry becomes a Sitrus Berry from level 30.
--   * An Eviolite on a Pokemon that no longer evolves (LEVEL SCALING
--     evolved it, or the row put it there) becomes Leftovers from three
--     badges, else a Sitrus Berry.
--   * A Choice item with a status move in the set becomes a Life Orb, an
--     Assault Vest Leftovers (Giovanni's Dugtrio with Toxic).
--
-- Mechanism: the `battle.started` event, on the battle core's
-- `trainer.items` (a fresh copy per battle: World:startScriptedBattle via
-- Trainers.lookup) and the enemy party's held items.

local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."

local TrainerBag = {}

-- The potions, weakest first (the engine's ids).
TrainerBag.TIERS = { "POTION", "SUPER_POTION", "HYPER_POTION", "MAX_POTION", "FULL_RESTORE" }
local RANK = {}
for i, id in ipairs(TrainerBag.TIERS) do RANK[id] = i end
TrainerBag.RANK = RANK

-- The lowest level of each tier: the team's highest level picks the row.
TrainerBag.BANDS = {
  { level = 60, item = "FULL_RESTORE" },
  { level = 55, item = "MAX_POTION" },
  { level = 40, item = "HYPER_POTION" },
  { level = 20, item = "SUPER_POTION" },
}

-- An Oran Berry (engine BERRY) becomes a Sitrus Berry (engine GOLD_BERRY)
-- from this level.
TrainerBag.SITRUS_LEVEL = 30
TrainerBag.ORAN, TrainerBag.SITRUS = "BERRY", "GOLD_BERRY"
TrainerBag.EVIOLITE, TrainerBag.LEFTOVERS = "EVIOLITE", "LEFTOVERS"
-- The items that lock or forbid status moves, and what they become.
TrainerBag.ATTACKS_ONLY = { CHOICE_BAND = "LIFE_ORB", CHOICE_SPECS = "LIFE_ORB", CHOICE_SCARF = "LIFE_ORB",
  ASSAULT_VEST = "LEFTOVERS" }
-- An Eviolite's replacement is Leftovers from this many badges.
TrainerBag.LEFTOVERS_FROM = 3

-- The classes whose bag is their own row, whatever the level.
TrainerBag.KEEP = { WILL = true, KOGA = true, BRUNO = true, KAREN = true, CHAMPION = true, RED = true,
  LEAF = true, BLUE = true }

local function classOfAny(trainer) return trainer.classId or trainer.class end

-- The battles with no bag: a class whole, or one party by its id.
TrainerBag.EMPTY = {
  classes = { RIVAL0 = true },
  members = { LYRA1_1 = true, LYRA1_2 = true, LYRA1_3 = true, CAP_1 = true },
}

function TrainerBag.empty(trainer)
  if type(trainer) ~= "table" then return false end
  return TrainerBag.EMPTY.classes[classOfAny(trainer)] == true or TrainerBag.EMPTY.members[trainer.memberId] == true
end

TrainerBag.state = { stats = { bags = 0, potions = 0, berries = 0, eviolites = 0, given = 0 } }

-- The least potion a team topping out at `level` carries above a Potion,
-- or nil.
function TrainerBag.floorFor(level)
  level = tonumber(level) or 0
  for _, band in ipairs(TrainerBag.BANDS) do
    if level >= band.level then return band.item end
  end
  return nil
end

-- The potion of a team topping out at `level`.
function TrainerBag.tierFor(level)
  return TrainerBag.floorFor(level) or "POTION"
end

-- `id` lifted to at least `floor` (a potion only).
function TrainerBag.lift(id, floor)
  local have, want = RANK[id], floor and RANK[floor]
  if not have or not want or have >= want then return id end
  return floor
end

-- `id` set to the tier, up or down (a potion only).
function TrainerBag.fit(id, tier)
  if not RANK[id] or not RANK[tier] then return id end
  return tier
end

local function topLevel(party)
  local top = 0
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" then top = math.max(top, tonumber(mon.level) or 0) end
  end
  return top
end

local function classOf(trainer)
  return trainer.classId or trainer.class
end

-- Does a species still evolve?  Unknown species: yes (left alone).
local function evolves(data, species)
  local def = data and data.pokemon and data.pokemon[species]
  if type(def) ~= "table" then return true end
  return type(def.evolutions) == "table" and #def.evolutions > 0
end

-- Does the set carry a status move?  Unknown moves: no.
local function hasStatus(data, mon)
  local defs = data and data.moves
  if type(defs) ~= "table" then return false end
  for _, m in ipairs(mon.moves or {}) do
    local def = defs[type(m) == "table" and m.id or m]
    if type(def) == "table" and (def.power or 0) <= 0 then return true end
  end
  return false
end

-- The player's badges, Johto's and Kanto's.
function TrainerBag.badges(save)
  local player = type(save) == "table" and save.player or nil
  local n = 0
  for _, set in ipairs({ player and player.badges, player and player.kantoBadges }) do
    for _, has in pairs(set or {}) do if has then n = n + 1 end end
  end
  return n
end

-- One Pokemon's held item: the Oran Berry, the Eviolite, the Choice item
-- or Assault Vest.  Answers true when it changed.
function TrainerBag.held(data, mon, badges)
  local st = TrainerBag.state.stats
  if mon.item == TrainerBag.ORAN and (tonumber(mon.level) or 0) >= TrainerBag.SITRUS_LEVEL then
    mon.item = TrainerBag.SITRUS
    st.berries = st.berries + 1
  elseif mon.item == TrainerBag.EVIOLITE and not evolves(data, mon.species) then
    mon.item = badges >= TrainerBag.LEFTOVERS_FROM and TrainerBag.LEFTOVERS or TrainerBag.SITRUS
    st.eviolites = st.eviolites + 1
  elseif TrainerBag.ATTACKS_ONLY[mon.item] and hasStatus(data, mon) then
    mon.item = TrainerBag.ATTACKS_ONLY[mon.item]
    st.choices = (st.choices or 0) + 1
  else
    return false
  end
  return true
end

-- Every Pokemon's held item (TrainerBag.held): answers how many changed.
local function heldPass(data, party, badges)
  local n = 0
  for _, mon in ipairs(party) do
    if type(mon) == "table" and TrainerBag.held(data, mon, badges) then n = n + 1 end
  end
  return n
end

-- A battle with no bag (TrainerBag.empty): the bag emptied, answers how
-- many items went; nil for any other battle.
local function emptyBag(trainer, st)
  if not TrainerBag.empty(trainer) then return nil end
  local n = type(trainer.items) == "table" and #trainer.items or 0
  if n > 0 then st.emptied = (st.emptied or 0) + 1 end
  trainer.items = {}
  return n
end

-- The pass on a battle core.  `env` (optional): hard (Hard or Ultra),
-- boss (a boss battle), badges.  Answers how many items changed.
function TrainerBag.apply(b, env)
  if type(b) ~= "table" or b.wild or b.link or b.linkBattle then return 0 end
  local trainer = b.trainer
  if type(trainer) ~= "table" or trainer.prebuilt or b.inBattleTowerBattle then return 0 end
  local party = b.enemyParty or trainer.party
  if type(party) ~= "table" then return 0 end
  env = env or {}
  local st = TrainerBag.state.stats
  local tier = TrainerBag.tierFor(topLevel(party))
  local emptied = emptyBag(trainer, st)
  local changed = emptied or 0
  if not emptied and not TrainerBag.KEEP[classOf(trainer)] then
    if type(trainer.items) ~= "table" then trainer.items = {} end
    for i, id in ipairs(trainer.items) do
      local fitted = TrainerBag.fit(id, tier)
      if fitted ~= id then
        trainer.items[i] = fitted
        changed = changed + 1
        st.potions = st.potions + 1
      end
    end
    -- A boss with nothing to drink on Hard: one potion of its tier.  Only
    -- once: a second battle.started finds it.
    if env.hard and env.boss and #trainer.items == 0 and not trainer.cartBagGiven then
      trainer.items[1] = tier
      trainer.cartBagGiven = true
      changed = changed + 1
      st.given = st.given + 1
    end
  end
  changed = changed + heldPass(b.data, party, tonumber(env.badges) or 0)
  if changed > 0 then st.bags = st.bags + 1 end
  return changed
end

-- The battle core of a `battle.started` payload (the screen carries it as
-- `.battle`).
function TrainerBag.coreOf(payload)
  local b = payload and payload.battle
  if type(b) ~= "table" then return nil end
  if type(b.battle) == "table" then return b.battle end
  return b
end

-- The env of a battle core: the difficulty from the Options, the boss from
-- AiSharp's reading (Identity's trainers, Scaling.isBoss).
function TrainerBag.envOf(b, Options)
  local save = b and b.save
  local difficulty = Options and save and Options.get(save, "difficulty") or "normal"
  local boss = false
  if difficulty == "hard" or difficulty == "ultra" then
    local ok, AiSharp = pcall(require, BASE .. "AiSharp")
    if ok and AiSharp and AiSharp.isBoss then
      local okB, isBoss = pcall(AiSharp.isBoss, b)
      boss = okB and isBoss == true
    end
  end
  return { hard = difficulty == "hard" or difficulty == "ultra", boss = boss, badges = TrainerBag.badges(save) }
end

function TrainerBag.install(mod, Log, Options)
  if TrainerBag.state.installed then return end
  TrainerBag.state.installed = true
  mod.events:on("battle.started", function(p)
    local b = TrainerBag.coreOf(p)
    -- The engine emits battle.started twice for one battle on Gen 2
    -- (MetCounter.lua): every step is idempotent, so the second does nothing.
    if b then TrainerBag.apply(b, TrainerBag.envOf(b, Options)) end
  end)
  if Log then Log.say("battle: a trainer's potions, Oran Berries and Eviolites follow the team's level") end
end

return TrainerBag
