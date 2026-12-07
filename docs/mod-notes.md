# Notes for other mods

Gleaming Crystal is a gen1recomp cartridge mod. Other mods can run beside it. These notes cover the places where the cart changes what such a mod sees.

## A row in START

START is a phone by default (OPTIONS → GLEAMING → COMFORT → START MENU). Its rows are still the engine's `ui.start_menu.items` hook, so a row a mod adds there shows up on the phone as an icon, after the rows already placed.

A row with nothing more gets a grey tile with the first letter of its `label`. To give it a drawing, set `icon` on the row:

```lua
mod.hooks:wrap("ui.start_menu.items", function(nextFn, game, items)
  local out = nextFn(game, items)
  out[#out + 1] = {
    label = "Follower",
    onSelect = function(g) --[[ open your screen ]] end,
    icon = {
      colour = { 200, 40, 160 },      -- the tile, 0-255
      rows = {                        -- 16 rows of 16: '#' is white, anything else clear
        "................",
        -- ... 16 strings in all
      },
    },
  }
  return out
end)
```

`icon` can also be the 16 strings alone, on the grey tile, or the name of one of the cart's own drawings (`"dexnav"`, `"box"`, or an engine row's id such as `"pokegear"`). A drawing that is not 16 strings of 16 characters falls back to the grey tile.

A mod that draws on the engine's `StartMenu` or patches it, instead of going through the hook, is not seen by the phone. START MENU: LIST is the engine's own menu.

## The phone book

The phone book has a slot for every contact: the cart sets the engine's `Phone.CONTACT_LIST_SIZE` to the highest index in `Phone.CONTACTS` (37 with Polished's book, more if a mod registers a contact past it), where the engine keeps Crystal's 10. A mod that wraps the `phone.contact_list` hook must return a list of that length: the engine ignores a list of any other length, so a hook written for ten slots is skipped.

The Pokegear's phone card lists the numbers held without their empty slots, and closes up the save's list when it opens, so a number's row is its slot.
