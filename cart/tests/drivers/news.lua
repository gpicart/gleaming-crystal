-- Phase 22, PR 6: the news station in the running game
-- (docs/dev/phase22-plan.md, cart/runtime/radio/News.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/news.lua
--
--   1. The knob on 17.5: GLEAMING NEWS, Oak's talk's song, the day's news
--      in the card's box: the day, the outbreak (now told: the AGENDA shows
--      it), the weather, the alpha, the wanderer; the pages turn and repeat.
--   2. A challenger waiting (after Red) is told; the playlist station on
--      11.5 still works after the news; dead air stops the news.
--
-- Stand-ins, all logged: the party, the Pokegear's cards, the visited
-- routes, the badges, Red beaten, the warp.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Music = require("src.core.Music")

local function shot(game, label) L.U.still(game, L.out .. "/news-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("news")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Screens = require("src.ui.Screens")
  local News = cartModule(game, "radio.News")
  local Stations = cartModule(game, "radio.Stations")
  local Outbreaks = cartModule(game, "Outbreaks")
  local Visited = cartModule(game, "Visited")
  save.party = { Mon.new(data, "TOTODILE", 40) }
  save.pokegearFlags = { map = true, phone = true, radio = true }
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true }
  save.gleamingDaily = nil
  for _, m in ipairs({ "ROUTE_29", "ROUTE_30", "ROUTE_31", "ROUTE_32", "ROUTE_33", "ROUTE_34", "ROUTE_35", "ROUTE_36" }) do
    Visited.note(save, m)
  end
  L.say("stand-in: every Pokegear card, three badges, Routes 29 to 36 visited")
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  L.U.wait(80)
  Outbreaks.record(save).told = nil

  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "radio")
  L.check(gear:card().id == "radio", "the radio card")
  local function tuneTo(knob)
    gear.tuningKnob = knob - 2
    L.U.tap(game, "up"); L.U.wait(20)
    L.check(gear.tuningKnob == knob, "the knob on %d", knob)
  end
  local function view()
    gear:drawPanel()
    return gear.polishedView and gear.polishedView.radio or {}
  end

  -- ------------------------------------------------ 1: the news
  tuneTo(News.ROW.knob)
  local v = view()
  L.check(v.name == "GLEAMING NEWS", "the card's name (%s)", tostring(v.name))
  L.check(News.state.on, "the news is on")
  L.check(Music.current() == News.SONG, "Oak's talk's song (%s)", tostring(Music.current()))
  local pages = {}
  for i, p in ipairs(News.state.pages) do pages[i] = p[1] .. " " .. p[2] end
  L.say("the news: %s", table.concat(pages, " | "))
  L.check(v.top == "GLEAMING NEWS!", "the first page (%s / %s)", tostring(v.top), tostring(v.bottom))
  local text = table.concat(pages, " | ")
  local o = Outbreaks.today(save)
  if o then
    L.check(text:find("swarm", 1, true), "the outbreak")
    L.check(Outbreaks.record(save).told == o.day, "the outbreak is now told")
  end
  L.check(text:find("today on", 1, true), "the weather")
  L.check(text:find("An alpha was seen", 1, true), "the alpha")
  L.check(text:find("A trainer waits on", 1, true), "the wanderer")
  L.check(not text:find("challenger", 1, true), "no challenger before Red")
  shot(game, "1-first")
  L.U.wait(News.FRAMES + 5)
  v = view()
  L.check(News.state.page == 2 and v.top == News.state.pages[2][1], "the next page (%s)", tostring(v.top))
  gear.polishedSig = nil
  L.U.wait(4)
  shot(game, "2-next")

  -- ------------------------------------------------ 2: the challenger, the dial
  tuneTo(44)
  L.check(not News.state.on and Stations.state.on, "the chill station after the news")
  save.gleamingRedBeaten = true
  L.say("stand-in: Red beaten")
  tuneTo(News.ROW.knob)
  L.check(not Stations.state.on and News.state.on, "the news again, the playlist off")
  text = ""
  for _, p in ipairs(News.state.pages) do text = text .. p[1] .. " " .. p[2] .. " | " end
  L.check(text:find("A challenger waits", 1, true), "the challenger told")
  -- Up and down only land on stations now (pokegear-map-radio-plan.md):
  -- dead air is set by hand.
  gear.tuningKnob = News.ROW.knob + 2
  gear:tuneRadio()
  L.U.wait(20)
  L.check(not News.state.on, "dead air: the news off")
  L.gearClose(game, gear, 20)
  if game.stack:top() == gear then game.stack:pop() end

  L.pass("the news station: 17.5, the day's news in the box, the pages turn, the dial goes on")
end
