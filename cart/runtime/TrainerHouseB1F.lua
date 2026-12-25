-- Viridian's Trainer House by Polished's rules:
-- maps/TrainerHouseB1F.asm and data/events/trainer_house_opponents.asm.
--
-- The engine's TrainerHouse.lua is Crystal's: Cal is the only opponent, and
-- a Mystery Gift visitor (CAL2) is redirected to CAL3.  Polished picks one
-- of six opponents a day with three `callasm` routines of its own:
--
--   * .PickDailyTrainerHouseOpponent (the map's MAPCALLBACK_OBJECTS):
--     wDailyTrainerHouseOpponent, 1 to NUM_TRAINER_HOUSE_OPPONENTS, drawn
--     when it is 0 (the daily reset clears it with the daily flags) and
--     again while the pick is not valid (En wants the three birds caught,
--     Madoka the three beasts); then the room's opponent object takes the
--     class's sprite (BTTrainerClassSprites, LoadTrainerSpriteAsMapObject1).
--   * .GetOpponentName: the trainer's name into the text's buffer.
--   * .LoadOpponentTrainer: the class and id for `startbattle`.
--
-- Polished's ReadTrainerParty has no CAL2 arm, and Polished's class 12 is
-- WILL: the engine's CAL2 redirect would load WILL 3 for his rematch, so
-- the cart turns it off (no Mystery Gift trainer in Polished).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local TrainerHouseB1F = {}

local ROUTINES = Addresses.routines
TrainerHouseB1F.PICK = ROUTINES["TrainerHouseB1FCallback.PickDailyTrainerHouseOpponent"]
TrainerHouseB1F.NAME = ROUTINES["TrainerHouseReceptionistScript.GetOpponentName"]
TrainerHouseB1F.LOAD = ROUTINES["TrainerHouseReceptionistScript.LoadOpponentTrainer"]

-- OPP_CAL .. OPP_MADOKA: class and id (constants/trainer_constants.asm),
-- the class's sprite (data/trainers/sprites.asm), and the check that makes
-- the pick valid.
TrainerHouseB1F.OPPONENTS = {
  { name = "CAL", class = 1, id = 1, sprite = "SPRITE_CHRIS" },
  { name = "CARRIE", class = 2, id = 1, sprite = "SPRITE_KRIS" },
  { name = "JACKY", class = 3, id = 1, sprite = "SPRITE_CRYS" },
  { name = "EUNA", class = 4, id = 1, sprite = "SPRITE_BETA" },
  { name = "EN", class = 0x68, id = 4, sprite = "SPRITE_VETERAN_M", needs = "SpecialBirdsCheck" },
  { name = "MADOKA", class = 0x69, id = 4, sprite = "SPRITE_VETERAN_F", needs = "SpecialBeastsCheck" },
}
-- The room's opponent: the map's first object (TRAINERHOUSEB1F_OPPONENT).
TrainerHouseB1F.OBJECT = 1

-- The day's pick: `current` kept, unless it is 0 or out of range, or not
-- valid; `random(n)` answers 0..n-1; `valid(opponent)` answers the check.
function TrainerHouseB1F.pick(current, random, valid)
  local n = #TrainerHouseB1F.OPPONENTS
  local a = tonumber(current) or 0
  if a < 1 or a > n then a = random(n) + 1 end
  for _ = 1, 1000 do
    local opp = TrainerHouseB1F.OPPONENTS[a]
    if not opp.needs or valid(opp) then return a end
    a = random(n) + 1
  end
  return 1
end

local MODULE = ...

function TrainerHouseB1F.apply(mod, Log)
  local root = MODULE:match("^(.-)[^%.]+$")
  local Specials = require(root .. "Specials")
  local EngineHouse = require("src.world.gen2.TrainerHouse")
  Patch.replace(EngineHouse, "resolveMember", function(_, _, member) return member end)
  Patch.replace(EngineHouse, "customName", function() return nil end)
  local Apricorns = require("src.core.gen2.Apricorns")
  local dailyReset = Patch.original(Apricorns, "dailyReset")
  Patch.wrap(Apricorns, "dailyReset", function(save, ...)
    if type(save) == "table" then save.cartTrainerHouseOpponent = 0 end
    return dailyReset(save, ...)
  end)

  local function world() return mod.game and mod.game.world end
  local function current()
    local w = world()
    local save = w and w.game and w.game.save
    return save and TrainerHouseB1F.OPPONENTS[save.cartTrainerHouseOpponent or 0], save
  end

  TrainerHouseB1F.handlers = {
    [TrainerHouseB1F.PICK] = function(ctx)
      local w = world()
      local save = w and w.game and w.game.save
      if not save then return end
      local vm = ctx and ctx.vm
      save.cartTrainerHouseOpponent = TrainerHouseB1F.pick(save.cartTrainerHouseOpponent,
        function(n) return math.random(0, n - 1) end,
        function(opp)
          local fn = Specials.HANDLERS[opp.needs]
          if not (fn and vm) then return false end
          local keep = vm.scriptVar
          fn(vm)
          local ok = vm.scriptVar ~= 0
          vm.scriptVar = keep
          return ok
        end)
      local opp = TrainerHouseB1F.OPPONENTS[save.cartTrainerHouseOpponent]
      local def = w.map and w.map.def
      local obj = def and def.objects and def.objects[TrainerHouseB1F.OBJECT]
      if obj then obj.sprite = opp.sprite end
    end,
    [TrainerHouseB1F.NAME] = function(ctx)
      local opp = current()
      local w = world()
      if not (opp and w and ctx and ctx.vm) then return end
      local trainers = w.game and w.game.data and w.game.data.trainers
      ctx.vm:setStringBuffer(EngineHouse.name(trainers, w.game.save, opp.class, opp.id) or opp.name)
    end,
    [TrainerHouseB1F.LOAD] = function(ctx)
      local opp = current()
      if not (opp and ctx and ctx.vm) then return end
      ctx.vm.trainer = ctx.vm:lookupTrainer(opp.class, opp.id)
    end,
  }
  if Log then Log.say("Trainer House: Polished's six daily opponents") end
  return true
end

return TrainerHouseB1F
