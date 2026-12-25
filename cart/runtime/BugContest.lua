-- Polished's Bug-Catching Contest over the engine's.
--
-- The engine's src/core/gen2/BugContest.lua runs the contest: the party
-- masked to the lead, the twenty Park Balls, the clock, the encounters, the
-- held catch, the judging and the prizes' branch.  Its tables are Crystal's
-- and its score is Crystal's ContestScore; Polished changed both
-- (engine/events/bug_contest/contest.asm, data/wild/bug_contest_mons.asm,
-- data/events/bug_contest_winners.asm):
--
--   * The wild mons: twelve rows, Venomoth and Yanma among them (Crystal's
--     table has ten and an unreachable eleventh).  The engine's reader asks
--     `data.encounters.bugContest`, which a Gen 2 game never fills, so it
--     always falls back to its transcription; the cart puts the cache's
--     rows there.
--   * The ten rivals: Ed brings a Yanma, William a Venomoth, and Schoolboy
--     Johnny stands where Crystal has Youngster Samuel.  Read from the ROM
--     (BugContestantPointers) into encounters.bugContestants.
--   * Their flags: EVENT_BUG_CATCHING_CONTESTANT_1A to 10A are 1774-1783 in
--     Polished (the manifest's bugContestFlags), 1814-1823 in Crystal.
--   * The score, ContestScore: the low bytes of max HP four times and of the
--     five other stats, 6 points for each of the six DVs whose bit 3 is
--     clear (`and %1000 / ret nz`: the code adds for a DV under 8, though
--     the comment above it says "at least 8"; the cart follows the code),
--     the low byte of the HP left over 8, 150 for a shiny and 1 for a held
--     item.  Crystal reads bit 1 of four DVs.
--   * The names: LoadContestantName prints the class's name, a space and
--     the trainer's, from Polished's trainers (the engine asks
--     `data.trainers`, which a Gen 2 game does not fill either).
--
--   * The prize: BugContestJudging leaves it in wBugContestOfficerPrize,
--     which the results script reads with `readmem`: first place a stone
--     by the time of day (Shiny Stone in the morning, Sun Stone by day,
--     Dusk Stone in the evening, Moon Stone at night), second an Everstone,
--     third a Sitrus Berry, anyone else a Shed Shell (Crystal: a Sun Stone,
--     an Everstone, a Gold Berry and a Berry, named in the script).  The
--     cart answers the read and writes the item's Polished number into the
--     `getitemname` and `verbosegiveitem ITEM_FROM_MEM` rows after it, as
--     Grottoes.lua does: the cart's item numbers do not fit hScriptVar.
--
-- The rest is the engine's and matches: the pick of the five absent rivals
-- (RandomRange 10, rerolled when taken), each rival's roll (one of three
-- mons, uniform, plus Random & 7), the podium where a tie goes to the later
-- entry (the player), and the placing.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local MODULE = ...
local BugContest = {}

-- ContestScore, on an engine mon (stats, maxHp, hp, dvs, shiny, item).
function BugContest.score(mon)
  if not (mon and mon.species) then return 0 end
  local function low(v) return math.floor(v or 0) % 256 end
  local stats = mon.stats or {}
  local total = low(mon.maxHp or stats.hp) * 4
  total = total + low(stats.attack) + low(stats.defense) + low(stats.speed)
    + low(stats.specialAttack) + low(stats.specialDefense)
  local dvs = mon.dvs or {}
  local bonus = 0
  for _, key in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
    if math.floor((dvs[key] or 0) / 8) % 2 == 0 then bonus = bonus + 6 end
  end
  total = total + bonus
  total = total + math.floor(low(mon.hp) / 8)
  if mon.shiny or dvs.shiny then total = total + 150 end
  if mon.item then total = total + 1 end
  return total % 65536
end

-- The engine's CONTESTANTS rows from the cache's: `class` and `trainer` as
-- trainers.lua keys them, `name` the fallback the engine prints.
function BugContest.contestants(rows, trainers)
  local out = {}
  for slot, row in ipairs(rows or {}) do
    local class = trainers and trainers[row.class]
    local member = class and class.trainers and class.trainers[row.trainer]
    local mons = {}
    for i, m in ipairs(row.mons or {}) do mons[i] = { species = m.species, score = m.score } end
    out[slot] = { class = row.class, trainer = row.trainer, name = member and member.name or tostring(row.trainer),
      className = class and class.name or row.class, mons = mons }
  end
  return out
end

-- LoadContestantName: "<class name> <trainer name>", or the player's.
function BugContest.name(contestants, id, playerName)
  if id == 1 then return playerName or "<PLAYER>" end
  local row = contestants[id - 1]
  if not row then return "" end
  return row.className .. " " .. row.name
end

-- BugContestJudging's prize for a placing (0 is none) at a period of day.
BugContest.FIRST_PLACE = { MORN = "SHINY_STONE", DAY = "SUN_STONE", EVE = "DUSK_STONE", NITE = "MOON_STONE" }
BugContest.ADDRESS_PRIZE = Addresses.ram.wBugContestOfficerPrize
function BugContest.prize(place, period)
  if place == 1 then return BugContest.FIRST_PLACE[period] or BugContest.FIRST_PLACE.DAY end
  if place == 2 then return "EVERSTONE" end
  if place == 3 then return "SITRUS_BERRY" end
  return "SHED_SHELL"
end

function BugContest.apply(mod, cache, Log)
  local Engine = require("src.core.gen2.BugContest")
  local enc = cache:data("encounters") or {}
  local trainers = cache:data("trainers") or {}
  local consts = cache:data("constants") or {}
  local mons = enc.bugContest
  if type(mons) == "table" and #mons > 0 then
    local rows = {}
    for i, r in ipairs(mons) do rows[i] = { chance = r.chance, species = r.species, min = r.min, max = r.max } end
    Engine.MONS = rows
    -- gen1recomp v0.4.2's contestMons reads data.gen2Encounters.bugContest.
    local data = mod.game and mod.game.data
    if data then
      data.gen2Encounters = data.gen2Encounters or {}
      data.gen2Encounters.bugContest = rows
    end
  end
  if type(enc.bugContestants) == "table" and #enc.bugContestants == Engine.NUM_CONTESTANTS then
    Engine.CONTESTANTS = BugContest.contestants(enc.bugContestants, trainers.classes)
  end
  -- gen1recomp v0.4.7 reads the ten contestant flags from the event tables
  -- (BugContest.contestantFlags(vm.eventTables), data/events/
  -- bug_contest_flags.asm), not from a table of its own (BugContest.FLAGS,
  -- gone).  The cache's events table has none, so Polished's numbers go in
  -- there.
  if type(consts.bugContestFlags) == "table" and #consts.bugContestFlags == Engine.NUM_CONTESTANTS then
    local data = mod.game and mod.game.data
    if data then
      data.gen2EventTables = data.gen2EventTables or {}
      data.gen2EventTables.bugContestFlags = consts.bugContestFlags
    end
  end
  Patch.replace(Engine, "score", BugContest.score)
  Patch.replace(Engine, "contestantName", function(_, id, playerName)
    return BugContest.name(Engine.CONTESTANTS, id, playerName)
  end)

  -- The prize, fixed at the judging (GetValueByTimeOfDay there).
  local items = cache:data("items") or {}
  local function period(world)
    local ok, MapPalettes = pcall(require, (tostring(MODULE):gsub("BugContest$", "MapPalettes")))
    if not ok then return "DAY" end
    return MapPalettes.clockDaytime(world and world.hour and world:hour() or nil)
  end
  local runJudging = Patch.original(Engine, "runJudging")
  Patch.wrap(Engine, "runJudging", function(save, ...)
    local place = runJudging(save, ...)
    local state = Engine.state(save)
    if state then
      local world = mod.game and mod.game.world
      state.cartPrize = BugContest.prize(place, period(world))
    end
    return place
  end)
  local pending = nil
  if mod.hooks then
    mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
      local vm = ctx and ctx.vm
      if op == "readmem" and vm and cmd and cmd.args
          and Addresses.word(cmd) == BugContest.ADDRESS_PRIZE then
        local state = Engine.state(mod.game and mod.game.save)
        local id = state and state.cartPrize
        local def = id and items[id]
        pending = type(def) == "table" and def.index or nil
        vm.scriptVar = pending or 0
        return nil
      end
      if pending and cmd and (op == "verbosegiveitem" and cmd.item == 0xff or op == "getitemname" and cmd.item == 0) then
        local row = {}
        for k, v in pairs(cmd) do row[k] = v end
        row.item = pending
        row.args = { pending, (cmd.args or {})[2] }
        if op == "verbosegiveitem" then pending = nil end
        return nextFn(ctx, op, row.args, row)
      end
      return nextFn(ctx, op, args, cmd)
    end, HookOrder.of("script.command", "BugContest"))
  end
  if Log then
    Log.say("bug contest: %d wild rows, %d rivals, Polished's score", #Engine.MONS, #Engine.CONTESTANTS)
  end
  return true
end

return BugContest
