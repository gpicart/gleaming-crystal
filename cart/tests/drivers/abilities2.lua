-- Polished's abilities in the running game, part 2 (docs/dev/phase4-plan.md,
-- PR 5).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/abilities2.lua
--
-- Real species with their abilities, on the engine's own random: Elekid's
-- Static and Cubone's Cursed Body at about 30%, Wobbuffet's Shadow Tag and
-- Diglett's Arena Trap, Sentret's Run Away, Murkrow's Prankster, Natu's
-- Magic Bounce, Slowpoke's Regenerator, Tentacool's Rain Dish, Seel's Ice
-- Body, Yanma's Speed Boost, Voltorb's Aftermath, Zubat's Infiltrator.
-- Polished 3.3.0's: Drowzee's Bad Dreams, Hoppip's Wind Rider, Meganium's
-- Mega Sol, Mareep's Fluffy.
-- abilities.lua's sweep of every species and slot covers part 2 too.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

-- Polished 3.3.0's abilities, each on a species that has it.
local function additions330(k)
  local b, p, e = k.battle(k.mon("SENTRET", 20, 2, { "TACKLE" }), k.mon("DROWZEE", 20, 2, { "POUND" }, true))
  p.status, p.statusTurns = "sleep", 3
  k.texts(b)
  b:tickScreens()
  local line = k.texts(b)
  L.say("Bad Dreams: %s", (line:gsub("\n", " ")))
  L.check(k.maxHp(p) - p.hp == math.floor(k.maxHp(p) / 8) and k.has(line, "Bad Dreams") and k.has(line, "torment"),
    "Drowzee's Bad Dreams: an eighth from a sleeping foe")

  b, p, e = k.battle(k.mon("SENTRET", 20, 2, { "GUST" }), k.mon("HOPPIP", 20, 2, { "TACKLE" }, true))
  k.texts(b)
  b:useMove(p, e, "GUST")
  line = k.texts(b)
  L.say("Wind Rider: %s", (line:gsub("\n", " ")))
  L.check(e.hp == k.maxHp(e) and b.stages.enemy.attack == 1 and k.has(line, "Wind Rider"),
    "Hoppip's Wind Rider: Gust only raises its Attack")

  b, p, e = k.battle(k.mon("MEGANIUM", 20, 3, { "SOLARBEAM" }), k.mon("CHANSEY", 40, 1, { "POUND" }, true))
  k.texts(b)
  b:useMove(p, e, "SOLARBEAM")
  line = k.texts(b)
  L.say("Mega Sol: %s", (line:gsub("\n", " ")))
  L.check(e.hp < k.maxHp(e) and k.has(line, "Mega Sol") and not b:volatile(p).chargeMove,
    "Meganium's Mega Sol: Solar Beam hits at once")

  local user, mareep = k.mon("SENTRET", 60, 2, { "EMBER" }), k.mon("MAREEP", 20, 1, { "TACKLE" }, true)
  local function ember(slot)
    mareep.dvs.abilitySlot = slot
    local x, a, d = k.battle(user, mareep)
    x.random = function(n) return n - 1 end
    return (x:hitOnce(a, d, x:moveDef("EMBER"), { calculateOnly = true, moveId = "EMBER" }))
  end
  local plain, fluffy = ember(1), ember(2)
  L.check(math.abs(fluffy - plain * 2) <= 2, "Mareep's Fluffy: Ember does double (%d, %d)", plain, fluffy)
end

return function(game)
  L.open("abilities2")
  L.U.wait(5)
  local data = game.data

  local function mon(species, level, slot, moves, wild)
    local m = Mon.new(data, species, level or 20, { wild = wild })
    if slot then m.dvs.abilitySlot = slot end
    if moves then
      m.moves = {}
      for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 20, maxPp = 20 } end
    end
    return m
  end
  local function battle(a, b, party)
    game.save.party = party or { a }
    local x = Battle.new({ data = data, party = game.save.party, wild = b, save = game.save })
    return x, x.player, x.enemy
  end
  local function texts(b)
    local out = {}
    for _, e in ipairs(b:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
    return table.concat(out, " / ")
  end
  local function has(line, word) return line:find(word, 1, true) ~= nil end
  local function maxHp(m) return m.maxHp or m.stats.hp end

  -- Static and Cursed Body: about 30% over many hits.
  local n, static, cursed = 120, 0, 0
  for _ = 1, n do
    local b, p, e = battle(mon("SENTRET", 20, 2, { "TACKLE" }), mon("ELEKID", 20, 1, { "LEER" }, true))
    b:useMove(p, e, "TACKLE")
    if p.status == "paralyze" then static = static + 1 end
    b, p, e = battle(mon("SENTRET", 20, 2, { "TACKLE" }), mon("CUBONE", 20, 2, { "GROWL" }, true))
    b:useMove(p, e, "TACKLE")
    if b:volatile(p).disabled == "TACKLE" then cursed = cursed + 1 end
  end
  L.say("Static %d/%d, Cursed Body %d/%d", static, n, cursed, n)
  L.check(static >= n * 0.15 and static <= n * 0.45, "Elekid's Static paralyzes about 30%% of the contact hits (%d/%d)",
    static, n)
  L.check(cursed >= n * 0.15 and cursed <= n * 0.45, "Cubone's Cursed Body disables about 30%% of the time (%d/%d)",
    cursed, n)

  local b, p, e = battle(mon("SENTRET", 20, 2, { "TACKLE" }), mon("WOBBUFFET", 20, 1, { "COUNTER" }, true))
  L.check(b:switchLocked() and b:tryRun() == false, "Wobbuffet's Shadow Tag: no switching, no running")
  b = battle(mon("SENTRET", 20, 1, { "TACKLE" }), mon("WOBBUFFET", 20, 1, { "COUNTER" }, true))
  local line
  L.check(b:tryRun() == true, "Sentret's Run Away gets out of Shadow Tag")
  b = battle(mon("PIDGEY", 20, 1, { "TACKLE" }), mon("DIGLETT", 20, 2, { "SCRATCH" }, true))
  local free = not b:switchLocked()
  b = battle(mon("SENTRET", 20, 2, { "TACKLE" }), mon("DIGLETT", 20, 2, { "SCRATCH" }, true))
  L.check(free and b:switchLocked(), "Diglett's Arena Trap holds Sentret, not Pidgey")

  b, p, e = battle(mon("MURKROW", 20, 3, { "LEER" }), mon("ELECTABUZZ", 40, 1, { "QUICK_ATTACK" }, true))
  L.check(b:orderOf("LEER", "TACKLE") == "player", "Murkrow's Prankster: Leer before a faster Electabuzz")
  b, p, e = battle(mon("MURKROW", 20, 3, { "LEER" }), mon("UMBREON", 20, 1, { "TACKLE" }, true))
  texts(b)
  b:useMove(p, e, "LEER")
  line = texts(b)
  L.check((b.stages.enemy.defense or 0) == 0 and has(line, "affect"), "Prankster's Leer does nothing to Umbreon (Dark)")

  b, p, e = battle(mon("SENTRET", 20, 2, { "GROWL" }), mon("NATU", 20, 3, { "PECK" }, true))
  texts(b)
  b:useMove(p, e, "GROWL")
  line = texts(b)
  L.say("Natu against Growl: %s", (line:gsub("\n", " ")))
  L.check((b.stages.player.attack or 0) == -1 and (b.stages.enemy.attack or 0) == 0 and has(line, "Magic Bounce"),
    "Natu's Magic Bounce sends Growl back")

  local slowpoke = mon("SLOWPOKE", 20, 3, { "TACKLE" })
  b = battle(slowpoke, mon("SENTRET", 20, 2, { "TACKLE" }, true), { slowpoke, mon("CYNDAQUIL", 20, 1, { "TACKLE" }) })
  slowpoke.hp = 5
  b:switch(2)
  L.check(slowpoke.hp == 5 + math.floor(maxHp(slowpoke) / 3),
    "Slowpoke's Regenerator: a third back on the way out (%d)",
    slowpoke.hp)

  b, p, e = battle(mon("TENTACOOL", 20, 3, { "BUBBLE" }), mon("SENTRET", 20, 2, { "TACKLE" }, true))
  p.hp = 5
  b.weather, b.weatherTurns = "rain", 5
  b:tickWeather()
  L.check(p.hp == 5 + math.floor(maxHp(p) / 16), "Tentacool's Rain Dish: 1/16 in the rain (%d)", p.hp)

  b, p, e = battle(mon("SEEL", 20, 3, { "TACKLE" }), mon("SENTRET", 20, 2, { "TACKLE" }, true))
  p.hp = 5
  b.weather, b.weatherTurns = "hail", 5
  b:tickWeather()
  L.check(p.hp == 5 + math.floor(maxHp(p) / 16) and e.hp < maxHp(e), "Seel's Ice Body: no hail damage, 1/16 back")

  b, p, e = battle(mon("YANMA", 10, 1, { "TACKLE" }), mon("SENTRET", 40, 2, { "GROWL" }, true))
  texts(b)
  local events = b:takeTurn({ kind = "move", move = "TACKLE" })
  local seen = {}
  for _, ev in ipairs(events or {}) do if ev.text then seen[#seen + 1] = tostring(ev.text) end end
  line = table.concat(seen, " / ")
  L.check((b.stages.player.speed or 0) == 1 and has(line, "Speed Boost"), "Yanma's Speed Boost: +1 Speed after a turn")

  b, p, e = battle(mon("SENTRET", 30, 2, { "TACKLE" }), mon("VOLTORB", 20, 3, { "TACKLE" }, true))
  e.hp = 1
  b:useMove(p, e, "TACKLE")
  L.check(maxHp(p) - p.hp == math.floor(maxHp(p) / 4), "Voltorb's Aftermath: a quarter off Sentret (%d of %d)",
    maxHp(p) - p.hp, maxHp(p))

  b, p, e = battle(mon("ZUBAT", 20, 3, { "BITE" }), mon("SENTRET", 20, 2, { "TACKLE" }, true))
  b:volatile(e).substitute = 20
  b:useMove(p, e, "BITE")
  L.check(e.hp < maxHp(e) and b:volatile(e).substitute == 20, "Zubat's Infiltrator bites through the Substitute")

  additions330({ mon = mon, battle = battle, texts = texts, has = has, maxHp = maxHp })

  L.pass("Polished's abilities, part 2")
end
