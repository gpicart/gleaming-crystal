# Gleaming Crystal

Polished Crystal on your PC, with a new interface and a lot more to do in it.

Based on [Polished Crystal](https://github.com/Rangi42/polishedcrystal) by Rangi42 and its contributors, made with Rangi42's OK. A mod for gen1recomp. Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp).

**[Download](https://github.com/gpicart/gleaming-crystal/releases/latest)** · **[How to install](docs/install.md)** · **[Every feature](docs/extras.md)** · **[Changelog](CHANGELOG.md)** · **[Credits](#credits)**

![GleamingUI, before and after](https://github.com/gpicart/gleaming-crystal/releases/latest/download/gleamingui-before-after.png)

> **Two lines.** This page is about **Gleaming 2.0**: Polished Crystal 3.3.0, in 2D. **Gleaming 1.x**, on the branch [`1.x`](https://github.com/gpicart/gleaming-crystal/tree/1.x), stays on Polished Crystal 3.2.3 with the 3D view and only gets fixes; its last release is [v1.0.2](https://github.com/gpicart/gleaming-crystal/releases/tag/v1.0.2). 2.0 can [bring your 1.x save](docs/install.md#from-1x-to-20), whole or only its Pokemon. While the latest release is still a 1.x one, 2.0 is not out yet.

> **About AI.** I made Gleaming Crystal with the help of AI (Claude, by Anthropic), which wrote most of the code under my direction. The art direction, the gameplay, the features and every decision are mine. More in [Use of AI](#use-of-ai).

## What it covers

All of Polished Crystal 3.3.0, from New Bark Town to Red: **Johto**, **Kanto**, the **Orange Islands**, the **Battle Tower** and the **Battle Factory**, with Polished's stats, natures, abilities, moves and items. The maps, story, Pokemon, graphics and music are Polished's, read from your own ROM. Everything below is what I added.

Not included: Polished's New Game+ and Music Player.

## GleamingUI

Every menu, redone:

- START is a **phone**, with the clock on top and icons you can reorder, and the **Pokégear** is one of its apps.
- **Party**, **summary** and **bag** show what you need at a glance, and **Bill's PC** is a grid with your party beside it.
- A new **Pokédex**, and a **DexNav** that shows what lives where you stand and lets you chain it for perfect DVs, egg moves, hidden abilities and shinies.
- The text box, marts, trainer card, move screens, evolution, hatching, trading and Hall of Fame too.

## Features

### New places and people

- **Trial Isle**: a tower of ten floors behind doors you choose, with bosses on floors 5 and 10. Next to it, the **Battle Hall** and the **Battle Arcade**.
- **Four Orange gyms**, with leaders, badges and TMs.
- **Cap and Laser**, two extra rivals with a story of their own, all the way to Mt. Silver's summit.
- **A house of your own** in Cherrygrove: decorate it, grow Berries, let your Pokemon out in the yard, receive gym leaders, fill 33 trophies, and find rare wild Pokemon in the garden pen.

### Battles that fight back

- **Hard** and **Ultra** give every trainer, not only the bosses, a plan, items, natures and chosen moves.
- **A smarter AI** that weighs damage, switches, boosts and what you may be hiding. It never reads your move.
- **LEVEL SCALING** and **WILD SCALING** keep up with your party, with a **LEVEL CAP**, slower EXP and three kinds of EXP SHARE.
- **At a new game**: Nuzlocke, a randomizer with a seed, any Pokemon as your starter, and Monotype, Solo, No Items, Hardcore or Inverse runs.

### Something new every day

- Outbreaks, an alpha Pokemon, a wandering trainer, missions, weather, an underground market and a Mystery Gift.
- **Team Rocket** takes over a place for three days, and you drive them out.
- **A weekly cup**, and after Red, rematches with all sixteen gym leaders and challengers for your title.
- **The game's own clock**: a day lasts 72 minutes, so you see morning, day, evening and night in one sitting.

### More for your team

- **Movesets that fit each Pokemon**, with 24 moves from the newer games, twelve new TMs and five new tutors.
- **Trade evolutions without trading**: by level 37, or with the item used like a stone.
- **Red's, Yellow's and Spark's Pikachu**, theirs to give once you beat them.

### Less grinding, if you want

- **CASUAL** makes training and money cheaper; **AUTORUN**, **AUTOSAVE**, **FREE HMS**, **QUICK HEAL** and **RETRY BOSSES** save you time.
- Relearn moves from the party menu, see IVs, EVs and catch chances, and know how each move fares against the foe. The story unlocks these one by one, or turn on **INFO All**.

The in-game **GUIDE** (on your PC, and in OPTIONS → GLEAMING) says what each thing is, where it is and when it opens. [docs/extras.md](docs/extras.md) has all the details.

### Customize your experience

Almost everything is an option. Want it closer to Polished Crystal? **EXTRAS Off** removes what you would meet without looking for it, DIFFICULTY Normal and LEVEL SCALING Off keep Polished's battles, **MOVESETS Polished** its learnsets, **DAY LENGTH PC Clock** the real clock, and **START MENU List** the old menu.

## Installing

You need gen1recomp v0.4.7 or newer, Pokemon Crystal 1.1 and the Polished Crystal 3.3.0 ROM (1.x's 3.2.3 ROM does not work). Neither ROM comes with the mod.

1. Get the [latest Release](https://github.com/gpicart/gleaming-crystal/releases/latest).
2. Give the launcher the **cartridge** (`gleaming_crystal.g1rcart`), the recommended way: the game as I test it, with its own save folder. Or unzip **the mod alone** (`gleaming_crystal-<version>.zip`) into `mods/` to run other mods beside it.
3. Follow [docs/install.md](docs/install.md) to import the ROMs and start.

### Other mods

- **Gmarc's Gen 2 Voxel Mod does not work with 2.0**: the launcher asks you to disable it first. To play in 3D, use Papermon, or Gleaming 1.x.
- **Nexhas28's [Papermon](https://github.com/Nexhas28/papermon) works with 2.0**: the map and the battles in 3D ([extras.md](docs/extras.md#the-map-in-3d-with-papermon)).
- Most gen1recomp mods expect Crystal's maps and Pokemon, and mods with followers or visible wild Pokemon do not work well with it yet. Try another mod on a new save, and check a problem without Gleaming Crystal before you report it to its author.

## Reporting a problem

[Open a bug report](https://github.com/gpicart/gleaming-crystal/issues/new?template=bug_report.md) with a screenshot, the versions of Gleaming Crystal and gen1recomp, your other mods and, in a randomized game, its setting and seed. Look first at [how it differs from the ROM](docs/differences.md), which has the known issues too.

Please do not report problems to the Polished Crystal or gen1recomp developers: they do not support this project. An idea? [Open a feature request](https://github.com/gpicart/gleaming-crystal/issues/new?template=feature_request.md).

## Credits

- **Polished Crystal** is by Rangi42 and many contributors. Its credits are in [CREDITS.md](https://github.com/Rangi42/polishedcrystal/blob/v3.3.0/CREDITS.md) (version 3.3.0, the one this mod reads). The game's content comes from their work. Rangi42 gave me the OK for this project before it was published.
- Polished Crystal is built on [pokecrystal](https://github.com/pret/pokecrystal), the pret disassembly of Pokemon Crystal.
- **gen1recomp** is by BOIS CLUB GAMES, LLC.
- **Gen 2 Voxel Mod**, which Gleaming 1.x plays beside, is by Gmarc.
- **Polished Crystal's Save Patcher** is by [vulcandth](https://github.com/fellowship-of-the-roms/polished-save-patcher) (MIT license). Bringing a 1.x save follows its rules from 3.2.3 to 3.3.0.
- **Papermon** is by Nexhas28. The part of Gleaming that works inside its 3D map is based on Nexhas28's Papermon (https://github.com/Nexhas28/papermon) and is under its license, GPLv3 with an attribution term.
- **Gleaming Crystal**, GleamingUI and my extras are by me, built with AI assistance (see below).

### Use of AI

I built Gleaming Crystal with Claude (Anthropic) as a coding assistant. The design, the testing (including my own manual playtesting of every build) and every decision are mine; the commits and pull requests that Claude wrote carry a `Co-Authored-By: Claude` line.

This covers only this project's own work: the mod's code, its tests, its tools and its docs, GleamingUI and my extras. The AI use stops there. The work this project builds on is its authors' own and is not part of it: Polished Crystal by Rangi42 and its contributors, pokecrystal by pret, gen1recomp by BOIS CLUB GAMES, LLC, the Gen 2 Voxel Mod by Gmarc, and the other third-party work it uses. Problems found here are this project's, not theirs.

Polished Crystal's guidelines ask forks to share back what they find. What this project found in the ROM and the engine is in [docs/dev/share-back.md](docs/dev/share-back.md).

This is an unofficial project. It is not affiliated with BOIS CLUB GAMES, Rangi42, Nintendo, Creatures Inc. or GAME FREAK inc.

## License

Gleaming Crystal is a mod that runs inside gen1recomp and patches its code, so it is a work based on gen1recomp and is licensed the same way: **GPLv3 with gen1recomp's Additional Terms** (Section 7). See [LICENSE.md](LICENSE.md). The terms are gen1recomp's, unchanged, with my copyright line added above BOIS CLUB GAMES'.

In short (the license file is what counts):

- You may use, change and share this mod, and use parts of it in other projects, as long as what you share stays under GPLv3 with the same Additional Terms, with its source.
- Anything based on it must keep the license and the copyright notices, and must credit gen1recomp visibly in its README and in-app credits, with the line: "Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)".
- The license gives no right to the names or logos of BOIS CLUB GAMES, LLC.

### What the license does not cover

The license covers only this project's own code, tests, tools and documents. It does not cover, and this repository does not include:

- **Pokemon Crystal**: its code, names, text, graphics and music. Pokemon and all related names and content are the property of Nintendo, Creatures Inc. and GAME FREAK inc. The player supplies a ROM they own, and gen1recomp imports it on their computer.
- **Polished Crystal** by Rangi42 and its contributors: its text, graphics, music, maps and data. The player supplies the Polished Crystal 3.3.0 ROM, and the mod reads it on their computer. Polished Crystal is published without a license; this project is based on it with Rangi42's OK. Where the mod plays Polished's rules, its code was written for gen1recomp by reading Polished's public source, and the names it uses to find things in the ROM come from that source too: those rules and names remain Rangi42's and the contributors', as do the few short in-game names or lines that appear in the code as fallbacks.
- **gen1recomp** itself, which is not in this repository and keeps its own license, including its proprietary Launcher.
- **Other mods**, such as Gmarc's Gen 2 Voxel Mod: none of their files are copied here. `cart/runtime/compat/papermon/edits.lua` quotes the lines of Papermon it looks for.

## For developers

How the repository is laid out, what it does not include and the ROMs' checksums are in [CONTRIBUTING.md](CONTRIBUTING.md#the-repository).
