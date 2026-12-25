-- Polished's own rows on their weaker side, on DIFFICULTY Hard and Ultra
-- (docs/dev/physical-special-plan.md, PR 3).
--
-- Polished writes the moves of some trainers' Pokemon by hand, and
-- a few of them carry mostly attacks on the side the Pokemon is worse on
-- (a special Magcargo with Flame Charge and Rock Slide).  Normal keeps
-- every row as Polished wrote it.  On Hard and Ultra the rows below fight
-- with the four moves given here instead.  Each was reviewed by hand: an
-- off-side attack is replaced by an attack of the same purpose on the
-- better side (the STAB stays a STAB, coverage stays coverage), from the
-- species' learnset at the row's level under the picker's limits (Sets.lua:
-- TMs from three badges, the power cap by badges; tutors from five).  The
-- status moves stay, and so does an off-side attack that is a priority
-- move or deals more than any better-side choice (decision 1 of the plan:
-- expected damage, never the category alone).
--
-- Rows judged and kept as Polished wrote them, with the reason, are in
-- Rows.KEPT; a test reads both lists against the cache, so no row of
-- either goes unnoticed if the ROM's data moves.
--
-- Keys: the class id and the trainer's number in its class ("LASS:4",
-- the `member` the engine loads), then the
-- row's slot.  `species` is the row's (LEVEL SCALING may have
-- evolved it: the row still applies to its evolution).  Prebuilt rosters
-- (Battle Tower and the like) are never read here.
local Rows = {}

-- key -> { [slot] = { species, { four moves } } }
local T = {}
Rows.TABLE = T

local function row(key, slot, species, moves)
  T[key] = T[key] or {}
  T[key][slot] = { species, moves }
end

-- The bosses (gym leaders, the Elite Four, the rivals, Archer, the special
-- characters...) fight with teams of ours on Hard and Ultra (BossSets.lua,
-- the boss-sets plan): their rows are not here.

-- Ordinary trainers.
-- Seadra (Sp. Atk 95, Attack 65): Scald for Waterfall; Outrage stays (120
-- x 0.68 beats Icy Wind, the special coverage it has at 38).
row("ACE_DUO:11", 1, "SEADRA", { "SMOKESCREEN", "WATER_PULSE", "OUTRAGE", "SCALD" })
row("ACE_DUO:12", 2, "SEADRA", { "SMOKESCREEN", "WATER_PULSE", "OUTRAGE", "SCALD" })
-- A badge-levelled Seadra: Dragon Pulse for Outrage, Ice Beam for the
-- second Water attack.
row("SUPER_NERD:8", 1, "SEADRA", { "SMOKESCREEN", "DRAGON_PULSE", "SURF", "ICE_BEAM" })
-- Ampharos: Dragon Pulse (its evolution move) for Tackle.
row("LASS:4", 2, "AMPHAROS", { "DRAGON_PULSE", "THUNDERPUNCH", "THUNDER_WAVE", "THUNDERBOLT" })
-- Chansey: a special attack for Rollout; the Rich Boy's (badge-levelled)
-- Hyper Voice and Psychic for Headbutt and Zen Headbutt.
row("POKEMANIAC:4", 1, "CHANSEY", { "ICE_BEAM", "ATTRACT", "RETURN", "FRESH_SNACK" })
row("RICH_BOY:3", 2, "CHANSEY", { "HYPER_VOICE", "FRESH_SNACK", "SWEET_KISS", "PSYCHIC_M" })
-- Electrode: Thunderbolt (a level move by 35) for Rollout.
row("SCHOOLBOY:5", 1, "ELECTRODE", { "SCREECH", "SONIC_BOOM", "THUNDERBOLT", "LIGHT_SCREEN" })
-- Togekiss: Air Slash for Fly; ExtremeSpeed stays (priority).
row("VETERANF:2", 3, "TOGEKISS", { "AIR_SLASH", "FRESH_SNACK", "AURA_SPHERE", "EXTREMESPEED" })
-- Pidgeot (3.3.0 made it special: Sp. Atk 115, Attack 60): Gust for Fly and
-- Aerial Ace (Air Slash comes at 62), Swift for the other Normal attack;
-- Focus Blast (TM) for Steel Wing.  Ryan's keeps Quick Attack (priority).
row("BIRD_KEEPER:3", 1, "PIDGEOT", { "TOXIC", "SWIFT", "ROAR", "GUST" })
row("BIRD_KEEPER:3", 2, "PIDGEOT", { "SWIFT", "PROTECT", "FOCUS_BLAST", "GUST" })
row("COOLTRAINERM:8", 1, "PIDGEOT", { "SWIFT", "QUICK_ATTACK", "ROAR", "GUST" })

-- Plan B (docs/dev/immunity-plan-b-plan.md): Polished's own rows whose
-- attacks one type is immune to (Ghost against Normal and Fighting, Normal
-- against Ghost, Ground against Electric, Steel against Poison) take an
-- attack that touches it, from the same pool and limits, in place of the
-- move they miss least: a stat move, a second status move, a fixed-damage
-- attack of the blanked type.  Not Pokemon with Foresight.
-- Ordinary trainers: Hitmonlee's Aerial Ace and Machop's Knock Off for
-- Focus Energy, Joey's Raticate Bite for Leer, Tiffany's Clefable Dazzling
-- Gleam for Minimize, Liz's Weepinbell Giga Drain for PoisonPowder.
row("BLACKBELT_T:2", 1, "HITMONLEE", { "DOUBLE_KICK", "BULK_UP", "HI_JUMP_KICK", "AERIAL_ACE" })
row("BLACKBELT_T:4", 1, "MACHOP", { "LEER", "KNOCK_OFF", "KARATE_CHOP", "SEISMIC_TOSS" })
row("YOUNGSTER:3", 1, "RATICATE", { "BITE", "QUICK_ATTACK", "HYPER_FANG", "SCARY_FACE" })
row("PICNICKER:17", 1, "CLEFABLE", { "HEALINGLIGHT", "TRI_ATTACK", "DAZZLINGLEAM", "METRONOME" })
row("PICNICKER:5", 1, "WEEPINBELL", { "SLEEP_POWDER", "GIGA_DRAIN", "STUN_SPORE", "SLUDGE_BOMB" })

-- The judged rows with mostly off-side attacks kept as Polished wrote them.
Rows.KEPT = {
  ["PSYCHIC_T:6 2"] = "Slowpoke 20 (physical): its Water and Psychic attacks are all special at 20",
  ["DRAGON_TAMER:4 2"] = "Seadra 38: Aqua Jet is priority, Outrage beats Icy Wind",
  ["VETERANF:2 1"] = "Typhlosion 41: Ember and Swift deal no more than its physical set",
  ["TOWERTYCOON:2 3"] = "the Tower Tycoon's special Dragonite, on purpose",
}

-- The key of a trainer entry.
function Rows.key(entry)
  local class = entry and entry.class
  local id = class and (class.id or class.name)
  if not id or not entry.member then return nil end
  return id .. ":" .. entry.member
end

-- The table's rows for a trainer, or nil.
function Rows.of(entry)
  local key = Rows.key(entry)
  return key and T[key] or nil
end

-- Gives the rows' moves.  Call before the company (ordinary trainers) or
-- the bigger teams (bosses) add Pokemon, so the party is in the rows'
-- order.  `data`: the game's (moves).  Answers how many rows changed.
function Rows.apply(entry, party, data)
  local tbl = Rows.of(entry)
  if not tbl then return 0 end
  local moves = (data and data.moves) or {}
  local changed = 0
  for slot, want in pairs(tbl) do
    local mon = party[slot]
    if mon and not mon.isEgg and (mon.species == want[1] or mon.cartScaledEvolved == want[1]) then
      local out = {}
      for _, id in ipairs(want[2]) do
        local m = moves[id]
        out[#out + 1] = { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
      end
      mon.moves = out
      changed = changed + 1
    end
  end
  return changed
end

return Rows
