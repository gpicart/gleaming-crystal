-- The boss step of DIFFICULTY Hard and Ultra for the teams that do not
-- fight with a team of ours.
--
-- Every boss of the game has a written team (BossSets.lua, the boss-sets
-- plan), so the hand-picked item tables this file held are gone.  What is
-- left is for a boss party BossSets leaves alone (a randomized team, or
-- rows that are not the ROM's): a row without moves gets the chosen moves
-- of Sets.lua, the added slots of a bigger team theirs, and the cart's
-- items that no longer fit are refitted.
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle.challenge."
local Sets = require(BASE .. "Sets")
local Items = require(BASE .. "Items")

local Bosses = {}

-- ------------------------------------------------------------ bigger teams
-- Phase 20, PR 8 (gpicart, 2026-11-10: "one more per badge"): the first
-- battle of the eight Johto leaders grows on Hard by one slot for every
-- Johto badge, up to six (Falkner 3, Bugsy 5, Whitney and on 6), and is six
-- from Falkner on Ultra.  Those added slots are now rows of the leaders'
-- written teams (BossSets.lua, `add`); Bosses.size and Bosses.extraLevel
-- below still say how many and at what level.  Here, the slots added to a
-- team with no written team of ours: they go in before the ace, so the
-- ROM's last Pokemon stays last; the first added one is at the team's
-- lowest level, the last one below the ace (in between, evenly), after
-- LEVEL SCALING.
Bosses.EXTRA = {}

-- The rivals from Ecruteak on (gpicart, 2026-11-18: "from Ecruteak onward
-- the rivals can have six") are six on Hard and Ultra through their written
-- teams (`six` and an `add` row, bosssets/rivals.lua).  Cap and Laser are
-- the cart's own and carry their six in their records (rivals/Cap.lua,
-- rivals/Laser.lua).
Bosses.MAX = 6

-- The team's size: Hard the ROM's plus one a Johto badge (six at most),
-- Ultra six, else the ROM's.  A `six` entry (the rivals') is six on Hard
-- and Ultra alike.
function Bosses.size(difficulty, badges, romSize, extra)
  if difficulty == "ultra" then return math.max(romSize, Bosses.MAX) end
  if difficulty == "hard" then
    if extra and extra.six then return math.max(romSize, Bosses.MAX) end
    return math.max(romSize, math.min(Bosses.MAX, romSize + (badges or 0)))
  end
  return romSize
end

-- The level of the k-th of n added slots, between `low` and `ace - 1`.
function Bosses.extraLevel(k, n, low, ace)
  local top = math.max(low, ace - 1)
  if n <= 1 then return top end
  return low + math.floor((top - low) * (k - 1) / (n - 1) + 0.5)
end

-- Adds the slots a bigger team has, before the ace.  `env`: difficulty,
-- johtoBadges, newMon(species, level, ace) -> mon, itemId(id), and
-- evolve(species, level) -> species (optional).  Every Pokemon of the
-- ROM's keeps its row's index in `cartBossRow`.  Returns how many were
-- added.
--
-- An added slot comes at the team's levels after LEVEL SCALING, so it
-- evolves as a scaled row does (Scaling.evolve with the catch-up rule):
-- Morty's Gastly raised with the team to 36 is a Gengar, not a Gastly
-- (gpicart's playtest, 2026-11-18).  An Eviolite chosen for the slot's
-- species is dropped when the slot evolved past it (the rule of
-- Bosses.team for the ROM's rows).
function Bosses.extend(entry, party, env)
  local tr = entry and entry.trainer
  local extra = tr and Bosses.EXTRA[tr.id]
  if not extra or #party == 0 then return 0 end
  local rom = #party
  local want = Bosses.size(env.difficulty, env.johtoBadges, rom, extra)
  local add = math.min(want - rom, #extra)
  if add <= 0 then return 0 end
  local low, ace = math.huge, party[rom].level or 1
  for i, mon in ipairs(party) do
    mon.cartBossRow = i
    low = math.min(low, mon.level or 1)
  end
  for k = 1, add do
    local slot = extra[k]
    local level = Bosses.extraLevel(k, #extra, low, ace)
    local species = env.evolve and env.evolve(slot[1], level) or slot[1]
    local mon = env.newMon(species, level, party[rom])
    if mon then
      mon.cartBossExtra = true
      if species ~= slot[1] then mon.cartScaledEvolved = slot[1] end
      if slot[2] and not (slot[2] == "EVIOLITE" and species ~= slot[1]) then
        mon.item = env.itemId and env.itemId(slot[2]) or slot[2]
        mon.cartChallengeItem = true
      end
      table.insert(party, #party, mon)
    end
  end
  return #party - rom
end

-- The team: the chosen moves for a row without its own and for the added
-- slots.  `env`: data, badges, itemId(id).  Answers the slots changed.
function Bosses.team(entry, party, env)
  local data = env.data or {}
  local rows = entry and entry.trainer and entry.trainer.party or {}
  local changed = 0
  for slot, mon in ipairs(party) do
    if not mon.isEgg and not mon.cartBossExtra then
      -- A bigger team (PR 8) moved the ace: its row is the one it had.
      slot = mon.cartBossRow or slot
      local row = rows[slot]
      if not (row and type(row.moves) == "table" and #row.moves > 0) then
        local ids = Sets.moves(mon.species, mon.level or 1, env.badges or 0, data, { form = Sets.formOf(mon) })
        if ids and #ids > 0 then
          local out = {}
          for _, id in ipairs(ids) do
            local m = data.moves and data.moves[id]
            out[#out + 1] = { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
          end
          mon.moves = out
          changed = changed + 1
        end
      end
    elseif mon.cartBossExtra then
      local ids = Sets.moves(mon.species, mon.level or 1, env.badges or 0, data, { form = Sets.formOf(mon) })
      if ids and #ids > 0 then
        local out = {}
        for _, id in ipairs(ids) do
          local m = data.moves and data.moves[id]
          out[#out + 1] = { id = id, pp = m and m.pp or 0, maxPp = m and m.pp or 0 }
        end
        mon.moves = out
        changed = changed + 1
      end
    end
  end
  return changed + Bosses.refit(party, env)
end

-- The hand-picked items that do not fit the final set (Items.fits: a
-- Choice item or an Assault Vest with a status move, a booster for the
-- side the set does not use, an Eviolite on a species that no longer
-- evolves, a luck item) become their fitting one (Items.refit).  Only the
-- cart's items (`cartChallengeItem`); Polished's rows keep theirs.
-- Answers how many changed.
function Bosses.refit(party, env)
  local data = env.data or {}
  local n = 0
  for _, mon in ipairs(party) do
    if mon.cartChallengeItem and mon.item and not mon.isEgg then
      local def = Sets.defOf(data, mon)
      local _, facts = Items.role(mon, def, function(id) return data.moves and data.moves[id] end)
      local evolves = def and (type(def.evolutions) == "table" and #def.evolutions > 0) or nil
      if def and not Items.fits(mon.item, facts, evolves, env.badges) then
        local id = Items.refit(mon.item, facts, env.badges)
        mon.item = env.itemId and env.itemId(id) or id
        n = n + 1
      end
    end
  end
  return n
end

return Bosses
