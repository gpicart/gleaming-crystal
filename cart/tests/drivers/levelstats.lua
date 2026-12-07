-- The battle's level-up stats box as Polished's PrintStatDifferences
-- (cart/runtime/battle/LevelStats.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/levelstats.lua
--
-- A wild battle from the bedroom's world: a L5 Cyndaquil knocks out a L20
-- Pidgey left at 1 HP and jumps levels.  After "grew to level", the box
-- shows each stat with "+" and its gain (levelstats-diff.png); A turns it to
-- the new stats (levelstats-totals.png); A again closes it and the battle
-- goes on.  With Gmarc's voxel mod installed, the same in the 3D battle
-- (levelstats-3d-diff.png, levelstats-3d-totals.png).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- The foe at 1 HP, the player's mon at full.
local function keepHp(b)
  if not b then return end
  if b.enemy and (b.enemy.hp or 0) > 1 then b.enemy.hp = 1 end
  if b.player and b.player.maxHp then b.player.hp = b.player.maxHp end
end

-- Through the battle to the level-up stats box, one press at a time near
-- it; the lines and phases seen go to the log.
local function toStatsBox(game, screen, label)
  local seen, last, phases = false, nil, {}
  for _ = 1, 4000 do
    local top = game.stack:top()
    if top ~= screen then
      -- a move prompt or the like over the battle: B through it
      local inside = false
      for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
      if not inside then break end
      L.U.tap(game, "b")
      L.U.wait(2)
    else
      keepHp(screen.battle)
      if not phases[screen.phase or "?"] then
        phases[screen.phase or "?"] = true
        L.say("%s: phase %s", label, tostring(screen.phase))
      end
      if screen.phase == "stats-box" then
        seen = true
        break
      end
      local line = tostring(screen.message or ""):gsub("[\n\v\f]", " ")
      if line ~= "" and line ~= last then
        last = line
        L.say("%s: line %s", label, line)
      end
      if screen.pendingStatsMon or screen.expAnim or line:find("grew", 1, true) then
        -- The box is next: one press at a time, then watch every frame.
        L.U.tap(game, "a")
        for _ = 1, 30 do
          L.U.wait(1)
          if screen.phase == "stats-box" then break end
        end
      elseif screen.phase == "menu" then
        L.U.tap(game, "a")
        L.U.wait(3)
        if screen.phase == "moves" then L.U.tap(game, "a") end
      else
        L.U.tap(game, "a")
      end
      L.U.wait(1)
    end
  end
  return seen
end

return function(game)
  L.open("levelstats")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save

  local function fight(label)
    local a = Mon.new(data, "CYNDAQUIL", 5)
    a.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    a.item = nil
    local before = { hp = a.maxHp, attack = a.stats.attack, speed = a.stats.speed }
    save.party = { a }
    local foe = Mon.new(data, "PIDGEY", 20, { wild = true })
    -- Splash: the faster foe must not knock the L5 out first.
    foe.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    foe.item = nil
    L.check(game.world:startBattle({ wild = foe }), "%s: a wild battle starts", label)
    local screen
    L.waitFor("the battle screen", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    local seen = toStatsBox(game, screen, label)
    L.say("%s: Cyndaquil is level %d", label, a.level or 0)
    L.check(seen, "%s: the stats box opens", label)
    if not seen then return end
    L.U.wait(10)
    local box = screen.cartStatsBox
    L.check(box and box.phase == "diff", "%s: first page is +N (%s)", label, tostring(box and box.phase))
    if box then
      for _, row in ipairs(box.rows) do L.say("%s: %s %d +%d = %d", label, row.name, row.old, row.gain, row.stat) end
      L.check(box.rows[1].old == before.hp and box.rows[1].stat == a.maxHp,
        "%s: Health %d -> %d", label, before.hp, a.maxHp)
      L.check(box.rows[2].old == before.attack and box.rows[2].stat == a.stats.attack,
        "%s: Attack %d -> %d", label, before.attack, a.stats.attack)
    end
    L.U.still(game, L.out .. "/" .. label .. "-diff.png")
    L.U.tap(game, "a")
    L.U.wait(10)
    L.check(screen.phase == "stats-box" and screen.cartStatsBox and screen.cartStatsBox.phase == "totals",
      "%s: A turns to the stats", label)
    L.U.still(game, L.out .. "/" .. label .. "-totals.png")
    L.U.tap(game, "a")
    L.U.wait(4)
    L.check(screen.phase ~= "stats-box", "%s: A again closes it (%s)", label, tostring(screen.phase))
    -- To the end of the battle.
    for _ = 1, 2000 do
      if game.stack:top() ~= screen then
        local inside = false
        for _, st in ipairs(game.stack.states or {}) do if st == screen then inside = true end end
        if not inside then break end
      end
      L.U.tap(game, "b")
      L.U.wait(2)
    end
    L.check(game.stack:top() ~= screen, "%s: the battle ended", label)
  end

  fight("levelstats")

  local Voxel = cartModule(game, "compat.Voxel")
  if Voxel.state.api then
    local Pipelines = require("src.render.Pipelines")
    Pipelines.setLevel("voxel", 1)
    L.U.wait(10)
    fight("levelstats-3d")
    Pipelines.setLevel("voxel", 0)
  else
    L.say("no voxel mod (%s): 2D only", tostring(Voxel.state.reason))
  end
  L.pass("level-up stats: +N, then the stats, then closed")
end
