-- Polished's berries in the running game (docs/dev/phase4-plan.md,
-- PR 6c), and the berry abilities.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/berries.lua
--
-- Real species and Polished's own berries from the cache, on the engine's
-- random: a Sitrus Berry under half HP, a Cheri Berry against Thunder Wave,
-- a Liechi Berry in a pinch, a Jaboca Berry on a contact hit, Bug Bite on a
-- Sitrus Berry, a Leppa Berry at the end of a real turn, and the eaten
-- berry gone after the battle.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")


return function(game)
  L.open("berries")
  L.U.wait(5)
  local data = game.data

  local function mon(species, level, moves, wild)
    local m = Mon.new(data, species, level or 20, { wild = wild })
    if moves then
      m.moves = {}
      for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 30, maxPp = 30 } end
    end
    return m
  end
  local function battle(a, b, party)
    game.save.party = party or { a }
    local x = Battle.new({ data = data, party = game.save.party, wild = b, save = game.save })
    return x, x.player, x.enemy
  end
  local function texts(b, events)
    local out = {}
    for _, e in ipairs(events or b:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
    return (table.concat(out, " / "):gsub("[\n\v]", " "))
  end
  local function has(line, word) return line:find(word, 1, true) ~= nil end
  local function full(m) return m.maxHp or m.stats.hp end

  -- Ten of Polished's berries keep Crystal's id in the engine.
  local Items = require("mods.gleaming_crystal.runtime.Items")
  local SITRUS, CHERI, LEPPA = Items.engineId("SITRUS_BERRY"), Items.engineId("CHERI_BERRY"), Items.engineId("LEPPA_BERRY")
  for _, id in ipairs({ SITRUS, CHERI, "LIECHI_BERRY", "JABOCA_BERRY", LEPPA }) do
    local def = data.items[id]
    L.check(def and def.heldEffect and def.pocket == "BERRIES", "%s is a berry with a held effect (%s)", id,
      tostring(def and def.heldEffect))
  end

  -- Sitrus Berry: a quarter back once a hit takes it under half.
  local b, p, e = battle(mon("SENTRET", 30, { "TACKLE" }), mon("RATTATA", 30, { "TACKLE" }, true))
  p.item = SITRUS
  p.hp = math.floor(full(p) / 2) + 1
  texts(b)
  b:useMove(e, p, "TACKLE")
  local line = texts(b)
  L.say("Tackle on a Sitrus Berry: %s (%d/%d)", line, p.hp, full(p))
  L.check(p.item == nil and has(line, "Sitrus Berry"), "Sitrus Berry: eaten under half HP")
  require("src.mods.Runtime").emit("battle.ended", { battle = b })
  L.check(p.item == nil, "Sitrus Berry: gone after the battle")

  -- Cheri Berry: paralysis cured at once.
  b, p, e = battle(mon("SENTRET", 30, { "TACKLE" }), mon("PIKACHU", 30, { "THUNDER_WAVE" }, true))
  p.item = CHERI
  texts(b)
  b:useMove(e, p, "THUNDER_WAVE")
  line = texts(b)
  L.say("Thunder Wave on a Cheri Berry: %s", line)
  L.check(p.status == nil and p.item == nil, "Cheri Berry: no paralysis left")

  -- Liechi Berry in a pinch.
  b, p, e = battle(mon("SENTRET", 30, { "TACKLE" }), mon("RATTATA", 30, { "TACKLE" }, true))
  p.item = "LIECHI_BERRY"
  p.hp, p.maxHp = 101, 400
  texts(b)
  b:useMove(e, p, "TACKLE")
  line = texts(b)
  L.say("Tackle on a Liechi Berry: %s", line)
  L.check((b.stages.player.attack or 0) == 1 and p.item == nil, "Liechi Berry: +1 Attack")

  -- Jaboca Berry: an eighth from a physical attacker.
  b, p, e = battle(mon("SENTRET", 30, { "TACKLE" }), mon("RATTATA", 30, { "TACKLE" }, true))
  p.item = "JABOCA_BERRY"
  p.hp, p.maxHp = 500, 500
  texts(b)
  b:useMove(e, p, "TACKLE")
  line = texts(b)
  L.say("Tackle on a Jaboca Berry: %s (Rattata %d/%d)", line, e.hp, full(e))
  L.check(full(e) - e.hp == math.floor(full(e) / 8) and p.item == nil, "Jaboca Berry: an eighth back")

  -- Bug Bite on a Sitrus Berry.
  b, p, e = battle(mon("LEDYBA", 30, { "BUG_BITE" }), mon("RATTATA", 30, { "TACKLE" }, true))
  e.item = SITRUS
  e.hp, e.maxHp = 500, 500
  p.hp = math.floor(full(p) / 2)
  local before = p.hp
  texts(b)
  b:useMove(p, e, "BUG_BITE")
  line = texts(b)
  L.say("Bug Bite on a Sitrus Berry: %s (Ledyba %d -> %d)", line, before, p.hp)
  L.check(e.item == nil and p.hp == before + math.floor(full(p) / 4),
    "Bug Bite: the Sitrus Berry's quarter for the user")

  -- Leppa Berry at the end of a real turn.
  b, p, e = battle(mon("SENTRET", 30, { "TACKLE", "GROWL" }), mon("RATTATA", 30, { "GROWL" }, true))
  p.item = LEPPA
  p.moves[2].pp = 0
  texts(b)
  line = texts(b, b:takeTurn({ kind = "move", move = "TACKLE" }))
  L.say("A turn with a Leppa Berry: %s", line)
  L.check(p.moves[2].pp == 10 and p.item == nil and has(line, "Growl"), "Leppa Berry: 10 PP for the move with none")

  L.pass("Polished's berries in battle")
end
