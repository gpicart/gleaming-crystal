-- The weekly cup (docs/dev/phase28-plan.md).
--
-- Not Polished's: the cart's.  From the Hall of Fame on, a steward in the
-- Indigo Plateau's Pokemon Center runs one cup a week (the day counter in
-- sevens), one entry a week, won or lost:
--
--   * five rules, one a week in turn: LITTLE (species that can still
--     evolve and have not evolved from anything), MONOTYPE (the three share
--     a type), INVERSE (any Pokemon; the inverse chart, as Inver's house),
--     and phase 29's NO ITEMS (nobody holds anything: the copies entered
--     and the foes are stripped) and RENTAL (six generated Pokemon offered
--     on the Tower's screen, three picked; the party is not used).  A save
--     from before phase 29 keeps the week it was in under the three-rule
--     turn (`keep`); the five-rule turn starts the week after;
--   * the entry: three Pokemon picked from the party with the Battle
--     Tower's own screen (its Species and Item Clauses, its bans: no eggs,
--     none of the Tower's banned species); the steward refuses three that
--     break the week's rule, says why, and the week's entry is not spent;
--   * three trainers in a row (the wanderer's classes and names), healed
--     between fights, each with three Pokemon of Generated's pool under the
--     rule (LITTLE: unevolved species; MONOTYPE: one type per foe, never
--     the player's; INVERSE: any) dressed with phase 18's sets.  Both sides
--     at level 50 by the Tower's means (TowerChallenge.entrant: copies of
--     the party, the party itself untouched, so a loss costs nothing and
--     the Nuzlocke never sees a faint);
--   * the prize: 8 BP for the cup, 2 for each fight won short of it; every
--     cup won a Gold Bottle Cap (GoldCap.lua; until then the
--     first cup won under each rule gave a Bottle Cap);
--   * phase 29: from the day both of Cap's and Laser's last story battles
--     are won, in every other week's cup the third trainer is one of them,
--     in turn, with a team built under the week's rule from his own species
--     where it allows them; not announced, and the ordinary prize;
--   * RESULTS at the steward: the cups won under each rule (those won
--     before phase 29 under the rule the save can tell, else "earlier") and
--     the finals won against each rival;
--   * it follows EXTRAS, as the rest of the phase;
--   * the AGENDA's week part: "Cup: Monotype" until entered; RECORDS 2's
--     CUPS: cups won.
--
-- save.gleamingCup = { day (the week's entry), wins, first = { RULE = true },
--   byRule = { RULE = n }, earlier = n, rivalWins = { cap = n, laser = n },
--   rivalNext = "cap"/"laser", turn = 5, keep = { day, rule } }.
--
-- Mechanisms: DailyObjects (the steward), a one-command script, the
-- Tower's party screen (TowerChallenge.selectParticipants) and battle
-- (world:startBattle with battleTower), Inver.always for the chart.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Cup"):gsub("Cup$", "")

local Generated = require(ROOT .. "challenge.Generated")

local Cup = {}

Cup.KEY = "gleamingCup"
Cup.OP = "cart_cup"
Cup.SCRIPT = "cart:cup"
Cup.TAG = "cup"
Cup.MAP = "INDIGO_PLATEAU_POKECENTER_1F"
Cup.X, Cup.Y = 13, 8
Cup.SPRITE = "SPRITE_GENTLEMAN"
Cup.RULES = { "LITTLE", "MONOTYPE", "INVERSE", "NO_ITEMS", "RENTAL" }
-- Phase 28's turn, for the week a save was in when phase 29 came.
Cup.OLD_RULES = { "LITTLE", "MONOTYPE", "INVERSE" }
Cup.RENTALS = 6
Cup.RIVALS = { "cap", "laser" }
Cup.LEVEL = 50
Cup.SIZE = 3
Cup.FIGHTS = 3
Cup.WEEK = 7
Cup.WRAP = 140
Cup.BP_CUP, Cup.BP_FIGHT = 8, 2
Cup.PRIZE = "GOLD_BOTTLE_CAP"
Cup.SALT = 2804

Cup.NAMES = { LITTLE = "Little", MONOTYPE = "Monotype", INVERSE = "Inverse", NO_ITEMS = "No Items",
  RENTAL = "Rental" }
Cup.MENU = { "ENTER", "RESULTS", "CANCEL" }
Cup.MENU_DONE = { "RESULTS", "CANCEL" }

Cup.TEXT = {
  greeting = "Welcome to the\nweekly CUP!\fThis week's rule\nis %s.",
  LITTLE = "Only Pokémon that\ncan evolve and\vhave not evolved.",
  MONOTYPE = "Your three must\nshare a type.",
  INVERSE = "Any Pokémon, but\ntype matchups are\vturned around!",
  NO_ITEMS = "Any Pokémon, but\nnobody holds an\vitem.",
  RENTAL = "You'll battle with\nPokémon I lend\vyou. Pick three!",
  stripped = "Your Pokémon will\nbattle without\vtheir items.",
  rentalPrompt = "Pick three.",
  results = "Cups won:",
  resultRow = "%s %d",
  rivalRow = "VS %s: %d",
  earlierRow = "Earlier %d",
  noResults = "No cups won yet.",
  enter = "Three Pokémon at\nlevel 50. Enter?",
  menu = "What would you\nlike to do?",
  later = "Come back any\ntime this week!",
  done = "You've had this\nweek's cup.\fCome back next\nweek!",
  refuseLittle = "That one can't\nenter: it evolved\vor can't evolve.",
  refuseMono = "Those three don't\nshare a type.",
  refuseEgg = "An Egg can't\nenter.",
  ready = "Good luck!",
  next = "Fight %d of 3!",
  lost = "That's the cup\nover for you.",
  bp = "{PLAYER} got\n%d BP!",
  won = "You won the\n%s CUP!",
  win = "You're too good!",
  loss = "The cup is mine!",
  agenda = "%s rules",
  item = "{PLAYER} received\n%s!",
}

-- ------------------------------------------------------------ the week

function Cup.record(save)
  if type(save) ~= "table" then return {} end
  if type(save[Cup.KEY]) ~= "table" then save[Cup.KEY] = {} end
  local r = save[Cup.KEY]
  r.wins = tonumber(r.wins) or 0
  if type(r.first) ~= "table" then r.first = {} end
  -- Phase 29's counts.  A record from before them: a cup per rule the save
  -- says was won (its first), the rest under "earlier".
  if type(r.byRule) ~= "table" then
    r.byRule = {}
    local known = 0
    for _, rule in ipairs(Cup.OLD_RULES) do
      if r.first[rule] then r.byRule[rule] = 1; known = known + 1 end
    end
    r.earlier = math.max(0, r.wins - known)
  end
  r.earlier = tonumber(r.earlier) or 0
  if type(r.rivalWins) ~= "table" then r.rivalWins = {} end
  return r
end

function Cup.weekOf(day) return math.floor((tonumber(day) or 0) / Cup.WEEK) end

function Cup.rule(day) return Cup.RULES[Cup.weekOf(day) % #Cup.RULES + 1] end

function Cup.oldRule(day) return Cup.OLD_RULES[Cup.weekOf(day) % #Cup.OLD_RULES + 1] end

-- The week's rule for this save.  The first time a save that has played
-- phase 28's cup (an entry, a cup won) is seen after phase 29, its week
-- keeps phase 28's rule, so an entry planned for it is not lost; every
-- later week is the five-rule turn.  Any other save starts on it.
function Cup.ruleFor(save, day)
  if type(save) ~= "table" then return Cup.rule(day) end
  local rec = Cup.record(save)
  if rec.turn ~= #Cup.RULES then
    rec.turn = #Cup.RULES
    if rec.day ~= nil or rec.wins > 0 or next(rec.first) ~= nil then
      rec.keep = { day = day, rule = Cup.oldRule(day) }
    end
  end
  local keep = rec.keep
  if type(keep) == "table" and Cup.entered({ day = keep.day }, day) then return keep.rule end
  return Cup.rule(day)
end

-- Entered this week: the entry's day is in the same seven, less than a
-- week ago on the folded counter.
function Cup.entered(rec, day)
  if rec.day == nil then return false end
  return Cup.weekOf(rec.day) == Cup.weekOf(day) and (day - rec.day) % Cup.WRAP < Cup.WEEK
end

-- Open: from the Hall of Fame, with EXTRAS on (the plan: the cup follows
-- EXTRAS; with it Off the steward is not there and the save keeps its cups).
function Cup.open(save)
  return require(ROOT .. "DailyObjects").hofEntered(save) and require(ROOT .. "Options").extrasOn(save) and true
    or false
end

-- The BP for `wins` fights won.
function Cup.points(wins)
  if wins >= Cup.FIGHTS then return Cup.BP_CUP end
  return Cup.BP_FIGHT * (wins or 0)
end

-- ------------------------------------------------------------ the rules

local function typesOf(pokemon, id)
  local row = pokemon and pokemon[id]
  local t = row and row.types or {}
  local out = {}
  if t[1] then out[1] = t[1] end
  if t[2] and t[2] ~= t[1] then out[#out + 1] = t[2] end
  return out
end
Cup.typesOf = typesOf

-- What each species evolves from (every evolution, babies' too: unlike
-- Generated.base, Pikachu has evolved, from Pichu).  Kept per table.
local preOf = setmetatable({}, { __mode = "k" })
local function evolvedFrom(pokemon, id)
  local pre = preOf[pokemon]
  if not pre then
    pre = {}
    for from, def in pairs(pokemon or {}) do
      for _, e in ipairs(type(def) == "table" and def.evolutions or {}) do
        if type(e) == "table" and type(e.into) == "string" and (e.form == nil or e.form <= 1) then
          pre[e.into] = from
        end
      end
    end
    preOf[pokemon] = pre
  end
  return pre[id]
end

-- LITTLE's species: can still evolve, did not evolve from anything.
function Cup.little(pokemon, id)
  return Generated.evolves(pokemon, id) and evolvedFrom(pokemon, id) == nil
end

-- The types all of `ids` share, sorted.
function Cup.shared(pokemon, ids)
  local count = {}
  for _, id in ipairs(ids) do
    for _, t in ipairs(typesOf(pokemon, id)) do count[t] = (count[t] or 0) + 1 end
  end
  local out = {}
  for t, n in pairs(count) do if n == #ids then out[#out + 1] = t end end
  table.sort(out)
  return out
end

-- The entry checked: ok, or false and the steward's line.  `mons`: the
-- three party mons.  Answers ok, reason, the shared types (MONOTYPE).
function Cup.check(rule, mons, pokemon)
  local ids = {}
  for i, mon in ipairs(mons) do
    if type(mon) ~= "table" or mon.isEgg or mon.species == "EGG" then return false, Cup.TEXT.refuseEgg end
    ids[i] = mon.species
  end
  if rule == "LITTLE" then
    for _, id in ipairs(ids) do
      if not Cup.little(pokemon, id) then return false, Cup.TEXT.refuseLittle end
    end
  elseif rule == "MONOTYPE" then
    local shared = Cup.shared(pokemon, ids)
    if #shared == 0 then return false, Cup.TEXT.refuseMono end
    return true, nil, shared
  end
  return true
end

local function hash(...) return Generated.hash(...) end

-- A foe's three: { { species, level } }.  `env`: pokemon, pool (base ids),
-- seed, avoid (types the player shares, MONOTYPE).
function Cup.foeTeam(rule, env)
  local pokemon, seed = env.pokemon or {}, env.seed or 0
  local candidates, seen = {}, {}
  for i, base in ipairs(env.pool or {}) do
    local first = Generated.base(pokemon, base)
    local id
    if rule == "LITTLE" then
      id = Cup.little(pokemon, first) and first or nil
    else
      id = Generated.stageAt(pokemon, first, Cup.LEVEL, hash(i, seed))
    end
    if id and not seen[id] then
      seen[id] = true
      candidates[#candidates + 1] = id
    end
  end
  if rule == "MONOTYPE" then
    local avoid = {}
    for _, t in ipairs(env.avoid or {}) do avoid[t] = true end
    local byType, types = {}, {}
    for _, id in ipairs(candidates) do
      for _, t in ipairs(typesOf(pokemon, id)) do
        if not avoid[t] then
          if not byType[t] then byType[t] = {}; types[#types + 1] = t end
          table.insert(byType[t], id)
        end
      end
    end
    table.sort(types)
    local usable = {}
    for _, t in ipairs(types) do if #byType[t] >= Cup.SIZE then usable[#usable + 1] = t end end
    if #usable > 0 then
      local t = usable[hash(seed, 3) % #usable + 1]
      candidates = byType[t]
      env.type = t
    end
  end
  local keyed = {}
  for i, id in ipairs(candidates) do keyed[i] = { id = id, k = hash(i, seed, 7) } end
  table.sort(keyed, function(a, b) if a.k ~= b.k then return a.k < b.k end return a.id < b.id end)
  local out = {}
  for _, e in ipairs(keyed) do
    if #out >= Cup.SIZE then break end
    out[#out + 1] = { species = e.id, level = Cup.LEVEL }
  end
  return out
end

-- RENTAL's six: { { species, level } }, any species at level 50, no two
-- the same.  `env`: pokemon, pool, seed.
function Cup.rentalTeam(env)
  local saved = Cup.SIZE
  Cup.SIZE = Cup.RENTALS
  local ok, team = pcall(Cup.foeTeam, "RENTAL", env)
  Cup.SIZE = saved
  if not ok then error(team) end
  return team
end

-- Whether a rival can wait in this week's final: both of Cap's and Laser's
-- last story battles won, and a rival week (every other one).
function Cup.rivalWeek(day) return Cup.weekOf(day) % 2 == 1 end

function Cup.rivalReady(save)
  local ok, Rivals = pcall(require, ROOT .. "Rivals")
  if not ok then return false end
  for _, key in ipairs(Cup.RIVALS) do
    local r = Rivals.byKey(key)
    if not (r and Rivals.won(save, r, #r.battles)) then return false end
  end
  return true
end

-- Who waits in a rival week's final: Cap first, then in turn (the turn
-- moves on once he has been fought).
function Cup.rivalOf(rec) return rec.rivalNext == "laser" and "laser" or "cap" end

-- A rival's three under the week's rule: his own species where the rule
-- allows them (LITTLE: each one's first stage; MONOTYPE: those of the type
-- most of his share, never the player's), then filled from the pool as
-- any foe's.  `env`: pokemon, pool, seed, own (his species), avoid.
function Cup.rivalTeam(rule, env)
  local pokemon, own = env.pokemon or {}, env.own or {}
  local picks, seen = {}, {}
  local function add(id)
    if id and not seen[id] and #picks < Cup.SIZE then
      seen[id] = true
      picks[#picks + 1] = { species = id, level = Cup.LEVEL }
    end
  end
  local fill = { pokemon = pokemon, pool = env.pool, seed = env.seed, avoid = env.avoid }
  if rule == "LITTLE" then
    for _, id in ipairs(own) do
      local first = Generated.base(pokemon, id)
      if Cup.little(pokemon, first) then add(first) end
    end
  elseif rule == "MONOTYPE" then
    local avoid, count = {}, {}
    for _, t in ipairs(env.avoid or {}) do avoid[t] = true end
    for _, id in ipairs(own) do
      for _, t in ipairs(typesOf(pokemon, id)) do
        if not avoid[t] then count[t] = (count[t] or 0) + 1 end
      end
    end
    local types = {}
    for t in pairs(count) do types[#types + 1] = t end
    table.sort(types, function(a, b) if count[a] ~= count[b] then return count[a] > count[b] end return a < b end)
    -- The type most of his share first; one the pool cannot fill to three
    -- gives way to the next.
    for _, t in ipairs(types) do
      picks, seen = {}, {}
      for _, id in ipairs(own) do
        for _, ty in ipairs(typesOf(pokemon, id)) do if ty == t then add(id) end end
      end
      for i, base in ipairs(env.pool or {}) do
        local id = Generated.stageAt(pokemon, Generated.base(pokemon, base), Cup.LEVEL, hash(i, env.seed or 0))
        for _, ty in ipairs(typesOf(pokemon, id)) do if ty == t then add(id) end end
      end
      if #picks >= Cup.SIZE then
        env.type = t
        return picks
      end
    end
    -- None of his types is free: a team of the pool's, as any foe's.
    local team = Cup.foeTeam("MONOTYPE", fill)
    env.type = fill.type
    return team
  else
    for _, id in ipairs(own) do add(id) end
  end
  for _, m in ipairs(Cup.foeTeam(rule, fill)) do add(m.species) end
  -- A pool too small for three: the rest of his own, whatever the rule.
  if #picks < Cup.SIZE and rule ~= "LITTLE" then for _, id in ipairs(own) do add(id) end end
  return picks
end

-- The RESULTS lines: one per rule, the earlier cups, a final per rival.
function Cup.resultLines(rec, rivalNames)
  local lines = {}
  local any = (rec.wins or 0) > 0
  for _, rule in ipairs(Cup.RULES) do
    lines[#lines + 1] = Cup.TEXT.resultRow:format(Cup.NAMES[rule]:upper(), rec.byRule[rule] or 0)
  end
  if (rec.earlier or 0) > 0 then lines[#lines + 1] = Cup.TEXT.earlierRow:format(rec.earlier) end
  for _, key in ipairs(Cup.RIVALS) do
    local n = rec.rivalWins[key] or 0
    if n > 0 then lines[#lines + 1] = Cup.TEXT.rivalRow:format((rivalNames or {})[key] or key, n) end
  end
  if not any then return { Cup.TEXT.noResults } end
  return lines
end

-- The lines as text boxes of two.
function Cup.resultText(lines)
  local out = Cup.TEXT.results
  for i, line in ipairs(lines) do
    out = out .. (i % 2 == 1 and "\f" or "\n") .. line
  end
  return out
end

-- ------------------------------------------------------------ the scene

Cup.state = {}

-- `env`: save, data, day, game, vm, run, yesNo(text), menu(text, labels)
-- -> index (optional: without it a yes/no), pick() -> slots or nil,
-- pickFrom(list) -> slots or nil (RENTAL), entrant(mon), dress(team, seed),
-- fight(mine, foes, trainer) -> "win"/"lose", giveItem(item, count), pool,
-- pokemon, trainer(i, seed), rival(key) -> { own, trainer, names } or nil.
function Cup.scene(env)
  local save, vm, run = env.save, env.vm, env.run
  local rec = Cup.record(save)
  local Visitors = require(ROOT .. "HouseVisitors")
  local function say(text) vm:showRaw((text:gsub("{PLAYER}", Visitors.playerName(save)))) end
  local function names()
    local out = {}
    for _, key in ipairs(Cup.RIVALS) do
      local r = env.rival and env.rival(key)
      out[key] = r and r.name or key
    end
    return out
  end
  local function results()
    say(Cup.resultText(Cup.resultLines(rec, names())))
  end
  run("faceplayer", {})
  if Cup.entered(rec, env.day) then
    say(Cup.TEXT.done)
    if env.menu and env.menu(Cup.TEXT.menu, Cup.MENU_DONE) == 1 then
      results()
      return "results"
    end
    return "done"
  end
  local rule = Cup.ruleFor(save, env.day)
  say(Cup.TEXT.greeting:format(Cup.NAMES[rule]:upper()))
  say(Cup.TEXT[rule])
  local choice
  if env.menu then
    choice = env.menu(Cup.TEXT.menu, Cup.MENU)
  else
    choice = env.yesNo(Cup.TEXT.enter) and 1 or 3
  end
  if choice == 2 then
    results()
    return "results"
  end
  if choice ~= 1 then
    say(Cup.TEXT.later)
    return "later"
  end
  local entrySeed = hash(env.day, require(ROOT .. "DailyObjects").trainerId(save), Cup.SALT, 0)
  local mons, shared
  if rule == "RENTAL" then
    local six = env.dress(Cup.rentalTeam({ pokemon = env.pokemon, pool = env.pool, seed = entrySeed }), entrySeed)
    run("closetext", {})
    local slots = env.pickFrom(six)
    run("opentext", {})
    if not slots then
      say(Cup.TEXT.later)
      return "later"
    end
    mons = {}
    for i, s in ipairs(slots) do mons[i] = six[s] end
  else
    run("closetext", {})
    local slots = env.pick()
    run("opentext", {})
    if not slots then
      say(Cup.TEXT.later)
      return "later"
    end
    mons = {}
    for i, s in ipairs(slots) do mons[i] = save.party[s] end
    local ok, reason
    ok, reason, shared = Cup.check(rule, mons, env.pokemon)
    if not ok then
      say(reason)
      return "refused"
    end
  end
  rec.day = env.day
  local stripped = false
  if rule == "NO_ITEMS" then
    for _, mon in ipairs(mons) do if mon.item and mon.item ~= 0 then stripped = true end end
  end
  if stripped then say(Cup.TEXT.stripped) end
  say(Cup.TEXT.ready)
  local rivalKey = Cup.rivalWeek(env.day) and Cup.rivalReady(save) and env.rival and Cup.rivalOf(rec) or nil
  local rivalIn = rivalKey and env.rival(rivalKey) or nil
  local wins, rivalFought = 0, false
  for n = 1, Cup.FIGHTS do
    local seed = hash(env.day, require(ROOT .. "DailyObjects").trainerId(save), Cup.SALT, n)
    local trainer, team
    local final = n == Cup.FIGHTS and rivalIn
    local tenv = { pokemon = env.pokemon, pool = env.pool, seed = seed, avoid = shared }
    if final then
      tenv.own = rivalIn.own
      team = Cup.rivalTeam(rule, tenv)
      trainer = rivalIn.trainer
    else
      team = Cup.foeTeam(rule, tenv)
      trainer = env.trainer(n, seed)
    end
    local foes = env.dress(team, seed)
    local mine = {}
    for i, mon in ipairs(mons) do mine[i] = env.entrant(mon) end
    if rule == "NO_ITEMS" then
      for _, m in ipairs(mine) do m.item = nil end
      for _, m in ipairs(foes) do m.item = nil end
    end
    say(Cup.TEXT.next:format(n))
    if final and rivalIn.before then say(rivalIn.before) end
    run("closetext", {})
    Cup.state.inverse = rule == "INVERSE"
    local outcome = env.fight(mine, foes, trainer)
    Cup.state.inverse = false
    if vm.aborted then return "aborted" end
    run("opentext", {})
    if final then
      rivalFought = true
      rec.rivalNext = rivalKey == "cap" and "laser" or "cap"
    end
    if outcome ~= "win" then break end
    wins = wins + 1
  end
  local bp = Cup.points(wins)
  if wins >= Cup.FIGHTS then
    rec.wins = rec.wins + 1
    rec.byRule[rule] = (rec.byRule[rule] or 0) + 1
    if rivalFought then rec.rivalWins[rivalKey] = (rec.rivalWins[rivalKey] or 0) + 1 end
    say(Cup.TEXT.won:format(Cup.NAMES[rule]:upper()))
  else
    say(Cup.TEXT.lost)
  end
  if bp > 0 then
    save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + bp)
    say(Cup.TEXT.bp:format(bp))
  end
  -- Phase 30 (gpicart's): every cup won gives a Gold Bottle Cap; the
  -- ordinary one the first win under a rule gave is gone (the gold one
  -- covers it).  `first` is still kept.
  if wins >= Cup.FIGHTS then
    rec.first[rule] = true
    local name = env.giveItem(Cup.PRIZE, 1)
    say(Cup.TEXT.item:format(name))
  end
  Cup.state.rival = rivalFought and rivalKey or nil
  return wins >= Cup.FIGHTS and "won" or "lost", wins
end

-- ------------------------------------------------------------ the wiring

-- A rival in the final: his last story party's species, his trainer and
-- his three lines (Cup.RIVAL_LINES).
Cup.RIVAL_LINES = {
  cap = {
    before = "Ha! Didn't see me\ncoming, huh?\fSame rule for me.\nNo excuses!",
    win = "Aw, man!\nDon't tell Laser!",
    loss = "Ha! The cup's\nmine this week!",
  },
  laser = {
    before = "You again.\fThe steward let me\nin. Same rule as\vyou. Let's go.",
    win = "Tch. Fine. Keep\nyour little cup.",
    loss = "Told you. Smell\nya later!",
  },
}

function Cup.rivalEntry(_game, key, classes)
  local ok, Rivals = pcall(require, ROOT .. "Rivals")
  local r = ok and Rivals.byKey(key)
  if not r then return nil end
  local own = {}
  for _, m in ipairs((r.battles[#r.battles] or {}).party or {}) do own[#own + 1] = m.species end
  local lines = Cup.RIVAL_LINES[key] or {}
  local class = (classes or {})[r.class] or {}
  return {
    own = own, name = r.trainerName, before = lines.before,
    trainer = { class = r.index, classId = r.class, memberId = "GLEAMING_CUP",
      name = (class.name or r.className) .. " " .. r.trainerName, trainerName = r.trainerName,
      className = class.name or r.className,
      baseMoney = 0, attributes = class.attributes, items = {},
      winText = lines.win, lossText = lines.loss, cupRival = key },
  }
end

function Cup.agendaRows(save, day)
  if not Cup.open(save) then return {} end
  if Cup.entered(Cup.record(save), day) then return {} end
  return { { icon = "cup", title = "Weekly Cup", detail = Cup.TEXT.agenda:format(Cup.NAMES[Cup.ruleFor(save, day)]),
    map = Cup.MAP } }
end

-- RECORDS 2's CUPS.
function Cup.recordsValue(save)
  local r = type(save) == "table" and type(save[Cup.KEY]) == "table" and save[Cup.KEY] or {}
  return tostring(math.floor(tonumber(r.wins) or 0))
end

function Cup.object(world, mapId)
  if mapId ~= Cup.MAP then return nil end
  local game = world and world.game
  if not (game and Cup.open(game.save)) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  return DailyObjects.object({ x = Cup.X, y = Cup.Y, sprite = Cup.SPRITE, movement = "STANDING_DOWN",
    scriptKey = Cup.SCRIPT, tag = Cup.TAG }, sprites)
end

function Cup.apply(mod, link, Log)
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register(Cup.TAG, Cup.object)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    d.gen2Scripts[Cup.SCRIPT] = { { op = "opentext" }, { op = Cup.OP }, { op = "closetext" }, { op = "end" } }
  end
  local Inver = require(ROOT .. "Inver")
  local always = Inver.always
  Inver.always = function()
    if Cup.state.inverse then return true end
    return always ~= nil and always() or false
  end
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save)
    return { today = Cup.agendaRows(save, DailyObjects.today()) }
  end
  local Items = require(ROOT .. "Items")
  local Identity = require(ROOT .. "battle.Identity")
  local Wanderer = require(ROOT .. "Wanderer")
  local Options = require(ROOT .. "Options")
  local T = require(ROOT .. "TowerChallenge")
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  if link and link.OWN then
    link.OWN[Cup.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local S = require("src.script.gen2.Specials")
      local Mon = require("src.battle.gen2.Mon")
      local classes = g.data and g.data.trainers and g.data.trainers.classes or {}
      Cup.state.last, Cup.state.wins = Cup.scene({
        save = g.save, data = g.data, day = DailyObjects.today(), vm = vm, run = run,
        pokemon = Wanderer.state.pokemon, pool = Wanderer.pool(true),
        yesNo = function(text)
          S.shared.showRawHeld(vm, text)
          return coroutine.yield({ kind = "yesorno" }) and true or false
        end,
        menu = function(text, labels)
          return S.block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
        end,
        pick = function()
          local picked = S.block(vm, function(done) T.selectParticipants(g, done) end)
          return type(picked) == "table" and #picked == Cup.SIZE and picked or nil
        end,
        pickFrom = function(list)
          local picked = S.block(vm, function(done)
            T.selectParticipants(g, done, list, Cup.SIZE, Cup.TEXT.rentalPrompt)
          end)
          return type(picked) == "table" and #picked == Cup.SIZE and picked or nil
        end,
        rival = function(key) return Cup.rivalEntry(g, key, classes) end,
        entrant = function(mon) return T.entrant(g.data, mon, Cup.LEVEL, T.env) end,
        dress = function(team, seed)
          return Generated.dress(team, {
            data = g.data, badges = 16, seed = seed,
            difficulty = Options.get(g.save, "difficulty"),
            itemId = function(id) return Items.engineId and Items.engineId(id) or id end,
            newMon = function(species, level) return Mon.new(g.data, species, level, {}) end,
            restat = function(mon) Identity.restat(mon, g.data) end,
          })
        end,
        trainer = function(_n, seed)
          local row = Wanderer.CLASSES[Generated.hash(seed, 1) % #Wanderer.CLASSES + 1]
          local names = Wanderer.NAMES[row[3]]
          local class = classes[row[1]] or {}
          local name = names[Generated.hash(seed, 2) % #names + 1]
          return { class = class.index, classId = row[1], memberId = "GLEAMING_CUP",
            name = (class.name or row[1]) .. " " .. name, trainerName = name, className = class.name,
            baseMoney = 0, attributes = class.attributes, items = {},
            winText = Cup.TEXT.win, lossText = Cup.TEXT.loss }
        end,
        fight = function(mine, foes, trainer)
          trainer.party = foes
          return S.block(vm, function(done)
            world:startBattle({ battleTower = true, party = mine, trainer = trainer },
              function(result) done(result or "lose") end)
          end)
        end,
        giveItem = function(item, count)
          local Bag = require("src.inventory.Bag")
          local id = Items.engineId(item)
          local def = g.data and g.data.items and g.data.items[id]
          local name = (def and def.name) or item
          if not Bag.add(g.save, id, count, g.data) then Bag.pcAdd(g.save, id, count, g.data) end
          if penv.sfx then penv.sfx("Sfx_Item") end
          return name
        end,
      })
      return nil
    end
  end
  if Log then
    Log.say("weekly cup: a steward at the Indigo Plateau, %s in turn, Cap or Laser in every other final",
      table.concat(Cup.RULES, ", "))
  end
  return true
end

return Cup
