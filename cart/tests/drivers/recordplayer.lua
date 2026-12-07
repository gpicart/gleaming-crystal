-- The house's record player in the running game
-- (docs/dev/record-player-plan.md, PR 2; HouseMusic.lua,
-- ui/RecordPlayer.lua, RecordPlayerSprite.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/recordplayer.lua
--
--   1. The agent sells it (RECORD PLAYER, her first row, ¥2,000).
--   2. The decorating mode lists it under Music; set up, it stands on its
--      own sprite.
--   3. A on it: the song list, the row under the cursor plays after the
--      pause, A keeps it: the three floors play it, Cherrygrove does not.
--   4. B puts back what was playing.
--   5. A save and a load keep it.
--   6. Put away: the house's own song again, the choice still saved; set up
--      again, it plays again.
--
-- Stand-ins, all logged: the house owned, the money, the warps, the save
-- and load through a checkpoint file.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "recordplayer")
local Music = require("src.core.Music")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("recordplayer")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local Services = module("runtime.HouseServices", "talkAgent")
  local HouseMusic = module("runtime.HouseMusic", "clean")
  local Options = module("runtime.Options", "extrasOn")
  L.check(House and HD and Services and HouseMusic and Options, "the cart's modules are loaded")
  local RP = HD.RECORD_PLAYER
  local NORMAL = HouseMusic.normal and HouseMusic.normal[House.ROOM]
  L.check(NORMAL ~= nil, "the house's own song is known (%s)", tostring(NORMAL))
  local TOWN_SONG = data.audio.mapSongs[House.TOWN]

  save.gleamingHouse = { owned = true, plots = {}, upgrades = { dummy = true, daycare = true } }
  Options.set(save, "extras", true)
  Options.set(save, "casual", false)
  game.world:setMoney(0, 20000)
  L.say("stand-in: the house owned (the dummy and the Day Care bought), ¥20,000, CASUAL off")

  local rows, yesno = {}, {}
  -- The record player's screen: a script of keys, one a frame it is up.
  local screenKeys, screenSeen = {}, nil
  P.input = function(top)
    local id = top and top.screenId
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
    if id == "Gen2ScriptMenu" then
      local want = rows[1] or 1
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      table.remove(rows, 1)
      return "a"
    end
    if id == "GleamingRecordPlayer" then
      screenSeen = top
      -- A function waits on its own (the frames pass inside it), so the
      -- talk's loop never sees the screen idle; then the next key.
      while true do
        local k = table.remove(screenKeys, 1)
        if type(k) ~= "function" then return k end
        k(top)
      end
    end
  end

  -- ------------------------------------------------ 1: the agent
  local a = House.AGENT
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  rows, yesno = { 1 }, { true }
  local said = P.joined(P.across(game, a.x, a.y, "the agent, the record player"))
  P.settle(game)
  L.check(Services.has(save, "record"), "the record player bought")
  L.check(game.world:money(0) == 18000, "¥2,000 paid (%d left)", game.world:money(0))
  L.check(said:find("record player", 1, true) ~= nil, "she names it: %s", said:gsub("\n", " "):sub(1, 160))

  -- ------------------------------------------------ 2: set up
  local function mode()
    local t = game.stack:top()
    return t and t.screenId == "GleamingHouseDecor" and t or nil
  end
  local function key(k)
    L.U.tap(game, k)
    L.U.wait(3)
  end
  local T = House.TABLE[1]
  game.world:warpToMapId(House.ROOM, T[1], T[2] - 1, "down")
  P.settle(game)
  do
    local input, stop = P.input, P.stop
    P.input = function(top)
      if game.world.choicebox or (top and top.screenId == "Gen2ScriptMenu") then return "a" end
    end
    P.stop = function() return mode() ~= nil end
    P.talkAt(game, T[1], T[2], "the table")
    P.input, P.stop = input, stop
  end
  L.U.wait(15)
  local m = mode()
  L.check(m, "the decorating mode")
  local SPOT = { 9, 3 }
  for _ = 1, 30 do
    if m.x == SPOT[1] and m.y == SPOT[2] then break end
    if m.x < SPOT[1] then key("right") elseif m.x > SPOT[1] then key("left")
    elseif m.y < SPOT[2] then key("down") else key("up") end
  end
  key("a")
  local labels = m.menu and table.concat(m.menu.labels, ",") or ""
  -- Only the record player owned here: one group, its rows straight away
  -- (with other pieces owned, a Music category first).
  L.check(labels:find("Music", 1, true) ~= nil or labels:find(HD.name(RP), 1, true) ~= nil,
    "the record player offered (%s)", labels)
  local function pick(label)
    for _ = 1, 30 do
      if not m.menu then return false end
      if m.menu.labels[m.menu.index] == label then key("a") return true end
      key("down")
    end
    return false
  end
  if m.menu and m.menu.labels[1] ~= HD.name(RP) then pick("Music") end
  L.check(pick(HD.name(RP)), "Record Player picked")
  if m.message then key("a") end
  L.check(HD.standing(House.decor(save), RP), "set up at (%d,%d)", SPOT[1], SPOT[2])
  key("b")
  P.settle(game)
  L.U.wait(30)
  local npc = P.npcAt(game.world, SPOT[1], SPOT[2])
  L.check(npc and npc.def and npc.def.sprite == "SPRITE_CART_RECORD_PLAYER",
    "it stands on its own sprite (%s)", tostring(npc and npc.def and npc.def.sprite))
  local def = data.gen2Sprites and data.gen2Sprites.SPRITE_CART_RECORD_PLAYER
  L.check(def and def.image and love.filesystem.getInfo and true, "its sprite def (%s)", tostring(def and def.image))
  P.shot(game, "room")
  L.check(Music.current() == NORMAL, "nothing chosen yet: the house's own song (%s)", tostring(Music.current()))

  -- ------------------------------------------------ 3: a song chosen
  local list = HouseMusic.rows(HouseMusic.cache, data.audio)
  L.check(#list >= 190, "the list: Normal and the ROM's songs (%d rows)", #list)
  local WANT = 6
  local previewed
  local function waitPreview(top)
    for _ = 1, 240 do
      local want = HouseMusic.songOf(list[top.index].label)
      if Music.current() == want then
        previewed = Music.current()
        return
      end
      L.U.wait(1)
    end
  end
  local function shot()
    L.U.wait(4)
    P.shot(game, "list")
  end
  screenKeys = {}
  for _ = 2, WANT do screenKeys[#screenKeys + 1] = "down" end
  screenKeys[#screenKeys + 1] = waitPreview
  screenKeys[#screenKeys + 1] = shot
  screenKeys[#screenKeys + 1] = "a"
  game.world:warpToMapId(House.ROOM, SPOT[1], SPOT[2] + 1, "up")
  P.settle(game)
  P.talkAt(game, SPOT[1], SPOT[2], "the record player")
  P.settle(game)
  L.U.wait(20)
  local CHOSEN = list[WANT].label
  L.check(screenSeen ~= nil, "A on it: the song list")
  L.check(previewed == CHOSEN, "the row under the cursor plays after the pause (%s)", tostring(previewed))
  L.check(HouseMusic.song(save) == CHOSEN, "A keeps it (%s: %s)", tostring(CHOSEN), list[WANT].title)
  L.check(Music.current() == CHOSEN, "it plays (%s)", tostring(Music.current()))
  for _, id in ipairs({ House.ROOM, House.BASEMENT, House.DAYCARE }) do
    L.check(data.audio.mapSongs[id] == CHOSEN, "%s plays it", id)
  end
  game.world:warpToMapId(House.BASEMENT, 2, 3, "up")
  P.settle(game)
  L.check(Music.current() == CHOSEN, "the basement plays it (%s)", tostring(Music.current()))
  game.world:warpToMapId(House.DAYCARE, 2, 1, "up")
  P.settle(game)
  L.check(Music.current() == CHOSEN, "the Day Care plays it (%s)", tostring(Music.current()))
  game.world:warpToMapId(House.TOWN, House.DOOR[1], House.DOOR[2] + 1, "down")
  P.settle(game)
  L.check(Music.current() == TOWN_SONG, "Cherrygrove plays its own (%s)", tostring(Music.current()))

  -- ------------------------------------------------ 4: B puts it back
  game.world:warpToMapId(House.ROOM, SPOT[1], SPOT[2] + 1, "up")
  P.settle(game)
  previewed = nil
  screenSeen = nil
  screenKeys = { "down", "down", waitPreview, "b" }
  P.talkAt(game, SPOT[1], SPOT[2], "the record player, B")
  P.settle(game)
  L.U.wait(20)
  L.check(screenSeen ~= nil and previewed ~= nil and previewed ~= CHOSEN, "another song previewed (%s)",
    tostring(previewed))
  L.check(Music.current() == CHOSEN, "B: the house's song back (%s)", tostring(Music.current()))
  L.check(HouseMusic.song(save) == CHOSEN, "the choice unchanged")

  -- ------------------------------------------------ 5: a save and a load
  L.saveCheckpoint(game, "recordplayer")
  game.world:warpToMapId(House.TOWN, House.DOOR[1], House.DOOR[2] + 1, "down")
  P.settle(game)
  L.check(L.loadCheckpoint(game, "recordplayer", function() P.settle(game) end), "loaded")
  save = game.save
  L.check(game.world.map.id == House.ROOM, "back in the room (%s)", game.world.map.id)
  L.check(HouseMusic.song(save) == CHOSEN, "the choice kept (%s)", tostring(HouseMusic.song(save)))
  L.check(Music.current() == CHOSEN, "and it plays (%s)", tostring(Music.current()))

  -- ------------------------------------------------ 6: put away
  local layout = House.decor(save)
  for i, p in ipairs(layout.pieces) do
    if p.id == RP then HD.remove(layout, i) break end
  end
  House.musicAfterDecor(game.world)
  game.world:reloadMapBadWarp("recordplayer")
  P.settle(game)
  L.say("stand-in: put away by hand, then what the mode does on B (House.musicAfterDecor, the reload)")
  L.check(Music.current() == NORMAL, "put away: the house's own song (%s)", tostring(Music.current()))
  L.check(HouseMusic.song(save) == CHOSEN, "the choice still saved")
  layout.pieces[#layout.pieces + 1] = { id = RP, x = SPOT[1], y = SPOT[2] }
  House.musicAfterDecor(game.world)
  game.world:reloadMapBadWarp("recordplayer")
  P.settle(game)
  L.check(Music.current() == CHOSEN, "set up again: it plays again (%s)", tostring(Music.current()))

  P.input = nil
  L.pass("the record player: bought, set up, a song chosen for the three floors, B, a reload, put away")
end
