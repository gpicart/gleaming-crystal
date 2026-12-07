-- Polished's move effects in the running game (docs/dev/
-- phase4-plan.md, PR 3).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/moves.lua
--
-- 1. Every move in the game runs as an effect the engine has: none left as
--    a plain hit that is not one in Polished.
-- 2. Every move is used, by the player and by a wild mon, in a battle of
--    its own, with the engine's random: no Lua error and no hook failing.
-- 3. A few with the real data and numbers worked out here: priorities
--    (Extreme Speed, Quick Attack, Avalanche, Trick Room), Low Kick against
--    real weights, Mirror Coat against a special Normal move, Bulk Up,
--    Hail and Toxic Spikes.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")

return function(game)
  L.open("moves")
  L.U.wait(5)
  local data = game.data
  local Moves = require("mods.gleaming_crystal.runtime.battle.Moves")

  -- 1. The effects.
  local plain, unknown, total = 0, {}, 0
  for id, move in pairs(data.moves) do
    if type(move) == "table" and move.effect then
      total = total + 1
      if move.effect == "EFFECT_NORMAL_HIT" then plain = plain + 1 end
      if not Battle.moveEffectRecordFor(data, move.effect) then unknown[#unknown + 1] = id .. ":" .. move.effect end
    end
  end
  table.sort(unknown)
  L.say("%d moves, %d plain hits", total, plain)
  L.check(#unknown == 0, "every move's effect has a record (%s)", table.concat(unknown, " "))
  for _, pair in ipairs({ { "BULK_UP", "EFFECT_BULK_UP" }, { "EXPLOSION", "EFFECT_SELFDESTRUCT" },
      { "MIRROR_COAT", "EFFECT_COUNTER_BY_CATEGORY" }, { "U_TURN", "EFFECT_SWITCH_HIT" },
      { "TRICK_ROOM", "EFFECT_TRICK_ROOM" }, { "HAIL", "EFFECT_HAIL" } }) do
    local move = data.moves[pair[1]]
    L.check(move and move.effect == pair[2], "%s runs as %s (%s)", pair[1], pair[2], tostring(move and move.effect))
  end

  -- 2. Every move, both ways.
  local warnings, errors = 0, {}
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
  for id, move in pairs(data.moves) do
    if type(move) == "table" and move.effect and id ~= "STRUGGLE" then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local used = 0
  for _, id in ipairs(ids) do
    for _, side in ipairs({ "player", "enemy" }) do
      local me = Mon.new(data, "MACHOP", 30, {})
      me.moves = { { id = id, pp = 10, maxPp = 10 } }
      local friend = Mon.new(data, "PIDGEY", 30, {})
      friend.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
      local foe = Mon.new(data, "RATTATA", 30, { wild = true })
      foe.moves = { { id = side == "enemy" and id or "TACKLE", pp = 10, maxPp = 10 } }
      foe.item = "ORAN_BERRY"
      game.save.party = { me, friend }
      local ok, err = pcall(function()
        local b = Battle.new({ data = data, party = game.save.party, wild = foe, save = game.save })
        for _ = 1, 3 do
          if b.over then break end
          local move = (b.player.moves[1] and b.player.moves[1].id) or "TACKLE"
          b:takeTurn({ kind = "move", move = move })
          b:takeEvents()
        end
      end)
      used = used + 1
      if not ok and #errors < 8 then errors[#errors + 1] = side .. " " .. id .. ": " .. tostring(err) end
    end
  end
  Logger.warn = warn
  for _, e in ipairs(errors) do L.say("error: %s", e) end
  L.check(#errors == 0, "%d battles, one per move and side, with no Lua error", used)
  L.check(warnings == 0, "and no hook failing (%d)", warnings)

  -- 3. Numbers with the real data.
  local a = Mon.new(data, "CYNDAQUIL", 20, {})
  local b = Mon.new(data, "PIDGEY", 20, { wild = true })
  game.save.party = { a }
  local battle = Battle.new({ data = data, party = game.save.party, wild = b, save = game.save })
  battle:takeEvents()
  a.stats.speed, b.stats.speed = 10, 200
  L.check(battle:orderOf("EXTREMESPEED", "QUICK_ATTACK") == "player", "Extreme Speed (+2) beats Quick Attack (+1)")
  L.check(battle:orderOf("QUICK_ATTACK", "TACKLE") == "player", "Quick Attack beats a faster Tackle")
  L.check(battle:orderOf("AVALANCHE", "TACKLE") == "enemy", "Avalanche (-4) moves last")
  battle.trickRoom = 3
  L.check(battle:orderOf("TACKLE", "TACKLE") == "player", "under Trick Room the slower Cyndaquil moves first")
  battle.trickRoom = 0

  local weights = Moves.state.weights
  L.say("weights: Pidgey %s, Onix %s, Snorlax %s (hectograms)", tostring(weights.PIDGEY), tostring(weights.ONIX),
    tostring(weights.SNORLAX))
  L.check(Moves.lowKickPower(weights.PIDGEY) == 20 and Moves.lowKickPower(weights.SNORLAX) == 120,
    "Low Kick: 20 against Pidgey (1.8 kg), 120 against Snorlax (460 kg)")
  L.check(Moves.lowKickPower(weights.ONIX) == 120, "and 120 against Onix (210 kg)")

  battle:useMove(a, b, "BULK_UP")
  local s = battle.stages.player
  L.check(s.attack == 1 and s.defense == 1, "Bulk Up with the real move: +1/+1")
  battle:useMove(a, b, "HAIL")
  L.check(battle.weather == "hail" and battle.weatherTurns == 5, "Hail: five turns")
  local hp = a.hp
  battle:tickWeather()
  L.check(hp - a.hp == math.max(1, math.floor(a.maxHp / 16)), "hail takes 1/16 (%d of %d)", hp - a.hp, a.maxHp)
  battle:useMove(a, b, "TOXIC_SPIKES")
  L.check(battle.cartHazards.enemy.toxic == 1, "Toxic Spikes on the foe's side")

  -- Mirror Coat answers Swift (Normal, special in Polished).
  local c = Mon.new(data, "WOBBUFFET", 30, {})
  local d = Mon.new(data, "RATTATA", 30, { wild = true })
  game.save.party = { c }
  local b2 = Battle.new({ data = data, party = game.save.party, wild = d, save = game.save })
  b2:takeEvents()
  b2.firstMover = "enemy"
  b2:useMove(d, c, "SWIFT")
  local took = b2:volatile(c).tookThisTurn or 0
  local dhp = d.hp
  b2:useMove(c, d, "MIRROR_COAT")
  L.say("Swift took %d; Mirror Coat sent back %d", took, dhp - d.hp)
  L.check(took > 0 and dhp - d.hp == math.min(dhp, took * 2), "Mirror Coat sends a special Normal hit back double")

  -- Sucker Punch in whole turns: the engine clears its pending moves before
  -- either side acts, so it used to fail every time.
  local function punch(userMoves, foeMoves, playerMove)
    local me = Mon.new(data, "SNEASEL", 30, {})
    me.moves = userMoves
    local foe = Mon.new(data, "RATTATA", 30, { wild = true })
    foe.moves = foeMoves
    game.save.party = { me }
    local bt = Battle.new({ data = data, party = game.save.party, wild = foe, save = game.save })
    bt:takeEvents()
    local mine, theirs = me.hp, foe.hp
    bt:takeTurn({ kind = "move", move = playerMove })
    bt:takeEvents()
    return mine - me.hp, theirs - foe.hp
  end
  local _, dealt = punch({ { id = "SUCKER_PUNCH", pp = 5, maxPp = 5 } }, { { id = "TACKLE", pp = 35, maxPp = 35 } },
    "SUCKER_PUNCH")
  L.check(dealt > 0, "Sucker Punch hits a foe that picked Tackle (%d)", dealt)
  _, dealt = punch({ { id = "SUCKER_PUNCH", pp = 5, maxPp = 5 } }, { { id = "GROWL", pp = 40, maxPp = 40 } },
    "SUCKER_PUNCH")
  L.check(dealt == 0, "and fails against Growl")
  local taken = punch({ { id = "TACKLE", pp = 35, maxPp = 35 } }, { { id = "SUCKER_PUNCH", pp = 5, maxPp = 5 } },
    "TACKLE")
  L.check(taken > 0, "a wild Sucker Punch hits the player's Tackle (%d)", taken)

  -- The other moves that read the foe's move or turn, in whole turns.
  local function counter(mine, theirs)
    local me = Mon.new(data, "WOBBUFFET", 40, {})
    me.moves = { { id = mine, pp = 20, maxPp = 20 } }
    local foe = Mon.new(data, "RATTATA", 30, { wild = true })
    foe.moves = { { id = theirs, pp = 25, maxPp = 25 } }
    game.save.party = { me }
    local bt = Battle.new({ data = data, party = game.save.party, wild = foe, save = game.save })
    bt:takeEvents()
    local mine0, theirs0 = me.hp, foe.hp
    bt:takeTurn({ kind = "move", move = mine })
    bt:takeEvents()
    return mine0 - me.hp, theirs0 - foe.hp, theirs0
  end
  local took2, back, full = counter("COUNTER", "TACKLE")
  L.check(took2 > 0 and back == math.min(full, took2 * 2), "Counter sends Tackle back double (%d -> %d)", took2, back)
  took2, back = counter("COUNTER", "EMBER")
  L.check(took2 > 0 and back == 0, "Counter fails against Ember")
  took2, back, full = counter("MIRROR_COAT", "EMBER")
  L.check(took2 > 0 and back == math.min(full, took2 * 2), "Mirror Coat sends Ember back double (%d -> %d)", took2,
    back)
  took2, back = counter("MIRROR_COAT", "TACKLE")
  L.check(took2 > 0 and back == 0, "Mirror Coat fails against Tackle")
  took2 = counter("PROTECT", "TACKLE")
  L.check(took2 == 0, "Protect blocks the foe's Tackle")
  L.pass("Polished's move effects")
end
