-- The Squirtbottle from the bag on Route 36's weird tree.
--
-- engine/events/squirtbottle.asm queues WateredWeirdTreeScript when the
-- player faces the SPRITEMOVEDATA_SUDOWOODO object on Route 36.  The
-- engine's World:squirtbottleTreeScript slices that script out of the
-- tree's talk script, as it sits in Crystal: the first `iftrue` arm, from
-- past its `iffalse` and `closetext`.  Polished's SudowoodoScript reads
--
--   checkkeyitem SQUIRTBOTTLE / iftruefwd .Fight
--   .Fight: opentext / writetext / yesorno / iffalse_endtext / closetext
--   WateredWeirdTreeScript:: ...
--
-- and the cache keeps Polished's ops (`iftruefwd`, `iffalse_endtext`; the
-- cart's ScriptLink translates them only when they run), so the engine
-- found no arm and the bag's Squirtbottle "sprinkled water, but nothing
-- happened".  The cart answers the same slice with Polished's op names.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Squirtbottle = {}

-- The rows after the arm's yesorno test (and its closetext), or nil.
function Squirtbottle.slice(talk, scripts)
  local armKey
  for _, cmd in ipairs(talk or {}) do
    if type(cmd.op) == "string" and cmd.op:match("^iftrue") and cmd.script then armKey = cmd.script break end
  end
  local arm = armKey and scripts and scripts[armKey]
  if not arm then return nil end
  for i, cmd in ipairs(arm) do
    if type(cmd.op) == "string" and cmd.op:match("^iffalse") then
      local start = i + 1
      if arm[start] and arm[start].op == "closetext" then start = start + 1 end
      if not arm[start] then return nil end
      local rows = {}
      for j = start, #arm do rows[#rows + 1] = arm[j] end
      return rows
    end
  end
  return nil
end

function Squirtbottle.apply(Log)
  local World = require("src.world.gen2.World")
  local original = Patch.original(World, "squirtbottleTreeScript")
  Patch.wrap(World, "squirtbottleTreeScript", function(self, ...)
    local rows = original(self, ...)
    if rows then return rows end
    local p, map = self.player, self.map
    if not (p and map and map.id == "ROUTE_36") then return nil end
    local Map = require("src.world.gen2.Map")
    local d = Map.DELTA[p.facing or "down"] or Map.DELTA.down
    local npc = self:npcAt(p.cellX + d[1], p.cellY + d[2])
    local def = npc and npc.def
    if not (def and def.polishedMovement == "SPRITEMOVEDATA_SUDOWOODO" and def.scriptKey) then return nil end
    return Squirtbottle.slice(self.scripts and self.scripts[def.scriptKey], self.scripts)
  end)
  if Log then Log.say("squirtbottle: the weird tree's script with Polished's ops") end
end

return Squirtbottle
