-- Phase 20, PR 8: the Johto leaders' bigger teams on Hard and Ultra
-- (Bosses.size, Bosses.extend; the leaders' added slots are rows of their
-- written teams since the boss-sets plan, BossSets.lua `add`).  Without LOVE, on synthetic
-- parties and, with POKEPORT_POLISHED_CACHE set, against the cache's
-- species, items and rosters.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Bosses = require("cart.runtime.battle.challenge.Bosses")
local BossSets = require("cart.runtime.battle.challenge.BossSets")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the sizes
local rom = { FALKNER1 = 3, BUGSY1 = 4, WHITNEY1 = 4, MORTY1 = 4, CHUCK1 = 4, JASMINE1 = 5, PRYCE1 = 5, CLAIR1 = 5 }
local badges = { FALKNER1 = 0, BUGSY1 = 1, WHITNEY1 = 2, MORTY1 = 3, CHUCK1 = 4, JASMINE1 = 5, PRYCE1 = 6, CLAIR1 = 7 }
local hard = { FALKNER1 = 3, BUGSY1 = 5, WHITNEY1 = 6, MORTY1 = 6, CHUCK1 = 6, JASMINE1 = 6, PRYCE1 = 6, CLAIR1 = 6 }
for id, size in pairs(rom) do
  eq(Bosses.size("hard", badges[id], size), hard[id], id .. " on Hard")
  eq(Bosses.size("ultra", badges[id], size), 6, id .. " on Ultra")
  eq(Bosses.size("normal", badges[id], size), size, id .. " on Normal")
  local _, added = BossSets.split(BossSets.TEAMS[id])
  eq(#added, 6 - size, id .. ": a written added slot for each one missing")
  check(Bosses.EXTRA[id] == nil, id .. ": no Bosses.EXTRA (its team is written)")
end
eq(Bosses.size("hard", 1, 6), 6, "a full team stays six")

-- The rivals from Ecruteak on (2026-11-18): six on Hard and Ultra, through
-- their written teams (boss-sets plan, PR 2: `six` and one `add` row, a
-- Pokemon of the rival's own later team).
local rivals = { RIVAL1_7 = "SNEASEL", RIVAL1_8 = "SNEASEL", RIVAL1_9 = "SNEASEL",
  RIVAL1_10 = "ALAKAZAM", RIVAL1_11 = "ALAKAZAM", RIVAL1_12 = "ALAKAZAM",
  LYRA1_7 = "GIRAFARIG", LYRA1_8 = "GIRAFARIG", LYRA1_9 = "GIRAFARIG" }
for id, species in pairs(rivals) do
  local team = BossSets.TEAMS[id]
  local romRows, added = BossSets.split(team)
  check(team and team.six and #added == 1 and added[1][1] == species, id .. ": " .. species .. " added")
  eq(#romRows, 5, id .. ": the ROM's five")
  check(Bosses.EXTRA[id] == nil, id .. ": no Bosses.EXTRA (its team is written)")
  eq(Bosses.size("hard", 0, 5, { six = true }), 6, id .. " on Hard, whatever the badges")
  eq(Bosses.size("ultra", 0, 5, { six = true }), 6, id .. " on Ultra")
end
for _, id in ipairs({ "RIVAL1_4", "RIVAL1_13", "LYRA1_4", "LYRA1_10" }) do
  local _, added = BossSets.split(BossSets.TEAMS[id])
  eq(#added, 0, id .. ": no added slot (before Ecruteak, or six already)")
end

-- ------------------------------------------------------------ the levels
eq(Bosses.extraLevel(1, 3, 10, 13), 10, "the first at the lowest")
eq(Bosses.extraLevel(3, 3, 10, 13), 12, "the last below the ace")
eq(Bosses.extraLevel(2, 3, 10, 13), 11, "in between")
eq(Bosses.extraLevel(1, 1, 33, 37), 36, "one slot: below the ace")

-- ------------------------------------------------------------ extend
-- The mechanism, on stand-in entries shaped as the leaders' were before
-- their teams were written (the rivals' entries still use it).
Bosses.EXTRA.BUGSY_T = { type = "BUG", { "PARAS", "ORAN_BERRY" }, { "HERACROSS", "BLACK_BELT" } }
Bosses.EXTRA.FALKNER_T = { type = "FLYING", { "DODUO", "SHARP_BEAK" }, { "MURKROW", "BLACKGLASSES" },
  { "GLIGAR", "ORAN_BERRY" } }
Bosses.EXTRA.MORTY_T = { type = "GHOST", { "GASTLY", "FOCUS_SASH" }, { "MISMAGIUS", "WISE_GLASSES" } }
Bosses.EXTRA.CHUCK_T = { type = "FIGHTING", { "MACHOKE", "EVIOLITE" }, { "HITMONLEE", "EXPERT_BELT" } }
local function party(list)
  local out = {}
  for i, s in ipairs(list) do out[i] = { species = s[1], level = s[2] } end
  return out
end
local function names(p)
  local out = {}
  for _, m in ipairs(p) do out[#out + 1] = m.species .. ":" .. m.level end
  return table.concat(out, " ")
end
local function newMon(species, level) return { species = species, level = level } end
Bosses.EXTRA.SILVER_T = { six = true, { "SNEASEL", "BLACKGLASSES" } }
local silver = { trainer = { id = "SILVER_T" } }
local sp = party({ { "HAUNTER", 30 }, { "MAGNEMITE", 28 }, { "DROWZEE", 29 }, { "ZUBAT", 30 }, { "QUILAVA", 32 } })
eq(Bosses.extend(silver, sp, { difficulty = "hard", johtoBadges = 3, newMon = newMon }), 1,
  "Silver in Ecruteak on Hard: one more")
eq(names(sp), "HAUNTER:30 MAGNEMITE:28 DROWZEE:29 ZUBAT:30 SNEASEL:31 QUILAVA:32", "Sneasel before the starter")
eq(sp[6].cartBossRow, 5, "the starter keeps its row")
sp = party({ { "HAUNTER", 20 }, { "MAGNEMITE", 18 }, { "DROWZEE", 19 }, { "ZUBAT", 20 }, { "QUILAVA", 22 } })
eq(Bosses.extend(silver, sp, { difficulty = "normal", johtoBadges = 3, newMon = newMon }), 0, "Normal: Polished's five")
local entry = { trainer = { id = "BUGSY_T" } }
local p = party({ { "BUTTERFREE", 14 }, { "BEEDRILL", 14 }, { "YANMA", 14 }, { "SCYTHER", 17 } })
eq(Bosses.extend(entry, p, { difficulty = "hard", johtoBadges = 1, newMon = newMon }), 1,
  "Bugsy on Hard, one badge: one more")
eq(names(p), "BUTTERFREE:14 BEEDRILL:14 YANMA:14 PARAS:14 SCYTHER:17", "before the ace, at the lowest level")
check(p[4].cartBossExtra and p[4].item == "ORAN_BERRY", "the added slot marked, with its item")
eq(p[5].cartBossRow, 4, "the ace keeps its row")
p = party({ { "BUTTERFREE", 14 }, { "BEEDRILL", 14 }, { "YANMA", 14 }, { "SCYTHER", 17 } })
Bosses.extend(entry, p, { difficulty = "ultra", johtoBadges = 1, newMon = newMon })
eq(names(p), "BUTTERFREE:14 BEEDRILL:14 YANMA:14 PARAS:14 HERACROSS:16 SCYTHER:17", "Ultra: six")
p = party({ { "NATU", 10 }, { "HOOTHOOT", 11 }, { "PIDGEOTTO", 13 } })
eq(Bosses.extend({ trainer = { id = "FALKNER_T" } }, p, { difficulty = "hard", johtoBadges = 0, newMon = newMon }), 0,
  "Falkner on Hard with no badge: the ROM's three")
eq(Bosses.extend({ trainer = { id = "FALKNER_T" } }, p, { difficulty = "ultra", johtoBadges = 0, newMon = newMon }), 3,
  "Falkner on Ultra: six")
eq(p[6].species, "PIDGEOTTO", "Pidgeotto still last")
p = party({ { "RATTATA", 5 } })
eq(Bosses.extend({ trainer = { id = "YOUNGSTER1" } }, p, { difficulty = "ultra", johtoBadges = 0, newMon = newMon }), 0,
  "not a Johto leader's first battle")
eq(Bosses.extend({ trainer = { id = "FALKNER2" } }, party({ { "NOCTOWL", 73 } }),
  { difficulty = "ultra", johtoBadges = 8, newMon = newMon }), 0, "not the rematch")

-- ------------------------------------------------------------ evolved
-- An added slot at a scaled level evolves as the scaled rows do (Morty's
-- Gastly at 36 was a Gastly; gpicart's playtest, 2026-11-18).
local Scaling = require("cart.runtime.battle.Scaling")
local dex = {
  GASTLY = { evolutions = { { method = "EVOLVE_LEVEL", level = 25, into = "HAUNTER" } } },
  HAUNTER = { evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "GENGAR" } } },
  MISMAGIUS = {}, GENGAR = {},
  MACHOKE = { evolutions = { { method = "EVOLVE_TRADE", item = "LINKING_CORD", into = "MACHAMP" } } },
  MACHAMP = {}, HITMONLEE = {},
}
local function evolve(species, level)
  return Scaling.evolve(dex, species, level, level, { trainer = true, seed = 1 })
end
local morty = { trainer = { id = "MORTY_T" } }
p = party({ { "HAUNTER", 36 }, { "NOCTOWL", 36 }, { "MISDREAVUS", 37 }, { "GENGAR", 39 } })
Bosses.extend(morty, p, { difficulty = "hard", johtoBadges = 3, newMon = newMon, evolve = evolve })
eq(names(p), "HAUNTER:36 NOCTOWL:36 MISDREAVUS:37 HAUNTER:36 MISMAGIUS:38 GENGAR:39",
  "Morty raised to 39: the added Gastly at 36 is a Haunter")
eq(p[4].cartScaledEvolved, "GASTLY", "marked as evolved from the slot's species")
eq(p[4].item, "FOCUS_SASH", "the slot's item kept")
p = party({ { "HAUNTER", 40 }, { "NOCTOWL", 40 }, { "MISDREAVUS", 41 }, { "GENGAR", 43 } })
Bosses.extend(morty, p, { difficulty = "hard", johtoBadges = 3, newMon = newMon, evolve = evolve })
eq(p[4].species, "GENGAR", "at 40 the chain goes on to Gengar (the Linking Cord's 37)")
p = party({ { "GASTLY", 21 }, { "HAUNTER", 21 }, { "HAUNTER", 23 }, { "GENGAR", 25 } })
Bosses.extend(morty, p, { difficulty = "hard", johtoBadges = 3, newMon = newMon, evolve = evolve })
eq(p[4].species, "GASTLY", "unscaled, below 25: still a Gastly")
check(p[4].cartScaledEvolved == nil, "and not marked")
local chuck = { trainer = { id = "CHUCK_T" } }
p = party({ { "PRIMEAPE", 40 }, { "FARFETCH_D", 40 }, { "HITMONTOP", 41 }, { "POLIWRATH", 44 } })
Bosses.extend(chuck, p, { difficulty = "hard", johtoBadges = 4, newMon = newMon, evolve = evolve })
eq(p[4].species, "MACHAMP", "Chuck's Machoke at 40 is a Machamp")
check(p[4].item == nil, "its Eviolite dropped: it no longer evolves")
p = party({ { "PRIMEAPE", 30 }, { "FARFETCH_D", 30 }, { "HITMONTOP", 31 }, { "POLIWRATH", 34 } })
Bosses.extend(chuck, p, { difficulty = "hard", johtoBadges = 4, newMon = newMon, evolve = evolve })
check(p[4].species == "MACHOKE" and p[4].item == "EVIOLITE", "at 30 a Machoke with its Eviolite")

-- ------------------------------------------------------------ the cache
for _, id in ipairs({ "BUGSY_T", "FALKNER_T", "MORTY_T", "CHUCK_T", "SILVER_T" }) do Bosses.EXTRA[id] = nil end
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local mons = dofile(root .. "/data/generated/pokemon.lua")
  mons = mons.pokemon or mons
  local items = dofile(root .. "/data/generated/items.lua")
  items = items.items or items
  local trainers = dofile(root .. "/data/generated/trainers.lua")
  for id, extra in pairs(Bosses.EXTRA) do
    local class = id:match("^(.-)_%d+$") or id:gsub("1$", "")
    local tr
    for _, t in ipairs(trainers.classes[class].trainers) do if t.id == id then tr = t end end
    eq(#tr.party, rom[id], id .. "'s ROM size")
    for _, slot in ipairs(extra) do
      local def = mons[slot[1]]
      check(def ~= nil, id .. ": " .. slot[1] .. " in the cache")
      local typed = false
      for _, t in ipairs(def and def.types or {}) do if t == extra.type then typed = true end end
      check(extra.six or typed, id .. ": " .. slot[1] .. " is " .. tostring(extra.type))
      check(items[slot[2]] ~= nil, id .. ": " .. slot[2] .. " in the cache")
    end
  end
else
  print("no POKEPORT_POLISHED_CACHE: the cache's checks skipped")
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
