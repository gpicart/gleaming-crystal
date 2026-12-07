-- Who learns the ROM's 31 tutor moves in play (docs/dev/tm-tutor-egg-plan.md,
-- PR 4; cart/runtime/teachables/Tutors.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/teachtutors.lua
--
--   1. Under MOVESETS GLEAMING the species records carry the new lists:
--      the world's tutors (the engine's MoveTutor.canLearn) say Tyranitar
--      can learn Knock Off; nobody loses a ROM tutor move (Dragonite keeps
--      Double-Edge, Scizor Fire Punch).
--   2. Under POLISHED Tyranitar's Knock Off is gone again.
--   3. The Tutor Master with Jasmine's badge (Knock Off's) offers Knock Off
--      to a Tyranitar under GLEAMING only; with every badge he offers
--      Double-Edge to a Dragonite in both modes.
--
-- Stand-ins, all logged: the badges, the MOVESETS option, the Pokemon.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local MoveTutor = require("src.ui.gen2.MoveTutor")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end
local function has(list, id)
  for _, x in ipairs(list or {}) do if x == id then return true end end
  return false
end

return function(game)
  L.open("teachtutors")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local Options = module("runtime.Options", "CHANGED")
  local Master = require("mods.gleaming_crystal.runtime.TutorMaster")
  L.check(Options and Master, "the cart's modules are loaded")

  local function can(species, move) return MoveTutor.canLearn(data.pokemon[species], move) end

  -- ------------------------------------------------ 1 and 2: the lists
  local function lists(mode)
    Options.set(save, "movesets", mode)
    L.say("stand-in: MOVESETS %s", mode:upper())
    local g = mode == "gleaming"
    L.check(can("TYRANITAR", "KNOCK_OFF") == g, "%s: Tyranitar %s Knock Off", mode, g and "learns" or "does not learn")
    L.check(can("DRAGONITE", "DOUBLE_EDGE"), "%s: Dragonite learns Double-Edge", mode)
    L.check(can("SCIZOR", "FIRE_PUNCH"), "%s: Scizor learns Fire Punch", mode)
    L.check(can("FORRETRESS", "ZAP_CANNON"), "%s: Forretress keeps Zap Cannon", mode)
    L.check(can("SNORLAX", "BODY_SLAM"), "%s: Snorlax keeps Body Slam", mode)
  end
  lists("gleaming")
  lists("polished")

  -- ------------------------------------------------ 3: the Tutor Master
  local NAMES = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
  local KANTO = { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }
  local function badges(list)
    save.player.badges, save.player.kantoBadges = {}, {}
    for _, b in ipairs(list) do
      if has(KANTO, b) then save.player.kantoBadges[b] = true else save.player.badges[b] = true end
    end
    L.say("stand-in: badges %s", table.concat(list, ","))
  end
  local tyranitar = Mon.new(data, "TYRANITAR", 55)
  local dragonite = Mon.new(data, "DRAGONITE", 55)
  L.say("stand-in: Tyranitar and Dragonite, level 55")

  badges({ "MINERAL" })
  for _, mode in ipairs({ "gleaming", "polished" }) do
    Options.set(save, "movesets", mode)
    local offered = Master.movesFor(data, save, tyranitar)
    L.check(has(offered, "KNOCK_OFF") == (mode == "gleaming"), "%s, Jasmine's badge: Knock Off %s (%s)", mode,
      mode == "gleaming" and "offered" or "not offered", table.concat(offered, ","))
  end

  local all = {}
  for _, b in ipairs(NAMES) do all[#all + 1] = b end
  for _, b in ipairs(KANTO) do all[#all + 1] = b end
  badges(all)
  for _, mode in ipairs({ "gleaming", "polished" }) do
    Options.set(save, "movesets", mode)
    local offered = Master.movesFor(data, save, dragonite)
    L.check(has(offered, "DOUBLE_EDGE"), "%s, every badge: Dragonite is offered Double-Edge (%s)", mode,
      table.concat(offered, ","))
  end
  Options.set(save, "movesets", "gleaming")

  L.pass("the ROM's tutor moves follow MOVESETS: the world's tutors and the Tutor Master")
end
