-- START on the battle menu (cart/runtime/battle/InfoPanel.lua): what it says,
-- when it opens and closes, and its drawing on the cart's cards
-- (ui/InfoCards.lua) and on Papermon's (compat/PapermonInfo.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local Info = require("cart.runtime.battle.InfoPanel")
local Abilities = require("cart.runtime.battle.Abilities")
local Cards = require("cart.runtime.ui.InfoCards")
local BattleCards = require("cart.runtime.ui.BattleCards")
local Paper = require("cart.runtime.compat.PapermonInfo")
local Papermon = require("cart.runtime.compat.Papermon")

local function battleOf()
  local b = {
    player = { species = "VAPOREON", gender = "male", volatile = { ability = "WATER_ABSORB" } },
    enemy = { species = "MOLTRES", volatile = { ability = "PRESSURE" } },
    stages = { player = { attack = 0, speed = -1, defense = 1 }, enemy = {} },
    screens = { player = {}, enemy = {} }, spikes = {}, weatherTurns = 0,
  }
  function b.volatile(_, mon) return mon.volatile end
  return b
end

-- ------------------------------------------------------------ what it says

local function said(list)
  local out = {}
  for _, e in ipairs(list) do out[#out + 1] = Cards.effectPill(e).text end
  return table.concat(out, ",")
end

local b = battleOf()
local stats = Info.stats(b.stages.player)
eq(#stats, 2, "only the changed stats")
eq(Cards.statPill(stats[1]).text .. Cards.statPill(stats[2]).text, "Def+1Spe-1", "with their sign")
eq(#Info.stats(nil), 0, "none without stages")
eq(said(Info.effects(b, "enemy")), "", "no effects")
b.enemy.volatile.confuseCount, b.enemy.volatile.perish, b.enemy.volatile.wrapCount = 3, 2, 0
b.enemy.volatile.leechSeed = true
eq(said(Info.effects(b, "enemy")), "Confused,Leech Seed,Perish 2", "Perish says its turns, confusion does not")
b.screens.player.reflect, b.screens.player.safeguard = 5, 0
b.enemy.volatile.trapsTarget = true
b.cartHazards = { player = { spikes = 1, toxic = 2 }, enemy = { spikes = 0, toxic = 0 } }
eq(said(Info.effects(b, "player")), "Can't escape,Reflect 5,Spikes,Toxic Spikes x2", "the side's, and its layers")
b.cartHazards, b.spikes.enemy = nil, true
eq(said(Info.effects(b, "enemy")):match("Spikes$"), "Spikes", "the engine's own Spikes")

eq((Info.ability(b, "player")), "Water Absorb", "the player's ability")
local name, known = Info.ability(b, "enemy")
eq(name, nil, "the foe's is not said")
eq(known, false, "until it shows")
Abilities.show(b.enemy, "PRESSURE")
eq((Info.ability(b, "enemy")), "Pressure", "then it is")
b.enemy.volatile.ability = "SWIFT_SWIM"
eq((Info.ability(b, "enemy")), nil, "and another one it got is not known")
b.enemy.volatile.ability = "NO_ABILITY"
name, known = Info.ability(b, "enemy")
eq(known and name == nil, true, "none")

eq(table.concat(Info.lines(Info.field(b)), "|"), "No weather.", "no weather")
b.weather, b.weatherTurns = "rain", 1
eq(table.concat(Info.lines(Info.field(b)), "|"), "Rain:|1 more turn.", "one turn")
b.weatherTurns = 255
eq(table.concat(Info.lines(Info.field(b)), "|"), "Rain:|It does not end.", "the map's own weather")
b.weatherTurns, b.trickRoom = 4, 2
local lines = Info.lines(Info.field(b))
eq(table.concat(lines, "|"), "Rain: 4 left|Trick Room: 2 left", "with Trick Room")
for id in pairs(require("cart.runtime.ui.Hud").WEATHER) do
  eq(Info.WEATHER[id] ~= nil, true, id .. " has a name")
end

-- ------------------------------------------------------------ open and close

local pressed, updates, seen = nil, 0, nil
local input = { wasPressed = function(_, key) return key == pressed end, isDown = function() return false end }
local state = { phase = "menu", battle = b, game = { input = input }, name = function(_, mon) return mon.species end }
local function update(self)
  updates = updates + 1
  seen = self.game.input:wasPressed(pressed)
  return "engine"
end
local function press(key) pressed = key return Info.update(update, state, 1) end

eq(press("a"), "engine", "closed, the menu runs")
press("start")
eq(Info.isOpen(state), true, "START opens it")
eq(updates, 1, "without the menu seeing the key")
press("right")
eq(updates .. tostring(seen), "2false", "open, the screen goes on with no key")
eq(state.game.input, input, "and the input is put back")
eq(Info.hint(state), false, "no hint while it is open")
for _, key in ipairs({ "start", "b", "a" }) do
  state.cartInfoOpen = true
  press(key)
  eq(Info.isOpen(state), false, key .. " closes it")
end
eq(updates, 2, "and the menu does not see that key either")
state.cartInfoOpen, pressed = true, nil
eq(pcall(Info.update, function() error("x") end, state), false, "an error goes on")
eq(state.game.input, input, "with the input back")
state.phase = "moves"
eq(press(nil), "engine", "off the menu, the engine runs")
eq(Info.isOpen(state), false, "and it is closed")

local function ready(field, value)
  state.phase, field = "menu", field or "none"
  local was = state[field]
  state[field] = value
  local ok = Info.ready(state)
  state[field] = was
  return ok
end
eq(ready(), true, "the menu at rest")
eq(ready("tutorial", true), false, "not in the tutorial")
eq(ready("contest", true), false, "not in the Bug Contest")
eq(ready("message", "No last item."), false, "not under a message")
eq(ready("phase", "moves"), false, "not on the move list")
eq(ready("slideFrame", 0), true, "with no slide")
eq(ready("cartSlideFrames", 9), false, "not during the intro's slide")
Info.state.veto = function() return true end
eq(Info.ready(state), false, "not where nothing draws it")
Info.state.veto = nil

-- ------------------------------------------------------------ the cards

local function boxes(list, x, y, w, h, label)
  local ok = true
  for _, d in ipairs(list) do
    if d.pill and (d.x < x or d.y < y or d.x + d.w > x + w or d.y + d.h > y + h) then ok = d.pill end
  end
  eq(ok, true, label)
end
local function texts(list)
  local out = {}
  for _, d in ipairs(list) do out[#out + 1] = d.pill or d.ability end
  return table.concat(out, ",")
end

local full = { name = "MOLTRES", ability = nil, known = false, stats = {}, effects = {} }
eq(texts(Cards.card({}, full, 0, 0, 152, true)), "Ability ?", "a foe's ability is a question mark")
for _, s in ipairs(Info.STATS) do full.stats[#full.stats + 1] = { label = s[2], stage = -6 } end
local list = Cards.card({}, full, 0, 0, 152, true)
eq(select(2, texts(list):gsub("%-6", "")), 7, "seven stats fit")
boxes(list, 1, 12, 150, Cards.H - 13, "inside the card")
for _, e in ipairs(Info.VOLATILES) do full.effects[#full.effects + 1] = e end
list = Cards.card({}, full, 0, 0, 152, true)
boxes(list, 1, 12, 150, Cards.H - 13, "so do every effect's")
local left = 0
for _, e in ipairs(Info.VOLATILES) do if texts(list):find(e.text, 1, true) then left = left + 1 end end
eq(texts(list):match("%+(%d+)$"), tostring(#Info.VOLATILES - left), "the last pill counts the ones left out")

local model = Info.model(state)
list = Cards.screen(model, 160)
eq(list[1].w .. "x" .. list[1].h, "160x144", "in 2D it covers the screen")
local bottom = 0
for _, d in ipairs(list) do bottom = math.max(bottom, d.y + (d.h or 8)) end
eq(bottom <= 144, true, "and no more")
for _, line in ipairs(lines) do eq(#line * 8 + 8 <= 156, true, line .. " fits the box") end
local L = Papermon.layout(320, 240)
list = Cards.beside(model, L)
for _, d in ipairs(list) do
  local w = d.w or 0
  if d.x < 0 or d.x + w > 320 or d.y + (d.h or 0) > 240 then eq(d.small or "rect", nil, "outside a 4:3 window") end
end
eq(L.enemy.y + BattleCards.ENEMY_H + 3 + Cards.H < L.player.y, true, "the two cards apart in 4:3")

-- ------------------------------------------------------------ on Papermon's cards

local plain = Paper.layout({ stats = {}, effects = {} })
local tall = Paper.layout(full)
eq(plain.h < Paper.layout(model.player).h, true, "the plate grows with its rows")
eq(#tall.stats, 2, "seven stats in two rows")
for _, rows in ipairs({ tall.stats, tall.effects }) do
  for _, row in ipairs(rows) do
    local last = row[#row]
    eq(last.x + last.w <= Paper.W - 36, true, "a row inside its plate")
  end
end
local st = Papermon.state
local Classic = require("cart.runtime.compat.PapermonClassic")
st.attached, Classic.state.tools = true, nil
Papermon.on = function() return false end
eq(Papermon.noInfo(), true, "no panel on its cards without its tools")
Classic.state.tools = {}
eq(Papermon.noInfo(), false, "with them, yes")
Classic.state.tools, st.attached = nil, false
eq(Papermon.noInfo(), false, "nor a veto without Papermon")

print(("%d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
