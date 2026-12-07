-- Phase 27, PR 2: the practice dummy (cart/runtime/HouseDummy.lua): the
-- targets (seen species, the Pokedex's order), the level, the target's
-- DVs and nature, the save put back in place counter by counter, and the
-- battle's wraps on a stand-in Battle: the foe never acts, a hit's line,
-- no faint, the refill, RUN, a ball refused.  The battle in the running
-- game is the dummy driver's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Dummy = require("cart.runtime.HouseDummy")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the targets
local pokemon = { PIDGEY = { index = 16 }, BULBASAUR = { index = 1 }, ZUBAT = { index = 41 }, ODD = {} }
local save = { pokedex = { seen = { ZUBAT = true, PIDGEY = true, BULBASAUR = true, ODD = true, MISSINGNO = true } } }
eq(table.concat(Dummy.targets(save, pokemon), ","), "BULBASAUR,PIDGEY,ZUBAT",
  "seen, in the Pokedex's order, known species only")
eq(#Dummy.targets({}, pokemon), 0, "nothing seen")
eq(Dummy.level({ { level = 12 }, { level = 40, isEgg = true }, { level = 31 } }), 31, "the highest, eggs out")
eq(Dummy.level({}), 5, "no party: 5")
local dvs = Dummy.dress({ hp = 3, attack = 2, nature = "ADAMANT", abilitySlot = 3, shiny = true })
check(dvs.hp == 15 and dvs.attack == 15 and dvs.specialDefense == 15, "DVs 15")
eq(dvs.nature, "HARDY", "a neutral nature")
eq(dvs.abilitySlot, 1, "the first ability")
eq(dvs.shiny, false, "never shiny")
eq(Dummy.hitLine(123, 273), "123 damage, 45%", "a hit's line")
eq(Dummy.hitLine(400, 100), "400 damage, 400%", "uncapped")
eq(Dummy.hitLine(63, 210, true), "In all: 63, 30%", "the total")
for key, line in pairs(Dummy.TEXT) do
  local filled = line:gsub("%%d", "999"):gsub("%%%%", "%%")
  for part in (filled .. "\n"):gmatch("([^\n\v\f]*)[\n\v\f]") do
    check(#part <= 18, ("%s: %q fits"):format(key, part))
  end
end

-- ------------------------------------------------------------ the save
local mon = { species = "QUILAVA", hp = 80, maxHp = 80, pp = { 35, 25 }, status = nil, item = "CHARCOAL",
  happiness = 120, statExp = { attack = 4 } }
local s = {
  party = { mon }, inventory = { POTION = 3 }, player = { money = 5000, name = "KRIS" },
  pokedex = { seen = { QUILAVA = true }, caught = { QUILAVA = true } },
  gleamingCounters = { battles = 7 }, gleamingRecords = { wild = 3 }, gleamingMissions = { done = 1 },
  playTime = 100, rtc = { day = 3 },
}
local snap = Dummy.snapshot(s)
-- The battle changes everything it can.
mon.hp, mon.pp[1], mon.status, mon.item, mon.happiness, mon.statExp.attack = 0, 10, "PSN", nil, 119, 8
mon.fresh = true
s.inventory.POTION, s.inventory.ULTRA_BALL = 1, 5
s.player.money = 4000
s.pokedex.seen.EXEGGCUTE = true
s.gleamingCounters.battles = 8
s.gleamingCounters.wild = 1
s.gleamingRecords.wild = 4
s.gleamingMissions.done = 2
s.gleamingNew = { x = 1 }
s.playTime, s.rtc.day = 160, 4
local partyTable, monTable = s.party, s.party[1]
check(Dummy.restore(s, snap), "restored")
check(s.party == partyTable and s.party[1] == monTable, "the party's tables kept")
eq(mon.hp, 80, "HP back")
eq(mon.pp[1], 35, "PP back")
eq(mon.status, nil, "status back")
eq(mon.item, "CHARCOAL", "the item back")
eq(mon.happiness, 120, "happiness back")
eq(mon.statExp.attack, 4, "EVs back")
eq(mon.fresh, nil, "a new key gone")
eq(s.inventory.POTION, 3, "the bag back")
eq(s.inventory.ULTRA_BALL, nil, "nothing new in the bag")
eq(s.player.money, 5000, "the money back")
eq(s.pokedex.seen.EXEGGCUTE, nil, "the Pokedex back")
eq(s.gleamingCounters.battles, 7, "the counters back")
eq(s.gleamingCounters.wild, nil, "no new counter")
eq(s.gleamingRecords.wild, 3, "RECORDS back")
eq(s.gleamingMissions.done, 1, "the missions back")
eq(s.gleamingNew, nil, "a new save key gone")
eq(s.playTime, 160, "the play time kept")
eq(s.rtc.day, 4, "the clock kept")

-- ------------------------------------------------------------ the battle's wraps
local B = {}
B.__index = B
function B.new() return setmetatable({ events = {}, turn = 0 }, B) end
function B:emit(e) self.events[#self.events + 1] = e end
function B:takeEvents() local e = self.events self.events = {} return e end
function B:volatile(m) m.v = m.v or {} return m.v end
function B:enemyTrySwitchOrItem() return false end
function B:dealDamage(_, defender, damage) defender.hp = math.max(0, defender.hp - damage) return damage end
function B:resolveFaints() if self.enemy.hp <= 0 then self.over = true self.won = true return true end return false end
function B:tryRun() return false end
function B:endBattle(o) self.over = true self.outcome = o end
function B:heal(m, n) m.hp = m.hp + n self:emit({ kind = "heal", amount = n }) return n end
function B:takeTurn(action)
  self.turn = self.turn + 1
  local acted = self:enemyTrySwitchOrItem()
  self.enemyActed = acted
  for _, d in ipairs(action.hits or {}) do self:dealDamage(self.player, self.enemy, d) end
  self:resolveFaints()
  return self:takeEvents()
end
local BS = {}
function BS:useItem(id) self.used = id end
Dummy.patch(B, BS)

local plain = B.new()
plain.player, plain.enemy = { hp = 50 }, { hp = 30, maxHp = 30 }
plain:takeTurn({ hits = { 40 } })
check(plain.over and plain.won, "an ordinary battle is untouched")

Dummy.state.pending = { species = "RHYDON", level = 40 }
local b = B.new()
Dummy.state.pending = nil
check(b.cartDummy, "the dummy's battle is marked")
b.player, b.enemy = { hp = 50 }, { hp = 200, maxHp = 200 }
local ev = b:takeTurn({ hits = { 90 } })
eq(b.enemyActed, true, "the foe never acts")
local lines = {}
for _, e in ipairs(ev) do if e.kind == "message" then lines[#lines + 1] = e.text end end
eq(lines[1], "90 damage, 45%", "the hit's line")
eq(lines[#lines], Dummy.TEXT.still, "the dummy's turn")
eq(b.enemy.hp, 200, "refilled at the turn's end")
ev = b:takeTurn({ hits = { 500 } })
check(not b.over, "a knock-out hit does not end it")
lines = {}
for _, e in ipairs(ev) do if e.kind == "message" then lines[#lines + 1] = e.text end end
eq(lines[1], "500 damage, 250%", "the hit's real damage")
eq(b.enemy.hp, 200, "refilled again")
ev = b:takeTurn({ hits = { 20, 22, 21 } })
lines = {}
for _, e in ipairs(ev) do if e.kind == "message" then lines[#lines + 1] = e.text end end
eq(#lines, 5, "three hits, the total, the dummy's line")
eq(lines[4], "In all: 63, 31%", "the multi-hit total")
check(b:tryRun(), "RUN always leaves")
eq(b.outcome, "run", "ran")
local st = { battle = b, game = { data = { items = { POKE_BALL = { pocket = "BALL" }, POTION = { pocket = "ITEM" } } } } }
-- The `item.use` link (phase 36, PR 3).
local link
Dummy.patch(B, BS, { hooks = { wrap = function(_, chain, fn) if chain == "item.use" then link = fn end end } })
local function use(id) return link(function(_, s2, i) s2.used = i end, st.game, st, id) end
check(link ~= nil, "a link on item.use")
use("POKE_BALL")
eq(st.used, nil, "a ball refused")
eq(st.message, Dummy.TEXT.ball, "its line")
use("POTION")
eq(st.used, "POTION", "a Potion is used")

-- ------------------------------------------------------------ the talk
local function talk(opts)
  local ops, shown = {}, {}
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end, battleOutcome = opts.outcome }
  local sv = opts.save
  local run = function(op, _row)
    ops[#ops + 1] = op
    if op == "startbattle" and opts.during then opts.during(sv) end
  end
  local out = Dummy.talk(vm, run, {
    save = sv, pokemon = pokemon,
    yesNo = function() return opts.yes ~= false end,
    choose = function(ids) return opts.pick and ids[opts.pick] or nil end,
  })
  return out, table.concat(ops, ","), table.concat(shown, "|")
end
local ts = { pokedex = { seen = { PIDGEY = true, ZUBAT = true } }, party = { { level = 22, hp = 10 } },
  gleamingCounters = { battles = 1 } }
local out, ops = talk({ save = ts, pick = 2, during = function(sv)
  sv.party[1].hp = 0
  sv.gleamingCounters.battles = 2
end })
eq(out, "fought:ZUBAT", "the second seen species")
check(ops:find("loadvar,loadwildmon,startbattle,reloadmapafterbattle", 1, true), "the battle's ops: " .. ops)
eq(Dummy.state.last.level, 22, "at the party's level")
eq(ts.party[1].hp, 10, "the party as it was")
eq(ts.gleamingCounters.battles, 1, "no counter moved")
eq(Dummy.state.pending, nil, "nothing pending after")
out, ops = talk({ save = ts, pick = 1, outcome = "lose" })
check(ops:find("reloadmap", 1, true) and not ops:find("afterbattle", 1, true), "a lost battle: reloadmap")
eq((talk({ save = ts, yes = false })), "no", "NO")
eq((talk({ save = ts })), "cancel", "B on the list")
eq((talk({ save = { party = {} }, pick = 1 })), "none", "nothing seen: nothing to fight")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
