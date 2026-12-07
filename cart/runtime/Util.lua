-- Small helpers the cart's modules used to define each for itself (phase
-- 38, PR 3; the audit's C4).  Only the ones that were the same function,
-- word for word, in four files or more: a module whose version differs
-- (an egg told apart by another field, a living mon that is also not an
-- egg) keeps its own, under its own name.
local Util = {}

-- An egg: the engine's flag, or Polished's EGG species.
function Util.isEgg(mon)
  return type(mon) == "table" and (mon.isEgg == true or mon.species == "EGG")
end

-- A battler still standing.
function Util.alive(mon)
  return mon ~= nil and (mon.hp or 0) > 0
end

-- A mon's maximum HP, 1 when it has none (so a ratio never divides by 0).
function Util.maxHp(mon)
  return mon.maxHp or (mon.stats and mon.stats.hp) or 1
end

-- A GBC colour (0 to 31 a channel) as LOVE's 0 to 255 triple.
function Util.rgb(r, g, b)
  local function s(v) return math.floor(v * 255 / 31 + 0.5) end
  return { s(r), s(g), s(b) }
end

return Util
