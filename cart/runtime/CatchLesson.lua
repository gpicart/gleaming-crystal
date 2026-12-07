-- Lyra's catching lesson on Route 29 (engine/events/catch_tutorial.asm).
--
-- The engine runs Crystal's DUDE demonstration for `catchtutorial`.  Polished
-- keeps the routine and changes who and what: the trainer is "Lyra", her
-- pack is Polished's (.DudeItems, .DudeMedicine, .DudeBalls), and the
-- player's name is backed up into wBackupName, not wMomsName, so Mom keeps
-- her name after the lesson (Crystal's quirk is gone).
--
-- Mechanism: the engine's CatchTutorial table (src/core/gen2/CatchTutorial.lua)
-- takes the name and the pack as data, CatchTutorial.begin is wrapped to put
-- Mom's name back, and `game.data.gen2MenuGfx.battleHud.dudeBack` points at
-- Lyra's back-pic (docs/dev/cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local CatchLesson = {}

CatchLesson.NAME = "Lyra"

-- Polished's pack, by Polished's item name; Items.engineId maps a renamed
-- one.
CatchLesson.PACK = {
  REPEL = 1, GOLD_LEAF = 1,
  POTION = 2, ANTIDOTE = 1, FRESH_WATER = 1,
  POKE_BALL = 10, PREMIER_BALL = 1,
}

function CatchLesson.patch(CatchTutorial, engineId)
  CatchTutorial.DUDE_NAME = CatchLesson.NAME
  local pack = {}
  for id, n in pairs(CatchLesson.PACK) do pack[(engineId and engineId(id)) or id] = n end
  CatchTutorial.PACK = pack
  local begin = Patch.original(CatchTutorial, "begin")
  Patch.wrap(CatchTutorial, "begin", function(save, options)
    local mom = save and save.mom and save.mom.name
    local hadMom = save and save.mom ~= nil
    local state = begin(save, options)
    if save and save.mom then
      if hadMom then save.mom.name = mom else save.mom = nil end
    end
    return state
  end)
end

-- The back-pic: Polished draws LyraBackpic for BATTLETYPE_TUTORIAL
-- (engine/battle/core.asm), the engine its `battleHud.dudeBack`.  The engine
-- reads the menu graphics from Crystal's cache, so the cart points that one
-- entry at Polished's picture in its own cache.
function CatchLesson.backPath(menuGfx, root)
  local g = menuGfx and menuGfx.graphics and menuGfx.graphics.LyraBackpic
  if not (g and g.image and root) then return nil end
  return (root:gsub("/$", "")) .. "/" .. g.image
end

function CatchLesson.apply(mod, cache, Items, Log)
  CatchLesson.patch(require("src.core.gen2.CatchTutorial"), Items and Items.engineId)
  local path = CatchLesson.backPath(cache:data("menu_gfx"), cache.root)
  local function place()
    local data = mod.game and mod.game.data
    local hud = data and data.gen2MenuGfx and data.gen2MenuGfx.battleHud
    if hud and path then hud.dudeBack = path end
  end
  place()
  mod.events:on("game.ready", place)
  Log.say("catching lesson: Lyra, her back-pic and Polished's pack (%s)", tostring(path))
end

return CatchLesson
