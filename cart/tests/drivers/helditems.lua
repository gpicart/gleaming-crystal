-- Polished's held items in the running game (docs/dev/phase4-plan.md,
-- PR 6a).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/helditems.lua
--
-- Real species and Polished's own items from the cache, on the engine's
-- random: the damage items against the same hit without them, the Speed
-- items, Quick Claw at about 20%, the Choice and Assault Vest locks over a
-- real turn, King's Rock at about 10%, Safety Goggles against Spore,
-- Clear Amulet against Growl.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

return function(game)
  L.open("helditems")
  L.U.wait(5)
  local data = game.data

  local function mon(species, level, slot, moves, wild)
    local m = Mon.new(data, species, level or 20, { wild = wild })
    if slot then m.dvs.abilitySlot = slot end
    if moves then
      m.moves = {}
      for _, id in ipairs(moves) do m.moves[#m.moves + 1] = { id = id, pp = 30, maxPp = 30 } end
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
  local function average(b, user, target, moveId, n)
    local sum = 0
    for _ = 1, n do
      sum = sum + (b:hitOnce(user, target, b:moveDef(moveId), { calculateOnly = true, moveId = moveId }) or 0)
    end
    return sum / n
  end

  for _, id in ipairs({ "CHOICE_BAND", "CHOICE_SCARF", "LIFE_ORB", "ASSAULT_VEST", "QUICK_CLAW", "KINGS_ROCK",
      "SAFE_GOGGLES", "CLEAR_AMULET", "EVIOLITE", "IRON_BALL", "EXPERT_BELT" }) do
    local def = data.items[id]
    L.check(def and def.heldEffect, "%s is an item with a held effect (%s)", id, tostring(def and def.heldEffect))
  end

  -- The damage items: the mean of many rolls, with and without.
  local function ratio(item, attacker, defender, moveId, onDefender)
    local b, p, e = battle(attacker, defender)
    e.hp, e.maxHp = 999, 999
    local plain = average(b, p, e, moveId, 400)
    if onDefender then e.item = item else p.item = item end
    local with = average(b, p, e, moveId, 400)
    if onDefender then e.item = nil else p.item = nil end
    return with / plain, plain, with
  end
  local r, a, z = ratio("CHOICE_BAND", mon("RATTATA", 30, 1, { "TACKLE" }), mon("SENTRET", 30, 1, { "GROWL" }, true),
    "TACKLE")
  L.say("Choice Band: %.1f -> %.1f (x%.2f)", a, z, r)
  L.check(math.abs(r - 1.5) < 0.08, "Choice Band: about x1.5 on Tackle")
  r = ratio("LIFE_ORB", mon("RATTATA", 30, 1, { "TACKLE" }), mon("SENTRET", 30, 1, { "GROWL" }, true), "TACKLE")
  L.check(math.abs(r - 1.3) < 0.08, "Life Orb: about x1.3 (x%.2f)", r)
  r = ratio("ASSAULT_VEST", mon("CYNDAQUIL", 30, 1, { "EMBER" }), mon("SENTRET", 30, 1, { "GROWL" }, true), "EMBER", true)
  L.check(math.abs(r - 2 / 3) < 0.06, "Assault Vest: about 2/3 of a special hit (x%.2f)", r)
  r = ratio("EVIOLITE", mon("RATTATA", 30, 1, { "TACKLE" }), mon("CHANSEY", 30, 1, { "GROWL" }, true), "TACKLE", true)
  L.check(math.abs(r - 2 / 3) < 0.08, "Eviolite on Chansey (it evolves): about 2/3 (x%.2f)", r)
  r = ratio("EVIOLITE", mon("RATTATA", 30, 1, { "TACKLE" }), mon("BLISSEY", 30, 1, { "GROWL" }, true), "TACKLE", true)
  L.check(math.abs(r - 1) < 0.03, "and nothing on Blissey (x%.2f)", r)
  r = ratio("EXPERT_BELT", mon("CYNDAQUIL", 30, 1, { "EMBER" }), mon("CHIKORITA", 30, 1, { "GROWL" }, true), "EMBER")
  L.check(math.abs(r - 1.2) < 0.08, "Expert Belt: about x1.2 on a super-effective Ember (x%.2f)", r)

  -- Speed.
  local b, p, e = battle(mon("SENTRET", 30, 1, { "TACKLE" }), mon("RATTATA", 30, 1, { "TACKLE" }, true))
  local speed = b:effectiveSpeed(p)
  p.item = "CHOICE_SCARF"
  local scarf = b:effectiveSpeed(p)
  p.item = "IRON_BALL"
  local ball = b:effectiveSpeed(p)
  L.say("Sentret's Speed %d, with the Scarf %d, with the Iron Ball %d", speed, scarf, ball)
  L.check(scarf == math.floor(speed * 3 / 2) and ball == math.floor(speed / 2), "Choice Scarf x1.5, Iron Ball x0.5")

  -- Quick Claw: about 20% of the turns, the slower side first.
  local n, first = 1000, 0
  b, p, e = battle(mon("SLOWPOKE", 20, 1, { "TACKLE" }), mon("JOLTEON", 40, 1, { "TACKLE" }, true))
  p.item = "QUICK_CLAW"
  for _ = 1, n do
    if b:orderOf("TACKLE", "TACKLE") == "player" then first = first + 1 end
  end
  local line = texts(b)
  L.say("Quick Claw: Slowpoke first %d/%d", first, n)
  L.check(math.abs(first / n - 0.2) < 0.04, "Quick Claw lets Slowpoke move first about 20%% of the time")
  L.check(has(line, "first"), "with Polished's line")

  -- The Choice lock over a real turn.
  b, p, e = battle(mon("SENTRET", 30, 1, { "TACKLE", "GROWL", "QUICK_ATTACK" }), mon("RATTATA", 5, 1, { "GROWL" }, true))
  p.item = "CHOICE_BAND"
  e.hp, e.maxHp = 500, 500
  b:takeTurn({ kind = "move", move = "TACKLE" })
  texts(b)
  L.check(b:moveDisabled(p, "GROWL") and b:moveDisabled(p, "QUICK_ATTACK") and not b:moveDisabled(p, "TACKLE"),
    "Choice Band: after a Tackle the others are locked")
  L.check(#b:usableMoves(p) == 1, "the move list has one move")
  p.item = "ASSAULT_VEST"
  L.check(b:moveDisabled(p, "GROWL") and not b:moveDisabled(p, "QUICK_ATTACK"), "Assault Vest: no Growl")

  -- King's Rock: about 10% of the Tackles, when the target has not moved.
  local flinches = 0
  n = 600
  for _ = 1, n do
    b, p, e = battle(mon("SENTRET", 30, 1, { "TACKLE" }), mon("RATTATA", 30, 1, { "GROWL" }, true))
    p.item = "KINGS_ROCK"
    e.hp, e.maxHp = 500, 500
    b:useMove(p, e, "TACKLE")
    if b:volatile(e).flinched then flinches = flinches + 1 end
  end
  L.say("King's Rock: %d/%d", flinches, n)
  L.check(math.abs(flinches / n - 0.1) < 0.035, "King's Rock flinches about 10%% of the hits")

  -- Safety Goggles and Clear Amulet.
  b, p, e = battle(mon("PARAS", 30, 1, { "SPORE" }), mon("SENTRET", 30, 1, { "GROWL" }, true))
  e.item = "SAFE_GOGGLES"
  b:useMove(p, e, "SPORE")
  L.check(e.status == nil, "Safety Goggles: Spore does not land")
  b, p, e = battle(mon("SENTRET", 30, 1, { "GROWL" }), mon("RATTATA", 30, 1, { "GROWL" }, true))
  e.item = "CLEAR_AMULET"
  texts(b)
  b:useMove(p, e, "GROWL")
  line = texts(b)
  L.say("Growl on a Clear Amulet: %s", (line:gsub("\n", " ")))
  L.check((b.stages.enemy.attack or 0) == 0 and has(line, "protected"), "Clear Amulet refuses Growl, with its line")

  L.pass("Polished's held items in battle")
end
