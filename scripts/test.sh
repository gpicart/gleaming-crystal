#!/usr/bin/env bash
# Runs the Polished tests: the extractor, the cart's runtime and the ROM
# manifest tools.  They need no ROM (the import test skips itself without a
# cache), only gen1recomp's engine modules, which they take from the pinned,
# unmodified checkout in .upstream/ (tools/upstream.sh).  Nothing of the
# engine is in this repository.
#
#   scripts/test.sh             every suite
#   scripts/test.sh --list      the suites, without running them
#   scripts/test.sh --caches    every suite, against the caches a driver run
#                               left (the LOVE identity CART_IDENTITY, default
#                               pokeport-test-caches): sets the two variables
#                               below, so the suites that skip or stub
#                               without a cache run on the real data too,
#                               coverage against the ROM among them
#   scripts/test.sh --audits    --caches, then the 3D suspects and shapes:
#                               the voxelaudit driver over every map (LOVE,
#                               POLISHED_ROM and CRYSTAL_ROM, Gmarc's mod
#                               from tools/voxel_mod.sh; a few minutes),
#                               then tools/voxel_shapes.py on its grids.
#                               With the 3D off (docs/dev/voxel-off.md)
#                               these two only say so
#
# LUA overrides the interpreter (luajit by default).  ENGINE overrides the
# gen1recomp checkout (.upstream by default).  POKEPORT_POLISHED_CACHE points
# the import test and the songs' differential test at a Polished cache (the
# cart's mod_cache/gleaming_crystal/polished-v16).
#
# The cart's drivers need LOVE and both ROMs; they run with tools/cart_run.sh
# (see cart/README.md), not here.
set -uo pipefail
cd "$(dirname "$0")/.."

LUA=${LUA:-luajit}
ENGINE=${ENGINE:-.upstream}
LIST=0
AUDITS=0
case "${1:-}" in
  --list) LIST=1 ;;
  --caches|--audits)
    [ "$1" = --audits ] && AUDITS=1
    SAVES="${XDG_DATA_HOME:-$HOME/.local/share}/love/${CART_IDENTITY:-pokeport-test-caches}"
    VERSION=$(sed -n 's/^CacheFormat.VERSION = \([0-9]*\).*/\1/p' src/polished/CacheFormat.lua)
    export POKEPORT_CRYSTAL_CACHE="$SAVES/crystal"
    export POKEPORT_POLISHED_CACHE="$SAVES/mod_cache/gleaming_crystal/polished-v$VERSION"
    for d in "$POKEPORT_CRYSTAL_CACHE" "$POKEPORT_POLISHED_CACHE"; do
      [ -d "$d/data/generated" ] || { echo "no cache in $d: run a driver first (tools/cart_run.sh)" >&2; exit 2; }
    done
    echo "caches: $POKEPORT_CRYSTAL_CACHE, $POKEPORT_POLISHED_CACHE" ;;
  "") ;;
  *) echo "unknown option: $1" >&2; exit 2 ;;
esac

if [ "$LIST" = 0 ]; then
  command -v "$LUA" >/dev/null 2>&1 || { echo "no lua interpreter '$LUA' (set LUA=...)" >&2; exit 2; }
  [ -f "$ENGINE/src/link/Json.lua" ] \
    || { echo "no gen1recomp checkout in $ENGINE: run tools/upstream.sh first" >&2; exit 2; }
fi

# This repository first, then the engine: `src.polished.*`, `cart/` and
# `tests.polished_*` are ours; `src.import.*`, `src.link.*`, `tests.harness`
# and `tests.love_stub` are gen1recomp's.
export LUA_PATH="./?.lua;./?/init.lua;$ENGINE/?.lua;$ENGINE/?/init.lua;;"

FAILED=()
COUNT=0
run() {
  local label="$1"; shift
  COUNT=$((COUNT + 1))
  if [ "$LIST" = 1 ]; then printf '%s:' "$label"; printf ' %q' "$@"; printf '\n'; return 0; fi
  echo ""
  echo "== $label"
  if "$@"; then
    echo "-- $label: PASS"
  else
    echo "-- $label: FAIL"
    FAILED+=("$label")
  fi
}

run "RGBDS constants interpreter" python3 tests/polished_asm_test.py
run "3D shape audit: round drawings on cubes, floor drawn as walls (ROM-free)" python3 tests/polished_voxel_shapes_test.py
run "Public checks: the tree and the history (tools/public_check.sh, tools/identity_check.sh)" python3 tests/polished_public_checks_test.py
run "ROM manifest shape" "$LUA" tests/polished_manifest_test.lua
run "Text decoder and LZ" "$LUA" tests/polished_text_test.lua
run "Extractor plumbing" "$LUA" tests/polished_extractor_test.lua
run "World stages" "$LUA" tests/polished_world_test.lua
run "Script stages" "$LUA" tests/polished_scripts_test.lua
run "Data stages" "$LUA" tests/polished_data_test.lua
run "Table stages" "$LUA" tests/polished_tables_test.lua
run "Import (ROM cache, skips itself without one)" "$LUA" tests/polished_import_test.lua
run "Cart: tileset conversion and palettes" "$LUA" tests/polished_cart_tilesets_test.lua
run "Cart: Polished's tile animations (tile anims plan)" "$LUA" tests/polished_cart_tile_anims_test.lua
run "Cart: the engine patches go through Patch (phase 38)" "$LUA" tests/polished_cart_patch_test.lua
run "Cart: the engine the cart was written for (phase 38)" "$LUA" tests/polished_cart_engine_check_test.lua
run "Cart: the cartridge, sealed+ with one pin (full cart plan)" "$LUA" tests/polished_cart_g1rcart_test.lua
run "Cart: the save guard, plain Crystal's saves not converted (phase 38)" "$LUA" tests/polished_cart_save_guard_test.lua
run "Cart: older cache formats removed (phase 38)" "$LUA" tests/polished_cart_cache_test.lua
run "Cart: map events" "$LUA" tests/polished_cart_world_test.lua
run "Cart: phase 25, PR 1 (the decorations: Polished's whole table, Mom's lists, the bedroom's flags)" "$LUA" tests/polished_cart_decorations_test.lua
run "Cart: objects, script link, initial events and audio" "$LUA" tests/polished_cart_scripts_test.lua
run "Cart: objects that are not one 16x16 frame (Polished 3.3.0)" "$LUA" tests/polished_cart_facing_cells_test.lua
run "Cart: the map tiles over people, and the copied palettes" "$LUA" tests/polished_cart_bg_priority_test.lua
run "Cart: wild Pokemon and the physical/special split" "$LUA" tests/polished_cart_wild_test.lua
run "Cart: items, bag, marts and map items" "$LUA" tests/polished_cart_items_test.lua
run "Cart: Prof. Oak's Route 38 aide gives a Soothe Bell, no Linking Cord sold or won" "$LUA" tests/polished_cart_oaksaides_test.lua
run "Cart: the Radio Tower 3F woman no longer gives GBC Sounds" "$LUA" tests/polished_cart_removed_gifts_test.lua
run "Cart: the 3D suspects' filter and grouping (auto-audits PR 3)" "$LUA" tests/polished_cart_voxel_suspects_test.lua
run "Cart: trainers" "$LUA" tests/polished_cart_trainers_test.lua
run "Cart: song translator and audio wiring" "$LUA" tests/polished_cart_audio_test.lua
run "Cart: Cap's and Laser's own songs" "$LUA" tests/polished_cart_rivalsongs_test.lua
run "Cart: songs, effects and cries tables (Polished 3.3.0)" "$LUA" tests/polished_audio_tables_test.lua
run "Cart: Polished's stats, natures, EVs and personality" "$LUA" tests/polished_cart_stats_test.lua
run "Cart: a Transform survives the party menu and the summary in battle" "$LUA" tests/polished_cart_transform_refresh_test.lua
run "Cart: Polished's damage, criticals, accuracy and statuses" "$LUA" tests/polished_cart_rules_test.lua
run "Cart: the damage net, 30000 cases of the two formulas against their golden" "$LUA" tests/polished_cart_damage_net_test.lua
run "Cart: Polished's move effects" "$LUA" tests/polished_cart_moves_test.lua
run "Cart: Polished's abilities in battle, part 1" "$LUA" tests/polished_cart_abilities_test.lua
run "Cart: Polished's abilities in battle, part 2" "$LUA" tests/polished_cart_abilities2_test.lua
run "Cart: Polished's abilities out of battle" "$LUA" tests/polished_cart_field_abilities_test.lua
run "Cart: Polished's held items in battle" "$LUA" tests/polished_cart_held_items_test.lua
run "Cart: Polished's held items in battle, part 2" "$LUA" tests/polished_cart_held_items2_test.lua
run "Cart: Polished's berries in battle" "$LUA" tests/polished_cart_berries_test.lua
run "Cart: Polished's battle texts from the ROM" "$LUA" tests/polished_cart_battle_texts_test.lua
run "Cart: the text guard (strings ids, ROM text aliases)" "$LUA" tests/polished_cart_text_guard_test.lua
run "Cart: Crystal's engine flag names on Polished's table" "$LUA" tests/polished_cart_engine_flags_test.lua
run "Cart: Polished's battle HUD layouts" "$LUA" tests/polished_cart_hud_test.lua
run "Cart: the text box's % from Polished's font" "$LUA" tests/polished_cart_textglyphs_test.lua
run "Cart: the battle cards (battle HUD plan)" "$LUA" tests/polished_cart_battle_cards_test.lua
run "Cart: INFO on START in battle (docs/extras.md)" "$LUA" tests/polished_cart_infopanel_test.lua
run "Cart: the summary (three tabs)" "$LUA" tests/polished_cart_summary_test.lua
run "Cart: the information unlocks (info unlocks plan, PR 1)" "$LUA" tests/polished_cart_info_unlocks_test.lua
run "Cart: where each TM comes from (TM finder plan, PR 1)" "$LUA" tests/polished_cart_tmsources_test.lua
run "Cart: the TM Radar's missing list (TM finder plan, PR 2)" "$LUA" tests/polished_cart_tmradar_test.lua
run "Cart: the new TMs' places in the world (tutor sprite and places plan, PR 2)" "$LUA" tests/polished_cart_tmplaces_test.lua
run "Cart: the party menu (list and card)" "$LUA" tests/polished_cart_party_test.lua
run "Cart: Polished's bag effects and fishing" "$LUA" tests/polished_cart_item_use_test.lua
run "Cart: Polished's evolutions" "$LUA" tests/polished_cart_evolution_test.lua
run "Cart: the stretch's specials, the whiteout and Lyra's lesson" "$LUA" tests/polished_cart_specials_test.lua
run "Cart: phase 13, PR 3 (Polished's variable sprites)" "$LUA" tests/polished_cart_saffron_test.lua
run "Cart: phase 13, PR 5b (Celadon's specials)" "$LUA" tests/polished_cart_celadon_test.lua
run "Cart: phase 13, PR 5c (Psychic Inver)" "$LUA" tests/polished_cart_inver_test.lua
run "Cart: phase 13, PR 6 (Fuchsia and the south)" "$LUA" tests/polished_cart_fuchsia_test.lua
run "Cart: phase 13, PR 8 (Pallet, Viridian, Pewter and Mt. Moon)" "$LUA" tests/polished_cart_pallet_test.lua
run "Cart: phase 14, PR 1 (the debts: the spin slide, the clerks' marts)" "$LUA" tests/polished_cart_debts14_test.lua
run "Cart: phase 14, PR 2 (the Seagallop and Shamouti: the regions, the trendy phrase)" "$LUA" tests/polished_cart_shamouti_test.lua
run "Cart: phase 14, PR 4 (Navel Rock: Polished's daily reset, Leaf's credits home)" "$LUA" tests/polished_cart_navel_test.lua
run "Cart: phase 14, PR 5 (the Battle Point marts, the challenge state, the points and streaks)" "$LUA" tests/polished_cart_bpmart_test.lua
run "Cart: phase 14, PR 6 and 7 (the Battle Tower and Factory: the rules, the tiers, the opponents, the rentals, the result)" "$LUA" tests/polished_cart_tower_test.lua
run "Cart: the Apricorn Box, fruit trees and Kurt's menu" "$LUA" tests/polished_cart_apricorn_test.lua
run "Cart: the overcast maps and their rain" "$LUA" tests/polished_cart_overcast_test.lua
run "Cart: Polished's Day Care eggs" "$LUA" tests/polished_cart_breeding_test.lua
run "Cart: Polished's capture and the crit count" "$LUA" tests/polished_cart_balls_test.lua
run "Cart: Polished's battle animations (the ROM reader, the commands, the runner rules, the ported functions, Play)" "$LUA" tests/polished_cart_anims_test.lua
run "Cart: phase 24, PR 1 (CATCH RATE: the chance against the roll)" "$LUA" tests/polished_cart_catchrate_test.lua
run "Cart: the item's icon in the text box" "$LUA" tests/polished_cart_itemicon_test.lua
run "Cart: the hidden grottoes" "$LUA" tests/polished_cart_grottoes_test.lua
run "Cart: the colours varied by the DVs" "$LUA" tests/polished_cart_vary_test.lua
run "Cart: the map signs by Polished's rules" "$LUA" tests/polished_cart_mapsign_test.lua
run "Cart: Polished's happiness, Rei's blessing and the move tutor" "$LUA" tests/polished_cart_happiness_test.lua
run "Cart: gpicart's extra rivals (Cap)" "$LUA" tests/polished_cart_rivals_test.lua
run "Cart: events started by the player's steps" "$LUA" tests/polished_cart_stepevents_test.lua
run "Cart: Cap and Laser in the phone (the rows, the number, what waits)" "$LUA" tests/polished_cart_rivalphone_test.lua
run "Cart: Orange gyms (extra)" "$LUA" tests/polished_cart_orangegyms_test.lua
run "Cart: Orange islanders, the card's page and the rematches (extra)" "$LUA" tests/polished_cart_islanders_test.lua
run "Cart: Trial Isle (extra)" "$LUA" tests/polished_cart_rogue_test.lua
run "Cart: Trial Isle's annex (extra)" "$LUA" tests/polished_cart_annex_test.lua
run "Cart: the Battle Hall (extra)" "$LUA" tests/polished_cart_hall_test.lua
run "Cart: Argenta, the Hall Matron (extra)" "$LUA" tests/polished_cart_hall2_test.lua
run "Cart: the Battle Arcade's effects (extra)" "$LUA" tests/polished_cart_arcade_test.lua
run "Cart: the Battle Arcade's roulette and Dahlia (extra)" "$LUA" tests/polished_cart_arcade2_test.lua
run "Cart: the Squirtbottle's slice of Polished's weird tree script" "$LUA" tests/polished_cart_squirtbottle_test.lua
run "Cart: Polished's roaming beasts and the legendary checks" "$LUA" tests/polished_cart_beasts_test.lua
run "Cart: Polished's pack screen art" "$LUA" tests/polished_cart_pack_test.lua
run "Cart: the mart drawn in the bag's look (mart-plan.md, PR 1)" "$LUA" tests/polished_cart_martview_test.lua
run "Cart: the service screens (services-plan.md)" "$LUA" tests/polished_cart_services_test.lua
run "Cart: the Type Chart look-up (last-screens-plan.md, PR 1)" "$LUA" tests/polished_cart_typechart_test.lua
run "Cart: the retry card and the item PC's cards (last-screens-plan.md, PR 2)" "$LUA" tests/polished_cart_retrycard_test.lua
run "Cart: the clock card, the licences, the stage (last-screens-plan.md, PR 3)" "$LUA" tests/polished_cart_clockcard_test.lua
run "Cart: the game's own clock (game-clock-plan.md, PR 1)" "$LUA" tests/polished_cart_gameclock_test.lua
run "Cart: the slow change of colours between periods (game-clock-plan.md, PR 3)" "$LUA" tests/polished_cart_dusk_test.lua
run "Cart: beside Gmarc's Gen 2 Voxel Mod (phase 23)" "$LUA" tests/polished_cart_voxel_test.lua
run "Cart: Shamouti's Alolan Exeggutor, 16x24 in two palettes (playtest)" "$LUA" tests/polished_cart_alolan_exeggutor_test.lua
run "Cart: the fruit on fruit trees in 3D (playtest)" "$LUA" tests/polished_cart_voxel_fruit_test.lua
run "Cart: stairs at floor level in 3D (playtest)" "$LUA" tests/polished_cart_voxel_stairs_test.lua
run "Cart: Ice Path and cave ladders in 3D (playtest)" "$LUA" tests/polished_cart_voxel_ice_ladders_test.lua
run "Cart: Victory Road's bridge over rocks in 3D (playtest)" "$LUA" tests/polished_cart_voxel_levels_rockbridge_test.lua
run "Cart: Silver Cave's faces from the map's top edge in 3D (playtest)" "$LUA" tests/polished_cart_voxel_levels_edge_test.lua
run "Cart: doors in a wall at floor level in 3D (playtest)" "$LUA" tests/polished_cart_voxel_doors_test.lua
run "Cart: battle pictures' white pockets in 3D (playtest)" "$LUA" tests/polished_cart_voxel_cutout_test.lua
run "Cart: Papermon's battle scenes (docs/dev/papermon.md)" "$LUA" tests/polished_cart_papermon_test.lua
run "Cart: Papermon's map in 3D (docs/dev/papermon.md)" "$LUA" tests/polished_cart_papermonmaps_test.lua
run "Cart: people sitting on seats in 3D (playtest)" "$LUA" tests/polished_cart_voxel_seats_test.lua
run "Cart: wall decorations on the front only in 3D (playtest)" "$LUA" tests/polished_cart_voxel_walltops_test.lua
run "Cart: snow and ice edges, Snowtop snow and lava flat in 3D (3D suspects review)" "$LUA" tests/polished_cart_voxel_edges_test.lua
run "Cart: the 3D atlas with the tiles' flips (playtest)" "$LUA" tests/polished_cart_voxel_atlas_test.lua
run "Cart: Snowtop's view of Olivine, its sea as water in 3D" "$LUA" tests/polished_cart_voxel_vista_test.lua
run "Cart: move effects in front of the Pokemon in 3D (playtest)" "$LUA" tests/polished_cart_voxel_fx_test.lua
run "Cart: full-screen move effects on the 3D picture" "$LUA" tests/polished_cart_voxel_screen_fx_test.lua
run "Cart: gym battles on a battlefield in 3D (gym-battlefield-plan.md, PR 1)" "$LUA" tests/polished_cart_gym_field_test.lua
run "Cart: the trainers on the gym battlefield in 3D (gym-battlefield-v2-plan.md, PR 1)" "$LUA" tests/polished_cart_gym_field_people_test.lua
run "Cart: wide scenes (playtest: actors the ROM hides off the Game Boy's screen)" "$LUA" tests/polished_cart_widescenes_test.lua
run "Cart: object cells (playtest: the current map's people keep their cells in the save)" "$LUA" tests/polished_cart_objectcells_test.lua
run "Cart: Polished's Wing Case" "$LUA" tests/polished_cart_wingcase_test.lua
run "Cart: Polished's Pokegear" "$LUA" tests/polished_cart_pokegear_test.lua
run "Cart: Fly, visited flypoints only and the flight in 3D (playtest)" "$LUA" tests/polished_cart_fly_test.lua
run "Cart: the Pokegear map card's bar (pokegear-map-radio-plan.md, PR 1)" "$LUA" tests/polished_cart_mapbar_test.lua
run "Cart: the Pokegear radio card's dial (pokegear-map-radio-plan.md, PR 2)" "$LUA" tests/polished_cart_radiodial_test.lua
run "Cart: Cut's split tree (CutTreeAnim.lua, playtest 2026-11-17)" "$LUA" tests/polished_cart_cuttree_test.lua
run "Cart: the Pokegear's phone list (the book, the marks, the small font, the rows)" "$LUA" tests/polished_cart_phonebook_test.lua
run "Cart: the random phone calls at half the ROM's wait" "$LUA" tests/polished_cart_phone_calls_test.lua
run "Cart: the Pokegear clock card as the home (pokegear-clock-plan.md)" "$LUA" tests/polished_cart_gearhome_test.lua
run "Cart: the Pokegear as an app, its buttons and title bar (pokegear-app-plan.md)" "$LUA" tests/polished_cart_gearapps_test.lua
run "Cart: the text box as a card (text-box-plan.md, PR 1)" "$LUA" tests/polished_cart_boxcard_test.lua
run "Cart: the speaker's name tab (text-box-plan.md, PR 2)" "$LUA" tests/polished_cart_speakertab_test.lua
run "Cart: the hints in Polished's own lines" "$LUA" tests/polished_cart_npc_hints_test.lua
run "Cart: the ROM's texts, scripts and flags by label (tools/rom_places.lua)" "$LUA" tests/polished_cart_rom_places_test.lua
run "Cart: the story's people on the name tab (text-box-plan.md, Story speakers)" "$LUA" tests/polished_cart_speakers_test.lua
run "Cart: TEXT SPEED's Instant (text-box-plan.md, PR 3)" "$LUA" tests/polished_cart_textspeed_test.lua
run "Cart: a level reads Lv in the text boxes" "$LUA" tests/polished_cart_leveltext_test.lua
run "Cart: Polished's Wonder Trade" "$LUA" tests/polished_cart_wondertrade_test.lua
run "Cart: Polished's in-game trades" "$LUA" tests/polished_cart_npctrades_test.lua
run "Cart: Polished 3.3.0's new script commands, routines and specials" "$LUA" tests/polished_cart_newcommands_test.lua
run "Cart: half steps and the follow in step (Azalea's Spinarak carts)" "$LUA" tests/polished_cart_halfsteps_test.lua
run "Cart: Polished's Bug-Catching Contest" "$LUA" tests/polished_cart_contest_test.lua
run "Cart: the texts that read two string buffers" "$LUA" tests/polished_cart_textbuffers_test.lua
run "Cart: Polished's trainer AI" "$LUA" tests/polished_cart_ai_test.lua
run "Cart: phase 18, PR 1 (DIFFICULTY's sharper AI)" "$LUA" tests/polished_cart_aisharp_test.lua
run "Cart: a knock-out before a potion or a switch in the trainer AI (finish first)" "$LUA" tests/polished_cart_aifinishfirst_test.lua
run "Cart: Toxic, Poison and Leech Seed in the trainer AI (residual)" "$LUA" tests/polished_cart_airesidual_test.lua
run "Cart: Explosion, Destiny Bond, evasion and boosted switches in the trainer AI (sacrifice)" "$LUA" tests/polished_cart_aisacrifice_test.lua
run "Cart: the sleep clause and failing status moves in the trainer AI (clause)" "$LUA" tests/polished_cart_aiclause_test.lua
run "Cart: hand edits to boss rows (Koga's Forretress, Lance's Hyper Beams)" "$LUA" tests/polished_cart_bossedits_test.lua
run "Cart: the replacement after a faint (ai-wild PR 1)" "$LUA" tests/polished_cart_ai_replacement_test.lua
run "Cart: alphas and legendaries with an AI (ai-wild PR 3)" "$LUA" tests/polished_cart_wild_ai_test.lua
run "Cart: the order of the hook links (phase 34, PR 1)" "$LUA" tests/polished_cart_hookorder_test.lua
run "Cart: the double faint (phase 34, PR 2)" "$LUA" tests/polished_cart_doublefaint_test.lua
run "Cart: a third Pokemon for short teams on Hard (ai-wild PR 5)" "$LUA" tests/polished_cart_challenge_company_test.lua
run "Cart: phase 18, PR 3 (DIFFICULTY's items for every Pokemon)" "$LUA" tests/polished_cart_challenge_items_test.lua
run "Cart: phase 18, PR 4 (DIFFICULTY's movesets and spreads)" "$LUA" tests/polished_cart_challenge_sets_test.lua
run "Cart: physical-special plan, PR 3 (Polished's off-side rows on Hard)" "$LUA" tests/polished_cart_challenge_siderows_test.lua
run "Cart: trainer sets, PR 3 (class themes and the team tactic)" "$LUA" tests/polished_cart_challenge_themes_test.lua
run "Cart: phase 18, PRs 5-6 (DIFFICULTY's boss tables)" "$LUA" tests/polished_cart_challenge_bosses_test.lua
run "Cart: some trainers carry a shiny Pokemon" "$LUA" tests/polished_cart_shinies_test.lua
run "Cart: Team Rocket's teams, rewritten (rocket teams plan, PR 1)" "$LUA" tests/polished_cart_rocketteams_test.lua
run "Cart: a trainer's items follow the team's level" "$LUA" tests/polished_cart_trainerbag_test.lua
run "Cart: every trainer's items fit its Pokemon" "$LUA" tests/polished_cart_trainer_items_fit_test.lua
run "Cart: phase 18, PR 7 (DIFFICULTY's shops)" "$LUA" tests/polished_cart_challenge_marts_test.lua
run "Cart: phase 7's debts (the map sign's banner, TM descriptions, the Park Ball icon, Cancel)" "$LUA" tests/polished_cart_debts8_test.lua
run "Cart: PIC LOOP, the classic front pics animate for the whole battle" "$LUA" tests/polished_cart_picloop_test.lua
run "Cart: the classic pics' animations reach the engine, forms with their own frames" "$LUA" tests/polished_cart_picanim_test.lua
run "Cart: phase 9's debts (forms on the mons, Polished's battle types, the ball at a hidden foe and from the bag)" "$LUA" tests/polished_cart_debts9_test.lua
run "Cart: phase 9, PR 2 (Polished's Magikarp lengths, the Hidden Power guru, FindThatSpecies)" "$LUA" tests/polished_cart_mahogany_test.lua
run "Cart: phase 9, PR 3 (the badge in the text box: its line, jingle and icon)" "$LUA" tests/polished_cart_hideout_test.lua
run "Cart: phase 10, PR 1 (Polished's Whirlpool, the 5F twin's daily Berry)" "$LUA" tests/polished_cart_debts10_test.lua
run "Cart: phase 9, PR 4 (the daily Lucky Number: the draw, the digits, the walk)" "$LUA" tests/polished_cart_radiotower_test.lua
run "Cart: phase 9, PR 4b (the Candy Jar: the jar, CalcCandies, the use, the shop)" "$LUA" tests/polished_cart_candyjar_test.lua
run "Cart: phase 10, PR 2 (the Ice Path's stone tables, TM/HM balls, the Move Deleter)" "$LUA" tests/polished_cart_icepath_test.lua
run "Cart: phase 10, PR 3 (the gym's stone table, givepoke's special move)" "$LUA" tests/polished_cart_blackthorn_test.lua
run "Cart: phase 10, PR 5 (the credits roll's Gleaming Crystal act)" "$LUA" tests/polished_cart_league_test.lua
run "Cart: phase 11, PR 1 (the visual leftovers: the mart's buy screen, the Hall of Fame's forms)" "$LUA" tests/polished_cart_debts11_test.lua
run "Cart: phase 11, PR 2 (Polished's boot: the copyright card, no skip to the main menu)" "$LUA" tests/polished_cart_title_test.lua
run "Cart: phase 11, PR 3 (Polished's new game: Elm's speech, the three photos, the default names)" "$LUA" tests/polished_cart_newgame_test.lua
run "Cart: phase 11, PR 3b (Polished's naming screen: the boards, the colours, the case, glyph lengths)" "$LUA" tests/polished_cart_naming_test.lua
run "Cart: phase 12, PR 1 (the options: defaults, rows, SHINY ODDS, the stat settings, the play style screen)" "$LUA" tests/polished_cart_options_test.lua
run "Cart: phase 12, PR 1 (Polished's experience: the formula, the Exp. Share split, New, Gen 6)" "$LUA" tests/polished_cart_exp_test.lua
run "Cart: phase 12, PR 2 (difficulty, level and wild scaling, scale from)" "$LUA" tests/polished_cart_scaling_test.lua
run "Cart: phase 12, PR 3 (the chevrons: marks, Ground on Flying, Foresight, fixed damage)" "$LUA" tests/polished_cart_chevrons_test.lua
run "Cart: RELEARN, the Move Maniac, HM moves forgettable (phase 12)" "$LUA" tests/polished_cart_relearn_test.lua
run "Cart: MOVESETS GLEAMING, the early rule (weak attacks that arrive early)" "$LUA" tests/polished_cart_earlymoves_test.lua
run "Cart: MOVESETS GLEAMING, the line's moves (evolved Pokemon learn their pre-evolutions' moves)" "$LUA" tests/polished_cart_inheritedmoves_test.lua
run "Cart: MOVESETS GLEAMING, the starter lines' own lists (moves that fit their stats, none after 60)" "$LUA" tests/polished_cart_startermoves_test.lua
run "Cart: the learnset audit's foundation (one table of written lists, Wave Crash, checks, batches, roles)" "$LUA" tests/polished_cart_learnsets_test.lua
run "Cart: the ROM's lines for the cart's own scenes (RomLines; phase 16, PR 1b)" "$LUA" tests/polished_cart_romlines_test.lua
run "Cart: Goldenrod's new people (the tea, the stones, Hyper Training, the EV editor; phase 12)" "$LUA" tests/polished_cart_goldenrod12_test.lua
run "Cart: the tables where the Judge Machine stood (pokecom-tables plan)" "$LUA" tests/polished_cart_pokecom_tables_test.lua
run "Cart: the Centers' second floor closed" "$LUA" tests/polished_cart_no_cable_club_test.lua
run "Cart: the DexNav, the evening's grass and the surf's levels (phase 12)" "$LUA" tests/polished_cart_dexnav_test.lua
run "Cart: Polished's box (20 boxes, the grid, the storage rules, the cursor, the screen; phase 12)" "$LUA" tests/polished_cart_box_test.lua
run "Cart: Bill's PC drawn in pixels (pc-boxes-plan.md, PR 1)" "$LUA" tests/polished_cart_boxview_test.lua
run "Cart: phase 8 field moves (CheckPartyMove with an HM in the bag, menu rows, steps, lines)" "$LUA" tests/polished_cart_fieldmoves_test.lua
run "Cart: phase 8 radio programs in Polished's words" "$LUA" tests/polished_cart_radio_test.lua
run "Cart: Polished's Pokemon on the map (SPRITE_MON_ICON)" "$LUA" tests/polished_cart_monicons_test.lua
run "Cart: the cable car" "$LUA" tests/polished_cart_cablecar_test.lua
run "Cart: what the players wear and hold" "$LUA" tests/polished_cart_playersheets_test.lua
run "Cart: colours by place on the map" "$LUA" tests/polished_cart_paletteswaps_test.lua
run "Cart: phase 8 Cianwood and the Yellow Forest (the bridges)" "$LUA" tests/polished_cart_cianwood_test.lua
run "Cart: phase 19, PR 1 (cursors with memory, the Dex's level-up moves, the stat tags)" "$LUA" tests/polished_cart_qol_test.lua
run "Cart: phase 19, PR 2 (the autosave apart from the save, the boss retry)" "$LUA" tests/polished_cart_autosave_test.lua
run "Cart: phase 19, PR 3 (the level cap)" "$LUA" tests/polished_cart_levelcap_test.lua
run "Cart: phase 19, PR 4 (the leaders' gym rematches, the egg-move tutor)" "$LUA" tests/polished_cart_rematches_test.lua
run "Cart: REMATCH (the option, the ordinary trainers, the leaders)" "$LUA" tests/polished_cart_rematch_test.lua
run "Cart: phase 19, PR 5 (the Nuzlocke)" "$LUA" tests/polished_cart_nuzlocke_test.lua
run "Cart: phase 19, PR 6 (the randomizer)" "$LUA" tests/polished_cart_randomizer_test.lua
run "Cart: phase 19, PR 7 (the RECORDS page)" "$LUA" tests/polished_cart_records_test.lua
run "Cart: phase 20, PR 1 (the Dex's evolution page, the encounter counter)" "$LUA" tests/polished_cart_qol20_test.lua
run "Cart: phase 20, PR 2 (the DexNav chain)" "$LUA" tests/polished_cart_chain_test.lua
run "Cart: phase 20, PR 3 (QUICK HEAL, sorting a pocket)" "$LUA" tests/polished_cart_quickheal_test.lua
run "Cart: phase 20, PR 4 (RECORDS 2: the counters, the new achievements)" "$LUA" tests/polished_cart_records2_test.lua
run "Cart: playtest, battle animations for Polished's new moves" "$LUA" tests/polished_cart_moveanims_test.lua
run "Cart: playtest, the Premier Ball for ten Balls bought" "$LUA" tests/polished_cart_premier_test.lua
run "Cart: playtest, the catch's EXP before the Pokedex" "$LUA" tests/polished_cart_catchexp_test.lua
run "Cart: playtest, every species' battle colours from Polished" "$LUA" tests/polished_cart_species_palettes_test.lua
run "Cart: playtest, the low-HP alarm stops after three seconds" "$LUA" tests/polished_cart_alarm_test.lua
run "Cart: phase 20, PR 5 (the daily outbreaks)" "$LUA" tests/polished_cart_outbreaks_test.lua
run "Cart: phase 20, PR 6 (the AGENDA card)" "$LUA" tests/polished_cart_agenda_test.lua
run "Cart: phase 20, PR 7 (the challenges)" "$LUA" tests/polished_cart_challenge_test.lua
run "Cart: phase 20, PR 8 (the leaders' bigger teams)" "$LUA" tests/polished_cart_bigteams_test.lua
run "Cart: phase 21, PR 1 (the radio stations)" "$LUA" tests/polished_cart_stations_test.lua
run "Cart: phase 21, PR 2 (the song banner, the sign's second line)" "$LUA" tests/polished_cart_songbanner_test.lua
run "Cart: phase 21, PR 3 (the daily missions)" "$LUA" tests/polished_cart_missions_test.lua
run "Cart: phase 21, PR 4 (the daily weather and the map's icons)" "$LUA" tests/polished_cart_dailyweather_test.lua
run "Cart: phase 21, PR 5 (the market, the Mystery Gift, the bed)" "$LUA" tests/polished_cart_market_test.lua
run "Cart: phase 21, PR 6 (INVERSE, Celebi and the GS Ball)" "$LUA" tests/polished_cart_celebi_test.lua
run "Cart: the League opens the Unown door (Steven and Cynthia)" "$LUA" tests/polished_cart_unowndoor_test.lua
run "Cart: phase 21, PR 7 (SELECT's item, AUTORUN, the can-evolve mark)" "$LUA" tests/polished_cart_qol21_test.lua
run "Cart: phase 22, PR 1 (RIDE MUSIC, the visited maps)" "$LUA" tests/polished_cart_qol22_test.lua
run "Cart: phase 22, PR 2 (the fishing chain)" "$LUA" tests/polished_cart_fishchain_test.lua
run "Cart: phase 22, PR 3 (ANY STARTER)" "$LUA" tests/polished_cart_starter_test.lua
run "Cart: phase 22, PR 4 (the alpha, the wanderer, the tile rule, the teams)" "$LUA" tests/polished_cart_alpha22_test.lua
run "Cart: phase 24, PR 2 (the Rocket heist: the period, the place, the squad, the prize)" "$LUA" tests/polished_cart_heist_test.lua
run "Cart: phase 24, PR 3 (the house: the agent, the purchase, the maps)" "$LUA" tests/polished_cart_house_test.lua
run "Cart: phase 25, PR 3 (the house's decorations: model and painter)" "$LUA" tests/polished_cart_housedecor_test.lua
run "Cart: phase 25, PR 4 (the decorating mode: the cursor, the lists, move, put away)" "$LUA" tests/polished_cart_housedecor_mode_test.lua
run "Cart: phase 26, PR 2 (the house's services: the upgrades, the catalogue, the trainer)" "$LUA" tests/polished_cart_houseservices_test.lua
run "Cart: phase 26, PR 3 (the house's visitors: the pool, the draw, the scaling, the gifts)" "$LUA" tests/polished_cart_housevisitors_test.lua
run "Cart: phase 24, PR 4 (the garden: the plots, the yield, the watering, a full bag)" "$LUA" tests/polished_cart_garden_test.lua
run "Cart: phase 27, PR 1 (the house's lot: the day's four, the talk, the find, the town's walk)" "$LUA" tests/polished_cart_houselot_test.lua
run "Cart: phase 27, PR 2 (the practice dummy: the targets, the save put back, the battle's wraps)" "$LUA" tests/polished_cart_housedummy_test.lua
run "Cart: phase 27, PR 3 (the honey tree, the twelve plots)" "$LUA" tests/polished_cart_honeytree_test.lua
run "Cart: another Repel when one wears off" "$LUA" tests/polished_cart_repel_again_test.lua
run "Cart: the garden pen (garden pen plan)" "$LUA" tests/polished_cart_gardenpen_test.lua
run "Cart: phase 27, PR 4 (the GUIDE)" "$LUA" tests/polished_cart_guide_test.lua
run "Cart: phase 27, PR 5 (the GLEAMING options in pages)" "$LUA" tests/polished_cart_optionpages_test.lua
run "Cart: the OPTIONS screens redrawn (options plan, PR 1)" "$LUA" tests/polished_cart_optionsview_test.lua
run "Cart: phase 27, PR 6 (the text audit: every line of the cart's fits its box)" "$LUA" tests/polished_cart_text_audit_test.lua
run "Tools: coverage against the ROM, its sections on a fixture (auto audits, PR 1)" "$LUA" tests/polished_cart_coverage_test.lua
run "Cart: phase 22, PR 5 (the Champion's challenger)" "$LUA" tests/polished_cart_challenger22_test.lua
run "Cart: phase 22, PR 6 (the news station, the map's marks)" "$LUA" tests/polished_cart_news22_test.lua
run "Cart: phase 28, PR 5 (the trainer card's COMPLETION page)" "$LUA" tests/polished_cart_completion_test.lua
run "Cart: the trainer card (licence, Badges, Records, Stats)" "$LUA" tests/polished_cart_trainer_card_test.lua
run "Cart: phase 28, PR 3 (Cap and Laser's finale)" "$LUA" tests/polished_cart_finale_test.lua
run "Cart: phase 28, PR 4 (the weekly cup)" "$LUA" tests/polished_cart_cup_test.lua
run "Cart: phase 29, PR 4 (COMPLETION's prizes)" "$LUA" tests/polished_cart_prizes_test.lua
run "Cart: the counters' achievements" "$LUA" tests/polished_cart_achievements_test.lua
run "Cart: phase 29, PR 5 (the house's Day Care)" "$LUA" tests/polished_cart_housedaycare_test.lua
run "Cart: gifts to the PC with a full party" "$LUA" tests/polished_cart_giftbox_test.lua
run "Cart: phase 29, PR 6 (the economy's table)" "$LUA" tests/polished_cart_economy_test.lua
run "Cart: phase 30, PR 1 (the Gold Bottle Cap, CASUAL's trainers)" "$LUA" tests/polished_cart_goldcap_test.lua
run "Cart: the move tutors teach for free (no Silver or Gold Leaf)" "$LUA" tests/polished_cart_free_tutors_test.lua
run "Cart: the Tutor Master (tutor moves by badge, Egg moves, free)" "$LUA" tests/polished_cart_tutormaster_test.lua
run "Cart: who learns what by TM, tutor and egg (Teachables, TM76, Signal Beam)" "$LUA" tests/polished_cart_teachables_test.lua
run "Cart: the move tutors' own sprite, in purple" "$LUA" tests/polished_cart_tutorsprite_test.lua
run "Cart: the five new move tutors (Azalea, Cianwood, Blackthorn, Cinnabar)" "$LUA" tests/polished_cart_newtutors_test.lua
run "Cart: the house's music (record player plan, PR 1)" "$LUA" tests/polished_cart_housemusic_test.lua
run "Cart: the record player (record player plan, PR 2)" "$LUA" tests/polished_cart_recordplayer_test.lua
run "Cart: the house's furniture (furniture plan, PR 1)" "$LUA" tests/polished_cart_furniture_test.lua
run "Cart: phase 30, PR 2 (CASUAL's prices and pay)" "$LUA" tests/polished_cart_casual_test.lua
run "Cart: phase 30, PR 3 (Elm's calls, the house as an event)" "$LUA" tests/polished_cart_announce_test.lua
run "Cart: Polished's Pokedex, PRs 1-5 (the list, the VWF, the forms record, Info, Bio, Stats, the cart's pages, Area, Mode, Search, the Unown Dex)" "$LUA" tests/polished_cart_pokedex_test.lua
run "Cart: the Pokedex restyled, PR 1 (the list: bar, grid, card)" "$LUA" tests/polished_cart_pokedex_list_test.lua
run "Cart: the minis cut out by their masks (white inside kept)" "$LUA" tests/polished_cart_minikey_test.lua
run "Cart: the moment screens, PR 1 (the file card, the bar's tiles)" "$LUA" tests/polished_cart_filecard_test.lua
run "Cart: the moment screens, PR 1 (the save screen: one question, two buttons)" "$LUA" tests/polished_cart_saveview_test.lua
run "Cart: the moment screens, PR 1 (the main menu: the card, one press to continue)" "$LUA" tests/polished_cart_titleview_test.lua
run "Cart: the moment screens, PR 2 (the evolution's stage and card, the newborn's card)" "$LUA" tests/polished_cart_evolutionview_test.lua
run "Cart: the moment screens, PR 3 (the Hall of Fame's cards, the team's photo, the viewer)" "$LUA" tests/polished_cart_hallview_test.lua
run "Cart: the moment screens, PR 4 (the trade's bar, panels and closing card)" "$LUA" tests/polished_cart_tradeview_test.lua
run "Cart: the Pokedex restyled, PR 2 (the entry: five tabs, the evolution line)" "$LUA" tests/polished_cart_pokedex_entry_test.lua
run "Cart: the Pokedex restyled, PR 3 (Area's frame, the search, the Unown Dex)" "$LUA" tests/polished_cart_pokedex_views_test.lua
run "Drivers: phase 31, PR 1 (the free checks and chain mode's assertions)" "$LUA" tests/polished_driver_checks_test.lua
run "Old saves: phase 32, PR 4 (six earlier versions load)" "$LUA" tests/polished_old_saves_test.lua
run "A 1.0 save brought into 1.2 (old saves plan, PR 1)" "$LUA" tests/polished_cart_save_upgrade_test.lua
run "Cart: a 1.0 save brought from the main menu (old saves plan, PR 2)" "$LUA" tests/polished_cart_old_saves_test.lua
run "Cart: songs, effects and cries, differential against Polished (needs a cache, skips without one)" \
  "$LUA" tests/polished_cart_audio_diff_test.lua

# The audits (docs/dev/auto-audits-plan.md, PR 5): a finding or a 3D
# suspect that is not on its allow list fails, so a PR cannot add one
# unnoticed.  Coverage needs only the Polished cache (--caches), and skips
# without one; the suspects need the game (--audits).
coverage_rom() {
  local cache="${POKEPORT_POLISHED_CACHE:-}"
  if [ -z "$cache" ] || [ ! -d "$cache/data/generated" ]; then
    echo "coverage: skipped (no Polished cache: scripts/test.sh --caches)"
    return 0
  fi
  local out="${TMPDIR:-/tmp}/coverage.md"
  if [ -n "${POKEPORT_CRYSTAL_CACHE:-}" ]; then
    CRYSTAL_CACHE="$POKEPORT_CRYSTAL_CACHE" "$LUA" tools/coverage.lua "$cache" --out "$out"
  else
    "$LUA" tools/coverage.lua "$cache" --out "$out"
  fi
}
run "Audits: coverage against the ROM (auto-audits PR 5; needs a cache, skips without one)" coverage_rom

# Whether the cart plays beside the voxel mod (docs/dev/voxel-off.md).
voxel_on() { grep -q '^Voxel.ENABLED = true' cart/runtime/compat/Voxel.lua; }
voxel_suspects() {
  voxel_on || { echo "3D suspects: skipped (the 3D is off: docs/dev/voxel-off.md)"; return 0; }
  [ -n "${POLISHED_ROM:-}" ] && [ -n "${CRYSTAL_ROM:-}" ] \
    || { echo "the suspects need POLISHED_ROM and CRYSTAL_ROM" >&2; return 1; }
  [ -d "$ENGINE/mods/gmarcs_gen2_voxel_mod" ] \
    || { echo "no voxel mod in $ENGINE/mods: run tools/voxel_mod.sh first" >&2; return 1; }
  rm -f "$AUDIT_DIR"/voxel-grid-*.txt
  SHOT_DIR="$AUDIT_DIR" VOXEL_AUDIT_GRIDS=all \
    tools/cart_run.sh cart/tests/drivers/voxelaudit.lua
}
# The 3D shape audit (docs/dev/voxel-shape-audit-plan.md, PR 3), on the grids
# the suspects' run wrote: a round drawing or a floor drawn as a wall that is
# on neither tools/voxel_shapes_allow.txt nor tools/voxel_shapes_baseline.txt
# fails.
voxel_shapes() {
  voxel_on || { echo "3D shapes: skipped (the 3D is off: docs/dev/voxel-off.md)"; return 0; }
  ls "$AUDIT_DIR"/voxel-grid-*.txt >/dev/null 2>&1 \
    || { echo "no grids in $AUDIT_DIR: the suspects' run did not finish" >&2; return 1; }
  python3 tools/voxel_shapes.py "$AUDIT_DIR" "$POKEPORT_POLISHED_CACHE" \
    --out "$AUDIT_DIR/voxel-shapes.tsv" --check
}
AUDIT_DIR="${SHOT_DIR:-${TMPDIR:-/tmp}/voxelaudit}"
if [ "$AUDITS" = 1 ] || [ "$LIST" = 1 ]; then
  run "Audits: the 3D suspects over every map (auto-audits PR 5; --audits only)" voxel_suspects
  run "Audits: the 3D shapes, round on a cube or floor as a wall (shape audit PR 3; --audits only)" voxel_shapes
fi

[ "$LIST" = 1 ] && exit 0
echo ""
if [ "${#FAILED[@]}" -eq 0 ]; then
  echo "ALL $COUNT SUITES PASSED"
else
  echo "${#FAILED[@]} OF $COUNT SUITES FAILED:"
  printf '  %s\n' "${FAILED[@]}"
  exit 1
fi
