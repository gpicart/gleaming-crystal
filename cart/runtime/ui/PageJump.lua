-- Left and right turn a page in the long lists (gpicart, 2026-12-02): the
-- marts' buy lists, the item PC's Withdraw and Toss, the furniture
-- catalogue, Kurt's Apricorn menu and the cart's scrolling text menu.
--
-- A page is the rows in view.  Right moves the cursor and the window down
-- by a page, so the cursor keeps its place on the screen; on the last page
-- it lands on the last row.  Left is the same upward, landing on the first
-- row.  No wrap, and nothing happens at either end.
--
-- Lists where left and right already mean something keep it: the bag (the
-- pockets, and the grid pockets' columns), selling (the bag), the Game
-- Corners' prize counters (the shelves) and every quantity box (ten at a
-- time).
local PageJump = {}

-- dir: -1 (left) or 1 (right).  Returns the new index and scroll, or nil
-- when the cursor would not move.
function PageJump.step(index, scroll, total, view, dir)
  if not (total and total > 0 and view and view > 0) then return nil end
  index, scroll = index or 1, scroll or 0
  local to = math.max(1, math.min(total, index + dir * view))
  if to == index then return nil end
  local top = math.max(0, total - view)
  local s = math.max(0, math.min(top, scroll + dir * view))
  if to <= s then s = to - 1 elseif to > s + view then s = to - view end
  return to, math.max(0, math.min(top, s))
end

-- The key's direction: -1, 1, or nil for neither.
function PageJump.dir(pressed)
  if pressed("left") then return -1 end
  if pressed("right") then return 1 end
  return nil
end

return PageJump
