-- The house's services (phase 26, PR 2; cart/runtime/HouseServices.lua):
-- the upgrades' conditions and payments, the agent's talk, the catalogue's
-- stock by badge count (with a cache, the ROM's marts too), the trainer's
-- menu.  The services in the running game are the services driver's.
--   luajit tests/polished_cart_houseservices_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house services")
local check, eq = S.check, S.eq

local House = require("cart.runtime.House")
local Services = require("cart.runtime.HouseServices")

-- Phase 27: the dummy (three badges) is bought in these saves, so the
-- phase 26 checks below read as they did; its own checks follow them.  So
-- are phase 29's Day Care (three badges too) and the Tutor Master (no
-- milestone of his own).  And the record player (no milestone either;
-- tests/polished_cart_recordplayer_test.lua has its own checks).
-- docs/dev/house-life-plan.md, PR 1: so are the clerk's BOUTIQUE and CANDY
-- (they need the clerk; their own checks are below).  And the garden pen's
-- PEN LVL 1-3 (garden-pen-plan.md, PR 3; their checks are below).
local function owned()
  return { [House.KEY] = { owned = true, plots = {}, upgrades = { dummy = true, garden = true, daycare = true,
    tutor = true, boutique = true, candy = true, gardener = true,
    record = true, pen1 = true, pen2 = true, pen3 = true } } }
end

-- ---------------------------------------------------------------- the conditions

check(not Services.qualifies("shop", { badges = 5 }), "the catalogue: not with five badges")
check(Services.qualifies("shop", { badges = 6 }), "the catalogue: six badges")
check(not Services.qualifies("trainer", { badges = 16 }), "the trainer: not without the Hall of Fame")
check(Services.qualifies("trainer", { badges = 8, hof = true }), "the trainer: the Hall of Fame")
check(not Services.qualifies("nothing", { badges = 16, hof = true }), "no such upgrade")

local save = owned()
local open, later = Services.offers(save, { badges = 3 })
eq(#open, 0, "three badges: nothing to offer")
eq(later, "shop", "and the catalogue is next")
open, later = Services.offers(save, { badges = 4 })
eq(table.concat(open, ","), "tms", "four badges: the TM counter")
eq(later, "shop", "the catalogue later")
open, later = Services.offers(save, { badges = 6 })
eq(table.concat(open, ","), "shop,tms", "six badges: the catalogue and the TM counter")
eq(later, "trainer", "the trainer later")
open, later = Services.offers(save, { badges = 8, hof = true })
eq(table.concat(open, ","), "shop,tms,trainer", "after the Hall of Fame: all three")
eq(later, nil, "nothing later")

-- Phase 29: the Day Care, three badges, ¥7,500, after the dummy.
do
  local s29 = owned()
  s29[House.KEY].upgrades.daycare = nil
  check(Services.qualifies("daycare", { badges = 3 }) and not Services.qualifies("daycare", { badges = 2 }),
    "the Day Care: three badges")
  eq(Services.UPGRADES.daycare.price, 7500, "the Day Care: ¥7,500")
  eq(table.concat((Services.offers(s29, { badges = 4 })), ","), "daycare,tms",
    "four badges: the Day Care and the TM counter")
end

-- ---------------------------------------------------------------- the payments

local wallet = 20000
local env = { money = function() return wallet end, spend = function(n) wallet = wallet - n end }
local ok, why = Services.buy(save, "trainer", { badges = 6 }, env)
check(not ok and why == "early", "the trainer before the Hall of Fame: early")
ok = Services.buy(save, "shop", { badges = 6 }, env)
check(ok, "the catalogue bought")
eq(wallet, 10000, "¥10,000 taken")
check(Services.has(save, "shop"), "recorded")
ok, why = Services.buy(save, "shop", { badges = 6 }, env)
check(not ok and why == "bought", "not twice")
eq(wallet, 10000, "nothing more taken")
ok, why = Services.buy(save, "trainer", { badges = 8, hof = true }, env)
check(not ok and why == "poor", "the trainer: short of ¥25,000")
eq(wallet, 10000, "nothing taken")
ok, why = Services.buy({ player = {} }, "shop", { badges = 8 }, env)
check(not ok and why == "owned", "no house, no upgrade")
eq(table.concat(Services.people(save), ","), "dummy,shop,tutor",
  "the basement: the dummy, the clerk and the Tutor Master")
eq(Services.thousands(50000), "50,000", "the price's commas")
eq(Services.thousands(500), "500", "no comma under a thousand")

-- ---------------------------------------------------------------- the agent

local function agent(s, progress, picks, yes, money)
  local shown = {}
  local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
  local w = money or 100000
  local menus = {}
  local _, what = Services.talkAgent(vm, {
    save = s,
    progress = function() return progress end,
    money = function() return w end,
    spend = function(n) w = w - n end,
    yesNo = function(text) shown[#shown + 1] = text; return yes end,
    menu = function(_, labels) menus[#menus + 1] = table.concat(labels, ",") return picks end,
  }, "OWNED")
  return what, table.concat(shown, "|"), menus[1], w
end

local what, text = agent(owned(), { badges = 3 }, 0, true)
eq(what, "later", "three badges: the agent says what the catalogue asks")
check(text:find("six badges", 1, true) ~= nil, "six badges named: " .. text)
local menu
what, text, menu = agent(owned(), { badges = 6 }, 1, true)
eq(what, "bought:shop", "the catalogue bought from the agent")
eq(menu, "CATALOGUE,TM COUNTER,CANCEL", "the agent's menu")
check(text:find("10,000", 1, true) ~= nil, "the price asked: " .. text)
local s2 = owned()
what = agent(s2, { badges = 6 }, 3, true)
eq(what, "cancel", "CANCEL")
check(not Services.has(s2, "shop"), "nothing bought")
what = agent(s2, { badges = 6 }, 1, false)
eq(what, "no", "NO to the price")
local poor
what, text, _, poor = agent(s2, { badges = 6 }, 1, true, 5000)
eq(what, "poor", "short of the price")
eq(poor, 5000, "nothing taken")
what, text = agent(s2, { badges = 6 }, 2, true)
eq(what, "bought:tms", "the TM counter bought")
check(text:find("TM counter", 1, true) ~= nil and text:find("7,500", 1, true) ~= nil,
  "the TM counter's price: " .. text)
Services.record(s2).shop = true
what, text = agent(s2, { badges = 8 }, 0, true)
eq(what, "later", "the catalogue bought: the trainer is next")
check(text:find("HALL OF FAME", 1, true) ~= nil, "the Hall of Fame named: " .. text)
Services.record(s2).trainer = true
what, text = agent(s2, { badges = 16, hof = true }, 0, true)
eq(what, "none", "everything bought")
eq(text, "OWNED", "the agent's own line")

-- ---------------------------------------------------------------- the dummy (phase 27, PR 2)

local fresh = { [House.KEY] = { owned = true, plots = {}, upgrades = { daycare = true, tutor = true, record = true,
  pen1 = true, pen2 = true, pen3 = true } } }
check(not Services.qualifies("dummy", { badges = 2 }), "the dummy: not with two badges")
check(Services.qualifies("dummy", { badges = 3 }), "the dummy: three badges")
open = Services.offers(fresh, { badges = 4 })
eq(table.concat(open, ","), "dummy,tms", "four badges: the dummy and the TM counter")
what, text, menu = agent(fresh, { badges = 4 }, 1, true, 6000)
eq(what, "bought:dummy", "the dummy bought from the agent")
eq(menu, "DUMMY,TM COUNTER,CANCEL", "the agent's menu with the dummy")
check(text:find("practice dummy", 1, true) and text:find("5,000", 1, true), "its price asked: " .. text)
eq(table.concat(Services.people(fresh), ","), "dummy,tutor", "the basement: the dummy (and the Tutor Master)")
local poorDummy = { [House.KEY] = { owned = true, plots = {} } }
local w2 = 4999
ok, why = Services.buy(poorDummy, "dummy", { badges = 3 }, { money = function() return w2 end,
  spend = function(n) w2 = w2 - n end })
check(not ok and why == "poor" and w2 == 4999, "the dummy: short of ¥5,000")
check(House.SERVICE_PLACES.dummy ~= nil, "the dummy has its place")

-- ---------------------------------------------------------------- the catalogue

local marts = { lists = {
  { id = "MART_CHERRYGROVE_DEX", items = { { item = "POKE_BALL" }, { item = "POTION" } } },
  { id = "MART_VIOLET", items = { { item = "POTION" }, { item = "ESCAPE_ROPE" }, { item = "FLOWER_MAIL" } } },
  { id = "MART_GOLDENROD_5F_TM", items = { { item = "TM_PROTECT" } } },
  { id = "MART_BLACKTHORN", items = { { item = "ULTRA_BALL" }, { item = "MAX_POTION" } } },
  { id = "MART_CELADON_4F", items = { { item = "FIRE_STONE" } } },
  { id = "MART_INDIGO_PLATEAU", items = { { item = "FULL_RESTORE" }, { item = "TM_FAKE" } } },
} }
eq(table.concat(Services.stock(marts, 0), ","), "POKE_BALL,POTION,ESCAPE_ROPE",
  "no badges: Cherrygrove's and Violet's, each once, no mail")
eq(table.concat(Services.stock(marts, 7), ","), "POKE_BALL,POTION,ESCAPE_ROPE,ULTRA_BALL,MAX_POTION",
  "seven: Blackthorn's")
eq(#Services.stock(marts, 16), 6, "sixteen: the Plateau's too, no TMs, no stones")
eq(#Services.stock(marts, 16, function(id) return id == "FULL_RESTORE" end), 5,
  "an item the data calls a machine is left out")
-- Max Elixir and Max Ether, sold by no mart for money: from the Hall of
-- Fame, in RECOVERY (gpicart, 2026-11-26).
eq(table.concat(Services.stock(marts, 0, nil, true), ","), "POKE_BALL,POTION,ESCAPE_ROPE,MAX_ELIXIR,MAX_ETHER",
  "after the Hall of Fame: Max Elixir and Max Ether")
local recRow = Services.shopRows(Services.stock(marts, 0, nil, true))[1]
eq(table.concat(recRow.items, ","), "POTION,MAX_ELIXIR,MAX_ETHER", "in RECOVERY")
check(not table.concat(Services.stock(marts, 16), ","):find("MAX_E", 1, true), "not before")

local mailMart = { id = "MART_VIOLET", items = { { item = "LITEBLUEMAIL" }, { item = "POTION" } } }
eq(#Services.stock({ lists = { mailMart } }, 0), 1,
  "no mail, LITEBLUEMAIL's spelling too")

-- ---------------------------------------------------------------- the catalogue's rows

local rowsOf = Services.shopRows({ "POKE_BALL", "POTION", "ESCAPE_ROPE", "ULTRA_BALL", "MAX_POTION", "FULL_HEAL" })
eq(#rowsOf, 3, "three rows")
eq(rowsOf[1].label, "RECOVERY", "recovery first")
eq(table.concat(rowsOf[1].items, ","), "MAX_POTION,POTION,FULL_HEAL", "the strongest first")
eq(table.concat(rowsOf[2].items, ","), "ULTRA_BALL,POKE_BALL", "Ultra Balls before Poke Balls")
eq(table.concat(rowsOf[3].items, ","), "ESCAPE_ROPE", "the rest")
local onlyBalls = Services.shopRows({ "POKE_BALL", "MYSTERY_THING" })
eq(#onlyBalls, 2, "an empty row is not offered")
eq(onlyBalls[2].label, "OTHER", "an item no row names goes to the last row")
eq(onlyBalls[2].items[1], "MYSTERY_THING", "...after the named ones")
local named = {}
for _, row in ipairs(Services.SHOP_ROWS) do
  for _, id in ipairs(row.items) do
    check(not named[id], id .. " is on one row only")
    named[id] = true
  end
end

do
  local said, opened, picks = {}, {}, { 2, 1, 0 }
  local vm = { showRaw = function(_, line) said[#said + 1] = line end }
  local labelsSeen
  local r = Services.talkShop(vm, {
    stock = function() return { "POKE_BALL", "POTION" } end,
    menu = function(_, labels) labelsSeen = labels return table.remove(picks, 1) end,
    open = function(items) opened[#opened + 1] = table.concat(items, ",") end,
  })
  eq(table.concat(labelsSeen, ","), "RECOVERY,Poké Balls,CANCEL", "the clerk's rows and CANCEL")
  eq(table.concat(opened, "|"), "POKE_BALL|POTION", "the balls, then the potions")
  eq(r, "Poké Balls,RECOVERY", "both rows answered")
  eq(said[#said], Services.TEXT.shopBye, "bye on B")
end

-- ---------------------------------------------------------------- the TM counter (PR 4)

local machines = {
  { id = "HM_CUT", number = 76, move = "CUT" },
  { id = "TM_EXPLOSION", number = 64, move = "EXPLOSION" },
  { id = "TM_PROTECT", number = 17, move = "PROTECT" },
  { id = "TM_TOXIC", number = 6, move = "TOXIC" },
  { id = "TM_SWIFT", number = 39, move = "SWIFT" },
  { id = "TM_RETURN", number = 27, move = "RETURN" },
  { id = "TM_SHADOW_BALL", number = 30, move = "SHADOW_BALL" },
  { id = "TM_ICE_BEAM", number = 13, move = "ICE_BEAM" },
  { id = "TM_HAIL", number = 7, move = "HAIL" },
}
local POWER = { CUT = 50, EXPLOSION = 250, PROTECT = 0, TOXIC = 0, SWIFT = 60, RETURN = 1,
  SHADOW_BALL = 80, ICE_BEAM = 90, HAIL = 0 }
local tmMarts = { lists = {
  { id = "MART_GOLDENROD_5F_TM", items = { { item = "TM_PROTECT", price = 10000 } } },
  { id = "MART_CELADON_3F_TM", items = { { item = "TM_HAIL", price = 40000 } } },
} }
local rows = Services.tmRows(machines, function(m) return POWER[m] end, tmMarts)
local byTm = {}
for _, r in ipairs(rows) do byTm[r.id] = r end
eq(#rows, 8, "every TM, no HM")
eq(rows[1].id .. "," .. rows[#rows].id, "TM_TOXIC,TM_EXPLOSION", "in number order")
eq(byTm.TM_PROTECT.price .. "/" .. byTm.TM_PROTECT.badges, "10000/2", "Goldenrod's counter: its price, two badges")
eq(byTm.TM_HAIL.price .. "/" .. byTm.TM_HAIL.badges, "40000/8", "Celadon's: its price, eight badges")
eq(byTm.TM_TOXIC.price .. "/" .. byTm.TM_TOXIC.badges, "20000/8", "a status move: eight badges, ¥20,000")
eq(byTm.TM_SWIFT.price .. "/" .. byTm.TM_SWIFT.badges, "10000/4", "power 60: four badges")
eq(byTm.TM_RETURN.badges, 4, "a worked-out power counts as low")
eq(byTm.TM_SHADOW_BALL.badges, 8, "power 80: eight")
eq(byTm.TM_ICE_BEAM.price .. "/" .. byTm.TM_ICE_BEAM.badges, "30000/12", "power 90: twelve, ¥30,000")
eq(byTm.TM_EXPLOSION.price .. "/" .. byTm.TM_EXPLOSION.badges, "50000/16", "past 100: sixteen, ¥50,000")
eq(table.concat(Services.tmStock(rows, 4), ","), "TM_PROTECT,TM_RETURN,TM_SWIFT", "four badges")
eq(#Services.tmStock(rows, 16), 8, "sixteen: all of them")
local axel = Services.tmRows({ { id = "TM_TRIPLE_AXEL", number = 80, move = "TRIPLE_AXEL" } },
  function() return 20 end, tmMarts)[1]
eq(axel.price .. "/" .. axel.badges, "30000/12", "Triple Axel: priced by what it hits, not its listed 20")

local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache then
  local okM, romMarts = pcall(dofile, cache .. "/data/generated/marts.lua")
  if okM then
    local found = {}
    for _, l in ipairs(romMarts.lists or {}) do found[l.id] = true end
    for _, row in ipairs(Services.CATALOGUE) do check(found[row.mart], row.mart .. " is one of the ROM's marts") end
    for _, row in ipairs(Services.TM_MARTS) do check(found[row.mart],
      row.mart .. " is one of the ROM's TM counters") end
    local okI, romItems = pcall(dofile, cache .. "/data/generated/items.lua")
    local okV, romMoves = pcall(dofile, cache .. "/data/generated/moves.lua")
    if okI and okV then
      romMoves = romMoves.moves or romMoves
      local tmRowsRom = Services.tmRows(romItems.machines, function(m) return (romMoves[m] or {}).power end, romMarts)
      eq(#tmRowsRom, 75, "Polished's 75 TMs")
      local count = {}
      for _, r in ipairs(tmRowsRom) do count[r.badges] = (count[r.badges] or 0) + 1 end
      print(("the TM counter: %d at 2 badges, %d at 4, %d at 8, %d at 12, %d at 16"):format(
        count[2] or 0, count[4] or 0, count[8] or 0, count[12] or 0, count[16] or 0))
    end
    local early, late = Services.stock(romMarts, 0), Services.stock(romMarts, 16)
    check(#early >= 5 and #late > #early, ("the stock grows: %d at 0 badges, %d at 16"):format(#early, #late))
    local all = {}
    for _, id in ipairs(late) do all[id] = true end
    check(all.ULTRA_BALL and all.FULL_RESTORE and all.MAX_REPEL,
      "the late stock has Ultra Balls, Full Restores, Max Repels")
    check(not all.FIRE_STONE and not all.TM_PROTECT and not all.RARE_CANDY and not all.PROTEIN,
      "no stones, TMs, BP items or vitamins")
    print(("the catalogue: %d items at 0 badges, %d at 16"):format(#early, #late))
  end
else
  print("(no cache: the ROM's marts' checks skipped)")
end

-- ---------------------------------------------------------------- the trainer

local People = require("cart.runtime.GoldenrodPeople")
local shown = {}
local vm = { showRaw = function(_, t) shown[#shown + 1] = t end }
local picks = { 1, 6 }
local casualSave = { gleamingOptions = { casual = true } }
local last = Services.talkTrainer(vm, { count = function() return 0 end, save = function() return casualSave end },
  function(_, labels)
  eq(table.concat(labels, ","), "HYPER TRAIN,EFFORT,NICKNAME,MINT TEA,BUY,QUIT", "the trainer's menu with CASUAL")
  return table.remove(picks, 1)
end)
eq(last, "nocaps", "HYPER TRAIN without a cap")
check(table.concat(shown, "|"):find("GOLDENROD", 1, true) ~= nil, "with CASUAL he points at the brother's caps")
-- Phase 30: without CASUAL only a gold cap does it.
shown, picks = {}, { 1, 5 }
last = Services.talkTrainer(vm, { count = function(id) return id == "BOTTLE_CAP" and 3 or 0 end,
  save = function() return {} end },
  function(_, labels)
    eq(table.concat(labels, ","), "HYPER TRAIN,EFFORT,NICKNAME,MINT TEA,QUIT", "the trainer's menu without CASUAL")
    return table.remove(picks, 1)
  end)
eq(last, "nocaps", "without CASUAL: ordinary caps are not enough")
check(table.concat(shown, "|"):find("GOLD CAP", 1, true) ~= nil, "he asks for a GOLD CAP")
check(shown[#shown] == Services.TEXT.trainerBye, "QUIT: his goodbye")
check(People.hyperTrain ~= nil, "the brother's training is GoldenrodPeople's own")
-- With CASUAL, BUY opens the ability items' mart.
local bought = 0
shown, picks = {}, { 5, 6 }
last = Services.talkTrainer(vm, { count = function() return 0 end, save = function() return casualSave end },
  function() return table.remove(picks, 1) end, { buy = function() bought = bought + 1 end })
eq(bought, 1, "BUY: the mart opened once")
eq(last, "buy", "BUY: the last service")
eq(table.concat(Services.ABILITY_ITEMS, ","), "ABILITY_CAP,ABILITYPATCH", "the Capsule and the Patch")
-- MINT TEA (gpicart, 2026-11-23): the Flower Shop's tea, with his lines.
do
  local realTea, got = People.talkTea, nil
  People.talkTea = function(_, _penv, own) got = own return "changed" end
  shown, picks = {}, { 4, 5 }
  last = Services.talkTrainer(vm, { save = function() return {} end }, function() return table.remove(picks, 1) end)
  People.talkTea = realTea
  eq(last, "tea:changed", "MINT TEA: the tea's answer")
  eq(got and got.hello, Services.TEXT.teaHello, "MINT TEA: his own greeting")
  eq(got and got.bye, Services.TEXT.trainerBye, "MINT TEA: his goodbye")
end

-- Phase 27, PR 3: NICKNAME (his EGG MOVE went to the Tutor Master).
local calls = {}
picks = { 3, 5 }
last = Services.talkTrainer(vm, {}, function() return table.remove(picks, 1) end, {
  eggMove = function() calls[#calls + 1] = "egg" return "taught" end,
  nickname = function() calls[#calls + 1] = "nick" return "renamed" end,
})
eq(table.concat(calls, ","), "nick", "NICKNAME calls its service; no EGG MOVE row")
eq(last, "nickname:renamed", "the last answer")
local player = { name = "KRIS", id = 1234 }
local function nick(mon, typed)
  local lines, buf = {}, nil
  local v = { showRaw = function(_, t) lines[#lines + 1] = (t:gsub("{STRBUF}", buf or "")) end,
    setStringBuffer = function(_, b) buf = b end }
  local out = Services.nickname(v, { player = player, speciesName = function(m) return m.species end,
    select = function() return mon end, rename = function() return typed end })
  return out, table.concat(lines, "|")
end
local mine = { species = "EEVEE", ot = "KRIS", otId = 1234 }
local out, said = nick(mine, "FLUFFY")
eq(out, "renamed", "the player's own: renamed")
eq(mine.nickname, "FLUFFY", "the new name")
check(said:find("FLUFFY!", 1, true), "the line names it: " .. said)
eq((nick({ species = "EEVEE", ot = "BILL", otId = 5 }, "X")), "traded", "another trainer's: refused")
eq((nick({ species = "EEVEE", otId = 99 }, "X")), "traded", "another ID: refused")
eq((nick({ species = "EEVEE" }, "X")), "renamed", "no OT at all: yours")
eq((nick({ isEgg = true }, "X")), "egg", "an Egg: refused")
eq((nick(nil, "X")), "cancel", "B: nothing")
local same = { species = "EEVEE", nickname = "FLUFFY" }
eq((nick(same, "   ")), "same", "a blank name keeps the old one")
eq(same.nickname, "FLUFFY", "unchanged")
eq(Services.UPGRADES.garden.badges * 100000 + Services.UPGRADES.garden.price, 505000, "GARDEN: five badges, ¥5,000")
check(not Services.PEOPLE.garden, "the garden has no person")
local g5 = { [House.KEY] = { owned = true, plots = {}, upgrades = { dummy = true, daycare = true, tutor = true,
  record = true } } }
what, text, menu = agent(g5, { badges = 5 }, 1, true, 30000)
eq(what, "bought:garden", "the garden bought from the agent")
check(text:find("Four more plots", 1, true) and text:find("see the garden", 1, true), "its lines: " .. text)
eq(table.concat(Services.people(g5), ","), "dummy,tutor", "no person for the garden")

-- ---------------------------------------------------------------- the Tutor Master

do
  local t = { [House.KEY] = { owned = true, plots = {}, upgrades = { dummy = true, garden = true, daycare = true,
    record = true, pen1 = true, pen2 = true, pen3 = true } } }
  check(Services.qualifies("tutor", { badges = 4 }), "the Tutor Master: the house's own four badges")
  eq(Services.UPGRADES.tutor.price, 7500, "the Tutor Master: ¥7,500")
  eq(Services.ORDER[#Services.ORDER - 6], "tutor", "last before the gardener, the clerk's two upgrades and the pen's")
  check(House.SERVICE_PLACES.tutor ~= nil, "his place in the basement")
  local taken = {}
  for key, p in pairs(House.SERVICE_PLACES) do
    local k = p.x .. "," .. p.y
    check(not taken[k], key .. ": a cell of its own (" .. k .. ")")
    taken[k] = true
    check(p.x >= 0 and p.x < 8 and p.y >= 2 and p.y < 6, key .. ": on the basement's floor")
  end
  local o = Services.offers(t, { badges = 4 })
  eq(table.concat(o, ","), "tms,tutor", "four badges: the TM counter and the Tutor Master")
  local w
  what, text, menu, w = agent(t, { badges = 4 }, 2, true, 17500)
  eq(what, "bought:tutor", "the Tutor Master bought from the agent")
  eq(menu, "TM COUNTER,TUTOR MASTER,CANCEL", "the agent's menu with him")
  check(text:find("Tutor Master", 1, true) and text:find("7,500", 1, true), "his price asked: " .. text)
  eq(w, 10000, "¥7,500 taken")
  eq(table.concat(Services.people(t), ","), "dummy,tutor", "the basement: the dummy and the Tutor Master")
  eq(Services.PEOPLE.tutor.sprite, "SPRITE_CART_MOVE_TUTOR", "his sprite: the move tutors'")
end

-- ---------------------------------------------------------------- CHEAP IMPROVEMENTS

do
  local function priced(cheap, casual)
    local s = owned()
    s.gleamingOptions = { cheapImprovements = cheap, casual = casual }
    local out2 = {}
    for _, key in ipairs(Services.ORDER) do out2[#out2 + 1] = key .. "=" .. Services.price(s, key) end
    return table.concat(out2, ",")
  end
  eq(priced(false, false),
    "record=2000,dummy=5000,daycare=7500,garden=5000,shop=10000,tms=7500,trainer=25000,tutor=7500,gardener=5000,boutique=10000,candy=10000,pen1=10000,pen2=15000,pen3=20000",
    "Off: the fourteen prices")
  eq(priced(true, false), "record=100,dummy=100,daycare=100,garden=100,shop=100,tms=100,trainer=100,tutor=100,gardener=100,boutique=100,candy=100,pen1=100,pen2=100,pen3=100",
    "On: ¥100 each")
  eq(priced(false, true),
    "record=1000,dummy=2500,daycare=3700,garden=2500,shop=5000,tms=3700,trainer=12500,tutor=3700,gardener=2500,boutique=5000,candy=5000,pen1=5000,pen2=7500,pen3=10000",
    "CASUAL: half")
  eq(priced(true, true), "record=100,dummy=100,daycare=100,garden=100,shop=100,tms=100,trainer=100,tutor=100,gardener=100,boutique=100,candy=100,pen1=100,pen2=100,pen3=100",
    "both: still ¥100")
  eq(House.PRICE, 10000, "the house keeps its price")
  local s = owned()
  s[House.KEY].upgrades.tutor = nil
  s.gleamingOptions = { cheapImprovements = true }
  local w = 100
  local okc = Services.buy(s, "tutor", { badges = 4 }, { money = function() return w end,
    spend = function(n) w = w - n end })
  check(okc and w == 0, "On: the Tutor Master for ¥100 (" .. w .. " left)")
  local said2
  s[House.KEY].upgrades.tutor = nil
  what, said2 = agent(s, { badges = 4 }, 2, true, 10000)
  check(what == "bought:tutor" and said2:find("¥100", 1, true), "the agent asks ¥100: " .. said2)
end

-- ---------------------------------------------------------------- the garden pen's levels

-- docs/dev/garden-pen-plan.md, PR 3, decision 13.
do
  local Pen = require("cart.runtime.GardenPen")
  local function pens(extra)
    local s = owned()
    local up = s[House.KEY].upgrades
    up.pen1, up.pen2, up.pen3 = nil, nil, nil
    up.shop, up.tms, up.trainer = true, true, true
    for k, v in pairs(extra or {}) do up[k] = v end
    return s
  end
  eq(Services.UPGRADES.pen1.price, 10000, "PEN LVL 1: ¥10,000")
  eq(Services.UPGRADES.pen2.price, 15000, "PEN LVL 2: ¥15,000")
  eq(Services.UPGRADES.pen3.price, 20000, "PEN LVL 3: ¥20,000")
  -- No milestone (gpicart, 2026-11-27): each level only after the one before.
  local open2, later2 = Services.offers(pens(), { badges = 0 })
  eq(table.concat(open2, ","), "pen1", "no badge: PEN LVL 1")
  eq(later2, nil, "PEN LVL 2 not named before PEN LVL 1")
  open2, later2 = Services.offers(pens({ pen1 = true }), { badges = 0 })
  eq(table.concat(open2, ","), "pen2", "PEN LVL 1 bought, no Hall of Fame: PEN LVL 2")
  eq(later2, nil, "nothing later")
  open2 = Services.offers(pens({ pen1 = true, pen2 = true }), { badges = 7 })
  eq(table.concat(open2, ","), "pen3", "PEN LVL 2 bought, Red not beaten: PEN LVL 3")
  local s = pens()
  s.gleamingRedBeaten = true
  check(Services.progress(s).red == true, "the progress reads Red")
  local wallet3 = 100000
  local env3 = { money = function() return wallet3 end, spend = function(n) wallet3 = wallet3 - n end }
  local ok2, why2 = Services.buy(pens(), "pen2", { badges = 0 }, env3)
  check(not ok2 and why2 == "early" and wallet3 == 100000, "PEN LVL 2 without PEN LVL 1 refused")
  -- The level and its chances.
  eq(Pen.level(pens()), 1, "no upgrade: the base")
  eq(Pen.level(pens({ pen1 = true })), 2, "PEN LVL 1")
  eq(Pen.level(pens({ pen1 = true, pen2 = true })), 3, "PEN LVL 2")
  eq(Pen.level(pens({ pen1 = true, pen2 = true, pen3 = true })), 4, "PEN LVL 3")
  eq(Pen.level(pens({ pen2 = true })), 1, "PEN LVL 2 alone counts for nothing")
  local o = Pen.odds(pens({ pen1 = true }))
  check(o.rare == 15 and o.perfect == 4 and o.shiny == 128, "PEN LVL 1: 15%, 4 perfect, 1/128")
  o = Pen.odds(pens({ pen1 = true, pen2 = true }))
  check(o.rare == 20 and o.perfect == 5 and o.shiny == 32, "PEN LVL 2: 20%, 5 perfect, 1/32")
  o = Pen.odds(pens({ pen1 = true, pen2 = true, pen3 = true }))
  check(o.rare == 30 and o.perfect == 6 and o.shiny == 6, "PEN LVL 3: 30%, 6 perfect, 1/6")
  eq(Pen.oddsText(pens({ pen1 = true, pen2 = true })), "PEN LVL 2  Rare 20%  Shiny 1/32",
    "the sign's line at PEN LVL 2")
  -- Her lines.
  local cheap = pens()
  local shown2 = {}
  local w = 100000
  local _, what2 = Services.confirm({ showRaw = function(_, t) shown2[#shown2 + 1] = t end }, {
    money = function() return w end, spend = function(n) w = w - n end,
    yesNo = function(t) shown2[#shown2 + 1] = t return true end,
  }, cheap, { badges = 6 }, "pen1")
  eq(what2, "bought:pen1", "PEN LVL 1 bought")
  local text4 = table.concat(shown2, "|")
  check(text4:find("garden pen", 1, true) and text4:find("10,000", 1, true) and text4:find("the pen", 1, true),
    "her lines: " .. text4)
end

-- ---------------------------------------------------------------- the clerk's new rows

-- docs/dev/house-life-plan.md, PR 1.
do
  local function bare(extra)
    local up = { dummy = true, garden = true, daycare = true, tutor = true, record = true, gardener = true,
      pen1 = true, pen2 = true, pen3 = true }
    for k, v in pairs(extra or {}) do up[k] = v end
    return { [House.KEY] = { owned = true, plots = {}, upgrades = up }, player = {} }
  end
  eq(Services.UPGRADES.boutique.badges, 6, "BOUTIQUE: six badges")
  eq(Services.UPGRADES.candy.badges, 7, "CANDY: seven badges")
  eq(Services.UPGRADES.boutique.price, 10000, "BOUTIQUE: ¥10,000")
  eq(Services.UPGRADES.candy.price, 10000, "CANDY: ¥10,000")
  -- Without the clerk neither is offered, nor named as "later".
  local open3, later3 = Services.offers(bare(), { badges = 8, hof = true })
  eq(table.concat(open3, ","), "shop,tms,trainer", "no clerk: neither upgrade offered")
  eq(later3, nil, "and none later")
  local wallet2 = 100000
  local env2 = { money = function() return wallet2 end, spend = function(n) wallet2 = wallet2 - n end }
  local okb, whyb = Services.buy(bare(), "boutique", { badges = 8 }, env2)
  check(not okb and whyb == "early" and wallet2 == 100000, "no clerk: BOUTIQUE refused")
  -- With the clerk: BOUTIQUE at six, CANDY at seven.
  local withShop = bare({ shop = true, tms = true, trainer = true })
  open3, later3 = Services.offers(withShop, { badges = 6 })
  eq(table.concat(open3, ","), "boutique", "six badges: BOUTIQUE")
  eq(later3, "candy", "CANDY later")
  open3 = Services.offers(withShop, { badges = 7 })
  eq(table.concat(open3, ","), "boutique,candy", "seven badges: both")
  local what3, text3, menu3 = agent(withShop, { badges = 7 }, 2, true)
  eq(what3, "bought:candy", "CANDY bought from the agent")
  eq(menu3, "BOUTIQUE,CANDY,CANCEL", "the agent's menu")
  check(text3:find("Candies", 1, true) and text3:find("10,000", 1, true) and text3:find("clerk has", 1, true),
    "her lines: " .. text3)

  -- OTHER grows with the badges (gpicart, 2026-11-26): Goldenrod's 3F,
  -- the six X items, Dire Hit and Guard Spec, from two badges.
  local x3f = { lists = { { id = "MART_GOLDENROD_3F", items = { { item = "X_SP_ATK" }, { item = "GUARD_SPEC" } } } } }
  eq(#Services.stock(x3f, 1), 0, "one badge: no Goldenrod 3F")
  local other = Services.shopRows(Services.stock(x3f, 2))
  eq(other[1] and other[1].label .. ":" .. table.concat(other[1].items, ","), "OTHER:X_SP_ATK,GUARD_SPEC",
    "two badges: X Sp. Atk and Guard Spec in OTHER")

  -- The rows.
  local stock = { "POTION", "POKE_BALL", "REPEL" }
  local function labels(rows2)
    local out3 = {}
    for i, r in ipairs(rows2) do out3[i] = r.label end
    return table.concat(out3, ",")
  end
  eq(labels(Services.clerkRows(stock, bare({ shop = true }), 8)), "RECOVERY,Poké Balls,OTHER",
    "the clerk alone: the catalogue's rows")
  local both = bare({ shop = true, boutique = true, candy = true })
  local rows3 = Services.clerkRows(stock, both, 0)
  eq(labels(rows3), "RECOVERY,Poké Balls,OTHER,CANDY,STONES", "no badge: no held item yet")
  rows3 = Services.clerkRows(stock, both, 6)
  eq(labels(rows3), "RECOVERY,Poké Balls,OTHER,CANDY,STONES,HELD ITEMS", "all six rows")
  local candy, stones, held = rows3[4], rows3[5], rows3[6]
  eq(table.concat(candy.items, ","), "RARE_CANDY,EXP_CANDY_XS,EXP_CANDY_S,EXP_CANDY_M,EXP_CANDY_L,EXP_CANDY_XL",
    "CANDY: Rare Candy and the five Exp. Candies")
  eq(candy.prices.RARE_CANDY, 4800, "Rare Candy at the Underground market's ¥4,800")
  check(candy.prices.EXP_CANDY_S == nil, "the Exp. Candies at their records' (the candy man's) prices")
  eq(#stones.items, 9, "STONES: the stone clerk's nine")
  local function count(list, id) for _, x in ipairs(list) do if x == id then return true end end return false end
  check(count(held.items, "LEFTOVERS") and count(held.items, "CHOICE_BAND") and count(held.items, "CHARCOAL"),
    "six badges: type items, Leftovers, the Choice items")
  local held3 = Services.heldStock(3)
  check(count(held3, "LEFTOVERS") and not count(held3, "CHOICE_BAND"), "three badges: Leftovers, no Choice Band")
  local held1 = Services.heldStock(1)
  check(count(held1, "MYSTIC_WATER") and not count(held1, "LEFTOVERS"), "one badge: the type items only")
  eq(#Services.heldStock(0), 0, "no badge: none")
  check(count(held.items, "DESTINY_KNOT") and not count(held.items, "KINGS_ROCK"),
    "six badges: the Harbor's herbs, not Mahogany's yet")
  local held8 = Services.heldStock(8)
  check(count(held8, "KINGS_ROCK") and count(held8, "LIGHT_CLAY") and count(held8, "POWER_HERB"),
    "eight badges: Mahogany's and Shamouti's too")
  local harbor = { lists = { { id = "MART_GOLDENROD_HARBOR", items = { { item = "ETHER" }, { item = "ELIXIR" },
    { item = "MIRROR_HERB" }, { item = "DESTINY_KNOT" } } } } }
  eq(table.concat(Services.stock(harbor, 6), ","), "ETHER,ELIXIR", "the Harbor in the catalogue: Ether and Elixir")
  eq(table.concat(Services.shopRows(Services.stock(harbor, 6))[1].items, ","), "ELIXIR,ETHER", "in RECOVERY")

  -- The Rare Candy's day.
  local d = bare()
  eq(Services.rareCandyLeft(d, false), 3, "three a day before the Hall of Fame")
  Services.rareCandyBought(d, 2)
  eq(Services.rareCandyLeft(d, false), 1, "two bought: one left")
  Services.rareCandyBought(d, 1)
  eq(Services.rareCandyLeft(d, false), 0, "three bought: none left")
  eq(Services.rareCandyLeft(d, true), nil, "after the Hall of Fame: no limit")
  d.gleamingDaily = nil
  eq(Services.rareCandyLeft(d, false), 3, "a new day (Daily.lua clears gleamingDaily): three again")

  -- The talk: the jar handed over once, the day's line, the Rare Candy off
  -- the row once the day's are bought.
  local function shop(save2, picks2, jar, left)
    local shown3, opened, gave = {}, {}, 0
    local vm2 = { showRaw = function(_, t) shown3[#shown3 + 1] = t end }
    local k = 0
    Services.talkShop(vm2, {
      rows = function() return Services.clerkRows(stock, save2, 8) end,
      menu = function() k = k + 1 return picks2[k] or 0 end,
      hasJar = function() return jar end,
      giveJar = function() gave = gave + 1; jar = true end,
      candyLeft = function() return left end,
      open = function(items) opened[#opened + 1] = table.concat(items, ",") end,
    })
    return table.concat(shown3, "|"), opened, gave
  end
  local said3, opened, gave = shop(both, { 4, 4 }, false, 3)
  eq(gave, 1, "no jar: handed over once")
  check(said3:find("CANDY JAR", 1, true) and said3:find("3", 1, true), "the jar's and the day's lines: " .. said3)
  check(opened[1]:find("RARE_CANDY", 1, true) == 1, "Rare Candy on the row")
  said3, opened = shop(both, { 4 }, true, 0)
  check(said3:find("tomorrow", 1, true) ~= nil, "none left: said so: " .. said3)
  check(not opened[1]:find("RARE_CANDY", 1, true) and opened[1]:find("EXP_CANDY_XL", 1, true),
    "none left: the Exp. Candies alone")
  said3, opened = shop(both, { 4 }, true, nil)
  check(not said3:find("RARE CANDY", 1, true), "no limit: no line")

  -- The mart's prices, CASUAL halving the clerk's own.
  local Items = require("cart.runtime.Items")
  if Items.engineId("RARE_CANDY") then
    Services.arm({ gleamingOptions = { casual = true } }, candy)
    local armed = Services.state.armed
    local entries = { { id = Items.engineId("RARE_CANDY"), price = 10 } }
    Services.priceEntries(entries, armed)
    eq(entries[1].price, 2400, "CASUAL: the Rare Candy at half")
    Services.state.armed = nil
  end

  -- The scrolling menu.
  local ScrollMenu = require("cart.runtime.ui.ScrollMenu")
  local m = ScrollMenu.new(nil, { labels = { "Recovery", "Poké Balls", "Other", "Candy", "Stones", "Held items",
    "Cancel" } })
  eq(ScrollMenu.view(m), 5, "five rows show")
  local B = ScrollMenu.box(m)
  check(B.y + B.h <= 12, "the frame stays above the text box (bottom " .. (B.y + B.h) .. ")")
  eq(B.x + B.w - 1, 19, "against the right edge")
  local function press(key) return ScrollMenu.step(m, function(k2) return k2 == key end) end
  for _ = 1, 4 do press("down") end
  eq(m.scroll, 0, "the fifth row: no scroll yet")
  local up, down = ScrollMenu.arrows(m)
  check(not up and down, "▼ only")
  press("down")
  press("down")
  eq(m.scroll, 2, "Cancel: scrolled two")
  up, down = ScrollMenu.arrows(m)
  check(up and not down, "▲ only")
  press("down")
  eq(m.index, 7, "no wrap")
  eq(press("a"), 7, "A answers the row")
  eq(press("b"), 0, "B answers 0")
  local short = ScrollMenu.new(nil, { labels = { "A", "B", "Cancel" } })
  eq(ScrollMenu.view(short), 3, "three rows: three show")
end

-- ---------------------------------------------------------------- the lines

local Rivals = require("cart.runtime.Rivals")
local Bed = require("cart.runtime.Bed")
for _, t in ipairs({ Services.TEXT, Bed.TEXT }) do
  for k, text2 in pairs(t) do
    local errs = Rivals.lineErrors((text2:gsub("¥%%s", "¥50,000"):gsub("%%s", "SSSSSSSS")))
    check(#errs == 0, k .. ": every line fits 18 glyphs (" .. table.concat(errs, " | ") .. ")")
  end
end

S.finish()
