-- REMATCH, PR 1 (docs/dev/rematch-plan.md): the option and the ordinary
-- trainers (TrainerRematch.lua), without LOVE: synthetic maps, scripts and
-- a recorded `run`.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local T = require("cart.runtime.TrainerRematch")
local Options = require("cart.runtime.Options")
local Scaling = require("cart.runtime.battle.Scaling")
local Rivals = require("cart.runtime.Rivals")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the option
local row = Options.BY_KEY.rematch
check(row ~= nil, "the REMATCH row")
eq(Options.get({}, "rematch"), false, "off by default")
check(row.page and not row.start, "on the GLEAMING page only")
eq(row.group, "modes", "on MODES")
check(type(row.desc) == "string", "with its description")
check(Options.ACTIVE.rematch, "active")
check(not T.enabled({}), "a save without the row: off")
check(T.enabled({ gleamingOptions = { rematch = true } }), "on")

-- ------------------------------------------------------------ the install
local classes = {
  YOUNGSTER = { index = 32 },
  FALKNER = { index = 4 },
  ARCHER = { index = 107 },
  CAP = { index = 200, boss = true },
}
local function one(class, member, event, key)
  return { objects = { { index = 1, trainer = { class = class, member = member, event = event, scriptKey = key } } } }
end
local maps = {
  ROUTE_30 = { objects = {
    { index = 1, sprite = "SPRITE_FISHER", scriptKey = "npc" },
    { index = 2, trainer = { class = 32, member = 1, event = 763, scriptKey = "joey" } },
    { index = 3, trainer = { class = 32, member = 6, event = 764, scriptKey = "generic" } },
    { index = 4, trainer = { class = 32, member = 7, event = 765 } },
    { index = 5, trainer = { class = 0, member = 0, event = 766, scriptKey = "noclass" } },
  } },
  VIOLET_GYM = one(4, 1, 1, "leader"),
  TEAM_ROCKET_BASE_B2F = one(107, 1, 2, "archer"),
  ROUTE_28 = one(200, 1, 3, "cap"),
  BATTLE_TOWER_1F = one(32, 2, 4, "tower"),
  CART_TRIAL_ISLE_ROOM = one(32, 3, 5, "trial"),
}
local scripts = {
  joey = { { op = "checkevent" }, { op = "jumptext", text = "joey" } },
  generic = { { op = "endifjustbattled" }, { op = "jumptext", text = "generic" } },
}
local text = {}
local wired, skipped = T.install(maps, scripts, text)
eq(wired, 7, "every struct off the facilities' maps wired")
eq(skipped, 2, "the tower and Trial Isle left alone")
local joey = maps.ROUTE_30.objects[2].trainer
eq(joey.scriptKey, "cart:rematch:ROUTE_30:2", "Joey runs the cart's key")
eq(joey.cartRematchScript, "joey", "the original key kept")
local rows = scripts[joey.scriptKey]
eq(rows[1].op, T.OP, "the cart's command first")
eq(#rows, 3, "then every row of the original")
eq(rows[2], scripts.joey[1], "the original's first row")
eq(rows[3], scripts.joey[2], "the original's last row")
eq(#scripts.joey, 2, "the original script untouched")
local bare = maps.ROUTE_30.objects[4].trainer
eq(scripts[bare.scriptKey][2].op, "end", "a struct without a script gets an end")
eq(maps.BATTLE_TOWER_1F.objects[1].trainer.scriptKey, "tower", "a facility's map is skipped")
eq(maps.CART_TRIAL_ISLE_ROOM.objects[1].trainer.scriptKey, "trial", "Trial Isle is skipped")
eq(maps.ROUTE_30.objects[1].scriptKey, "npc", "an object without a struct is left alone")
-- Who fights: decided on the talk.
local fights = T.fighter(classes)
check(fights(joey), "Joey fights")
local ok, why = fights(maps.VIOLET_GYM.objects[1].trainer)
check(not ok and why == "boss FALKNER", "a boss class never does (" .. tostring(why) .. ")")
ok, why = fights(maps.TEAM_ROCKET_BASE_B2F.objects[1].trainer)
check(not ok and why == "story ARCHER", "a Rocket executive never does")
check(not fights(maps.ROUTE_28.objects[1].trainer), "the cart's rivals never do")
check(not fights(maps.ROUTE_30.objects[5].trainer), "a struct of no known class never does")
local again = T.install(maps, scripts, text)
eq(again, 7, "a second install counts the same")
eq(#scripts[joey.scriptKey], 3, "and does not wrap twice")
check(text[T.TEXT_ASK]:find("{DONE}$") ~= nil, "the question ends the text")
eq(#Rivals.lineErrors(T.ASK), 0, "the question fits a line")

-- ------------------------------------------------------------ the scene
local function scene(opts)
  local ops = {}
  local activeAtBattle
  local save = { gleamingOptions = { rematch = opts.on ~= false } }
  local battled = opts.justBattled or false
  local function run(op, r)
    ops[#ops + 1] = op .. (r.text and (":" .. r.text) or "") .. (r.script and (":" .. r.script) or "")
    if op == "startbattle" then activeAtBattle = T.active end
    if op == "scall" and opts.theirsFights then battled = true end
  end
  local result = T.scene(run, {
    save = save,
    script = opts.script,
    justBattled = function() return battled end,
    fights = function() return opts.fights ~= false end,
    beaten = function() return opts.beaten ~= false end,
    answer = function() return opts.yes or false end,
    aborted = function() return opts.aborted or false end,
  })
  return result, table.concat(ops, " "), activeAtBattle, save
end
local result, ops = scene({ on = false, yes = true })
eq(result, "pass", "option off: the trainer's own script")
eq(ops, "", "and nothing run")
result, ops = scene({ justBattled = true, yes = true })
eq(result, "pass", "straight after the battle: the trainer's own script")
eq(ops, "", "no question")
result, ops = scene({ fights = false, yes = true })
eq(result, "pass", "a boss or a story trainer: their own script")
eq(ops, "", "no question for them")
result = scene({ beaten = false, yes = true })
eq(result, "pass", "event not set: the trainer's own script")
result, ops = scene({ yes = false })
eq(result, "no", "NO: the talk ends")
eq(ops, "opentext writetext:" .. T.TEXT_ASK .. " yesorno closetext", "the question, then nothing else")
-- Their line first (playtest, 2026-11-25).
result, ops = scene({ yes = false, script = "joey" })
eq(result, "no", "NO after their line: the talk ends")
eq(ops, "scall:joey opentext writetext:" .. T.TEXT_ASK .. " yesorno closetext",
  "their own script first, then the question")
result, ops = scene({ yes = true, script = "joey", theirsFights = true })
eq(result, "theirs", "their own script fought (a phone rematch)")
eq(ops, "scall:joey", "no question after it")
result, ops = scene({ yes = true, script = "joey" })
eq(result, "rematch", "their line, then YES: the rematch")
check(ops:find("^scall:joey opentext") ~= nil, "the line before the question (" .. ops .. ")")
local active, save
result, ops, active, save = scene({ yes = true })
eq(result, "rematch", "YES: the rematch")
eq(ops, "opentext writetext:" .. T.TEXT_ASK .. " yesorno closetext loadtemptrainer startbattle reloadmapafterbattle",
  "the battle rows in order")
eq(active, true, "the forced scaling is on during the battle")
eq(T.active, false, "and off after")
local keys = {}
for k in pairs(save) do keys[#keys + 1] = k end
eq(table.concat(keys, ","), "gleamingOptions", "nothing written to the save")
result = scene({ yes = true })
eq(result, "rematch", "no limit: a second rematch")
result = scene({ yes = true, aborted = true })
eq(result, "aborted", "a loss ends the script")
eq(T.active, false, "and leaves the forced scaling off")

-- ------------------------------------------------------------ the scaling
eq(Scaling.forcedLevelScaling(), nil, "no rematch: the row decides")
T.active = true
eq(Scaling.forcedLevelScaling(), "all", "a rematch: All")
local settings = { levelScaling = Scaling.forcedLevelScaling() or "off" }
T.active = false
local party = { { level = 5 }, { level = 4 } }
eq(Scaling.trainerShift(settings, false, 40, party), 30, "a level 5 row raised to the reference - 5 with the row Off")
eq(Scaling.trainerShift(settings, false, 8, party), 0, "never down")
eq(Scaling.trainerShift({ levelScaling = Scaling.forcedLevelScaling() or "off" }, false, 40, party), 0,
  "outside a rematch, Off raises nothing")

-- ------------------------------------------------------------ PR 2: the leaders
local R = require("cart.runtime.LeaderRematches")
local O = require("cart.runtime.OrangeGyms")
local function leader(save3, opts)
  local ops3, activeAtBattle = {}, nil
  local function run(op, r)
    ops3[#ops3 + 1] = op .. (r.text and (":" .. r.text) or "")
    if op == "loadtrainer" then ops3[#ops3] = ("loadtrainer:%d:%d"):format(r.class, r.member) end
    if op == "startbattle" then activeAtBattle = T.active end
  end
  local result3 = R.scene("FALKNER", run, {
    save = save3,
    say = function() ops3[#ops3 + 1] = "say" end,
    classIndex = function(id) return id == "FALKNER" and 4 or nil end,
    aborted = function() return opts.aborted or false end,
    rematchOn = function() return opts.on or false end,
    answer = function() return opts.yes or false end,
  })
  return result3, table.concat(ops3, " "), activeAtBattle
end
local fsave = { player = { badges = {} } }
eq((leader(fsave, { on = true, yes = true })), "pass", "before Red, no badge: Polished's script")
fsave.player.badges.ZEPHYR = true
eq((leader(fsave, { on = false, yes = true })), "pass", "before Red, REMATCH off: Polished's script")
local res, lops, lactive = leader(fsave, { on = true, yes = true })
eq(res, "raised", "before Red, REMATCH on: the rematch")
check(lops:find("writetext:" .. T.TEXT_ASK, 1, true), "the question (" .. lops .. ")")
check(lops:find("^faceplayer say opentext") ~= nil, "his own line before the question")
check(lops:find("loadtrainer:4:1", 1, true), "the first roster")
eq(lactive, true, "raised by the forced scaling")
eq(T.active, false, "and off after")
eq(fsave.gleamingDaily, nil, "no day's mark before Red")
eq(fsave.gleamingGymRematches, nil, "nor the sweep")
eq((leader(fsave, { on = true, yes = true })), "raised", "before Red: no limit")
res, lops = leader(fsave, { on = true, yes = false })
eq(res, "said", "NO: the talk ends, his line already said")
check(not lops:find("loadtrainer", 1, true), "no battle")
-- After Red.
fsave.gleamingRedBeaten = true
res, lops, lactive = leader(fsave, { on = false })
eq(res, "rematch", "after Red, REMATCH off: the daily rematch as before")
check(lops:find("loadtrainer:4:2", 1, true) and not lops:find(T.TEXT_ASK, 1, true), "the second roster, no question")
eq(lactive, false, "not forced: the second roster as it is")
eq((leader(fsave, { on = false })), "tomorrow", "REMATCH off: once a day")
res, lops = leader(fsave, { on = true, yes = true })
eq(res, "rematch", "REMATCH on: the day's limit lifted")
check(lops:find(T.TEXT_ASK, 1, true) and not lops:find("tomorrow", 1, true), "the question, no tomorrow")
eq((leader(fsave, { on = true, yes = true })), "rematch", "and again")
eq((leader(fsave, { on = true, yes = false })), "said", "NO after Red: the talk ends")
eq((leader({ player = { badges = { ZEPHYR = true } } }, { on = true, yes = true, aborted = true })), "aborted",
  "a loss before Red ends the script")
check(R.beaten({ player = { kantoBadges = { EARTH = true } } }, "BLUE"), "Blue by the Earth Badge")

-- The Orange leaders.
local rudy = O.gym("rudy")
local function orange(save2, opts)
  local ops2, activeAtBattle = {}, nil
  local function run(op, r)
    ops2[#ops2 + 1] = op .. (r.text and (":" .. r.text) or "")
    if op == "loadtrainer" then ops2[#ops2] = "loadtrainer:" .. r.member end
    if op == "startbattle" then activeAtBattle = T.active end
  end
  local result2 = O.leaderScene(rudy, run, {
    save = save2, text = {},
    classIndex = function() return 0xEA end,
    aborted = function() return false end,
    rematchOn = function() return opts.on or false end,
    answer = function() return opts.yes or false end,
  })
  return result2, table.concat(ops2, " "), activeAtBattle
end
local osave = {}
O.badges(osave).rudy = true
eq((orange(osave, { on = false })), "after", "Orange before Red, REMATCH off: his line")
res, lops, lactive = orange(osave, { on = true, yes = true })
eq(res, "raised", "Orange before Red, REMATCH on: the rematch")
check(lops:find("loadtrainer:1", 1, true) and lops:find(T.TEXT_ASK, 1, true), "the question, his first team")
eq(lactive, true, "raised")
res, lops = orange(osave, { on = true, yes = false })
eq(res, "after", "NO: the talk ends")
eq(lops, "faceplayer showtext:" .. O.key(rudy, "after") .. " opentext writetext:" .. T.TEXT_ASK .. " yesorno closetext",
  "his line, then the question")
osave.gleamingRedBeaten = true
res, lops, lactive = orange(osave, { on = false })
eq(res, "rematch", "Orange after Red, off: the daily rematch")
check(lops:find("loadtrainer:2", 1, true), "his 73-75 team")
eq(lactive, false, "not forced")
eq((orange(osave, { on = false })), "tomorrow", "off: once a day")
eq((orange(osave, { on = true, yes = true })), "rematch", "on: no daily limit")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
