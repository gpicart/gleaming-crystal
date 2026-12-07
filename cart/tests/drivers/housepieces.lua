-- The house's drawn pieces in the running game (docs/dev/house-life-plan.md,
-- PR 6; HouseArt.lua, HouseFurniture.lua, ui/HallView.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/housepieces.lua
--   PIECES_VOXEL=1 (with tools/voxel_mod.sh): the same in the 3D mode.
--
--   1. Before the Hall of Fame: the trophy case is yours with the house,
--      the champion's photo is not.
--   2. Two Hall of Fame teams: the photo is yours.  Both set up in the
--      room (the case on the floor, the photo on the wall): their blocks
--      ($c4, $c5), the case solid, a shot of the room.
--   3. A on the case: the trophy case's screen; B closes it.
--   4. A on the photo: the Hall of Fame's viewer on the newest team, the
--      date under the play time, right to the older team, left back; B.
--
-- Stand-ins, all logged: the house owned, the two teams inducted, the
-- pieces set down by hand, the warps.  Shots in SHOT_DIR:
-- housepieces-<name>.png.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "housepieces")
local Mon = require("src.battle.gen2.Mon")
local Core = require("src.core.gen2.HallOfFame")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local CASE, PHOTO = "cart_trophy_case", "cart_champion_photo"

return function(game)
  L.open("housepieces")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local HD = module("runtime.HouseDecor", "fits")
  local F = module("runtime.HouseFurniture", "opensAt")
  L.check(House and HD and F, "the cart's modules are loaded")
  if os.getenv("PIECES_VOXEL") == "1" then
    local Pipelines = require("src.render.Pipelines")
    Pipelines.setLevel("voxel", 1)
    L.check(Pipelines.level("voxel") == 1, "PIECES_VOXEL: the 3D mode is on")
  end
  game.world.checkTrainerBattle = function() return false end
  save.gleamingHouse = { owned = true, plots = {} }
  L.say("stand-in: the house owned")

  -- ------------------------------------------------ 1: before the Hall of Fame
  L.check(F.owned(save, CASE), "the trophy case comes with the house")
  L.check(not F.owned(save, PHOTO), "no champion's photo before the Hall of Fame")

  -- ------------------------------------------------ 2: two teams, both set up
  local data = game.data
  local old = {}
  for _, m in ipairs({ { "CYNDAQUIL", 14 }, { "PIDGEOTTO", 18 } }) do old[#old + 1] = Mon.new(data, m[1], m[2]) end
  Core.induct(save, old)
  local party = {}
  for _, m in ipairs({ { "TYPHLOSION", 50 }, { "NOCTOWL", 46 }, { "AMPHAROS", 47 }, { "UMBREON", 47 },
    { "HERACROSS", 48 }, { "TOGEKISS", 45 } }) do party[#party + 1] = Mon.new(data, m[1], m[2]) end
  local entry = Core.induct(save, party)
  L.say("stand-in: two teams inducted (No.%s the newest)", tostring(entry and entry.winCount))
  L.check(entry and entry.cartPlayer and entry.cartPlayer.date and entry.cartPlayer.date.year,
    "the newest team keeps its date (%s)", entry and entry.cartPlayer and entry.cartPlayer.date
      and ("%s-%s-%s"):format(entry.cartPlayer.date.year, entry.cartPlayer.date.month, entry.cartPlayer.date.day)
      or "none")
  L.check(F.owned(save, PHOTO), "the champion's photo is yours after the Hall of Fame")
  local layout = House.decor(save)
  local okC, whyC = HD.place(layout, HD.attrOf, CASE, 2, 4)
  L.check(okC, "the trophy case on the floor at (2,4) %s", whyC or "")
  local okP, whyP = HD.place(layout, HD.attrOf, PHOTO, 8, 0)
  L.check(okP, "the photo on the wall at (8,0) %s", whyP or "")
  L.say("stand-in: the case and the photo set down by hand")
  game.world:warpToMapId(House.ROOM, 3, 6, "up")
  P.settle(game)
  local room = game.world.map
  local function blockAt(bx, by)
    local b = room.blocks or (room.def and room.def.blocks)
    if type(b) ~= "table" then return nil end
    local w = room.width or (room.def and room.def.width)
    return b[by * w + bx + 1]
  end
  L.check(blockAt(1, 2) == 0xc5, "the case's block at (1,2): 0x%02x", blockAt(1, 2) or -1)
  L.check(blockAt(4, 0) == 0xc4, "the photo's block at (4,0): 0x%02x", blockAt(4, 0) or -1)
  L.check(not room:isWalkableCell(2, 4) and not room:isWalkableCell(2, 5), "the case is solid")
  L.check(room:isWalkableCell(3, 5), "the floor beside it")
  game.world:warpToMapId(House.ROOM, 5, 3, "up")
  P.settle(game)
  L.U.wait(180)
  P.shot(game, "room")
  game.world:warpToMapId(House.ROOM, 3, 7, "up")
  P.settle(game)
  L.U.wait(30)
  P.shot(game, "case")

  -- ------------------------------------------------ 3: A on the case
  local seen
  P.input = function(top)
    local id = top and top.screenId
    if id == "GleamingTrophyCase" then
      if not seen then
        seen = top
        L.U.wait(6)
        P.shot(game, "case-screen")
      end
      return "b"
    end
  end
  P.talkAt(game, 2, 5, "the trophy case")
  P.settle(game)
  P.input = nil
  L.check(seen ~= nil, "A on the case opened the trophy case")
  L.check(F.state.last == "trophies", "through the piece's script (%s)", tostring(F.state.last))

  -- ------------------------------------------------ 4: A on the photo
  local teams, dated = {}, false
  local steps = { "shot:photo-1", "right", "shot:photo-2", "left", "b" }
  P.input = function(top)
    if top and top.mode == "view" and top.phase then
      if top.phase == "photo" then
        teams[#teams + 1] = top.team
        local m = table.remove(steps, 1)
        if not m then return "b" end
        if m:sub(1, 5) == "shot:" then
          L.U.wait(20)
          local player = top.entry and top.entry.cartPlayer
          if player and player.date then dated = true end
          P.shot(game, m:sub(6))
          return nil
        end
        return m
      end
      return nil
    end
  end
  game.world:warpToMapId(House.ROOM, 8, 1, "up")
  P.settle(game)
  P.talkAt(game, 8, 0, "the champion's photo")
  P.settle(game)
  P.input = nil
  L.check(F.state.last == "photo", "A on the photo opened the viewer (%s)", tostring(F.state.last))
  local walked = table.concat(teams, ",")
  L.check(walked:find("^1") and walked:find("2") and walked:find("2,1"),
    "the newest, right to the older, left back (%s)",
    walked)
  L.check(dated, "the photo carries its date")
  L.check(game.stack:top() == nil, "B closes it")

  L.pass("the house's drawn pieces: the trophy case and the champion's photo, set up, opened, the date")
end
