-- The Game Corners' prize counter (cart/runtime/PrizeCorner.lua,
-- cart/runtime/ui/PrizeView.lua, docs/dev/prize-corner-plan.md): the
-- menus it answers, the vendors' lines found in their scripts, the
-- shelves, owned and caught, the picks, the Pokemon's line, the room for a
-- prize Pokemon, the tabs and the cards; and (with POKEPORT_POLISHED_CACHE
-- set, scripts/test.sh --caches) that the six TMs are the six prizes
-- TmSources finds in the ROM's scripts, and that the lines are found in
-- the real scripts of the four vendors.
--   luajit tests/polished_cart_prizecorner_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart prize corner")
local check, eq = S.check, S.eq

local PC = require("cart.runtime.PrizeCorner")
local PrizeView = require("cart.runtime.ui.PrizeView")

-- ------------------------------------------------------------ the menus
local tmMenu = { items = { "TM35    4000", "TM24    4000", "TM13    4000", "Cancel" } }
local monMenu = { items = { "Abra        200", "Cubone      800", "Clefairy   1500", "Cancel" } }
eq(PC.shelfOf("GOLDENROD_GAME_CORNER", tmMenu), "tm", "Goldenrod's TM menu")
eq(PC.shelfOf("CELADON_GAME_CORNER_PRIZE_ROOM", monMenu), "mon", "a Pokemon menu")
eq(PC.shelfOf("GOLDENROD_CITY", tmMenu), nil, "not on another map")
eq(PC.shelfOf("GOLDENROD_GAME_CORNER", { items = { "50 :  ¥1000", "500 : ¥10000", "Cancel" } }), nil,
  "the coin vendor's menu is not a prize menu")
eq(PC.shelfOf("GOLDENROD_GAME_CORNER", nil), nil, "no header")

-- ------------------------------------------------------------ the lines
-- Goldenrod's TM vendor and Pokemon vendor, as the cache has them.
local scripts = {
  ["tm"] = {
    { op = "checktmhm" }, { op = "iftruefwd", script = "owned" }, { op = "checkcoins" },
    { op = "ifequalfwd", value = 2, script = "short" }, { op = "gettmhmname" },
    { op = "scall", script = "confirm" }, { op = "iffalse_jumpopenedtext", text = "QUIT" },
    { op = "givetmhm" }, { op = "takecoins" }, { op = "sjumpfwd", script = "finish" },
  },
  ["owned"] = { { op = "writetext", text = "OWNED" }, { op = "waitbutton" }, { op = "sjump", script = "loop" } },
  ["short"] = { { op = "jumpopenedtext", text = "SHORT" } },
  ["confirm"] = { { op = "writetext", text = "CONFIRM" }, { op = "yesorno" }, { op = "end" } },
  ["finish"] = { { op = "waitsfx" }, { op = "playsound" }, { op = "writetext", text = "THANKS" } },
  ["mon"] = {
    { op = "checkcoins" }, { op = "ifequal", value = 2, script = "short" }, { op = "getmonname" },
    { op = "scall", script = "confirm" }, { op = "iffalse_jumpopenedtext", text = "QUIT" },
    { op = "waitsfx" }, { op = "playsound" }, { op = "writetext", text = "THANKS" }, { op = "waitbutton" },
    { op = "givepoke" }, { op = "iffalse_jumpopenedtext", text = "NOROOM" }, { op = "setmonval" },
  },
}
local loop = {
  { op = "special" }, { op = "loadmenu", menu = tmMenu }, { op = "verticalmenu" }, { op = "closewindow" },
  { op = "ifequalfwd", value = 1, script = "tm" }, { op = "ifequalfwd", value = 2, script = "tm" },
  { op = "ifequalfwd", value = 3, script = "tm" }, { op = "jumpopenedtext", text = "QUIT" },
}
local lines = PC.lines(scripts, loop, 3)
eq(lines.quit, "QUIT", "the goodbye after the ladder")
eq(lines.confirm, "CONFIRM", "the scall'd question")
eq(lines.short, "SHORT", "the HAVE_LESS branch")
eq(lines.owned, "OWNED", "the TM already owned")
eq(lines.thanks, "THANKS", "Here you go, behind the TM branch's jump")
eq(lines.noRoom, nil, "no room line for TMs")
loop[5].script = "mon"
lines = PC.lines(scripts, loop, 3)
eq(lines.thanks, "THANKS", "Here you go, inline in a Pokemon branch")
eq(lines.noRoom, "NOROOM", "the iffalse after givepoke")
eq(lines.confirm, "CONFIRM", "the Pokemon's question")

-- ------------------------------------------------------------ the shelves
eq(table.concat(PC.shelves("GOLDENROD_GAME_CORNER"), ","), "tm,mon,item", "three shelves, TMs first")
eq(#PC.shelves("ROUTE_1"), 0, "no shelves elsewhere")
local data = {
  items = {
    TM_FLAMETHROWER = { name = "TM35", tmLabel = "TM35", teaches = "FLAMETHROWER", pocket = "TM_HM" },
    TM_THUNDERBOLT = { name = "TM24", tmLabel = "TM24", teaches = "THUNDERBOLT", pocket = "TM_HM" },
  },
  moves = { FLAMETHROWER = { name = "Flamethrower" }, THUNDERBOLT = { name = "Thunderbolt" } },
  pokemon = { ABRA = { name = "Abra", types = { "PSYCHIC", "PSYCHIC" } },
    CUBONE = { name = "Cubone", types = { "GROUND" } } },
}
local tms = PC.entries("GOLDENROD_GAME_CORNER", "tm", data)
eq(#tms, 3, "three TMs")
eq(tms[1].name, "Flamethrower", "named after the move")
eq(tms[1].label, "TM35", "the TM's number")
eq(tms[1].price, 4000, "4000 coins")
eq(tms[3].name, "TM_ICE_BEAM", "an item the engine lacks keeps its id")
local mons = PC.entries("GOLDENROD_GAME_CORNER", "mon", data)
eq(mons[1].name, "Abra", "Abra")
eq(mons[1].level, 5, "at level 5")
eq(mons[1].price, 200, "for 200")
eq(PC.entries("CELADON_GAME_CORNER_PRIZE_ROOM", "mon", {})[3].price, 9999, "Porygon for 9999")
eq(PC.entries("CELADON_GAME_CORNER_PRIZE_ROOM", "tm", {})[1].id, "TM_DOUBLE_TEAM", "Double Team stays in Celadon")

-- ------------------------------------------------------------ owned, caught, picks
local save = { player = { coins = 4500 }, inventory = { TM_THUNDERBOLT = 1 },
  pokedex = { seen = {}, caught = { CUBONE = true } } }
eq(PC.owned(save, tms[2]), true, "Thunderbolt owned")
eq(PC.owned(save, tms[1]), false, "Flamethrower not")
eq(PC.owned(save, mons[1]), false, "a Pokemon is never owned")
eq(PC.caught(save, mons[2]), true, "Cubone caught")
eq(PC.caught(save, mons[1]), false, "Abra not")
eq(PC.pick(save, tms[2]), "owned", "A on an owned TM")
eq(PC.pick(save, tms[1]), "ask", "4000 of 4500")
save.player.coins = 100
eq(PC.pick(save, tms[1]), "short", "too few coins")
eq(PC.pick(save, tms[2]), "owned", "owned before the coins, as the ROM")
eq(PC.askName(tms[1]), "TM35 Flamethrower", "the question names the TM and its move")
eq(PC.askName(mons[1]), "Abra", "a Pokemon by its name")
eq(PC.fill("OK, so you wanted\na {STRBUF}?", "Eevee"), "OK, so you wanted\nan Eevee?", "an before a vowel")
eq(PC.fill("OK, so you wanted\na {STRBUF}?", "Porygon"), "OK, so you wanted\na Porygon?", "a before a consonant")
eq(PC.fill("{STRBUF}. Is that right?", "Abra"), "Abra. Is that right?", "no article, the name alone")
PC.setCoins(save, 60000)
eq(PC.coins(save), 50000, "the case holds 50000")
PC.setCoins(save, -5)
eq(PC.coins(save), 0, "never below 0")

-- ------------------------------------------------------------ the Pokemon's line
local function typeName(t) return PrizeView.typeName(t) end
eq(PC.monLine(data.pokemon.ABRA, { kind = "Psi" }, typeName), "Psychic. The Psi Pok\xc3\xa9mon.",
  "one type once, then the kind")
eq(PC.monLine({ types = { "PSYCHIC", "FAIRY" } }, { kind = "Barrier" }, typeName),
  "Psychic/Fairy. The Barrier Pok\xc3\xa9mon.", "two types")
eq(PC.monLine({ types = { "NORMAL" } }, nil, typeName), "Normal.", "no Pokedex entry")
eq(PrizeView.typeName("FIRE_TYPE"), "Fire", "a type's name")

-- ------------------------------------------------------------ the room
local Boxes = { PARTY_SIZE = 6, NUM_BOXES = 3, full = {} }
function Boxes.isFull(_, i) return Boxes.full[i] == true end
local s2 = { party = { 1, 2, 3 }, currentBox = 2 }
eq(PC.room(s2, Boxes), "party", "room in the party")
s2.party = { 1, 2, 3, 4, 5, 6 }
local where, box = PC.room(s2, Boxes)
eq(where, "box", "a full party: the box")
eq(box, 2, "the current box")
Boxes.full[2] = true
where, box = PC.room(s2, Boxes)
eq(box, 1, "the current box full: the first with room")
Boxes.full[1], Boxes.full[3] = true, true
eq(PC.room(s2, Boxes), nil, "every box full: no room")

-- ------------------------------------------------------------ the tabs and the cards
local menu = { cartPrize = { shelves = { "tm", "mon" }, shelf = "mon" }, save = save,
  items = data.items, game = { data = data }, entries = mons, index = 1, scroll = 0 }
local tabs = PrizeView.tabs(menu)
eq(#tabs, 2, "a tab a shelf")
eq(tabs[1].label, "TMs", "TMs first")
eq(tabs[2].open, true, "the open shelf")
check(tabs[2].x > tabs[1].x + tabs[1].w, "the tabs side by side")
save.player.coins = 500
local card = PrizeView.card(menu, mons[2], { pokedex = { CUBONE = { kind = "Lonely" } } })
eq(card.corner, "Lv10", "the level at the top right")
eq(card.caught, true, "the caught ball")
eq(card.poor, true, "800 of 500: red")
eq(card.lines[1], "Ground. The Lonely Pok\xc3\xa9mon.", "the line")
local tmCard = PrizeView.card(menu, tms[2], {})
eq(tmCard.tag and tmCard.tag.label, "Owned", "an owned TM's tag")
eq(tmCard.poor, false, "an owned TM is not red")
eq(tmCard.corner, "TM24", "the TM's number at the top right")
local cards = PrizeView.cards({ entries = { 1, 2, 3, 4, 5, 6 }, index = 6, scroll = 2 })
eq(#cards, 4, "four cards in view")
eq(cards[1].index, 3, "from the scroll")
eq(cards[4].picked, true, "the cursor's card")

-- ------------------------------------------------------------ PR 2: items and levels
local G = PC.CORNERS.GOLDENROD_GAME_CORNER.item
local C = PC.CORNERS.CELADON_GAME_CORNER_PRIZE_ROOM.item
eq(#G, 6, "six items in Goldenrod")
eq(#C, 5, "five in Celadon")
eq(G[1].item .. " " .. G[1].coins, "RARE_CANDY 500", "a Rare Candy for 500")
eq(C[5].item .. " " .. C[5].coins, "LUCKY_EGG 8000", "a Lucky Egg for 8000")
for _, def in pairs(PC.CORNERS) do
  for _, row in ipairs(def.item) do
    check(not row.item:match("BOTTLE_CAP") and not row.item:match("ABILITY") and not row.item:match("^CHOICE"),
      row.item .. " is not one of the items kept for other rewards")
  end
end
local itemData = { items = { RARE_CANDY = { name = "Rare Candy", pocket = "ITEM" } } }
local items = PC.entries("GOLDENROD_GAME_CORNER", "item", itemData)
eq(items[1].kind, "item", "an item row")
eq(items[1].name, "Rare Candy", "named")
eq(items[2].name, "PP_UP", "an item the engine lacks keeps its id")
eq(PC.pick({ player = { coins = 499 } }, items[1]), "short", "499 coins: short")
eq(PC.pick({ player = { coins = 500 } }, items[1]), "ask", "500 coins: ask")
eq(PC.quantityName("Rare Candy", 1), "Rare Candy", "one: the name")
eq(PC.quantityName("Rare Candy", 3), "3 Rare Candy", "three: the count first")
eq(PC.fill("OK, so you wanted\na {STRBUF}?", "3 Rare Candy"), "OK, so you wanted\n3 Rare Candy?",
  "no article before a count")
eq(PC.fill("OK, so you wanted\na {STRBUF}?", "Expert Belt"), "OK, so you wanted\nan Expert Belt?", "an Expert Belt")

local base = { [0] = 4, [1] = 8, [2] = 12, [8] = 36, [16] = 61 }
eq(PC.level(5, 0, base), 5, "no badges: the ROM's level")
eq(PC.level(30, 2, base), 30, "the ROM's level is the floor")
eq(PC.level(5, 8, base), 36, "eight badges: the wild level")
eq(PC.level(15, 20, base), 61, "more than sixteen counts as sixteen")
eq(PC.level(10, 3, {}), 10, "no table: the ROM's level")
eq(PC.badges({ player = { badges = { a = true, b = true, c = false }, kantoBadges = { d = true } } }), 3,
  "Johto's and Kanto's")
local lv = PC.entries("GOLDENROD_GAME_CORNER", "mon", data, { badges = 8, baseLevels = base })
eq(lv[1].level, 36, "Abra at 36 with eight badges")
eq(lv[1].romLevel, 5, "the ROM's level kept")
eq(PC.entries("CELADON_GAME_CORNER_PRIZE_ROOM", "mon", {}, { badges = 0, baseLevels = base })[3].level, 30,
  "Porygon stays 30 with no badges")
local itemMenu = { cartPrize = { shelves = { "tm", "mon", "item" }, shelf = "item" },
  save = { player = { coins = 100 }, inventory = { RARE_CANDY = 2 } }, items = itemData.items,
  game = { data = itemData }, entries = items }
local ic = PrizeView.card(itemMenu, items[1], {})
eq(ic.held, 2, "how many in the bag")
eq(ic.poor, true, "500 of 100: red")
eq(#PrizeView.tabs(itemMenu), 3, "three tabs")

-- ------------------------------------------------------------ the real cache
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache and cache ~= "" then
  local dir = cache .. "/data/generated"
  local Report = dofile("tools/tm_sources_report.lua")
  local TmSources = require("cart.runtime.TmSources")
  local _, real = Report.lines(dir)
  local prizes = {}
  for corner, def in pairs(PC.CORNERS) do
    for _, row in ipairs(def.tm) do
      local best
      for _, src in ipairs(TmSources.of(real, row.item)) do
        if src.kind == "Prize" then best = src end
      end
      prizes[#prizes + 1] = row.item
      eq(best and best.kind, "Prize", row.item .. " is a prize in the ROM's scripts")
      eq(best and best.coins, row.coins, row.item .. " for " .. row.coins .. " coins")
      eq(best and best.map, corner, row.item .. " in " .. corner)
    end
  end
  eq(#prizes, 6, "six prize TMs")
  local cacheItems = dofile(dir .. "/items.lua")
  for corner, def in pairs(PC.CORNERS) do
    for _, row in ipairs(def.item) do
      check(type(cacheItems[row.item]) == "table", ("%s: %s is one of Polished's items"):format(corner, row.item))
    end
  end
  -- Each vendor's lines are found in its own script.
  local maps = dofile(dir .. "/maps.lua")
  maps = maps.maps or maps
  local all = dofile(dir .. "/scripts.lua")
  all = all.scripts or all
  for corner in pairs(PC.CORNERS) do
    local found = 0
    for _, obj in ipairs(maps[corner].objects or {}) do
      local visited, queue = {}, { obj.scriptKey }
      while #queue > 0 do
        local key = table.remove(queue, 1)
        local list = key and not visited[key] and all[key]
        if list then
          visited[key] = true
          for i, row in ipairs(list) do
            if row.op == "loadmenu" and PC.shelfOf(corner, row.menu) and list[i + 1]
              and list[i + 1].op == "verticalmenu" then
              local l = PC.lines(all, list, i + 1)
              local shelf = PC.shelfOf(corner, row.menu)
              check(l.quit and l.confirm and l.short and l.thanks,
                ("%s %s: the goodbye, the question, the coins' line, Here you go"):format(corner, shelf))
              if shelf == "tm" then check(l.owned ~= nil, corner .. " TM: the owned line") end
              if shelf == "mon" then check(l.noRoom ~= nil, corner .. " Pokemon: the no room line") end
              found = found + 1
              break
            end
            if row.script then queue[#queue + 1] = row.script end
          end
        end
      end
    end
    check(found >= 2, corner .. ": both vendors' menus found (" .. found .. ")")
  end
else
  print("prize corner: the real cache's checks skipped (no POKEPORT_POLISHED_CACHE)")
end

S.finish()
