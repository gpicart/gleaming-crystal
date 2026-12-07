-- The engine's menu labels in Polished's wording.
--
-- Every menu row Polished closes a list with is "Cancel@", mixed case:
-- the scrolling menus (engine/menus/scrolling_menu.asm, the pack, the item
-- PC, the marts, the box), the party submenus (engine/pokemon/
-- party_menu.asm), the battle's move list (engine/battle/core.asm), the
-- decorations, the mail and Mom's bank.  The engine writes "CANCEL",
-- Crystal's.  The engine's literal goes through the `strings` registry
-- (src/core/Strings.lua), so one entry gives every such row Polished's
-- word.  ROM-free: these are code strings, not ROM text.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MenuStrings = {}

-- The START menu's rows (engine/menus/start_menu.asm, .PokedexString and
-- the rest): the engine prints Crystal's capitals.  By the row's id, so a
-- row the cart adds (Box, DexNav) and the player's name are left alone.
MenuStrings.START = {
  pokedex = "Pok\xc3\xa9dex", pokemon = "Pok\xc3\xa9mon", party = "Pok\xc3\xa9mon", pack = "Bag",
  pokegear = "Pok\xc3\xa9gear", save = "Save", option = "Options", mods = "Mods", quit = "Quit",
  quitContest = "Quit",
}
function MenuStrings.startItems(items)
  for _, item in ipairs(type(items) == "table" and items or {}) do
    local text = type(item) == "table" and MenuStrings.START[item.value]
    if text then item.label = text end
  end
  return items
end

MenuStrings.OVERRIDES = {
  { id = "CANCEL", text = "Cancel" },
  -- YesNoMenuDataHeader (home/menu.asm): "Yes@", "No@".  The engine's
  -- ChoiceBox reads its labels through the registry.
  { id = "YES", text = "Yes" },
  { id = "NO", text = "No" },
  -- MenuDataHeader_BuySell (engine/items/mart.asm): "Buy@", "Sell@",
  -- "Quit@".
  { id = "BUY", text = "Buy" },
  { id = "SELL", text = "Sell" },
  { id = "QUIT", text = "Quit" },
}

function MenuStrings.apply(mod, Log)
  for _, o in ipairs(MenuStrings.OVERRIDES) do
    mod.content.strings:override(o.id, o.text)
  end
  if mod.hooks then
    mod.hooks:wrap("ui.start_menu.items", function(nextFn, game, items)
      return MenuStrings.startItems(nextFn(game, items))
    end, HookOrder.of("ui.start_menu.items", "MenuStrings"))
  end
  if Log then Log.say("menu strings: %d of Polished's labels, START's rows", #MenuStrings.OVERRIDES) end
end

return MenuStrings
