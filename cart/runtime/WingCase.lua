-- Polished's Wing Case and the wings from the Headbutt trees (phase 7,
-- PR 5b2).
--
-- Polished keeps the six wings out of the bag: wWingAmounts holds a count,
-- at most 999, of each (constants/item_constants.asm, HEALTH_WING 0 to
-- CLEVER_WING 5), behind the Wing Case key item the Ilex Forest Headbutt
-- tutor gives.  The cart keeps them in the save (save.polishedWings, in wing
-- order) and answers the two places that touch them:
--
--   * engine/events/treemons.asm TreeItemEncounter, from AutoHeadbuttScript
--     when the tree's map has a tree set but no mon came out: with the Wing
--     Case, a 6 in 60 roll picks a wing (RandomRange(NUM_WINGS * 10) below
--     NUM_WINGS), 1 to 10 of it unless it already has 999 (the count stops
--     at 999), then _FoundWingsText with the wing's icon and the item sound.
--     A map without a tree set (TREEMON_NO_ENCOUNTER_SET) gives nothing.
--   * engine/items/item_effects.asm WingCase: FixPlayerEVsAndStats, then the
--     party (UseItem_SelectMon_Loop, back to it after every pick), the wing
--     menu, how many (at most 252 at once), CheckEVCap's clamp, the yes/no
--     and the EVs (ui/WingCase.lua is the screen).
--
-- The wings raise EVs one for one: HEALTH is HP, MUSCLE Attack, RESIST
-- Defense, SWIFT Speed, GENIUS Special Attack, CLEVER Special Defense, which
-- is Polished's stat order and battle/Stats.lua's.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local WingCase = {}

WingCase.COUNT = 6
WingCase.CAP = 999
WingCase.MAX_USE = 252         -- MODERN_MAX_EV: the most one use can apply
WingCase.ROLL = WingCase.COUNT * 10
WingCase.MAX_DROP = 10
-- WingCase_MonSelected.MenuItems: Swift Wing (Speed) last.
WingCase.MENU = { 1, 2, 3, 5, 6, 4 }
WingCase.STATS = { "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }

-- The case in the save: six counts.
function WingCase.amounts(save)
  if not save then return nil end
  local wings = save.polishedWings
  if type(wings) ~= "table" then
    wings = {}
    save.polishedWings = wings
  end
  for i = 1, WingCase.COUNT do wings[i] = tonumber(wings[i]) or 0 end
  return wings
end

-- TreeItemEncounter.  `random(n)` answers 0..n-1 (RandomRange).  Returns the
-- wing (1-based) and how many, or nil.
function WingCase.treeDrop(save, random)
  local wings = WingCase.amounts(save)
  if not wings then return nil end
  local roll = random(WingCase.ROLL)
  if roll >= WingCase.COUNT then return nil end
  local wing = roll + 1
  if wings[wing] >= WingCase.CAP then return nil end
  local quantity = random(WingCase.MAX_DROP) + 1
  wings[wing] = math.min(WingCase.CAP, wings[wing] + quantity)
  return wing, quantity
end

-- The name the found line prints: an "s" past one.
function WingCase.foundName(name, quantity)
  if (quantity or 1) > 1 then return (name or "") .. "s" end
  return name or ""
end

-- .have_wings: how many the quantity box offers.
function WingCase.offer(count)
  return math.min(count or 0, WingCase.MAX_USE)
end

-- CheckEVCap, for `want` more EVs in `key` (FixPlayerEVs has run): the EVs
-- that fit, and whether that is fewer than asked.
function WingCase.evCap(evs, key, want, Stats)
  local others = Stats.evTotal(evs) - (evs[key] or 0)
  local max = Stats.MAX_EV
  if (not Stats.evLimit or Stats.evLimit()) and others >= Stats.EV_LIMIT - Stats.MAX_EV then
    max = Stats.EV_LIMIT - others
  end
  local room = max - (evs[key] or 0)
  if want <= room then return want, false end
  return math.max(0, room), true
end

-- The EVs in, the wings out (the stats are the caller's: UpdatePkmnStats).
function WingCase.use(save, mon, wing, quantity)
  local wings = WingCase.amounts(save)
  local key = WingCase.STATS[wing]
  if not (wings and key and mon and mon.statExp) then return false end
  if wings[wing] < quantity then return false end
  mon.statExp[key] = (mon.statExp[key] or 0) + quantity
  wings[wing] = wings[wing] - quantity
  return true
end

-- The Headbutt tree: TreeItemEncounter where the engine's tree found no mon.
-- `io` gives what it needs from the world:
--   hasCase()      the Wing Case key item
--   hasSet()       the map has a tree set
--   random(n)      0..n-1
--   show(wing, quantity)   the found line with the icon and the sound
function WingCase.headbutt(save, io)
  if not (io.hasSet() and io.hasCase()) then return nil end
  local wing, quantity = WingCase.treeDrop(save, io.random)
  if not wing then return nil end
  io.show(wing, quantity)
  return wing, quantity
end

local function defaultRandom(n)
  if love and love.math and love.math.random then return love.math.random(n) - 1 end
  return math.random(n) - 1
end

function WingCase.apply(mod, cache, Log)
  local MODULE_ROOT = (MODULE or ""):gsub("WingCase$", "")
  local ok, ui = pcall(cache.data, cache, "wing_ui")
  if not (ok and type(ui) == "table" and ui.texts) then
    if Log then Log.say("wing case: none (no wing_ui in the cache)") end
    return false
  end
  local romText = (select(2, pcall(cache.data, cache, "rom_text"))) or {}
  local names = (select(2, pcall(cache.data, cache, "names"))) or {}
  local wingNames = {}
  for i = 1, WingCase.COUNT do wingNames[i] = (names.wings or {})[i - 1] or ("Wing " .. i) end
  local state = { cache = cache, ui = ui, romText = romText, names = wingNames }
  WingCase.state = state

  local Items = require(MODULE_ROOT .. "Items")
  local ItemUse = require(MODULE_ROOT .. "ItemUse")
  local ItemIcon = require(MODULE_ROOT .. "ui.ItemIcon")
  local Encounter = require("src.battle.gen2.Encounter")
  local World = require("src.world.gen2.World")

  -- The wing's icon in the found line: WingIcon in WingIconPalettes' colours.
  function state.icon(wing)
    local pair = ui.colors and ui.colors[wing]
    if not (pair and pair[1] and pair[2]) then return nil end
    return { label = ui.icon or "WingIcon",
      colors = { ItemIcon.WHITE, pair[1], pair[2], ItemIcon.BLACK } }
  end

  local function hasCase(save)
    local inv = save and save.inventory
    return inv ~= nil and (inv[Items.engineId("WING_CASE")] or 0) > 0
  end
  state.hasCase = hasCase

  -- World:updateHeadbutt shows the "nothing" line for anything but
  -- "battle"; a wing found answers "battle" so its own line stands alone.
  local tryHeadbutt = Patch.original(World, "tryHeadbutt")
  Patch.wrap(World, "tryHeadbutt", function(self, cx, cy, ...)
    local result = tryHeadbutt(self, cx, cy, ...)
    if result ~= "nothing" then return result end
    local game, map = self.game, self.map
    local save = game and game.save
    local found = WingCase.headbutt(save, {
      hasCase = function() return hasCase(save) end,
      hasSet = function()
        return map ~= nil and Encounter.treeSet(self.encounters, map.id) ~= nil
      end,
      random = function(n) return (self.wingRandom or defaultRandom)(n) end,
      show = function(wing, quantity)
        local text = ItemUse.line(romText, "_FoundWingsText", quantity,
          WingCase.foundName(wingNames[wing], quantity))
        ItemIcon.armed = { icon = state.icon(wing) }
        self:playSfxNamed("Sfx_Item", 0x01)
        self:showText(text)
        if Log then Log.say("wing case: %d %s from the tree", quantity, wingNames[wing]) end
      end,
    })
    if found then return "battle" end
    return result
  end)

  require(MODULE_ROOT .. "ui.WingCase").patch(state, WingCase, Log, mod)
  if Log then Log.say("wing case: the wings from the Headbutt trees, the case from the pack") end
  return true
end

return WingCase
