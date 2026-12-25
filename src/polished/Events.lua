-- Event tables no screen owns: Wonder Trade's (phase 7, PR 6) and the
-- Battle Tower's (phase 14, PR 6).
--
-- engine/events/wonder_trade.asm reads four tables, all in its own bank:
--
--   ValidPokemonLevels     data/pokemon/valid_levels.asm: `db min, max` per
--                          species, NUM_SPECIES rows in species order
--   WonderTradeOTNames1/2  data/events/wonder_trade/ot_names.asm: 256
--                          names of PLAYER_NAME_LENGTH - 1 each
--   WonderTradeBaseItems   data/events/wonder_trade/held_items.asm: 18 and
--   WonderTradeRareItems   11 item bytes, GetScaledItemReward's two tables
--
-- The cache keeps them as species and item names, so the cart never needs
-- the indices.
local Events = {}

Events.OT_NAMES = 256
Events.OT_NAME_LENGTH = 7 -- PLAYER_NAME_LENGTH - 1: no terminator is stored
Events.BASE_ITEMS, Events.RARE_ITEMS = 18, 11

function Events:extractWonderTrade()
  self:beginStage("Wonder Trade data")
  local consts = self.manifest.constants or {}
  local species = consts.speciesOrder or {}
  local items = (consts.items or {}).itemOrder or {}
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:ValidPokemonLevels, WonderTradeOTNames1/2, WonderTradeBaseItems, WonderTradeRareItems",
    levels = {}, otNames = { {}, {} }, baseItems = {}, rareItems = {},
  }
  pcall(function()
    local at = self:symbol("ValidPokemonLevels")
    for i, id in ipairs(species) do
      local min = self.rom:byte(at.bank, at.address + (i - 1) * 2)
      local max = self.rom:byte(at.bank, at.address + (i - 1) * 2 + 1)
      out.levels[i] = { species = id, min = min, max = max }
    end
  end)
  for list = 1, 2 do
    pcall(function()
      local at = self:symbol("WonderTradeOTNames" .. list)
      for i = 0, Events.OT_NAMES - 1 do
        out.otNames[list][i + 1] = self.text:string(at.bank, at.address + i * Events.OT_NAME_LENGTH,
          Events.OT_NAME_LENGTH)
      end
    end)
  end
  -- An item byte is itemOrder's index - 1 (itemOrder[1] is NO_ITEM).
  local function itemTable(label, count, into)
    pcall(function()
      local at = self:symbol(label)
      for i = 0, count - 1 do
        local id = items[self.rom:byte(at.bank, at.address + i) + 1]
        into[i + 1] = (id and id ~= "NO_ITEM") and id or false
      end
    end)
  end
  itemTable("WonderTradeBaseItems", Events.BASE_ITEMS, out.baseItems)
  itemTable("WonderTradeRareItems", Events.RARE_ITEMS, out.rareItems)
  self:write("wonder_trade", out)
  return out
end

-- The in-game trades (auto-audits plan, PR 4): data/events/npc_trades.asm,
-- NPCTRADE_STRUCT_LENGTH (32) bytes a row, NUM_NPC_TRADES (9) rows.  The
-- engine's NpcTrade reads Crystal's seven rows from events.lua; Polished
-- changed every mon and added Hari (7) and Jeeves (8).
--
--   dialog       db, a TRADE_DIALOGSET_* (Polished's order: GIRL is 3)
--   give, get    dp: species, then the form byte (bit 7 the gender,
--                FORM_MASK the form; NO_FORM on `give` takes any form)
--   nickname     MON_NAME_LENGTH (11) rawchar, `@` padded
--   dvs          3 bytes, as the party struct keeps them
--   personality  1 byte: shiny bit, ability (bits 5-6), nature
--   ball, item   item bytes
--   otId         dw, little-endian
--   otName       PLAYER_NAME_LENGTH - 1 (7) rawchar, then one pad byte
Events.NPC_TRADES = 9
Events.NPC_TRADE_SIZE = 32
Events.TRADE_DIALOGSETS = { [0] = "TRADE_DIALOGSET_COLLECTOR", "TRADE_DIALOGSET_HAPPY",
  "TRADE_DIALOGSET_NEWBIE", "TRADE_DIALOGSET_GIRL" }

function Events:extractNpcTrades()
  self:beginStage("In-game trades")
  local consts = self.manifest.constants or {}
  local items = (consts.items or {}).itemOrder or {}
  local function item(byte)
    local id = items[byte + 1]
    return (id and id ~= "NO_ITEM") and id or nil
  end
  local out = { generation = 2, engine = "polished", source = "ROM:NPCTrades", trades = {} }
  local ok, err = pcall(function()
    local at = self:symbol("NPCTrades")
    local rom = self.rom
    for i = 0, Events.NPC_TRADES - 1 do
      local a = at.address + i * Events.NPC_TRADE_SIZE
      local function b(o) return rom:byte(at.bank, a + o) end
      local give, giveForm = self:readDp(b(1), b(2))
      local get, getForm, _, female = self:readDp(b(3), b(4))
      out.trades[i + 1] = {
        id = i,
        dialog = Events.TRADE_DIALOGSETS[b(0)] or b(0),
        give = give, giveForm = giveForm,
        get = get, getForm = getForm, female = female,
        nickname = self.text:string(at.bank, a + 5, 11),
        dvs = { b(16), b(17), b(18) },
        personality = self:readPersonality(b(19)),
        -- PARK_BALL EQU NO_ITEM: a ball byte of 0 is the Park Ball.
        ball = item(b(20)) or "PARK_BALL",
        item = item(b(21)),
        otId = rom:word(at.bank, a + 22),
        otName = self.text:string(at.bank, a + 24, Events.OT_NAME_LENGTH),
        -- NPCTrade checks the species and the form, never the gender.
        gender = "TRADE_GENDER_EITHER",
      }
    end
  end)
  if not ok then out.error = tostring(err) end
  self:write("npc_trades", out)
  return out
end

-- The Battle Tower's data (phase 14, PR 6), engine/events/battle_tower/*.asm
-- and data/battle_tower/*.asm:
--
--   BattleTowerTrainers    10-byte rows: a 9-byte name (rawchar, `@`
--                          padded) and the trainer class; 132 trainers,
--                          then the Tycoon (Palmer) and the Head (Thorton)
--   BattleTowerTierTable   8 rows of two bytes, three 2-bit tiers each
--                          (BT_GetTierTable, NewRentalTeam)
--   BattleTowerMons        BATTLETOWER_NUM_TIERS tiers of 9-byte sets, each
--                          tier closed by $ff: `dp` species and form (bit 7
--                          the gender), item, four moves, a DV spread index,
--                          the personality byte (ability and nature)
--   BattleTower_DVSpreads  three bytes per spread, two DVs each
--   BTTrainerClassSprites  one sprite per class, from class 1
--                          (LoadTrainerSpriteAsMapObject1)
--   BTTrainerClassGenders  a bit array from class 1: set is female
--   BT*TrainerTexts        three tables (greeting, player lost, player won)
--                          of pointers to `text_farend` stubs; kept as the
--                          labels the stubs point at, which rom_text holds
--   UberMons               `dp` rows closed by 0: banned from the Tower
Events.BT_TRAINERS = 134
Events.BT_TIER_ROWS = 8
Events.BT_TIERS = 4
Events.BT_SET_SIZE = 9
Events.BT_NAME_LENGTH = 9
Events.TX_FAR = 8

function Events:extractBattleTower()
  self:beginStage("Battle Tower data")
  local consts = self.manifest.constants or {}
  local items = (consts.items or {}).itemOrder or {}
  local moves = consts.moveOrder or {}
  local classes = consts.trainerClassOrder or {}
  local sprites = consts.spriteOrder or {}
  local out = {
    generation = 2,
    engine = "polished",
    source = "ROM:BattleTowerTrainers, BattleTowerTierTable, BattleTowerMons, BattleTower_DVSpreads, "
      .. "BTTrainerClassSprites, BTTrainerClassGenders, BT*TrainerTexts, UberMons",
    trainers = {}, tierTable = {}, tiers = {}, classSprites = {}, classFemale = {}, texts = {}, banned = {},
  }
  local rom = self.rom
  pcall(function()
    local at = self:symbol("BattleTowerTrainers")
    for i = 0, Events.BT_TRAINERS - 1 do
      local base = at.address + i * (Events.BT_NAME_LENGTH + 1)
      local name = self.text:string(at.bank, base, Events.BT_NAME_LENGTH)
      local class = rom:byte(at.bank, base + Events.BT_NAME_LENGTH)
      out.trainers[i + 1] = { name = name, class = classes[class + 1] or class }
    end
  end)
  pcall(function()
    local at = self:symbol("BattleTowerTierTable")
    for i = 0, Events.BT_TIER_ROWS - 1 do
      out.tierTable[i + 1] = { rom:byte(at.bank, at.address + i * 2), rom:byte(at.bank, at.address + i * 2 + 1) }
    end
  end)
  local spreads = {}
  local function spread(index)
    if spreads[index] == nil then
      local at = self:symbol("BattleTower_DVSpreads")
      local b = rom:bytes(at.bank, at.address + index * 3, 3)
      spreads[index] = {
        hp = math.floor(b[1] / 16), atk = b[1] % 16, def = math.floor(b[2] / 16), spe = b[2] % 16,
        sat = math.floor(b[3] / 16), sdf = b[3] % 16,
      }
    end
    return spreads[index]
  end
  pcall(function()
    local at = self:symbol("BattleTowerMons")
    local address = at.address
    for tier = 1, Events.BT_TIERS do
      local sets = {}
      while rom:byte(at.bank, address) ~= 0xff and #sets < 512 do
        local b = rom:bytes(at.bank, address, Events.BT_SET_SIZE)
        local species, form, formId, female = self:readDp(b[1], b[2])
        local set = { species = species, form = form, formId = formId, gender = female and "FEMALE" or "MALE",
          moves = {}, dvSpread = b[8], dvs = spread(b[8]), personality = self:readPersonality(b[9]) }
        local item = items[b[3] + 1]
        if b[3] ~= 0 and item then set.item = item end
        for m = 4, 7 do
          if b[m] ~= 0 then set.moves[#set.moves + 1] = moves[b[m]] or b[m] end
        end
        sets[#sets + 1] = set
        address = address + Events.BT_SET_SIZE
      end
      out.tiers[tier] = sets
      address = address + 1
    end
  end)
  local nClasses = consts.numTrainerClasses or 0
  pcall(function()
    local at = self:symbol("BTTrainerClassSprites")
    for c = 1, nClasses do
      local id = rom:byte(at.bank, at.address + c - 1)
      out.classSprites[classes[c + 1] or c] = sprites[id + 1] or id
    end
  end)
  pcall(function()
    local at = self:symbol("BTTrainerClassGenders")
    for c = 1, nClasses do
      local bit = c - 1
      local byte = rom:byte(at.bank, at.address + math.floor(bit / 8))
      out.classFemale[classes[c + 1] or c] = math.floor(byte / 2 ^ (bit % 8)) % 2 == 1
    end
  end)
  -- The labels of the strings the stubs' `text_far` point at.
  local byAddress = {}
  for label, loc in pairs(self.symbols or {}) do
    if type(label) == "string" and (label:match("^_BT") or label:match("^BattleTowerText_")
        or label:match("^BattleFactoryText_")) and type(loc) == "table" then
      byAddress[loc[1] * 0x10000 + loc[2]] = label
    end
  end
  for _, key in ipairs({ "BTMaleTrainerTexts", "BTFemaleTrainerTexts", "BTTycoonTexts", "BFHeadTexts" }) do
    pcall(function()
      local at = self:symbol(key)
      local kinds = {}
      for kind = 0, 2 do
        local list = {}
        local tableAt = rom:word(at.bank, at.address + kind * 2)
        local nextAt = kind < 2 and rom:word(at.bank, at.address + (kind + 1) * 2) or nil
        -- Each kind has as many lines as the greetings: the last table
        -- has no next one to stop at.
        local limit = kinds[1] and #kinds[1] or 64
        local count = 0
        while count < limit do
          local pointer = tableAt + count * 2
          if nextAt and pointer >= nextAt then break end
          local stub = rom:word(at.bank, pointer)
          if rom:byte(at.bank, stub) ~= Events.TX_FAR then break end
          -- `bigdw address | $8000`: high byte first, the top bit a flag
          local address = rom:byte(at.bank, stub + 1) % 0x80 * 256 + rom:byte(at.bank, stub + 2)
          local bank = rom:byte(at.bank, stub + 3)
          local label = byAddress[bank * 0x10000 + address]
          if not label then break end
          list[#list + 1] = label
          count = count + 1
        end
        kinds[kind + 1] = list
      end
      out.texts[key] = { greeting = kinds[1], lost = kinds[2], won = kinds[3] }
    end)
  end
  pcall(function()
    local at = self:symbol("UberMons")
    local address = at.address
    while rom:byte(at.bank, address) ~= 0 and #out.banned < 64 do
      local species, form = self:readDp(rom:byte(at.bank, address), rom:byte(at.bank, address + 1))
      out.banned[#out.banned + 1] = { species = species, form = form }
      address = address + 2
    end
  end)
  self:write("battle_tower", out)
  return out
end

return Events
