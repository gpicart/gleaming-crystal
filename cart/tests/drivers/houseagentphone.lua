-- The estate agent's number and calls (cart/runtime/HouseAgentPhone.lua,
-- docs/dev/house-advisor-plan.md, PR 2) in the running game:
--   1. four badges and the money: buying the house at the desk, her number
--      box, the jingle and "got Nora's number!"; her row in the book;
--   2. the phone card: "Nora" over "Estate Agent", her sprite; Delete is
--      refused; calling her with something open names it;
--   3. the sixth badge: on entering a town her call is in the engine's
--      slot; a few steps and she rings naming the CATALOGUE; not again;
--   4. buying the catalogue: her "something new" line (BOUTIQUE opens).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/houseagentphone.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "houseagentphone")
local Screens = require("src.ui.Screens")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function shot(game, name) L.U.shot(game, L.out .. "/houseagentphone-" .. name .. ".png") end

-- A call from the Pokegear's phone, as rivalphone.lua makes it.
local function call(game, gear, label, who)
  local world = game.world
  world.lastText = nil
  local seen, last = {}, nil
  L.gearCall(game, gear, who)
  for _ = 1, 80 do
    if world.lastText ~= nil and world.lastText ~= last then
      last = world.lastText
      seen[#seen + 1] = last
    end
    if game.stack:top() ~= gear then L.U.tap(game, "a") end
    L.U.wait(6)
    if game.stack:top() == gear and not world.vm:running() and #seen > 0 then break end
  end
  local text = table.concat(seen, " / ")
  L.say("%s: %s", label, (text:gsub("\n", " ")))
  if gear.call then L.U.tap(game, "b"); L.U.wait(6) end
  return text
end

return function(game)
  L.open("houseagentphone")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local House = module("runtime.House", "makeMaps")
  local AgentPhone = module("runtime.HouseAgentPhone", "update")
  local Options = module("runtime.Options", "extrasOn")
  local Phone = require("src.core.gen2.Phone")
  L.check(House and AgentPhone and Options, "the cart's modules are loaded")
  Options.set(save, "extras", true)
  world.checkTrainerBattle = function() return false end
  L.check(Phone.CONTACTS[AgentPhone.CONTACT] and Phone.CONTACTS[AgentPhone.CONTACT].cartAgent,
    "contact %d is Nora's", AgentPhone.CONTACT)
  local NAMES = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
  local function badges(n)
    save.player.badges = {}
    for i = 1, n do save.player.badges[NAMES[i]] = true end
    L.say("stand-in: %d badges", n)
  end
  badges(4)
  save.gleamingHouse = nil
  world:setMoney(0, 100000)
  L.say("stand-in: ¥%d", world:money(0))
  local a = House.AGENT

  -- ------------------------------------------------ 1: the purchase and the number
  local yes = true
  local want = {}
  P.input = function(top)
    if game.world.choicebox then
      if yes then return "a" end
      return "b"
    end
    local id = top and top.screenId
    if id == "Gen2ScriptMenu" or id == "GleamingScrollMenu" then
      local labels = top.labels or (top.header and (top.header.items or top.header.gridItems)) or {}
      if not want[1] then return "b" end
      local target
      for i, l in ipairs(labels) do
        local s = tostring(type(l) == "table" and (l.text or l.label) or l):upper()
        if s == want[1] then target = i end
      end
      target = target or 1
      local at = top.index or top.row or 1
      if at < target then return "down" end
      if at > target then return "up" end
      table.remove(want, 1)
      return "a"
    end
  end
  L.check(not Phone.hasContact(save, AgentPhone.CONTACT), "before the house: no number")
  local function desk()
    game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
    P.settle(game)
  end
  desk()
  local said = P.joined(P.across(game, a.x, a.y, "the agent, buying"))
  L.check(House.owned(save), "the house bought")
  L.check(said:find("Take my number", 1, true) ~= nil, "her number box")
  L.check(said:find("got\nNora's number", 1, true) ~= nil or said:find("Nora's number!", 1, true) ~= nil,
    "the registered line (%s)", said)
  L.check(Phone.hasContact(save, AgentPhone.CONTACT), "her number in the book")
  L.check(not Phone.canDelete(AgentPhone.CONTACT), "her number cannot be deleted")

  -- ------------------------------------------------ 2: the phone card
  save.pokegearFlags = { map = true, phone = true, radio = true }
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    onCall = function(c) return game:runPokegearCall(c) end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.check(L.gearOpen(game, gear, "phone"), "the phone card")
  L.check(L.gearCall(game, gear, "Nora", true) == AgentPhone.CONTACT, "the cursor on Nora")
  gear:drawPanel()
  local row
  for _, r in ipairs(gear.polishedView.phone.rows) do if r.id == AgentPhone.CONTACT then row = r end end
  L.check(row and row.name == "Nora" and row.className == "Estate Agent", "her row: Nora over Estate Agent (%s / %s)",
    tostring(row and row.name), tostring(row and row.className))
  L.check(row and row.sprite and row.sprite.name == a.sprite, "the agent's sprite")
  shot(game, "row")
  local out = call(game, gear, "calling Nora", "Nora")
  L.check(out:find("Nora speaking", 1, true) and out:find("TM COUNTER", 1, true),
    "four badges: she names what is open (%s)", out)
  game.stack:pop()
  L.U.wait(10)

  -- ------------------------------------------------ 3: her call at six badges
  P.input = function() if game.world.choicebox then return "b" end end
  Phone.clearSpecialCall(save)
  local function town()
    game.world:warpToMapId(House.TOWN, House.DOOR[1], House.DOOR[2] + 2, "down")
    P.settle(game)
  end
  town()
  L.check(Phone.specialCallVar(save) ~= AgentPhone.CALL_ID, "four badges: no call")
  badges(6)
  town()
  L.check(Phone.specialCallVar(save) == AgentPhone.CALL_ID, "six badges: her call in the slot (%d)",
    Phone.specialCallVar(save))
  local m = P.mark()
  for _, dir in ipairs({ "left", "right", "left", "right", "left", "right" }) do
    W.step(game, dir, true)
    P.settle(game)
  end
  local rang = P.joined(P.since(m))
  L.say("her call: %s", (rang:gsub("\n", " ")))
  L.check(rang:find("Nora here", 1, true) and rang:find("CATALOGUE", 1, true), "she rang naming the CATALOGUE")
  -- Four to six badges in one jump: the fifth's upgrades open with it, one call.
  L.check(rang:find("GARDENER", 1, true) ~= nil, "the same call names the fifth badge's GARDENER")
  L.check(Phone.specialCallVar(save) == 0, "the slot cleared")
  town()
  L.check(Phone.specialCallVar(save) == 0, "not again")

  -- ------------------------------------------------ 4: the catalogue opens BOUTIQUE
  P.input = function(top)
    if game.world.choicebox then return "a" end
    local id = top and top.screenId
    if id == "Gen2ScriptMenu" or id == "GleamingScrollMenu" then
      local labels = top.labels or (top.header and (top.header.items or top.header.gridItems)) or {}
      for i, l in ipairs(labels) do
        local s = tostring(type(l) == "table" and (l.text or l.label) or l):upper()
        if s == "CATALOGUE" then
          local at = top.index or top.row or 1
          if at < i then return "down" end
          if at > i then return "up" end
          return "a"
        end
      end
      return "b"
    end
  end
  desk()
  said = P.joined(P.across(game, a.x, a.y, "the agent, the catalogue"))
  P.input = nil
  L.check(save.gleamingHouse.upgrades.shop == true, "the catalogue bought")
  L.check(said:find("opens up", 1, true) ~= nil, "her line: something new opens (%s)", (said:gsub("\n", " ")))
  L.pass("the agent's number: given at the sale, her row, a call out, her call at six badges, the new-upgrade line")
end
