-- Scenes whose actors start off the Game Boy's screen but inside the wider
-- view gen1recomp draws, so the player sees where the ROM hid them.
--
-- New Bark, Lyra's intro (NewBarkTown_LyraIntroTrigger, the first step in
-- front of Elm's lab): Polished puts her at (1, 6), inside the tree line west
-- of the town, and runs her right from there.  On the Game Boy that cell is
-- off screen (the player stands at (6, 4)), so she seems to come in from the
-- west; in the wide view she walked out of the trees (playtest, 2026-11-16).
-- The cart starts her on the road at the town's west edge instead, (0, 8),
-- where Route 29 comes in, and runs her the same way to the same cell next
-- to the player, (5, 4): right three, then right, up four, right.  On the
-- Game Boy's screen (0, 8) is off screen as well.
--
-- Each fix checks the ROM's data first and leaves it alone when it is not
-- what the cart expects.
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local WideScenes = {}

-- Movement bytes: 0x0d big_step UP, 0x0f big_step RIGHT, 0x47 step_end.
local UP, RIGHT, END = 0x0d, 0x0f, 0x47

WideScenes.FIXES = {
  {
    map = "NEW_BARK_TOWN", object = 2, sprite = "SPRITE_LYRA",
    from = { x = 1, y = 6 }, to = { x = 0, y = 8 },
    movements = {
      [PLACE["Movement_LyraEnters_NBT"]] = {
        from = { RIGHT, RIGHT, END }, to = { RIGHT, RIGHT, RIGHT, END },
      },
      [PLACE["Movement_LyraApproaches_NBT"]] = {
        from = { RIGHT, UP, UP, RIGHT, END }, to = { RIGHT, UP, UP, UP, UP, RIGHT, END },
      },
    },
  },
}

local function same(a, b)
  if type(a) ~= "table" or #a ~= #b then return false end
  for i = 1, #b do if a[i] ~= b[i] then return false end end
  return true
end

-- Applies every fix whose data matches; returns how many and the misses.
function WideScenes.apply(maps, scripts, fixes)
  local done, missed = 0, {}
  local movements = type(scripts) == "table" and scripts.movements
  for _, fix in ipairs(fixes or WideScenes.FIXES) do
    local def = type(maps) == "table" and maps[fix.map]
    local obj = def and def.objects and def.objects[fix.object]
    local ok = obj and obj.sprite == fix.sprite and obj.x == fix.from.x and obj.y == fix.from.y
      and type(movements) == "table"
    if ok then
      for key, m in pairs(fix.movements) do
        if not same(movements[key], m.from) then ok = false end
      end
    end
    if ok then
      obj.x, obj.y = fix.to.x, fix.to.y
      for key, m in pairs(fix.movements) do
        local copy = {}
        for i, b in ipairs(m.to) do copy[i] = b end
        movements[key] = copy
      end
      done = done + 1
    else
      missed[#missed + 1] = fix.map .. " " .. tostring(fix.sprite)
    end
  end
  return done, missed
end

return WideScenes
