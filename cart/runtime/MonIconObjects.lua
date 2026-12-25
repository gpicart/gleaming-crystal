-- Polished's Pokemon on the map.
--
-- Polished draws a Pokemon standing on the map with SPRITE_MON_ICON
-- ($ef): the object_event's radius and sight bytes hold the species and the
-- form (`object_event x, y, SPRITE_MON_ICON, SPRITEMOVEDATA_POKEMON, 0,
-- MILTANK, ...`), and the overworld draws that species' party-menu icon
-- (GetMonIconSprite).  Route 39's Moomoo, the Lighthouse's Amphy, Azalea's
-- Slowpokes and 20 more maps use it.  The cache keeps the pair as
-- `monIcon = { species, form }`.  The engine has no SPRITE_MON_ICON sheet,
-- so World:pooledNpc spawned nothing there: no Moomoo to give berries to.
--
-- The engine already builds a sprite from a mon's icon for the Day Care's
-- pair (World:breedmonSpriteDef).  The cart wraps World:pooledNpc to hand
-- such an object that sprite, in the object's own palette, through a copy
-- of the object whose `sprite` is the built def (resolveSprite passes a
-- table through).  Listed in cart-seams.md.
--
-- The Fuchsia Aquarium's Pokemon (SPRITE_AQUARIUM_MON, 3.3.0) are laid out
-- the same and take only the picture: their colours are the object's own,
-- the glass's PAL_OW_AQUA_* (dynamic_pals.asm, _GetSpritePalette).
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local Patch = require(ROOT .. "Patch")
local MapPalettes = require(ROOT .. "MapPalettes")
local MonIconObjects = {}

MonIconObjects.SPRITE = "SPRITE_MON_ICON"
MonIconObjects.AQUARIUM = "SPRITE_AQUARIUM_MON"

-- Whether an object is drawn from a species' icon.
function MonIconObjects.isIcon(obj)
  local sprite = obj and obj.sprite
  return sprite == MonIconObjects.SPRITE or sprite == MonIconObjects.AQUARIUM
end

-- The species name for a cache index, from the engine's pokemon table.
function MonIconObjects.speciesByIndex(pokemon)
  local out = {}
  for name, def in pairs(pokemon or {}) do
    if type(def) == "table" and def.index then out[def.index] = name end
  end
  return out
end

-- Sets the icon colours of a species (or of its shiny) on a sprite def.
function MonIconObjects.paint(def, polished, species, shiny)
  local form = shiny and 2 or 1
  local darks = polished.owPals and polished.owPals[species]
  local lights = polished.owLights and polished.owLights[species]
  local dark = darks and (darks[form] or darks[1])
  local name = dark and polished.owOrder and polished.owOrder[dark + 1]
  if not name then return end
  def.paletteId, def.palette = MapPalettes.monPaletteId(dark, lights and lights[form]), name
end

-- The sprite def for an object, or nil.  `build(species)` is
-- World:breedmonSpriteDef.
--
-- The picture and the colours are Polished's.  GetMonSprite
-- loads the species' own icon (icons.lua's `icon`, two frames; the engine's
-- breedmon sprite is Crystal's family icon, ICON_MONSTER for Ampharos) and
-- _GetSpritePalette answers GetOverworldMonIconPalette: the species' two
-- PAL_OW_* from OverworldMonIconColors, not the object_event's palette byte.
-- `polished` is { icons = icons.lua, owPals and owLights = summary_ui's
-- overworldIconPals and overworldIconLights, owOrder = constants'
-- owPaletteOrder, assetPath = cache:assetPath }.
function MonIconObjects.spriteFor(obj, byIndex, build, polished)
  if not (MonIconObjects.isIcon(obj) and obj.monIcon) then return nil end
  local species = byIndex[obj.monIcon.species]
  polished = polished or {}
  local entry = MonIconObjects.iconEntry(polished.icons, species, obj.monIcon.form)
  -- The engine's icons are Crystal's 251: a species Polished added (Gliscor,
  -- Togekiss...) has no base there, so the base is the engine's shape.
  local base = species and (build(species) or (entry and entry.icon and MonIconObjects.baseDef(species)))
  if not base then return nil end
  local def = {}
  for k, v in pairs(base) do def[k] = v end
  def.id = obj.sprite
  if obj.palette then def.palette, def.paletteId = obj.palette, obj.paletteId end
  if entry and entry.icon and polished.assetPath then
    def.image = polished.assetPath(entry.icon)
    def.icon = nil
  end
  if obj.sprite ~= MonIconObjects.AQUARIUM then MonIconObjects.paint(def, polished, species, false) end
  return def
end

-- Which numbering an object's `monIcon.species` is in.  The ROM's
-- object_events (pokemon_event) and the cart's alphas carry Polished's
-- index; the cart's other placed objects (DailyObjects, `cartDaily`: the
-- house, the pen, the yard) carry the engine's.  Past Crystal's 251 the two
-- differ: Polished's EGG (255) read as the engine's 255 drew another mon's
-- icon at the Mystri Stage (gpicart's playtest, 2026-12-07).
function MonIconObjects.engineNumbered(obj)
  return obj.cartDaily ~= nil and not obj.monIcon.polished
end

-- Polished's icon entry for a species and an object's form number: the
-- form's own (Murky Swamp's Bloodmoon Ursaluna), else the species'.
function MonIconObjects.iconEntry(icons, species, form)
  local all = species and icons and icons.species
  if not all then return nil end
  local forms = icons.forms and icons.forms[species]
  if forms and form and form > 1 then
    local okForms, Forms = pcall(require, ROOT .. "Forms")
    local name = okForms and Forms.nameOf and Forms.nameOf(species, form)
    if name and forms[name] then return forms[name] end
  end
  return all[species]
end

-- The engine's icon sprite def (World:breedmonSpriteDef's shape) for a
-- species, before its picture and colours are set.
function MonIconObjects.baseDef(species, id)
  return {
    id = id or MonIconObjects.SPRITE, frames = 2, walker = false,
    spriteType = "POKEMON_SPRITE", palette = "PAL_OW_RED", paletteId = 0,
    species = species,
  }
end

-- Polished's icon entry for a party mon: its form's, else its species', the
-- egg's for an egg (icons.lua, as the party menu picks it, ui/Party.lua).
function MonIconObjects.monEntry(icons, mon)
  if not (icons and type(mon) == "table") then return nil end
  if mon.isEgg then return icons.species and icons.species.EGG end
  local forms = icons.forms and icons.forms[mon.species]
  local form = mon.form or (type(mon.dvs) == "table" and mon.dvs.form) or nil
  return (forms and form and forms[form]) or (icons.species and icons.species[mon.species])
end

-- FlyFunction_InitGFX's GetSpeciesIcon and TownMapMon: the sprite def of a
-- party mon's own icon (Polished's, every species and form) in its own
-- overworld colours (its shiny ones for a shiny).  The engine builds it from
-- Crystal's 251 family icons, so a mon Polished added had no bird: Fly cut
-- straight to the fade (gpicart's playtest, 2026-11-25).  nil without one.
function MonIconObjects.monDef(mon, id, polished)
  polished = polished or MonIconObjects.polished or {}
  local entry = MonIconObjects.monEntry(polished.icons, mon)
  if not (entry and entry.icon and polished.assetPath) then return nil end
  local def = MonIconObjects.baseDef(mon.species, id)
  def.image = polished.assetPath(entry.icon)
  local shiny = mon.shiny == true or (type(mon.dvs) == "table" and mon.dvs.shiny == true)
  if not mon.isEgg then MonIconObjects.paint(def, polished, mon.species, shiny) end
  return def
end

-- The def as a sprite, in its colours for `daytime` (World:flyIconFor's
-- and Pokegear:loadFlyMonIcon's tail).
function MonIconObjects.sprite(def, palettes, daytime, tag)
  local SpriteRenderer = require("src.render.SpriteRenderer")
  local Palettes = require("src.world.gen2.Palettes")
  local ok, icon = pcall(SpriteRenderer.new, def, tag)
  if not (ok and icon) then return nil end
  local colors = palettes and Palettes.spritePalette(palettes, daytime, def)
  if colors then
    icon:setObjPalette(colors, ("gen2:%s:%d"):format(tostring(daytime), def.paletteId or 0))
  end
  return icon
end

-- The object as pooledNpc should see it: a shallow copy with the built
-- sprite, cached per object.
function MonIconObjects.view(obj, def, cache)
  local hit = cache[obj]
  if hit and hit.sprite == def then return hit end
  local copy = {}
  for k, v in pairs(obj) do copy[k] = v end
  copy.sprite = def
  copy.polishedSprite = obj.sprite
  -- The object_event's palette overrides the sprite's on the engine
  -- (Palettes.objectPaletteId); Polished's icon colours are the species', so
  -- the copy carries the colours spriteFor chose (phase 25: every doll and
  -- icon object stood in the object's red before).
  if def.palette and def.paletteId then copy.palette, copy.paletteId = def.palette, def.paletteId end
  cache[obj] = copy
  return copy
end

-- The walking icons (house-yard-plan.md, PR 2).  An object that carries
-- `cartWander = { x, y }` walks like SPRITEMOVEDATA_WANDER within that
-- radius of its cell, while it keeps the POKEMON row's bounce and fixed
-- facing: the engine's wander (NPC:update, "walk") already refuses a step
-- out of the radius, onto a wall, a warp or another object, and stops while
-- the object is frozen (a script running).  The icon has two frames and no
-- facings, so the walk's turn is undone after each update.  Only the house
-- yard's Pokemon carry it; Polished's icon Pokemon stand as before.
MonIconObjects.DIRS = { "up", "down", "left", "right" }

function MonIconObjects.wander(npc, obj)
  local r = obj and obj.cartWander
  if not (npc and type(r) == "table") then return false end
  npc.kind, npc.roamDirs = "walk", MonIconObjects.DIRS
  npc.radiusX, npc.radiusY = r[1] or r.x or 0, r[2] or r.y or 0
  npc.homeX, npc.homeY = obj.x, obj.y
  if not npc.cartWanderFacing then
    npc.cartWanderFacing = npc.facing or "down"
    local update = npc.update
    npc.update = function(self, ...)
      local out = update(self, ...)
      self.facing = self.cartWanderFacing
      return out
    end
  end
  return true
end

-- The sprite def of a species' icon on `world`, by the species' key
-- (phase 25: the decorations' dolls).  nil before apply or for a species
-- with no icon.
function MonIconObjects.defFor(world, species)
  if not (world and species and world.breedmonSpriteDef) then return nil end
  local index = world.game and world.game.data and world.game.data.pokemon
    and world.game.data.pokemon[species] and world.game.data.pokemon[species].index
  if not index then return nil end
  local obj = { sprite = MonIconObjects.SPRITE, monIcon = { species = index } }
  return MonIconObjects.spriteFor(obj, { [index] = species },
    function(s) return world:breedmonSpriteDef(s) end, MonIconObjects.polished)
end

function MonIconObjects.apply(_mod, Log, cache)
  local World = require("src.world.gen2.World")
  local polished = {}
  if cache then
    local function load(name)
      local ok, v = pcall(cache.data, cache, name)
      return ok and v or nil
    end
    polished.icons = load("icons")
    local ui = load("summary_ui") or {}
    polished.owPals, polished.owLights = ui.overworldIconPals, ui.overworldIconLights
    polished.owOrder = (load("constants") or {}).owPaletteOrder
    polished.assetPath = function(p) return cache:assetPath(p) end
  end
  MonIconObjects.polished = polished
  local pooled = World.pooledNpc
  local views = setmetatable({}, { __mode = "k" })
  local byEngine, byPolished
  local function numbering(world, obj)
    if obj.monIcon and not MonIconObjects.engineNumbered(obj) then
      if not byPolished then
        local ok, mons = pcall(function() return cache:data("pokemon") end)
        mons = ok and type(mons) == "table" and (mons.pokemon or mons) or {}
        byPolished = MonIconObjects.speciesByIndex(mons)
      end
      return byPolished
    end
    byEngine = byEngine or MonIconObjects.speciesByIndex(world.game and world.game.data and world.game.data.pokemon)
    return byEngine
  end
  World.pooledNpc = function(self, mapId, obj, ...)
    if MonIconObjects.isIcon(obj) then
      -- `cartMon` (the garden pen's visitors, GardenPen.lua): the mon's own
      -- icon, its form's and in its shiny colours.
      local def = (obj.cartMon and MonIconObjects.monDef(obj.cartMon, MonIconObjects.SPRITE, polished))
        or MonIconObjects.spriteFor(obj, numbering(self, obj), function(s) return self:breedmonSpriteDef(s) end, polished)
      if def then
        local npc = pooled(self, mapId, MonIconObjects.view(obj, def, views), ...)
        if obj.cartWander then MonIconObjects.wander(npc, obj) end
        return npc
      end
    end
    return pooled(self, mapId, obj, ...)
  end
  -- Fly's bird (FlyFromAnim / FlyToAnim) and the Fly screen's cursor mon.
  local Palettes = require("src.world.gen2.Palettes")
  local flyIconFor = Patch.original(World, "flyIconFor")
  Patch.wrap(World, "flyIconFor", function(self, mon, ...)
    local def = MonIconObjects.monDef(mon, "SPRITE_FLY_MON", polished)
    if def then
      local daytime = self.daytime or Palettes.daytimeFor(self.map and self.map.def, self:hour(), self.flashUsed)
      local icon = MonIconObjects.sprite(def, self.palettes, daytime, "gen2fly")
      if icon then return icon end
    end
    return flyIconFor(self, mon, ...)
  end)
  local okGear, Pokegear = pcall(require, "src.ui.gen2.Pokegear")
  if okGear and type(Pokegear) == "table" then
    local loadFlyMonIcon = Patch.original(Pokegear, "loadFlyMonIcon")
    Patch.wrap(Pokegear, "loadFlyMonIcon", function(self, ...)
      if self.flyMonIcon ~= nil then return end
      local def = MonIconObjects.monDef(self.flyMon, "SPRITE_FLY_MON", polished)
      if def then
        -- A menu's sprite: the DAY palettes, whatever the clock (the map's
        -- NITE/EVE sets made it dull at night).
        local icon = MonIconObjects.sprite(def, self.palettes, "DAY", "flymon")
        if icon then
          self.flyMonIcon = icon
          return
        end
      end
      return loadFlyMonIcon(self, ...)
    end)
  end
  if Log then
    Log.say("mon icons: Polished's SPRITE_MON_ICON objects stand on the map; Fly's bird is the mon's own icon")
  end
  return true
end

return MonIconObjects
