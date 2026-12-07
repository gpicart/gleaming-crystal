-- The Pokegear radio card's dial (docs/dev/pokegear-map-radio-plan.md,
-- PR 2): ui/RadioDial.lua without LOVE.  The real run is
-- cart/tests/drivers/pokegear.lua, radio.lua and news.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local RadioDial = require("cart.runtime.ui.RadioDial")
local AgendaIcons = require("cart.runtime.ui.AgendaIcons")
local Graphics = require("src.polished.Graphics")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Johto by day: the engine's rows (some without a station) and the cart's.
local johto = {
  { knob = 16, frequency = "04.5", station = "OAKS_POKEMON_TALK", name = "Oak's PKMN Talk" },
  { knob = 28, frequency = "07.5", station = "POKEMON_MUSIC", name = "Pokémon Music" },
  { knob = 32, frequency = "08.5", station = "LUCKY_CHANNEL", name = "Lucky Channel" },
  { knob = 40, frequency = "10.5", station = "BUENAS_PASSWORD", name = "Buena's Password" },
  { knob = 52, frequency = "13.5", station = nil },
  { knob = 64, frequency = "16.5", station = nil },
  { knob = 80, frequency = "20.5", station = nil },
  { knob = 44, frequency = "11.5", station = "GLEAMING_CHILL", name = "CHILL CHANNEL", cart = "chill" },
  { knob = 56, frequency = "14.5", station = "GLEAMING_BATTLE", name = "BATTLE CHANNEL", cart = "battle" },
  { knob = 68, frequency = "17.5", station = "GLEAMING_NEWS", name = "GLEAMING NEWS", cart = "news" },
}

-- step
eq(#RadioDial.heard(johto), 7, "seven stations heard")
eq(RadioDial.step(johto, 16, 1), 28, "up from 4.5: 7.5")
eq(RadioDial.step(johto, 40, 1), 44, "up from 10.5: the cart's 11.5")
eq(RadioDial.step(johto, 28, -1), 16, "down from 7.5: 4.5")
eq(RadioDial.step(johto, 68, 1), 68, "past the last: the needle stops")
eq(RadioDial.step(johto, 16, -1), 0, "down from the first: OFF (gpicart's playtest)")
eq(RadioDial.step(johto, 0, -1), 0, "down from OFF: stays off")
eq(RadioDial.step(johto, 0, 1), 16, "up from OFF: the first")
eq(RadioDial.step(johto, 50, -1), 44, "down from dead air: the one below")
eq(RadioDial.step(johto, 50, 1), 56, "up from dead air: the one above")
eq(RadioDial.step({ johto[1] }, 16, 1), 16, "one station: nowhere to go")
eq(RadioDial.step({}, 30, 1), 30, "none: up, the knob stays")
eq(RadioDial.step({}, 30, -1), 0, "none: down turns it off")

-- snap
eq(RadioDial.snap(johto, 32), 32, "on a station: stays")
eq(RadioDial.snap(johto, 0), 0, "OFF stays off when the card opens")
eq(RadioDial.snap(johto, 4), 16, "from dead air low on the dial: the nearest")
local offView = RadioDial.view(johto, 0)
check(offView.off and offView.block == nil, "OFF: no station block")
eq(offView.needle, RadioDial.x(0), "OFF: the needle at the scale's start")
check(not RadioDial.view(johto, 16).off, "on a station: not off")
eq(RadioDial.snap(johto, 50), 44, "13.5 is silent: 11.5 and 14.5 as near, the lower")
eq(RadioDial.snap(johto, 78), 68, "from 20.0: the news")
eq(RadioDial.snap({ johto[5] }, 30), nil, "no station: nothing")

-- view
local v = RadioDial.view(johto, 32)
eq(#v.dots, 7, "a dot a station")
eq(v.dots[1].x, RadioDial.x(16), "the first dot at 4.5")
local tuned = 0
for _, d in ipairs(v.dots) do if d.tuned then tuned = tuned + 1 end end
eq(tuned, 1, "one tuned")
eq(v.needle, RadioDial.x(32), "the needle on 8.5")
eq(v.block.name, "Lucky Channel", "its name")
eq(v.block.icon, "clover", "its icon")
eq(v.block.who, "Reed", "who is on (Polished's _LC_Text1)")
eq(v.block.fm, "FM 8.5", "the frequency without its 0")
eq(v.block.place, "3 of 7 here", "its place")
eq(RadioDial.view(johto, 44).block.who, "Calm themes", "the cart's station")
eq(RadioDial.view(johto, 44, "Song X").block.who, "Song X", "a who given")
v = RadioDial.view(johto, 50)
eq(v.needle, nil, "dead air: no needle")
eq(v.block, nil, "and no block")
v = RadioDial.view({ { knob = 74, frequency = "19.0", station = "MOD_FM", name = "Mod FM" } }, 74)
eq(v.dots[1].icon, nil, "a mod's station: a grey dot")
eq(v.block.icon, RadioDial.DEFAULT.icon, "and the default icon")
eq(RadioDial.view({}, 0).block, nil, "nothing heard: No signal")

-- the scale
eq(RadioDial.x(0), 16, "0.5 at x 16")
check(RadioDial.x(80) <= RadioDial.LINE_X1, "20.5 on the line")
check(RadioDial.x(2) >= RadioDial.LINE_X0, "and the first tick")

-- the table
for id in pairs(Graphics.POKEGEAR_STATIONS) do check(RadioDial.STATIONS[id] ~= nil, id .. ": in the table") end
for id, e in pairs(RadioDial.STATIONS) do
  check(AgendaIcons.known(e.icon), id .. ": a drawn icon (" .. e.icon .. ")")
  check(SmallFont.width(e.who) <= RadioDial.RIGHT - RadioDial.TEXT_X, id .. ": the line fits")
  for y, row in ipairs(AgendaIcons.ART[e.icon]) do
    if #row ~= 8 then check(false, e.icon .. " row " .. y .. " is eight wide") end
  end
end

print(("polished_cart_radiodial_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
