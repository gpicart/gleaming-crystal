-- Polished Crystal's moves and type chart (docs/dev/phase1-plan.md,
-- PR 5).  A mixin, like World.lua: Extractor.lua copies these methods onto
-- itself.  moves.lua and type_chart.lua keep Crystal's shapes; what differs,
-- checked against polishedcrystal v3.2.3:
--
--   * Moves rows are MOVE_LENGTH (8) bytes: the eighth is the category
--     (physical, special, status), which in Polished belongs to the move.
--   * Accuracy and effect chance are plain percentages (`db 100`), and an
--     accuracy of $ff means the move skips the accuracy check.
--   * Priorities come from their own table, MovePriorities: `db move,
--     priority` (signed) to $ff; NO_MOVE's row is the switch's priority.
--   * The type chart's multipliers are q4 fixed point (SUPER_EFFECTIVE is
--     2.0q4 = $20); the cache keeps Crystal's tenths, which is exact for the
--     four values the table uses.
--   * TypeNames is `dr` offsets; the names come from the text stage.
--
-- Battle rules beyond these tables (effect scripts, critical stages) are
-- phase 2's, with the battle engine.

local Moves = {}

local END = 0xff
local FORESIGHT = 0xfe
local Q4 = 16                -- constants/battle_constants.asm: N.0q4
local IGNORES_ACCURACY = 0xff
local MAX_PRIORITIES = 64
local MAX_MATCHUPS = 512

local function nameAt(list, value)
  return list and list[value + 1] or nil
end

local function signed(value)
  return value >= 0x80 and value - 0x100 or value
end

function Moves:extractMoves(results)
  self:beginStage("Moves")
  local consts = self.manifest.constants
  local L = consts.dataLayout.move
  local order = consts.moveOrder
  local names = results and results.text and results.text.names or {}
  local typeById = {}
  for name, value in pairs(consts.types) do typeById[value] = name end

  local movesAt = self:symbol("Moves")
  local descAt = self:symbol("MoveDescriptions")
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:Moves + MoveDescriptions + MovePriorities",
  }
  for id, move in ipairs(order) do
    local row = self.rom:bytes(movesAt.bank, movesAt.address + (id - 1) * L.size, L.size)
    local function b(offset) return row[offset + 1] end
    local descAddress = self.rom:word(descAt.bank, descAt.address + (id - 1) * 2)
    local accuracy = b(L.accuracy)
    out[move] = {
      id = move,
      index = id,
      name = names.moves and names.moves[id],
      source = ("ROM:Moves[%d]"):format(id - 1),
      animation = b(L.animation),
      effect = nameAt(consts.moveEffectOrder, b(L.effect)) or b(L.effect),
      effectId = b(L.effect),
      power = b(L.power),
      type = typeById[b(L.type)] or b(L.type),
      accuracy = accuracy ~= IGNORES_ACCURACY and accuracy or nil,
      ignoresAccuracy = accuracy == IGNORES_ACCURACY or nil,
      accuracyRaw = accuracy,
      pp = b(L.pp),
      effectChance = b(L.chance),
      category = nameAt(consts.moveCategoryOrder, b(L.category)) or b(L.category),
      priority = 0,
      description = descAddress >= 0x4000 and descAddress < 0x8000
        and self.text:string(descAt.bank, descAddress) or nil,
    }
    if id % 32 == 0 then self:tick("Moves", id, #order) end
  end

  local priorities = self:symbol("MovePriorities")
  for i = 0, MAX_PRIORITIES - 1 do
    local row = priorities.address + i * 2
    local move = self.rom:byte(priorities.bank, row)
    if move == END then break end
    local value = signed(self.rom:byte(priorities.bank, row + 1))
    if move == 0 then
      out.switchPriority = value
    elseif order[move] then
      out[order[move]].priority = value
    end
  end
  self:write("moves", out)

  -- TypeMatchups: attacker, defender, q4 multiplier; $fe starts the rows
  -- Foresight removes, $ff ends the table.
  local at = self:symbol("TypeMatchups")
  local matchups, foresight = {}, {}
  local target = matchups
  local offset = 0
  for _ = 1, MAX_MATCHUPS do
    local attacker = self.rom:byte(at.bank, at.address + offset)
    if attacker == END then break end
    if attacker == FORESIGHT then
      target = foresight
      offset = offset + 1
    else
      local defender = self.rom:byte(at.bank, at.address + offset + 1)
      local raw = self.rom:byte(at.bank, at.address + offset + 2)
      target[#target + 1] = {
        attacker = typeById[attacker] or attacker,
        defender = typeById[defender] or defender,
        multiplier = raw * 10 / Q4,
        multiplierRaw = raw,
      }
      offset = offset + 3
    end
  end
  local typeNames, records = {}, {}
  for name, value in pairs(consts.types) do
    local display = names.types and names.types[value]
    typeNames[name] = display
    records[name] = { id = name, index = value, name = display }
  end
  self:write("type_chart", {
    generation = 2,
    engine = "polished",
    source = "ROM:TypeMatchups + TypeNames",
    names = typeNames,
    types = records,
    matchups = matchups,
    foresightMatchups = foresight,
  })
  self:tick("Moves", #order, #order)
  return out
end

return Moves
