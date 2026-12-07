-- The Pokedex's Moves page: the rows.
--
-- Not Polished's: Polished 3.2.3's entry has no move list.  The cart's
-- Moves page (ui/Pokedex.lua, between Stats and Evolution; phase 19, then
-- the Pokedex plan's PR 3) lists the species' level-up moves, one a row as
-- "LV MOVE", A for the next rows.  No egg moves and no TM/HM moves (gpicart,
-- phase 19 brainstorm).
--
-- The moves are the species' levelMoves (the cache's evos_attacks, already
-- in game.data.pokemon), in learning order.
local DexMoves = {}

DexMoves.ROWS = 14

-- The page's rows for a species definition: { level, name } in learning
-- order.  `moves` is game.data.moves (for the names).
function DexMoves.rows(def, moves)
  local out = {}
  for _, entry in ipairs((def and def.levelMoves) or {}) do
    local move = moves and moves[entry.move]
    local name = (move and move.name) or tostring(entry.move or "?"):gsub("_", " ")
    out[#out + 1] = { level = tonumber(entry.level) or 1, name = name }
  end
  return out
end

-- One row as printed: the level right-aligned in three columns, a space,
-- the move's name.
function DexMoves.line(row)
  return ("%3d %s"):format(row.level, row.name)
end

-- The scroll clamped to the list.
function DexMoves.clampScroll(scroll, count)
  local most = math.max(0, count - DexMoves.ROWS)
  return math.max(0, math.min(scroll or 0, most))
end

return DexMoves
