-- Moves the cart adds to Polished's 254 (docs/dev/learnset-audit-plan.md,
-- decisions 8 and 9).
--
-- Polished's ROM has no room for another move (its table is full), but the
-- cart does not read moves from the ROM at play time: it reads the cache's
-- `moves` table (moves.lua), and Species.apply registers every entry of it
-- through the engine's public `moves` registry, by name.  So a new move is
-- one more entry in that table, put there in memory right after the cache
-- is ready and before anything reads it (cart/main.lua).  Nothing is
-- written to the cache on disk and no engine function is touched.
--
-- A new move:
--   * reuses an effect the game already has (`effect`), so the engine, the
--     cart's battle rules (battle/Moves.lua, battle/Rules.lua), the
--     abilities and the AI already know it;
--   * has no ROM index and no ROM animation: its animation is a script the
--     cart writes from Polished's own pieces (battle/anims/Play.lua,
--     Play.COMPOSED), with a Crystal fallback (battle/MoveAnims.lua);
--   * is not a TM and not a tutor move (decision 10): only the level-up
--     lists of MOVESETS GLEAMING teach it (Learnsets.lua).
local NewMoves = {}

-- Each record has the cache's fields (src/polished/Moves.lua), without
-- `index` and `animation` (both ROM-only).  `source` says where it came
-- from, as the ROM's say "ROM:Moves[n]".
NewMoves.MOVES = {
  -- The strong physical Water move, Hydro Pump's weight on the other side
  -- (Scarlet and Violet's Wave Crash: 120 power, a third of the damage back).
  -- Brave Bird's effect; the third comes from Rules.THIRD_RECOIL.
  WAVE_CRASH = {
    name = "Wave Crash", type = "WATER", category = "PHYSICAL",
    power = 120, accuracy = 100, pp = 10, priority = 0,
    effect = "EFFECT_RECOIL_HIT", effectChance = 0,
    description = "A wave charge that\nalso hurts user.",
  },
  -- The middle physical Water move (85, 20% Defense down: Crunch's effect).
  LIQUIDATION = {
    name = "Liquidation", type = "WATER", category = "PHYSICAL",
    power = 85, accuracy = 100, pp = 10, priority = 0,
    effect = "EFFECT_DEFENSE_DOWN_HIT", effectChance = 20,
    description = "A water slam that\nmay lower Defense.",
  },
  -- Fire's special move between Ember and Flamethrower (80, 30% burn:
  -- Scald's effect and chance).
  LAVA_PLUME = {
    name = "Lava Plume", type = "FIRE", category = "SPECIAL",
    power = 80, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_BURN_HIT", effectChance = 30,
    description = "Scarlet flames\nthat may burn.",
  },
  -- Ground's special move between Mud-Slap and Earth Power (55, always
  -- lowers Speed: Icy Wind's effect).
  MUD_SHOT = {
    name = "Mud Shot", type = "GROUND", category = "SPECIAL",
    power = 55, accuracy = 95, pp = 15, priority = 0,
    effect = "EFFECT_SPEED_DOWN_HIT", effectChance = 100,
    description = "Hurls mud that\nlowers Speed.",
  },
  -- Poison's physical move between Poison Sting and Poison Jab (50, 50%
  -- poison: Poison Jab's effect).
  POISON_FANG = {
    name = "Poison Fang", type = "POISON", category = "PHYSICAL",
    power = 50, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_POISON_HIT", effectChance = 50,
    description = "A toxic bite that\noften poisons.",
  },
  -- Electric's special move between Thundershock and Thunderbolt (80, 30%
  -- paralysis: Spark's effect and chance).
  DISCHARGE = {
    name = "Discharge", type = "ELECTRIC", category = "SPECIAL",
    power = 80, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_PARALYZE_HIT", effectChance = 30,
    description = "A flare of sparks\nthat may paralyze.",
  },
  -- Grass's physical move between Seed Bomb and Power Whip (90, a high
  -- critical rate as Slash's: Damage.HIGH_CRITICAL).
  LEAF_BLADE = {
    name = "Leaf Blade", type = "GRASS", category = "PHYSICAL",
    power = 90, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_NORMAL_HIT", effectChance = 0,
    description = "Has a high criti-\ncal hit ratio.",
  },
  -- Ghost's physical priority move (40, +1 as Aqua Jet's and Quick
  -- Attack's: the priority comes from `priority`, battle/Moves.lua).
  SHADOW_SNEAK = {
    name = "Shadow Sneak", type = "GHOST", category = "PHYSICAL",
    power = 40, accuracy = 100, pp = 30, priority = 1,
    effect = "EFFECT_PRIORITY_HIT", effectChance = 0,
    description = "A shadow strike.\nAlways goes first.",
  },

  -- The second wave (docs/dev/new-moves-wave2-plan.md, PR 1): nine moves
  -- that are data and an animation, each on an effect the game has.

  -- Dragon's early physical move (40 twice: Double Kick's effect).
  DUAL_CHOP = {
    name = "Dual Chop", type = "DRAGON", category = "PHYSICAL",
    power = 40, accuracy = 90, pp = 15, priority = 0,
    effect = "EFFECT_DOUBLE_HIT", effectChance = 0,
    description = "Chops the foe with\nbrutal hits twice.",
  },
  -- Bug's early special move (50, always lowers Sp. Atk).
  STRUGGLE_BUG = {
    name = "Struggle Bug", type = "BUG", category = "SPECIAL",
    power = 50, accuracy = 100, pp = 20, priority = 0,
    effect = "EFFECT_SP_ATK_DOWN_HIT", effectChance = 100,
    description = "A resisting buzz.\nLowers Sp.Atk.",
  },
  -- Bug's middle special move (75, 10% confusion: Psybeam's effect).
  SIGNAL_BEAM = {
    name = "Signal Beam", type = "BUG", category = "SPECIAL",
    power = 75, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_CONFUSE_HIT", effectChance = 10,
    description = "A strange beam\nthat may confuse.",
  },
  -- Dark's early special move (55, always lowers Sp. Atk; a sound move).
  SNARL = {
    name = "Snarl", type = "DARK", category = "SPECIAL",
    power = 55, accuracy = 95, pp = 15, priority = 0,
    effect = "EFFECT_SP_ATK_DOWN_HIT", effectChance = 100,
    description = "A fierce yell that\nlowers Sp.Atk.",
  },
  -- Steel's early special move (65, 30% accuracy down: Octazooka's effect).
  MIRROR_SHOT = {
    name = "Mirror Shot", type = "STEEL", category = "SPECIAL",
    power = 65, accuracy = 85, pp = 10, priority = 0,
    effect = "EFFECT_ACCURACY_DOWN_HIT", effectChance = 30,
    description = "A flash of light\nmay cut accuracy.",
  },
  -- Fairy's middle physical move (75, always lowers Sp. Atk).
  SPIRIT_BREAK = {
    name = "Spirit Break", type = "FAIRY", category = "PHYSICAL",
    power = 75, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_SP_ATK_DOWN_HIT", effectChance = 100,
    description = "A mighty hit that\nlowers Sp.Atk.",
  },
  -- Fairy's early physical move, the only invented one (40, no effect):
  -- the newer games have no weak physical Fairy move.
  PIXIE_SLAP = {
    name = "Pixie Slap", type = "FAIRY", category = "PHYSICAL",
    power = 40, accuracy = 100, pp = 30, priority = 0,
    effect = "EFFECT_NORMAL_HIT", effectChance = 0,
    description = "A sparkling slap\nwith fairy power.",
  },
  -- Psychic's middle physical move (70, a high critical rate as Slash's:
  -- Damage.HIGH_CRITICAL; a slicing move that makes no contact).
  PSYCHO_CUT = {
    name = "Psycho Cut", type = "PSYCHIC", category = "PHYSICAL",
    power = 70, accuracy = 100, pp = 20, priority = 0,
    effect = "EFFECT_NORMAL_HIT", effectChance = 0,
    description = "Has a high criti-\ncal hit ratio.",
  },
  -- Fighting's early special move (40, +1 as Mach Punch's).
  VACUUM_WAVE = {
    name = "Vacuum Wave", type = "FIGHTING", category = "SPECIAL",
    power = 40, accuracy = 100, pp = 30, priority = 1,
    effect = "EFFECT_PRIORITY_HIT", effectChance = 0,
    description = "A vacuum punch.\nAlways goes first.",
  },

  -- The second wave's PR 2: the five that need a rule of the cart's.

  -- The elemental fangs (65): the status at 10% from the record, and a
  -- flinch at 10% from Moves.MOVE_FLINCH (rolled with the held-item flinch,
  -- HeldItems.flinch).
  FIRE_FANG = {
    name = "Fire Fang", type = "FIRE", category = "PHYSICAL",
    power = 65, accuracy = 95, pp = 15, priority = 0,
    effect = "EFFECT_BURN_HIT", effectChance = 10,
    description = "A fiery bite. May\nburn or flinch.",
  },
  ICE_FANG = {
    name = "Ice Fang", type = "ICE", category = "PHYSICAL",
    power = 65, accuracy = 95, pp = 15, priority = 0,
    effect = "EFFECT_FREEZE_HIT", effectChance = 10,
    description = "An icy bite. May\nfreeze or flinch.",
  },
  THUNDER_FANG = {
    name = "Thunder Fang", type = "ELECTRIC", category = "PHYSICAL",
    power = 65, accuracy = 95, pp = 15, priority = 0,
    effect = "EFFECT_PARALYZE_HIT", effectChance = 10,
    description = "A shocking bite.\nMay stun/flinch.",
  },
  -- Dragon's strong special move (130; the user's Sp. Atk falls 2 after a
  -- hit: Moves.SELF_DROP_MOVES, beside Close Combat's).
  DRACO_METEOR = {
    name = "Draco Meteor", type = "DRAGON", category = "SPECIAL",
    power = 130, accuracy = 90, pp = 5, priority = 0,
    effect = "EFFECT_NORMAL_HIT", effectChance = 0,
    description = "Comets that sharp-\nly cut own Sp.Atk.",
  },
  -- Ghost's strong physical move (90): Fly's effect, vanishing on the first
  -- turn and striking on the second.  Nothing reaches it in between; its
  -- own charge line (NewMoves.patchCharge).
  PHANTOM_FORCE = {
    name = "PhantomForce", type = "GHOST", category = "PHYSICAL",
    power = 90, accuracy = 100, pp = 10, priority = 0,
    effect = "EFFECT_FLY", effectChance = 0,
    description = "Vanishes, then\nstrikes next turn.",
  },
  -- Dark's strong physical move (95), with the target's own Attack and its
  -- stage in place of the user's (Rules.FOE_ATTACK).  Added by gpicart
  -- while PR 2 was coded.
  FOUL_PLAY = {
    name = "Foul Play", type = "DARK", category = "PHYSICAL",
    power = 95, accuracy = 100, pp = 15, priority = 0,
    effect = "EFFECT_NORMAL_HIT", effectChance = 0,
    description = "Uses the foe's own\nAttack to hit it.",
  },
  -- Ice's three kicks (20, 40, 60): Triple Kick's effect, with each kick
  -- after the first rolling its own accuracy (Moves.TRIPLE_HIT_ACCURACY).
  -- Added by gpicart while PR 2 was coded.
  TRIPLE_AXEL = {
    name = "Triple Axel", type = "ICE", category = "PHYSICAL",
    power = 20, accuracy = 90, pp = 10, priority = 0,
    effect = "EFFECT_TRIPLE_KICK", effectChance = 0,
    description = "Three spin kicks,\neach one harder.",
  },
}

-- The new moves' names, in a fixed order.
function NewMoves.ids()
  local out = {}
  for id in pairs(NewMoves.MOVES) do out[#out + 1] = id end
  table.sort(out)
  return out
end

-- A full record for `id`, in the cache's shape.
function NewMoves.record(id)
  local m = NewMoves.MOVES[id]
  if not m then return nil end
  return {
    id = id, name = m.name, type = m.type, category = m.category,
    power = m.power, accuracy = m.accuracy, accuracyRaw = m.accuracy, pp = m.pp,
    priority = m.priority or 0, effect = m.effect, effectChance = m.effectChance or 0,
    description = m.description, source = "cart:NewMoves",
  }
end

-- Adds every new move to `moves` (the cache's moves table, id -> record)
-- that does not have it yet.  A move whose name the ROM already uses is
-- left alone (a newer Polished could have it).  Answers the ids added.
function NewMoves.extend(moves)
  local added = {}
  if type(moves) ~= "table" then return added end
  for _, id in ipairs(NewMoves.ids()) do
    if moves[id] == nil then
      moves[id] = NewMoves.record(id)
      added[#added + 1] = id
    end
  end
  return added
end

-- The wiring: the cache's moves table, extended where every reader finds
-- it (Cache:data keeps one table per name).
function NewMoves.apply(cache, Log)
  local ok, moves = pcall(cache.data, cache, "moves")
  if not ok or type(moves) ~= "table" then
    if Log then Log.say("new moves: no moves table in the cache (%s)", tostring(moves)) end
    return {}
  end
  local added = NewMoves.extend(moves)
  if Log then Log.say("new moves: %d added (%s)", #added, table.concat(added, ", ")) end
  return added
end

-- Phantom Force's first turn says its own line: the engine picks the charge
-- line by move (Fly's "flew up high!", Dig's "dug a hole!"), and Phantom
-- Force, on Fly's effect, would fly.  The line is one more ROM-text label;
-- the engine's Effects.chargeText answers it for this move.
NewMoves.VANISH_LABEL = "_BattleVanishedText"
NewMoves.VANISH_TEXT = "\nvanished at once!{PROMPT}"
NewMoves.CHARGE_LABELS = { PHANTOM_FORCE = NewMoves.VANISH_LABEL }

function NewMoves.patch(mod, Log)
  local registry = mod and mod.content and mod.content.rom_text
  if registry then registry:override(NewMoves.VANISH_LABEL, NewMoves.VANISH_TEXT) end
  local ok, Effects = pcall(require, "src.battle.gen2.Effects")
  if not ok or type(Effects) ~= "table" or type(Effects.chargeText) ~= "function" then
    if Log then Log.say("new moves: no Effects.chargeText to patch") end
    return false
  end
  local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
  local chargeText = Patch.original(Effects, "chargeText")
  Patch.wrap(Effects, "chargeText", function(data, effect, moveId, name)
    local label = NewMoves.CHARGE_LABELS[moveId]
    local charge = label and Effects.CHARGE and Effects.CHARGE[effect]
    if not charge then return chargeText(data, effect, moveId, name) end
    -- The engine's own line, with this move's label in place of Fly's.
    local saved = charge.text
    charge.text = label
    local okText, text = pcall(chargeText, data, effect, moveId, name)
    charge.text = saved
    if not okText then error(text, 0) end
    return text
  end)
  return true
end

return NewMoves
