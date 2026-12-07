-- The Pokedex's mode menu and the Unown Dex (engine/pokedex/pokedex.asm:
-- Pokedex_Mode, engine/pokedex/unown_dex.asm;
-- docs/dev/pokedex-plan.md, PR 5).  Plain Lua, tested without LOVE.
--
--   the mode menu   Johto Mode, National Mode, Unown Mode once the Unown
--                   Dex is unlocked (ENGINE_UNOWN_DEX), Cancel.  UP and DOWN
--                   skip Unown Mode while it is locked; A on a mode switches
--                   the list to it, A on Unown Mode opens the Unown Dex, A
--                   on Cancel, B and SELECT go back to the list.  Drawn as a
--                   card box over the list by ui/Pokedex.lua (restyle PR 1)
--   the Unown Dex   the letters in a 7x4 grid (Pokedex_Unown's cursor,
--                   wrapping), drawn by pokedex/ListView.lua (restyle PR 3);
--                   SELECT shows the shiny colours, B goes back to the menu
local Mode = {}

Mode.ROWS = { "regional", "national", "unown", "cancel" }
Mode.REGIONAL, Mode.NATIONAL, Mode.UNOWN, Mode.CANCEL = 0, 1, 2, 3
Mode.UNOWN_FORMS = 28
Mode.UNOWN_COLS, Mode.UNOWN_ROWS = 7, 4

-- UP (-1) or DOWN (+1) on the menu: wraps, and skips Unown Mode while it
-- is locked.
function Mode.step(row, delta, unownDex)
  repeat
    row = (row + delta) % #Mode.ROWS
  until row ~= Mode.UNOWN or unownDex
  return row
end

-- The Unown form under the cursor (Pokedex_GetUnownCursorForm): the row
-- in the high nibble, the column (0-6) in the low.
function Mode.unownForm(cursor)
  return math.floor(cursor / 16) % 4 * Mode.UNOWN_COLS + cursor % 8 + 1
end

-- Pokedex_Unown's D-pad: right +1, left +7, up +$30, down +$10, masked to
-- $37, again past the eighth column.
function Mode.moveUnown(cursor, dir)
  local add = ({ right = 1, left = 7, up = 0x30, down = 0x10 })[dir]
  if not add then return cursor end
  repeat
    cursor = (cursor + add) % 256
    cursor = cursor - cursor % 256 + (cursor % 8) + math.floor(cursor / 16) % 4 * 16
  until cursor % 8 ~= 7
  return cursor
end

return Mode
