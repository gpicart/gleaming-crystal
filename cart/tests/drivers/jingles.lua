-- The item jingles: which effect plays when the player gets an item, a key
-- item, a berry or a TM/HM, from a gift script and from a ball on the map.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/jingles.lua
--
-- Polished's scripts (polishedcrystal-3.2.3, engine/overworld/scripting.asm
-- and engine/events/itemball.asm, read off the ROM's bytes):
--   GiveItemScript       specialsound (always SFX_ITEM in Polished: berries too)
--   GiveKeyItemScript    playsound SFX_KEY_ITEM
--   GiveTMHMScript       playsound SFX_GET_TM
--   FindItemInBallScript, FindKeyItemInBallScript   specialsound (SFX_ITEM)
--   FindTMHMInBallScript playsound SFX_GET_TM
--
-- Every Sound.play is logged with whether the engine started it (a source)
-- or dropped it (the priority gate, a missing def).  The balls come one
-- right after another, so each TM ball's jingle is asked for while the last
-- ball's is still going: the case where SFX_GET_TM's high id was dropped.
--
-- Stand-ins: the gifts are started on the world's VM by hand (the rows a
-- map script would run); the player is warped next to each ball.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")
local Sound = require("src.core.Sound")

local DIRS = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }

local played = {}
local function recordSounds()
  local play = Sound.play
  Sound.play = function(data, name, ...)
    local src = play(data, name, ...)
    played[#played + 1] = { name = tostring(name), started = src ~= nil }
    return src
  end
end

local function drain()
  local out = {}
  for _, p in ipairs(played) do out[#out + 1] = p.name .. (p.started and "" or "(dropped)") end
  played = {}
  return out
end

local function heard(list, name)
  for _, s in ipairs(list) do if s == name then return true end end
  return false
end

return function(game)
  L.open("jingles")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  save.party = { Mon.new(data, "CYNDAQUIL", 5) }
  save.inventory = save.inventory or {}
  for _, id in ipairs({ "PLAYERS_HOUSE_1F", "NEW_BARK_TOWN", "ELMS_LAB", "ROUTE_29", "CHERRYGROVE_CITY" }) do
    world.mapScenes[id] = 99
  end
  recordSounds()

  -- 1. Gifts: the rows a map script runs.
  local function gift(label, row)
    drain()
    local since = game.world.lastText or false
    game.world.vm:start({ { op = "opentext" }, row, { op = "closetext" }, { op = "end" } })
    L.U.wait(2)
    local pages = W.talkThrough(game, label, nil, nil, since)
    for i, page in ipairs(pages) do L.say("%s page %d: %s", label, i, (page:gsub("\n", " / "))) end
    local sounds = drain()
    L.say("%s sounds: %s", label, table.concat(sounds, ", "))
    return sounds
  end
  local items = data.items
  local s = gift("verbosegiveitem Potion", { op = "verbosegiveitem", item = items.POTION.index, quantity = 1 })
  L.check(heard(s, "Sfx_Item"), "a regular item rings Sfx_Item")
  s = gift("verbosegiveitem Oran Berry", { op = "verbosegiveitem", item = items.BERRY.index, quantity = 1 })
  L.check(heard(s, "Sfx_Item"), "a berry rings Sfx_Item")
  -- Polished's own commands, with Polished's operands (ScriptLink renumbers).
  s = gift("verbosegivekeyitem 1", { op = "verbosegivekeyitem", args = { 1 } })
  L.check(heard(s, "Sfx_KeyItem"), "a key item rings Sfx_KeyItem")
  s = gift("verbosegivetmhm TM01", { op = "verbosegivetmhm", args = { 0 } })
  L.check(heard(s, "Sfx_GetTm"), "a TM rings Sfx_GetTm")
  L.check((save.inventory.TM_DYNAMICPUNCH or 0) > 0, "and TM01 is in the bag")
  -- As a map script gives it: a line, the button, then the TM.
  drain()
  local since = game.world.lastText or false
  game.world.vm:start({ { op = "opentext" }, { op = "rawtext", text = "Take this TM." }, { op = "waitbutton" },
    { op = "verbosegivetmhm", args = { 1 } }, { op = "rawtext", text = "It's good." }, { op = "waitbutton" },
    { op = "closetext" }, { op = "end" } })
  L.U.wait(2)
  for i, page in ipairs(W.talkThrough(game, "TM02 after a line", nil, nil, since)) do
    L.say("TM02 after a line page %d: %s", i, (page:gsub("\n", " / ")))
  end
  s = drain()
  L.say("TM02 after a line sounds: %s", table.concat(s, ", "))
  L.check(heard(s, "Sfx_GetTm"), "a TM after a line rings Sfx_GetTm")

  -- 2. Balls on the map: a TM ball, a key item ball, a regular ball.
  local function ballsOf(kind)
    local out = {}
    for mapId, def in pairs(data.gen2Maps or data.maps or {}) do
      for _, obj in ipairs(type(def) == "table" and def.objects or {}) do
        local ball = obj.itemball
        local idOf = ball and world:itemIdByIndex(ball.item)
        local item = idOf and items[idOf]
        if item and ((kind == "TM_HM" and item.pocket == "TM_HM")
            or (kind == "KEY_ITEM" and item.pocket == "KEY_ITEM")
            or (kind == "ITEM" and item.pocket ~= "TM_HM" and item.pocket ~= "KEY_ITEM")) then
          out[#out + 1] = { mapId, obj, idOf }
        end
      end
    end
    table.sort(out, function(a, b) return a[1] .. a[3] < b[1] .. b[3] end)
    return out
  end
  local function tryBall(kind, expect, mapId, obj, idOf)
    world:warpToMapId(mapId, obj.x or 0, (obj.y or 0) + 1, "up")
    L.U.wait(30)
    W.settle(game.world)
    local npc
    for _, n in ipairs(game.world.npcs) do
      if n.def and n.def.itemball and game.world:itemIdByIndex(n.def.itemball.item) == idOf then npc = n end
    end
    if not npc then L.say("%s: the %s ball is not shown on %s, next", kind, idOf, mapId) return false end
    local stood = false
    for _, d in ipairs(DIRS) do
      local sx, sy = npc.cellX - d[1], npc.cellY - d[2]
      if game.world.map:isWalkableCell(sx, sy) and not game.world:npcAt(sx, sy) then
        game.world:warpToMapId(mapId, sx, sy, d[3])
        L.U.wait(30)
        W.settle(game.world)
        game.world.player.facing = d[3]
        stood = true
        break
      end
    end
    if not stood then L.say("%s: no cell next to the ball on %s, next", kind, mapId) return false end
    drain()
    local before = save.inventory[idOf] or 0
    local since2 = game.world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(2)
    local pages = W.talkThrough(game, kind .. " ball", nil, nil, since2)
    for i, page in ipairs(pages) do L.say("%s ball page %d: %s", kind, i, (page:gsub("\n", " / "))) end
    local sounds = drain()
    L.say("%s ball (%s on %s) sounds: %s", kind, idOf, mapId, table.concat(sounds, ", "))
    L.check((save.inventory[idOf] or 0) > before, "the %s ball's %s is in the bag", kind, idOf)
    L.check(heard(sounds, expect), "a %s ball rings %s", kind, expect)
    return true
  end
  local function pickBall(kind, expect, tries)
    local done = 0
    for _, c in ipairs(ballsOf(kind)) do
      if tryBall(kind, expect, c[1], c[2], c[3]) then done = done + 1 end
      if done >= (tries or 1) then return end
    end
    L.say("%s: %d balls tried", kind, done)
  end
  pickBall("ITEM", "Sfx_Item")
  pickBall("KEY_ITEM", "Sfx_Item")
  pickBall("TM_HM", "Sfx_GetTm", 4)
  L.pass("the item jingles")
end
