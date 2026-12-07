-- A type chart's `types` for unit tests that run the engine's damage maths
-- without a dataset.  gen1recomp v0.4.7's Damage.isPhysical reads the
-- category from type_chart.lua and stops without one (v0.4.2 fell back to
-- the Gen 2 split, NORMAL..STEEL physical); this answers that split.
local PHYSICAL = {
  NORMAL = true, FIGHTING = true, FLYING = true, POISON = true,
  GROUND = true, ROCK = true, BUG = true, GHOST = true, STEEL = true,
}
return {
  types = setmetatable({}, { __index = function(_, t)
    return { category = PHYSICAL[t] and "physical" or "special" }
  end }),
  matchups = {},
}
