-- Another Repel when one wears off.
--
-- Polished's RepelWoreOffScript asks "Use another?" when the bag still holds
-- the kind last used (wRepelType).  The engine's World:repelWoreOff prints the
-- one line and nothing more, so the cart asks here, in its own words:
--
--   * Which repel: the kind last used (save.cartLastRepel, written by every
--     World:useRepel that took one); with none of it left, the weakest kind
--     the bag still holds (REPEL, then SUPER_REPEL, then MAX_REPEL).  The
--     question names it, so a Max Repel never goes without the player seeing
--     it.  An empty bag (no repel of any kind) asks nothing.
--   * The look: "Repel's effect wore off." (the ROM's line), then the
--     question with the YES/NO box over it.  YES runs the engine's own
--     World:useRepel (the steps, the bag) and prints the PACK's "used the"
--     line; NO closes the box.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local RepelAgain = {}

-- Weakest first: the fallback order.
RepelAgain.KINDS = { "REPEL", "SUPER_REPEL", "MAX_REPEL" }
RepelAgain.ASK = "_CartUseAnotherRepelText"
RepelAgain.ASK_LINE = "Use another\n%s?{DONE}"

local function count(save, id)
  local inv = type(save) == "table" and save.inventory
  return type(inv) == "table" and (tonumber(inv[id]) or 0) or 0
end

local function isKind(id)
  for _, k in ipairs(RepelAgain.KINDS) do
    if k == id then return true end
  end
  return false
end

-- The repel to offer, or nil: the last kind used while the bag holds one,
-- else the weakest kind it holds.
function RepelAgain.pick(save)
  if type(save) ~= "table" then return nil end
  local last = save.cartLastRepel
  if isKind(last) and count(save, last) > 0 then return last end
  for _, id in ipairs(RepelAgain.KINDS) do
    if count(save, id) > 0 then return id end
  end
  return nil
end

-- The item's name as the bag shows it.
function RepelAgain.name(data, id)
  local items = type(data) == "table" and data.items
  local def = type(items) == "table" and items[id]
  return (type(def) == "table" and def.name) or id
end

function RepelAgain.apply(_mod, Log)
  local World = require("src.world.gen2.World")

  -- The last kind used.
  local useRepel = Patch.original(World, "useRepel")
  Patch.wrap(World, "useRepel", function(self, itemId, ...)
    local r = useRepel(self, itemId, ...)
    local save = self.game and self.game.save
    if r == "repel_used" and save then save.cartLastRepel = itemId end
    return r
  end)

  -- RepelWoreOffScript, with the question.
  local repelWoreOff = Patch.original(World, "repelWoreOff")
  Patch.wrap(World, "repelWoreOff", function(self, ...)
    local game = self.game
    local save = game and game.save
    local id = RepelAgain.pick(save)
    if not (id and game.data) then return repelWoreOff(self, ...) end
    local data = game.data
    local name = RepelAgain.name(data, id)
    data.text = data.text or {}
    data.text[RepelAgain.ASK] = RepelAgain.ASK_LINE:format(name)
    self:showText(self:romLine("_RepelWoreOffText"), function()
      self:showText(self:romLine(RepelAgain.ASK), function()
        self:askYesNo(function(yes)
          if not yes then return end
          if self:useRepel(id) == "repel_used" then
            self:showText(self:romLine("_ItemUsedText", name))
            if Log then Log.say("repel again: used another %s", id) end
          end
        end)
      end)
    end)
  end)

  if Log then Log.say("repel again: asks for another repel when one wears off") end
  return true
end

return RepelAgain
