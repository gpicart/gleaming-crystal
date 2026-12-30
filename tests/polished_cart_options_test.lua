-- Gleaming Crystal's options (cart/runtime/Options.lua) and the play style
-- screen's rules (cart/runtime/ui/PlayStyle.lua), without the ROM: the
-- defaults for a save without the field, each row's values and steps, the
-- screens' rows, SHINY ODDS' extra roll and the stat formula's three
-- settings (natures, EV gain, perfect stats).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Options = require("cart.runtime.Options")
local PlayStyle = require("cart.runtime.ui.PlayStyle")
local Stats = require("cart.runtime.battle.Stats")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a),
    tostring(b))) end
end

-- Defaults: Polished's, and the cart's rows off.
local old = {}
eq(Options.get(old, "natures"), true, "natures on by default")
eq(Options.get(old, "evs"), "modern", "EVs Modern by default")
eq(Options.get(old, "exp"), "old", "EXP GAIN Old by default")
eq(Options.get(old, "perfectStats"), false, "perfect stats off by default")
eq(Options.get(old, "difficulty"), "normal", "DIFFICULTY Normal by default")
eq(Options.get(old, "expShare"), "held", "EXP SHARE Held by default")
eq(Options.get(old, "levelScaling"), "off", "LEVEL SCALING Off by default")
eq(Options.get(old, "wildScaling"), false, "WILD SCALING Off by default")
eq(Options.get(old, "scaleFrom"), "party", "SCALE FROM Party by default")
eq(Options.get(old, "shinyOdds"), "default", "SHINY ODDS Default by default")
eq(Options.get(old, "effectiveness"), false, "EFFECTIVENESS Off by default")
eq(old.gleamingOptions, nil, "reading writes nothing")
eq(Options.get(nil, "exp"), "old", "no save: the default")
eq(Options.get({ gleamingOptions = { exp = "bogus" } }, "exp"), "old", "an unknown value reads the default")

-- Setting and stepping.
local save = {}
eq(Options.set(save, "exp", "new"), true, "set EXP GAIN New")
eq(Options.get(save, "exp"), "new", "and it reads back")
eq(Options.set(save, "exp", "fast"), false, "an unknown value is refused")
eq(Options.step(save, "exp", 1), "none", "New -> No")
eq(Options.step(save, "exp", 1), "old", "No -> Old (wraps)")
eq(Options.step(save, "exp", -1), "none", "Old <- No (wraps left)")
eq(Options.step(save, "evs", 1), "classic", "EVs: 510 -> All")
eq(Options.step(save, "evs", 1), "off", "All -> No")
eq(Options.step(save, "evs", 1), "modern", "No -> 510")
eq(Options.step(save, "natures", 1), false, "natures: Yes -> No")
eq(Options.step(save, "expShare", 1), "gen6", "Held -> Gen 6")
eq(Options.step(save, "expShare", 1), "gen6reduced", "Gen 6 -> Reduced")
eq(Options.step(save, "shinyOdds", 1), 4096, "SHINY ODDS: Default -> 1/4096")
eq(Options.step(save, "shinyOdds", -1), "default", "back to Default")
eq(Options.step(save, "shinyOdds", -1), "always", "Default <- Always (wraps)")

-- The strings.
eq(Options.showValue("evs", "modern"), "510", "EV gain Modern prints 510")
eq(Options.showValue("evs", "classic"), "All", "Classic prints All")
eq(Options.showValue("evs", "off"), "No", "off prints No")
eq(Options.showValue("exp", "none"), "No", "EXP GAIN No")
eq(Options.capsValue("shinyOdds", 512), "1/512", "SHINY ODDS 1/512")
eq(Options.capsValue("shinyOdds", "always"), "Always", "SHINY ODDS ALWAYS")
eq(Options.capsValue("expShare", "gen6reduced"), "Reduced", "EXP SHARE REDUCED")

-- The screens' rows (the ones that work so far).
local function keys(rows)
  local out = {}
  for _, r in ipairs(rows) do out[#out + 1] = r.key end
  return table.concat(out, ",")
end
eq(keys(Options.rowsFor("start")),
  "natures,evs,exp,perfectStats,difficulty,expShare,expRate,levelScaling,wildScaling,scaleFrom,extras,nuzlocke,randomizer,starter,challenge,challengeType",
  "the play style rows (PR 2; phase 19 adds NUZLOCKE; phase 20 CHALLENGE and TYPE)")
eq(keys(Options.rowsFor("page")),
  "difficulty,expShare,expRate,levelScaling,wildScaling,scaleFrom,shinyOdds,effectiveness,extras,cursorMemory,statTags,autosave,retryBosses,levelCap,quickHeal,autorun,rideMusic,catchRate,movesets,freeHms,voxelBackPic,battleHud,gymField,fieldFx,clouds,picLoop,casual,rematch,dexUnits,startMenu,cheapImprovements,info,dayLength,challenge,challengeType",
  "the GLEAMING page rows (PR 3; EXTRAS, phase 16; CHALLENGE and TYPE, phase 20; 3D BACK PIC, phase 23, BATTLE HUD " ..
    "and GYM FIELD, only with the voxel mod; CATCH RATE, phase 24; DEX UNITS, the Pokedex plan; START MENU, the " ..
    "phone plan; PIC LOOP, the classic pic loop plan; CLOUDS, the clouds plan)")
local rows = Options.pageRows({ save = save })
eq(#rows, 29,
  "twenty-nine page rows (DAY LENGTH; INFO; PIC LOOP; CHEAP IMPROVEMENTS; REMATCH; MOVESETS; " ..
  "QUICK HEAL and CHALLENGE, " ..
  "phase 20; " ..
  "AUTORUN, phase 21; RIDE MUSIC, phase 22; CATCH RATE, phase 24; CASUAL, phase 30; FREE HMS; DEX UNITS; " ..
  "START MENU; TYPE only for Monotype)")
-- EXTRAS (phase 16): on by default, and off when set.
eq(Options.extrasOn(nil) and Options.extrasOn({}), true, "EXTRAS on without a save")
eq(Options.extrasOn({ gleamingOptions = { extras = false } }), false, "EXTRAS off")
eq(Options.capsValue("extras", false), "Off", "EXTRAS OFF")
eq(Options.get({}, "expRate"), 100, "EXP RATE: 100% by default")
eq(Options.capsValue("expRate", 50), "50%", "EXP RATE 50%")
eq(rows[2].label, "Exp. Share", "EXP SHARE's label")
eq(rows[2].value({ save = save }), "Reduced", "the page shows the save's value")
rows[2].step({ save = save }, 1)
eq(Options.get(save, "expShare"), "held", "a step on the page wraps to HELD")

-- The page needs a game going.
eq(Options.inGame({ save = { player = {} }, world = {} }), true, "a game with a world is in game")
eq(Options.inGame({ save = { player = {} } }), false, "the title screen is not")

-- SHINY ODDS: the extra roll.
local function seq(...)
  local list, i = { ... }, 0
  return function() i = i + 1 return list[i] or 1 end
end
eq(Options.extraShiny("default", seq(0)), false, "Default adds nothing")
eq(Options.extraShiny("always", seq(5)), true, "Always is always")
eq(Options.extraShiny(512, seq(0)), true, "1/512: a 0 is shiny")
eq(Options.extraShiny(512, seq(1)), false, "1/512: a 1 is not")
-- Through Stats.roll: the ROM's roll said no, the extra one yes.
local zeros = 0
local function rnd(n)
  zeros = zeros + 1
  -- 28 (bits 2-4): not the ROM's shiny 0, and three bits for the
  -- legendary DVs' roll.
  if n == 256 then return 28 end
  return 0
end
local dvs = Stats.roll(rnd, { species = "PIDGEY", extraShiny = function(r) return Options.extraShiny("always", r) end })
eq(dvs.shiny, true, "Stats.roll: the extra roll makes it shiny")
dvs = Stats.roll(rnd, { species = "PIDGEY" })
eq(dvs.shiny, false, "Stats.roll: without it, not shiny")
dvs = Stats.roll(rnd, { species = "PIDGEY", wild = true, battleType = "never_shiny",
  extraShiny = function(r) return Options.extraShiny("always", r) end })
eq(dvs.shiny, false, "never shiny stays never shiny")

-- The stat formula's settings.
local base = { hp = 50, attack = 100, defense = 50, speed = 50, specialAttack = 50, specialDefense = 50 }
local d = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0, nature = "ADAMANT" }
local evs = Stats.newEVs()
evs.attack = 252
local settings = { natures = true, evs = "modern", perfectStats = false }
local keep = Stats.settings
Stats.settings = function() return settings end
local s1 = Stats.calc(base, d, 50, evs)
settings.natures = false
local s2 = Stats.calc(base, d, 50, evs)
eq(s1.attack > s2.attack, true, "natures off: Adamant no longer raises Attack")
eq(s2.specialAttack, Stats.calc(base, d, 50, evs).specialAttack, "and nothing is lowered")
settings.evs = "off"
local s3 = Stats.calc(base, d, 50, evs)
eq(s3.attack < s2.attack, true, "EVs off: the 252 Attack EVs do not count")
settings.evs = "modern"
settings.perfectStats = true
local s4 = Stats.calc(base, d, 50, evs)
local d15 = { hp = 15, attack = 15, defense = 15, speed = 15, specialAttack = 15, specialDefense = 15,
  nature = "ADAMANT" }
settings.perfectStats = false
eq(s4.attack, Stats.calc(base, d15, 50, evs).attack, "perfect stats: every DV reads 15")
local trained = { hp = 0, attack = 0, defense = 0, speed = 0, specialAttack = 0, specialDefense = 0,
  nature = "ADAMANT", hyperTrained = { attack = true } }
eq(Stats.calc(base, trained, 50, evs).attack, Stats.calc(base, d15, 50, evs).attack, "a hyper trained stat reads 15")
-- The 510 cap is Modern's.
local many = Stats.newEVs()
many.hp, many.attack = 252, 252
settings.evs = "classic"
Stats.gainEVs(many, { defense = 3 }, {})
eq(many.defense, 3, "Classic: no 510 total")
eq(Stats.vitamin(many, "speed"), 10, "Classic: a vitamin past 510")
settings.evs = "modern"
local m2 = Stats.newEVs()
m2.hp, m2.attack = 252, 252
Stats.gainEVs(m2, { defense = 3 }, {})
eq(m2.defense, 3, "Modern: 504 + 3 fits")
eq(Stats.vitamin(m2, "speed"), 3, "Modern: a vitamin stops at 510")
-- A trainer's EV spread with Classic: the total over 2 in every stat.
settings.evs = "classic"
local tm = Stats.trainerMon({ evs = 0 }, { evs = { hp = 252, atk = 252 } }, 1, 1, 16)
eq(tm.evs.speed, 252, "Classic trainer: 504 / 2 capped at 252 in every stat")
settings.evs = "modern"
tm = Stats.trainerMon({ evs = 0 }, { evs = { hp = 252, atk = 252 } }, 1, 1, 16)
eq(tm.evs.speed, 0, "Modern trainer: the spread as written")
tm = Stats.trainerMon({ evs = 252 }, {}, 1, 1, 16)
eq(tm.evs.hp, 84, "Modern: the class's 252 divided by 3")
settings.evs = "classic"
tm = Stats.trainerMon({ evs = 252 }, {}, 1, 1, 16)
eq(tm.evs.hp, 252, "Classic: the class's value as it is")
Stats.settings = keep

-- The play style screen's pages, cursor and boxes.
local function fake(n)
  local out = {}
  for i = 1, n do out[i] = { key = "k" .. i } end
  return out
end
-- One scrolling list since the options plan's PR 2: one page, no Next.
local pages = PlayStyle.pages(fake(9))
eq(#pages, 1, "nine rows: one page")
eq(#pages[1], 9, "with every row")
eq(pages[1][9].row.key, "k9", "the last one too")
eq(PlayStyle.moveCursor(pages[1], 9, 1), 1, "down from the last wraps to the top")
eq(PlayStyle.moveCursor(pages[1], 1, -1), 9, "up from the top wraps to the last")
do
  local OptionsView = require("cart.runtime.ui.OptionsView")
  local styled = { gleamingOptions = { exp = "new" } }
  local screen = setmetatable({ Options = Options, save = styled, opts = {}, ui = {}, index = 3, sub = true,
    cartTitle = PlayStyle.TITLE, footerRight = PlayStyle.MORE, game = { save = styled } }, PlayStyle)
  screen:rebuild()
  local m = OptionsView.model(screen)
  eq(m.title, "Play style", "the bar says Play style")
  eq(m.count, #Options.rowsFor("start", styled), "every start row in one list")
  eq(m.items[1].label, "Natures", "Natures first")
  eq(m.items[1].text, "Yes", "Polished's Yes")
  eq(m.items[3].text, "New", "Experience gain: New")
  eq(m.items[3].changed and m.items[3].hot, true, "changed from Old, picked")
  eq(m.footer.default, "SELECT: more", "the footer's right: SELECT: more")
  eq(table.concat(m.footer.lines, " "), PlayStyle.SHORT.exp, "and the short description")
  local seen = {}
  for _, row in ipairs(screen:visible()) do
    local described = screen:describeRow(row)
    eq(type(described.desc), "string", row.key .. ": a short description")
    eq(OptionsView.footer(described.desc, nil, PlayStyle.MORE).fits, true, row.key .. ": it fits beside SELECT: more")
    seen[row.key] = described
  end
  eq(seen.extras.kind, "switch", "EXTRAS On: a switch")
  eq(seen.natures.kind, "value", "Yes/No: a value, not a switch")
  styled.gleamingOptions.randomizer = "all"
  screen:rebuild()
  for _, row in ipairs(screen:visible()) do
    if row.key == "starter" then eq(screen:describeRow(row).kind, "locked", "STARTER locked under RANDOMIZER All") end
    if row.custom then eq(screen:describeRow(row).desc, PlayStyle.SHORT.seed, "the seed row's description") end
  end
end
-- DIFFICULTY's footer follows its value, and LEVEL SCALING's default
-- follows DIFFICULTY on the play style screen (ai-trainers-difficulty plan,
-- PR 5).
do
  local OptionsView = require("cart.runtime.ui.OptionsView")
  for _, v in ipairs({ "normal", "hard", "ultra" }) do
    local desc = Options.describe("difficulty", v)
    eq(desc ~= Options.DESC.difficulty and desc:find(Options.showValue("difficulty", v), 1, true) == 1, true,
      v .. ": its own line, naming it")
    eq(OptionsView.footer(desc, nil, PlayStyle.MORE).fits, true, v .. ": fits beside SELECT: more")
    eq(OptionsView.footer(desc, Options.capsValue("difficulty", "normal")).fits, true,
      v .. ": fits beside Default: Normal")
  end
  eq(Options.describe("statTags", true), Options.DESC.statTags, "another row: the one description")
  for _, box in ipairs(PlayStyle.boxes(PlayStyle.CART_TEXT.difficulty)) do
    eq(#box[1] <= 18 and #(box[2] or "") <= 18, true, "the long text fits the box: " .. box[1])
  end
  local fresh = { gleamingOptions = {} }
  local pressed
  local input = { wasPressed = function(_, k) return k == pressed end }
  local screen = setmetatable({ Options = Options, save = fresh, opts = {}, ui = {}, sub = true,
    game = { save = fresh, input = input } }, PlayStyle)
  screen:rebuild()
  local function at(key)
    for i, slot in ipairs(screen.pages[1]) do if slot.row and slot.row.key == key then screen.index = i end end
  end
  local function press(k) pressed = k screen:update(0) pressed = nil end
  at("difficulty")
  press("right")
  eq(Options.get(fresh, "difficulty"), "hard", "Hard picked")
  eq(Options.get(fresh, "levelScaling"), "all", "LEVEL SCALING goes to All")
  local function row(key) for _, r in ipairs(screen:visible()) do if r.key == key then return r end end end
  eq(screen:describeRow(row("levelScaling")).changed, false, "All on Hard: no dot")
  press("right")
  eq(Options.get(fresh, "levelScaling"), "all", "Ultra: All")
  press("right")
  eq(Options.get(fresh, "difficulty"), "normal", "back to Normal")
  eq(Options.get(fresh, "levelScaling"), "off", "LEVEL SCALING back to Off")
  press("right")
  at("levelScaling")
  press("left")
  eq(Options.get(fresh, "levelScaling"), "bosses", "the player sets Bosses by hand on Hard")
  eq(screen:describeRow(row("levelScaling")).changed, true, "Bosses on Hard: the dot")
  at("difficulty")
  press("right")
  eq(Options.get(fresh, "levelScaling"), "bosses", "then DIFFICULTY leaves it alone")
end

local boxes = PlayStyle.boxes("One box of two\nlines, then a\vthird line.{PROMPT}")
eq(#boxes, 2, "the intro text: two boxes")
eq(boxes[2][1], "lines, then a", "the second scrolls the second line up")
eq(boxes[2][2], "third line.", "and adds the third")
boxes = PlayStyle.boxes("One\ntwo\fThree.{PROMPT}")
eq(#boxes, 2, "a para starts a new box")
eq(boxes[2][1], "Three.", "with its own first line")

-- OPTIONS' top level in sections (docs/dev/options-plan.md): the
-- cart's rows first, then the engine's, then any row the cart does not
-- know, Back last.
do
  local OptionsView = require("cart.runtime.ui.OptionsView")
  local view = { { id = "group.speed" }, { id = "jukebox" }, { id = "cancel", cancel = true },
    { id = "gleaming.guide", section = "Gleaming" }, { id = "controls" },
    { id = "gleaming.rules", section = "Gleaming" } }
  OptionsView.order(view)
  local ids = {}
  for _, r in ipairs(view) do ids[#ids + 1] = r.id end
  eq(table.concat(ids, ","), "gleaming.guide,gleaming.rules,group.speed,controls,jukebox,cancel",
    "Gleaming, System, Other, Back")
  local labels = {}
  for _, r in ipairs(Options.menuRows({ save = {} })) do
    labels[#labels + 1] = r.label
    eq(r.section, "Gleaming", r.label .. " is in the Gleaming section")
  end
  eq(table.concat(labels, ","), "Guide,Rules,Exp.,Modes,Comfort", "the section's five rows")
  eq(Options.openPage, nil, "the GLEAMING menu is gone")
end

-- The engine's OPTIONS rows in Polished's case (playtest, 2026-11-16).
eq(Options.mixedCase("TEXT SPEED"), "Text speed", "a label")
eq(Options.mixedCase("AUTO (FILL HUD)"), "Auto (fill HUD)", "a code kept")
eq(Options.mixedCase("DISPLAY (60HZ)"), "Display (60Hz)", "Hz")
eq(Options.mixedCase("4 OPTIONS"), "4 options", "a count first")
eq(Options.mixedCase("GBC"), "GBC", "a palette code")
eq(Options.mixedCase("3D"), "3D", "3D keeps its capital")
eq(Options.mixedCase("DISPLAY 3D"), "Display 3D", "3D inside a label")
eq(Options.mixedCase("POKÉDEX SIZES"), "Pokédex sizes", "the accent is part of the word")
eq(Options.mixedCase("FOLLOWING POKÉMON"), "Following Pokémon", "a name keeps its capital")
eq(Options.mixedCase("CAF\195\137"), "Caf\195\169", "an accent in another word")
eq(Options.mixedCase("Speed"), "Speed", "already mixed: untouched")
do
  local calls = 0
  local mixed = { { label = "BATTLE OPTIONS", value = function() calls = calls + 1 return "ON" end } }
  Options.mixRows(mixed)
  Options.mixRows(mixed)
  eq(mixed[1].label, "Battle options", "the row's label")
  eq(mixed[1].value(), "On", "the row's value")
  eq(calls, 1, "the value wrapped once")
end

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
