-- Phase 32, PR 9: the long run's balance reading (a report only).
--
-- In chain mode, every foe beaten is counted at the cart's award
-- (Experience.award): what Experience.amount would pay one Pokemon that
-- fought it alone at the natural level, unless the party is a lent one
-- (L.lendParty).  The total goes from segment to segment beside
-- the checkpoints (CHECKPOINT_DIR/<segment>-start.exp).  At each boss (a
-- gym leader, a rival, Cap and Laser, the Elite Four, Blue, Oak, Red: the
-- cart's own Retry.bossTrainer, and RED and OAK by name) one line:
--
--   balance: CLASS NAME top=T natural=N party=P exp=E
--
-- T the boss's highest level; N the level the party would have if all the
-- experience the run's real battles gave had been shared by six (from L5,
-- on the medium slow curve); P the lead's level as it goes in (after the
-- assists).  tools/longrun.sh gathers the lines into balance.md.
--
-- What it says and does not: the run fights only the trainers on its path
-- and almost no wild Pokemon, so N is a floor.
--
-- --fair (DRIVER_FAIR=K, tools/longrun.sh --fair): the K-th boss of the
-- segment is tried with the party lowered to the natural level N (moves
-- and items kept).  Before it, the level raises of the assists
-- (L.assist with a level, spec.level, spec.partyLevel) are skipped from
-- the end of the (K-1)-th boss on; heals and field assists still happen.
-- When the K-th boss's battle ends (or a battle is lost before it), one
-- line "fair: K CLASS NAME win|lose ..." and the process ends.  The
-- segment's own run, assisted, is a separate process from the same save,
-- so nothing of the try is kept.
return function(L)
  if not L.chain then return nil end
  -- One state a process (each driver dofiled in it has its own L).
  local B = rawget(_G, "BALANCE")
  if B then return B end
  B = { fair = tonumber(os.getenv("DRIVER_FAIR") or ""), bosses = 0, exp = 0 }
  rawset(_G, "BALANCE", B)
  local function lent() return L.shared.lent end

  local function module(suffix)
    for key, value in pairs(package.loaded) do
      if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" then return value end
    end
  end

  local function expPath(name) return L.checkpoints .. "/" .. name .. ".exp" end

  -- The total so far, from the segment's start.
  function B.load(from)
    local f = io.open(expPath(from), "r")
    if f then
      B.exp = tonumber(f:read("*l") or "") or 0
      f:close()
    end
    L.say("balance: from %s, %d experience so far", from, B.exp)
  end

  function B.saveFor(name)
    local f = io.open(expPath(name), "w")
    if f then
      f:write(tostring(B.exp), "\n")
      f:close()
    end
  end

  -- Whether the level raises are off (--fair, from the (K-1)-th boss's end).
  function B.raisesOff()
    return B.fair ~= nil and B.bosses >= B.fair - 1
  end

  function B.watch()
    if rawget(_G, "BALANCE_WATCHING") then return end
    rawset(_G, "BALANCE_WATCHING", true)
    local Experience = module("runtime.battle.Experience")
    if not (Experience and Experience.award and Experience.amount) then return end
    local award = Experience.award
    -- Each foe beaten: what the cart would pay ONE Pokemon that fought it
    -- alone at the natural level (so a party at L100, paid nothing, or an
    -- assisted one, paid less under the "new" formula, does not lower the
    -- count).  The award itself goes on unchanged.
    Experience.award = function(battle, ctx, settings, env, ...)
      local ok, q = pcall(function()
        if lent() or not settings or settings.exp == "none" then return 0 end
        local loser = ctx and ctx.loser or battle.enemy
        local base
        if settings.exp == "new" then
          base = env and env.newBase and env.newBase(loser)
        else
          local def = battle.speciesDef and battle:speciesDef(loser)
          base = def and def.baseExp
        end
        local game = L.theGame()
        return Experience.amount({
          base = base or 0, mode = settings.exp, foeLevel = loser and loser.level or 1,
          level = game and B.natural(game) or 5, trainer = battle.trainer ~= nil,
          participant = true, participants = 1, holders = 0, rate = settings.expRate,
        })
      end)
      if ok then B.exp = B.exp + (tonumber(q) or 0) end
      return award(battle, ctx, settings, env, ...)
    end
  end

  local function isBoss(game, trainer)
    if type(trainer) ~= "table" then return false end
    local cls = tostring(trainer.classId or trainer.class)
    if cls == "RED" or cls == "OAK" then return true end
    local Retry = module("runtime.Retry")
    local classes = game.data and game.data.trainers and game.data.trainers.classes
    return Retry and Retry.bossTrainer and Retry.bossTrainer(trainer, classes) or false
  end

  -- The level the run's party would have: exp(L5) + the total / 6, on the
  -- starters' curve (medium slow) whoever leads, so the column compares.
  function B.natural(game)
    local Mon = require("src.battle.gen2.Mon")
    local growth = Mon.growthFor(game.data, "GROWTH_MEDIUM_SLOW")
    local have = Mon.experienceForLevel(growth, 5) + math.floor(B.exp / 6)
    local level = 5
    while level < 100 and Mon.experienceForLevel(growth, level + 1) <= have do level = level + 1 end
    return level
  end

  local function lead(game)
    for _, mon in ipairs(game.save.party or {}) do
      if not (mon.egg or mon.isEgg) then return mon end
    end
  end

  -- A battle about to be fought: the boss's line.
  function B.before(game, battle)
    local trainer = battle and battle.trainer
    battle.cartBalanceBoss = isBoss(game, trainer) or nil
    if not battle.cartBalanceBoss or lent() then return end
    local top = 0
    for _, mon in ipairs(battle.enemyParty or {}) do top = math.max(top, tonumber(mon.level) or 0) end
    local first = lead(game)
    -- --fair: the boss tried is met by the party lowered to the natural
    -- level (the party as it stands carries every earlier segment's
    -- raises, so it says little).  Moves and items stay as they are.
    if B.fair and B.bosses == B.fair - 1 then
      local Mon = require("src.battle.gen2.Mon")
      local level = B.natural(game)
      for _, mon in ipairs(game.save.party or {}) do
        if not (mon.egg or mon.isEgg) and (mon.level or 1) > level then
          local def = game.data.pokemon[mon.species]
          mon.level = level
          mon.experience = Mon.experienceForLevel(Mon.growthFor(game.data, def and def.growthRate), level)
          Mon.refreshStats(mon, game.data)
          mon.hp = mon.maxHp
        end
      end
      -- The battle's own copies of the party, when it holds them.
      for _, mon in ipairs(battle.party or {}) do
        if not (mon.egg or mon.isEgg) and (mon.level or 1) > level then
          mon.level = level
          Mon.refreshStats(mon, game.data)
          mon.hp = mon.maxHp
        end
      end
      L.say("fair: the party lowered to the natural L%d for this boss", level)
    end
    L.say("balance: %s %s top=%d natural=%d party=%d exp=%d", tostring(trainer.classId or trainer.class),
      tostring(trainer.name), top, B.natural(game), first and first.level or 0, B.exp)
  end

  -- A battle's end: the count of bosses, and --fair's verdict.
  function B.after(game, battle, entry)
    if battle.cartBalanceBoss and not lent() then B.bosses = B.bosses + 1 end
    if not B.fair then return end
    local done = battle.cartBalanceBoss and not lent() and B.bosses == B.fair
    local lostBefore = not done and B.raisesOff() and entry.outcome == "lose"
    if not (done or lostBefore) then return end
    local first = lead(game)
    local trainer = battle.trainer or {}
    L.say("fair: %d %s %s %s%s (lead %s L%s, natural L%d)",
      B.fair, tostring(trainer.classId or trainer.class or "wild"),
      tostring(trainer.name or ""), entry.outcome, lostBefore and " before the boss" or "",
      tostring(first and first.species), tostring(first and first.level), B.natural(game))
    B.stop()
  end

  -- The end of a try: nothing is saved for the next segment.
  function B.stop()
    L.say("fair: done")
    io.stdout:flush()
    os.exit(0)
  end

  return B
end
