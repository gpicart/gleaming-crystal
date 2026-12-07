-- Polished's PrintStatDifferences box (engine/pokemon/mon_stats.asm),
-- shared by the Candy Jar's level-up (ui/CandyJar.lua) and the battle's
-- (battle/LevelStats.lua).
--
-- Two pages, as in later games: first each stat as it was with "+" and
-- what it gained, then, on A or B, the new stats alone.
--
-- The rows in the box's order (Health, Attack, Defense, Sp.Atk, Sp.Def,
-- Speed) with the stat and what it gained, and the width of the widest
-- "+N" (at least 2): the box is (6 - width, 4) to (19, 11), the names at
-- 7 - width, the stats end at 18 - width, the "+" at 19 - width.
local StatDiff = {}

StatDiff.ROWS = {
  { "Health", "hp" }, { "Attack", "attack" }, { "Defense", "defense" },
  { "Sp.Atk", "specialAttack" }, { "Sp.Def", "specialDefense" }, { "Speed", "speed" },
}

function StatDiff.rows(old, new)
  local rows, width = {}, 2
  for i, row in ipairs(StatDiff.ROWS) do
    local now = new[row[2]] or 0
    local gain = now - (old[row[2]] or 0)
    if gain < 0 then gain = gain % 65536 end
    local d = gain >= 100 and 4 or gain >= 10 and 3 or 2
    if d > width then width = d end
    rows[i] = { name = row[1], stat = now, old = old[row[2]] or 0, gain = gain }
  end
  return rows, width
end

-- A party mon's stats in the rows' keys (the HP is the max HP).
function StatDiff.statsOf(mon)
  local s = mon and mon.stats or {}
  return { hp = mon and mon.maxHp or s.hp, attack = s.attack, defense = s.defense,
    specialAttack = s.specialAttack, specialDefense = s.specialDefense, speed = s.speed }
end

-- The "+" and the gain in blue (gpicart, 2026-11-18).
StatDiff.GAIN = { 48, 112, 224 }

-- The gain right-aligned at `txEnd`: the box's paper, the blue ink.
local function printGain(C, text, txEnd, ty)
  local GbcPalette = require("src.render.GbcPalette")
  if not (GbcPalette.available and GbcPalette.available()) then return C.printRight(text, txEnd, ty) end
  local pal = C.throughPalette(C.DEFAULT_BOX_PALETTE)
  local paper = pal[1]
  return C.printRightThrough(text, txEnd, ty, { paper, paper, paper, StatDiff.GAIN }, false, true)
end

-- Polished's "+" ($de), which the engine's font (Crystal's) lacks: the
-- tile's cross drawn as it is.
local function plus(tx, ty)
  local c = StatDiff.GAIN
  love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, 1)
  love.graphics.rectangle("fill", tx * 8 + 3, ty * 8 + 2, 1, 5)
  love.graphics.rectangle("fill", tx * 8 + 1, ty * 8 + 4, 5, 1)
end

-- The box, `phase` "diff" (old + gain) or "totals"; `ox` the tile offset of
-- a wide screen (the voxel battle's).
function StatDiff.draw(rows, width, phase, ox)
  local C = require("src.ui.gen2.Chrome")
  ox = ox or 0
  local w = width
  C.textbox(6 - w + ox, 4, 12 + w, 6)
  for i, row in ipairs(rows) do
    local y = 4 + i
    C.print(row.name, 7 - w + ox, y)
    if phase == "diff" then
      -- The old stat, "+" and the gain (.PrintStat with b = 1).
      C.printRight(tostring(row.old), 19 - w + ox, y)
      plus(19 - w + ox, y)
      printGain(C, tostring(row.gain), 19 + ox, y)
    else
      C.printRight(tostring(row.stat), 19 - w + ox, y)
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

return StatDiff
