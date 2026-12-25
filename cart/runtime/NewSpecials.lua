-- The specials that came with Polished 3.3.0, for Specials.HANDLERS.
--
--   ItemManiac_SelectQuantity, MultiplyMoneyByQuantity,
--   TakeItemFromMemWithQuantity   an item maniac buys several at once
--                                 (engine/events/item_maniacs.asm; the
--                                 price and the lists are ItemManiacs.lua's)
--   GetSelectedPokemonHappiness   the happiness of the mon that
--                                 Special_MintTeaPickMon chose (Goldenrod's
--                                 rater looks at any party mon now)
--   UpdateEusineVisibility        where Eusine stands (engine/events/
--                                 eusine.asm): his house, the Tin Tower or
--                                 neither
--   CableCar                      the ride between Route 3 and Mount Moon
--                                 Square (ui/CableCarScene.lua)
local PREFIX = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local NewSpecials = {}

-- constants/event_flags.asm, by position.
NewSpecials.EVENT = {
  FOUGHT_SUICUNE = 717,
  TIN_TOWER_1F_EUSINE = 2154,  -- set: he is not there
  EUSINES_HOUSE_EUSINE = 2156, -- the same
  EUSINE_LEFT_CELADON = 2291,
  EUSINE_HO_OH_ENCOUNTER = 2292,
  EUSINE_HO_OH_FAREWELL = 2293,
}
local EVENT = NewSpecials.EVENT

-- GetEusineState: the latest milestone decides, 4 down to 1; 0 while he is
-- still after Suicune.
NewSpecials.EUSINE_MILESTONES = {
  { state = 4, event = EVENT.EUSINE_HO_OH_FAREWELL },
  { state = 3, event = EVENT.EUSINE_HO_OH_ENCOUNTER },
  { state = 2, event = EVENT.EUSINE_LEFT_CELADON },
  { state = 1, event = EVENT.FOUGHT_SUICUNE },
}
NewSpecials.EUSINE_AT_HOME, NewSpecials.EUSINE_AT_TOWER = 1, 3

function NewSpecials.eusineState(events)
  for _, row in ipairs(NewSpecials.EUSINE_MILESTONES) do
    if events:get(row.event) then return row.state end
  end
  return 0
end

function NewSpecials.placeEusine(events)
  local state = NewSpecials.eusineState(events)
  events:set(EVENT.EUSINES_HOUSE_EUSINE, state ~= NewSpecials.EUSINE_AT_HOME)
  events:set(EVENT.TIN_TOWER_1F_EUSINE, state ~= NewSpecials.EUSINE_AT_TOWER)
  return state
end

local function answer(vm, value) vm.scriptVar = (value or 0) % 256 end

local function worldOf(vm)
  return vm.specials and vm.specials.world
end

-- How many of the chosen item the bag holds, up to the box's 99.
local function chosenCount(vm, state, max)
  local world = worldOf(vm)
  local save = world and world.game and world.game.save
  local item = state.chosenItem
  return math.min(item and save and save.inventory and save.inventory[item.id] or 0, max)
end

local function askQuantity(vm, max)
  local game = worldOf(vm).game
  return require("src.script.gen2.Specials").block(vm, function(done)
    game.stack:push(require("src.ui.QuantityBox").new(game, { max = max, onDone = done }))
  end)
end

local function maniacHandlers(Specials, handlers)
  local state = Specials.state
  function handlers.ItemManiac_SelectQuantity(vm)
    state.chosenQuantity = nil
    local maniacs = state.itemManiacs
    local count = chosenCount(vm, state, maniacs.MAX_QUANTITY)
    if count < 1 then return answer(vm, 0) end
    vm:showRaw(maniacs.HOW_MANY, true)
    state.chosenQuantity = NewSpecials.askQuantity(vm, count)
    answer(vm, state.chosenQuantity and 1 or 0)
  end
  function handlers.MultiplyMoneyByQuantity(vm)
    local total = (state.moneyTemp or 0) * (state.chosenQuantity or 1)
    state.moneyTemp = math.min(total, Specials.MAX_MONEY)
    vm.cartNum = state.moneyTemp
  end
  function handlers.TakeItemFromMemWithQuantity(vm)
    local world, item = worldOf(vm), state.chosenItem
    if world and item then world:takeItem(item.index, state.chosenQuantity or 1) end
    state.chosenItem, state.chosenQuantity = nil, nil
  end
end

-- _FinishSelectedMonCheck leaves the species' name, not the nickname.
local function speciesName(vm, species)
  local world = worldOf(vm)
  local data = world and world.game and world.game.data
  local def = data and data.pokemon and data.pokemon[species]
  return def and def.name or species
end

local function happinessHandler(handlers)
  function handlers.GetSelectedPokemonHappiness(vm)
    local mon = vm.cartMintTeaMon
    if not mon then return answer(vm, 0) end
    vm:setStringBuffer(speciesName(vm, mon.species))
    answer(vm, mon.happiness)
  end
end

local function eusineHandler(handlers)
  function handlers.UpdateEusineVisibility(vm)
    local world = worldOf(vm)
    if world and world.events then answer(vm, NewSpecials.placeEusine(world.events)) end
  end
end

-- wMapGroup decides the way: from the square's station it goes down.
NewSpecials.CABLE_CAR_TOP = "MOUNT_MOON_SQUARE_CABLE_CAR_GATE"

local function cableCarHandler(handlers)
  function handlers.CableCar(vm)
    local world = worldOf(vm)
    local game = world and world.game
    if not (game and game.stack) then return end
    require("src.core.Music").play(game.data, "Music_CableCarRSE", true)
    local hour = world:hour()
    require("src.script.gen2.Specials").block(vm, function(done)
      world:pushScreen("GleamingCableCar", {
        down = world.map and world.map.id == NewSpecials.CABLE_CAR_TOP,
        hour = hour,
        period = require(PREFIX .. "MapPalettes").clockDaytime(hour),
        onDone = function()
          game.stack:pop()
          done()
        end,
      })
    end)
  end
end

-- The box that asks; a field, so that a test can answer it.
NewSpecials.askQuantity = askQuantity

function NewSpecials.install(Specials)
  maniacHandlers(Specials, Specials.HANDLERS)
  happinessHandler(Specials.HANDLERS)
  eusineHandler(Specials.HANDLERS)
  cableCarHandler(Specials.HANDLERS)
end

return NewSpecials
