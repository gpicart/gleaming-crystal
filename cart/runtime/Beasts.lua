-- Polished's roaming beasts and the legendary checks.
--
-- The engine's src/core/gen2/Roamers.lua runs Crystal's roamers: the roam
-- walk, the encounter roll, the HP kept between battles.  It reads its
-- roster and maps from `data.gen2Encounters.roamMons` and `.roamMaps`, which
-- the cart's encounters registry does not fill, so it seeded Crystal's three
-- beasts.  Polished's InitRoamMons (engine/overworld/wildmons.asm) seeds two:
-- Raikou on Route 42 and Entei on Route 37, at level 40; Suicune waits at
-- the Tin Tower after the Elite Four.  The cart gives the engine the
-- cache's roster and maps (data/wild/roammon_maps.asm, the same sixteen
-- rows as Crystal's).
--
-- Polished's scripts ask which legendaries were caught with
-- SpecialBeastsCheck, SpecialBirdsCheck and SpecialDuoCheck
-- (engine/pokemon/search.asm): TRUE when every bit of the group is set in
-- wPlayerCaught, the ENGINE_PLAYER_CAUGHT_* engine flags.  Polished's
-- roaming battle scripts (RoamingRaikouBattleScript and kin in
-- engine/overworld/events.asm) set the flag on a catch; the engine runs its
-- roaming battles itself, so the cart sets the flag when a battle with a
-- roaming beast ends in a catch.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Beasts = {}

Beasts.GROUPS = {
  SpecialBeastsCheck = { "RAIKOU", "ENTEI", "SUICUNE" },
  SpecialBirdsCheck = { "ARTICUNO", "ZAPDOS", "MOLTRES" },
  SpecialDuoCheck = { "HO_OH", "LUGIA" },
}
Beasts.ROAMERS = { RAIKOU = true, ENTEI = true, SUICUNE = true }

-- The engine flag number of ENGINE_PLAYER_CAUGHT_<species>, or nil.
function Beasts.flagOf(order, species)
  local want = "ENGINE_PLAYER_CAUGHT_" .. tostring(species)
  for i, name in ipairs(order or {}) do
    if name == want then return i - 1 end
  end
  return nil
end

-- TRUE (1) when every member's flag is set.
function Beasts.check(group, order, get)
  for _, species in ipairs(group) do
    local flag = Beasts.flagOf(order, species)
    if not (flag and get(flag)) then return 0 end
  end
  return 1
end

-- RespawnOneOffs (engine/events/specials.asm), the beasts' part: the Hall
-- of Fame runs it on every win, and a beast that was beaten (its slot is
-- empty) and never caught comes back at level 50 on its first route, with
-- new stats.  Suicune only once it was fought (EVENT_FOUGHT_SUICUNE).
Beasts.RESPAWN = {
  { slot = 1, species = "RAIKOU", map = "ROUTE_42" },
  { slot = 2, species = "ENTEI", map = "ROUTE_37" },
  { slot = 3, species = "SUICUNE", map = "ROUTE_38", foughtEvent = 717 },
}
Beasts.RESPAWN_LEVEL = 50

-- `caught(species)` and `event(n)` answer the flags; returns the respawned
-- species.
function Beasts.respawn(save, caught, event)
  local out = {}
  if type(save) ~= "table" or type(save.roamers) ~= "table" then return out end
  for _, row in ipairs(Beasts.RESPAWN) do
    local fought = row.foughtEvent == nil or event(row.foughtEvent)
    local slot = save.roamers[row.slot]
    if fought and not caught(row.species) and not (slot and slot.species) then
      save.roamers[row.slot] = { species = row.species, level = Beasts.RESPAWN_LEVEL, map = row.map, hp = 0 }
      out[#out + 1] = row.species
    end
  end
  return out
end

-- The rest of RespawnOneOffs, in its order: the battle
-- facility's rematches reset, Steven and Cynthia back once their gifts were
-- taken, then each one-off legendary (and Sudowoodo) back unless caught.
-- Polished's event numbers (constants/event_flags.asm, counted from 0); the
-- caught flags by name through the engine-flag order.
Beasts.ONE_OFFS = {
  reset = { 1477, 1485, 1482, 1491, 1480, 1478, 1484 }, -- Flannery .. Piers again
  gifts = {
    -- EVENT_GOT_MUSCLE_BAND_FROM_STEVEN: Steven back in the Embedded Tower.
    { got = 2200, set = { 1883 }, reset = { 1884, 1464 } },
    -- EVENT_GOT_WISE_GLASSES_FROM_CYNTHIA: Cynthia back on the Mystri Stage.
    { got = 2202, set = { 1880 }, reset = { 1882, 1465 } },
  },
  caught = {
    { "SUDOWOODO", { 1738 } },              -- EVENT_ROUTE_36_SUDOWOODO
    { "BLOODMOON_URSALUNA", { 1873 } },
    { "ARTICUNO", { 2046 } },
    { "ZAPDOS", { 2048, 2047 } },
    { "MOLTRES", { 2049 } },
    { "MEWTWO", { 2050 } },
    { "MEW", { 2051 } },
    { "LUGIA", { 1813, 672 } },             -- the chamber's Lugia, EVENT_FOUGHT_LUGIA
    { "HO_OH", { 1812, 671, 2156 } },       -- the roof's Ho-Oh, fought, Eusine's house
    { "GALARIAN_ARTICUNO", { 139 } },
    { "GALARIAN_ZAPDOS", { 140 } },
    { "GALARIAN_MOLTRES", { 141 } },
  },
}

-- `events` is the VM's event table (get/set); `caught(name)` answers the
-- ENGINE_PLAYER_CAUGHT_<name> flag.  Returns the one-offs put back.
function Beasts.respawnOneOffs(events, caught)
  local back = {}
  if not events then return back end
  local O = Beasts.ONE_OFFS
  for _, n in ipairs(O.reset) do events:set(n, false) end
  for _, g in ipairs(O.gifts) do
    if events:get(g.got) then
      for _, n in ipairs(g.set) do events:set(n, true) end
      for _, n in ipairs(g.reset) do events:set(n, false) end
    end
  end
  for _, row in ipairs(O.caught) do
    if not caught(row[1]) then
      for _, n in ipairs(row[2]) do events:set(n, false) end
      back[#back + 1] = row[1]
    end
  end
  return back
end

-- Who flees a wild battle.  The engine runs Crystal's TryEnemyFlee: the
-- AlwaysFleeMons beasts always, and a 50% / 10% roll each turn for the
-- OftenFleeMons (Delibird, Teddiursa, Phanpy, Quagsire, Cubone and the three
-- birds) and SometimesFleeMons (Eevee, Dratini, Snubbull, Heracross...) of
-- Crystal's data/wild/flee_mons.asm.  Polished has no such lists: its
-- TryEnemyFlee (engine/battle/core.asm) only lets a BATTLETYPE_ROAMING
-- battle go, once EnemyCanFlee finds no trap, sleep or freeze.  So a wild
-- battle that is not a roaming one never flees, and in a roaming one every
-- beast does -- Suicune too, which Crystal's AlwaysFleeMons leaves out.  The
-- pins (Mean Look, a wrap, sleep, freeze, the trapping abilities) stay the
-- engine's and battle/Abilities2's.
--
-- A change of the cart's own over Polished, where a free beast always goes:
-- a roaming beast flees on a ROAMER_FLEE_ROLL / 256 roll each turn, so a
-- battle with one lasts four turns on average instead of one.
Beasts.ROAMER_FLEE_ROLL = 64  -- 25%
function Beasts.applyFlee(Roamers)
  local Battle = require("src.battle.gen2.Battle")
  local always = {}
  for species in pairs(Beasts.ROAMERS) do always[species] = true end
  Patch.swap(Roamers, "ALWAYS_FLEE", always)
  Patch.swap(Roamers, "OFTEN_FLEE", {})
  Patch.swap(Roamers, "SOMETIMES_FLEE", {})
  local tryEnemyFlee = Patch.original(Battle, "tryEnemyFlee")
  Patch.wrap(Battle, "tryEnemyFlee", function(self)
    if self.wild and not self.roaming then return false end
    if self.roaming then
      local roll = self.random and self.random(256) or math.random(256) - 1
      if roll >= Beasts.ROAMER_FLEE_ROLL then return false end
    end
    return tryEnemyFlee(self)
  end)
end

function Beasts.apply(mod, cache, Specials, Log)
  local Roamers = require("src.core.gen2.Roamers")
  local enc = cache:data("encounters") or {}
  local order = (cache:data("constants") or {}).engineFlagOrder or {}
  Beasts.order = order
  -- gen1recomp v0.4.7 has no Roamers.SPECIES or Roamers.MAPS any more:
  -- roster and mapTable read the encounters they are given.  The cart still
  -- answers both with the cache's rows.
  local roamers = 0
  if type(enc.roamMons) == "table" and #enc.roamMons > 0 then
    local rows = {}
    for i, r in ipairs(enc.roamMons) do rows[i] = { species = r.species, level = r.level or 40, map = r.map } end
    roamers = #rows
    Patch.replace(Roamers, "roster", function() return rows end)
  end
  if type(enc.roamMaps) == "table" and #enc.roamMaps > 0 then
    Patch.replace(Roamers, "mapTable", function() return enc.roamMaps end)
  end

  Beasts.applyFlee(Roamers)

  local function world() return mod.game and mod.game.world end
  for name, group in pairs(Beasts.GROUPS) do
    local function check(vm)
      local w = world()
      vm.scriptVar = w and Beasts.check(group, order, function(f) return w:engineFlag(f) end) or 0
    end
    Specials.HANDLERS[name] = check
    -- The cache names a special by the engine's name when the engine has one
    -- (DataRouting.specialNames): SpecialBeastsCheck is the engine's
    -- BeastsCheck, a stub that always answers FALSE.  The cart's answer goes
    -- under that name too.
    local bare = name:match("^Special(%u%w*)$")
    if bare then Specials.HANDLERS[bare] = check end
  end
  -- RespawnOneOffs: the one-offs first, then the beasts, as the ROM orders
  -- them (the beasts sit between Mew and Lugia; no flag is shared).
  Specials.HANDLERS.RespawnOneOffs = function(vm)
    local w = world()
    local save = w and w.game and w.game.save
    local function caught(species)
      local flag = Beasts.flagOf(order, species)
      return flag ~= nil and w ~= nil and w:engineFlag(flag) and true or false
    end
    local oneOffs = Beasts.respawnOneOffs(vm.events, caught)
    local back = Beasts.respawn(save, caught, function(n) return vm.events and vm.events:get(n) end)
    if Log then
      Log.say("RespawnOneOffs: %d one-offs not caught reset; beasts back: %s", #oneOffs,
        #back > 0 and table.concat(back, ", ") or "none")
    end
  end
  mod.events:on("battle.ended", function(ev)
    if not (ev and ev.result == "caught") then return end
    -- The engine emits it twice: the battle itself (ev.battle.enemy) and
    -- the battle screen around it (ev.battle.battle.enemy).
    local b = ev.battle
    local enemy = b and ((b.battle and b.battle.enemy) or b.enemy)
    local species = type(enemy) == "table" and enemy.species or nil
    local flag = Beasts.ROAMERS[species] and Beasts.flagOf(order, species)
    local w = world()
    if flag and w then
      w:setEngineFlag(flag, true)
      if Log then Log.say("beasts: %s caught, engine flag %d set", species, flag) end
    end
  end)
  if Log then Log.say("beasts: %d roamers (Polished's), the legendary checks", roamers) end
end

return Beasts
