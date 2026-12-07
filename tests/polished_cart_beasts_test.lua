-- Polished's roaming beasts and legendary checks (cart/runtime/Beasts.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Beasts = dofile("cart/runtime/Beasts.lua")
local Roamers = require("src.core.gen2.Roamers")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local order = { "ENGINE_A", "ENGINE_PLAYER_CAUGHT_HO_OH", "ENGINE_PLAYER_CAUGHT_LUGIA", "ENGINE_PLAYER_CAUGHT_RAIKOU",
  "ENGINE_PLAYER_CAUGHT_ENTEI", "ENGINE_PLAYER_CAUGHT_SUICUNE" }
eq(Beasts.flagOf(order, "RAIKOU"), 3, "Raikou's flag by name")
local flags = {}
local function get(f) return flags[f] end
eq(Beasts.check(Beasts.GROUPS.SpecialBeastsCheck, order, get), 0, "no beast caught")
flags[3], flags[4] = true, true
eq(Beasts.check(Beasts.GROUPS.SpecialBeastsCheck, order, get), 0, "two of three is not all")
flags[5] = true
eq(Beasts.check(Beasts.GROUPS.SpecialBeastsCheck, order, get), 1, "all three")
eq(Beasts.check(Beasts.GROUPS.SpecialBirdsCheck, order, get), 0, "a flag the order lacks is never set")

-- The engine's roster from the cache's.
local handlers, listeners = {}, {}
local cache = { data = function(_, name)
  if name == "encounters" then
    return { roamMons = { { species = "RAIKOU", level = 40, map = "ROUTE_42" }, { species = "ENTEI", level = 40, map = "ROUTE_37" } },
      roamMaps = { { map = "ROUTE_42", to = { "ROUTE_37" } }, { map = "ROUTE_37", to = { "ROUTE_42" } } } }
  end
  if name == "constants" then return { engineFlagOrder = order } end
end }
local set = {}
local world = { engineFlag = function(_, f) return set[f] end, setEngineFlag = function(_, f, v) set[f] = v end }
local mod = { game = { world = world }, events = { on = function(_, name, fn) listeners[name] = fn end } }
Beasts.apply(mod, cache, { HANDLERS = handlers })
local save = {}
Roamers.init(save, { force = true })
eq(#save.roamers, 2, "InitRoamMons seeds two beasts")
eq(save.roamers[2].map, "ROUTE_37", "Entei on Route 37")
eq(#Roamers.mapTable(), 2, "the cache's roam maps")
listeners["battle.ended"]({ result = "caught", battle = { battle = { enemy = { species = "ENTEI" } } } })
eq(set[4], true, "a caught Entei sets ENGINE_PLAYER_CAUGHT_ENTEI")
listeners["battle.ended"]({ result = "win", battle = { battle = { enemy = { species = "RAIKOU" } } } })
eq(set[3], nil, "a beaten Raikou does not")
local vm = {}
handlers.SpecialBeastsCheck(vm)
eq(vm.scriptVar, 0, "SpecialBeastsCheck after one")
eq(handlers.BeastsCheck, handlers.SpecialBeastsCheck, "also under the engine's name the cache routes it to")


-- RespawnOneOffs: a beaten beast comes back at 50 on its first route.
local caughtSet, events = {}, {}
local rs = { roamers = { { species = nil, map = nil, hp = 0 }, { species = "ENTEI", level = 40, map = "ROUTE_38", hp = 99 }, {} } }
local back = Beasts.respawn(rs, function(sp) return caughtSet[sp] end, function(n) return events[n] end)
eq(#back, 1, "only the beaten Raikou comes back (Suicune was never fought)")
eq(rs.roamers[1].species == "RAIKOU" and rs.roamers[1].level == 50 and rs.roamers[1].map == "ROUTE_42", true,
  "Raikou L50 on Route 42")
eq(rs.roamers[2].map, "ROUTE_38", "a roaming Entei is left where it is")
rs.roamers[1] = {}
caughtSet.RAIKOU = true
events[717] = true
back = Beasts.respawn(rs, function(sp) return caughtSet[sp] end, function(n) return events[n] end)
eq(table.concat(back, ","), "SUICUNE", "a caught Raikou stays caught; a fought Suicune comes back")
eq(rs.roamers[3].map, "ROUTE_38", "Suicune on Route 38")

-- Who flees: Polished's TryEnemyFlee lets only a roaming battle go.
do
  local Battle = require("src.battle.gen2.Battle")
  local function wild(species, roaming, rolls)
    local i = 0
    return setmetatable({ wild = true, roaming = roaming, player = {}, enemy = { species = species },
      random = function() i = i + 1; return (rolls or {})[i] or 0 end }, Battle)
  end
  for _, sp in ipairs({ "DELIBIRD", "TEDDIURSA", "ARTICUNO", "EEVEE", "HERACROSS", "RAIKOU", "SUICUNE" }) do
    local b = wild(sp, nil, { 0, 0, 0 })
    local fled = false
    for _ = 1, 3 do fled = fled or b:tryEnemyFlee() end
    eq(fled, false, sp .. " in a wild battle never flees, even on the lowest roll")
  end
  for slot, sp in ipairs({ "RAIKOU", "ENTEI", "SUICUNE" }) do
    local b = wild(sp, slot, { 63, 64 })
    b.endBattle = function(self, how) self.over, self.outcome = true, how end
    b.emit = function() end
    b.romText = function() return "" end
    b.monName = function() return sp end
    eq(b:tryEnemyFlee(), true, "a roaming " .. sp .. " flees under the roll")
    b.over = false
    eq(b:tryEnemyFlee(), false, "a roaming " .. sp .. " stays on the other half")
  end
  local b = wild("SUICUNE", 3)
  b.enemy.status = "sleep"
  eq(b:tryEnemyFlee(), false, "an asleep roamer stays")
  local t = setmetatable({ wild = false, enemy = { species = "DELIBIRD" } }, Battle)
  eq(t:tryEnemyFlee(), false, "a trainer's Delibird never flees")
end

print(("polished_cart_beasts_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
