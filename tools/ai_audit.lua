-- The battle AI audit's driver (docs/dev/battle-ai-audit-plan.md): every
-- trainer of the game against a stock player team at the trainer's top
-- level, every enemy decision written as a TSV row with the score of each
-- move.  Run by tools/ai_report.sh, never by tools/drivers.sh (it is not
-- under cart/tests/drivers).
--
-- The player's team: six Pokemon of the level's tier with Sets.lua's moves,
-- always using its strongest move (AUDIT_POLICY=setup: a set-up move on the
-- first turn of each).  Badges are guessed from the trainer's top level.
--
-- AUDIT_POLICY=human (docs/dev/ai-trainers-difficulty-plan.md, PR 6) plays
-- a player instead of a punching bag: a team at the level a player has by
-- that badge count (HUMAN_LEVEL), not at the trainer's top level, of three
-- to six Pokemon, with Sets.lua's moves, the held items of
-- challenge/Items.lua and the EVs of the battles fought so far.  It
-- switches when no attack touches the enemy or a shown move knocks it out
-- and a bench Pokemon takes it better, drinks a potion at a third HP
-- (three per battle), sets up when it survives two hits, and sends in the
-- bench Pokemon that takes the enemy best after a faint.
--
-- Environment: AUDIT_OUT (the TSV), AUDIT_DIFF (normal,hard,ultra; a comma
-- list), AUDIT_ONLY (a pattern on the class id), AUDIT_VARIANT (A/B
-- switches below, ";"-separated), AUDIT_POLICY (attack, setup, human),
-- AUDIT_SCALING (LEVEL SCALING for the run: off, bosses, all; unset keeps
-- the save's), AUDIT_PLAYER (a fixed player team for the attack policy,
-- "SCIZOR@60:NIGHT_SLASH,X_SCISSOR;...", at the trainer's top level
-- without @),
-- DRIVER_SEED (tools/cart_run.sh).
--
-- For tools/boss_report.sh (docs/dev/boss-sets-plan.md): AUDIT_IDS (a comma
-- list of trainer ids: only those battles), AUDIT_BADGES ("ID=n,...": the
-- badges a battle is fought at instead of the guess from its top level),
-- AUDIT_TEAMS (a TSV of every enemy team as it reaches battle: species,
-- level, item, ability, nature, moves) and AUDIT_PROBE (a Lua file of test
-- teams, { name = { host = "CLAIR1", badges = 7, team = { BossSets rows } } }:
-- each is fought as its host's written team, labelled PROBE_name, instead
-- of the game's trainers).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local EngineAi = require("src.battle.gen2.Ai")
local Trainers = require("src.world.gen2.Trainers")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local TIERS = {
  { 17, { "CYNDAQUIL", "PIDGEY", "GEODUDE", "MAREEP", "BELLSPROUT", "POLIWAG" } },
  { 35, { "QUILAVA", "PIDGEOTTO", "GRAVELER", "FLAAFFY", "WEEPINBELL", "POLIWHIRL" } },
  { 999, { "TYPHLOSION", "PIDGEOT", "GOLEM", "AMPHAROS", "VICTREEBEL", "POLIWRATH" } },
}
local function badgesFor(level)
  local t = { { 12, 0 }, { 17, 1 }, { 21, 2 }, { 25, 3 }, { 30, 4 }, { 33, 5 }, { 37, 6 }, { 41, 7 }, { 50, 8 },
    { 55, 10 }, { 60, 12 } }
  for _, r in ipairs(t) do if level <= r[1] then return r[2] end end
  return 16
end

-- The human policy's level by badge count (the badges badgesFor guesses).
-- The ends are the simulation of 2026-11-11 over every trainer of the game
-- (EXP Old, Share Held: 61 to 66 after Lance, 70 to 76 at Red); the steps
-- between follow the gyms, a player meeting each leader a level or two
-- under its ace.  With no badge the player has the trainer's top level plus
-- one, up to 12: the first rivals meet a starter at 5.
local HUMAN_LEVEL = { [0] = 12, [1] = 16, [2] = 20, [3] = 24, [4] = 28, [5] = 32, [6] = 35, [7] = 39,
  [8] = 45, [10] = 55, [12] = 62, [16] = 70 }
-- A Johto team, in the order a player catches it.  Each evolves by
-- Scaling.evolve's trainer rule at the player's level (a stone or a trade
-- at Scaling.OTHER_LEVELS).
local HUMAN_LINE = { "CYNDAQUIL", "PIDGEY", "MAREEP", "GEODUDE", "BELLSPROUT", "POLIWAG" }
-- The potion a player carries by badge count, and what it heals (the
-- engine's AI amounts; MAX_POTION all).
local HUMAN_POTIONS = { { 0, "POTION", 20 }, { 2, "SUPER_POTION", 50 }, { 6, "HYPER_POTION", 200 },
  { 10, "MAX_POTION", 999 } }
local HUMAN_POTION_LIMIT = 3

local function humanLevel(badges, top)
  if badges == 0 then return math.max(5, math.min(HUMAN_LEVEL[0], top + 1)) end
  return HUMAN_LEVEL[badges] or HUMAN_LEVEL[16]
end
local function humanSize(badges, level)
  if badges == 0 then return level <= 7 and 1 or level <= 10 and 2 or 3 end
  return math.min(6, badges + 3)
end
-- EVs from the battles fought: 20 plus 40 a badge, up to 510, even over
-- the six stats.
local function humanEv(badges) return math.floor(math.min(510, 20 + 40 * badges) / 6) end
local function humanPotion(badges)
  local pick
  for _, p in ipairs(HUMAN_POTIONS) do if badges >= p[1] then pick = p end end
  return pick[2], pick[3]
end

return function(game)
  L.open("aiaudit")
  L.game = game
  L.U.wait(5)
  local data, save = game.data, game.save
  local Options = runtimeModule("runtime.Options")
  local Ai = runtimeModule("runtime.battle.Ai")
  local AiSharp = runtimeModule("runtime.battle.AiSharp")
  local Sets = runtimeModule("runtime.battle.challenge.Sets")
  local ChallengeItems = runtimeModule("runtime.battle.challenge.Items")
  local Scaling = runtimeModule("runtime.battle.Scaling")
  local Identity = runtimeModule("runtime.battle.Identity")
  local ItemIds = runtimeModule("runtime.Items")
  local out = io.open(os.getenv("AUDIT_OUT") or "/tmp/aiaudit.tsv", "w")
  local only = os.getenv("AUDIT_ONLY")
  if only == "" then only = nil end
  local function csvSet(text)
    if not text or text == "" then return nil end
    local set = {}
    for x in text:gmatch("[^,%s]+") do set[x] = true end
    return set
  end
  local onlyIds = csvSet(os.getenv("AUDIT_IDS"))
  local badgesById = {}
  for id, n in (os.getenv("AUDIT_BADGES") or ""):gmatch("([%w_]+)=(%d+)") do badgesById[id] = tonumber(n) end
  local teamsOut = os.getenv("AUDIT_TEAMS")
  teamsOut = teamsOut and teamsOut ~= "" and io.open(teamsOut, "w") or nil
  if teamsOut then
    teamsOut:write(table.concat({ "diff", "badges", "class", "member", "slot", "species", "level", "item", "ability",
      "nature", "moves" }, "\t"), "\n")
  end
  local probePath = os.getenv("AUDIT_PROBE")
  local probes = probePath and probePath ~= "" and dofile(probePath) or nil
  local policy = os.getenv("AUDIT_POLICY") or "attack"
  local scaling = os.getenv("AUDIT_SCALING")
  if scaling == "" then scaling = nil end

  -- capture the last scored choice
  local last
  local choose = EngineAi.choose
  EngineAi.choose = function(context)
    local id, scores = choose(context)
    local moves = {}
    for _, move in ipairs(context.moves or {}) do
      if (move.pp or 0) > 0 then moves[#moves + 1] = move.id end
    end
    last = { id = id, scores = scores, moves = moves, flags = context.flags }
    return id, scores
  end
  local chosenByTurn
  -- the item a trainer used this turn (Ai.switchOrItem calls Ai.useItem)
  local usedItem
  local useItem = Ai.useItem
  Ai.useItem = function(b, id)
    usedItem = id
    return useItem(b, id)
  end
    local Runtime = require("src.mods.Runtime")
  local okOn = pcall(function()
    Runtime.events:on("battle.turn_started",
      function(p) chosenByTurn = p.enemyAction and p.enemyAction.move or false end)
  end)

  local function setBadges(n)
    local b = {}
    for i = 1, math.min(n, 8) do b["J" .. i] = true end
    save.player.badges = b
    local k = {}
    for i = 9, n do k["K" .. i] = true end
    save.player.kantoBadges = k
    -- Polished's badge-levelled rows (Kiyo, Cheryl...) are levelled again
    -- on `map.entered` (cart/runtime/Trainers.lua): without it they stay at
    -- the no-badge level whatever the badges.
    pcall(Runtime.emit, "map.entered", { auditBadges = n })
  end

  -- AUDIT_PLAYER: a fixed team instead, "SPECIES:MOVE,MOVE;SPECIES:..."
  -- (a playtest repro), at the trainer's top level.
  local fixed = os.getenv("AUDIT_PLAYER")
  if fixed == "" then fixed = nil end
  local function fixedTeam(level)
    local party = {}
    for entry in fixed:gmatch("[^;]+") do
      local sp, at, moves = entry:match("^%s*([%w_]+)@?(%d*)%s*:?%s*(.*)$")
      local m = Mon.new(data, sp, tonumber(at) or level)
      if moves and moves ~= "" then
        m.moves = {}
        for id in moves:gmatch("[%w_]+") do
          local d = data.moves[id]
          m.moves[#m.moves + 1] = { id = id, pp = d and d.pp or 20, maxPp = d and d.pp or 20 }
        end
      end
      party[#party + 1] = m
    end
    return party
  end

  local function playerTeam(level, badges)
    if fixed then return fixedTeam(level) end
    local species
    for _, tier in ipairs(TIERS) do if level <= tier[1] then species = tier[2] break end end
    local party = {}
    for i, sp in ipairs(species) do
      local m = Mon.new(data, sp, level)
      local ids = Sets and Sets.moves(sp, level, math.max(badges, 3), data, { hash = i })
      if ids and #ids > 0 then
        m.moves = {}
        for _, id in ipairs(ids) do
          local d = data.moves[id]
          m.moves[#m.moves + 1] = { id = id, pp = d and d.pp or 20, maxPp = d and d.pp or 20 }
        end
      end
      party[#party + 1] = m
    end
    return party
  end

  -- The human policy's team: HUMAN_LINE at the badge's level, evolved,
  -- with Sets.moves, the EVs of humanEv and challenge/Items.lua's items.
  local function humanTeam(top, badges)
    local level = humanLevel(badges, top)
    local party = {}
    for i = 1, humanSize(badges, level) do
      local sp = HUMAN_LINE[i]
      if Scaling then sp = Scaling.evolve(data.pokemon, sp, 1, level, { trainer = true, seed = i }) or sp end
      local m = Mon.new(data, sp, level)
      if Identity then pcall(Identity.convert, m, data) end
      local ids = Sets and Sets.moves(sp, level, badges, data, { hash = i })
      if ids and #ids > 0 then
        m.moves = {}
        for _, id in ipairs(ids) do
          local d = data.moves[id]
          m.moves[#m.moves + 1] = { id = id, pp = d and d.pp or 20, maxPp = d and d.pp or 20 }
        end
      end
      m.statExp = m.statExp or {}
      for _, key in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
        m.statExp[key] = humanEv(badges)
      end
      m.hp = nil
      if Identity then Identity.restat(m, data) end
      m.hp = m.maxHp or m.hp
      party[#party + 1] = m
    end
    if ChallengeItems and badges >= 1 then
      ChallengeItems.team(party, { badges = badges, classIndex = 0, member = 0,
        species = function(id) return data.pokemon[id] end,
        moveDef = function(id) return data.moves[id] end,
        itemId = function(id) return ItemIds and ItemIds.engineId and ItemIds.engineId(id) or id end })
      for _, m in ipairs(party) do m.cartChallengeItem = nil end
    end
    return party
  end

  local function pctHp(m) return math.floor(100 * (m.hp or 0) / math.max(1, m.maxHp or (m.stats and m.stats.hp) or 1)) end
  local function stagesStr(b, side)
    local s, t = b.stages[side] or {}, {}
    for k, v in pairs(s) do if v ~= 0 then t[#t + 1] = k .. "=" .. v end end
    table.sort(t)
    return table.concat(t, ",")
  end
  local function aliveCount(party)
    local n = 0
    for _, m in ipairs(party) do if (m.hp or 0) > 0 and not m.isEgg then n = n + 1 end end
    return n
  end

  local function playerPick(b)
    local bestId, bestD = nil, -1
    for _, mv in ipairs(b.player.moves or {}) do
      if (mv.pp or 0) > 0 then
        local def = b:moveDef(mv.id)
        local d = 0
        if def and (def.power or 0) > 0 then
          local ok, x = pcall(Ai.damage, b, b.player, b.enemy, def, mv.id)
          d = (ok and x or 0) * math.min(100, (def.accuracy and def.accuracy > 0) and def.accuracy or 100) / 100
          local okm, mu = pcall(Ai.matchup, b, b.player, b.enemy, def, mv.id)
          if okm and mu == 0 then d = 0 end
        end
        if d > bestD then bestId, bestD = mv.id, d end
      end
    end
    -- the "setup" policy: the first turn of each of its Pokemon is a set-up move
    if policy == "setup" and (b:volatile(b.player).turnsTaken or 0) < 2 then
      for _, mv in ipairs(b.player.moves or {}) do
        local def = b:moveDef(mv.id)
        if def and AiSharp.SETUP_STATS[def.effect] and (mv.pp or 0) > 0 then return mv.id end
      end
    end
    return bestId or (b.player.moves[1] and b.player.moves[1].id)
  end

  -- ------------------------------------------------ the human policy
  -- The damage `attacker` does to `defender` with a move (no roll, no
  -- critical), 0 for an immune target.
  local function hit(b, attacker, defender, id)
    local def = b:moveDef(id)
    if not def or (def.power or 0) <= 0 then return 0 end
    local okm, mu = pcall(Ai.matchup, b, attacker, defender, def, id)
    if okm and mu == 0 then return 0 end
    local ok, d = pcall(Ai.damage, b, attacker, defender, def, id)
    return ok and d or 0
  end
  -- With `mon` standing on the player's side (a bench Pokemon comes in
  -- with clean stages), run f.
  local function asPlayer(b, mon, f)
    if mon == b.player then return f() end
    local was, stages = b.player, b.stages.player
    b.player, b.stages.player = mon, Battle.newStages()
    local ok, x, y = pcall(f)
    b.player, b.stages.player = was, stages
    if ok then return x, y end
    return 0
  end
  -- The enemy's worst hit on the player's `mon` among `ids` (a set).
  local function threatOn(b, mon, ids)
    return asPlayer(b, mon, function()
      local worst = 0
      for id in pairs(ids) do worst = math.max(worst, hit(b, b.enemy, b.player, id)) end
      return worst
    end)
  end
  -- The player's best attack on the enemy: id, damage weighed by accuracy.
  local function bestAttack(b, mon)
    return asPlayer(b, mon, function()
      local bestId, bestD = nil, 0
      for _, mv in ipairs(mon.moves or {}) do
        if (mv.pp or 0) > 0 then
          local def = b:moveDef(mv.id)
          local acc = def and def.accuracy and def.accuracy > 0 and math.min(100, def.accuracy) or 100
          local d = hit(b, b.player, b.enemy, mv.id) * acc / 100
          if d > bestD then bestId, bestD = mv.id, d end
        end
      end
      return bestId, bestD
    end)
  end
  local function playerFirst(b, myMove)
    local okP, pp = pcall(b.movePriority, b, myMove)
    local mine = okP and pp or 0
    local okS, ps = pcall(b.effectiveSpeed, b, b.player)
    local okE, es = pcall(b.effectiveSpeed, b, b.enemy)
    if mine > 0 then return true end
    return okS and okE and ps > es
  end
  local function enemyMoves(b)
    local all = {}
    for _, mv in ipairs(b.enemy.moves or {}) do all[mv.id] = true end
    return all
  end
  -- The bench Pokemon that takes the enemy best: the lowest share of its HP
  -- the shown moves (the enemy's own when none is shown) take, among those
  -- that touch the enemy and survive a hit.  `than`: the share to beat.
  local function bestBench(b, shown, than)
    local pick, share = nil, than or math.huge
    for i, mon in ipairs(b.party) do
      if mon ~= b.player and (mon.hp or 0) > 0 and not mon.isEgg then
        local t = threatOn(b, mon, shown)
        local _, d = bestAttack(b, mon)
        local s = t / math.max(1, mon.hp)
        if d > 0 and t < mon.hp and s < share then pick, share = i, s end
      end
    end
    return pick
  end
  -- The human policy's three choices before an attack; each answers an
  -- action and its label, or nil.  `t` the turn's reading (humanAction).
  local function humanSwitch(b, H, t)
    local p, e = b.player, b.enemy
    if t.myKO or (H.switched[e] or 0) >= 1 or b:switchLocked() then return nil end
    if not (t.myD == 0 or t.shownThreat >= (p.hp or 0)) then return nil end
    local than = t.myD == 0 and math.huge or t.shownThreat / math.max(1, p.hp or 1)
    local idx = bestBench(b, t.guess, than)
    if not idx then return nil end
    H.switched[e] = (H.switched[e] or 0) + 1
    return { kind = "switch", index = idx }, "switch:" .. tostring(b.party[idx].species)
  end
  local function humanHeal(b, H, t)
    local p = b.player
    if t.myKO or H.potions >= HUMAN_POTION_LIMIT or (p.hp or 0) * 3 > (p.maxHp or 1) then return nil end
    local id, amount = humanPotion(H.badges)
    local healed = math.min(p.maxHp, p.hp + amount)
    if t.threat >= healed then return nil end
    -- the bag's own effect; Battle:takeTurn plays the turn of an item
    p.hp = healed
    H.potions = H.potions + 1
    return { kind = "item", item = id }, "item:" .. id
  end
  local function humanSetup(b, t)
    local p = b.player
    if t.myKO or t.threat * 2 >= (p.hp or 0) then return nil end
    for _, mv in ipairs(p.moves or {}) do
      local def = b:moveDef(mv.id)
      local stats = def and AiSharp.SETUP_STATS[def.effect]
      if stats and (mv.pp or 0) > 0 and stats[1] ~= "evasion" and stats[1] ~= "accuracy"
          and (b.stages.player[stats[1]] or 0) < 2 then
        return { kind = "move", move = mv.id }, mv.id
      end
    end
    return nil
  end
  -- One turn of the human policy: an action for Battle:takeTurn and its
  -- label for the TSV.  The threat it reads is the worst of the enemy's
  -- shown moves; before any is shown, of the enemy's own (a player's guess
  -- at a Pokemon it knows).
  local function humanAction(b, H)
    local p, e = b.player, b.enemy
    local shown = H.shown[e] or {}
    local t = { guess = next(shown) and shown or enemyMoves(b) }
    local myMove, myD = bestAttack(b, p)
    t.myD = myD
    t.myKO = myMove ~= nil and myD >= (e.hp or 0) and playerFirst(b, myMove)
    t.threat = threatOn(b, p, t.guess)
    t.shownThreat = threatOn(b, p, shown)
    local v = b:volatile(p)
    if not (v.chargeMove or v.rampageMove or v.rolloutLock or v.recharge or v.bideTurns) then
      local action, label = humanSwitch(b, H, t)
      if not action then action, label = humanHeal(b, H, t) end
      if not action then action, label = humanSetup(b, t) end
      if action then return action, label end
    end
    local id = myMove or playerPick(b)
    return { kind = "move", move = id }, id
  end

  -- variants (A/B)
  local variant = os.getenv("AUDIT_VARIANT") or ""
  local function has(v) return (";" .. variant .. ";"):find(";" .. v .. ";", 1, true) ~= nil end
  if has("noflee") then
    local w = Ai.wantsSwitch
    Ai.wantsSwitch = function(b)
      local weight, index = w(b)
      if weight ~= 0 and AiSharp.active(b) and (b.enemy.hp or 0) * 3 <= (b.enemy.maxHp or 1)
          and AiSharp.touches(Ai, b, b.enemy) ~= false then
        return 0, nil
      end
      return weight, index
    end
  end
  if has("noswagger") then
    Ai.SMART.EFFECT_SWAGGER = function(cart)
      if AiSharp.active(cart.b) then return 10 end
      return Ai.SMART.EFFECT_ATTRACT(cart)
    end
  end
  if has("sleep") then
    Ai.SMART.EFFECT_SLEEP = function(cart)
      if AiSharp.active(cart.b) and not cart.b.player.status then return -2 end
      return 0
    end
  end
  if has("nodown") then
    -- stat-downs on the player's first turn: no encouragement
    AiSharp.SITES.SETUP_FIRST = "carry"
  end
  local function row(t) out:write(table.concat(t, "\t"), "\n") end
  row({ "diff", "badges", "class", "member", "boss", "turn", "act", "eSpecies", "eLevel", "eHp", "eStatus", "eItem",
    "pSpecies", "pHp", "pStatus", "pAlive", "eAlive", "chosen", "effect", "power", "score", "tied", "scores",
    "koMoves", "result", "eStages", "pStages", "weather", "flags", "eMoves", "pMove", "why", "pTeam" })
  L.say("priority: QUICK_ATTACK %s SUCKER_PUNCH %s", tostring(data.moves.QUICK_ATTACK and data.moves.QUICK_ATTACK.priority), tostring(data.moves.SUCKER_PUNCH and data.moves.SUCKER_PUNCH.priority))

  local battles, errors = 0, 0
  local shownTeams = {}
  local function fight(diff, classId, _class, member, record)
    local okParty, party = pcall(Trainers.party, data, record)
    if not okParty or type(party) ~= "table" or #party == 0 then return end
    local top = 0
    for _, m in ipairs(party) do top = math.max(top, m.level or 0) end
    local badges = badgesById[record.id] or badgesFor(top)
    setBadges(badges)
    Options.set(save, "difficulty", diff)
    -- the party is built again under the badges and the difficulty
    party = Trainers.party(data, record)
    top = 0
    for _, m in ipairs(party) do top = math.max(top, m.level or 0) end
    local human = policy == "human" and { shown = {}, switched = {}, potions = 0, badges = badges } or nil
    save.party = human and humanTeam(top, badges) or playerTeam(top, badges)
    if human and not shownTeams[badges] then
      shownTeams[badges] = true
      local t = {}
      for _, m in ipairs(save.party) do
        local mv = {}
        for _, x in ipairs(m.moves or {}) do mv[#mv + 1] = x.id end
        t[#t + 1] = ("%s L%d %s [%s] ev%d"):format(m.species, m.level or 0, tostring(m.item or "-"),
          table.concat(mv, ","), (m.statExp or {}).attack or 0)
      end
      L.say("human team, %d badges: %s", badges, table.concat(t, "; "))
    end
    local b = Battle.new({ data = data, party = save.party, save = save,
      trainer = { class = record.class, classId = record.classId, memberId = record.id, name = record.name,
        party = party, baseMoney = record.baseMoney, items = { unpack(record.items or {}) },
        attributes = record.attributes } })
    -- What battle.started does in the game: the bag follows the team
    -- (TrainerBag.lua), then Hard's full bag (AiSharp.fillBag).
    local TrainerBag = runtimeModule("runtime.battle.TrainerBag")
    if TrainerBag then
      if TrainerBag.envOf then TrainerBag.apply(b, TrainerBag.envOf(b, Options)) else TrainerBag.apply(b) end
    end
    AiSharp.fillBag(b)
    battles = battles + 1
    if teamsOut then
      for i, m in ipairs(b.enemyParty or {}) do
        local mv = {}
        for _, x in ipairs(m.moves or {}) do mv[#mv + 1] = x.id end
        local okA, ability = pcall(Identity.abilityOf, m)
        teamsOut:write(table.concat({ diff, badges, classId, tostring(record.id or member), i, m.species, m.level or 0,
          tostring(m.item or ""), okA and tostring(ability or "") or "", tostring(m.dvs and m.dvs.nature or ""),
          table.concat(mv, ",") }, "\t"), "\n")
      end
    end
    local boss = AiSharp.isBoss(b) and 1 or 0
    local turn = 0
    while not b.over and turn < 80 do
      turn = turn + 1
      if aliveCount(b.party) == 0 or aliveCount(b.enemyParty) == 0 then break end
      local e, p = b.enemy, b.player
      local snap = { eSpecies = e.species, eLevel = e.level, eHp = pctHp(e), eStatus = e.status or "", eItem = e.item or "",
        pSpecies = p.species, pHp = pctHp(p), pStatus = p.status or "", pAlive = aliveCount(b.party),
        eAlive = aliveCount(b.enemyParty), eStages = stagesStr(b, "enemy"), pStages = stagesStr(b, "player"),
        weather = b.weather or "" }
      local em = {}
      for _, mv in ipairs(e.moves or {}) do em[#em + 1] = mv.id end
      snap.eMoves = table.concat(em, ",")
      -- knock-outs available at the minimum roll
      local kos = {}
      for _, mv in ipairs(e.moves or {}) do
        local def = b:moveDef(mv.id)
        if def and (def.power or 0) > 0 and (mv.pp or 0) > 0 then
          local okd, d = pcall(Ai.damage, b, e, p, def, mv.id)
          local okm, mu = pcall(Ai.matchup, b, e, p, def, mv.id)
          if okd and d and (not okm or mu > 0) and math.floor(d * 85 / 100) >= (p.hp or 0) then kos[#kos + 1] = mv.id end
        end
      end
      local why = {}
      do
        local okT, t = pcall(AiSharp.touches, Ai, b, b.enemy)
        if okT and t == false then why[#why + 1] = "notouch" end
        local okR, r = pcall(AiSharp.losingRace, Ai, b)
        if okR and r then why[#why + 1] = "race" end
        local okK, _, koP = pcall(AiSharp.threat, Ai, b, b.enemy)
        if okK and koP ~= nil then
          why[#why + 1] = "threatKO" .. ((koP > 0 or not Ai.enemyFaster(b)) and "+slower" or "+faster")
        end
        local okW, w = pcall(AiSharp.state.polishedWantsSwitch, b)
        if okW and w and w ~= 0 then why[#why + 1] = ("polished%x"):format(w) end
        local ev = b:volatile(b.enemy)
        if ev.encore or ev.cartChoiceSlot then why[#why + 1] = "locked" end
      end
      snap.why = table.concat(why, ",")
      local s0 = { sw = Ai.state.stats.switches or 0, it = Ai.state.stats.items or 0, lk = Ai.state.stats.lockedSwitches or 0 }
      last, chosenByTurn, usedItem = nil, nil, nil
      local action, pMove
      if human then
        action, pMove = humanAction(b, human)
      else
        pMove = playerPick(b)
        action = { kind = "move", move = pMove }
      end
      local okTurn, events = pcall(b.takeTurn, b, action)
      if not okTurn then
        errors = errors + 1
        L.say("ERROR %s %s %s: %s", diff, classId, tostring(record.id), tostring(events))
        break
      end
      local act = "move"
      if (Ai.state.stats.switches or 0) > s0.sw or (Ai.state.stats.lockedSwitches or 0) > s0.lk then act = "switch"
      elseif (Ai.state.stats.items or 0) > s0.it then act = "item" end
      -- what the enemy's move did
      local result, mine = {}, false
      local onField = e
      for _, ev in ipairs(events or {}) do
        if ev.kind == "move" then mine = ev.side == "enemy" end
        if ev.kind == "send" and ev.side == "enemy" and ev.mon then onField = ev.mon end
        if human and ev.kind == "move" and ev.side == "enemy" and ev.move then
          human.shown[onField] = human.shown[onField] or {}
          human.shown[onField][ev.move] = true
        end
        if mine and ev.kind == "message" and ev.text then
          local t = tostring(ev.text):lower()
          if t:find("failed") then result.failed = true end
          if t:find("affect") then result.immune = true end
          if t:find("missed") or t:find("avoid") then result.missed = true end
          if t:find("nothing happened") or t:find("no effect") then result.failed = true end
        end
      end
      local rs = {}
      for k in pairs(result) do rs[#rs + 1] = k end
      table.sort(rs)
      local chosen, effect, power, score, tied, scoresStr = "", "", "", "", "", ""
      if act == "move" and last then
        chosen = chosenByTurn or last.id or ""
        local def = b:moveDef(chosen)
        effect, power = def and def.effect or "", def and def.power or 0
        local lowest, parts, ties = math.huge, {}, {}
        for i, _ in ipairs(last.moves) do
          local sc = last.scores[i] or 0
          if sc < lowest then lowest = sc end
        end
        for i, id in ipairs(last.moves) do
          local sc = last.scores[i] or 0
          local d = b:moveDef(id)
          parts[#parts + 1] = ("%s:%d:%d"):format(id, sc, d and d.power or 0)
          if sc == lowest then ties[#ties + 1] = id end
        end
        score, tied, scoresStr = lowest, table.concat(ties, ","), table.concat(parts, "|")
      elseif act == "item" then
        chosen = usedItem or ""
      end
      row({ diff, badges, classId, tostring(record.id or member), boss, turn, act, snap.eSpecies, snap.eLevel, snap.eHp,
        snap.eStatus, snap.eItem, snap.pSpecies, snap.pHp, snap.pStatus, snap.pAlive, snap.eAlive, chosen, effect,
        power, score, tied, scoresStr, table.concat(kos, ","), table.concat(rs, ","), snap.eStages, snap.pStages,
        snap.weather, last and last.flags or "", snap.eMoves, pMove or "", snap.why, #b.party })
      if b.pendingSwitch and not b.over then
        local idx = human and bestBench(b, human.shown[b.enemy] or enemyMoves(b)) or Battle.firstHealthy(b.party)
        if not idx then idx = Battle.firstHealthy(b.party) end
        if not idx then break end
        pcall(b.forcedReplacement, b, "player", idx)
      end
    end
    row({ diff, badges, classId, tostring(record.id or member), boss, turn, "END", "", "", "", "", "", "", "", "",
      aliveCount(b.party), aliveCount(b.enemyParty), "", "", "", "", "", "", "", "", "", "", "", "", "", "", "",
      #b.party })
  end

  local saved = { party = save.party, badges = save.player.badges, kanto = save.player.kantoBadges,
    difficulty = Options.get(save, "difficulty"), levelScaling = Options.get(save, "levelScaling") }
  if scaling then Options.set(save, "levelScaling", scaling) end
  L.say("policy %s, LEVEL SCALING %s", policy, tostring(Options.get(save, "levelScaling")))
  local ids = {}
  for classId in pairs(data.trainers.classes) do ids[#ids + 1] = classId end
  table.sort(ids)
  local diffs = {}
  for d in (os.getenv("AUDIT_DIFF") or "normal,hard,ultra"):gmatch("[^,%s]+") do diffs[#diffs + 1] = d end
  local BossSets = runtimeModule("runtime.battle.challenge.BossSets")
  local function fightProbe(diff, name, probe)
    local host
    for classId, class in pairs(data.trainers.classes) do
      for m, tr in pairs(class.trainers or {}) do
        if tr.id == probe.host then host = { classId = classId, class = class, member = m } end
      end
    end
    if not (host and BossSets) then L.say("ERROR probe %s: no host %s", name, tostring(probe.host)) return end
    local okL, record = pcall(Trainers.lookup, data.trainers, host.class.index, host.member)
    if not (okL and record) then return end
    local saved2 = BossSets.TEAMS[probe.host]
    BossSets.TEAMS[probe.host] = probe.team
    badgesById[record.id] = probe.badges or (saved2 and saved2.badges)
    local ok, err = pcall(fight, diff, "PROBE_" .. name, host.class, host.member, record)
    BossSets.TEAMS[probe.host] = saved2
    if not ok then errors = errors + 1; L.say("ERROR probe %s: %s", name, tostring(err)) end
  end
  for _, diff in ipairs(diffs) do
    local probeNames = {}
    for name in pairs(probes or {}) do probeNames[#probeNames + 1] = name end
    table.sort(probeNames)
    for _, name in ipairs(probeNames) do fightProbe(diff, name, probes[name]) end
    for _, classId in ipairs(probes and {} or ids) do
      if not only or classId:find(only) then
        local class = data.trainers.classes[classId]
        local members = {}
        for m in pairs(class.trainers or {}) do members[#members + 1] = m end
        table.sort(members, function(a, c) return tostring(a) < tostring(c) end)
        for _, member in ipairs(members) do
          local okL, record = pcall(Trainers.lookup, data.trainers, class.index, member)
          if okL and record and (not onlyIds or onlyIds[record.id]) then
            local ok, err = pcall(fight, diff, classId, class, member, record)
            if not ok then errors = errors + 1; L.say("ERROR %s %s %s: %s", diff, classId, tostring(member), tostring(err)) end
          end
        end
      end
    end
    L.say("%s done: %d battles so far, %d errors", diff, battles, errors)
  end
  out:close()
  if teamsOut then teamsOut:close() end
  save.party, save.player.badges, save.player.kantoBadges = saved.party, saved.badges, saved.kanto
  Options.set(save, "difficulty", saved.difficulty)
  Options.set(save, "levelScaling", saved.levelScaling)
  EngineAi.choose = choose
  Ai.useItem = useItem
  L.say("battle.turn_started listener: %s", tostring(okOn))
  L.pass("ai audit: %d battles, %d errors", battles, errors)
end
