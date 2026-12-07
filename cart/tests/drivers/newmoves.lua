-- The cart's own moves after Wave Crash (cart/runtime/NewMoves.lua):
-- docs/dev/learnset-audit-plan.md's PR 2 (Liquidation, Lava Plume, Mud
-- Shot, Poison Fang, Discharge, Leaf Blade, Shadow Sneak) and
-- docs/dev/new-moves-wave2-plan.md's PR 1 (Dual Chop, Struggle Bug, Signal
-- Beam, Snarl, Mirror Shot, Spirit Break, Pixie Slap, Psycho Cut, Vacuum
-- Wave) and PR 2 (Fire, Ice and Thunder Fang, Draco Meteor, Phantom Force,
-- Foul Play, Triple Axel).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/newmoves.lua
--   NEWMOVES_ONLY=LAVA_PLUME,MUD_SHOT  plays only those
--
-- For each move:
-- 1. it is in the game's data with the cart's record, and in the moves
--    registry the battle reads;
-- 2. its animation is the cart's script (Play.COMPOSED), it plays from both
--    sides to its end with no failure, and pictures of the player's side
--    are kept (SHOT_DIR/newmoves/<move>-<frame>.png);
-- 3. a turn of it against a wild Slowbro deals damage, and its effect
--    shows where it is sure: Mud Shot lowers Speed; Struggle Bug, Snarl
--    and Spirit Break lower Sp. Atk; Dual Chop hits twice; Shadow Sneak and
--    Vacuum Wave go first against a faster Pokemon's move; Draco Meteor
--    lowers the user's Sp. Atk by 2; a fang flinches with its roll forced;
--    Phantom Force vanishes with its own line, is not hit by the foe's
--    Tackle, and strikes on the second turn; Triple Axel kicks three times
--    when every roll hits and stops at the first kick when the second
--    misses.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local MOVES = {
  LIQUIDATION = { type = "WATER", power = 85, effect = "EFFECT_DEFENSE_DOWN_HIT" },
  LAVA_PLUME = { type = "FIRE", power = 80, effect = "EFFECT_BURN_HIT" },
  MUD_SHOT = { type = "GROUND", power = 55, effect = "EFFECT_SPEED_DOWN_HIT" },
  POISON_FANG = { type = "POISON", power = 50, effect = "EFFECT_POISON_HIT" },
  DISCHARGE = { type = "ELECTRIC", power = 80, effect = "EFFECT_PARALYZE_HIT" },
  LEAF_BLADE = { type = "GRASS", power = 90, effect = "EFFECT_NORMAL_HIT" },
  SHADOW_SNEAK = { type = "GHOST", power = 40, effect = "EFFECT_PRIORITY_HIT" },
  DUAL_CHOP = { type = "DRAGON", power = 40, effect = "EFFECT_DOUBLE_HIT" },
  STRUGGLE_BUG = { type = "BUG", power = 50, effect = "EFFECT_SP_ATK_DOWN_HIT", spAtkDown = true },
  SIGNAL_BEAM = { type = "BUG", power = 75, effect = "EFFECT_CONFUSE_HIT" },
  SNARL = { type = "DARK", power = 55, effect = "EFFECT_SP_ATK_DOWN_HIT", spAtkDown = true },
  MIRROR_SHOT = { type = "STEEL", power = 65, effect = "EFFECT_ACCURACY_DOWN_HIT" },
  SPIRIT_BREAK = { type = "FAIRY", power = 75, effect = "EFFECT_SP_ATK_DOWN_HIT", spAtkDown = true },
  PIXIE_SLAP = { type = "FAIRY", power = 40, effect = "EFFECT_NORMAL_HIT" },
  PSYCHO_CUT = { type = "PSYCHIC", power = 70, effect = "EFFECT_NORMAL_HIT" },
  VACUUM_WAVE = { type = "FIGHTING", power = 40, effect = "EFFECT_PRIORITY_HIT" },
  FIRE_FANG = { type = "FIRE", power = 65, effect = "EFFECT_BURN_HIT" },
  ICE_FANG = { type = "ICE", power = 65, effect = "EFFECT_FREEZE_HIT" },
  THUNDER_FANG = { type = "ELECTRIC", power = 65, effect = "EFFECT_PARALYZE_HIT" },
  DRACO_METEOR = { type = "DRAGON", power = 130, effect = "EFFECT_NORMAL_HIT" },
  PHANTOM_FORCE = { type = "GHOST", power = 90, effect = "EFFECT_FLY", twoTurns = true },
  FOUL_PLAY = { type = "DARK", power = 95, effect = "EFFECT_NORMAL_HIT" },
  TRIPLE_AXEL = { type = "ICE", power = 20, effect = "EFFECT_TRIPLE_KICK" },
}
local ORDER = { "LIQUIDATION", "LAVA_PLUME", "MUD_SHOT", "POISON_FANG", "DISCHARGE", "LEAF_BLADE", "SHADOW_SNEAK",
  "DUAL_CHOP", "STRUGGLE_BUG", "SIGNAL_BEAM", "SNARL", "MIRROR_SHOT", "SPIRIT_BREAK", "PIXIE_SLAP", "PSYCHO_CUT",
  "VACUUM_WAVE", "FIRE_FANG", "ICE_FANG", "THUNDER_FANG", "DRACO_METEOR", "PHANTOM_FORCE",
  "FOUL_PLAY", "TRIPLE_AXEL" }

local only = os.getenv("NEWMOVES_ONLY")
if only and only ~= "" then
  local keep = {}
  for id in only:gmatch("[%w_]+") do keep[#keep + 1] = id end
  ORDER = keep
end

-- A picture every few frames of the player's side, for the gifs.
local SHOT_EVERY = tonumber(os.getenv("NEWMOVES_SHOT_EVERY") or "") or 3

return function(game)
  L.open("newmoves")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local dir = L.out .. "/newmoves"
  os.execute('mkdir -p "' .. dir .. '"')

  -- 1. The data.
  for _, id in ipairs(ORDER) do
    local def, want = data.moves and data.moves[id], MOVES[id]
    L.check(def ~= nil, "%s is in the game's moves", id)
    if def then
      L.say("%s: name=%s type=%s power=%s acc=%s pp=%s effect=%s chance=%s category=%s priority=%s", id,
        tostring(def.name), tostring(def.type), tostring(def.power), tostring(def.accuracy), tostring(def.pp),
        tostring(def.effect), tostring(def.effectChance), tostring(def.category), tostring(def.priority))
      -- The engine spells the Psychic type PSYCHIC_TYPE (PSYCHIC is the move).
      local typ = def.type == "PSYCHIC_TYPE" and "PSYCHIC" or def.type
      L.check(typ == want.type and def.power == want.power and def.effect == want.effect,
        "%s: %s, %d power, %s", id, want.type, want.power, want.effect)
    end
  end

  -- 2. The animations.
  local Play = runtimeModule("battle.anims.Play")
  local failures = {}
  local original = Play.log
  local say = original and original.say
  Play.log = { say = function(fmt, ...)
    failures[#failures + 1] = tostring(fmt):format(...)
    if say then say(fmt, ...) end
  end }

  local lead = Mon.new(data, "MEW", 50)
  lead.moves = {}
  for i, id in ipairs(ORDER) do
    if i <= 4 then lead.moves[i] = { id = id, pp = 30, maxPp = 30 } end
  end
  save.party = { lead }
  local foe = Mon.new(data, "SLOWBRO", 60, { wild = true })
  foe.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  lead.item, foe.item = nil, nil
  L.check(world:startBattle({ wild = foe }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  for _ = 1, 600 do
    if screen.phase == "menu" then break end
    L.U.tap(game, "a") L.U.wait(2)
  end
  L.check(screen.phase == "menu", "the battle menu")

  local PLAYS = {}
  for _, id in ipairs(ORDER) do
    -- A two-turn move plays its first turn (param 1) before its strike.
    if MOVES[id] and MOVES[id].twoTurns then PLAYS[#PLAYS + 1] = { id, 1, id .. "-charge" } end
    PLAYS[#PLAYS + 1] = { id, 0, id }
  end
  for _, play in ipairs(PLAYS) do
    local id, param, shot = play[1], play[2], play[3]
    L.check(Play.keyFor(id) == Play.composedKey(id), "%s plays the cart's script (%s)", id, tostring(Play.keyFor(id)))
    for _, side in ipairs({ "player", "enemy" }) do
      local before = #failures
      L.check(screen:animForMove(id, side, param), "%s: the animation starts (%s, param %d)", id, side, param)
      local runner, frames = screen.anim, 0
      L.check(runner and runner.cartPolished and runner.data == Play.data, "%s: on Polished's data (%s)", id, side)
      while runner and screen.anim == runner and frames < 1500 do
        L.U.wait(1)
        frames = frames + 1
        if side == "player" and frames % SHOT_EVERY == 0 then
          L.U.still(game, ("%s/%s-%03d.png"):format(dir, shot:lower(), frames))
        end
      end
      screen.pendingAfterAnim = nil
      while screen.anim do L.U.wait(1) end
      L.say("%s/%s: %d frames", id, side, frames)
      L.check(frames > 30 and frames < 1500, "%s: it plays and ends (%s, %d frames)", id, side, frames)
      L.check(#failures == before, "%s: no animation failed (%s)", id, table.concat(failures, " | ", before + 1))
    end
  end

  -- 3. A turn of each.
  local battle = screen.battle
  local user, target = battle.player, battle.enemy
  -- Hits landed by the player's move this turn (Dual Chop's two).
  local landed = 0
  local hitOnce = battle.hitOnce
  battle.hitOnce = function(self, attacker, ...)
    if attacker == battle.player then landed = landed + 1 end
    return hitOnce(self, attacker, ...)
  end
  for _, id in ipairs(ORDER) do
    if MOVES[id].twoTurns then goto continue end
    -- A move under 100% accuracy can miss: up to three tries.
    local dealt = 0
    for _ = 1, 3 do
      user.moves[1] = { id = id, pp = 30, maxPp = 30 }
      user.item, target.item = nil, nil
      user.hp, target.hp = user.maxHp or user.stats.hp, target.maxHp or target.stats.hp
      user.status, target.status = nil, nil
      battle.stages.player.speed, battle.stages.enemy.speed = 0, 0
      battle.stages.enemy.specialAttack, battle.stages.player.specialAttack = 0, 0
      landed = 0
      local foeHp = target.hp
      -- Triple Axel: every accuracy roll hits, so all three kicks land.
      if id == "TRIPLE_AXEL" then battle.accuracyRoll = function() return true end end
      screen:submit({ kind = "move", move = id, index = 1 })
      for frame = 1, 3000 do
        if screen.phase == "menu" or battle.over then break end
        if frame % 6 == 0 then L.U.tap(game, "a") end
        L.U.wait(1)
      end
      battle.accuracyRoll = nil
      dealt = foeHp - target.hp
      if dealt > 0 then break end
    end
    L.say("%s: the foe lost %d HP in %d hits, speed stage %s, sp. atk stage %s, status %s", id, dealt, landed,
      tostring(battle.stages.enemy.speed), tostring(battle.stages.enemy.specialAttack), tostring(target.status))
    L.check(dealt > 0, "%s hits", id)
    if id == "MUD_SHOT" then L.check(battle.stages.enemy.speed == -1, "Mud Shot lowers the foe's Speed") end
    if MOVES[id].spAtkDown then
      L.check(battle.stages.enemy.specialAttack == -1, "%s lowers the foe's Sp. Atk", id)
    end
    if id == "DUAL_CHOP" then L.check(landed == 2, "Dual Chop hits twice (%d)", landed) end
    if id == "TRIPLE_AXEL" then L.check(landed == 3, "Triple Axel kicks three times when it hits (%d)", landed) end
    if id == "DRACO_METEOR" then
      L.check(battle.stages.player.specialAttack == -2, "Draco Meteor lowers the user's Sp. Atk by 2 (%s)",
        tostring(battle.stages.player.specialAttack))
    end
    L.check(not battle.over, "the battle goes on after %s", id)
    ::continue::
  end
  -- Triple Axel again: the move's own roll hits and the second kick's
  -- misses, so one kick lands.
  if MOVES.TRIPLE_AXEL and (not os.getenv("NEWMOVES_ONLY") or os.getenv("NEWMOVES_ONLY"):find("TRIPLE_AXEL")) then
    user.moves[1] = { id = "TRIPLE_AXEL", pp = 30, maxPp = 30 }
    user.hp, target.hp = user.maxHp or user.stats.hp, target.maxHp or target.stats.hp
    landed = 0
    local rolls = 0
    battle.accuracyRoll = function() rolls = rolls + 1 return rolls == 1 end
    screen:submit({ kind = "move", move = "TRIPLE_AXEL", index = 1 })
    for frame = 1, 3000 do
      if screen.phase == "menu" or battle.over then break end
      if frame % 6 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
    end
    battle.accuracyRoll = nil
    L.check(landed == 1, "Triple Axel stops when the second kick misses (%d hits, %d rolls)", landed, rolls)
  end
  battle.hitOnce = nil

  local function turn(id)
    screen:submit({ kind = "move", move = id, index = 1 })
    for frame = 1, 3000 do
      if screen.phase == "menu" or battle.over then break end
      if frame % 6 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
    end
  end
  local function fresh()
    user.hp, target.hp = user.maxHp or user.stats.hp, target.maxHp or target.stats.hp
    user.status, target.status = nil, nil
    user.item, target.item = nil, nil
  end

  -- A fang's flinch, its roll forced (the foe has to move after it).
  local BattleMoves = runtimeModule("battle.Moves")
  if MOVES.FIRE_FANG and BattleMoves and BattleMoves.MOVE_FLINCH then
    local flinched = 0
    local flinch = battle.flinch
    battle.flinch = function(self, mon, ...)
      if mon == battle.enemy then flinched = flinched + 1 end
      return flinch(self, mon, ...)
    end
    local saved = BattleMoves.MOVE_FLINCH.FIRE_FANG
    BattleMoves.MOVE_FLINCH.FIRE_FANG = 100
    for _ = 1, 3 do
      fresh()
      user.moves[1] = { id = "FIRE_FANG", pp = 30, maxPp = 30 }
      turn("FIRE_FANG")
      if flinched > 0 then break end
    end
    BattleMoves.MOVE_FLINCH.FIRE_FANG = saved
    battle.flinch = nil
    L.check(flinched > 0, "Fire Fang flinches with its roll forced (%d)", flinched)
  end

  -- Phantom Force: a turn gone, its own line, untouched by the foe's
  -- Tackle; the strike on the next.
  if MOVES.PHANTOM_FORCE then
    fresh()
    target.moves = { { id = "TACKLE", pp = 40, maxPp = 40 } }
    user.moves[1] = { id = "PHANTOM_FORCE", pp = 30, maxPp = 30 }
    local lines = {}
    local emit = battle.emit
    battle.emit = function(self, event, ...)
      if type(event) == "table" and event.text then lines[#lines + 1] = tostring(event.text) end
      return emit(self, event, ...)
    end
    local foeHp, myHp = target.hp, user.hp
    -- The screen plays the locked second turn on its own: both turns in one.
    turn("PHANTOM_FORCE")
    for _ = 1, 600 do
      if target.hp < foeHp or battle.over then break end
      if screen.phase == "menu" then turn("PHANTOM_FORCE") else L.U.tap(game, "a") L.U.wait(2) end
    end
    local said = table.concat(lines, " | "):gsub("[\n\v\f]", " ")
    L.say("phantom force: %s", said)
    local gone = said:find("vanished at once", 1, true)
    local missed = said:find("attack missed", 1, true)
    local strike = gone and said:find("used PhantomForce", gone, true)
    L.check(gone ~= nil, "Phantom Force: its own charge line")
    L.check(not said:find("flew", 1, true), "Phantom Force: not Fly's line")
    L.check(missed and strike and missed < strike, "Phantom Force: the foe's Tackle misses it while it is gone")
    L.check(user.hp == myHp or (strike and missed and missed < strike), "Phantom Force: untouched in between")
    L.check(target.hp < foeHp, "Phantom Force strikes on the second turn (%d -> %d)", foeHp, target.hp)
    L.check(not battle:volatile(user).vanished, "Phantom Force: the user is back")
    battle.emit = nil
    target.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  end
  if MOVES.SHADOW_SNEAK and battle.orderOf then
    L.check(battle:orderOf("SHADOW_SNEAK", "TACKLE") == "player", "Shadow Sneak goes first")
    L.check(battle:orderOf("TACKLE", "SHADOW_SNEAK") == "enemy", "the foe's Shadow Sneak goes first too")
    L.check(battle:orderOf("SHADOW_SNEAK", "EXTREMESPEED") == "enemy", "Extreme Speed (+2) still beats it")
  end
  if MOVES.VACUUM_WAVE and battle.orderOf then
    L.check(battle:orderOf("VACUUM_WAVE", "TACKLE") == "player", "Vacuum Wave goes first")
  end
  Play.log = original
  L.pass("newmoves")
end
