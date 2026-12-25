-- Held items for every Pokemon of an ordinary trainer on DIFFICULTY Hard
-- and Ultra.
--
-- None of this is Polished's: Polished 3.3.0's rows stand (a row with an
-- item keeps it), and a Pokemon its row left bare gets one by rule.  The
-- rule reads the Pokemon as it will fight (its final species, level and
-- moves, after LEVEL SCALING and the movesets of PR 4) and picks from a
-- repertoire that grows with the player's badges (Johto's and Kanto's
-- counted together):
--
--   1-2  the berries (Oran, Sitrus, Lum, Chesto), Quick Claw, the type
--        items (Charcoal, Mystic Water... Silk Scarf, Fairy Feather)
--   3-5  Leftovers, Eviolite, Muscle Band, Wise Glasses, Shell Bell
--   6-8  the Choice items, Life Orb, Focus Sash, Rocky Helmet, Expert Belt,
--        Assault Vest
--   9+   the species items (Light Ball, Thick Club, Metal Powder, Leek)
--
-- (The plan's type-resisting berries are not in Polished 3.3.0: none is
-- handed out.)  The luck items are out (AI and difficulty plan, PR 4):
-- Focus Band, BrightPowder and King's Rock are never handed out, and Quick
-- Claw only with one or two badges.
--
-- An item has to fit the set (Items.fits): a Choice item or an Assault
-- Vest only on four attacks, Muscle Band and Wise Glasses only with two
-- attacks of their side, Eviolite only on a species that still evolves.
-- The bosses' hand-picked items go through the same check (Bosses.team,
-- Items.refit).
--
-- The role (Items.role) says which of the repertoire fits; a hash of the
-- class, the trainer and the slot picks among the candidates, so the same
-- trainer always holds the same items.  Within a team no item repeats but
-- the berries and the type items.
local Items = {}

Items.TIERS = { 1, 3, 6, 9 }

-- The repertoire: item -> { badges, held effect (for the served-effects
-- test), kind }.  kind "free" may repeat within a team.
Items.REPERTOIRE = {
  ORAN_BERRY = { 1, "HELD_BERRY", "free" },
  SITRUS_BERRY = { 1, "HELD_BERRY", "free" },
  LUM_BERRY = { 1, "HELD_HEAL_STATUS", "free" },
  CHESTO_BERRY = { 1, "HELD_HEAL_STATUS", "free" },
  QUICK_CLAW = { 1, "HELD_QUICK_CLAW" },
  SILK_SCARF = { 1, "HELD_TYPE_BOOST", "free" },
  BLACK_BELT = { 1, "HELD_TYPE_BOOST", "free" },
  SHARP_BEAK = { 1, "HELD_TYPE_BOOST", "free" },
  POISON_BARB = { 1, "HELD_TYPE_BOOST", "free" },
  SOFT_SAND = { 1, "HELD_TYPE_BOOST", "free" },
  HARD_STONE = { 1, "HELD_TYPE_BOOST", "free" },
  SILVERPOWDER = { 1, "HELD_TYPE_BOOST", "free" },
  SPELL_TAG = { 1, "HELD_TYPE_BOOST", "free" },
  METAL_COAT = { 1, "HELD_TYPE_BOOST", "free" },
  CHARCOAL = { 1, "HELD_TYPE_BOOST", "free" },
  MYSTIC_WATER = { 1, "HELD_TYPE_BOOST", "free" },
  MIRACLE_SEED = { 1, "HELD_TYPE_BOOST", "free" },
  MAGNET = { 1, "HELD_TYPE_BOOST", "free" },
  TWISTEDSPOON = { 1, "HELD_TYPE_BOOST", "free" },
  NEVERMELTICE = { 1, "HELD_TYPE_BOOST", "free" },
  DRAGON_FANG = { 1, "HELD_TYPE_BOOST", "free" },
  BLACKGLASSES = { 1, "HELD_TYPE_BOOST", "free" },
  FAIRYFEATHER = { 1, "HELD_TYPE_BOOST", "free" },
  LEFTOVERS = { 3, "HELD_LEFTOVERS" },
  EVIOLITE = { 3, "HELD_EVIOLITE" },
  MUSCLE_BAND = { 3, "HELD_CATEGORY_BOOST" },
  WISE_GLASSES = { 3, "HELD_CATEGORY_BOOST" },
  SHELL_BELL = { 3, "HELD_SHELL_BELL" },
  CHOICE_BAND = { 6, "HELD_CHOICE" },
  CHOICE_SPECS = { 6, "HELD_CHOICE" },
  CHOICE_SCARF = { 6, "HELD_CHOICE" },
  LIFE_ORB = { 6, "HELD_LIFE_ORB" },
  FOCUS_SASH = { 6, "HELD_FOCUS_SASH" },
  ROCKY_HELMET = { 6, "HELD_ROCKY_HELMET" },
  EXPERT_BELT = { 6, "HELD_EXPERT_BELT" },
  ASSAULT_VEST = { 6, "HELD_ASSAULT_VEST" },
  LIGHT_BALL = { 9, "HELD_OTHER" },
  THICK_CLUB = { 9, "HELD_OTHER" },
  METAL_POWDER = { 9, "HELD_METAL_POWDER" },
  LEEK = { 9, "HELD_OTHER" },
}

-- The type items by the move's type (the engine's and the cache's names).
Items.TYPE_ITEM = {
  NORMAL = "SILK_SCARF", FIGHTING = "BLACK_BELT", FLYING = "SHARP_BEAK", POISON = "POISON_BARB",
  GROUND = "SOFT_SAND", ROCK = "HARD_STONE", BUG = "SILVERPOWDER", GHOST = "SPELL_TAG",
  STEEL = "METAL_COAT", FIRE = "CHARCOAL", WATER = "MYSTIC_WATER", GRASS = "MIRACLE_SEED",
  ELECTRIC = "MAGNET", PSYCHIC = "TWISTEDSPOON", PSYCHIC_TYPE = "TWISTEDSPOON", ICE = "NEVERMELTICE",
  DRAGON = "DRAGON_FANG", DARK = "BLACKGLASSES", FAIRY = "FAIRYFEATHER",
}

-- The species items.
Items.SPECIES_ITEM = {
  PIKACHU = "LIGHT_BALL", CUBONE = "THICK_CLUB", MAROWAK = "THICK_CLUB", DITTO = "METAL_POWDER",
  FARFETCH_D = "LEEK", SIRFETCH_D = "LEEK",
}

-- The set-up moves' effects (the role "setup").
Items.SETUP_EFFECTS = {
  EFFECT_ATTACK_UP_2 = true, EFFECT_SP_ATK_UP_2 = true, EFFECT_BULK_UP = true, EFFECT_CALM_MIND = true,
  EFFECT_DRAGON_DANCE = true, EFFECT_GROWTH = true, EFFECT_HONE_CLAWS = true, EFFECT_SHELL_SMASH = true,
  EFFECT_BELLY_DRUM = true, EFFECT_SPEED_UP_2 = true, EFFECT_CURSE = true,
}

local function isStatus(def) return def and ((def.power or 0) <= 0) end

-- The Pokemon's moves as definitions.  `moveDef(id)`.
local function moveDefs(mon, moveDef)
  local out = {}
  for _, m in ipairs(mon.moves or {}) do
    local id = type(m) == "table" and m.id or m
    local def = id and moveDef(id)
    if def then out[#out + 1] = { id = id, def = def } end
  end
  return out
end

local function hasType(types, t)
  for _, x in ipairs(types or {}) do
    if x == t or (t == "PSYCHIC" and x == "PSYCHIC_TYPE") or (t == "PSYCHIC_TYPE" and x == "PSYCHIC") then
      return true
    end
  end
  return false
end

-- What the Pokemon is for.  A set Sets.team chose carries its archetype
-- (sweeper -> setup, fast -> the attacker of its side, wall -> wall,
-- disruptor -> support) and its side; otherwise, from its species and
-- moves:
--   nfe               a species that still evolves (Eviolite first, then
--                     the candidates of what it does, facts.role)
--   setup             a set-up move in its set
--   support           two or more status moves (no set-up)
--   sweeper_physical / sweeper_special
--                     three or four attacks, by the better attack stat
--   wall              the rest
-- Also answers the facts the pick reads: attacks, the better side, the
-- best STAB type, fast and frail, Rest.
function Items.role(mon, species, moveDef)
  local base = (species and species.baseStats) or {}
  local types = (species and species.types) or mon.types or {}
  local facts = { attacks = 0, statuses = 0, setup = false, rest = false, physicalAttacks = 0,
    specialAttacks = 0 }
  local bestStab, bestStabValue = nil, -1
  for _, m in ipairs(moveDefs(mon, moveDef)) do
    local def = m.def
    if isStatus(def) then
      facts.statuses = facts.statuses + 1
      if Items.SETUP_EFFECTS[def.effect] then facts.setup = true end
      if m.id == "REST" then facts.rest = true end
    else
      facts.attacks = facts.attacks + 1
      local category = tostring(def.category or ""):upper()
      if category == "PHYSICAL" then
        facts.physicalAttacks = facts.physicalAttacks + 1
      elseif category == "SPECIAL" then
        facts.specialAttacks = facts.specialAttacks + 1
      end
      if hasType(types, def.type) then
        local value = (def.power or 0) * ((def.accuracy or 100) > 0 and (def.accuracy or 100) or 100)
        if value > bestStabValue then bestStab, bestStabValue = def.type, value end
      end
    end
  end
  facts.stabType = bestStab
  facts.physical = (base.attack or 0) >= (base.specialAttack or 0)
  -- A row with its own moves fights on the side most of its attacks use
  -- (Blanche's Blastoise: three physical attacks, a special species).
  if facts.physicalAttacks ~= facts.specialAttacks then
    facts.physical = facts.physicalAttacks > facts.specialAttacks
  end
  facts.fast = (base.speed or 0) >= 90 and ((base.hp or 0) + (base.defense or 0) + (base.specialDefense or 0)) < 210
  facts.evolves = species ~= nil and type(species.evolutions) == "table" and #species.evolutions > 0
  -- Sets.team's marks (trainer-sets plan, PR 1): the side after the
  -- ability, and the archetype the set was chosen for.
  if mon.cartPhysical ~= nil then facts.physical = mon.cartPhysical end
  local role
  local archetype = mon.cartArchetype
  if archetype == "sweeper" then role = "setup"
  elseif archetype == "fast" then role = facts.physical and "sweeper_physical" or "sweeper_special"
  elseif archetype == "wall" then role = "wall"
  elseif archetype == "disruptor" then role = "support"
  elseif facts.setup then role = "setup"
  elseif facts.statuses >= 2 then role = "support"
  elseif facts.attacks >= 3 then role = facts.physical and "sweeper_physical" or "sweeper_special"
  else role = "wall" end
  -- An unevolved mon is "nfe" first; what it does stays in facts.role for
  -- the candidates after Eviolite.
  facts.role = role
  if facts.evolves then role = "nfe" end
  return role, facts
end

-- The candidates for a role and a badge count, best fit first.
function Items.candidates(role, facts, badges, speciesId)
  local out = {}
  local function add(id)
    local r = Items.REPERTOIRE[id]
    if r and badges >= r[1] then out[#out + 1] = id end
  end
  local typeItem = facts.stabType and Items.TYPE_ITEM[facts.stabType]
  if speciesId and Items.SPECIES_ITEM[speciesId] then add(Items.SPECIES_ITEM[speciesId]) end
  if facts.rest then add("CHESTO_BERRY") end
  if role == "nfe" then
    add("EVIOLITE")
    role = facts.role or "wall"
  end
  if role == "setup" then
    add("LEFTOVERS") add("SITRUS_BERRY") add("LUM_BERRY")
  elseif role == "support" then
    add("LEFTOVERS") add("ROCKY_HELMET") add("LUM_BERRY")
    if badges < 3 then add("SITRUS_BERRY") add("ORAN_BERRY") end
  elseif role == "sweeper_physical" or role == "sweeper_special" then
    local physical = role == "sweeper_physical"
    if facts.attacks >= 4 then
      add(physical and "CHOICE_BAND" or "CHOICE_SPECS")
      if facts.fast then add("CHOICE_SCARF") end
    end
    add("LIFE_ORB") add("EXPERT_BELT")
    if facts.fast then add("FOCUS_SASH") end
    -- A booster needs two attacks of its side (facts without the count:
    -- all of them).
    local ofSide = physical and facts.physicalAttacks or facts.specialAttacks
    if (ofSide or facts.attacks or 0) >= 2 then
      add(physical and "MUSCLE_BAND" or "WISE_GLASSES")
    end
    if badges < 6 then add("SHELL_BELL") end
    if typeItem then add(typeItem) end
    if badges < 3 then add("QUICK_CLAW") end
  else -- wall
    add("LEFTOVERS") add("ROCKY_HELMET") add("SITRUS_BERRY")
    if facts.attacks >= 4 and facts.statuses == 0 then add("ASSAULT_VEST") end
    if badges < 3 then add("SITRUS_BERRY") add("ORAN_BERRY") if typeItem then add(typeItem) end end
  end
  if #out == 0 then add("SITRUS_BERRY") end
  return out
end

-- Does an item fit the Pokemon's set?  `id` the cart's or the engine's
-- name; `facts` Items.role's; `evolves` whether its species still evolves.
-- Answers false and the reason for a misfit.
Items.CHOICE = { CHOICE_BAND = true, CHOICE_SPECS = true, CHOICE_SCARF = true }
Items.LUCK = { FOCUS_BAND = true, BRIGHTPOWDER = true, KINGS_ROCK = true }
function Items.fits(id, facts, evolves, badges)
  if not id or not facts then return true end
  local moves = (facts.attacks or 0) + (facts.statuses or 0)
  if (Items.CHOICE[id] or id == "ASSAULT_VEST") and ((facts.statuses or 0) > 0 or moves < 4) then
    return false, "needs four attacks"
  end
  if id == "MUSCLE_BAND" and (facts.physicalAttacks or 0) < 2 then return false, "fewer than two physical attacks" end
  if id == "WISE_GLASSES" and (facts.specialAttacks or 0) < 2 then return false, "fewer than two special attacks" end
  if id == "EVIOLITE" and evolves == false then return false, "does not evolve" end
  if Items.LUCK[id] then return false, "a luck item" end
  if id == "QUICK_CLAW" and badges and badges >= 3 then return false, "Quick Claw past two badges" end
  return true
end

-- The item a hand-picked one that does not fit becomes: a Choice item a
-- Life Orb (an Assault Vest, Leftovers) on a set with an attack or two
-- of its side, the side's item for the wrong side's booster, Leftovers
-- for an Eviolite or a luck item (a Sitrus Berry under three badges).
function Items.refit(id, facts, badges)
  local bulky = (badges or 0) >= 3 and "LEFTOVERS" or "SITRUS_BERRY"
  if Items.CHOICE[id] then return "LIFE_ORB" end
  if id == "MUSCLE_BAND" or id == "WISE_GLASSES" then
    if (facts.physicalAttacks or 0) >= 2 then return "MUSCLE_BAND" end
    if (facts.specialAttacks or 0) >= 2 then return "WISE_GLASSES" end
    return "LIFE_ORB"
  end
  if id == "QUICK_CLAW" and facts.stabType and Items.TYPE_ITEM[facts.stabType] then
    return Items.TYPE_ITEM[facts.stabType]
  end
  return bulky
end

-- The hash: a function of the row, never of the save or the RNG.
function Items.hash(classIndex, member, slot)
  return ((tonumber(classIndex) or 0) * 131 + (tonumber(member) or 0)) * 7 + (tonumber(slot) or 0)
end

function Items.free(id)
  local r = Items.REPERTOIRE[id]
  return r ~= nil and r[3] == "free"
end

-- One Pokemon's item: the hash's candidate, the next one when the team
-- already holds it (but the free kinds).  `used` the team's items so far.
function Items.pick(candidates, hash, used)
  local n = #candidates
  if n == 0 then return nil end
  for k = 0, n - 1 do
    local id = candidates[(hash + k) % n + 1]
    if Items.free(id) or not used[id] then return id end
  end
  return "SITRUS_BERRY"
end

-- The pets' items (gpicart, 2026-12-03): the Pokefans' Pikachu never evolve
-- (Scaling.NEVER_EVOLVE), so on Hard and Ultra they hold a Light Ball in
-- place of the ROM's berry, each of them (Joshua's six too).
Items.PET_ITEM = {
  POKEFANM = { PIKACHU = "LIGHT_BALL" },
  POKEFANF = { PIKACHU = "LIGHT_BALL" },
}

-- The whole team.  `env`: badges, classIndex, classId, member, species(id) -> def,
-- moveDef(id) -> def, itemId(id) -> the engine's id, rows (the trainer's
-- rows, in the party's order).  A Pokemon whose row has an item keeps it.
-- Returns how many got one.
function Items.team(party, env)
  local used, given = {}, 0
  local pets = env.classId and Items.PET_ITEM[env.classId]
  for _, mon in ipairs(party) do
    local pet = pets and not mon.isEgg and pets[mon.species]
    if pet then
      mon.item = env.itemId and env.itemId(pet) or pet
      mon.cartChallengeItem = true
      given = given + 1
    end
    if mon.item then used[mon.item] = true end
  end
  for slot, mon in ipairs(party) do
    if not mon.item and not mon.isEgg then
      local species = env.species(mon.species, mon)
      local role, facts = Items.role(mon, species, env.moveDef)
      local list = Items.candidates(role, facts, env.badges, mon.species)
      local id
      -- Eviolite is a given for an unevolved mon while the team has none;
      -- the hash picks among the rest.
      if list[1] == "EVIOLITE" then
        table.remove(list, 1)
        if not used.EVIOLITE then id = "EVIOLITE" end
      end
      id = id or Items.pick(list, Items.hash(env.classIndex, env.member, slot), used)
      if id then
        mon.item = env.itemId and env.itemId(id) or id
        mon.cartChallengeItem = true
        used[id] = true
        given = given + 1
      end
    end
  end
  return given
end

return Items
