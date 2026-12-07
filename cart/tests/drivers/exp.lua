-- Phase 12, PR 1: Polished's experience in the running game
-- (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/exp.lua
--
-- Wild battles from the bedroom's world, each ended by a hit on a foe left
-- at 1 HP, with the party's experience read before and after:
--   1. EXP GAIN Old: a L5 Pidgey pays base x 5 / 7 to the one participant,
--      with one line;
--   2. Held Exp. Share: a holder on the bench and the participant each get
--      half; a participant holding the Share gets the whole, one line;
--   3. EXP SHARE Gen 6 and Gen 6 reduced: the participant whole, the bench
--      half or a quarter with "The rest of your team gained EXP. Points!";
--   4. EXP GAIN New: a L40 Pidgey to a L20 mon pays 742 (GetNewBaseExp 50,
--      the level scale with the integer square root);
--   5. EXP GAIN No: EVs and no experience;
--   6. a catch pays the participant (GiveExperiencePointsAfterCatch);
--   and EXP RATE 50% pays half of case 1.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function flat(s) return (tostring(s or ""):gsub("[\n\v\f]", " ")) end

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("exp")
  L.game = game
  L.U.wait(30)
  local world = game.world
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  L.check(Options and Options.get, "the cart's options are loaded")

  local function mon(species, level, opts)
    local m = Mon.new(data, species, level, opts)
    m.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    m.item = nil
    return m
  end

  -- One battle: the party, the foe, the options; tap to the end with the
  -- foe at 1 HP.  Returns the lines seen and the screen.
  local function fight(party, foe, settings, label, opts)
    opts = opts or {}
    for key, value in pairs(settings) do Options.set(save, key, value) end
    save.party = party
    L.check(world:startBattle({ wild = foe }), "%s: a wild battle starts", label)
    local screen
    L.waitFor("the battle screen", function()
      local top = game.stack:top()
      if top and top.battle then screen = top return true end
    end, 600)
    local lines, last = {}, nil
    local shot = false
    for _ = 1, 4000 do
      if game.stack:top() ~= screen then
        -- a level-up's stat box or a move prompt over the battle
        local top = game.stack:top()
        if not (top and top ~= screen and screen and game.stack.states) then break end
        local inside = false
        for _, st in ipairs(game.stack.states) do if st == screen then inside = true end end
        if not inside then break end
        L.U.tap(game, "b")
        L.U.wait(2)
      else
        local line = screen.message and flat(screen.message) or ""
        if line ~= "" and line ~= last then
          lines[#lines + 1] = line
          last = line
          if line:find("Exp", 1, true) and not shot then
            shot = true
            L.U.wait(20)
            L.U.still(game, L.out .. "/exp-" .. label .. ".png")
          end
        end
        if screen.battle and screen.battle.enemy then
          if opts.catch and not opts.caught and screen.phase == "menu" then
            opts.caught = true
            screen.battle:caught(screen.battle.enemy)
          end
          if (screen.battle.enemy.hp or 0) > 1 then screen.battle.enemy.hp = 1 end
        end
        if screen.phase == "menu" then
          L.U.tap(game, "a")
          L.U.wait(3)
          if screen.phase == "moves" then L.U.tap(game, "a") end
        else
          L.U.tap(game, "a")
        end
        L.U.wait(1)
      end
    end
    L.check(game.stack:top() ~= screen, "%s: the battle ended", label)
    for _, line in ipairs(lines) do
      if line:find("Exp", 1, true) or line:find("EXP", 1, true) or line:find("grew", 1, true) then
        L.say("%s: %s", label, line)
      end
    end
    return lines
  end
  local function count(lines, pattern)
    local n = 0
    for _, line in ipairs(lines) do if line:find(pattern) then n = n + 1 end end
    return n
  end
  local pidgey = data.pokemon.PIDGEY
  local base = pidgey and pidgey.baseExp or 0
  L.say("Pidgey's base experience: %d", base)

  -- 1. Old, one participant.
  local a = mon("CYNDAQUIL", 5)
  local before = a.experience
  local lines = fight({ a }, mon("PIDGEY", 5, { wild = true }), { exp = "old", expShare = "held" }, "old")
  local want = math.floor(base * 5 / 7)
  L.check(a.experience - before == want, "Old: a L5 Pidgey pays %d (got %d)", want, a.experience - before)
  L.check(count(lines, "gained") == 1, "one line")

  -- EXP RATE 50%: half of it.
  a = mon("CYNDAQUIL", 5)
  before = a.experience
  fight({ a }, mon("PIDGEY", 5, { wild = true }), { exp = "old", expShare = "held", expRate = 50 }, "rate50")
  L.check(a.experience - before == math.floor(want / 2), "EXP RATE 50%%: %d (got %d)", math.floor(want / 2),
    a.experience - before)
  Options.set(save, "expRate", 100)

  -- 2. Held: a holder on the bench.
  a = mon("CYNDAQUIL", 5)
  local b = mon("TOTODILE", 5)
  b.item = "EXP_SHARE"
  local ea, eb = a.experience, b.experience
  lines = fight({ a, b }, mon("PIDGEY", 5, { wild = true }), { exp = "old", expShare = "held" }, "held-bench")
  local half = math.floor(want / 2)
  L.check(a.experience - ea == half and b.experience - eb == half,
    "Held: participant %d and bench holder %d, %d each", a.experience - ea, b.experience - eb, half)
  L.check(count(lines, "gained") == 2, "two lines, one each")
  -- The participant holds it.
  a = mon("CYNDAQUIL", 5)
  a.item = "EXP_SHARE"
  b = mon("TOTODILE", 5)
  ea, eb = a.experience, b.experience
  lines = fight({ a, b }, mon("PIDGEY", 5, { wild = true }), { exp = "old", expShare = "held" }, "held-self")
  L.check(a.experience - ea == want, "Held: a participant holding the Share gets %d (got %d)", want, a.experience - ea)
  L.check(b.experience - eb == 0, "the bench without it gets nothing")
  L.check(count(lines, "gained") == 1, "one line")

  -- 3. Gen 6 and reduced.
  for _, case in ipairs({ { "gen6", 2 }, { "gen6reduced", 4 } }) do
    a = mon("CYNDAQUIL", 5)
    b = mon("TOTODILE", 5)
    local c = mon("CHIKORITA", 5)
    ea, eb = a.experience, b.experience
    local ec = c.experience
    lines = fight({ a, b, c }, mon("PIDGEY", 5, { wild = true }), { exp = "old", expShare = case[1] }, case[1])
    local rest = math.floor(want / case[2])
    L.check(a.experience - ea == want, "%s: the participant whole (%d)", case[1], a.experience - ea)
    L.check(b.experience - eb == rest and c.experience - ec == rest,
      "%s: the rest %d and %d, want %d", case[1], b.experience - eb, c.experience - ec, rest)
    L.check(count(lines, "rest of your team") == 1, "%s: one summary line", case[1])
  end

  -- 4. New.
  a = mon("CYNDAQUIL", 20)
  ea = a.experience
  local Experience = runtimeModule("runtime.battle.Experience")
  local newBase = Experience and Experience.env and Experience.env.newBase({ species = "PIDGEY", level = 40 })
  L.say("Pidgey's new base: %s", tostring(newBase))
  -- The L40 foe moves first: Growl, so a critical Tackle cannot end the
  -- case with a whiteout (the battle RNG's draws shift as the cart grows).
  local strong = mon("PIDGEY", 40, { wild = true })
  strong.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  lines = fight({ a }, strong, { exp = "new", expShare = "held" }, "new")
  L.check(newBase == 50, "GetNewBaseExp: Pidgey 50")
  L.check(a.experience - ea == 742, "New: a L40 Pidgey to a L20 mon pays 742 (got %d)", a.experience - ea)

  -- 5. No: EVs only.
  a = mon("CYNDAQUIL", 5)
  ea = a.experience
  local evs = 0
  for _, v in pairs(a.statExp or {}) do if type(v) == "number" then evs = evs + v end end
  lines = fight({ a }, mon("PIDGEY", 5, { wild = true }), { exp = "none", expShare = "held" }, "none")
  local evs2 = 0
  for _, v in pairs(a.statExp or {}) do if type(v) == "number" then evs2 = evs2 + v end end
  L.check(a.experience == ea, "No: no experience")
  L.check(evs2 > evs, "No: the EVs still come (%d -> %d)", evs, evs2)
  L.check(count(lines, "gained") == 0, "No: no line")

  -- 6. A catch pays.
  a = mon("CYNDAQUIL", 5)
  ea = a.experience
  local caughtLines = fight({ a }, mon("PIDGEY", 5, { wild = true }), { exp = "old", expShare = "held" }, "catch",
    { catch = true })
  L.check(a.experience - ea >= want, "a catch paid the participant (%d)", a.experience - ea)

  Options.set(save, "exp", "old")
  Options.set(save, "expShare", "held")
  L.pass("Polished's experience: Old, the Exp. Share split, Gen 6, New, No and the catch")
end
