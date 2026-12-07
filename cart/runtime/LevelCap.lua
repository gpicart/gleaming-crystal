-- The level cap.
--
-- Not Polished's (it was left out of phase 12).  With LEVEL CAP on (off by
-- default), the party gains no experience past the ace of the next leader:
--   * Johto, in the gyms' order (Falkner, Bugsy, Whitney, Morty, Chuck,
--     Jasmine, Pryce, Clair): the first leader whose badge is missing;
--   * with the eight Johto badges and the Hall of Fame not entered yet: the
--     Champion's (Lance's) ace;
--   * after the Hall of Fame: the lowest ace among the Kanto leaders whose
--     badge is missing;
--   * with the sixteen badges: Red's ace; with Red beaten: no cap.
-- The aces are read from the trainer data (each leader's first party, the
-- highest level in it), not written here: a cache with other levels moves
-- the caps with it.
--
-- At the cap a Pokemon still gets its EVs but no experience, and the battle
-- says "X is at the level cap!" once for it; experience that would carry it
-- past the cap stops at the cap's first point.  A Rare Candy and the Exp.
-- Candies are refused with the same line.  The Day-Care's levels and
-- evolution are untouched.
--
-- Mechanisms: Experience.lua's pass (the battle.exp_award hook) asks
-- LevelCap.forSave; ItemEffects.useOnMon wrapped for the Rare Candy and the
-- Candy Jar's screen (ui/CandyJar.lua's UI.newScreen) for the Exp. Candies
-- (patches, docs/dev/cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local PREFIX = (...):match("^(.-)[^%.]+$")
local LevelCap = {}

LevelCap.MAX_LEVEL = 100

-- { class, badge name, position in wJohtoBadges / wKantoBadges }.
LevelCap.JOHTO = {
  { "FALKNER", "ZEPHYR", 1 }, { "BUGSY", "HIVE", 2 }, { "WHITNEY", "PLAIN", 3 }, { "MORTY", "FOG", 4 },
  { "CHUCK", "STORM", 6 }, { "JASMINE", "MINERAL", 5 }, { "PRYCE", "GLACIER", 7 }, { "CLAIR", "RISING", 8 },
}
LevelCap.KANTO = {
  { "BROCK", "BOULDER", 1 }, { "MISTY", "CASCADE", 2 }, { "LT_SURGE", "THUNDER", 3 }, { "ERIKA", "RAINBOW", 4 },
  { "JANINE", "SOUL", 5 }, { "SABRINA", "MARSH", 6 }, { "BLAINE", "VOLCANO", 7 }, { "BLUE", "EARTH", 8 },
}
LevelCap.CHAMPION = "CHAMPION"
LevelCap.RED = "RED"

LevelCap.TEXT = "%s is at the level cap!"

LevelCap.state = { options = nil, classes = nil }

local function has(set, name, position)
  if type(set) ~= "table" then return false end
  return set[name] == true or set[name .. "BADGE"] == true or set[position] == true
end

-- A class's ace: the highest level in its first trainer's party.  `classes`
-- is the trainer data's classes table (by id).
function LevelCap.ace(classes, id)
  local class = type(classes) == "table" and classes[id]
  local trainers = type(class) == "table" and class.trainers
  local first = type(trainers) == "table" and (trainers[1] or trainers["1"])
  local best
  for _, mon in ipairs(type(first) == "table" and first.party or {}) do
    local level = tonumber(mon.level)
    if level and level <= LevelCap.MAX_LEVEL and (not best or level > best) then best = level end
  end
  return best
end

-- The cap for a save's progress, or nil for none.  `hallOfFame` answers
-- whether the Hall of Fame has been entered.
function LevelCap.cap(save, classes, hallOfFame)
  if type(save) ~= "table" then return nil end
  if save.gleamingRedBeaten then return nil end
  local player = save.player or {}
  for _, row in ipairs(LevelCap.JOHTO) do
    if not has(player.badges, row[2], row[3]) then return LevelCap.ace(classes, row[1]) end
  end
  if not hallOfFame then return LevelCap.ace(classes, LevelCap.CHAMPION) end
  local lowest
  for _, row in ipairs(LevelCap.KANTO) do
    if not has(player.kantoBadges, row[2], row[3]) then
      local ace = LevelCap.ace(classes, row[1])
      if ace and (not lowest or ace < lowest) then lowest = ace end
    end
  end
  if lowest then return lowest end
  return LevelCap.ace(classes, LevelCap.RED)
end

function LevelCap.enabled(save)
  local Options = LevelCap.state.options
  return Options ~= nil and Options.get(save, "levelCap") == true
end

-- The cap in play for a save: nil when the option is off or there is none.
function LevelCap.forSave(save)
  if not LevelCap.enabled(save) then return nil end
  local hof = false
  local okH, HallOfFame = pcall(require, "src.core.gen2.HallOfFame")
  if okH and HallOfFame.hasEntered then hof = HallOfFame.hasEntered(save) and true or false end
  return LevelCap.cap(save, LevelCap.state.classes and LevelCap.state.classes(), hof)
end

-- Whether a Pokemon is at (or past) the cap.
function LevelCap.at(mon, cap)
  return cap ~= nil and type(mon) == "table" and (tonumber(mon.level) or 1) >= cap
end

-- Experience clamped so that it stops at the cap's first point:
-- `toCap` is the experience the cap's level starts at.
function LevelCap.clamp(amount, experience, toCap)
  if not toCap then return amount end
  return math.max(0, math.min(amount, toCap - (experience or 0)))
end

function LevelCap.line(name)
  return LevelCap.TEXT:format(name or "?")
end

local function monName(mon, data)
  local def = data and data.pokemon and data.pokemon[mon.species]
  return mon.nickname or (def and def.name) or mon.species
end

-- The Rare Candy and the Candy Jar.
function LevelCap.patchItems(ItemEffects, CandyJarUI, CandyJar, getGame)
  if ItemEffects and not ItemEffects.cartLevelCap then
    ItemEffects.cartLevelCap = true
    local useOnMon = Patch.original(ItemEffects, "useOnMon")
    Patch.wrap(ItemEffects, "useOnMon", function(itemId, mon, data, extra)
      if itemId == "RARE_CANDY" and type(mon) == "table" and not mon.isEgg then
        local game = (extra and extra.game) or getGame()
        local cap = LevelCap.forSave(game and game.save)
        if LevelCap.at(mon, cap) then
          return { used = false, text = LevelCap.line(monName(mon, data)) }
        end
      end
      return useOnMon(itemId, mon, data, extra)
    end)
  end
  if CandyJarUI and CandyJar and not CandyJarUI.cartLevelCap then
    CandyJarUI.cartLevelCap = true
    local newScreen = Patch.original(CandyJarUI, "newScreen")
    Patch.wrap(CandyJarUI, "newScreen", function(ctx, party, mon)
      local screen = newScreen(ctx, party, mon)
      local game = ctx and ctx.game
      local cap = LevelCap.forSave(game and game.save)
      if not cap then return screen end
      if LevelCap.at(mon, cap) then
        -- The "none" page with the cap's line instead of "You don't have
        -- any.", which A or B closes.
        local state = screen.state
        local texts = setmetatable({ none = LevelCap.line(monName(mon, game.data)) },
          { __index = state and state.ui and state.ui.texts or {} })
        screen.state = setmetatable({ ui = setmetatable({ texts = texts }, { __index = state and state.ui }) },
          { __index = state })
        screen.phase = "none"
        return screen
      end
      -- Under the cap: the candies stop at the cap's level.
      local function capped(fn)
        return function(self, ...)
          local old = CandyJar.MAX_LEVEL
          CandyJar.MAX_LEVEL = math.min(old, cap)
          local ok, a, b = pcall(fn, self, ...)
          CandyJar.MAX_LEVEL = old
          if not ok then error(a, 0) end
          return a, b
        end
      end
      screen.confirmQuantity = capped(screen.confirmQuantity)
      screen.use = capped(screen.use)
      return screen
    end)
  end
end

function LevelCap.apply(mod, Options, Log)
  LevelCap.state.options = Options
  LevelCap.state.classes = function()
    local data = mod.game and mod.game.data
    return data and data.trainers and data.trainers.classes
  end
  local okU, CandyJarUI = pcall(require, PREFIX .. "ui.CandyJar")
  local okC, CandyJar = pcall(require, PREFIX .. "CandyJar")
  LevelCap.patchItems(require("src.core.gen2.ItemEffects"), okU and CandyJarUI or nil,
    okC and CandyJar or nil, function() return mod.game end)
  Log.say("level cap: the next leader's ace (LEVEL CAP)")
end

return LevelCap
