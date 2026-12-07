-- Hand edits to Polished's boss rows, on every DIFFICULTY (gpicart's
-- playtest, 2026-11-30: Koga's Explosions and the Elite Four review).
--
--   * Koga's Forretress (both battles) held Silk Scarf for one reason, a
--     stronger Explosion.  Explosion now waits until Forretress is cornered
--     (battle/AiSacrifice.lua), so the scarf is Leftovers instead.
--   * Lance's first team carried three Hyper Beams and a Giga Impact: three
--     recharge turns on a Champion.  Hyper Beam stays only on his Dragonite
--     (on Hard SideRows.lua already gives that one the elemental punches).
--     Kingdra takes Ice Beam (TM), Charizard Air Slash (level-up) and
--     Aerodactyl Earthquake (TM), each in its learnset at the row's level.
--   * Red (gpicart, 2026-12-04): Crystal's Red has the three Kanto
--     starters, Polished's swapped Venusaur and Blastoise for Omastar and a
--     shiny Gyarados.  Ours has the starters back: Venusaur in Omastar's
--     slot, Blastoise in Gyarados's (level, EVs and DVs the slot's; not
--     shiny).  Hard and Ultra's written team (bosssets/league_kanto.lua)
--     keeps them through the "*" icon, which reads these rows.
--   * Leaf, "Green" on Navel Rock's roof (gpicart, 2026-12-07): Polished
--     puts her at 95 to 100, above Red's 84 to 90.  She takes Red's levels
--     instead, in the same order of strength (Venusaur, her ace, 90);
--     LEVEL SCALING raises her from there, as it does Red.
--
-- Each edit names the row's species and what it replaces; a row whose data
-- no longer matches is left alone (BossEdits.prepare's count says so).
local BossEdits = {}

-- { class, member, slot, species, field, from, to }: field "item", a move
-- slot ("move"), "level", or "mon": the whole Pokemon (`to` names the new species,
-- its item, moves, ability slot and nature; `from` is nil).
BossEdits.EDITS = {
  { "KOGA", 1, 3, "FORRETRESS", "item", "SILK_SCARF", "LEFTOVERS" },
  { "KOGA", 2, 2, "FORRETRESS", "item", "SILK_SCARF", "LEFTOVERS" },
  { "CHAMPION", 1, 3, "KINGDRA", "move", "HYPER_BEAM", "ICE_BEAM" },
  { "CHAMPION", 1, 4, "AERODACTYL", "move", "GIGA_IMPACT", "EARTHQUAKE" },
  { "CHAMPION", 1, 5, "CHARIZARD", "move", "HYPER_BEAM", "AIR_SLASH" },
  { "RED", 1, 4, "OMASTAR", "mon", nil, { species = "VENUSAUR", item = "MIRACLE_SEED", abilitySlot = 3,
    nature = "MODEST", moves = { "GIGA_DRAIN", "SLUDGE_BOMB", "SLEEP_POWDER", "EARTH_POWER" } } },
  { "RED", 1, 5, "GYARADOS", "mon", nil, { species = "BLASTOISE", item = "WISE_GLASSES", abilitySlot = 3,
    nature = "MODEST", moves = { "WATER_PULSE", "ICE_BEAM", "DARK_PULSE", "AURA_SPHERE" } } },
  { "LEAF", 1, 1, "LAPRAS", "level", 96, 85 },
  { "LEAF", 1, 2, "VENUSAUR", "level", 100, 90 },
  { "LEAF", 1, 3, "MOLTRES", "level", 98, 87 },
  { "LEAF", 1, 4, "SYLVEON", "level", 95, 84 },
  { "LEAF", 1, 5, "AERODACTYL", "level", 98, 87 },
  { "LEAF", 1, 6, "MEW", "level", 99, 88 },
}

-- Row `row` becomes the Pokemon `to` names, keeping its level, EVs, DVs
-- and gender.
local function becomes(row, to)
  row.species, row.form, row.formId, row.item = to.species, nil, 0, to.item
  local moves = {}
  for i, m in ipairs(to.moves) do moves[i] = m end
  row.moves = moves
  row.personality = { nature = to.nature, abilitySlot = to.abilitySlot, raw = 0 }
end

-- Applies the edits to the cache's trainer table, before Trainers.apply
-- reads it.  Returns how many applied (a second call finds them done and
-- counts them again).
function BossEdits.prepare(trainers)
  if type(trainers) ~= "table" or type(trainers.classes) ~= "table" then return 0 end
  local n = 0
  for _, e in ipairs(BossEdits.EDITS) do
    local class = trainers.classes[e[1]]
    local t = class and class.trainers and class.trainers[e[2]]
    local row = t and t.party and t.party[e[3]]
    if type(row) == "table" and e[5] == "mon" then
      if row.species == e[4] then becomes(row, e[7]) end
      if row.species == e[7].species then n = n + 1 end
    elseif type(row) == "table" and row.species == e[4] then
      if e[5] == "item" then
        if row.item == e[6] or row.item == e[7] then row.item = e[7]; n = n + 1 end
      elseif e[5] == "level" then
        if row.level == e[6] or row.level == e[7] then row.level = e[7]; n = n + 1 end
      else
        for i, m in ipairs(row.moves or {}) do
          if m == e[6] or m == e[7] then row.moves[i] = e[7]; n = n + 1 break end
        end
      end
    end
  end
  return n
end

return BossEdits
