-- Gifts with a full party go to the PC (cart/runtime/GiftBox.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/giftbox.lua
--
-- 1. Kirk's Shuckie (`givepoke` with the trainer arm, then `iffalse`) with
--    six Pokemon and room in Box 1: the script's own "The Pokemon was sent
--    to Box 1." (once: the cart's line is left out there), Kirk's
--    thanks (not "Your party and Box are full"), EVENT_GOT_SHUCKIE, the
--    Shuckle in the box with Kirk's OT and ID, the party untouched.
-- 2. Bill's Eevee in Ecruteak's Pokemon Center (the script checks the party
--    itself, `readvar VAR_PARTYCOUNT`): the nickname question, the Eevee in
--    the box, EVENT_GOT_EEVEE.
-- 3. The Egg from Lyra's grandmother in New Bark (`giveegg`): "Egg was sent
--    to Box 1.", the Egg in the box.
-- 4. Kirk again with every box full: his refusal, nothing given, no event.
--
-- Stand-ins, all logged: the party (six Rattata), the events cleared or
-- set, the warps, the boxes filled for 4.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "giftbox")
local Mon = require("src.battle.gen2.Mon")

-- Polished 3.2.3's event flags (constants/event_flags.asm, counted from 0).
local EV = { GOT_SHUCKIE = 74, MANIA_TOOK_SHUCKIE = 75, GOT_EEVEE = 84, LYRA_EGG_READY = 731, GOT_LYRA_EGG = 732 }

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("giftbox")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Storage = runtimeModule("runtime.Storage")
  L.check(Storage ~= nil, "the cart's Storage is loaded")
  local events = world.events
  local function short(s) return (s:gsub("\n", " ")):sub(1, 600) end

  local function fillParty()
    save.party = {}
    for i = 1, 6 do save.party[i] = Mon.new(data, "RATTATA", 20) end
  end
  fillParty()
  save.boxes = {}
  save.currentBox = 1
  L.say("stand-in: six Rattata, the boxes empty")

  -- Yes to the giver, No to the nickname; a picture of the box's line.
  local shotName, shotDone
  P.input = function()
    local w = game.world
    local text = (w.lastText or "")
    if shotName and not shotDone and text:find("sent to", 1, true) then
      shotDone = true
      L.U.wait(90)
      L.U.shot(game, L.out .. "/" .. shotName)
    end
    if w.choicebox then
      if text:lower():find("nickname", 1, true) then return "b" end
      return "a"
    end
  end
  local function npcBySprite(sprite)
    for _, n in ipairs(game.world.npcs or {}) do
      if n.def and n.def.sprite == sprite then return n end
    end
  end
  local function sprites()
    local out = {}
    for _, n in ipairs(game.world.npcs or {}) do
      out[#out + 1] = ("%s@%d,%d"):format(tostring(n.def and n.def.sprite), n.cellX or -1, n.cellY or -1)
    end
    return table.concat(out, " ")
  end
  local function talkTo(sprite, label, shot)
    local npc = npcBySprite(sprite)
    L.check(npc ~= nil, "%s is on the map (%s)", label, sprites())
    if not npc then return "" end
    npc.timer = 100000
    shotName, shotDone = shot, false
    local m = P.mark()
    P.talkAt(game, npc.cellX, npc.cellY, label)
    P.settle(game)
    shotName = nil
    return P.joined(P.since(m))
  end
  local function boxed(species)
    for _, mon in ipairs(Storage.list(save, 1)) do
      if mon.species == species and not mon.isEgg then return mon end
    end
  end

  -- 1. Kirk's Shuckie.
  events:set(EV.GOT_SHUCKIE, false)
  events:set(EV.MANIA_TOOK_SHUCKIE, false)
  game.world:warpToMapId("MANIAS_HOUSE", 2, 6, "up"); P.settle(game)
  L.say("stand-in: warped into Mania's house, his events cleared")
  local said = talkTo("SPRITE_ROCKER", "Kirk", "shuckie")
  L.say("Kirk: %s", short(said))
  L.check(said:gsub("\n", " "):find("The Pokémon was sent to Box 1", 1, true) ~= nil,
    "1: the script's own \"The Pokémon was sent to Box 1.\"")
  L.check(not said:find("Shuckie was", 1, true), "1: and not the cart's line as well")
  L.check(said:find("thank you", 1, true) ~= nil, "1: Kirk's thanks")
  L.check(not said:find("are full", 1, true), "1: no \"party and Box are full\"")
  L.check(events:get(EV.GOT_SHUCKIE), "1: EVENT_GOT_SHUCKIE")
  L.check(#save.party == 6, "1: the party keeps its six")
  local shuckie = boxed("SHUCKLE")
  L.check(shuckie ~= nil, "1: the Shuckle is in Box 1")
  if shuckie then
    L.check(shuckie.otId == 518 and (shuckie.ot == "Kirk" or shuckie.otName == "Kirk"), "1: with Kirk's OT and ID")
    L.check(shuckie.nickname == "Shuckie", "1: named Shuckie")
    L.check(shuckie.hp == shuckie.maxHp, "1: at full HP")
  end

  -- 2. Bill's Eevee.
  events:set(EV.GOT_EEVEE, false)
  game.world:warpToMapId("ECRUTEAK_POKECENTER_1F", 5, 6, "up"); P.settle(game)
  L.say("stand-in: warped into Ecruteak's Pokemon Center, EVENT_GOT_EEVEE cleared")
  said = talkTo("SPRITE_BILL", "Bill", "eevee")
  L.say("Bill: %s", short(said))
  L.check(said:gsub("\n", " "):find("Eevee was sent to Box 1", 1, true) ~= nil, "2: \"Eevee was sent to Box 1.\"")
  L.check(not said:find("can't carry", 1, true), "2: no \"You can't carry any more\"")
  L.check(events:get(EV.GOT_EEVEE), "2: EVENT_GOT_EEVEE")
  L.check(#save.party == 6, "2: the party keeps its six")
  L.check(boxed("EEVEE") ~= nil, "2: the Eevee is in Box 1")

  -- 3. The Egg from Lyra's grandmother.
  events:set(EV.LYRA_EGG_READY, true)
  events:set(EV.GOT_LYRA_EGG, false)
  game.world:warpToMapId("LYRAS_HOUSE_1F", 3, 6, "up"); P.settle(game)
  L.say("stand-in: warped into Lyra's house, her Egg ready and not given")
  -- She is not at home on a new save: her script, queued as the overworld
  -- queues one.
  do
    shotName, shotDone = "egg", false
    local m = P.mark()
    game.world.queuedScript = L.PLACE.DayCareLadyScript
    L.U.wait(10)
    P.settle(game)
    shotName = nil
    said = P.joined(P.since(m))
  end
  L.say("stand-in: Lyra's grandmother's script queued, she is not at home on this save")
  L.say("the grandmother: %s", short(said))
  L.check(said:gsub("\n", " "):find("Egg was sent to Box 1", 1, true) ~= nil, "3: \"Egg was sent to Box 1.\"")
  L.check(not said:find("no room", 1, true), "3: no \"You have no room for this\"")
  L.check(events:get(EV.GOT_LYRA_EGG), "3: the Egg's event")
  L.check(#save.party == 6, "3: the party keeps its six")
  local egg
  for _, mon in ipairs(Storage.list(save, 1)) do if mon.isEgg then egg = mon end end
  L.check(egg ~= nil, "3: the Egg is in Box 1 (%s)", tostring(egg and egg.species))

  -- 4. Every box full.
  for box = 1, Storage.NUM_BOXES do
    local list = Storage.list(save, box)
    for i = #list + 1, Storage.MONS_PER_BOX do list[i] = Mon.new(data, "RATTATA", 5) end
    Storage.grid(save, box)
  end
  L.say("stand-in: every box filled with Rattata")
  events:set(EV.GOT_SHUCKIE, false)
  local seen = save.pokedex and save.pokedex.caught
  game.world:warpToMapId("MANIAS_HOUSE", 2, 6, "up"); P.settle(game)
  said = talkTo("SPRITE_ROCKER", "Kirk, the boxes full")
  L.say("Kirk: %s", short(said))
  L.check(said:find("are full", 1, true) ~= nil, "4: \"Your party and Box are full.\"")
  L.check(not events:get(EV.GOT_SHUCKIE), "4: no EVENT_GOT_SHUCKIE")
  L.check(#save.party == 6 and #Storage.list(save, 1) == Storage.MONS_PER_BOX, "4: nothing given")
  L.check(seen == (save.pokedex and save.pokedex.caught), "4: the Pokedex untouched")

  P.input = nil
  L.pass("gifts with a full party: Kirk's Shuckie, Bill's Eevee and Lyra's grandmother's Egg to Box 1, "
    .. "the refusal with every box full")
end
