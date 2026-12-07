-- What is on each floor a lift reaches, in a few words (docs/dev/
-- services-plan.md, decision 3).
--
-- The cart's own text, keyed by the floor's map (the elevator row's
-- destMap).  It is not the stores' directory signs: those are Polished's
-- words and stay out of the repository, and they are too long for a row.
-- A floor with no entry shows only its number (the Rocket Hideout's lift).
local Floors = {}

-- Checked against each floor's shelves (Polished's Marts, read from the ROM)
-- and the cart's own clerks: Goldenrod's 4F stone seller
-- (GoldenrodPeople.NPCS.stones) stands next to the vitamins.
Floors.LABELS = {
  GOLDENROD_DEPT_STORE_B1F = "Storage",
  GOLDENROD_DEPT_STORE_1F = "Service counter",
  GOLDENROD_DEPT_STORE_2F = "Balls, medicine",
  GOLDENROD_DEPT_STORE_3F = "Battle items",
  GOLDENROD_DEPT_STORE_4F = "Vitamins, stones",
  GOLDENROD_DEPT_STORE_5F = "TMs",
  GOLDENROD_DEPT_STORE_6F = "Vending machines",
  CELADON_DEPT_STORE_1F = "Service counter",
  CELADON_DEPT_STORE_2F = "Balls, medicine",
  CELADON_DEPT_STORE_3F = "TMs and games",
  CELADON_DEPT_STORE_4F = "Stones, gifts",
  CELADON_DEPT_STORE_5F = "Vitamins, X items",
  CELADON_DEPT_STORE_6F = "Vending machines",
}

-- The label of a floor's map, or nil.
function Floors.label(map)
  return map and Floors.LABELS[map] or nil
end

return Floors
