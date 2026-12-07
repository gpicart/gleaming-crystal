-- Polished's held items in the running game, part 2 (docs/dev/phase4-plan.md,
-- PR 6b): the items that react.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/helditems2.lua
--
-- Real species and Polished's own items from the cache, on the engine's
-- random: a Ground move against a Flying type (and the Iron Ball and the Air
-- Balloon), the Focus Sash, the Rocky Helmet, Life Orb's recoil, the Weakness
-- Policy, the White Herb, the Power Herb, the Eject Button, Leftovers and the
-- Black Sludge and the Toxic Orb over a real turn, the Smoke Ball.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

return function(game)
  L.open("helditems2")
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
  local function texts(b)
    local out = {}
    for _, e in ipairs(b:takeEvents()) do if e.text then out[#out + 1] = tostring(e.text) end end
    return (table.concat(out, " / "):gsub("[\n\v]", " "))
  end
  local function has(line, word) return line:find(word, 1, true) ~= nil end
  local function hit(b, user, target, moveId)
    return b:hitOnce(user, target, b:moveDef(moveId), { calculateOnly = true, moveId = moveId }) or 0
  end
  local function full(m) return m.maxHp or m.stats.hp end

  for _, id in ipairs({ "FOCUS_SASH", "ROCKY_HELMET", "AIR_BALLOON", "IRON_BALL", "WEAK_POLICY", "WHITE_HERB",
      "POWER_HERB", "EJECT_BUTTON", "LEFTOVERS", "BLACK_SLUDGE", "TOXIC_ORB", "SMOKE_BALL", "LIFE_ORB" }) do
    local def = data.items[id]
    L.check(def and def.heldEffect, "%s is an item with a held effect (%s)", id, tostring(def and def.heldEffect))
  end

  -- CheckAirborne: Polished's chart has no Ground-on-Flying row.
  local b, p, e = battle(mon("SANDSHREW", 30, { "MUD_SLAP" }), mon("PIDGEY", 30, { "GROWL" }, true))
  local plain = hit(b, p, e, "MUD_SLAP")
  e.item = "IRON_BALL"
  local grounded = hit(b, p, e, "MUD_SLAP")
  L.say("Mud-Slap on Pidgey: %d, with an Iron Ball: %d", plain, grounded)
  L.check(plain == 0 and grounded > 0, "a Ground move misses a Flying type, unless it holds an Iron Ball")
  b, p, e = battle(mon("SANDSHREW", 30, { "MUD_SLAP", "SCRATCH" }), mon("RATTATA", 30, { "GROWL" }, true))
  e.item = "AIR_BALLOON"
  L.check(hit(b, p, e, "MUD_SLAP") == 0, "Air Balloon: no Ground damage")
  e.hp, e.maxHp = 500, 500
  texts(b)
  b:useMove(p, e, "SCRATCH")
  local line = texts(b)
  L.say("Scratch on a balloon: %s", line)
  L.check(e.item == nil and has(line, "popped"), "and a hit pops it")

  -- Focus Sash: Geodude at full HP keeps 1.
  -- Cross Chop is 80% accurate: until one hits.
  for _ = 1, 8 do
    b, p, e = battle(mon("GEODUDE", 5, { "TACKLE" }), mon("MACHOKE", 60, { "CROSS_CHOP" }, true))
    p.item = "FOCUS_SASH"
    texts(b)
    b:useMove(e, p, "CROSS_CHOP")
    line = texts(b)
    L.say("Cross Chop on a Focus Sash: %s", line)
    if not has(line, "missed") then break end
  end
  L.check(p.hp == 1 and p.item == nil and has(line, "hung on"), "Focus Sash: 1 HP left, the sash used up")

  -- Rocky Helmet and Life Orb.
  b, p, e = battle(mon("RATTATA", 30, { "TACKLE" }), mon("GEODUDE", 30, { "GROWL" }, true))
  e.item = "ROCKY_HELMET"
  e.hp, e.maxHp = 500, 500
  texts(b)
  b:useMove(p, e, "TACKLE")
  line = texts(b)
  L.say("Tackle on a Rocky Helmet: Rattata %d/%d (%s)", p.hp, full(p), line)
  L.check(full(p) - p.hp == math.floor(full(p) / 6), "Rocky Helmet: a sixth of the attacker's HP")
  -- A Tackle that misses (an accuracy roll) takes no recoil: until one hits.
  for try = 1, 5 do
    b, p, e = battle(mon("RATTATA", 30, { "TACKLE" }), mon("SENTRET", 30, { "GROWL" }, true))
    p.item = "LIFE_ORB"
    e.hp, e.maxHp = 500, 500
    texts(b)
    b:useMove(p, e, "TACKLE")
    line = texts(b)
    if e.hp < 500 then break end
    L.say("Life Orb, try %d: the Tackle did not hit (%s)", try, line)
  end
  L.check(full(p) - p.hp == math.floor(full(p) / 10), "Life Orb: a tenth after the hit (%d/%d)", p.hp, full(p))

  -- Weakness Policy and the White Herb.
  b, p, e = battle(mon("CYNDAQUIL", 30, { "EMBER" }), mon("CHIKORITA", 30, { "GROWL" }, true))
  e.item = "WEAK_POLICY"
  e.hp, e.maxHp = 500, 500
  texts(b)
  b:useMove(p, e, "EMBER")
  line = texts(b)
  L.say("Ember on a Weakness Policy: %s", line)
  L.check((b.stages.enemy.attack or 0) == 2 and (b.stages.enemy.specialAttack or 0) == 2 and e.item == nil,
    "Weakness Policy: +2 Attack and +2 Sp. Atk")
  b, p, e = battle(mon("SENTRET", 30, { "TACKLE" }), mon("RATTATA", 30, { "GROWL" }, true))
  p.item = "WHITE_HERB"
  b:useMove(e, p, "GROWL")
  L.check((b.stages.player.attack or 0) == 0 and p.item == nil, "White Herb: Growl undone")

  -- Power Herb: Solar Beam at once.
  b, p, e = battle(mon("CHIKORITA", 30, { "SOLAR_BEAM" }), mon("RATTATA", 30, { "GROWL" }, true))
  p.item = "POWER_HERB"
  e.hp, e.maxHp = 500, 500
  texts(b)
  b:useMove(p, e, "SOLAR_BEAM")
  line = texts(b)
  L.say("Solar Beam with a Power Herb: %s", line)
  L.check(e.hp < 500 and p.item == nil, "Power Herb: Solar Beam fires on the first turn")

  -- Eject Button over a real turn: the holder goes back.
  local holder, second = mon("SENTRET", 30, { "TACKLE" }), mon("RATTATA", 30, { "TACKLE" })
  holder.item = "EJECT_BUTTON"
  b, p, e = battle(holder, mon("PIDGEY", 30, { "TACKLE" }, true), { holder, second })
  holder.hp, holder.maxHp = 500, 500
  e.stats.speed = 999
  texts(b)
  b:takeTurn({ kind = "move", move = "TACKLE" })
  line = texts(b)
  L.say("Eject Button: %s", line)
  L.check(b.player == second and holder.item == nil, "Eject Button: the holder goes back, the button used up")

  -- Leftovers, Black Sludge and the Toxic Orb over a real turn.
  b, p, e = battle(mon("SENTRET", 30, { "GROWL" }), mon("RATTATA", 30, { "GROWL" }, true))
  p.item, e.item = "LEFTOVERS", "BLACK_SLUDGE"
  p.hp = 10
  texts(b)
  b:takeTurn({ kind = "move", move = "GROWL" })
  line = texts(b)
  L.say("A turn with Leftovers and a Black Sludge: %s", line)
  L.check(p.hp == 10 + math.floor(full(p) / 16), "Leftovers: a sixteenth at the end of the turn")
  L.check(full(e) - e.hp == math.floor(full(e) / 8), "Black Sludge: an eighth from a non-Poison type")
  b, p, e = battle(mon("SENTRET", 30, { "GROWL" }), mon("RATTATA", 30, { "GROWL" }, true))
  p.item = "TOXIC_ORB"
  b:takeTurn({ kind = "move", move = "GROWL" })
  L.check(p.status == "toxic", "Toxic Orb: badly poisoned at the end of the turn")

  -- Smoke Ball.
  b, p, e = battle(mon("SLOWPOKE", 5, { "GROWL" }), mon("PIDGEY", 40, { "GROWL" }, true))
  p.item = "SMOKE_BALL"
  texts(b)
  L.check(b:tryRun(1) and b.over, "Smoke Ball: Slowpoke gets away from a faster Pidgey")
  L.check(has(texts(b), "Smoke Ball"), "with its line")

  L.pass("Polished's held items in battle, part 2")
end
