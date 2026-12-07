-- What is left of the Pokedex's old pages (docs/dev/pokedex-plan.md):
-- the paging of a list in blocks, which the entry's Bio and Moves tabs
-- (pokedex/EntryView.lua) turn with A.  The pages' tile frames went with
-- the restyle (docs/dev/pokedex-restyle-plan.md, PRs 2 and 3).  Plain
-- Lua, tested without LOVE.
local Pages = {}

Pages.ROWS = 12

-- The rows of a list shown from `block` (0-based, wrapping), `per` a block.
function Pages.block(lines, block, per)
  per = per or Pages.ROWS
  local blocks = math.max(1, math.ceil(#lines / per))
  block = (block or 0) % blocks
  local out = {}
  for i = 1, per do out[i] = lines[block * per + i] end
  return out, block, blocks
end

return Pages
