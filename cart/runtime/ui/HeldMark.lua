-- Which mark an icon wears for the item its Pokemon holds: a mail, an item,
-- an item that does nothing while held, or a Berry
-- (BillsPC_GetItemIconOffset, engine/pc/bills_pc_ui.asm, Polished 3.3.0).
-- The four tiles are icons.lua's `heldItem`, one below the other; its `rows`
-- says which is which, and rows 0 and 1 are the engine's own mail and item.
local ROOT = ((...) or "cart.runtime.ui.HeldMark"):gsub("ui%.HeldMark$", "")
local Items = require(ROOT .. "Items")
local HeldMark = {}

HeldMark.ROWS = { mail = 0, item = 1, inert = 2, berry = 3 }

-- `items` is the game's item table.
function HeldMark.kind(item, items)
  if item == nil or item == 0 or item == "" then return nil end
  if require("src.core.gen2.Mail").isMail(item) then return "mail" end
  local def = items and items[item]
  if not def then return "item" end
  if def.pocket == "BERRIES" then return "berry" end
  return Items.worksHeld(def, item) and "item" or "inert"
end

function HeldMark.row(item, items)
  local kind = HeldMark.kind(item, items)
  return kind and HeldMark.ROWS[kind]
end

-- A party mon's row, or nil with nothing in hand: the engine's
-- PartyMenu.heldMarkerRow, which its own menus and the cart's call.
function HeldMark.monRow(mon, items)
  return type(mon) == "table" and HeldMark.row(mon.item, items) or nil
end

return HeldMark
