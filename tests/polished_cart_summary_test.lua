-- The summary (cart/runtime/ui/Summary.lua, ui/SummaryView.lua;
-- docs/dev/party-summary-plan.md, PR 2; first written for phase 5,
-- PRs 3 and 4) and the caught data (cart/runtime/CaughtData.lua).
--
-- Without LOVE: the draw list SummaryView.layout makes of a view for each
-- tab and the egg, and the helpers Summary.view uses (characteristic, met
-- line, IVs and EVs, experience bar) against the ROM.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Summary = require("cart.runtime.ui.Summary")
local SummaryView = require("cart.runtime.ui.SummaryView")
local MonCard = require("cart.runtime.ui.MonCard")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function view(page, extra)
  local v = {
    page = page, level = 30, nextLevel = 31, gender = "male", shiny = true,
    dex = 4, nickname = "Cyndaquil", speciesName = "Cyndaquil", ot = "Kris", id = 50360,
    types = { "FIRE" }, typeColours = { FIRE = { 240, 128, 48 } }, exp = 22000, expToNext = 2294, expPixels = 20,
    hp = 45, maxHp = 88,
    stats = { attack = 55, defense = 50, specialAttack = 70, specialDefense = 52, speed = 66 },
    natureUp = "attack", natureDown = "specialAttack", natureName = "ADAMANT",
    characteristic = "Likes to thrash about.", met = { time = "Morning", how = 5 }, metPlace = "New Bark Town",
    ivs = { hp = 31, attack = 31, defense = 12, specialAttack = 30, specialDefense = 19, speed = 7 },
    evs = { hp = 40, attack = 252, defense = 0, specialAttack = 6, specialDefense = 0, speed = 252 },
    hyper = { speed = true }, evMode = "modern", evTotal = 550,
    abilityName = "Flash Fire", abilityDesc = "Boosts Fire moves\nif hit by one.", abilitySlot = 3,
    itemName = "Leftovers", itemDesc = "Restores HP",
    moves = {
      { name = "Tackle", pp = 16, maxPp = 35, typeName = "NORMAL", category = "PHYSICAL", power = 40, accuracy = 100,
        desc = "A full-body charge." },
      { name = "Ember", pp = 16, maxPp = 25, typeName = "FIRE", category = "SPECIAL", power = 40, accuracy = 100 },
      { name = "Smokescreen", pp = 20, maxPp = 20, typeName = "NORMAL", category = "STATUS", power = 0,
        accuracy = 100 },
    },
  }
  for k, val in pairs(extra or {}) do v[k] = val end
  return v
end
local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local function has(list, text)
  return find(list, function(d) return d.small == text or d.text == text end) ~= nil
end

-- ------- the bar
local tabs = SummaryView.barLayout(1)
eq(#tabs, 3, "three tabs")
eq(tabs[2].open and tabs[2].w, SummaryView.OPEN_W, "the open one is wide")
eq(tabs[1].w, SummaryView.TAB_W, "the others narrow")
eq(tabs[3].x, tabs[2].x + SummaryView.OPEN_W + 2, "side by side")
local list = SummaryView.layout(view(0))
check(find(list, function(d) return d.tile == "S_INFO" and d.open end) ~= nil, "Info's tile open on Info")
check(has(list, "Cyndaquil") and has(list, "Lv30"), "the name and level at the bar's right")
check(find(list, function(d) return d.call == "icon" end) ~= nil, "the icon in the bar")

-- ------- Info
check(find(list, function(d) return d.call == "pic" end) ~= nil, "the picture")
check(find(list, function(d) return d.text == "Cyndaquil" end) ~= nil, "the nickname in the game's font")
check(find(list, function(d) return d.star end) ~= nil, "the shiny star")
check(has(list, "No.004"), "the number")
check(has(list, "Fire"), "the type's pill")
check(has(list, "Kris") and has(list, "50360"), "OT and ID")
check(has(list, "Adamant nature"), "the nature in mixed case")
local up = find(list, function(d) return d.small == "+Atk" end)
eq(up and up.colour, SummaryView.UP, "the raised stat in red")
check(has(list, "-Sp.Atk"), "the lowered one")
check(has(list, "Likes to thrash about."), "the characteristic")
check(has(list, "Met in the morning at Lv5,") and has(list, "New Bark Town."), "the met line in two lines")
check(has(list, "2294 to Lv31"), "what is left to the next level")
list = SummaryView.layout(view(0, { level = 100, natureUp = false, natureDown = false, shiny = false }))
check(find(list, function(d) return d.small and d.small:find("to Lv") end) == nil, "nothing to go at level 100")
check(find(list, function(d) return d.small and d.small:sub(1, 1) == "+" end) == nil, "a neutral nature moves nothing")
check(find(list, function(d) return d.star end) == nil, "no star")
list = SummaryView.layout(view(0, { statusKey = "PSN", pokerus = "infected", canEvolve = true }))
check(has(list, "PSN") and has(list, "PKRS"), "status and Pokérus badges on the picture")
check(find(list, function(d) return d.glyph == MonCard.EVOLVE end) ~= nil, "the can-evolve mark")
eq(SummaryView.metLines({ met = { time = "Day", how = "from Egg" }, metPlace = "Route 29" })[1], "Hatched in the day,",
  "a hatch")
eq(SummaryView.metLines({ met = { time = "Night", how = "by trade" } })[1], "Met in the night by trade.",
  "a trade, no place")
eq(#SummaryView.metLines({}), 0, "no caught data, no line")

-- ------- Stats
list = SummaryView.layout(view(1))
check(find(list, function(d) return d.tile == "S_STATS" and d.open end) ~= nil, "Stats' tile open")
check(has(list, "45/88"), "HP as hp/max")
local atkRow = find(list, function(d) return d.small == "55" end)
eq(atkRow and atkRow.colour, SummaryView.UP, "Attack raised by the nature")
local spa = find(list, function(d) return d.small == "70" end)
eq(spa and spa.colour, SummaryView.DOWN, "Sp.Atk lowered")
local speRow = find(list, function(d) return d.small == "7" end)
eq(speRow and speRow.colour, MonCard.COL.outline, "a Hyper Trained IV in orange")
local gold = find(list, function(d) return d.small == "31" end)
eq(gold and gold.colour, MonCard.COL.gold, "a 31 in gold")
check(has(list, "EV total 550/510"), "the EV total, Modern")
check(has(list, "Flash Fire") and has(list, "Hidden"), "the ability and the Hidden pill")
check(has(list, "Leftovers") and has(list, "Restores HP"), "the item and its description")
list = SummaryView.layout(view(1, { abilitySlot = 1, itemName = false, evMode = "classic" }))
check(not has(list, "Hidden"), "no pill for slot 1")
check(has(list, "No item"), "No item")
check(has(list, "EV total 550"), "Classic: no /510")
list = SummaryView.layout(view(1, { evMode = "off" }))
check(has(list, "--") and find(list, function(d) return d.small and d.small:find("EV total") end) == nil,
  "EV gain off: -- and no total")

-- ------- Moves
list = SummaryView.layout(view(2))
check(has(list, "Tackle") and has(list, "PP 16/35"), "a move's name and PP")
check(has(list, "Physical") and has(list, "Pow 40  Acc 100"), "its category, power and accuracy")
check(has(list, "Pow ---  Acc 100"), "no power: ---")
check(has(list, "-"), "an empty slot")
check(find(list, function(d) return d.rect == MonCard.COL.picked end) == nil, "no highlight before A")
check(has(list, "A full-body charge."), "the first move's description in the footer")
check(not has(list, SummaryView.LABELS.swap), "no A Swap before A")
list = SummaryView.layout(view(2, { moveInfo = { index = 1, swap = 0 } }))
local lit = find(list, function(d) return d.rect == MonCard.COL.picked end)
eq(lit and lit.y, SummaryView.MOVE_Y + SummaryView.MOVE_H, "the cursor on the second move")
local swap = find(list, function(d) return d.outline end)
eq(swap and swap.y, SummaryView.MOVE_Y, "the move picked to swap outlined")
check(has(list, SummaryView.LABELS.swap), "A Swap")
list = SummaryView.layout(view(2, { moveInfo = { index = 0 }, inBattle = true }))
check(not has(list, SummaryView.LABELS.swap), "no swap in battle")
check(find(list, function(d) return d.mark end) == nil, "no mark on a move without one")
-- EFFECTIVENESS in battle: the name in the mark's colour, the arrows after it.
local BattleCards = require("cart.runtime.ui.BattleCards")
local function marked(name, mark, colour)
  local v = view(2, { inBattle = true })
  v.moves[1].name, v.moves[1].mark, v.moves[1].markColour = name, mark, colour
  local l = SummaryView.layout(v)
  return find(l, function(d) return d.text == name end), find(l, function(d) return d.mark end)
end
local nameDraw, markDraw = marked("Tackle", "▲▲", "up")
eq(nameDraw and nameDraw.ink, BattleCards.MARK_COL.up, "a super effective move's name in green")
eq(markDraw and markDraw.mark, "▲▲", "its arrows")
eq(markDraw and markDraw.x, nameDraw.x + BattleCards.measure("Tackle") + 3, "right after the name")
eq(markDraw and markDraw.colour, "up", "in the same colour")
nameDraw = marked("Tackle", "×", "none")
eq(nameDraw and nameDraw.ink, BattleCards.MARK_COL.none, "no effect: grey")
nameDraw, markDraw = marked("Dazzling Gleam", "▼▼", "down")
eq(nameDraw and nameDraw.ink, BattleCards.MARK_COL.down, "a resisted move's name in red")
check(markDraw and markDraw.y > nameDraw.y + 8, "a long name: the arrows on the second line")
check(markDraw and markDraw.x + BattleCards.markWidth("▼▼") < SummaryView.RIGHT - SmallFont.width("Pow 40  Acc 100"),
  "before the power")
eq(BattleCards.markWidth("▲▲"), 7, "two arrows: 7 px")

-- ------- the egg
list = SummaryView.layout(view(0, { egg = true, eggStatus = "It's making sounds\ninside." }))
check(find(list, function(d) return d.tile end) == nil, "no tabs for an egg")
check(has(list, "Egg") and has(list, "?????"), "Egg, OT and ID unknown")
check(has(list, "It's making sounds inside."), "the hatch line")
local pic = find(list, function(d) return d.call == "pic" end)
check(pic and pic.egg, "the egg's picture")

-- ------- the view's types
eq(#Summary.typeList({ "FIRE", "FIRE" }), 1, "a single type listed twice is one")
eq(#Summary.typeList({ "BUG", "FLYING" }), 2, "two types")
check(SmallFont.width("Sp.Atk") > 0, "the small font has the stat names")

local function dvs(hp, atk, def, spe, sat, sdf)
  return { hp = hp, attack = atk, defense = def, speed = spe, specialAttack = sat, specialDefense = sdf }
end
eq(Summary.characteristic(dvs(10, 10, 10, 10, 10, 10)), 6, "a tie goes to Attack (Likes to thrash about)")
eq(Summary.characteristic(dvs(2, 12, 4, 14, 13, 3)), 29, "the ROM run's Cyndaquil: Speed 14 (Quick to flee)")
eq(Summary.characteristic(dvs(15, 5, 5, 15, 5, 5)), 1, "HP beats a later tie (Takes plenty of siestas)")
eq(Summary.characteristic(dvs(1, 1, 1, 1, 8, 1)), 17, "the ROM run's Sentret: Sp.Atk 8 (Thoroughly cunning)")
eq(Summary.characteristic(dvs(0, 0, 0, 0, 0, 0)), 6, "all zero: Attack, 1 % 5")

-- The met line
local met, place = Summary.metLine({ time = 1, level = 5, location = 1 }, "New Bark Town")
eq(met.time, "Morning", "time 1 is Morning")
eq(met.how, 5, "the level")
eq(place, "New Bark Town", "the landmark")
met = Summary.metLine({ time = 0, level = 255, location = 2 }, "Route 29")
eq(met.time, "Evening", "time 0 is Evening")
eq(met.how, "from Egg", "level 255 is a hatch")
met, place = Summary.metLine({ time = 3, level = 0, location = 0 }, "Somewhere")
eq(met.time .. " " .. met.how, "Night by trade", "level 0 is a trade")
eq(place, nil, "landmark 0 prints nothing")
place = select(2, Summary.metLine({ time = 2, level = 9, location = 255 }))
eq(place, "Event Pokémon", "LANDMARK_EVENT")
eq(Summary.metLine(nil), nil, "no caught data, no line")


-- The values from a mon.
local Stats = {
  DEFAULT_SETTINGS = { evs = "modern" },
  settings = function() return { evs = "modern", perfectStats = false } end,
  view = function(d) return d end,
  evView = function(e) return e or {} end,
}
local v = {}
Summary.ivevView(v, Stats, { dvs = { hp = 15, attack = 0, defense = 8, speed = 3, specialAttack = 15,
  specialDefense = 14, hyperTrained = { speed = true } }, statExp = { hp = 10, attack = 20 } })
eq(v.ivs.hp, 31, "DV 15 is 31")
eq(v.ivs.attack, 1, "DV 0 is 1")
eq(v.ivs.speed, 31, "a trained stat shows its maximum, 31")
eq(v.hyper.speed, true, "and is marked")
eq(v.evTotal, 30, "the total")
Stats.settings = function() return { evs = "off", perfectStats = true } end
v = {}
Summary.ivevView(v, Stats, { dvs = { attack = 0, hyperTrained = { speed = true } } })
eq(v.ivs.attack, 31, "PERFECT STATS: every DV reads 15")
eq(v.ivs.speed, 31, "a trained stat too, with its mark")
eq(v.hyper.speed, true, "marked")
eq(v.evMode, "off", "the EV mode")


-- ------- caught data
local CaughtData = require("cart.runtime.CaughtData")
local c = CaughtData.of({ caughtTime = 2, caughtLevel = 7, caughtLocation = 0x7e })
eq(c.time .. "/" .. c.level .. "/" .. c.location .. "/" .. c.ball, "2/7/0/POKE_BALL", "Crystal's bytes, a gift")
c = CaughtData.of({ caughtTime = 1, caughtLevel = 3, caughtLocation = 0x7f, caughtBall = "GREAT_BALL" })
eq(c.location .. "/" .. c.ball, "255/GREAT_BALL", "Crystal's event landmark, the ball kept")
eq(CaughtData.of({ level = 5 }), nil, "no caught data at all")
local own = { time = 0, level = 5, location = 4, ball = "LURE_BALL" }
eq(CaughtData.of({ caught = own, caughtLevel = 9 }), own, "Polished's own record first")
eq(CaughtData.landmarkIndex("ROUTE_29", { landmarks = { ROUTE_29 = { index = 2 } } }), 2, "a landmark by id")
eq(CaughtData.landmarkIndex(131), 131, "an index above $7f is kept")

-- ------- helpers
eq(Summary.statusIndex("poison"), 1, "poison is 1")
eq(Summary.statusIndex("toxic"), 7, "toxic is 7")
eq(Summary.statusIndex("sleep"), 3, "sleep is 3")
eq(Summary.statusIndex(nil), 0, "none is 0")
eq(Summary.expPixels(22000, 21760, 24294), 6, "CalcExpBar's fill")
eq(Summary.expPixels(24294, 21760, 24294), 56, "full at the next level")

-- Hidden Power's type on the Stats tab: the label and the type's pill,
-- "???" before the Type Prism; nothing when the view has no type.
do
  local hp = SummaryView.layout(view(SummaryView.STATS, { hiddenPower = "FIRE" }))
  check(has(hp, SummaryView.LABELS.hiddenPower), "the Hidden Power label on Stats")
  local pill = find(hp, function(d) return d.small == "Fire" and d.y and d.y > 80 end)
  check(pill ~= nil, "its type's pill")
  local hidden = SummaryView.layout(view(SummaryView.STATS, { hiddenPower = "UNKNOWN_T" }))
  check(has(hidden, "???"), "??? without the Type Prism")
  check(not has(SummaryView.layout(view(SummaryView.STATS)), SummaryView.LABELS.hiddenPower), "no type, no line")
  -- The longest type's pill ends before a full "EV total 510/510".
  for _, t in ipairs({ "ELECTRIC", "FIGHTING", "PSYCHIC", "UNKNOWN_T" }) do
    local out = SummaryView.layout(view(SummaryView.STATS, { hiddenPower = t, evTotal = 510 }))
    local name = MonCard.typeName(t)
    local label = find(out, function(d) return d.small == name and d.y and d.y > 80 end)
    local total = find(out, function(d) return d.small == "EV total 510/510" end)
    check(label and total and label.x + SmallFont.width(name) + 4 + 2 <= total.x,
      "the " .. name .. " pill clears the EV total")
  end
  check(not has(SummaryView.layout(view(SummaryView.INFO, { hiddenPower = "FIRE" })), SummaryView.LABELS.hiddenPower),
    "only on the Stats tab")
end

-- The met place: the landmark's name, or a place of the cart's own (Trial
-- Isle's prizes keep Vermilion City's landmark).
do
  local lm = { order = { "SPECIAL_MAP", "VERMILION_CITY" },
    landmarks = { VERMILION_CITY = { name = "Vermilion\nCity" } } }
  eq(Summary.placeName({ location = 1 }, lm), "Vermilion City", "met at the landmark")
  eq(Summary.placeName({ location = 1, place = "Trial Isle" }, lm), "Trial Isle", "a prize is met at Trial Isle")
  eq(Summary.placeName(nil, lm), nil, "no caught data, no place")
end

-- START's hint at the foot's right on every tab, the foot's other text
-- before it; the move cursor's "A Swap" takes its place.
do
  local hintText = SummaryView.LABELS.dex
  for _, page in ipairs({ SummaryView.INFO, SummaryView.STATS, SummaryView.MOVES }) do
    check(not has(SummaryView.layout(view(page)), hintText), "no hint without view.dexHint, tab " .. page)
    local out = SummaryView.layout(view(page, { dexHint = true }))
    local hint = find(out, function(d) return d.small == hintText end)
    check(hint and hint.x + SmallFont.width(hintText) == SummaryView.RIGHT and hint.y == 131,
      "the hint at the foot's right, tab " .. page)
    for _, d in ipairs(out) do
      if d ~= hint and d.small and d.y == 131 then
        check(d.x + SmallFont.width(d.small) < SummaryView.HINT_X, "'" .. d.small .. "' stops before the hint")
      end
    end
  end
  local exp = find(SummaryView.layout(view(SummaryView.INFO, { dexHint = true, expToNext = 99999, nextLevel = 100 })),
    function(d) return d.small == "99999 to Lv100" end)
  check(exp and exp.x > 6 + SummaryView.HINT_BAR_W, "the longest exp line clears the shorter bar")
  local swapping = SummaryView.layout(view(SummaryView.MOVES, { dexHint = true, moveInfo = { index = 0 } }))
  check(has(swapping, SummaryView.LABELS.swap) and not has(swapping, hintText), "A Swap replaces the hint")
end

-- When START opens the Pokédex, and what it opens.
do
  local game = { save = { pokedexReceived = true }, stack = { states = {} } }
  check(Summary.canOpenDex(game, { species = "QUILAVA" }), "a mon, the Pokédex, out of battle")
  check(not Summary.canOpenDex(game, { species = "EGG" }), "not an egg")
  check(not Summary.canOpenDex(game, { species = "TOGEPI", isEgg = true }), "not an egg (isEgg)")
  check(not Summary.canOpenDex({ save = {}, stack = { states = {} } }, { species = "QUILAVA" }),
    "not before the Pokédex")
  check(not Summary.canOpenDex({ save = { pokedexReceived = true }, stack = { states = { { battle = {} } } } },
    { species = "QUILAVA" }), "not in battle")
  local closed = function() end
  local opts = Summary.dexOptions({ species = "QUILAVA" }, closed)
  eq(opts.pinned.species, "QUILAVA", "the species")
  eq(opts.pinned.page, "moves", "on Moves")
  eq(opts.onClose, closed, "B's way back")
end

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
