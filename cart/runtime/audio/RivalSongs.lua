-- Cap's and Laser's own songs (CapSongs.lua, LaserSongs.lua) as the game's:
-- the `music` registry's defs and their places in the song order.
--   RivalSongs.CAP, .LASER       { encounter, battle, champion } labels
--   RivalSongs.ORDER             the six labels, in the order of their ids
--   RivalSongs.defs(waves)       { [label] = def }, with Polished's waves
--   RivalSongs.order(polished)   Polished's musicOrder with the six after it:
--                                `playmusic` takes a song's place there
local here = (...):match("^(.-)[^%.]+$")
local CapSongs = require(here .. "CapSongs")
local LaserSongs = require(here .. "LaserSongs")

local RivalSongs = {}

RivalSongs.CAP = {
  encounter = "Music_GleamingCapEncounter",
  battle = "Music_GleamingCapBattle",
  champion = "Music_GleamingCapChampion",
}
RivalSongs.LASER = {
  encounter = "Music_GleamingLaserEncounter",
  battle = "Music_GleamingLaserBattle",
  champion = "Music_GleamingLaserChampion",
}

RivalSongs.ORDER = {}
local builders = {}
for _, who in ipairs({ { RivalSongs.CAP, CapSongs }, { RivalSongs.LASER, LaserSongs } }) do
  for _, moment in ipairs({ "encounter", "battle", "champion" }) do
    local label = who[1][moment]
    RivalSongs.ORDER[#RivalSongs.ORDER + 1] = label
    builders[label] = who[2][moment]
  end
end

function RivalSongs.defs(waves)
  local defs = {}
  for label, build in pairs(builders) do
    defs[label] = build()
    defs[label].chip.waves = waves
  end
  return defs
end

function RivalSongs.order(polished)
  local order = {}
  for i, label in ipairs(polished) do order[i] = label end
  for _, label in ipairs(RivalSongs.ORDER) do order[#order + 1] = label end
  return order
end

return RivalSongs
