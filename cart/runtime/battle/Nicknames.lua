-- The rivals' Pokemon have nicknames (docs/dev/rival-nicknames-plan.md).
--
-- Looks only: the battle shows the nickname wherever it shows a Pokemon's
-- name (the enemy HUD, "sent out", the "Foe ..." lines).  Fixed by species
-- line, so Mareep, Flaaffy and Ampharos are all Beacon, in the story, the
-- rematches, the house visits and the summit (the same classes).
--
--   * Cap and Laser from their first battle, Lyra from hers (LYRA1, LYRA2).
--   * Silver only after his Victory Road battle: losing there, Lance's words
--     reach him, so every RIVAL2 row (Mt. Moon, the Indigo Plateau, the
--     house visits) names them.  Every RIVAL0 and RIVAL1 row (the Victory
--     Road's included) names none.
--   * The line is read on the ROM's row (`mon.cartRow`), before LEVEL
--     SCALING: a line the scaling evolved keeps its name.  An added Pokemon
--     (the Hard third, a boss's extra slot) by its own species.
--   * A Pokemon that already has a nickname keeps it; a species with no name
--     in the table stays as it is.
--   * RANDOMIZER: a Pokemon the randomizer changed gets none (the name would
--     sit on another species).  EXTRAS Off: none (Polished's own only).
--
-- One link on `trainer.party`, outside Identity's (HookOrder.lua).
local MODULE = ...
local BASE = MODULE and MODULE:match("^(.-)[^%.]+$") or "cart.runtime.battle."
local RUNTIME = BASE:match("^(.-)battle%.$") or "cart.runtime."

local Nicknames = {}

Nicknames.MAX = 10

-- Class id -> { species, nickname } pairs; any member of a line names it.
local SILVER = {
  { "CHIKORITA", "Thorn" }, { "CYNDAQUIL", "Scorch" }, { "TOTODILE", "Fang" },
  { "ZUBAT", "Vesper" }, { "GASTLY", "Wraith" }, { "SNEASEL", "Shiv" },
  { "MAGNEMITE", "Static" }, { "ABRA", "Cipher" },
}
-- Lyra's starter has Polished's own nickname (Chicory, Cinder, Toto), kept.
local LYRA = {
  { "PIDGEY", "Skye" }, { "MARILL", "Bubbles" }, { "MAREEP", "Fluffy" },
  { "SUNKERN", "Sunny" }, { "GROWLITHE", "Biscuit" }, { "GIRAFARIG", "Domino" },
}
Nicknames.RIVALS = {
  -- Cap: a ship's captain.
  CAP = {
    { "MAREEP", "Beacon" }, { "SQUIRTLE", "Cannon" }, { "KADABRA", "Sage" },
    { "SCYTHER", "Cutlass" }, { "VAPOREON", "Monsoon" }, { "DRATINI", "Mistral" },
  },
  -- Laser: Miami in the 90s.
  LASER = {
    { "CHARMANDER", "Heat" }, { "GASTLY", "Neon" }, { "UMBREON", "Vice" },
    { "LARVITAR", "Hurricane" }, { "DRATINI", "Sunset" }, { "TOTODILE", "Riptide" },
  },
  LYRA1 = LYRA,
  LYRA2 = LYRA,
  RIVAL2 = SILVER,
}

-- The class's { root = nickname } for this trainer, or nil when it names
-- none.  `root(species)` is the line's root (Shinies.roots).
function Nicknames.names(class, _trainer, root)
  local classId = type(class) == "table" and class.id or class
  local list = Nicknames.RIVALS[classId]
  if not list then return nil end
  local out = {}
  for _, p in ipairs(list) do out[root(p[1])] = p[2] end
  return out
end

-- The step on a dressed team.  `entry` is Identity's { class, trainer };
-- `env`: root, extras (bool).  Answers how many were named.
function Nicknames.apply(entry, party, env)
  if not (entry and type(party) == "table") or env.extras == false then return 0 end
  local names = Nicknames.names(entry.class, entry.trainer, env.root)
  if not names then return 0 end
  local rows = entry.trainer and entry.trainer.party or {}
  for _, row in ipairs(rows) do if type(row) == "table" and row.stats then return 0 end end
  local n, count = 0, 0
  for _, mon in ipairs(party) do
    if type(mon) == "table" then
      local added = mon.cartCompany or mon.cartBossExtra
      if not added then n = n + 1 end
      local row = not added and rows[mon.cartRow or n] or nil
      local species = row and row.species or mon.species
      local name = species and names[env.root(species)]
      if name and not mon.nickname and not mon.isEgg and not mon.cartRandomized then
        mon.nickname = name
        count = count + 1
      end
    end
  end
  return count
end

function Nicknames.install(mod, HookOrder, Log)
  local Identity = require(BASE .. "Identity")
  local Shinies = require(BASE .. "Shinies")
  local root
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    local result = nextFn(classId, memberId, party) or party
    local byClass = Nicknames.RIVALS[classId] and Identity.state.trainers[classId]
    local entry = byClass and byClass[memberId]
    if entry then
      root = root or Shinies.roots(Identity.state.species)
      local game = mod.game
      local Options = Identity.state.options or require(RUNTIME .. "Options")
      Nicknames.apply(entry, result, { root = root, extras = Options.extrasOn(game and game.save) })
    end
    return result
  end, HookOrder.of("trainer.party", "Nicknames"))
  if Log then Log.say("nicknames: %d rival classes", Nicknames.count()) end
end

function Nicknames.count()
  local n = 0
  for _ in pairs(Nicknames.RIVALS) do n = n + 1 end
  return n
end

return Nicknames
