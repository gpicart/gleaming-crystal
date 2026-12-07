-- PR 5's egg lists (docs/dev/tm-tutor-egg-plan.md, decision 8: egg moves are
-- the line's alternate kit).  Drafted with tools/egg_draft.lua from Pokemon
-- Showdown's learnsets (2026-12-02), then reviewed by hand.
--
-- The species of an evolution line share one egg list, as in the ROM, so a
-- row names every stage (a stage with its own ROM list, as Sirfetch'd, has
-- a row of its own).  The ROM's egg moves stay; a row adds:
--   * `add`: the egg moves of the newest generation in which the species
--     has any (Let's Go has none, and Scarlet and Violet turned many egg
--     moves into TMs this game lacks), kept to the moves the game has;
--   * `ours`: the moves the level-up audit took out of the line that it
--     can learn no other way, less the weak ones.  The newer games do not
--     give these.  Cut in review as off-theme: Beedrill's Outrage, Grimer's
--     Moonblast, Seel's and Lapras's Megahorn.
--   * `drop`: ROM egg moves taken out of a line whose role is the other
--     side (2026-12-03): the special attackers' lists were mostly weak
--     physical moves, so they keep their special and utility moves and at
--     most one strong physical move (Typhlosion's and Magmortar's Flare
--     Blitz) for a physical build.
-- The plan's level-up-only moves (decision 3) are never egg moves.
local LINES = {
  { "BULBASAUR IVYSAUR VENUSAUR", add = "CURSE TOXIC", ours = "ANCIENTPOWER" },
  { "CHARMANDER CHARMELEON CHARIZARD", add = "COUNTER IRON_TAIL" },
  { "SQUIRTLE WARTORTLE BLASTOISE", ours = "CLOSE_COMBAT" },
  { "CATERPIE METAPOD BUTTERFREE", ours = "AGILITY HYPNOSIS" },
  { "SPEAROW FEAROW", add = "STEEL_WING" },
  { "EKANS ARBOK", add = "SUCKER_PUNCH", ours = "HAZE" },
  { "SANDSHREW SANDSLASH", add = "CURSE HONE_CLAWS ICE_SHARD MIRROR_COAT MUD_SLAP", ours = "MAGNITUDE SUPER_FANG" },
  { "NIDORAN_F NIDORINA NIDOQUEEN", add = "COUNTER", ours = "HEALINGLIGHT OUTRAGE" },
  { "NIDORAN_M NIDORINO NIDOKING", add = "SUCKER_PUNCH THRASH", ours = "HEALINGLIGHT OUTRAGE" },
  { "VULPIX NINETALES", add = "MOONBLAST", ours = "HEALINGLIGHT NIGHT_SHADE" },
  { "ZUBAT GOLBAT CROBAT", add = "CURSE", ours = "AIR_SLASH HAZE" },
  { "ODDISH GLOOM VILEPLUME BELLOSSOM", add = "LEECH_SEED", ours = "HEAL_BELL PLAY_ROUGH" },
  { "PARAS PARASECT", add = "BUG_BITE COUNTER ENDURE", ours = "HEALINGLIGHT" },
  { "VENONAT VENOMOTH", add = "BUG_BITE VENOSHOCK" },
  { "DIGLETT DUGTRIO", add = "HONE_CLAWS THRASH", ours = "MAGNITUDE" },
  { "MEOWTH PERSIAN PERRSERKER", add = "CURSE DOUBLE_EDGE", ours = "BUBBLE_BEAM COUNTER NASTY_PLOT POWER_GEM" },
  { "PSYDUCK GOLDUCK", ours = "NASTY_PLOT" },
  { "MANKEY PRIMEAPE ANNIHILAPE", add = "CURSE" },
  { "GROWLITHE ARCANINE", add = "DOUBLE_EDGE", ours = "BATON_PASS DRAGON_DANCE OUTRAGE REVERSAL" },
  { "POLIWAG POLIWHIRL POLITOED POLIWRATH", ours = "GROWTH LOW_KICK" },
  { "ABRA KADABRA ALAKAZAM", ours = "BATON_PASS CONFUSE_RAY FUTURE_SIGHT" },
  { "MACHOP MACHOKE MACHAMP", add = "COUNTER", ours = "REVERSAL" },
  { "BELLSPROUT WEEPINBELL VICTREEBEL", add = "SUCKER_PUNCH" },
  { "TENTACOOL TENTACRUEL", ours = "BARRIER HYDRO_PUMP POWER_WHIP" },
  { "GEODUDE GRAVELER GOLEM", add = "COUNTER CURSE DYNAMICPUNCH ENDURE ZAP_CANNON", ours = "ANCIENTPOWER MAGNITUDE" },
  { "PONYTA RAPIDASH", add = "DOUBLE_EDGE", ours = "LOW_KICK" },
  { "MAGNEMITE MAGNETON MAGNEZONE", add = "EXPLOSION", ours = "BARRIER MIRROR_COAT QUICK_ATTACK" },
  { "FARFETCH_D", add = "COUNTER CURSE DOUBLE_EDGE", ours = "AIR_SLASH HI_JUMP_KICK MUD_SLAP" },
  { "SIRFETCH_D", add = "CURSE DOUBLE_EDGE", ours = "MUD_SLAP REVERSAL" },
  { "DODUO DODRIO", ours = "HI_JUMP_KICK REVERSAL" },
  { "GRIMER MUK", add = "CURSE", ours = "TOXIC_SPIKES" },
  { "SHELLDER CLOYSTER", ours = "BITE PIN_MISSILE TOXIC_SPIKES" },
  { "GASTLY HAUNTER GENGAR", add = "TOXIC" },
  { "ONIX STEELIX", add = "ROLLOUT", ours = "ANCIENTPOWER" },
  { "DROWZEE HYPNO", add = "FIRE_PUNCH ICE_PUNCH PSYCHO_CUT THUNDERPUNCH", ours = "FUTURE_SIGHT LOW_KICK NASTY_PLOT" },
  { "KRABBY KINGLER", add = "ANCIENTPOWER NIGHT_SLASH SLASH" },
  { "VOLTORB ELECTRODE", add = "LEECH_SEED", ours = "BUG_BUZZ" },
  { "EXEGGCUTE EXEGGUTOR", add = "CURSE POISONPOWDER SLEEP_POWDER STUN_SPORE", ours = "LOW_KICK POWER_WHIP" },
  { "CUBONE MAROWAK", add = "CURSE", ours = "LOW_KICK MAGNITUDE OUTRAGE REVERSAL" },
  { "LICKITUNG LICKILICKY", add = "CURSE", ours = "BELLY_DRUM" },
  { "KOFFING WEEZING", add = "CURSE" },
  { "RHYHORN RHYDON RHYPERIOR", add = "CURSE", ours = "ANCIENTPOWER CLOSE_COMBAT OUTRAGE" },
  { "TANGELA TANGROWTH", ours = "BATON_PASS GROWTH PAIN_SPLIT" },
  { "KANGASKHAN", add = "COUNTER DOUBLE_EDGE", ours = "LOW_KICK MACH_PUNCH REVERSAL" },
  { "GOLDEEN SEAKING", add = "HAZE MUD_SLAP" },
  { "STARYU STARMIE", ours = "HYPNOSIS PAIN_SPLIT" },
  { "SCYTHER SCIZOR KLEAVOR", ours = "AIR_SLASH CRUNCH GLARE" },
  { "PINSIR", add = "THRASH", ours = "OUTRAGE" },
  { "TAUROS", add = "CURSE", ours = "OUTRAGE QUICK_ATTACK" },
  { "MAGIKARP GYARADOS", ours = "HURRICANE HYDRO_PUMP OUTRAGE" },
  { "LAPRAS", add = "ANCIENTPOWER CURSE", ours = "HYDRO_PUMP OUTRAGE" },
  { "EEVEE JOLTEON VAPOREON FLAREON ESPEON UMBREON LEAFEON GLACEON SYLVEON",
    add = "CURSE MUD_SLAP",
    ours = "PLAY_ROUGH REVERSAL" },
  { "PORYGON PORYGON2 PORYGON_Z", ours = "BARRIER GROWTH MIRROR_COAT PAIN_SPLIT" },
  { "OMANYTE OMASTAR", add = "BITE", ours = "ICICLE_SPEAR" },
  { "KABUTO KABUTOPS", ours = "ANCIENTPOWER LOW_KICK NIGHT_SLASH SHELL_SMASH" },
  { "AERODACTYL", add = "CURSE DRAGONBREATH", ours = "ANCIENTPOWER" },
  { "ARTICUNO", ours = "BRAVE_BIRD" },
  { "ZAPDOS", ours = "BRAVE_BIRD EXTRASENSORY" },
  { "MOLTRES", ours = "BRAVE_BIRD EXTRASENSORY" },
  { "DRATINI DRAGONAIR DRAGONITE", add = "DRAGONBREATH", ours = "BARRIER CLOSE_COMBAT HURRICANE" },
  { "MEWTWO", ours = "FUTURE_SIGHT" },
  { "CHIKORITA BAYLEEF MEGANIUM", ours = "OUTRAGE" },
  { "CYNDAQUIL QUILAVA TYPHLOSION", ours = "CALM_MIND",
    drop = "CLOSE_COMBAT DOUBLE_KICK FORESIGHT FURY_STRIKES QUICK_ATTACK REVERSAL THRASH" },
  { "TOTODILE CROCONAW FERALIGATR", add = "COUNTER" },
  { "SENTRET FURRET", ours = "AMNESIA" },
  { "LEDYBA LEDIAN", add = "BUG_BITE BUG_BUZZ COUNTER ENDURE", ours = "AIR_SLASH BARRIER" },
  { "SPINARAK ARIADOS", ours = "GROWTH" },
  { "CHINCHOU LANTURN", add = "SUCKER_PUNCH", ours = "HYDRO_PUMP LIGHT_SCREEN REVERSAL" },
  { "PICHU PIKACHU RAICHU", ours = "EXTREMESPEED MUD_SLAP PETAL_DANCE SING" },
  { "CLEFFA CLEFAIRY CLEFABLE", ours = "PLAY_ROUGH" },
  { "IGGLYBUFF JIGGLYPUFF WIGGLYTUFF", add = "ROLLOUT", ours = "NASTY_PLOT PLAY_ROUGH" },
  { "TOGEPI TOGETIC TOGEKISS", add = "AERIAL_ACE", ours = "EXTREMESPEED HEAL_BELL HURRICANE PLAY_ROUGH SING" },
  { "NATU XATU", ours = "FUTURE_SIGHT RECOVER",
    drop = "DRILL_PECK FEINT_ATTACK QUICK_ATTACK STEEL_WING ZEN_HEADBUTT" },
  { "MAREEP FLAAFFY AMPHAROS", ours = "OUTRAGE" },
  { "HOPPIP SKIPLOOM JUMPLUFF", ours = "AMNESIA" },
  { "AIPOM AMBIPOM", add = "IRON_TAIL", ours = "NASTY_PLOT" },
  { "SUNKERN SUNFLORA", add = "CURSE ENCORE LEECH_SEED", ours = "AGILITY" },
  { "YANMA YANMEGA", ours = "BATON_PASS", drop = "FEINT_ATTACK LEECH_LIFE REVERSAL" },
  { "WOOPER QUAGSIRE CLODSIRE", add = "CURSE HAZE", ours = "BELLY_DRUM GUNK_SHOT" },
  { "MURKROW HONCHKROW", ours = "BATON_PASS NASTY_PLOT" },
  { "MISDREAVUS MISMAGIUS", add = "CURSE SUCKER_PUNCH", ours = "PERISH_SONG" },
  { "GIRAFARIG FARIGIRAF", ours = "CRUNCH" },
  { "PINECO FORRETRESS", add = "COUNTER", ours = "AGILITY REVERSAL" },
  { "DUNSPARCE DUDUNSPARCE", add = "AQUA_TAIL CURSE HEADBUTT", ours = "HURRICANE OUTRAGE REVERSAL" },
  { "GLIGAR GLISCOR", add = "DOUBLE_EDGE" },
  { "SNUBBULL GRANBULL", add = "COUNTER" },
  { "QWILFISH OVERQWIL", add = "AQUA_JET AQUA_TAIL", ours = "HYDRO_PUMP PAIN_SPLIT REVERSAL" },
  { "SHUCKLE", add = "TOXIC", ours = "REVERSAL" },
  { "HERACROSS", add = "DOUBLE_EDGE NIGHT_SLASH SEISMIC_TOSS", ours = "REVERSAL" },
  { "SNEASEL WEAVILE SNEASLER", add = "NIGHT_SLASH", ours = "HEALINGLIGHT LOW_KICK NASTY_PLOT" },
  { "TEDDIURSA URSARING URSALUNA", add = "DOUBLE_EDGE" },
  { "SLUGMA MAGCARGO", add = "ROLLOUT", ours = "PAIN_SPLIT" },
  { "SWINUB PILOSWINE MAMOSWINE", add = "CURSE DOUBLE_EDGE", ours = "AMNESIA MAGNITUDE REVERSAL" },
  { "CORSOLA CURSOLA", add = "CURSE DESTINY_BOND", ours = "HYDRO_PUMP NIGHT_SHADE PERISH_SONG REVERSAL" },
  { "REMORAID OCTILLERY", ours = "POWER_WHIP" },
  { "DELIBIRD", add = "COUNTER ICE_SHARD", ours = "BELLY_DRUM HURRICANE SING" },
  { "SKARMORY", add = "CURSE NIGHT_SLASH ROOST", ours = "AIR_SLASH" },
  { "HOUNDOUR HOUNDOOM", add = "SUCKER_PUNCH", drop = "COUNTER PURSUIT RAGE REVERSAL" },
  { "PHANPY DONPHAN", add = "COUNTER", ours = "MAGNITUDE" },
  { "STANTLER WYRDEER", add = "MEGAHORN THRASH", ours = "HI_JUMP_KICK MUD_SLAP" },
  { "TYROGUE HITMONCHAN HITMONLEE HITMONTOP", add = "COUNTER VACUUM_WAVE" },
  { "SMOOCHUM JYNX", ours = "PERISH_SONG PETAL_DANCE" },
  { "ELEKID ELECTABUZZ ELECTIVIRE", add = "DYNAMICPUNCH", ours = "CLOSE_COMBAT" },
  { "MAGBY MAGMAR MAGMORTAR", ours = "HAZE",
    drop = "BELLY_DRUM CROSS_CHOP FOCUS_ENERGY KARATE_CHOP MACH_PUNCH" },
  { "MILTANK", add = "CURSE DOUBLE_EDGE" },
  { "RAIKOU", ours = "EXTREMESPEED" },
  { "ENTEI", ours = "EXTRASENSORY" },
  { "SUICUNE", ours = "AIR_SLASH EXTREMESPEED" },
  { "LARVITAR PUPITAR TYRANITAR", add = "CURSE", ours = "CLOSE_COMBAT LOW_KICK" },
  { "LUGIA", ours = "ANCIENTPOWER FUTURE_SIGHT HURRICANE" },
  { "HO_OH", ours = "DRAGONBREATH FUTURE_SIGHT" },
  { "CELEBI", ours = "AURA_SPHERE FUTURE_SIGHT PERISH_SONG" },
  { "AZURILL MARILL AZUMARILL", add = "AQUA_JET SING", ours = "CLOSE_COMBAT PLAY_ROUGH" },
  { "BONSLY SUDOWOODO", add = "CURSE HEADBUTT ROLLOUT", ours = "ANCIENTPOWER CLOSE_COMBAT REVERSAL SPIKES" },
  { "MIME_JR_ MR__MIME MR__RIME", ours = "SUCKER_PUNCH" },
  { "HAPPINY CHANSEY BLISSEY", add = "SEISMIC_TOSS" },
  { "MUNCHLAX SNORLAX", ours = "CLOSE_COMBAT OUTRAGE" },
  { "MANTYKE MANTINE", add = "CONFUSE_RAY", ours = "AQUA_JET" },
}

-- As Teachables reads it: EGG = { MOVE = { add = { species, ... }, ours = { ... }, drop = { ... } } }.
local EGG = {}
local function words(s)
  local out = {}
  for w in (s or ""):gmatch("%S+") do out[#out + 1] = w end
  return out
end
for _, row in ipairs(LINES) do
  local species = words(row[1])
  for _, field in ipairs({ "add", "ours", "drop" }) do
    for _, move in ipairs(words(row[field])) do
      local r = EGG[move] or { add = {}, ours = {}, drop = {} }
      EGG[move] = r
      for _, s in ipairs(species) do
        if field == "drop" then
          r.drop[#r.drop + 1] = s
        else
          r.add[#r.add + 1] = s
          if field == "ours" then r.ours[#r.ours + 1] = s end
        end
      end
    end
  end
end

return { EGG = EGG, LINES = LINES }
