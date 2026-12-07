-- The Pokedex's list and its cursor, as engine/pokedex/pokedex.asm builds
-- and moves them (docs/dev/pokedex-plan.md, PR 1).  Plain Lua, tested
-- without LOVE.
--
-- The list (Pokedex_InitData, Pokedex_IterateSpecies, Pokedex_HandleSeenOwn):
-- species are walked in the mode's order (regional: NewPokedexOrder;
-- national: by national number; A to Z: AlphabeticalPokedexOrder), and for
-- each, its plain form and then its other forms in CosmeticSpeciesAndFormTable
-- order (the cosmetic rows, then the variant rows).  A seen form takes the
-- species' slot, at its dex number less one; a caught form takes it and ends
-- that species' walk, so a caught form wins over a seen one and the first
-- caught wins over a later one.  The list ends at the last slot written; the
-- slots before it that nobody took are blank (their number still prints).
-- Seen and owned count species, not forms.
--
-- The cursor (Pokedex_SetCursorMon): wPokedex_CursorPos is the row in
-- the high nibble and the column (0-4) in the low; wPokedex_Offset the list
-- row at the top.  A move adds -1, +1, -$10 or +$10 and repeats the same step
-- until the place is valid: a column of 5 or more runs on into the next row
-- (right from the last column goes to the first of the next row, left from
-- the first to the last of the row above), and a row above the first or
-- below the last in view scrolls the list one row if it can
-- (Pokedex_SetCursorMon.SwitchRow: not above row 0, not so far down that
-- fewer than ROWS rows would show) or else parks the cursor at the first
-- slot (going up) or the last slot of the last row in view (going down).
--
-- The ROM shows three rows; the redesigned list (docs/dev/
-- pokedex-restyle-plan.md, PR 1) shows six, with the same rules.
local DexList = {}

DexList.COLS, DexList.ROWS = 5, 6
DexList.REGIONAL, DexList.NATIONAL, DexList.ALPHA = "regional", "national", "alpha"
DexList.PLAIN = 1

-- Polished's national number for a species id (GetNationalDexNumber): ids
-- 255 and 256 (the egg and the unused $00 of the second page) are skipped.
function DexList.national(id)
  if not id then return nil end
  if id < 255 then return id end
  return id - 2
end

-- info:
--   order(mode)      the species, in walk order
--   number(species)  the dex number in that mode (regional, national; A-Z
--                    lists by the walk itself)
--   forms(species)   the other form numbers, in table order
--   status(species, form)  nil, "seen" or "caught"
function DexList.build(info, mode)
  local list = { mode = mode, mons = {}, seen = 0, owned = 0, final = 0 }
  local order = info.order(mode) or {}
  for position, species in ipairs(order) do
    local number = (mode == DexList.ALPHA or mode == "search") and position or info.number(species, mode)
    local slot, counted, owned
    local function visit(form)
      local status = info.status(species, form)
      if not status then return false end
      if not counted then counted = true; list.seen = list.seen + 1 end
      slot = { species = species, form = form, caught = status == "caught" }
      if status == "caught" then
        owned = true
        return true
      end
      return false
    end
    if number then
      local done = visit(DexList.PLAIN)
      if not done then
        for _, form in ipairs(info.forms(species) or {}) do
          if visit(form) then break end
        end
      end
      if owned then list.owned = list.owned + 1 end
      if slot then
        list.mons[number] = slot
        if number > list.final then list.final = number end
      end
    end
  end
  -- Pokedex_ConvertFinalEntryToRowCols
  local last = math.max(list.final - 1, 0)
  list.rows = math.floor(last / DexList.COLS) + 1
  list.lastCol = last % DexList.COLS + 1
  return list
end

-- The slot under (row, col) on screen, 1-based dex number.
function DexList.numberAt(cursor, row, col)
  return (cursor.offset + row) * DexList.COLS + col + 1
end

function DexList.cursorNumber(cursor)
  local pos = cursor.pos
  return DexList.numberAt(cursor, math.floor(pos / 16), pos % 16)
end

-- The number a blank slot prints (Pokedex_UpdateRow.GetDexNo): its own, up
-- to the list's last; nothing past it.
function DexList.blankNumber(list, number)
  if number <= math.max(list.final, 1) then return number end
  return nil
end

-- .SwitchRow: b 0 up, ROWS - 1 down.  Returns true when it failed (carry).
local function switchRow(cursor, list, down)
  if down then
    if list.rows - cursor.offset < DexList.ROWS + 1 then return true end
    cursor.offset = cursor.offset + 1
    return false
  end
  if cursor.offset == 0 then return true end
  cursor.offset = cursor.offset - 1
  return false
end

-- .CursorPosValid: true (carry) when the place is valid.
local function valid(cursor, list)
  local pos = cursor.pos
  if pos >= 0xf0 then
    cursor.pos = (pos + 0x10) % 0x100
    if switchRow(cursor, list, false) then
      cursor.pos = 0
      return true
    end
  elseif pos >= DexList.ROWS * 0x10 then
    cursor.pos = pos - 0x10
    if switchRow(cursor, list, true) then
      cursor.pos = (DexList.ROWS - 1) * 0x10 + DexList.COLS - 1
      return true
    end
  end
  return cursor.pos % 16 < DexList.COLS
end

-- Moves the cursor by `delta` (-1, 1, -16, 16).  Returns true when the
-- slot under it changed.
function DexList.move(cursor, list, delta)
  local pos, offset = cursor.pos, cursor.offset
  for _ = 1, 64 do
    cursor.pos = (cursor.pos + delta) % 0x100
    if valid(cursor, list) then break end
  end
  return cursor.pos ~= pos or cursor.offset ~= offset
end

-- Where the scroll mark sits on a track of `track` pixels: 0 at the top,
-- `track` at the bottom; nil when the list fits (nowhere to go).
function DexList.scrollAt(cursor, list, track)
  local span = list.rows - DexList.ROWS
  if span <= 0 then return nil end
  return math.floor(cursor.offset * track / span)
end

-- The largest offset the list allows.
function DexList.maxOffset(list)
  return math.max((list.rows or 0) - DexList.ROWS, 0)
end

-- A cursor on `number`, the way the dex comes back to an entry: the row on
-- top if it can be, else as low as the list allows.
function DexList.cursorOn(list, number)
  local index = math.max((number or 1) - 1, 0)
  local row, col = math.floor(index / DexList.COLS), index % DexList.COLS
  local offset = math.max(0, math.min(row, list.rows - DexList.ROWS))
  return { pos = (row - offset) * 16 + col, offset = offset }
end

return DexList
