-- Phase 19, PR 3: the level cap (LevelCap.lua) and its place in the
-- experience pass (battle/Experience.lua), without LOVE: synthetic trainer
-- rows, saves and battles.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local LevelCap = require("cart.runtime.LevelCap")
local Experience = require("cart.runtime.battle.Experience")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function class(...)
  local party = {}
  for _, level in ipairs({ ... }) do party[#party + 1] = { level = level, species = "X" } end
  return { trainers = { { party = party }, { party = { { level = 75 } } } } }
end
local classes = {
  FALKNER = class(10, 11, 13), BUGSY = class(14, 17), WHITNEY = class(19, 21), MORTY = class(24, 26),
  CHUCK = class(30, 31), JASMINE = class(34, 37), PRYCE = class(39, 42), CLAIR = class(43, 47),
  CHAMPION = class(57, 60), RED = class(90, 88),
  BROCK = class(64, 68), MISTY = class(61, 64), LT_SURGE = class(58, 60), ERIKA = class(61, 65),
  JANINE = class(64, 66), SABRINA = class(61, 62), BLAINE = class(65, 69), BLUE = class(68, 70),
}

eq(LevelCap.ace(classes, "FALKNER"), 13, "Falkner's ace from his first party")
eq(LevelCap.ace(classes, "NOBODY"), nil, "no class, no ace")
eq(LevelCap.ace({ X = class(105, 12) }, "X"), 12, "a badge-relative level (over 100) is not an ace")

local function save(johto, kanto, extra)
  local s = { player = { badges = {}, kantoBadges = {} } }
  for _, b in ipairs(johto or {}) do s.player.badges[b] = true end
  for _, b in ipairs(kanto or {}) do s.player.kantoBadges[b] = true end
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end
eq(LevelCap.cap(save(), classes, false), 13, "no badge: Falkner's 13")
eq(LevelCap.cap(save({ "ZEPHYR" }), classes, false), 17, "Zephyr: Bugsy's 17")
eq(LevelCap.cap(save({ "ZEPHYR", "HIVE", "PLAIN", "FOG" }), classes, false), 31, "four badges: Chuck's 31")
eq(LevelCap.cap(save({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "MINERAL" }), classes, false), 31,
  "Jasmine before Chuck: still Chuck's 31 (gym order)")
eq(LevelCap.cap(save({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM" }), classes, false), 37, "then Jasmine's 37")
local eight = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
eq(LevelCap.cap(save(eight), classes, false), 60, "eight badges: the Champion's 60")
eq(LevelCap.cap(save(eight), classes, true), 60, "Hall of Fame: the lowest Kanto ace (Lt. Surge's 60)")
eq(LevelCap.cap(save(eight, { "THUNDER" }), classes, true), 62, "Surge beaten: the next lowest, Sabrina's 62")
local all = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }
eq(LevelCap.cap(save(eight, all), classes, true), 90, "sixteen badges: Red's 90")
eq(LevelCap.cap(save(eight, all, { gleamingRedBeaten = true }), classes, true), nil, "Red beaten: no cap")
-- Badges kept by position (the engine reads both).
local byPos = { player = { badges = { [1] = true } } }
eq(LevelCap.cap(byPos, classes, false), 17, "a badge kept by its position counts")

-- The option.
LevelCap.state.options = Options
LevelCap.state.classes = function() return classes end
eq(Options.get({}, "levelCap"), false, "LEVEL CAP off by default")
eq(LevelCap.forSave(save()), nil, "off: no cap")
eq(LevelCap.forSave(save(nil, nil, { gleamingOptions = { levelCap = true } })), 13, "on: Falkner's 13")
check(LevelCap.at({ level = 13 }, 13), "level 13 is at the cap 13")
check(not LevelCap.at({ level = 12 }, 13), "level 12 is under it")
check(not LevelCap.at({ level = 50 }, nil), "no cap, never at it")
eq(LevelCap.clamp(500, 1000, 1200), 200, "experience stops at the cap's first point")
eq(LevelCap.clamp(500, 1300, 1200), 0, "none past it")
eq(LevelCap.line("Totodile"), "Totodile is at the level cap!", "the line")

-- The experience pass: a capped mon gets its EVs (applyShare is still
-- called) but no experience, and the line once.
local applied, lines = {}, {}
local mons = { { species = "A", level = 13, experience = 2000, hp = 30 }, { species = "B", level = 10, experience = 900, hp = 30 } }
local battle = {
  party = mons, enemy = { species = "PIDGEY", level = 9 },
  speciesDef = function() return { baseExp = 50 } end,
  emit = function(_, e) lines[#lines + 1] = e.text end,
}
local env = { pending = {}, restText = function() return "" end,
  expAt = function(_mon, level) return level == 13 and 2197 or nil end,
  capLine = function(mon) return mon.species .. " is at the level cap!" end }
local paid = {}
local ctx = { battle = battle, loser = battle.enemy, recipients = { 1, 2 },
  applyShare = function(mon, _, _withExp) applied[#applied + 1] = mon paid[mon] = env.pending[mon] end }
Experience.award(battle, ctx, { exp = "old", expShare = "held", expRate = 100, levelCap = 13 }, env)
eq(#applied, 2, "both get their share (the EVs)")
eq(paid[mons[1]], 0, "the capped one gets no experience")
eq(paid[mons[2]], math.min(paid[mons[2]], 2197 - 900), "the other is clamped to the cap's first point")
check(paid[mons[2]] > 0, "the other gains")
eq(#lines, 1, "one line")
eq(lines[1], "A is at the level cap!", "for the capped one")
Experience.award(battle, ctx, { exp = "old", expShare = "held", expRate = 100, levelCap = 13 }, env)
eq(#lines, 1, "once a battle")

-- The Rare Candy.
local ItemEffects = {
  useOnMon = function() return { used = true } end,
}
LevelCap.patchItems(ItemEffects, nil, nil, function()
  return { save = save(nil, nil, { gleamingOptions = { levelCap = true } }) }
end)
local r = ItemEffects.useOnMon("RARE_CANDY", { species = "X", level = 13 }, { pokemon = { X = { name = "Pidgey" } } }, {})
check(r.used == false and r.text == "Pidgey is at the level cap!", "a Rare Candy at the cap is refused with the line")
r = ItemEffects.useOnMon("RARE_CANDY", { species = "X", level = 12 }, { pokemon = {} }, {})
check(r.used == true, "under the cap it works")
r = ItemEffects.useOnMon("POTION", { species = "X", level = 13 }, { pokemon = {} }, {})
check(r.used == true, "other items are left alone")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
