-- The people Polished left on `ObjectEvent` (home/map.asm).
--
-- An object_event whose script is ObjectEvent has nothing of its
-- own to say: talking to it runs `faceplayer` and `farjumptext
-- _ObjectEventText`, a debug line that prints "Object event".  Polished
-- gives that pointer to about a hundred objects, nearly all of them actors
-- that a scene shows and hides while the player is not free to talk
-- (rivals, Lyra, Lance, the Celebi trips, the Battle Tower's guides).  Two
-- stand where the player can walk up to them on any load (gpicart,
-- 2026-12-03, found the first):
--
--   * The owner of the lost Pikablu in Noisy Forest (19,36), an Aroma Lady
--     since 3.3.0 (a boy before), shown until EVENT_TOLD_ABOUT_PIKABLU.  She
--     is the actor of the Pikablu's own script (NoisyForestPikabluScript):
--     `appear`, the walk up to the player, the Odd Souvenir, `disappear`.
--     Standing there before it, she waited five steps from her Pikablu.  She
--     now waits hidden behind a flag of the cart's, set on every arrival in
--     the forest, so she is seen only when the Pikablu is found and runs up
--     from out of sight (gpicart, 2026-12-07).
--   * The Battle Tower's picnicker outside (12,24), always there: one line.
--
-- Every other ObjectEvent object keeps the ROM's pointer, and the shared
-- script itself loses the debug line: the object only turns to the player.
-- So an actor a scene leaves standing, now or after a later change of the
-- cart's, never prints "Object event".
--
-- Mechanisms: rows in data.gen2Maps, data.gen2Scripts and data.gen2Text,
-- written once (tagged), and a wrap of World:setMap that sets the
-- owner's flag on arrival in the forest.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")

local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys

local Lines = {}

-- ObjectEvent's script (home/map.asm).
Lines.OBJECT_EVENT = PLACE["ObjectEvent"]
Lines.OWNER = {
  map = "NOISY_FOREST", x = 19, y = 36, sprite = "SPRITE_AROMA_LADY",
}
-- The cart's flag that hides her (Boot.EVENT_BYTES keeps up to 4159).
Lines.HIDE_EVENT = 4130

Lines.PICNICKER = {
  map = "BATTLE_TOWER_OUTSIDE", x = 12, y = 24, sprite = "SPRITE_PICNICKER",
  key = "cart:objectevent:towerpicnicker",
  text = "The Battle Tower\nis so tall!"
    .. "\12I came to watch\nthe trainers go"
    .. "\11in. Maybe one day"
    .. "\11I'll try too!",
}

local function find(def, who)
  for _, o in ipairs(def and def.objects or {}) do
    if type(o) == "table" and o.x == who.x and o.y == who.y and o.sprite == who.sprite
      and (o.scriptKey == Lines.OBJECT_EVENT or o.cartObjectEvent) then
      return o
    end
  end
end
Lines.find = find

-- Writes into the routed tables.  Answers how many of the three changes
-- were made (0 on a second call).
function Lines.install(maps, scripts, text)
  local n = 0
  local base = scripts and scripts[Lines.OBJECT_EVENT]
  if type(base) == "table" and not base.cartObjectEvent then
    scripts[Lines.OBJECT_EVENT] = { { op = "faceplayer" }, { op = "end" }, cartObjectEvent = true }
    n = n + 1
  end
  local owner = find(maps and maps[Lines.OWNER.map], Lines.OWNER)
  if owner and not owner.cartObjectEvent then
    owner.cartObjectEvent, owner.eventFlag = true, Lines.HIDE_EVENT
    n = n + 1
  end
  local girl = find(maps and maps[Lines.PICNICKER.map], Lines.PICNICKER)
  if girl and not girl.cartObjectEvent then
    girl.cartObjectEvent, girl.scriptKey = true, Lines.PICNICKER.key
    if scripts then
      scripts[Lines.PICNICKER.key] = { { op = "jumptextfaceplayer", text = Lines.PICNICKER.key } }
    end
    if text then text[Lines.PICNICKER.key] = Lines.PICNICKER.text .. "{DONE}" end
    n = n + 1
  end
  return n
end

-- Hides the owner on every arrival in the forest: the Pikablu's script
-- clears the flag (`appear`) and sets it again (`disappear`) within the
-- scene, so she is never left standing.
function Lines.arrive(world, mapId)
  if mapId == Lines.OWNER.map and world and world.events then
    world.events:set(Lines.HIDE_EVENT, true)
    return true
  end
  return false
end

Lines.hooked = false
function Lines.hook()
  if Lines.hooked then return end
  Lines.hooked = true
  local World = require("src.world.gen2.World")
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, mapId, ...)
    Lines.arrive(self, mapId)
    return setMap(self, mapId, ...)
  end)
end

function Lines.apply(mod, _, Log)
  local data = mod and mod.game and mod.game.data
  local n = data and Lines.install(data.gen2Maps, data.gen2Scripts, data.gen2Text) or 0
  Lines.hook()
  if Log then Log.say("object event lines: %d of 3", n) end
  return n
end

return Lines
