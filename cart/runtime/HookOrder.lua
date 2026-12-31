-- The order of the cart's links on the engine's hook chains.
--
-- `Hooks:wrap` (the engine's src/mods/Hooks.lua) appends a link and sorts
-- the chain by priority with table.sort, highest first: the highest runs
-- outermost (first in, last out) and the lowest sits next to the engine's
-- own function.  The default priority is 0 and table.sort is not stable, so
-- two links at the same priority keep no order: adding one link anywhere
-- can reorder the others.  That is how WildAi's `script.command` link moved
-- Inver's outside ScriptLink's (docs/dev/ai-wild.md, "The hook order
-- bug").
--
-- So every link the cart wraps states its priority here, by chain and by
-- the module's name, and passes HookOrder.of(chain, key) as the third
-- argument of mod.hooks:wrap.  Inside a chain the values are distinct.  A
-- chain with more than one of the cart's links never uses 0, so a third
-- party's link at the default sits at a known place: above every negative
-- value of ours and below every positive one.  The values leave gaps of at
-- least 5, so a third party can also sit between two of ours.
--
-- tests/polished_cart_hookorder_test.lua reads every mod.hooks:wrap call
-- under cart/runtime and fails on a call without HookOrder.of, a key that
-- is not here, a key here that no call uses, or two equal values in a chain.
-- HookOrder.of itself throws on a key that is not here, so a link cannot be
-- registered without its place.
--
-- docs/dev/phase34.md, "The order of the hooks", has the reading
-- behind each chain's order: which pairs depend on it and why.
local HookOrder = {}

HookOrder.CHAINS = {
  -- Script commands.  The outer links read Polished's numbers; ScriptLink
  -- turns them into the engine's; the links inside it read the engine's.
  ["script.command"] = {
    CandyJar = 40,     -- the jar's own commands, before anything renames them
    TextBuffers = 35,  -- Polished's string buffers
    BattleTypes = 30,  -- Polished's battle types -> the engine's (loadvar)
    Forms = 25,        -- a form on loadwildmon/givepoke/giveegg, read off Polished's row
    BugContest = 20,   -- the contest's prize (readmem, then the 0xff item)
    Grottoes = 15,     -- the grotto's asm, item and mon
    ScriptLink = 10,   -- Polished's numbering -> the engine's
    Scaling = 7,       -- WILD SCALING on a scripted loadwildmon (the engine's index)
    WildAi = 5,        -- only watches which battle comes next
    Inver = -5,        -- inside BattleTypes and ScriptLink: hands the engine an index
    ItemIcon = -10,    -- arms the icon around the engine's own give
    SpeakerTab = -15,  -- arms a trainer's name tab around trainertext
  },
  -- Papermon's scene asks whether the HUD shows: the last moment to reach its
  -- tables before it prepares a frame, so the cart's link goes first.
  ["battle.status_hud_visible"] = { Papermon = 10 },
  -- Its moves two by two: the arrows follow the cards.
  ["battle.move_grid_navigation"] = { Papermon = 10 },
  -- A trainer's party: the cart's own fighters return their party first;
  -- the visitors raise what comes back; Shinies marks the dressed team and
  -- Nicknames names the rivals' Pokemon on it;
  -- Identity dresses every party last.
  ["trainer.party"] = {
    Wanderer = 60,
    Heist = 55,
    Challenger = 50,
    HouseVisitors = 40,
    Shinies = 20,      -- reads the team Identity dressed and the challenge step grew
    Nicknames = 18,    -- the same team; never over a nickname the row has
    Identity = 10,
  },
  -- A wild roll.  WildRolls' outer link resolves the evening's list for
  -- every other link; Forms reads the encounter the abilities kept (a
  -- refused roll pends no form); the surf's levels go in before WILD
  -- SCALING reads them.
  ["encounter.roll"] = {
    WildRolls = 100,
    Forms = 20,
    TrainerPikachu = 15, -- Yellow Forest's form Pikachu: on the encounter Forms reads
    FieldAbilities = 10,
    Scaling = -10,
    WildRollsSurf = -20,
  },
  ["encounter.fishing"] = {
    Forms = 20,        -- the group's form, on the bite the scaling evolved
    Scaling = 10,
    Fishing = -10,     -- replaces the engine's roll: never calls next
  },
  -- Damage: the split's category first, then Polished's formula, which
  -- replaces the engine's when it has an answer.
  ["battle.damage"] = {
    MoveSplit = 20,
    Rules = -10,
  },
  -- Solar Beam under Mega Sol.
  ["battle.charge_required"] = { Abilities = 10 },
  -- Experience: Solo first (only the solo is paid), then Polished's award,
  -- which replaces the engine's and never calls next.
  ["battle.exp_award"] = {
    Runs = 20,
    Experience = -10,
  },
  ["ui.options.rows"] = { TextSpeed = 35, BoxCard = 30, Options = 20, Runs = 10 },
  ["ui.pc.items"] = { MysteryGift = 20, Guide = 10, House = 5 },
  ["ui.start_menu.items"] = { MenuStrings = 30, DexNav = 20, Storage = 10 },
  ["ui.party.submenu"] = { Relearn = 10, FieldMoveRules = 5 },
  -- Using an item, in the order the wraps of
  -- BattleState.useItem and PackMenu.useSelected had: the refusals before
  -- the SELECT record, so a refused item is not recorded; Trial Isle's lock
  -- before the key items, which take only their own id in the field pack.
  ["item.use"] = {
    Rogue = 40,        -- Trial Isle's locked bag (field pack)
    Runs = 30,         -- No Items, Monotype's ball (battle)
    Nuzlocke = 20,
    HouseDummy = 15,   -- no ball at the dummy
    QuickItem = 10,
    Balls = 5,         -- a ball at a foe in Fly or Dig (after the record, as before)
    TmRadar = 2,       -- the TM Radar opens the missing list (before "isn't the time")
    ItemUse = 1,       -- the Poke Doll in battle, the "isn't the time" key items
    CandyJar = -5,
    TypeChart = -10,
    WingCase = -15,
  },

  -- Chains with one link of the cart's: the engine's default, as before.
  ["ui.title_menu.items"] = { NewGame = 5, OldSaves = -5 },  -- the rows' names, the 1.0 save row
  ["intro.oak_speech.build"] = { NewGame = 0 },
  ["player.sprite"] = { NewGame = 0 },
  ["save.new_game"] = { Boot = 0 },
  ["pokemon.sprite"] = { Forms = 0 },
  ["breeding.compatibility"] = { DayCare = 0 },
  ["fieldmove.eligibility"] = { FieldMoveRules = 0 },
  ["movement.speed"] = { FieldMoveRules = 0 },
  ["battle.enemy_action"] = { Ai = 0 },
  ["battle.enemy_switch_or_item"] = { Ai = 0 },
  ["battle.crit"] = { Rules = 0 },
  ["battle.accuracy"] = { Rules = 0 },
  ["exp.gain"] = { Experience = 0 },
  ["battle.catch_exp"] = { Experience = 0 },
  ["shiny.roll"] = { Identity = 0 },
  ["gender.roll"] = { Identity = 0 },
  ["held_item.trigger"] = { HeldItems = 0 },
  ["catch.rate"] = { Balls = 0 },
  ["music.select"] = { Stations = 0 },
}

-- The priority of `key`'s link on `chain`.  Throws when the table has no
-- place for it: a new link is added here first.
function HookOrder.of(chain, key)
  local links = HookOrder.CHAINS[chain]
  local value = links and links[key]
  if type(value) ~= "number" then
    error(("HookOrder: no place for %s on %s (cart/runtime/HookOrder.lua)"):format(
      tostring(key), tostring(chain)), 2)
  end
  return value
end

-- Problems with the table itself: equal values inside a chain, or 0 on a
-- chain with more than one link.  Empty when the table is sound.
function HookOrder.problems(chains)
  chains = chains or HookOrder.CHAINS
  local out = {}
  local names = {}
  for name in pairs(chains) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local seen, count = {}, 0
    local keys = {}
    for key in pairs(chains[name]) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
      local value = chains[name][key]
      count = count + 1
      if type(value) ~= "number" then
        out[#out + 1] = ("%s: %s has no number"):format(name, key)
      elseif seen[value] then
        out[#out + 1] = ("%s: %s and %s share %s"):format(name, seen[value], key, tostring(value))
      else
        seen[value] = key
      end
    end
    if count > 1 and seen[0] then
      out[#out + 1] = ("%s: %s sits at 0, the default, on a chain of %d"):format(name, seen[0], count)
    end
  end
  return out
end

-- The chain's keys from outermost to innermost.
function HookOrder.order(chain)
  local keys = {}
  for key in pairs(HookOrder.CHAINS[chain] or {}) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b) return HookOrder.CHAINS[chain][a] > HookOrder.CHAINS[chain][b] end)
  return keys
end

return HookOrder
