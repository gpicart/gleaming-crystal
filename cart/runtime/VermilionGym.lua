-- Lt. Surge's gym: the two switches hidden in the trash cans (phase 13,
-- PR 2).  maps/VermilionGym.asm runs two `callasm` routines the engine's
-- callasm cannot:
--
--   SampleVermilionGymTrashCans  (the map's MAPCALLBACK_OBJECTS, and after a
--     wrong second can) one Random byte: its low nibble, rerolled while 0,
--     less one is the first can (0-14); the second is the first's
--     neighbour in .AdjacencyTable picked by bits 4-5 of the same byte
--     (`swap e` then `and %11`).
--   CheckVermilionGymTrashCan  TRUE when the can the player faces holds the
--     switch: before the first switch, either can (the one found becomes
--     the first, the other the second); after it, only the second.
--
-- The cans are the bg_events at x 1, 3, 5, 7, 9 and y 7, 9, 11, numbered
-- row by row (.ConvertCoordsToTrashCan).  The script hides and shows the
-- fences itself (`disappear`/`appear` on EVENT_VERMILION_GYM_SWITCH_1 and _2).
local VermilionGym = {}

-- .AdjacencyTable: left, right, up, down.
VermilionGym.ADJACENT = {
  [0] = { 1, 1, 5, 5 }, { 0, 2, 6, 6 }, { 1, 3, 7, 7 }, { 2, 4, 8, 8 }, { 3, 3, 9, 9 },
  { 6, 6, 0, 10 }, { 5, 7, 1, 11 }, { 6, 8, 2, 12 }, { 7, 9, 3, 13 }, { 8, 8, 4, 14 },
  { 11, 11, 5, 5 }, { 10, 12, 6, 6 }, { 11, 13, 7, 7 }, { 12, 14, 8, 8 }, { 13, 13, 9, 9 },
}

-- SampleVermilionGymTrashCans with `random()` giving a byte (0-255).
function VermilionGym.sample(random)
  local a
  repeat a = random() % 256 until a % 16 ~= 0
  local first = a % 16 - 1
  local pick = math.floor(a / 16) % 4
  return first, VermilionGym.ADJACENT[first][pick + 1]
end

-- .ConvertCoordsToTrashCan for a map cell; nil off the cans.
function VermilionGym.canAt(x, y)
  if not (x and y) or x < 1 or x > 9 or y < 7 or y > 11 or x % 2 == 0 or y % 2 == 0 then return nil end
  return math.floor((y - 7) / 2) * 5 + math.floor((x - 1) / 2)
end

-- CheckVermilionGymTrashCan on `state` ({ can1, can2 }): true or false,
-- and state.can2 moved as the routine moves it.
function VermilionGym.check(state, firstFound, can)
  if can == nil or not state.can1 then return false end
  if firstFound then return can == state.can2 end
  if can == state.can1 then return true end
  if can == state.can2 then
    state.can2 = state.can1
    return true
  end
  return false
end

return VermilionGym
