-- The shops of DIFFICULTY Hard and Ultra: the player can
-- buy what the trainers now hold.  A Poke Mart's list gets a tail by
-- badges (Johto's and Kanto's), at Polished's own prices (the items'
-- records); a row the mart already sells is not repeated (Azalea's
-- Charcoal, Mahogany's Quick Claw).  On Normal every list is the ROM's.
-- No map, no clerk, no price is new: the rows are Polished's items.
local Marts = {}

-- The money marts that sell medicine, Violet on (Cherrygrove stays the
-- ROM's: no badge yet).  Mahogany's first list is the Rocket shop.
local GENERAL = {
  "MART_VIOLET", "MART_AZALEA", "MART_GOLDENROD_2F_1", "MART_ECRUTEAK", "MART_OLIVINE",
  "MART_CIANWOOD", "MART_MAHOGANY_2", "MART_BLACKTHORN", "MART_INDIGO_PLATEAU",
  "MART_VIRIDIAN", "MART_PEWTER", "MART_CERULEAN", "MART_LAVENDER", "MART_VERMILION",
  "MART_CELADON_2F_1", "MART_SAFFRON", "MART_FUCHSIA",
}
local function set(list, but)
  local out = {}
  for _, name in ipairs(list) do out[name] = true end
  for _, name in ipairs(but or {}) do out[name] = nil end
  return out
end

-- In the order they are listed: the tiers by badges, each tier's rows.
Marts.TIERS = {
  { badges = 1, marts = set(GENERAL), items = {
    "SILK_SCARF", "BLACK_BELT", "SHARP_BEAK", "POISON_BARB", "SOFT_SAND", "HARD_STONE",
    "SILVERPOWDER", "SPELL_TAG", "METAL_COAT", "CHARCOAL", "MYSTIC_WATER", "MIRACLE_SEED",
    "MAGNET", "TWISTEDSPOON", "NEVERMELTICE", "DRAGON_FANG", "BLACKGLASSES", "FAIRYFEATHER",
    "ORAN_BERRY", "SITRUS_BERRY", "LUM_BERRY", "CHESTO_BERRY" } },
  { badges = 3, marts = set(GENERAL, { "MART_VIOLET", "MART_AZALEA" }), items = {
    "FOCUS_BAND", "BRIGHTPOWDER", "MUSCLE_BAND", "WISE_GLASSES", "SHELL_BELL", "EVIOLITE", "LEFTOVERS" } },
  { badges = 6, marts = set({ "MART_GOLDENROD_HARBOR", "MART_CELADON_4F", "MART_INDIGO_PLATEAU" }), items = {
    "CHOICE_BAND", "CHOICE_SPECS", "CHOICE_SCARF", "LIFE_ORB", "FOCUS_SASH", "ROCKY_HELMET",
    "EXPERT_BELT", "ASSAULT_VEST" } },
}

-- Polished's item ids a mart adds at `badges`, in order, none of `has`
-- (a set of the mart's own rows, by Polished id).
function Marts.tail(name, badges, has)
  local out, seen = {}, {}
  for id in pairs(has or {}) do seen[id] = true end
  for _, tier in ipairs(Marts.TIERS) do
    if badges >= tier.badges and tier.marts[name] then
      for _, id in ipairs(tier.items) do
        if not seen[id] then
          out[#out + 1] = id
          seen[id] = true
        end
      end
    end
  end
  return out
end

local function badgeCount(save)
  local player = save and save.player
  local n = 0
  for _, list in ipairs({ player and player.badges, player and player.kantoBadges }) do
    for _, has in pairs(list or {}) do if has then n = n + 1 end end
  end
  return n
end
Marts.badgeCount = badgeCount

-- Hooks Items.martFor: `Items.martTail(save, martId, list)` answers the
-- engine ids to add to the list, or nil.  `marts` is the cache's.
function Marts.apply(Items, Options, marts, Log)
  local names, own = {}, {}
  for i, list in ipairs(marts and marts.lists or {}) do
    names[i - 1] = list.id or list.name
    local rows = {}
    for _, row in ipairs(list.items or {}) do rows[row.item] = true end
    own[i - 1] = rows
  end
  Items.martTail = function(save, martId)
    local diff = save and Options.get(save, "difficulty")
    if diff ~= "hard" and diff ~= "ultra" then return nil end
    local name = names[martId]
    if not name then return nil end
    local tail = Marts.tail(name, badgeCount(save), own[martId])
    if #tail == 0 then return nil end
    local ids = {}
    for i, id in ipairs(tail) do ids[i] = Items.engineId(id) end
    return ids
  end
  if Log then Log.say("challenge marts: the tails by badges on Hard (%d tiers)", #Marts.TIERS) end
  return true
end

return Marts
