-- The annex's two Frontier Brains:
-- docs/dev/phase17-plan.md, criterion 4.  Not in Polished Crystal
-- 3.2.3: the cart's own people, on borrowed pictures.
--
--   ARGENTA  the Hall Matron, $EE: Agatha's picture in silver and dark
--            grey, SPRITE_AGATHA; at the Hall's wins 50 (silver) and 170
--            (gold)
--   DAHLIA   the Arcade Star, $EF (PR 5): the Kimono Girl's picture in
--            gold and red, SPRITE_CAITLIN; the seventh opponent of the
--            Arcade's challenge begun on a streak of 14 (silver), 35, 56...
--            (gold)
--
-- Each is a trainer class past phase 15's ($E8-$ED), put into the cache's
-- trainer table before Trainers.apply reads it (as Rivals.prepare does):
-- the Tower Tycoon's AI, item use, DVs and EVs, `boss = true`, no ROM
-- party (the annex builds it from the pool's sets).  Their teams are sets
-- of the pool, by tier (gpicart's tier A and B are the pool's 3 and 2), the
-- 0-based index and the species and item each is checked against
-- (TowerChallenge.brainTeam's rule: an index that is off falls back to the
-- one set of the tier with that species and item).
local Brains = {}

Brains.BASE = "TOWERTYCOON"

Brains.LIST = {
  {
    key = "argenta", class = "ARGENTA", index = 0xEE, className = "Hall Matron", name = "Argenta",
    pic = "AGATHA", sprite = "SPRITE_AGATHA", gender = "FEMALE",
    -- Agatha's two tones: the light one (skin and hair) a pale silver, the
    -- dark one (the dress) a dark grey.
    palette = { { 214, 206, 198 }, { 66, 66, 74 } },
    teams = {
      silver = { { 3, 54, "MISMAGIUS", "LIFE_ORB" } },
      gold = { { 3, 7, "GENGAR", "LIFE_ORB" } },
    },
  },
  {
    key = "dahlia", class = "DAHLIA", index = 0xEF, className = "Arcade Star", name = "Dahlia",
    pic = "KIMONO_GIRL", sprite = "SPRITE_CAITLIN", gender = "FEMALE",
    -- The Kimono Girl's two tones: the light one (skin and the obi) a warm
    -- gold, the dark one (the kimono) a deep red.
    palette = { { 248, 200, 96 }, { 168, 32, 48 } },
    teams = {
      silver = { { 2, 27, "BELLOSSOM", "LEFTOVERS" }, { 3, 34, "JYNX", "FOCUS_SASH" },
        { 2, 10, "TOGEKISS", "SCOPE_LENS" } },
      gold = { { 3, 43, "SYLVEON", "LEFTOVERS" }, { 3, 44, "KINGDRA", "LIFE_ORB" },
        { 3, 6, "TOGEKISS", "CHOICE_SCARF" } },
    },
  },
}

function Brains.byKey(key)
  for _, b in ipairs(Brains.LIST) do if b.key == key then return b end end
  return nil
end

function Brains.byClass(class)
  for _, b in ipairs(Brains.LIST) do if b.class == class then return b end end
  return nil
end

-- The class record in the cache's shape (Trainers.record reads it).
function Brains.classRecord(brain, base, picPath)
  base = base or {}
  return {
    id = brain.class, index = brain.index, name = brain.className,
    ai = base.ai, attributes = base.attributes, itemSwitch = base.itemSwitch,
    dvs = base.dvs, evs = base.evs, baseMoney = 0, gender = brain.gender,
    items = {}, palette = brain.palette, pic = picPath,
    battleTheme = base.battleTheme,
    boss = true, cartBrain = brain.key,
    trainers = { { id = brain.class .. "_1", index = 1, name = brain.name, party = {} } },
  }
end

-- Into the cache's trainer table, before Trainers.apply.  Returns how many
-- classes went in.
function Brains.prepare(trainers)
  if type(trainers) ~= "table" or type(trainers.classes) ~= "table" then return 0 end
  local n = 0
  for _, brain in ipairs(Brains.LIST) do
    local base = trainers.classes[Brains.BASE]
    local picClass = trainers.classes[brain.pic]
    trainers.classes[brain.class] = Brains.classRecord(brain, base, picClass and picClass.pic)
    trainers.palettes = trainers.palettes or {}
    trainers.palettes[brain.class] = brain.palette
    n = n + 1
  end
  return n
end

-- The team's { tier, index } picks out of `tiers` (the cache's tiers, 1-based
-- lists of sets), or nil when a member is not in the pool.
function Brains.team(tiers, brain, medal)
  local team = brain and brain.teams and brain.teams[medal]
  if not team then return nil end
  local picks = {}
  for i, m in ipairs(team) do
    local tier, index, species, item = m[1], m[2], m[3], m[4]
    local sets = tiers and tiers[tier + 1] or {}
    local set = sets[index + 1]
    if not (set and set.species == species and set.item == item) then
      index = nil
      for j, other in ipairs(sets) do
        if other.species == species and other.item == item then
          if index then return nil end
          index = j - 1
        end
      end
      if not index then return nil end
    end
    picks[i] = { tier = tier, index = index }
  end
  return picks
end

-- The flags: save.gleamingBrains[key] = { silver = true, gold = true }.
function Brains.flags(save, key)
  save.gleamingBrains = save.gleamingBrains or {}
  save.gleamingBrains[key] = save.gleamingBrains[key] or {}
  return save.gleamingBrains[key]
end

function Brains.beaten(save, key, medal)
  local b = save and save.gleamingBrains and save.gleamingBrains[key]
  return b and b[medal] and true or false
end

function Brains.setBeaten(save, key, medal)
  Brains.flags(save, key)[medal] = true
end

return Brains
