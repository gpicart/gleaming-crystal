-- Polished's abilities in the running game (docs/dev/phase4-plan.md,
-- PR 4: part 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/abilities.lua
--
-- 1. Every species, in each of its three ability slots, fights a short
--    battle with the engine's random: no Lua error and no hook failing.
-- 2. The real species with their abilities: Gastly's Levitate, Geodude's
--    Sturdy, Growlithe's Intimidate, Chinchou's Volt Absorb, Psyduck's
--    Cloud Nine, Tentacool's Liquid Ooze, Natu's Synchronize, Hoothoot's
--    Insomnia, Pidgey's Keen Eye against Sand Attack.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

return function(game)
  L.open("abilities")
  L.U.wait(5)
  local data = game.data
  local Abilities = require("mods.gleaming_crystal.runtime.battle.Abilities")

  local function mon(species, level, slot, moves, wild)
    local m = Mon.new(data, species, level or 20, { wild = wild })
    if slot then m.dvs.abilitySlot = slot end
    if moves then
      m.moves = {}
      for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 20, maxPp = 20 } end
    end
    return m
  end
  local function battle(a, b)
    game.save.party = { a }
    local x = Battle.new({ data = data, party = game.save.party, wild = b, save = game.save })
    return x, x.player, x.enemy
  end
  local function texts(b)
    local out = {}
    for _, e in ipairs(b:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
    return table.concat(out, " / ")
  end
  local function has(line, word) return line:find(word, 1, true) ~= nil end

  -- 1. Every species and slot.
  local warnings, errors, count = 0, {}, 0
  local Logger = require("src.core.Logger")
  local warn = Logger.warn
  Logger.warn = function(fmt, ...)
    local line = tostring(fmt):format(...)
    if line:find("hook") then
      warnings = warnings + 1
      if warnings <= 5 then L.say("warning: %s", line) end
    end
    return warn(fmt, ...)
  end
  local ids = {}
  for id, def in pairs(data.pokemon) do
    if type(def) == "table" and def.baseStats and def.id then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local seen = {}
  for _, id in ipairs(ids) do
    for slot = 1, 3 do
      local ok, err = pcall(function()
        local me = mon(id, 25, slot)
        local foe = mon(ids[(count % #ids) + 1], 25, (count % 3) + 1, nil, true)
        local b = battle(me, foe)
        seen[Abilities.raw(b, me) or "none"] = true
        for _ = 1, 3 do
          if b.over then break end
          local move = (b.player.moves[1] and b.player.moves[1].id) or "TACKLE"
          b:takeTurn({ kind = "move", move = move })
          b:takeEvents()
        end
      end)
      count = count + 1
      if not ok and #errors < 8 then errors[#errors + 1] = id .. "/" .. slot .. ": " .. tostring(err) end
    end
  end
  Logger.warn = warn
  local kinds = 0
  for _ in pairs(seen) do kinds = kinds + 1 end
  for _, e in ipairs(errors) do L.say("error: %s", e) end
  L.check(#errors == 0, "%d battles, every species in every slot (%d abilities), with no Lua error", count, kinds)
  L.check(warnings == 0, "and no hook failing (%d)", warnings)

  -- 2. The real species.
  local b, p, e = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("GASTLY", 20, 1, { "LICK" }, true))
  texts(b)
  local hp = e.hp
  b:useMove(p, e, "MUD_SLAP")
  local line = texts(b)
  L.say("Gastly against Mud-Slap: %s", line:gsub("\n", " "))
  L.check(e.hp == hp and has(line, "Levitate"), "Gastly's Levitate: Mud-Slap does nothing")

  b, p, e = battle(mon("CYNDAQUIL", 60, 1, { "TACKLE" }), mon("GEODUDE", 5, 2, { "TACKLE" }, true))
  texts(b)
  p.stats.attack = 999
  b:useMove(p, e, "STRENGTH")
  line = texts(b)
  L.check(e.hp == 1 and has(line, "Sturdy"), "Geodude's Sturdy: a KO from full leaves 1 HP (%d)", e.hp)

  b, p, e = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("GROWLITHE", 20, 1, { "BITE" }, true))
  line = texts(b)
  L.check((b.stages.player.attack or 0) == -1 and has(line, "Intimidate"),
    "Growlithe's Intimidate at the start: -1 Attack")

  b, p, e = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("CHINCHOU", 20, 1, { "BUBBLE" }, true))
  texts(b)
  e.hp = 5
  b:useMove(p, e, "THUNDERSHOCK")
  L.check(e.hp == 5 + math.floor(e.maxHp / 4), "Chinchou's Volt Absorb heals a quarter (%d)", e.hp)

  b, p, e = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("PSYDUCK", 20, 2, { "SCRATCH" }, true))
  b.weather, b.weatherTurns = "rain", 5
  L.check(Abilities.weather(b) == nil, "Psyduck's Cloud Nine: the rain does nothing")

  -- The weather abilities and moves say Polished's lines (the playtest saw
  -- the label "DownpourText" printed when Drizzle started the rain), and the
  -- weather ends with them too.
  local function weatherLines()
    local wb, wp, we, said
    local WEATHER_LINES = {
      { "DRIZZLE", "rain", "It started\nto rain!", "The rain stopped." },
      { "DROUGHT", "sun", "The sunlight\nturned harsh!", "The sunlight\nfaded." },
      { "SAND_STREAM", "sandstorm", "A sandstorm\nbrewed!", "The sandstorm\nsubsided." },
      { "SNOW_WARNING", "hail", "It started to\nhail!", "The hail stopped." },
    }
    local function says(text, words)
      local flat = function(x) return (x:gsub("[\n\v\f]", " ")) end
      return flat(text):find(flat(words), 1, true) ~= nil
    end
    for _, row in ipairs(WEATHER_LINES) do
      wb, wp = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("RATTATA", 20, 1, { "TACKLE" }, true))
      texts(wb)
      wb.weather = nil
      Abilities.ENTRY[row[1]](wb, wp)
      said = texts(wb)
      L.check(wb.weather == row[2] and says(said, row[3]) and not has(said, "Text"),
        "%s: %q", row[1], said)
      wb.weatherTurns = 1
      wb:tickWeather()
      said = texts(wb)
      L.check(wb.weather == nil and says(said, row[4]) and not has(said, "Text"), "%s ends: %q", row[2], said)
    end
    wb, wp, we = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("RATTATA", 20, 1, { "TACKLE" }, true))
    texts(wb)
    wb:useMove(wp, we, "RAIN_DANCE")
    said = texts(wb)
    L.check(wb.weather == "rain" and says(said, "It started\nto rain!"), "Rain Dance: %q", said)
  end
  weatherLines()

  b, p, e = battle(mon("ODDISH", 20, 1, { "ABSORB" }), mon("TENTACOOL", 20, 2, { "POISON_STING" }, true))
  texts(b)
  hp = p.hp
  b:useMove(p, e, "ABSORB")
  line = texts(b)
  L.check(p.hp < hp and has(line, "ooze"), "Tentacool's Liquid Ooze: Absorb hurts Oddish")

  -- Will-O-Wisp is 85% accurate: a few battles until it lands.
  for _ = 1, 20 do
    b, p, e = battle(mon("SENTRET", 20, 1, { "TACKLE" }), mon("NATU", 20, 1, { "PECK" }, true))
    texts(b)
    b:useMove(p, e, "WILL_O_WISP")
    if e.status then break end
  end
  L.check(e.status == "burn" and p.status == "burn",
    "Natu's Synchronize gives Will-O-Wisp's burn back to Sentret (%s/%s)",
    tostring(e.status), tostring(p.status))

  b, p, e = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("HOOTHOOT", 20, 1, { "PECK" }, true))
  texts(b)
  b:useMove(p, e, "HYPNOSIS")
  L.check(e.status == nil, "Hoothoot's Insomnia: Hypnosis does nothing")

  b, p, e = battle(mon("CYNDAQUIL", 20, 1, { "TACKLE" }), mon("PIDGEY", 20, 1, { "TACKLE" }, true))
  texts(b)
  b:useMove(p, e, "SAND_ATTACK")
  line = texts(b)
  L.check((b.stages.enemy.accuracy or 0) == 0 and has(line, "Keen Eye"), "Pidgey's Keen Eye keeps its accuracy")

  L.pass("Polished's abilities, part 1")
end
