-- PR 1's two pilots (docs/dev/tm-tutor-egg-plan.md): who learns TM76
-- Liquidation and the tutor's Signal Beam.  Drafted with
-- tools/teach_draft.lua from Pokemon Showdown's learnsets (2026-12-02):
-- Liquidation as the TM of the newest game each species is in (Scarlet and
-- Violet for most), Signal Beam as the tutor move of Ultra Sun and Ultra
-- Moon (the last games with it).  Nothing here is ours.
--
-- Tauros is in for its Paldean water form: a form reads its species' lists
-- in this game, so every Tauros learns it.
return {
  TM = {
    LIQUIDATION = { add = {
      "AZUMARILL", "BLASTOISE", "CHINCHOU", "CLODSIRE", "CLOYSTER", "CORSOLA",
      "CROCONAW", "CURSOLA", "DEWGONG", "FERALIGATR", "GOLDUCK", "HORSEA",
      "KABUTO", "KABUTOPS", "KINGDRA", "KINGLER", "KRABBY", "LANTURN", "LAPRAS",
      "LUGIA", "MANTINE", "MARILL", "MEW", "OCTILLERY", "OMASTAR", "OVERQWIL",
      "POLITOED", "POLIWAG", "POLIWHIRL", "POLIWRATH", "PSYDUCK", "QUAGSIRE",
      "QWILFISH", "SEADRA", "SHELLDER", "SLOWBRO", "SLOWKING", "SLOWPOKE",
      "SQUIRTLE", "SUICUNE", "TAUROS", "TENTACOOL", "TENTACRUEL", "TOTODILE",
      "VAPOREON", "WARTORTLE", "WOOPER",
    } },
  },
  TUTOR = {
    SIGNAL_BEAM = { add = {
      "ABRA", "ALAKAZAM", "AMPHAROS", "ARIADOS", "ARTICUNO", "BLASTOISE",
      "BUTTERFREE", "CELEBI", "CHINCHOU", "CLEFABLE", "CLEFAIRY", "CLEFFA",
      "CLOYSTER", "DELIBIRD", "DEWGONG", "DROWZEE", "ELECTABUZZ", "ELECTIVIRE",
      "ELECTRODE", "ELEKID", "ESPEON", "FLAAFFY", "FORRETRESS", "GIRAFARIG",
      "GLACEON", "GOLDEEN", "GOLDUCK", "HORSEA", "HO_OH", "HYPNO", "JOLTEON",
      "JYNX", "KADABRA", "KINGDRA", "LANTURN", "LAPRAS", "LUGIA", "MAGNEMITE",
      "MAGNETON", "MAGNEZONE", "MANTINE", "MANTYKE", "MAREEP", "MEW", "MEWTWO",
      "MIME_JR_", "MR__MIME", "NATU", "OCTILLERY", "PICHU", "PIKACHU", "PORYGON",
      "PORYGON2", "PORYGON_Z", "PSYDUCK", "QWILFISH", "RAICHU", "RAIKOU",
      "REMORAID", "SEADRA", "SEAKING", "SEEL", "SLOWBRO", "SLOWKING", "SLOWPOKE",
      "SMOOCHUM", "SPINARAK", "STANTLER", "STARMIE", "STARYU", "SUICUNE",
      "TOGEKISS", "TOGEPI", "TOGETIC", "VAPOREON", "VENOMOTH", "VENONAT",
      "VOLTORB", "XATU", "YANMA", "YANMEGA", "ZAPDOS",
    } },
  },
  EGG = {},
}
