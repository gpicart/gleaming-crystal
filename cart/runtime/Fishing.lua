-- Polished's fishing.
--
-- The engine fishes through World:rollFishing: the map's `fishGroup` (a field
-- of the map record), the group's bite chance, then the rod's list of the
-- group, rolled by the `encounter.fishing` hook.  Polished's groups are in the
-- cache (encounters.lua: fishGroups, fishMaps, timeFish, fishItems, read from
-- data/wild/fish.asm and FishMonMaps), and differ from Crystal's three ways:
--
--   * the map's group is not in the map header but in FishMonMaps, so the
--     cart writes each map's `fishGroup` into the engine's map records
--     (game.data.gen2Maps, the cart's own maps since phase 2);
--   * a row is picked when the roll is at most its chance (`cp [hl]` then
--     `jr z` and `jr c`), one more than the engine's "less than"; and a row
--     with species 0 is Corsola in the morning and day, Staryu in the evening
--     and night (.TimeEncounter);
--   * when the bite misses, the same roll under the group's second chance
--     hooks an item instead: a Pearl on the Old Rod, a Big Pearl on the Good
--     Rod, a Bottle Cap on the Super Rod one time in ten (.Fish, FishItems,
--     Script_GotAnItem with `verbosegiveitem`).
--
-- Mechanisms: the `encounters` registry (fishGroups), the `encounter.fishing`
-- hook (the row pick), a write of `fishGroup` into the engine's map records,
-- and wraps of World:rollFishing and World:updateFishing for the hooked item
-- (docs/dev/cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Fishing = {}

Fishing.RODS = { OLD_ROD = "old", GOOD_ROD = "good", SUPER_ROD = "super" }

-- The registry's rows: Polished's chances as they are, the species-0 row as
-- the engine's day/nite slots.
function Fishing.groups(polished)
  local out = {}
  local time = polished.timeFish or {}
  for id, group in pairs(polished.fishGroups or {}) do
    local row = { id = id, index = group.index, chance = group.chance or 0 }
    for _, rod in ipairs({ "old", "good", "super" }) do
      local list = {}
      for _, slot in ipairs(group[rod] or {}) do
        if slot.species then
          list[#list + 1] = { chance = slot.chance, level = slot.level, species = slot.species }
        else
          list[#list + 1] = { chance = slot.chance, level = slot.level, species = 0,
            day = { species = time.day or "CORSOLA", level = slot.level },
            nite = { species = time.night or "STARYU", level = slot.level } }
        end
      end
      row[rod] = list
    end
    out[id] = row
  end
  return out
end

-- Polished's period as .TimeEncounter reads it: EVE and NITE are night.
function Fishing.isNight(tod)
  return tod == "NITE" or tod == "EVE" or tod == "DARK"
end

-- .Fish's row pick on a group row: the first row whose chance is at least the
-- roll.  `random(n)` answers 0..n-1.
function Fishing.pick(groupRow, rod, tod, random)
  local list = groupRow and groupRow[rod]
  if not list or #list == 0 then return nil end
  local value = random(256)
  for _, row in ipairs(list) do
    if value <= (row.chance or 0) then
      local slot = row
      if row.species == 0 or row.species == nil then
        slot = Fishing.isNight(tod) and row.nite or row.day
      end
      if not slot or not slot.species or slot.species == 0 then return nil end
      return { species = slot.species, level = slot.level }
    end
  end
  return nil
end

-- The fishing chain.  The level of `species` on the rod's
-- list of `groupRow` at `tod` (the first row that gives it), or nil when
-- the list does not have it.
function Fishing.levelOf(groupRow, rod, tod, species)
  local list = groupRow and groupRow[rod]
  if not (list and species) then return nil end
  for _, row in ipairs(list) do
    local slot = row
    if row.species == 0 or row.species == nil then
      slot = Fishing.isNight(tod) and row.nite or row.day
    end
    if slot and slot.species == species then return slot.level or row.level end
  end
  return nil
end

-- The chance in a hundred that a bite is the chained species: 30 plus 2 per
-- count, up to 70.
Fishing.CHAIN_BASE, Fishing.CHAIN_STEP, Fishing.CHAIN_MAX = 30, 2, 70
function Fishing.chainChance(count)
  count = tonumber(count) or 0
  return math.min(Fishing.CHAIN_MAX, Fishing.CHAIN_BASE + Fishing.CHAIN_STEP * count)
end

-- The roll with the chain: `roll` is the bite (or nil); `chain` the
-- DexNav's chain ({ species, count }) or nil.  When the chain's species is
-- on the rod's list, the bite becomes it with chainChance(count) in a
-- hundred.  Returns the roll, and whether the chain's species was on the
-- list.
function Fishing.withChain(roll, groupRow, rod, tod, chain, random)
  if not (chain and chain.species) then return roll, false end
  local level = Fishing.levelOf(groupRow, rod, tod, chain.species)
  if not level then return roll, false end
  if roll and roll.species ~= chain.species and random(100) < Fishing.chainChance(chain.count) then
    return { species = chain.species, level = level, chained = true }, true
  end
  return roll, true
end

-- The item half of .Fish, given that the bite missed: the roll (which was at
-- least the bite chance) is under the item chance with probability
-- (item - bite) / (256 - bite); the Super Rod then needs a 1 in 10.
function Fishing.hookedItem(group, rod, items, random)
  if not group then return nil end
  local bite, item = group.chance or 0, group.itemChance or 0
  if item <= bite or bite >= 256 then return nil end
  if random(256 - bite) >= item - bite then return nil end
  if rod == "super" and random(10) ~= 0 then return nil end
  return items and items[rod] or nil
end

local function random(n) return love and love.math and love.math.random(0, n - 1) or math.random(0, n - 1) end

-- Writes each map's group into the engine's map records.  Returns the count.
function Fishing.placeOnMaps(maps, fishMaps)
  local n = 0
  for mapId, group in pairs(fishMaps or {}) do
    local def = maps and maps[mapId]
    if type(def) == "table" then
      def.fishGroup = group
      n = n + 1
    end
  end
  return n
end

-- The hooked item's cast: the same bite and emote as a Pokemon, then the
-- item, through the VM's verbosegiveitem (by Polished's number, as every
-- script operand is).
Fishing.BITE_FRAMES = 40

function Fishing.patchWorld(World, state)
  local rollFishing = Patch.original(World, "rollFishing")
  Patch.wrap(World, "rollFishing", function(self, rod, ...)
    local outcome, wild = rollFishing(self, rod, ...)
    if outcome ~= "nibble" then return outcome, wild end
    local def = self.maps and self.map and self.maps[self.map.id]
    local group = def and state.groups[def.fishGroup]
    local item = Fishing.hookedItem(group, Fishing.RODS[rod] or rod, state.items, state.random or random)
    local data = self.game and self.game.data
    local itemDef = item and data and data.items and data.items[item]
    if not itemDef then return outcome, wild end
    -- The script's item operand is in Polished's numbering (ScriptLink
    -- turns `verbosegiveitem` operands into engine ids).
    state.hooked = itemDef.polishedIndex or itemDef.index
    state.stats.items = state.stats.items + 1
    return "item", nil
  end)

  local updateFishing = Patch.original(World, "updateFishing")
  Patch.wrap(World, "updateFishing", function(self, ...)
    local st = self.fishing
    if not (st and st.outcome == "item") then return updateFishing(self, ...) end
    if self.textbox or self.choicebox then return end
    if st.phase == "cast" and st.timer <= 0 then
      st.phase = "bite"
      st.timer = Fishing.BITE_FRAMES
      if self.showEmote then self:showEmote(0, 0, Fishing.BITE_FRAMES) end
      return
    end
    if st.phase == "bite" and st.timer <= 0 then
      self.fishing = nil
      if self.player then
        self.player.fishing, self.player.fishingState, self.player.spriteYOffset = nil, nil, 0
      end
      local index = state.hooked
      state.hooked = nil
      if index then
        self.queuedScript = {
          { op = "opentext" },
          { op = "verbosegiveitem", item = index, quantity = 1, args = { index, 1 } },
          { op = "closetext" },
          { op = "end" },
        }
      end
      return
    end
    -- The timers run as the engine's do.
    st.timer = st.timer - 1
    if self.player then
      self.player.spriteYOffset = (st.phase == "bite" and st.timer % 2 == 1) and 1 or 0
    end
  end)
end

Fishing.state = { groups = {}, items = {}, stats = { maps = 0, items = 0 } }

function Fishing.apply(mod, cache, Log)
  local polished = cache:data("encounters") or {}
  local state = Fishing.state
  local items = {}
  for rod, id in pairs(polished.fishItems or {}) do items[rod] = id end
  state.items = items
  state.groups = polished.fishGroups or {}
  local groups = Fishing.groups(polished)
  local ok, err = pcall(mod.content.encounters.override, mod.content.encounters, "fishGroups", groups)
  if not ok and Log then Log.say("fishing: the groups were refused: %s", tostring(err)) end

  mod.hooks:wrap("encounter.fishing", function(_, rod, _, candidates, ctx)
    local r = state.random or random
    local tod = ctx and (ctx.tod or ctx.daytime)
    rod = Fishing.RODS[rod] or rod
    local roll = Fishing.pick(candidates, rod, tod, r)
    -- The DexNav's chain on the rod.
    local chain = state.chain and state.chain(mod.game and mod.game.save)
    local onList
    roll, onList = Fishing.withChain(roll, candidates, rod, tod, chain, r)
    state.fished = roll and { species = roll.species, chainOnList = onList } or nil
    return roll
  end, HookOrder.of("encounter.fishing", "Fishing"))
  Fishing.patchWorld(require("src.world.gen2.World"), state)

  local placed = false
  local function place()
    if placed then return end
    local data = mod.game and mod.game.data
    if not (data and data.gen2Maps) then return end
    placed = true
    state.stats.maps = Fishing.placeOnMaps(data.gen2Maps, polished.fishMaps)
    if Log then Log.say("fishing: %d maps given Polished's fish groups", state.stats.maps) end
  end
  mod.events:on("game.ready", place)
  mod.events:on("map.entered", place)
  local n = 0
  for _ in pairs(groups) do n = n + 1 end
  if Log then Log.say("fishing: %d of Polished's fish groups%s", n, ok and "" or " (refused)") end
  return { groups = n, ok = ok }
end

return Fishing
