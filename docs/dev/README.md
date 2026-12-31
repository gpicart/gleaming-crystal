# Engineering notes

Gleaming Crystal was built in internal phases, each with a plan and a
report. Those are my working notes and are not published; code comments
still name them ("phase 29, PR 5", "docs/dev/phase29-plan.md") as a record
of where each piece came from. What each phase added is in the
[CHANGELOG](../../CHANGELOG.md).

This index is kept by hand: a plan added to this folder gets its line
below (`tests/polished_public_checks_test.py` fails on one that is missing).

The notes kept here are the ones a reader of the code needs:

- [cart-seams.md](cart-seams.md): every place the cart reaches past
  gen1recomp's mod API, and the seam that would retire it.
- [share-back.md](share-back.md): what the project found in Polished
  Crystal's code and what it would ask of gen1recomp.
- [audit.md](audit.md): the check that the repository holds no launcher, no
  ROM data and no Polished text.
- [releasing.md](releasing.md): how a version goes from `main` to a Release.
- [voxel-off.md](voxel-off.md): why 2.0 has no 3D view, what keeps it off and
  how to turn it on again.
- [papermon.md](papermon.md): Papermon's map in 3D on Polished's maps, and battles in Papermon's 3D scenes with the cart's
  HUD and Polished's Pokemon.
- [economy.md](economy.md): every price and prize of the mod's extras.

## The features' plans

Each feature was brainstormed, then planned in writing before any code.
These are those plans, with the decisions taken and the changes made while
coding:

- [Plan: the AI, the trainers and the difficulty after their second audit](ai-trainers-difficulty-plan.md)
- [Plan: sharper AI reading, wild AI, wild evolutions and third Pokemon](ai-wild-plan.md)
- [Plan: audits that find bugs before I do](auto-audits-plan.md)
- [Plan: the bag, redesigned, with a HELD ITEMS pocket](bag-plan.md)
- [Plan: base forms from the DexNav, with WILD SCALING on](base-forms-plan.md)
- [Plan: the battle AI after its audit](battle-ai-audit-plan.md)
- [Plan: a battle HUD of cards and buttons, for battles in 3D](battle-hud-plan.md)
- [Plan: the bosses' teams and sets are ours (Hard and Ultra)](boss-sets-plan.md)
- [Plan: the bosses' sets after the new moves (a touch-up)](boss-sets-touchup-plan.md)
- [Plan: prizes per COMPLETION category, and achievements on the counters](category-prizes-plan.md)
- [Plan: the classic battle pics animated in a loop](classic-pic-loop-plan.md)
- [Plan: clouds in the 3D sky and in the water](clouds-plan.md)
- [Plan: a debug menu for testing by hand](debug-menu-plan.md)
- [Plan: the DexNav marks a complete area](dexnav-complete-plan.md)
- [Plan: the DexNav, redesigned](dexnav-plan.md)
- [Plan: the Elite Four's battlefields](elite-four-battlefield-plan.md)
- [Plan: the extras' screens, redesigned](extras-plan.md)
- [Plan: FREE HMS, field moves with the badge and the machine only](free-hms-plan.md)
- [Plan: the cartridge as the full game, the zip as the mod alone](full-cart-plan.md)
- [Plan: new furniture for the house](furniture-plan.md)
- [Plan: a clock of the game's own](game-clock-plan.md)
- [Plan: honey that lasts the day, and a honey for each rare group](garden-honey-plan.md)
- [Plan: a pen in the yard where wild Pokémon come to stay](garden-pen-plan.md)
- [Plan: the GUIDE by pages, with Legendaries and Special trainers](guide-pages-plan.md)
- [Plan: gym battles on a battlefield, in 3D](gym-battlefield-plan.md)
- [Plan: the gym battlefields, second version](gym-battlefield-v2-plan.md)
- [3D height audit](heights-audit-plan.md)
- [Plan: the heist as a real takeover](heist-chain-plan.md)
- [Plan: hints for the events nothing points at](hidden-events-hints-plan.md)
- [House advisor and the estate agent's calls: plan](house-advisor-plan.md)
- [Plan: candies, trophies, photos, a gardener and more guests for the house](house-life-plan.md)
- [Plan: the house's fenced yard](house-yard-plan.md)
- [Plan: a plan B against the type that blanks a set (Hard and Ultra)](immunity-plan-b-plan.md)
- [Plan: information unlocked along the story](info-unlocks-plan.md)
- [Plan: MOVESETS GLEAMING, evolved Pokemon learn their line's moves](inherited-moves-plan.md)
- [Plan: the last old screens, redesigned](last-screens-plan.md)
- [Plan: MOVESETS GLEAMING, every Pokemon's level-up moves reviewed](learnset-audit-plan.md)
- [Plan: the marts, redesigned](mart-plan.md)
- [Plan: the moment screens, redesigned](moment-screens-plan.md)
- [Plan: mountains with real floors in 3D](mountain-levels-plan.md)
- [Plan: move info when a move must be forgotten](move-info-plan.md)
- [Plan: the move screens, redesigned](move-screens-plan.md)
- [Plan: MOVESETS, weak attacks that arrive early](movesets-plan.md)
- [Plan: Mt. Silver in 3D and the battle with Red](mt-silver-epic-plan.md)
- [Plan: the naming screen, redesigned](naming-plan.md)
- [Plan: a second wave of new moves](new-moves-wave2-plan.md)
- [Plan: bring a 1.x save into Gleaming 2.0](old-saves-plan.md)
- [Plan: the OPTIONS screens, redesigned](options-plan.md)
- [Plan: the three treasures, Melody and Drake on the Orange Islands](orange-treasures-plan.md)
- [Plan: the party menu and the summary, redesigned](party-summary-plan.md)
- [Plan: Bill's PC boxes, redesigned](pc-boxes-plan.md)
- [Plan: the START menu as a phone](phone-menu-plan.md)
- [Plan: physical or special, in the sets and in the choice of move](physical-special-plan.md)
- [Plan: tables in place of the Judge Machine](pokecom-tables-plan.md)
- [Plan: Polished's own Pokedex](pokedex-plan.md)
- [Plan: the Pokedex, redesigned](pokedex-restyle-plan.md)
- [Plan: the Pokégear's AGENDA card](pokegear-agenda-plan.md)
- [Plan: the Pokégear as an app](pokegear-app-plan.md)
- [Plan: the Pokégear's clock card](pokegear-clock-plan.md)
- [Plan: a free cursor on the Pokégear's map and on Fly](pokegear-free-cursor-plan.md)
- [Plan: the Pokégear's Map and Radio cards](pokegear-map-radio-plan.md)
- [Plan: the Pokégear's phone card](pokegear-phone-plan.md)
- [Plan: Gleaming 2.0 on Polished Crystal 3.3.0, in 2D](polished-3-3-0-plan.md)
- [Plan: Polished's battle animations](polished-anims-plan.md)
- [Plan: the Game Corners' prize counter](prize-corner-plan.md)
- [Plan: show SELECT's item on the battle menu](quick-item-hint-plan.md)
- [Plan: the house's record player](record-player-plan.md)
- [Plan: the REMATCH option](rematch-plan.md)
- [Plan: Cap and Laser's dialogue, rewritten](rival-dialogue-plan.md)
- [Plan: the rivals' Pokemon have nicknames](rival-nicknames-plan.md)
- [Plan: Cap and Laser on the phone, and no battle of theirs skipped](rival-phone-plan.md)
- [Plan: Lyra, Cap and Laser tell you what there is](rival-tips-plan.md)
- [Plan: Team Rocket's teams, rewritten](rocket-teams-plan.md)
- [Plan: evolutions and moves for scaled trainers](scaling-evolutions-plan.md)
- [Plan: the service screens, redesigned](services-plan.md)
- [Plan: trainers answer the player's set-up (Hard and Ultra)](setup-punish-plan.md)
- [Plan: MOVESETS GLEAMING, the starters' moves fit their stats](starter-movesets-plan.md)
- [Plan: Super Fly, flying between Johto, Kanto and the Orange Islands](super-fly-plan.md)
- [Plan: development moves to this repository](public-development-plan.md)
- [Plan: effectiveness on a party member's moves when switching](switch-effectiveness-plan.md)
- [Plan: the text box as a card, with the speaker's name on a tab](text-box-plan.md)
- [Plan: Polished's tile animations](tile-anims-plan.md)
- [Plan: the TM Radar, a list of the TMs I am missing and where they are](tm-finder-plan.md)
- [Plan: TMs, move tutors and egg moves under MOVESETS GLEAMING](tm-tutor-egg-plan.md)
- [Plan: the trainer card, redesigned](trainer-card-plan.md)
- [Plan: Red's, Yellow's and Spark's Pikachu, obtainable](trainer-pikachu-plan.md)
- [Plan: trainer movesets and tactics on Hard](trainer-sets-plan.md)
- [Plan: some trainers carry a shiny Pokemon](trainer-shinies-plan.md)
- [Plan: the Tree Mallet, Headbutt trees without the move](tree-mallet-plan.md)
- [Plan: Trial Isle's rooms seen, the opponent walking in, and a stadium for the battles](trial-isle-entrance-plan.md)
- [Plan: the Tutor Master and CHEAP IMPROVEMENTS](tutor-master-plan.md)
- [Plan: the move tutors' sprite and where the new TMs and tutors stand](tutor-sprite-and-places-plan.md)
- [Plan: full-screen move effects in 3D battles](voxel-screen-effects-plan.md)
- [3D shape audit: plan](voxel-shape-audit-plan.md)
