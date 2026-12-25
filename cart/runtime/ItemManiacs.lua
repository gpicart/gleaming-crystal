-- Polished's item maniacs: the people who buy one kind of
-- item for a fixed price.  Diglett's Cave's fossil maniac (Kanto), Route 32
-- Coast's gourmet Baker (Johto, unanswered until now) and Shamouti Tunnel's
-- ore maniac (the Orange Islands) run the same script:
--
--   special Special_ChooseItem       the pack as a chooser; FALSE on B
--   special Get<Kind>ManiacPrice     TRUE and hMoneyTemp = the price when the
--                                    item is on the maniac's list
--   special ItemManiac_SelectQuantity   how many, FALSE on B
--   special MultiplyMoneyByQuantity     hMoneyTemp = the price of them all
--   writetext ... text_decimal hMoneyTemp ...
--   special TakeItemFromMemWithQuantity
--   special Give_hMoneyTemp          that price into wMoney
--
-- engine/items/pack.asm (Special_ChooseItem: DepositSellPack, and
-- CheckUniqueItemPocket refuses the TM/HM and Key Item pockets with
-- ItemCantBeSelectedText, then the pack again), engine/events/
-- item_maniacs.asm (GetItemManiacPrice, Give_hMoneyTemp) and
-- data/items/item_maniacs.asm (the three lists, copied below by name).
local ItemManiacs = {}

ItemManiacs.CANT_SELECT = "That item can't be\nselected."
ItemManiacs.HOW_MANY = "How many do you\nwant to sell?"
ItemManiacs.MAX_QUANTITY = 99

-- data/items/item_maniacs.asm.
ItemManiacs.REWARDS = {
  gourmet = {
    { "ORAN_BERRY", 20 }, { "SITRUS_BERRY", 20 }, { "PECHA_BERRY", 20 }, { "RAWST_BERRY", 20 },
    { "CHERI_BERRY", 20 }, { "CHESTO_BERRY", 20 }, { "ASPEAR_BERRY", 20 }, { "PERSIM_BERRY", 20 },
    { "LUM_BERRY", 20 }, { "LEPPA_BERRY", 20 }, { "POMEG_BERRY", 500 }, { "KELPSY_BERRY", 500 },
    { "QUALOT_BERRY", 500 }, { "HONDEW_BERRY", 500 }, { "GREPA_BERRY", 500 }, { "TAMATO_BERRY", 500 },
    { "FIGY_BERRY", 1000 }, { "LIECHI_BERRY", 1000 }, { "GANLON_BERRY", 1000 }, { "SALAC_BERRY", 1000 },
    { "PETAYA_BERRY", 1000 }, { "APICOT_BERRY", 1000 }, { "LANSAT_BERRY", 10000 }, { "STARF_BERRY", 10000 },
    { "ENIGMA_BERRY", 10000 }, { "CUSTAP_BERRY", 10000 }, { "JABOCA_BERRY", 10000 }, { "ROWAP_BERRY", 10000 },
    { "KEE_BERRY", 10000 }, { "MARANGABERRY", 10000 }, { "BERRY_JUICE", 1500 }, { "FRESH_WATER", 200 },
    { "SODA_POP", 300 }, { "LEMONADE", 350 }, { "MOOMOO_MILK", 500 }, { "RAGECANDYBAR", 300 },
    { "PEWTERCRUNCH", 300 }, { "RARE_CANDY", 10000 }, { "LEEK", 2000 }, { "LEFTOVERS", 4000 },
    { "LUCKY_EGG", 4000 }, { "TINYMUSHROOM", 500 }, { "BIG_MUSHROOM", 5000 }, { "BALMMUSHROOM", 15000 },
    { "SWEET_HONEY", 300 }, { "MINT_LEAF", 600 },
  },
  ore = {
    { "LEAF_STONE", 3000 }, { "FIRE_STONE", 3000 }, { "WATER_STONE", 3000 }, { "THUNDERSTONE", 3000 },
    { "MOON_STONE", 3000 }, { "SUN_STONE", 3000 }, { "DUSK_STONE", 3000 }, { "SHINY_STONE", 3000 },
    { "ICE_STONE", 3000 }, { "EVERSTONE", 3000 }, { "HARD_STONE", 1000 }, { "OVAL_STONE", 1500 },
    { "DAMP_ROCK", 4000 }, { "HEAT_ROCK", 4000 }, { "SMOOTH_ROCK", 4000 }, { "ICY_ROCK", 4000 },
    { "NUGGET", 10000 }, { "BIG_NUGGET", 20000 }, { "PEARL", 2000 }, { "BIG_PEARL", 8000 },
    { "PEARL_STRING", 16000 }, { "STARDUST", 3000 }, { "STAR_PIECE", 12000 }, { "BRICK_PIECE", 100 },
  },
  fossil = {
    { "RARE_BONE", 5000 }, { "HELIX_FOSSIL", 1000 }, { "DOME_FOSSIL", 1000 }, { "OLD_AMBER", 1000 },
  },
}

-- GetItemManiacPrice: the price of `itemId` on `kind`'s list, or nil.
function ItemManiacs.price(kind, itemId)
  for _, row in ipairs(ItemManiacs.REWARDS[kind] or {}) do
    if row[1] == itemId then return row[2] end
  end
  return nil
end

-- CheckUniqueItemPocket: the TM/HM and Key Item pockets cannot be chosen.
function ItemManiacs.selectable(pocket)
  return pocket ~= "TM_HM" and pocket ~= "KEY_ITEM"
end

return ItemManiacs
