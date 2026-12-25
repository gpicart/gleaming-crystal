-- Goldenrod's new people (cart/runtime/GoldenrodPeople.lua and
-- ui/EVEditor.lua, phase 12, PR 4), without the ROM: the tea's 25 natures
-- and its no-charge cases, the clerk's list (no Cord), Hyper Training's
-- refusals and the recalculation, the EV editor's limits per EV mode and
-- the charge rule, the objects on their maps, and the editor's tilemap.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys

local People = require("cart.runtime.GoldenrodPeople")
local Stats = require("cart.runtime.battle.Stats")
local EVEditor = require("cart.runtime.ui.EVEditor")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local data = {
  pokemon = { QUILAVA = { name = "Quilava", baseStats = {
    hp = 58, attack = 64, defense = 58, speed = 80, specialAttack = 80, specialDefense = 65 } } },
}
local function quilava(opts)
  opts = opts or {}
  local dvs = { hp = 10, attack = 15, defense = 3, speed = 8, specialAttack = 12, specialDefense = 0,
    nature = opts.nature or "HARDY" }
  local mon = { species = "QUILAVA", level = 30, dvs = dvs, statExp = opts.evs or Stats.newEVs() }
  mon.stats = Stats.calc(data.pokemon.QUILAVA.baseStats, dvs, 30, mon.statExp)
  mon.maxHp = mon.stats.hp
  mon.hp = opts.hp or mon.maxHp
  return mon
end

-- ------------------------------------------------------------ the tea

local seen = {}
for row = 1, 5 do
  local names = People.natureRow(row)
  eq(#names, 5, "row " .. row .. " has five natures")
  for col, name in ipairs(names) do
    seen[name] = true
    local up, down = Stats.natureStats(name)
    if row == col then
      check(up == nil and down == nil, name .. " is neutral")
    else
      eq(up, Stats.ORDER[row + 1], name .. " raises row " .. row .. "'s stat")
      eq(down, Stats.ORDER[col + 1], name .. " lowers column " .. col .. "'s stat")
    end
  end
end
local count = 0
for _ in pairs(seen) do count = count + 1 end
eq(count, 25, "the five rows cover the 25 natures")
eq(People.natureLabels(1)[4], "Adamant -SpA", "Adamant's label names the stat it lowers")
eq(People.natureLabels(1)[1], "Hardy", "the neutral one is its name alone")
eq(People.natureLabels(4)[2], "Mild    -Def", "Mild's label")

local mon = quilava()
local before = mon.stats.attack
eq(People.brew(mon, "ADAMANT", data), "changed", "Adamant brewed")
eq(mon.dvs.nature, "ADAMANT", "the nature changed")
eq(mon.stats.attack, math.floor(before * 11 / 10), "Attack recalculated x1.1")
eq(People.brew(mon, "ADAMANT", data), "same", "the nature it has: same")
eq(People.brew({ species = "EGG", isEgg = true }, "BOLD", data), "egg", "an egg: no tea")

-- ------------------------------------------------------------ the talks

-- A fake VM: showRaw records, yes/no and menus answer from a list, the
-- party list answers `pick`.
local function talk(fn, opts)
  local shown = {}
  local vm = { stringBuffer = "",
    specials = { selectPartyMon = function(_, done) done(opts.pick and 1 or nil, opts.pick) end } }
  function vm:showRaw(body) shown[#shown + 1] = (body:gsub("{STRBUF}", self.stringBuffer)) end
  function vm:setStringBuffer(v) self.stringBuffer = v end
  local paid, taken, opened = 0, 0, 0
  local env = {
    data = function() return data end,
    money = function() return opts.money or 10000 end,
    pay = function(n) paid = paid + n end,
    -- The brother is there only with CASUAL (phase 30): his caps count.
    count = function(id) return id == "BOTTLE_CAP" and (opts.caps or 0) or 0 end,
    -- (the talks with caps are the brother's; the others CASUAL off,
    -- so the prices are the full ones)
    -- With the Stat Scope (InfoUnlocks.lua) unless the talk says otherwise.
    save = function()
      return { gleamingOptions = { casual = opts.caps ~= nil or opts.casual == true },
        inventory = { STAT_SCOPE = (not opts.noScope) and 1 or nil } }
    end,
    take = function() taken = taken + 1 end,
    name = function(m) return m.nickname or "Quilava" end,
    shop = function(_, done) opened = opened + 1 done() end,
    editor = function(_, done) done(opts.edit) end,
  }
  local co = coroutine.create(fn)
  local answers, n = opts.answers or {}, 0
  local ok, req = coroutine.resume(co, vm, env)
  while ok and coroutine.status(co) == "suspended" do
    n = n + 1
    ok, req = coroutine.resume(co, answers[n])
  end
  if not ok then print("talk error: " .. tostring(req)) end
  return shown, paid, taken, opened
end
local T = People.TEXT
-- The ROM's lines, as stand-ins with their slots (RomLines reads the cache).
require("cart.runtime.RomLines").bind(nil, {
  [PLACE["CeladonMansionManagerScript.MonLooksDifferentText"]] = "Changed: {STRBUF}{DONE}",
  [PLACE["MrHyperScript.TextGotStronger"]] = "Trained:\v{STRBUF}{DONE}",
})

mon = quilava()
local shown, paid = talk(People.talkTea, { pick = mon, answers = { true, 3, 4 } })
eq(mon.dvs.nature, "JOLLY", "Speed row, fourth: Jolly")
eq(paid, 500, "a tea: ¥500")
eq(shown[#shown], "Changed: Quilava", "Celadon's last line (MonLooksDifferentText)")
shown, paid = talk(People.talkTea, { pick = mon, answers = { true, 3, 4 } })
eq(paid, 0, "its own nature: free")
eq(shown[#shown], T.teaSame:gsub("{STRBUF}", "Quilava"), "the on-the-house line")
shown, paid = talk(People.talkTea, { pick = mon, answers = { false } })
eq(paid, 0, "no: free")
eq(shown[#shown], T.teaBye, "no: the Lemonade line")
shown, paid = talk(People.talkTea, { pick = mon, answers = { true, 0 } })
eq(paid, 0, "B on the stat: free")
shown, paid = talk(People.talkTea, { pick = mon, answers = { true, 2, 0 } })
eq(paid, 0, "B on the nature: free")
eq(mon.dvs.nature, "JOLLY", "and unchanged")
shown, paid = talk(People.talkTea, { answers = { true } })
eq(paid, 0, "B on the party: free")
shown, paid = talk(People.talkTea, { pick = { species = "EGG", isEgg = true }, answers = { true } })
eq(shown[#shown], T.teaEgg, "an egg: the tea egg line")
eq(paid, 0, "an egg: free")
shown, paid = talk(People.talkTea, { pick = mon, money = 499, answers = { true } })
eq(shown[#shown], T.teaNoMoney, "¥499: not enough")
eq(paid, 0, "¥499: nothing taken")
-- The house's trainer's MINT TEA (gpicart, 2026-11-23): the same tea with
-- his own lines, and what happened answered.
do
  local own = { hello = "H {PRICE}", which = "W", egg = "E", noMoney = "M", same = "S {STRBUF}",
    serve = "SV", changed = "C {STRBUF}", bye = "B" }
  local function ownTalk(vm, env) return People.talkTea(vm, env, own) end
  local result
  local function capture(vm, env) result = ownTalk(vm, env) end
  mon = quilava()
  shown, paid = talk(capture, { pick = mon, answers = { true, 1, 2 } })
  eq(result, "changed", "the trainer's tea: changed")
  eq(paid, 500, "the trainer's tea: ¥500, the Flower Shop's price")
  eq(shown[1] .. "|" .. shown[2], "H 500|W", "his greeting with the price, his question")
  eq(shown[#shown - 1] .. "|" .. shown[#shown], "SV|C Quilava", "his own lines")
  shown, paid = talk(capture, { pick = mon, answers = { true, 1, 2 } })
  eq(result, "same", "its own nature: same")
  eq(paid, 0, "and free")
  shown = talk(capture, { pick = mon, answers = { false } })
  eq(result, "no", "no")
  eq(shown[#shown], "B", "his goodbye")
  talk(capture, { pick = { species = "EGG", isEgg = true }, answers = { true } })
  eq(result, "egg", "an egg")
  shown = talk(capture, { pick = mon, money = 1, answers = { true } })
  eq(result, "poor", "no money")
  eq(shown[#shown], "M", "his no-money line")
end

-- ------------------------------------------------------------ the clerk

local lists = People.lists()
local stones = lists[People.STONE_MART]
eq(#stones, 9, "nine stones")
local cord = false
for _, id in ipairs(stones) do if id:find("LINKING") or id:find("CORD") then cord = true end end
check(not cord, "no Linking Cord on the list")
eq(stones[8], "DUSK_STONE", "Dusk Stone")
eq(stones[9], "SHINY_STONE", "Shiny Stone")
eq(lists[People.CAP_MART][1], "BOTTLE_CAP", "the brother's list: the Bottle Cap")
eq(lists[People.CAP_MART][2], "ABILITY_CAP", "the brother's list: the Ability Capsule")
eq(lists[People.CAP_MART][3], "ABILITYPATCH", "the brother's list: the Ability Patch")
check(People.STONE_MART > 43 and People.CAP_MART > 43, "the cart's lists sit past Polished's 44 marts")

-- ------------------------------------------------------------ Hyper Training

mon = quilava({ hp = 40 })
local lost = mon.maxHp - mon.hp
eq(#People.untrained(mon), 5, "five stats below 15 (Attack is 15)")
check(People.trainRefusal(mon) == nil, "a cap can train it")
local spdBefore = mon.stats.specialDefense
local ok, keys = People.train(mon, data)
check(ok and #keys == 5, "one cap trains the five")
check(mon.dvs.hyperTrained.specialDefense and not mon.dvs.hyperTrained.attack, "the marks: not on the 15")
eq(mon.dvs.specialDefense, 0, "the stored DV stays")
check(mon.stats.specialDefense > spdBefore, "Sp.Def recalculated with 15")
eq(mon.maxHp - mon.hp, lost, "the HP lost stays lost")
eq(People.trainRefusal(mon), "maxed", "all six read 15: refused")
eq(People.trainRefusal({ species = "EGG", isEgg = true }), "egg", "an egg: refused")
local hpBefore = Stats.hiddenPowerType(mon.dvs)
eq(Stats.hiddenPowerType(mon.dvs), hpBefore, "Hidden Power unchanged")

mon = quilava()
local taken, opened
shown, _, taken = talk(People.talkHyper, { pick = mon, caps = 2, answers = { 2, 3 } })
eq(taken, 1, "TRAIN: one cap taken")
eq(shown[#shown - 2], "Trained:\vQuilava", "Mr. Hyper's line (TextGotStronger)")
eq(shown[#shown], T.hyperBye, "QUIT: goodbye")
shown, _, taken = talk(People.talkHyper, { pick = mon, caps = 2, answers = { 2, 0 } })
eq(taken, 0, "trained already: no cap taken")
check(shown[4] == T.hyperMaxed:gsub("{STRBUF}", "Quilava"), "trained already: the maxed line")
shown, _, taken = talk(People.talkHyper, { pick = mon, caps = 0, answers = { 2, 3 } })
eq(shown[3], T.hyperNoCaps, "no caps: the line")
shown, _, taken = talk(People.talkHyper, { pick = { species = "EGG", isEgg = true }, caps = 1, answers = { 2, 3 } })
eq(shown[4], T.hyperEgg, "an egg: the line")
eq(taken, 0, "an egg: no cap taken")
-- Without the Stat Scope (InfoUnlocks.lua) he will not train.
do
  local said, _, took = talk(People.talkHyper, { pick = quilava(), caps = 2, answers = { 2, 3 }, noScope = true })
  eq(said[3], T.hyperScope, "no Stat Scope: his refusal")
  eq(took, 0, "no Stat Scope: no cap taken")
  local opts = { pick = quilava(), edit = Stats.newEVs(), answers = { true }, noScope = true }
  local lines, charged = talk(People.talkEfficient, opts)
  eq(lines[#lines], T.effScope, "no Stat Scope: Mr. Efficient refuses")
  eq(charged, 0, "and charges nothing")
end
shown, _, _, opened = talk(People.talkHyper, { answers = { 1, 3 } })
eq(opened, 1, "BUY: the cap shop")
eq(shown[3], T.hyperMore, "then: anything else?")

-- ------------------------------------------------------------ the EV editor

local evs = Stats.newEVs()
for _ = 1, 100 do People.step(evs, "attack", 4, "modern") end
eq(evs.attack, 252, "Modern: 252 a stat")
for _ = 1, 100 do People.step(evs, "speed", 4, "modern") end
eq(evs.speed, 252, "a second 252")
for _ = 1, 100 do People.step(evs, "hp", 4, "modern") end
eq(evs.hp, 6, "the total stops at 510 (6 left)")
eq(Stats.evTotal(evs), 510, "510 in all")
People.step(evs, "hp", -4, "modern")
eq(evs.hp, 4, "down from 6 lands on the grid (4)")
People.step(evs, "hp", -4, "modern")
People.step(evs, "hp", -4, "modern")
eq(evs.hp, 0, "and stops at 0")
evs = Stats.newEVs()
for _, key in ipairs(Stats.ORDER) do
  for _ = 1, 100 do People.step(evs, key, 4, "classic") end
end
eq(Stats.evTotal(evs), 252 * 6, "Classic: 252 each, no total")
check(People.evLimits("off") == nil, "Off: no editor")
local per, all = People.evLimits("modern")
check(per == 252 and all == 510, "Modern's limits")
per, all = People.evLimits("classic")
check(per == 252 and all == nil, "Classic's limits")

mon = quilava()
local edit = Stats.newEVs()
edit.attack = 100
shown, paid = talk(People.talkEfficient, { pick = mon, edit = edit, answers = { true, true } })
eq(paid, 500, "a change confirmed: ¥500")
eq(mon.statExp.attack, 100, "the EVs written")
-- Phase 30, PR 2: with CASUAL the edit and the tea are half.
mon = quilava()
edit = Stats.newEVs()
edit.attack = 60
shown, paid = talk(People.talkEfficient, { pick = mon, edit = edit, answers = { true, true }, casual = true })
eq(paid, 200, "CASUAL: the edit at ¥200 (half of 500, down to ¥100)")
check(table.concat(shown, "|"):find("¥200", 1, true) ~= nil, "and his lines say ¥200")
check(mon.stats.attack == Stats.calc(data.pokemon.QUILAVA.baseStats, mon.dvs, 30, mon.statExp).attack,
  "the stats recalculated")
shown, paid = talk(People.talkEfficient, { pick = mon, edit = edit, answers = { true, false } })
eq(paid, 0, "the same EVs: free")
eq(shown[#shown], T.effNone, "the same EVs: no charge line")
local edit2 = People.evsOf(mon)
edit2.speed = 40
shown, paid = talk(People.talkEfficient, { pick = mon, edit = edit2, answers = { true, false } })
eq(paid, 0, "declined at the price: free")
eq(mon.statExp.speed, 0, "declined: unchanged")
shown, paid = talk(People.talkEfficient, { pick = mon, edit = nil, answers = { true } })
eq(paid, 0, "B in the editor: free")
shown, paid = talk(People.talkEfficient, { pick = mon, money = 10, answers = { true } })
eq(shown[#shown], T.effNoMoney, "no money: the line")
local settings = Stats.settings
Stats.settings = function() return { evs = "off" } end
shown, paid = talk(People.talkEfficient, { pick = mon, answers = {} })
eq(shown[1], T.effOff, "EVs Off: he does not edit")
Stats.settings = settings

-- The editor's keys, on a stub game.
local pressed = {}
local game = { data = data, input = { wasPressed = function(_, k) return pressed[k] end, isDown = function() return false end } }
mon = quilava()
local result = "unset"
local ed = EVEditor.new({ font = {} }, game, { mon = mon, mode = "modern", onDone = function(e) result = e end })
local function press(k) pressed = { [k] = true } ed:update() pressed = {} end
press("down")
eq(ed.cursor, 2, "down: Attack")
press("right"); press("right")
eq(ed.evs.attack, 8, "right twice: 8")
press("select")
eq(ed.evs.attack, 0, "SELECT: 0")
press("up"); press("up")
eq(ed.cursor, 6, "up past HP wraps to Speed")
press("a")
eq(result, nil, "A with nothing changed: nil")
result = "unset"
ed = EVEditor.new({ font = {} }, game, { mon = mon, mode = "modern", onDone = function(e) result = e end })
press("right")
press("a")
check(type(result) == "table" and result.hp == 4, "A with a change: the EVs")
eq(mon.statExp.hp, 0, "the editor writes nothing itself")

-- The draw list (extras plan, PR 1).
local view = { name = "Quilava", level = 30, evs = { hp = 4, attack = 252, defense = 0, speed = 252,
  specialAttack = 0, specialDefense = 2 }, stats = { hp = 90, attack = 99, defense = 70, speed = 100,
  specialAttack = 80, specialDefense = 70 }, base = { hp = 90, attack = 95, defense = 70, speed = 100,
  specialAttack = 80, specialDefense = 70 }, cursor = 2, mode = "modern" }
local list = EVEditor.layout(view)
local function find(pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
check(find(function(d) return d.tile == "X_EV" end) ~= nil, "the EV training tile")
check(find(function(d) return d.small == "Quilava" end) ~= nil, "the name in the bar")
check(find(function(d) return d.small == "Lv30" end) ~= nil, "the level in the bar")
check(find(function(d) return d.text == "Attack" end) ~= nil, "the stats' names in the game's font")
check(find(function(d) return d.small == "+4" end) ~= nil, "Attack's gain")
check(find(function(d) return d.small == "99" and d.colour and d.colour[2] > d.colour[1] end) ~= nil,
  "the changed stat in green")
check(find(function(d) return d.small == "510/510" end) ~= nil, "the total and /510")
-- The gain has a column of its own: clear of the hot row's right arrow and
-- of the stat, so "-35" and "117" never read as "-35117" (playtest).
do
  local SmallFont = require("cart.runtime.ui.SmallFont")
  local v = { name = "Quilava", level = 55, evs = { hp = 0, attack = 0, defense = 0, speed = 128,
    specialAttack = 0, specialDefense = 252 }, stats = { hp = 171, attack = 104, defense = 109, speed = 152,
    specialAttack = 196, specialDefense = 117 }, base = { hp = 171, attack = 104, defense = 109, speed = 134,
    specialAttack = 196, specialDefense = 152 }, cursor = 5, mode = "modern" }
  local l = EVEditor.layout(v)
  local function at(text) for _, d in ipairs(l) do if d.small == text then return d end end end
  local g, stat, ev = at("-35"), at("117"), at("252")
  local arrow
  for _, d in ipairs(l) do if d.glyph and d.y == g.y and d.x > ev.x then arrow = d end end
  check(g.x + SmallFont.width("-35") + 3 <= stat.x, "a gap between the loss and the stat")
  check(arrow and arrow.x + #arrow.glyph[1] + 2 <= g.x, "a gap between the EVs' arrow and the loss")
  check(ev.x - 6 >= 70 + 24, "the left arrow clear of the shorter bar")
  local up, speed = at("+18"), at("152")
  check(up.x + SmallFont.width("+18") + 3 <= speed.x, "a gap between the gain and the stat")
end
check(find(function(d) return d.small == "Left/Right: 4 EVs   SELECT: to 0" end) ~= nil, "the help")
local hot = find(function(d) return d.rect and d.rect[1] == 255 and d.rect[2] == 232 end)
check(hot and hot.y == 30 + 13, "the picked row is Attack's")
view.mode = "classic"
list = EVEditor.layout(view)
check(find(function(d) return d.small == "510/510" end) == nil and find(function(d) return d.small == "510" end) ~= nil,
  "no '/510' with Classic")

-- ------------------------------------------------------------ the objects

local maps = {
  GOLDENROD_FLOWER_SHOP = { objects = { { index = 1 }, { index = 2 }, { index = 3 } } },
  GOLDENROD_DEPT_STORE_4F = { objects = { { index = 1 } } },
  GOLDENROD_POKECOM_CENTER_1F = { objects = {} },
}
local scripts = {}
local sprites = { SPRITE_AROMA_LADY = { index = 83, palette = "PAL_OW_RED", paletteId = 0 } }
eq(People.install(maps, scripts, sprites), 2,
  "two people added (the brother and Mr. Efficient only with CASUAL, phase 30)")
for _, who in ipairs(People.ORDER) do check(scripts[People.SCRIPT_PREFIX .. who] ~= nil, who .. "'s script") end
eq(People.install(maps, scripts, sprites), 0, "and only once")
local tea = maps.GOLDENROD_FLOWER_SHOP.objects[4]
check(tea.x == 4 and tea.y == 1 and tea.sprite == "SPRITE_AROMA_LADY", "the Aroma Lady at (4,1)")
eq(tea.index, 4, "after the shop's three")
eq(tea.movement, 0x06, "standing down (Crystal's number)")
eq(tea.hours[1], -1, "always there")
eq(tea.spriteId, 83, "the sprite's index")
eq(scripts[tea.scriptKey][3].op, People.OP, "her script runs the talk")
eq(#maps.GOLDENROD_POKECOM_CENTER_1F.objects, 0, "none in the PokeCom Center's data")
-- Phase 30: the pair per load, with CASUAL only.
eq(People.casualObjects({}, "GOLDENROD_POKECOM_CENTER_1F", sprites), nil, "without CASUAL: nobody")
local pair = People.casualObjects({ gleamingOptions = { casual = true } }, "GOLDENROD_POKECOM_CENTER_1F", sprites)
eq(pair and #pair, 2, "with CASUAL: the two")
eq(pair and pair[1].scriptKey, People.SCRIPT_PREFIX .. "hyper", "the brother first")
eq(People.casualObjects({ gleamingOptions = { casual = true } }, "GOLDENROD_FLOWER_SHOP", sprites), nil,
  "nobody elsewhere")
local clerk = maps.GOLDENROD_DEPT_STORE_4F.objects[2]
check(clerk.x == 15 and clerk.y == 5, "the clerk behind the 4F counter at (15,5)")

print(("goldenrod people: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
