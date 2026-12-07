-- The sixteen leaders' gym rematches.
--
-- Once Red has been beaten (save.gleamingRedBeaten, the mark the Orange
-- leaders' rematches use, OrangeGyms.noteRed), each Johto and Kanto leader
-- fights again in their own gym, once a day, with their second roster: the
-- one Polished's Fighting Dojo uses (`FALKNER 2`..., the cache's trainer
-- rows; no new team).  The Dojo keeps its weekday rematches and its own
-- flags, so a leader fought in the gym can still be fought at the Dojo the
-- same day.
--
-- The leader's object keeps its place; its script gets one command of the
-- cart's in front (ScriptLink's OWN table).  Before Red, or with the day's
-- rematch done and said, the command hands the script on to Polished's rows
-- untouched; otherwise it runs the rematch and ends the script: a short line
-- of the cart's, the battle (the money is paid, as for any trainer), and
-- "tomorrow".  No badge, no TM, the gym's trainers do not come back.  On
-- Hard the phase 18 rules apply as to any boss (the class decides).
--
-- The day's mark sits in save.gleamingDaily ("leader:<CLASS>"), which
-- Daily.lua's reset clears.  save.gleamingGymRematches keeps every leader
-- beaten at least once in their gym (the RECORDS page's "Gym rematches
-- swept", PR 7).
--
-- REMATCH (the option, docs/dev/rematch-plan.md, PR 2) adds two things:
-- before Red, a leader whose badge the player has asks "Battle again?" and
-- fights with their first roster raised to the party; after Red the daily
-- limit is lifted and the leader asks every time.
local MODULE = ...
local ROOT = (MODULE or ""):gsub("LeaderRematches$", "")
-- The text box's name tab (ui/SpeakerTab.lua).
local function tab() return require(ROOT .. "ui.SpeakerTab") end

local Rematches = {}

Rematches.OP = "cart_leader_rematch"
Rematches.SCRIPT_PREFIX = "cart:leader:"
Rematches.TEXT_PREFIX = "cart:leader:"

-- { class, gym map, the leader's sprite }.
Rematches.LEADERS = {
  { "FALKNER", "VIOLET_GYM", "SPRITE_FALKNER" },
  { "BUGSY", "AZALEA_GYM", "SPRITE_BUGSY" },
  { "WHITNEY", "GOLDENROD_GYM", "SPRITE_WHITNEY" },
  { "MORTY", "ECRUTEAK_GYM", "SPRITE_MORTY" },
  { "CHUCK", "CIANWOOD_GYM", "SPRITE_CHUCK" },
  { "JASMINE", "OLIVINE_GYM", "SPRITE_JASMINE" },
  { "PRYCE", "MAHOGANY_GYM", "SPRITE_PRYCE" },
  { "CLAIR", "BLACKTHORN_GYM_1F", "SPRITE_CLAIR" },
  { "BROCK", "PEWTER_GYM", "SPRITE_BROCK" },
  { "MISTY", "CERULEAN_GYM", "SPRITE_MISTY" },
  { "LT_SURGE", "VERMILION_GYM", "SPRITE_SURGE" },
  { "ERIKA", "CELADON_GYM", "SPRITE_ERIKA" },
  { "JANINE", "FUCHSIA_GYM", "SPRITE_JANINE" },
  { "SABRINA", "SAFFRON_GYM", "SPRITE_SABRINA" },
  { "BLAINE", "SEAFOAM_GYM", "SPRITE_BLAINE" },
  { "BLUE", "VIRIDIAN_GYM", "SPRITE_BLUE" },
}

-- The second roster, as the Dojo loads it.
Rematches.MEMBER = 2

-- The cart's lines, 18 glyphs a line (\n a new line, \v a scroll).
Rematches.LINES = {
  FALKNER = { "My birds flew far\nsince then.\vLet's battle!", "Grounded again…\nYou soar high." },
  BUGSY = { "I've studied a lot\nmore bugs since!\vLet's go!", "Fascinating! You\nare still ahead." },
  WHITNEY = { "You're back! This\ntime I won't cry!", "Waaah! …Kidding!\nThat was fun!" },
  MORTY = { "I saw you coming\nback. I'm ready.", "Your future is\nbright indeed." },
  CHUCK = { "Wahahah! My fists\nhave been waiting!", "Wahah! What a\nworkout!" },
  JASMINE = { "Oh… Hello again.\nShall we battle?", "You are strong…\nas steel." },
  PRYCE = { "Hm. Old ice still\nbites. Come!", "The ice thawed\nagain. Well done." },
  CLAIR = { "You again? This\ntime I'm serious!", "…Hmph. You're\nworthy. Again." },
  BROCK = { "My rock-hard will\nstands. Battle!", "Solid as ever.\nGreat battle!" },
  MISTY = { "Back for more? My\nwater's ready!", "Ugh! You splashed\nme again!" },
  LT_SURGE = { "Hey, kid! Ready\nfor a shock?", "Whoa! You're\nelectrifying!" },
  ERIKA = { "Oh, welcome back.\nShall we battle?", "Lovely… You\nbloom so well." },
  JANINE = { "You found me! Now\nface my poison!", "Ugh… Father would\nbe impressed." },
  SABRINA = { "I knew you would\ncome today.", "I foresaw this…\nbut still." },
  BLAINE = { "Hah! Back to get\nburned again?", "Hah! You've still\ngot the fire!" },
  BLUE = { "Back to lose to\nme? Bring it!", "Tch… You're still\nthe best, huh?" },
}
Rematches.TOMORROW = "Let's battle again\ntomorrow!"

function Rematches.textKey(class, what)
  return Rematches.TEXT_PREFIX .. class .. ":" .. what
end

-- ------------------------------------------------------------ the rules

function Rematches.open(save)
  return type(save) == "table" and save.gleamingRedBeaten and true or false
end

function Rematches.dailyKey(class) return "leader:" .. class end

function Rematches.foughtToday(save, class)
  local d = type(save) == "table" and save.gleamingDaily
  return d and d[Rematches.dailyKey(class)] and true or false
end

function Rematches.noteWin(save, class)
  save.gleamingDaily = save.gleamingDaily or {}
  save.gleamingDaily[Rematches.dailyKey(class)] = true
  save.gleamingGymRematches = save.gleamingGymRematches or {}
  save.gleamingGymRematches[class] = true
end

-- How many of the sixteen have been beaten in their gym, and whether all.
function Rematches.swept(save)
  local beaten = type(save) == "table" and save.gleamingGymRematches or {}
  local n = 0
  for _, row in ipairs(Rematches.LEADERS) do
    if beaten[row[1]] then n = n + 1 end
  end
  return n, n == #Rematches.LEADERS
end

-- ------------------------------------------------------------ the install

-- The leader's object in their gym, by sprite.
function Rematches.leaderObject(def, sprite)
  for _, obj in ipairs(type(def) == "table" and def.objects or {}) do
    if obj.sprite == sprite then return obj end
  end
end

-- Each leader's script with the cart's command in front, under a key of the
-- cart's; their lines into the text table.  Returns how many were wired.
function Rematches.install(maps, scripts, text)
  local wired = 0
  for _, row in ipairs(Rematches.LEADERS) do
    local class, mapId, sprite = row[1], row[2], row[3]
    local obj = Rematches.leaderObject(maps and maps[mapId], sprite)
    if obj and scripts then
      local key = Rematches.SCRIPT_PREFIX .. class
      if obj.scriptKey ~= key then
        -- `own`: Polished's script, said before REMATCH's question.
        local rows = { { op = Rematches.OP, leader = class, own = obj.scriptKey } }
        for _, r in ipairs(scripts[obj.scriptKey] or {}) do rows[#rows + 1] = r end
        if #rows == 1 then rows[2] = { op = "end" } end
        scripts[key] = rows
        obj.cartLeaderScript = obj.scriptKey
        obj.scriptKey = key
      end
      wired = wired + 1
    end
    if text then
      local lines = Rematches.LINES[class]
      text[Rematches.textKey(class, "rematch")] = lines[1] .. "{DONE}"
      tab().register(Rematches.textKey(class, "rematch"), Rematches.speaker(class))
      text[Rematches.textKey(class, "win")] = lines[2] .. "{DONE}"
    end
  end
  if text then
    text[Rematches.TEXT_PREFIX .. "tomorrow"] = Rematches.TOMORROW .. "{DONE}"
    local T = require(ROOT .. "TrainerRematch")
    text[T.TEXT_ASK] = T.ASK .. "{DONE}"
  end
  return wired
end

-- ------------------------------------------------------------ the scene

-- REMATCH (docs/dev/rematch-plan.md, PR 2): the leader's badge, the mark
-- that they have been beaten in their gym ({ save.player field, badge }).
Rematches.BADGES = {
  FALKNER = { "badges", "ZEPHYR" }, BUGSY = { "badges", "HIVE" }, WHITNEY = { "badges", "PLAIN" },
  MORTY = { "badges", "FOG" }, CHUCK = { "badges", "STORM" }, JASMINE = { "badges", "MINERAL" },
  PRYCE = { "badges", "GLACIER" }, CLAIR = { "badges", "RISING" },
  BROCK = { "kantoBadges", "BOULDER" }, MISTY = { "kantoBadges", "CASCADE" },
  LT_SURGE = { "kantoBadges", "THUNDER" }, ERIKA = { "kantoBadges", "RAINBOW" },
  JANINE = { "kantoBadges", "SOUL" }, SABRINA = { "kantoBadges", "MARSH" },
  BLAINE = { "kantoBadges", "VOLCANO" }, BLUE = { "kantoBadges", "EARTH" },
}
-- Before Red, REMATCH fights the first roster, raised.
Rematches.FIRST = 1

function Rematches.beaten(save, class)
  local b = Rematches.BADGES[class]
  local player = type(save) == "table" and save.player
  local set = b and type(player) == "table" and player[b[1]]
  return type(set) == "table" and set[b[2]] and true or false
end

local function TrainerRematch() return require(ROOT .. "TrainerRematch") end

-- REMATCH's question; true on YES.  `env.answer()` reads the yes/no.
-- The leader's name on the text box's tab (ui/SpeakerTab.lua): "Falkner",
-- and Polished's own "Surge".
function Rematches.speaker(class)
  if class == "LT_SURGE" then return "Surge" end
  local s = tostring(class or "")
  if s == "" then return nil end
  return s:sub(1, 1) .. s:sub(2):lower()
end

-- `class`: the leader who asks (his name on the tab).
function Rematches.ask(run, env, class)
  run("opentext", {})
  tab().as(Rematches.speaker(class), run, "writetext", { text = TrainerRematch().TEXT_ASK })
  run("yesorno", {})
  local yes = env.answer and env.answer() or false
  run("closetext", {})
  return yes
end

-- One battle: `member`'s roster, `raised` with LEVEL SCALING forced to All
-- (TrainerRematch.active).  Returns nil, or "aborted" / "lost".
function Rematches.battle(class, member, raised, run, env)
  local index = env.classIndex(class)
  run("showtext", { text = Rematches.textKey(class, "rematch") })
  run("winlosstext", { winText = Rematches.textKey(class, "win") })
  run("loadtrainer", { class = index, member = member, args = { index, member } })
  local T = TrainerRematch()
  T.active = raised and true or false
  run("startbattle", {})
  T.active = false
  if env.aborted() then return "aborted" end
  run("reloadmapafterbattle", {})
  if env.aborted() then return "lost" end
  return nil
end

-- With REMATCH on: Polished's script first (env.say(): the leader's own
-- line), then the question (playtest, 2026-11-25).  Nil on YES, else what
-- the scene returns: "aborted" when that script ended in a whiteout,
-- "said" when it fought or on NO.
local function sayThenAsk(run, env, class)
  if env.say then
    env.say()
    if env.aborted() then return "aborted" end
    if env.justBattled and env.justBattled() then return "said" end
  end
  if not Rematches.ask(run, env, class) then return "said" end
  return nil
end

-- `run(op, row)` runs one script row; `env`: save, classIndex(id),
-- aborted(), rematchOn() (the REMATCH row), answer() (the yes/no just
-- asked), say() (runs Polished's script as a call), justBattled().
-- Returns what happened; "pass" hands the script on.
--
-- After Red, as before: the second roster once a day.  With REMATCH on,
-- the leader says his line and asks "Battle again?" every time instead,
-- with no daily limit.  Before Red, with REMATCH on and the leader's
-- badge: his line, the question, then the first roster raised to the
-- party (a boss: the reference + 2).  NO ends the talk ("said").
function Rematches.scene(class, run, env)
  local save = env.save
  local on = env.rematchOn and env.rematchOn() or false
  if not env.classIndex(class) then return "pass" end
  if not Rematches.open(save) then
    if not (on and Rematches.beaten(save, class)) then return "pass" end
    run("faceplayer", {})
    local stop = sayThenAsk(run, env, class)
    if stop then return stop end
    return Rematches.battle(class, Rematches.FIRST, true, run, env) or "raised"
  end
  run("faceplayer", {})
  if on then
    local stop = sayThenAsk(run, env, class)
    if stop then return stop end
  elseif Rematches.foughtToday(save, class) then
    tab().as(Rematches.speaker(class), run, "showtext", { text = Rematches.TEXT_PREFIX .. "tomorrow" })
    return "tomorrow"
  end
  local lost = Rematches.battle(class, Rematches.MEMBER, false, run, env)
  if lost then return lost end
  Rematches.noteWin(save, class)
  if not on then tab().as(Rematches.speaker(class), run, "showtext", { text = Rematches.TEXT_PREFIX .. "tomorrow" }) end
  return "rematch"
end

-- ------------------------------------------------------------ the wiring

Rematches.state = {}

function Rematches.apply(mod, link, Log)
  local game = mod.game
  local d = game and game.data
  local wired = 0
  if d then wired = Rematches.install(d.gen2Maps, d.gen2Scripts, d.gen2Text) end
  if link and link.OWN then
    link.OWN[Rematches.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local world = game and game.world
      local save = world and world.game and world.game.save
      if not (vm and world and save and cmd and cmd.leader) then return nil end
      require(ROOT .. "OrangeGyms").noteRed(save, world.events)
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local result = Rematches.scene(cmd.leader, run, {
        save = save,
        aborted = function() return vm.aborted and true or false end,
        rematchOn = function() return TrainerRematch().enabled(save) end,
        answer = function() return (vm.scriptVar or 0) ~= 0 end,
        justBattled = function() return vm.justBattled and true or false end,
        say = cmd.own and function() run("scall", { script = cmd.own }) end or nil,
        classIndex = function(id)
          local t = game.data.gen2Trainers or game.data.trainers
          local c = t and t.classes and t.classes[id]
          return c and c.index
        end,
      })
      Rematches.state.last = result
      if result == "pass" then return nil end
      return "end"
    end
  end
  if Log then
    Log.say("leader rematches: %d leaders wired to their gyms (after Red, once a day; with REMATCH, from the badge on)",
      wired)
  end
  return wired
end

return Rematches
