-- Polished's SPRITE_MON_ICON objects (cart/runtime/MonIconObjects.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local M = dofile("cart/runtime/MonIconObjects.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local byIndex = M.speciesByIndex({ MILTANK = { index = 241 }, AMPHAROS = { index = 181 } })
eq(byIndex[241], "MILTANK", "species by index")
local built = {}
local function build(species)
  built[#built + 1] = species
  return { id = "SPRITE_DAY_CARE_MON", image = species .. ".png", palette = "PAL_OW_RED", paletteId = 0 }
end
local moomoo = { sprite = "SPRITE_MON_ICON", monIcon = { species = 241, form = 0 },
  palette = "PAL_OW_PINK", paletteId = 6, x = 3, y = 3, index = 1 }
local def = M.spriteFor(moomoo, byIndex, build)
eq(def and def.image, "MILTANK.png", "Moomoo wears Miltank's icon")
eq(def and def.palette, "PAL_OW_PINK", "in the object's palette")
eq(def and def.id, "SPRITE_MON_ICON", "named as Polished's sprite")
eq(M.spriteFor({ sprite = "SPRITE_TWIN" }, byIndex, build), nil, "other sprites are left alone")
eq(M.spriteFor({ sprite = "SPRITE_MON_ICON", monIcon = { species = 999 } }, byIndex, build), nil,
  "an unknown species spawns nothing")
local cache = {}
local view = M.view(moomoo, def, cache)
eq(view.sprite, def, "the copy carries the built sprite")
eq(view.x == 3 and view.index == 1, true, "and the object's fields")
eq(moomoo.sprite, "SPRITE_MON_ICON", "the map's object is untouched")
eq(M.view(moomoo, def, cache), view, "one copy per object")
-- Phase 25: the species' colours reach the object, whose own palette would
-- otherwise override the sprite's.
local doll = { sprite = "SPRITE_MON_ICON", monIcon = { species = 181 }, palette = "PAL_OW_RED", paletteId = 0 }
local yellow = M.spriteFor(doll, byIndex, build, { owPals = { AMPHAROS = { 8, 0 } },
  owOrder = { "PAL_OW_RED", "PAL_OW_BLUE", "PAL_OW_GREEN", "PAL_OW_BROWN", "PAL_OW_PURPLE", "PAL_OW_GRAY",
    "PAL_OW_PINK", "PAL_OW_TEAL", "PAL_OW_YELLOW" } })
local dv = M.view(doll, yellow, cache)
eq(dv.palette == "PAL_OW_YELLOW" and dv.paletteId == 8, true, "a doll in its species' colours, not the object's red")

-- 2026-11-25: Fly's bird is the mon's own icon, every species and form (the
-- engine's are Crystal's 251, so Gliscor or Togekiss flew with no bird).
local ORDER = { "PAL_OW_RED", "PAL_OW_BLUE", "PAL_OW_GREEN", "PAL_OW_BROWN", "PAL_OW_PURPLE", "PAL_OW_GRAY",
  "PAL_OW_PINK", "PAL_OW_TEAL", "PAL_OW_YELLOW" }
local polished = {
  icons = {
    species = { GLISCOR = { icon = "gliscor.png" }, PIKACHU = { icon = "pikachu.png" }, EGG = { icon = "egg.png" } },
    forms = { PIKACHU = { PIKACHU_FLY_FORM = { icon = "pikachu_fly.png" } } },
  },
  owPals = { GLISCOR = { 4, 1 } },
  owOrder = ORDER,
  assetPath = function(p) return "cache/" .. p end,
}
local fly = M.monDef({ species = "GLISCOR" }, "SPRITE_FLY_MON", polished)
eq(fly and fly.image, "cache/gliscor.png", "Gliscor flies with its own icon")
eq(fly and fly.frames == 2 and fly.spriteType == "POKEMON_SPRITE" and fly.id == "SPRITE_FLY_MON", true,
  "the engine's icon shape")
eq(fly and fly.palette, "PAL_OW_PURPLE", "in its overworld colours")
local function monDef(mon) return M.monDef(mon, nil, polished) end
eq(monDef({ species = "GLISCOR", shiny = true }).palette, "PAL_OW_BLUE", "a shiny in the low nybble's")
eq(monDef({ species = "PIKACHU", form = "PIKACHU_FLY_FORM" }).image, "cache/pikachu_fly.png", "a form's own icon")
eq(monDef({ species = "PIKACHU", dvs = { form = "PIKACHU_FLY_FORM" } }).image, "cache/pikachu_fly.png",
  "the form in the DVs")
eq(M.monDef({ species = "PIKACHU" }, nil, polished).palette, "PAL_OW_RED", "no colours listed: red, as the engine")
eq(monDef({ species = "GLISCOR", isEgg = true }).image, "cache/egg.png", "an egg's")
eq(monDef({ species = "MISSINGNO" }), nil, "no icon: the engine's own")
eq(M.monDef(nil, nil, polished), nil, "no mon: nothing")
-- A SPRITE_MON_ICON object of a species Polished added has no engine base.
local added = M.spriteFor({ sprite = "SPRITE_MON_ICON", monIcon = { species = 472 } }, { [472] = "GLISCOR" },
  function() return nil end, polished)
eq(added and added.image, "cache/gliscor.png", "a Polished-only species still stands on the map")


-- 2026-12-07: the Mystri Stage's Egg (pokemon_event EGG, Polished's 255)
-- stood as another mon: the ROM's objects are in Polished's numbering, the
-- cart's placed ones (`cartDaily`) in the engine's.
eq(M.engineNumbered({ monIcon = { species = 255 } }), false, "a ROM object: Polished's numbering")
eq(M.engineNumbered({ monIcon = { species = 255 }, cartDaily = "lot" }), true, "a cart object: the engine's")
eq(M.engineNumbered({ monIcon = { species = 255, polished = true }, cartDaily = "alpha" }), false,
  "an alpha: Polished's")
local egg = M.spriteFor({ sprite = "SPRITE_MON_ICON", monIcon = { species = 255, form = 0 } },
  { [255] = "EGG" }, function() return nil end, polished)
eq(egg and egg.image, "cache/egg.png", "the Mystri Stage's Egg wears the Egg's icon")
-- A form's own icon (Murky Swamp's Bloodmoon Ursaluna, form 2).
package.loaded["cart.runtime.Forms"] = { nameOf = function(sp, n) return sp == "URSALUNA" and n == 2 and "URSALUNA_BLOODMOON_FORM" or nil end }
local formIcons = { species = { URSALUNA = { icon = "ursaluna.png" } },
  forms = { URSALUNA = { URSALUNA_BLOODMOON_FORM = { icon = "ursaluna_bloodmoon.png" } } } }
eq(M.iconEntry(formIcons, "URSALUNA", 2).icon, "ursaluna_bloodmoon.png", "form 2: Bloodmoon's icon")
eq(M.iconEntry(formIcons, "URSALUNA", 0).icon, "ursaluna.png", "no form: the species'")
eq(M.iconEntry(formIcons, "URSALUNA", 1).icon, "ursaluna.png", "the plain form: the species'")

-- The aquarium's Pokemon: the icon, in the object's own colours.
local swimmer = M.spriteFor({ sprite = "SPRITE_AQUARIUM_MON", monIcon = { species = 472 } }, { [472] = "GLISCOR" },
  function() return nil end, polished)
eq(swimmer and swimmer.image, "cache/gliscor.png", "a tank's Pokemon wears its icon")
eq(swimmer and swimmer.id, "SPRITE_AQUARIUM_MON", "under the aquarium's sprite")
eq(swimmer and swimmer.palette ~= "PAL_OW_PURPLE", true, "and not its own colours: the glass's are the object's")
eq(M.isIcon({ sprite = "SPRITE_LASS" }), false, "a person is not an icon")

print(("polished cart mon icons: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
