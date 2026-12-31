-- The Tutor Master: the house's seventh upgrade (docs/dev/tutor-master-plan.md).
--
-- A person in the basement (HouseServices.lua sells him, ¥7,500, and puts
-- him at House.SERVICE_PLACES.tutor).  His menu: TUTOR MOVE, EGG MOVE, QUIT.
-- Everything he teaches is free, as often as asked: the upgrade is the price.
--
--   * TUTOR MOVE: the party first, then the move reminder's screen
--     (ui/RelearnList.lua, as EggTutor's) with the tutor moves that Pokemon
--     can learn, that are open, and that it does not know.  Who can learn
--     what is the species' `tutorMoves` (the tail of TMHMMoves, the list
--     the engine's tutor screen reads), as Teachables.lua writes it: the
--     ROM's under MOVESETS POLISHED, the cart's under GLEAMING, and the
--     cart's new tutor moves in both.  The learning is the engine's
--     (Game2:learnMoveOn).
--   * A tutor move is open once one leader's badge is held
--     (TutorMaster.MOVES): the leader of the tutor's town, or of the town
--     the road there passes, or whose badge the road needs.  Nothing is
--     stored: a save's list is its badges.
--   * EGG MOVE: EggTutor's own service at ¥0, with his own greeting.
--
-- The world's tutors are untouched (FreeTutors.lua keeps them free), and so
-- are the move reminder and the Move Maniac.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TutorMaster"):gsub("TutorMaster$", "")

local TutorMaster = {}

-- The Hall of Fame, for the rows no leader opens.
TutorMaster.HOF = "HALL_OF_FAME"

-- The 31 tutor moves of Polished 3.2.3 (the MT_ machines), each with the
-- leader whose badge opens it (LeaderRematches.BADGES' keys) and where the
-- ROM's tutor stands.
TutorMaster.MOVES = {
  { move = "SLEEP_TALK", leader = "FALKNER" }, -- Route 31
  { move = "HEADBUTT", leader = "BUGSY" }, -- Ilex Forest
  { move = "PAY_DAY", leader = "WHITNEY" }, -- Goldenrod Game Corner
  { move = "HYPER_VOICE", leader = "WHITNEY" }, -- Goldenrod Harbor
  { move = "BATON_PASS", leader = "WHITNEY" }, -- Goldenrod Museum
  { move = "CHARM", leader = "WHITNEY" }, -- the National Park gate
  { move = "FIRE_PUNCH", leader = "WHITNEY" }, -- Goldenrod City (200 coins, after the League)
  { move = "ICE_PUNCH", leader = "WHITNEY" },
  { move = "THUNDERPUNCH", leader = "WHITNEY" },
  { move = "DEFENSE_CURL", leader = "MORTY" }, -- Mt. Mortar
  { move = "EARTH_POWER", leader = "MORTY" }, -- Cherrygrove Bay, across the water
  { move = "KNOCK_OFF", leader = "JASMINE" }, -- Route 40
  { move = "TRICK", leader = "JASMINE" }, -- the Battle Tower
  { move = "ICY_WIND", leader = "JASMINE" }, -- Snowtop Mountain
  { move = "SEED_BOMB", leader = "CHUCK" }, -- Yellow Forest
  { move = "AGILITY", leader = "PRYCE" }, -- Mahogany's shop
  { move = "SKILL_SWAP", leader = "CLAIR" }, -- Route 27
  -- Route 46's hiker stands in the part reached from Route 45 (south of
  -- Blackthorn) or through Dark Cave past a Rock Smash boulder, not in the
  -- part reached from Route 29: Clair.
  { move = "ROLLOUT", leader = "CLAIR" },
  { move = "SEISMIC_TOSS", leader = "BROCK" }, -- Pewter Museum
  { move = "IRON_HEAD", leader = "MISTY" }, -- Route 4
  { move = "AQUA_TAIL", leader = "MISTY" }, -- Route 4
  { move = "ZAP_CANNON", leader = "MISTY" }, -- the Power Plant
  { move = "SWAGGER", leader = "ERIKA" }, -- Celadon City
  { move = "COUNTER", leader = "ERIKA" }, -- Celadon Dept. Store
  { move = "TRICK_ROOM", leader = "ERIKA" }, -- Routes 16 and 17's gate
  { move = "ZEN_HEADBUTT", leader = "SABRINA" }, -- Mr. Psychic's house
  { move = "DOUBLE_EDGE", leader = "JANINE" }, -- Safari Zone
  { move = "SUCKER_PUNCH", leader = "JANINE" }, -- Scary Cave
  { move = "DREAM_EATER", leader = "BLUE" }, -- Viridian City
  { move = "BODY_SLAM", leader = TutorMaster.HOF }, -- Warm Beach
  { move = "ENDURE", leader = TutorMaster.HOF }, -- Warm Beach
}

-- The cart's new tutor moves (Teachables.lua, teachables/New.lua), after
-- the ROM's 31, each with its leader.
for _, t in ipairs(require(ROOT .. "Teachables").tutors()) do
  TutorMaster.MOVES[#TutorMaster.MOVES + 1] = { move = t.move, leader = t.leader, cart = true }
end

TutorMaster.MENU = { "TUTOR MOVE", "EGG MOVE", "QUIT" }

TutorMaster.TEXT = {
  hello = "I'm the Tutor\nMaster! Every move\vthe tutors know,\nI know too.\fAnd it's all\nfree! What'll\vit be?",
  more = "Anything else?",
  which = "Which Pokémon?",
  egg = "An Egg can't\nlearn anything\vyet!",
  none = "{STRBUF} can't\nlearn any tutor\vmove, sorry.",
  later = "{STRBUF} can\nlearn more once\vyou have more\nbadges!",
  knowsAll = "{STRBUF} already\nknows every move\vI can teach it!",
  done = "There! {STRBUF}\nlearned it.",
  eggHello = "An Egg move? Free,\nof course.\fStronger ones need\nmore Badges.\fShall I?",
  bye = "Go show them what\nyou've learned!",
}

-- ------------------------------------------------------------ the rows

-- Whether `leader`'s row is open for `save`.  `hof`: whether the Hall of
-- Fame has been entered (nil: asked of DailyObjects).
function TutorMaster.leaderOpen(save, leader, hof)
  if leader == TutorMaster.HOF then
    if hof == nil then hof = require(ROOT .. "DailyObjects").hofEntered(save) end
    return hof and true or false
  end
  return require(ROOT .. "LeaderRematches").beaten(save, leader)
end

-- The open moves: { [move] = true }.
function TutorMaster.open(save, hof)
  local out, asked = {}, {}
  for _, row in ipairs(TutorMaster.MOVES) do
    if asked[row.leader] == nil then asked[row.leader] = TutorMaster.leaderOpen(save, row.leader, hof) end
    if asked[row.leader] then out[row.move] = true end
  end
  return out
end

-- The tutor moves `mon` can learn (the form's record, else the species').
function TutorMaster.compatible(data, mon)
  if type(mon) ~= "table" then return {} end
  local defs = {}
  local okF, Forms = pcall(require, ROOT .. "Forms")
  if okF and Forms.defFor then defs[#defs + 1] = Forms.defFor(data, mon) end
  defs[#defs + 1] = data and data.pokemon and data.pokemon[mon.species]
  for _, def in ipairs(defs) do
    if type(def) == "table" and type(def.tutorMoves) == "table" then return def.tutorMoves end
  end
  return {}
end

-- What he offers `mon`: the open, compatible moves it does not know, in the
-- species' order.  Second value: "egg", "none" (nothing compatible),
-- "later" (compatible moves, none open and unknown, some still closed),
-- "all" (it knows every open one), or nil when the list has rows.
function TutorMaster.movesFor(data, save, mon, hof)
  if type(mon) ~= "table" then return {}, "none" end
  if mon.isEgg then return {}, "egg" end
  local okU, Util = pcall(require, ROOT .. "Util")
  if okU and Util.isEgg and Util.isEgg(mon) then return {}, "egg" end
  local all = TutorMaster.compatible(data, mon)
  if #all == 0 then return {}, "none" end
  local open = TutorMaster.open(save, hof)
  local known = {}
  for _, m in ipairs(mon.moves or {}) do
    local id = type(m) == "table" and m.id or m
    if id then known[id] = true end
  end
  local out, seen, closed = {}, {}, false
  for _, move in ipairs(all) do
    if not known[move] and not seen[move] then
      seen[move] = true
      if open[move] then out[#out + 1] = move else closed = true end
    end
  end
  if #out > 0 then return out, nil end
  return out, closed and "later" or "all"
end

-- ------------------------------------------------------------ the talk

local function S() return require("src.script.gen2.Specials").shared end

-- TUTOR MOVE.  `env`: data(), save(), name(mon), teach(mon, moves, done)
-- (EggTutor.env's), sfx(name); `select()` -> mon or nil (the party screen).
-- B on the move list, or a Pokemon he can't help, is back to the party (the
-- Move Maniac's way); B on the party ends it with the last thing that
-- happened ("cancel" when nothing did).
function TutorMaster.tutorMove(vm, env, select)
  local T = TutorMaster.TEXT
  local last = "cancel"
  while true do
    vm:showRaw(T.which)
    local mon = select()
    if not mon then return last end
    vm:setStringBuffer(env.name(mon))
    local moves, why = TutorMaster.movesFor(env.data(), env.save and env.save() or nil, mon)
    if why then
      vm:showRaw(T[why == "all" and "knowsAll" or why])
      last = why
    elseif S().block(vm, function(done) env.teach(mon, moves, done) end) then
      if env.sfx then env.sfx("Sfx_Transaction") end
      vm:showRaw(T.done)
      return "taught"
    else
      last = "declined"
    end
  end
end

-- The Master.  `menu(text, labels)` -> index (0 on B); `extra`: tutorMove()
-- and eggMove(), each answering what happened.
function TutorMaster.talk(vm, menu, extra)
  local T = TutorMaster.TEXT
  local prompt = T.hello
  local last = "quit"
  while true do
    local choice = menu(prompt, TutorMaster.MENU) or 0
    prompt = T.more
    if choice == 1 and extra and extra.tutorMove then
      last = "tutor:" .. tostring(extra.tutorMove())
    elseif choice == 2 and extra and extra.eggMove then
      last = "eggmove:" .. tostring(extra.eggMove())
    else
      vm:showRaw(T.bye)
      return last
    end
  end
end

return TutorMaster
