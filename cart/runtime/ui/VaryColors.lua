-- Polished's colour variation by DVs.
--
-- engine/gfx/vary_colors.asm, VaryColorsByDVs: a mon's two colours move a
-- little with its DVs, so two of the same species are told apart.  Each
-- RGB555 channel moves by GetColorChannelVariedByDV:
--
--   DV %0010: +4; DV %1000: -4; else + (DV & 3) - (DV >> 2);
--   a result under 0 gets +5, a result over 31 gets -5.
--
-- The light colour's red, green and blue follow the HP, Attack and Defense
-- DVs; the dark colour's follow Speed, Special Attack and Special Defense.
-- Smeargle's dark colour is first replaced by one of 16 paints, picked by
-- the low two bits of its Attack and Defense DVs (.SmearglePals, or
-- .SmeargleShinyPals when shiny), and its light colour is left alone.
--
-- Polished varies the party menu's icons (InitPartyMenuOBPals, eggs too),
-- the summary's pic (VaryBGPal1ByTempMonDVs) and the battle pics
-- (SetBattlePal_Pokepic, never a trainer's).  It is the COLOR_VARY initial
-- option, on by default (data/options/default_options.asm); the cart has no
-- initial options screen, so it is on.
--
-- The cache's colours are 8-bit (RomExtractorGen2's scale5, v * 255 / 31
-- rounded), and go back to 5 bits exactly.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local VaryColors = {}

local floor = math.floor

function VaryColors.to5(v) return floor((v or 0) * 31 / 255 + 0.5) end
function VaryColors.to8(v) return floor(v * 255 / 31 + 0.5) end

-- GetColorChannelVariedByDV: `d` 0-31, `e` 0-15.
function VaryColors.channel(d, e)
  local a
  if e == 2 then
    a = d + 4
  elseif e == 8 then
    a = d - 4
  else
    a = (e % 4) + d - floor(e / 4)
  end
  if a < 0 then return a + 5 end
  if a >= 32 then return a - 5 end
  return a
end

local function vary(rgb, r, g, b)
  local c = VaryColors.channel
  return {
    VaryColors.to8(c(VaryColors.to5(rgb[1]), r)),
    VaryColors.to8(c(VaryColors.to5(rgb[2]), g)),
    VaryColors.to8(c(VaryColors.to5(rgb[3]), b)),
  }
end

-- `colors` is a 4-colour palette (white, light, dark, black); returns a new
-- one.  `dvs` is a Polished dvs table (hp, attack, defense, speed,
-- specialAttack, specialDefense, shiny).  `paint` is summary_ui's
-- smearglePaint, for `species` SMEARGLE.
function VaryColors.vary(colors, dvs, species, paint)
  if type(colors) ~= "table" or type(dvs) ~= "table" or not (colors[2] and colors[3]) then
    return colors
  end
  local hp, atk, def = dvs.hp or 0, dvs.attack or 0, dvs.defense or 0
  local spe, sat, sdf = dvs.speed or 0, dvs.specialAttack or 0, dvs.specialDefense or 0
  local light, dark = colors[2], colors[3]
  if species == "SMEARGLE" and paint then
    local set = (dvs.shiny and paint.shiny) or paint.normal
    local pick = set and set[(atk % 4) * 4 + (def % 4) + 1]
    if pick then dark = pick end
  else
    light = vary(light, hp, atk, def)
  end
  dark = vary(dark, spe, sat, sdf)
  return { colors[1], light, dark, colors[4] }
end

-- The battle pics: BattleState:drawPic names the mon, cachedMonColors
-- answers its colours (a trainer's pic goes through cachedTrainerColors).
function VaryColors.patchBattle(BattleState, paint)
  local drawPic = Patch.original(BattleState, "drawPic")
  local cached = Patch.original(BattleState, "cachedMonColors")
  Patch.wrap(BattleState, "drawPic", function(self, mon, ...)
    local before = self.cartVaryMon
    self.cartVaryMon = mon
    local a, b = drawPic(self, mon, ...)
    self.cartVaryMon = before
    return a, b
  end)
  Patch.wrap(BattleState, "cachedMonColors", function(self, species, shiny, ...)
    local colors = cached(self, species, shiny, ...)
    local mon = self.cartVaryMon
    if colors and mon and mon.species == species and type(mon.dvs) == "table" then
      return VaryColors.vary(colors, mon.dvs, species, paint)
    end
    return colors
  end)
end

function VaryColors.apply(_mod, cache, Log)
  local ok, ui = pcall(cache.data, cache, "summary_ui")
  VaryColors.paint = ok and ui and ui.smearglePaint or nil
  VaryColors.patchBattle(require("src.ui.gen2.BattleState"), VaryColors.paint)
  if Log then Log.say("colour variation: on (party icons, the summary's pic, the battle pics)") end
  return true
end

return VaryColors
