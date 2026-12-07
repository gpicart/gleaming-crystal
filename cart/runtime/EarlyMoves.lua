-- MOVESETS (docs/dev/movesets-plan.md): which level-up list each species
-- and form carries.  Under GLEAMING (the default) a species or form with a
-- list in Learnsets.lua (cart/runtime/learnsets/, every line since the
-- learnset audit, docs/dev/learnset-audit-plan.md) learns that list; the
-- few without one (Ditto, Unown, Wobbuffet, Wynaut, whose moves are their
-- gimmick) keep the ROM's.  Under POLISHED `levelMoves` is the ROM's list,
-- the same table Species.apply built.  GLEAMING also adds the line's moves
-- for the player's Pokemon (InheritedMoves.lua,
-- docs/dev/inherited-moves-plan.md).
--
-- The module is named for the early rule it carried before the audit (a
-- weak upgrade moved to a lower level); the audit's lists made the rule
-- move nothing and the closing PR took it out.
local Learnsets = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Learnsets")

local EarlyMoves = {}

-- The GLEAMING list of a learnset with ROM rows `rows`: the cart's own list
-- when Learnsets has one for `species` in `form`, else the ROM's rows.
-- For the tools and the tests; the game goes through pick.
function EarlyMoves.gleamingRows(rows, moves, species, form)
  return Learnsets.listFor(species, form, moves) or rows
end

-- The runtime side: which list each species record carries.
EarlyMoves.state = {
  moves = nil,                                -- the ROM's move table
  rom = setmetatable({}, { __mode = "k" }),   -- def -> the ROM's rows
  keys = setmetatable({}, { __mode = "k" }),  -- def -> { species, form }
  written = {},                               -- "SPECIES/FORM" -> the cart's own list
  mode = "polished",                          -- what the defs carry now
  generation = 0,                             -- one more on every sync
}

-- The cart's own list of `species` in `form` (Learnsets.lua), built once
-- against the ROM's moves; a move the ROM lacks is left out and logged.
local function writtenList(species, form)
  local st = EarlyMoves.state
  if not Learnsets.replaces(species, form) then return nil end
  local k = form and (species .. "/" .. form) or species
  local rows = st.written[k]
  if not rows then
    rows = Learnsets.listFor(species, form, st.moves, function(move)
      if EarlyMoves.Log then EarlyMoves.Log.say("learnsets: %s has no move %s, skipped", k, move) end
    end)
    st.written[k] = rows
  end
  return rows
end

-- The list `romRows` stands for under `mode`: under GLEAMING the cart's own
-- list for `species` in `form` when there is one, else the ROM's rows.
function EarlyMoves.pick(romRows, mode, species, form)
  local st = EarlyMoves.state
  if mode ~= "gleaming" or not romRows or not st.moves then return romRows end
  return writtenList(species, form) or romRows
end

-- Puts the list for `mode` on `def`, remembering its ROM rows (and its
-- species and form) the first time (a def is only ever seen first with the
-- ROM's list).
local function settle(def, mode, species, form)
  local st = EarlyMoves.state
  if type(def) ~= "table" then return end
  local rom = st.rom[def]
  if rom == nil then
    rom = rawget(def, "levelMoves")
    if type(rom) ~= "table" then return end
    st.rom[def] = rom
  end
  local k = st.keys[def]
  if not k or (type(k.species) ~= "string" and type(species) == "string") then
    k = { species = species, form = form }
    st.keys[def] = k
  end
  def.levelMoves = EarlyMoves.pick(rom, mode, k.species, k.form)
end

-- A form record with a learnset of its own, built after the last sync
-- (Forms.def): its ROM rows, and the list in use now.
function EarlyMoves.track(def, romRows, species, form)
  EarlyMoves.state.rom[def] = romRows
  EarlyMoves.state.keys[def] = { species = species, form = form }
  return EarlyMoves.pick(romRows, EarlyMoves.state.mode, species, form)
end

-- Every species of `data` (the engine's game data) and every form record
-- already built to `mode` ("polished" or "gleaming").
function EarlyMoves.sync(data, mode, formDefs)
  local st = EarlyMoves.state
  st.mode = mode == "gleaming" and "gleaming" or "polished"
  st.generation = (st.generation or 0) + 1
  for species, def in pairs((data and data.pokemon) or {}) do settle(def, st.mode, species, nil) end
  for species, bySpecies in pairs(formDefs or {}) do
    for name, def in pairs(bySpecies) do
      if def then settle(def, st.mode, species, name) end
    end
  end
  return st.mode
end

-- The wiring: the ROM's moves, the sync on load and on the option's change.
function EarlyMoves.apply(mod, cache, Options, Forms, Log)
  local st = EarlyMoves.state
  local okM, moves = pcall(cache.data, cache, "moves")
  st.moves = okM and moves or nil
  st.written = {}
  EarlyMoves.Log = Log
  local function sync(save)
    local data = mod.game and mod.game.data
    local mode = EarlyMoves.sync(data, Options.get(save, "movesets"), Forms and Forms.state.defs)
    return mode
  end
  mod.events:on("save.loaded", function(p) sync(p and p.save) end)
  mod.events:on("save.created", function(p) sync(p and p.save) end)
  mod.events:on("game.ready", function() sync(mod.game and mod.game.save) end)
  Options.CHANGED.movesets = function(save) sync(save) end
  if mod.game and mod.game.data then sync(mod.game.save) end
  if Log then Log.say("movesets: MOVESETS, %s", st.moves and "the ROM's moves read" or "no move table") end
end

return EarlyMoves
