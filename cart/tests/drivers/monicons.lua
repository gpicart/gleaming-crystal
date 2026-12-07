-- Polished's Pokemon on the map: SPRITE_MON_ICON objects
-- (cart/runtime/MonIconObjects.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/monicons.lua
--
-- Azalea's Wooper, Route 39's Moomoo and the Lighthouse's Amphy stand
-- on their maps, and Moomoo answers.  The Mystri Stage's Egg is an Egg
-- and Murky Swamp's Ursaluna is the Bloodmoon one (2026-12-07: Polished's
-- numbering read as the engine's drew another mon for the Egg).  Stand-ins, all logged: the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "monicons")

local function icons(game, all)
  local out = {}
  for _, npc in ipairs(game.world.npcs or {}) do
    local obj = npc.def
    if obj and obj.polishedSprite == "SPRITE_MON_ICON" and (all or not npc.hidden) then
      local image = obj.sprite and obj.sprite.image
      image = type(image) == "string" and image:match("([^/]+)%.png$") or ""
      out[#out + 1] = ("%s:%s(%d,%d)"):format(tostring(obj.sprite and obj.sprite.species), image,
        npc.cellX, npc.cellY)
    end
  end
  return out
end

return function(game)
  L.open("monicons")
  L.U.wait(30)
  for _, row in ipairs({
    { "AZALEA_TOWN", 15, 10, "Azalea's Wooper" },
    { "ROUTE_39_BARN", 3, 6, "Moomoo" },
    { "OLIVINE_LIGHTHOUSE_6F", 9, 8, "Amphy" },
    -- Their objects hide behind their event flags until the scenes show
    -- them; the driver shows them (stand-in, logged).
    { "MYSTRI_STAGE", 6, 11, "The Egg", "EGG:egg", 1881 },
    { "MURKY_SWAMP", 6, 5, "Ursaluna", "URSALUNA:ursaluna_bloodmoon", 1873 },
  }) do
    L.say("stand-in: warped to %s", row[1])
    if row[6] then
      L.say("stand-in: event flag %d cleared, the object shown", row[6])
      game.world.events:set(row[6], false)
    end
    game.world:warpToMapId(row[1], row[2], row[3], "up"); P.settle(game)
    L.U.wait(20)
    local seen = icons(game, row[5] ~= nil)
    L.say("%s: %s", row[4], table.concat(seen, " "))
    L.check(#seen > 0, "%s stand on the map", row[4])
    if row[5] then
      L.check(table.concat(seen, " "):find(row[5] .. "(", 1, true), "%s wears %s", row[4], row[5])
    end
    P.shot(game, row[1]:lower())
    if row[1] == "ROUTE_39_BARN" then
      local moo = P.joined(P.talkAt(game, 3, 3, "Moomoo"))
      L.check(moo:find("Moo", 1, true), "Moomoo answers (%s)", moo:sub(1, 60))
    end
  end
  L.pass("Polished's Pokemon on the map")
end
