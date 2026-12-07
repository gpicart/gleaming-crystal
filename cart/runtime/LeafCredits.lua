-- Leaf's credits.
--
-- Polished's `credits` command is Script_credits: `farcall LeafCredits`
-- (engine/events/halloffame.asm), the only roll a map script starts; Red's
-- battle in Mt. Silver has none.  LeafCredits sets wSpawnAfterChampion to
-- SPAWN_LEAF; once the roll ends, ReturnFromCredits ends the script and
-- FinishContinueFunction (engine/menus/intro_menu.asm) answers SPAWN_LEAF
-- with SpawnAfterLeaf: wDefaultSpawnpoint = SPAWN_HOME and a MAPSETUP_WARP,
-- in session, no soft reset.  The player wakes up at home.
--
-- The engine's `credits` is Crystal's RedCredits: SPAWN_RED, then Mt. Silver.
-- The cart keeps the engine's roll and its return in session, and changes
-- only the spawn: SPAWN_LEAF, which HallOfFame.POST_CREDITS_SPAWN sends to
-- SPAWN_HOME.  A game closed during the roll comes back home too, as the
-- byte is read on the next CONTINUE.
--
-- Leaf's ending hides the player (`hide_object`, the player's own movement)
-- before the roll.  On the ROM a map load rebuilds the player's object, so
-- the player is seen again at home; the engine keeps `world.playerHidden`
-- across maps.  The cart clears it on every map set up, as the ROM does.
--
-- The roll itself stays the engine's (the port's staff with the cart's act,
-- phase 10): Polished's leaf scenes (CreditsSequence2GFX, the scene + 4) draw
-- Polished's staff roll, which the cart does not use.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local LeafCredits = {}

LeafCredits.SPAWN = "SPAWN_LEAF"
LeafCredits.HOME = "SPAWN_HOME"

function LeafCredits.apply(Log)
  local HallOfFame = require("src.core.gen2.HallOfFame")
  local World = require("src.world.gen2.World")
  HallOfFame.POST_CREDITS_SPAWN[LeafCredits.SPAWN] = LeafCredits.HOME
  local credits = Patch.original(World, "credits")
  Patch.wrap(World, "credits", function(self, ...)
    local mark = Patch.original(HallOfFame, "markRedCredits")
    Patch.wrap(HallOfFame, "markRedCredits", function(save)
      if type(save) == "table" then save.spawnAfterChampion = LeafCredits.SPAWN end
    end)
    local ok, a, b = pcall(credits, self, ...)
    HallOfFame.markRedCredits = mark
    if not ok then error(a, 0) end
    return a, b
  end)
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, ...)
    self.playerHidden = nil
    return setMap(self, ...)
  end)
  if Log then Log.say("credits: Leaf's, back home after the roll (SPAWN_LEAF, SpawnAfterLeaf)") end
  return true
end

return LeafCredits
