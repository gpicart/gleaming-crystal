-- Polished's pokepic window and the field moves' pokepic.
--
-- Pokepic (engine/events/pokepic.asm): Polished loads the mon's own colours
-- into the window's palette (LoadPokemonPalette for a named species and form,
-- LoadPartyMonPalette for `pokepic 0`, the party mon with its shininess and
-- form), where Crystal's _CGB_Pokepic greys the whole box.  The engine draws
-- Crystal's grey (World:showPokePic, pokePicColors from the map's set); the
-- cart gives the window the mon's colours (checked on the ROM: Elm's starters,
-- the party mon).
--
-- FieldMovePokepicScript (engine/events/overworld.asm): `reanchormap`,
-- `pokepic 0`, `cry 0`, `waitsfx`, `closepokepic`.  Polished runs it in every
-- field move after the "used X!" line closes (Cut, Surf, Waterfall,
-- Whirlpool, Headbutt, Dig, Strength), before Flash's line, and before Fly's
-- take-off; the auto steps after the first use on a map (Script_AutoWhirlpool,
-- AutoSurfScript) skip it.  The engine runs Crystal's scripts, which have no
-- pokepic (Strength has a cry and a three-frame pause instead).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local Pokepic = {}

-- After `waitsfx` the window stays one more frame; this many frames at least
-- before the cry's end is read (a cry that has not started yet is not over).
Pokepic.MIN_FRAMES = 8
Pokepic.MAX_FRAMES = 300
-- A cry with no length to read (no audio): about a cry's length.
Pokepic.FALLBACK_FRAMES = 40

-- The actions whose line is followed by the pokepic.
Pokepic.AFTER_TEXT = { cut = true, surf = true, waterfall = true, whirlpool = true, dig = true }

-- The window's four colours for a species (and a mon, for its shininess and
-- form): white, the species' two, black.
function Pokepic.colors(palettes, species, mon, Forms, data)
  local Palettes = require("src.world.gen2.Palettes")
  local colors = palettes and species and Palettes.monColors(palettes, species, mon and mon.shiny)
  if colors and mon and Forms and Forms.of and Forms.of(mon) then
    colors = Forms.colors(data, mon, colors) or colors
  end
  return colors
end

-- Whether the window's wait is over: `waitsfx` after the cry.
function Pokepic.done(frames, sfxBusy, need)
  if frames >= Pokepic.MAX_FRAMES then return true end
  return frames >= math.max(Pokepic.MIN_FRAMES, need or 0) and not sfxBusy
end

function Pokepic.apply(_mod, Log)
  local okW, World = Patch.require("src.world.gen2.World")
  if not (okW and type(World) == "table" and World.showPokePic) then
    if Log then Log.say("pokepic: no World:showPokePic in the engine") end
    return false
  end
  local Sound = require("src.core.Sound")
  local root = (MODULE or ""):gsub("ui%.Pokepic$", "")
  local function forms() return package.loaded[root .. "Forms"] end

  -- The window's colours.
  local showPokePic = Patch.original(World, "showPokePic")
  Patch.wrap(World, "showPokePic", function(self, speciesIndex, ...)
    local r = showPokePic(self, speciesIndex, ...)
    if self.pokePic and self.pokePicName then
      local mon = self.cartPokepicMon
      if mon and mon.species ~= self.pokePicName then mon = nil end
      local data = self.game and self.game.data
      local colors = Pokepic.colors(self.palettes, self.pokePicName, mon, forms(), data)
      if colors then self.pokePicColors = colors end
    end
    return r
  end)

  -- The field moves' window: up, the cry, the wait, down, then `done`.
  local function speciesIndex(data, species)
    local def = data and data.pokemon and data.pokemon[species]
    return def and def.index
  end
  local playCry = World.playMonCry
  Patch.add(World, "cartFieldPokepic", function(self, mon, done)
    local data = self.game and self.game.data
    local index = mon and speciesIndex(data, mon.species)
    if not index then return done() end
    self.cartPokepicMon = mon
    self:showPokePic(index)
    self.cartPokepicMon = nil
    if not self.pokePic then return done() end
    playCry(self, mon)
    -- The cry's length, so a muted or headless run holds the window as long.
    local need = Pokepic.FALLBACK_FRAMES
    local src = self.lastSfx
    local ok, seconds = pcall(function() return src and src:getDuration() end)
    if ok and type(seconds) == "number" and seconds > 0 then need = math.ceil(seconds * 60) end
    self.cartPokepic = { frames = 0, need = need, done = done }
  end)
  local function sfxBusy(self)
    if Sound.sfxBusy and Sound.sfxBusy() then return true end
    local src = self.lastSfx
    if not src then return false end
    local ok, playing = pcall(src.isPlaying, src)
    return ok and playing or false
  end
  local stepBody = Patch.original(World, "stepBody")
  Patch.wrap(World, "stepBody", function(self, ...)
    local pic = self.cartPokepic
    if pic then
      pic.frames = pic.frames + 1
      if Pokepic.done(pic.frames, sfxBusy(self), pic.need) then
        self.cartPokepic = nil
        self.pokePic = nil
        pic.done()
      end
    end
    return stepBody(self, ...)
  end)
  local busy = Patch.original(World, "busy")
  Patch.wrap(World, "busy", function(self, ...)
    return busy(self, ...) or self.cartPokepic ~= nil
  end)

  -- The line, then the window: the next showText's done runs the window
  -- first.
  local showText = Patch.original(World, "showText")
  Patch.wrap(World, "showText", function(self, text, onDone, ...)
    local mon = self.cartPokepicAfter
    if mon then
      self.cartPokepicAfter = nil
      local inner = onDone
      onDone = function(...)
        local args = { ... }
        self:cartFieldPokepic(mon, function()
          if inner then inner(unpack(args)) end
        end)
      end
    end
    return showText(self, text, onDone, ...)
  end)

  local runFieldMove = Patch.original(World, "runFieldMove")
  Patch.wrap(World, "runFieldMove", function(self, result, ...)
    local action = result and result.action
    if result and result.mon and not result.cartAuto then
      if Pokepic.AFTER_TEXT[action] then
        self.cartPokepicAfter = result.mon
      elseif action == "flash" then
        -- Script_UseFlash: the window first, then the line and the flash.
        local args = { ... }
        self:cartFieldPokepic(result.mon, function() runFieldMove(self, result, unpack(args)) end)
        return true
      end
    end
    local r = runFieldMove(self, result, ...)
    self.cartPokepicAfter = nil
    return r
  end)

  -- Script_UsedStrength: the line, the window (its cry), then "can move
  -- boulders".  The engine's tail cries again after the line: the window's
  -- cry stands for it.
  local playMonCry = Patch.original(World, "playMonCry")
  Patch.wrap(World, "playMonCry", function(self, mon, ...)
    if mon and self.cartSkipCry == mon then
      self.cartSkipCry = nil
      return
    end
    return playMonCry(self, mon, ...)
  end)
  local runStrength = Patch.original(World, "runStrength")
  Patch.wrap(World, "runStrength", function(self, result, ...)
    if not (result and result.mon) then return runStrength(self, result, ...) end
    self.cartPokepicAfter = result.mon
    self.cartSkipCry = result.mon
    local r = runStrength(self, result, ...)
    self.cartPokepicAfter = nil
    return r
  end)

  -- HeadbuttScript: the line, then the window, then the shake.
  local runHeadbutt = Patch.original(World, "runHeadbutt")
  Patch.wrap(World, "runHeadbutt", function(self, cx, cy, mon, ...)
    if mon then self.cartPokepicAfter = mon end
    local r = runHeadbutt(self, cx, cy, mon, ...)
    self.cartPokepicAfter = nil
    return r
  end)

  -- .FlyScript: the window before the take-off.
  local flyTo = Patch.original(World, "flyTo")
  Patch.wrap(World, "flyTo", function(self, spawnId, mon, ...)
    local spawn = self.landmarks and self.landmarks.spawns and self.landmarks.spawns[spawnId]
    if not mon or self.cartFlyPokepic or not (spawn and spawn.map and self.maps and self.maps[spawn.map]) then
      return flyTo(self, spawnId, mon, ...)
    end
    local args = { ... }
    self:cartFieldPokepic(mon, function()
      self.cartFlyPokepic = true
      flyTo(self, spawnId, mon, unpack(args))
      self.cartFlyPokepic = nil
    end)
    return true
  end)

  if Log then Log.say("pokepic: the mon's colours in the window, and the field moves' pokepic") end
  return true
end

return Pokepic
