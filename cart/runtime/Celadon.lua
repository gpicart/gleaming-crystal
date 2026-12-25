-- Celadon's specials: Mr. Hyper in the Hotel, the
-- Mansion manager's mint tea, and Eusine's beasts.
--
--   * Special_HyperTrain (engine/pokemon/move_mon.asm): a mon from the
--     party, then one stat from a 3x2 menu (HP / Speed, Attack / Sp.Atk,
--     Defense / Sp.Def).  With Modern EVs the mon must be level 50; with
--     the other EV settings the stat's EVs must be 252.  A stat already
--     trained is refused.  TRUE when it trained; the script takes the
--     Bottle Cap itself (CeladonHotelRoom2.asm).  Phase 12's Goldenrod
--     brother trains every stat for one cap (GoldenrodPeople.lua); Mr.
--     Hyper is the ROM's, one stat a cap.
--   * Special_MintTeaPickMon / Special_MintTeaChangeNature
--     (engine/events/mint_tea.asm): the pick answers 0 for B, 1 for an egg,
--     2 for a mon; the script's two flavor menus write wMintTeaLikedFlavor
--     and wMintTeaDislikedFlavor (`writemem`, the VM's own byte store), and
--     the change sets nature (liked - 1) * 5 + (disliked - 1), answering
--     disliked - liked (0: a neutral nature).
--   * SpecialSeenMon (engine/events/specials.asm): marks the species
--     `setmonval` left as seen (Eusine shows the beasts not caught yet).
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local MODULE = ...
local ROOT = (MODULE or ""):gsub("Celadon$", "")

local Celadon = {}

Celadon.MINT_TEA_LIKED = Addresses.ram.wMintTeaLikedFlavor
Celadon.MINT_TEA_DISLIKED = Addresses.ram.wMintTeaDislikedFlavor

Celadon.HYPER_LEVEL_REQ = 50 -- HYPER_LEVEL_REQ
Celadon.MODERN_MAX_EV = 252 -- MODERN_MAX_EV

-- The menu's six answers ((row - 1) * 2 + column) as the stat the ROM
-- trains: column 1 is HP, Attack, Defense; column 2 Speed, Sp.Atk, Sp.Def.
Celadon.HYPER_STATS = { "hp", "speed", "attack", "specialAttack", "defense", "specialDefense" }
Celadon.HYPER_LABELS = { "HP", "Speed", "Attack", "Sp.Atk", "Defense", "Sp.Def" }

-- The menu (.MenuHeader: menu_coords 0, 4, 19, 11; $a0; 3 rows by 2, 8 apart).
function Celadon.hyperMenu()
  return {
    top = 4, left = 0, right = 19, bottom = 11, dataFlags = 0xa0,
    grid = { rows = 3, cols = 2, spacing = 8 },
    gridItems = Celadon.HYPER_LABELS,
  }
end

-- Special_HyperTrain's lines (engine/pokemon/move_mon.asm), from the ROM.
Celadon.TEXT = require(ROOT .. "RomLines").table({
  hyperWhich = "Special_HyperTrain.TrainWhichStat",
  hyperEgg = "Special_HyperTrain.TextCantTrainEgg",
  hyperLevel = "Special_HyperTrain.TextNotEnoughLevels",
  hyperEffort = "Special_HyperTrain.TextNotMaxEffort",
  hyperAlready = "Special_HyperTrain.TextAlreadyHypedUp",
})

local function Stats() return require(ROOT .. "battle.Stats") end

local function isEgg(mon)
  return type(mon) == "table" and (mon.isEgg == true or mon.egg == true or mon.species == "EGG")
end
Celadon.isEgg = isEgg

-- Why Mr. Hyper refuses `key` on `mon` ("level", "effort", "already"), or
-- nil.  `evMode` is the EV option ("modern", "classic", "none").
function Celadon.hyperRefusal(mon, key, evMode)
  if evMode == "modern" then
    if (mon.level or 1) < Celadon.HYPER_LEVEL_REQ then return "level" end
  else
    local evs = Stats().evView(mon.statExp)
    if (evs[key] or 0) < Celadon.MODERN_MAX_EV then return "effort" end
  end
  local hyper = type(mon.dvs) == "table" and mon.dvs.hyperTrained
  if type(hyper) == "table" and hyper[key] then return "already" end
  return nil
end

-- Trains `key`: the mark, then the stats again.
function Celadon.hyperTrain(mon, key, data)
  if type(mon.dvs) ~= "table" then return false end
  mon.dvs.hyperTrained = mon.dvs.hyperTrained or {}
  mon.dvs.hyperTrained[key] = true
  require(ROOT .. "battle.Identity").restat(mon, data)
  return true
end

-- Phase 30 (GoldCap.lua): with a cap that trains six, ALL.  Every stat his
-- own rule allows is trained; answers the keys, or nil and the first
-- refusal when none could be.
Celadon.TEXT.hyperAll = "A GOLD CAP! Shall\nI train all its\vstats at once?"
Celadon.TEXT.hyperAllCasual = "This cap can train\nall its stats at\vonce. Shall I?"
function Celadon.hyperTrainAll(mon, evMode, data)
  local keys, first = {}, nil
  for _, key in ipairs(Celadon.HYPER_STATS) do
    local why = Celadon.hyperRefusal(mon, key, evMode)
    if why == nil then
      keys[#keys + 1] = key
    elseif why ~= "already" then
      first = first or why
    end
  end
  if #keys == 0 then return nil, first or "already" end
  if type(mon.dvs) ~= "table" then return nil, "already" end
  mon.dvs.hyperTrained = mon.dvs.hyperTrained or {}
  for _, key in ipairs(keys) do mon.dvs.hyperTrained[key] = true end
  require(ROOT .. "battle.Identity").restat(mon, data)
  return keys
end

-- The nature the two flavors brew (1 Spicy .. 5 Bitter each), by name.
function Celadon.mintNature(liked, disliked)
  liked, disliked = tonumber(liked) or 0, tonumber(disliked) or 0
  if liked < 1 or liked > 5 or disliked < 1 or disliked > 5 then return nil end
  return Stats().NATURES[(liked - 1) * 5 + (disliked - 1) + 1]
end

function Celadon.brew(mon, nature, data)
  if type(mon) ~= "table" or type(mon.dvs) ~= "table" or not nature then return false end
  mon.dvs.nature = nature
  require(ROOT .. "battle.Identity").restat(mon, data)
  return true
end

return Celadon
