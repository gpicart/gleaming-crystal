# Installing Gleaming Crystal

Gleaming Crystal is a mod for gen1recomp. This repository holds no game: you need gen1recomp, a Pokemon Crystal 1.1 ROM, and a Polished Crystal 3.3.0 ROM. Both ROMs are yours to supply.

> This page is for **Gleaming 1.2**. For the 1.0 releases, on Polished Crystal 3.2.3 with the 3D view, follow [the 1.0 page](https://github.com/gpicart/gleaming-crystal/blob/1.x/docs/install.md).

## 1. gen1recomp v0.4.7 or newer

The mod runs on gen1recomp's release v0.4.7 (commit `b4bb2876c2579dc1f659584d251406cc7e8fb2f4`) or any newer one. It is tested on v0.4.7, v0.4.8 (commit `e98a043faab958fc48b8e13294ac8af6263c015c`), v0.4.9 (commit `cd7e10b6fe0432a897120dd899f80d2f0225cac3`) v0.4.10 (commit `f857204bd27537436f973b6affb2d573d4d7dc3c`), v0.4.11 (commit `ec09fe9093d70b550b88447e01f3412d584be0c0`), v0.4.12 (commit `da3c4414e27c54733e702f6b453fec96b0e31661`) and every release up to v0.4.31 (commit `c6327b282af467b4ea405975cbc51d4e9bf36441`). It changes the engine's code from the inside, so a release newer than those may break something: it still loads, and the log says that engine was not tested. An older release is refused, by the launcher ("needs game version >=0.4.7") or, run from source, by the mod at load. The launcher's own build for your system is the easiest way; otherwise run it from source.

To run gen1recomp from source you need [LÖVE 11.x](https://love2d.org/):

```sh
git clone https://github.com/bryanthaboi/gen1recomp
cd gen1recomp
git checkout v0.4.7
love .
```

gen1recomp's own guide is [Running from source](https://github.com/bryanthaboi/gen1recomp/blob/v0.4.7/docs/guides/running-from-source.md).

## 2. Crystal 1.1, imported by gen1recomp

Crystal 1.1 is the base game the mod runs on. Give it to the launcher the usual way: choose the file, or drop it onto the window. The launcher only accepts this ROM:

| Game | Revision | SHA-1 |
| --- | --- | --- |
| Pokemon Crystal (US) | 1.1 | `f2f52230b536214ef7c9924f483392993e226cfb` |

## 3. The Polished Crystal 3.3.0 ROM

The mod reads Polished Crystal **3.3.0** and no other version. Get it in one of these ways:

- Download `polishedcrystal-3.3.0.gbc` from [Polished Crystal's v3.3.0 release](https://github.com/Rangi42/polishedcrystal/releases/tag/v3.3.0).
- Build it from Rangi42's source at tag `v3.3.0` by following its [INSTALL.md](https://github.com/Rangi42/polishedcrystal/blob/v3.3.0/INSTALL.md).

Either way, check that its SHA-1 is `fd653cd1cef00c167c58b61b90bf8944ce02dfa1` (`sha1sum polishedcrystal-3.3.0.gbc`, or `certutil -hashfile polishedcrystal-3.3.0.gbc SHA1` on Windows).

**If the mod refuses your ROM**, it is not that build. The 3.3.0 release has more than one ROM (the regular one and a "faithful" one), and the source also builds debug ROMs; only the regular one is read, because the mod finds everything in it by address. A ROM of another Polished version (3.2.3, which Gleaming 1.0 reads, or a beta), a patched ROM or a ROM hack of it is refused too. Download the regular `polishedcrystal-3.3.0.gbc` again from the release page and check its SHA-1.

## 4. The cartridge, or the mod alone

The [latest Release](https://github.com/gpicart/gleaming-crystal/releases/latest) offers Gleaming Crystal two ways. Pick one.

### The cartridge (recommended)

Download `gleaming_crystal.g1rcart` and give it to the launcher where it offers cartridges. The cartridge is the game as I test it:

- It pins **one mod**, Gleaming Crystal at this Release's version. The launcher downloads it from this Release and checks it against the sha256 the cartridge carries, so it refuses a zip that is not the one released. If the mod is missing, or installed at another version, the cartridge's card offers to install the right one.
- It is **sealed**: no other mod runs on it, the Voxel Mod included, whether you have it installed or not.
- It gives the game **its own save folder** (`saves/cart_gleaming_crystal_2/`), apart from plain Crystal's and from the 1.0 cartridge's.

### The mod alone

Download `gleaming_crystal-<version>.zip` and unzip it into gen1recomp's `mods/` folder. You should end up with `mods/gleaming_crystal/manifest.json`. Take this way if you want other mods beside Gleaming Crystal: nothing is pinned, and you install and switch them yourself. Not every mod works with it (see the README's note under [Other mods](../README.md#other-mods)). **Gmarc's Gen 2 Voxel Mod has to be off**: with both on, Gleaming Crystal does not start and the launcher shows "Conflicts with" it.

Without the cartridge the mod shares plain Crystal's save folder: CONTINUE can then open a save plain Crystal wrote. The mod tells you so and leaves that save's Pokemon as they are, but it is better not to mix the two.

### From this repository

To build the mod yourself:

```sh
cart/build.sh <gen1recomp>/mods
```

A cartridge written from that build (`cd <gen1recomp> && luajit <this repo>/cart/export_g1rcart.lua gleaming_crystal.g1rcart`) pins the mod already in `mods/` instead of a Release.

## 5. First boot

Start gen1recomp and give Gleaming Crystal the Polished ROM: **MODS**, then **Details** on Gleaming Crystal, then **Imported files**. Until it has the ROM, the cartridge starts plain Crystal. Then open Gleaming Crystal. On first boot the mod extracts the ROM into its own cache: the maps, Pokemon, graphics, text and music. The window stays still while it does, with no bar: about 7 seconds on a fast machine, longer on a slow one. Later boots read the cache. If the extraction fails, the launcher shows the mod as failed with the reason; start the game again to retry, and if it fails again, check the ROM (step 3).

Once in the game, the GUIDE row on your PC (and at the top of OPTIONS → GLEAMING) lists what Gleaming Crystal adds to Polished, where each thing is and when it opens.

## Updating

With the cartridge, give the launcher the new Release's `gleaming_crystal.g1rcart`; its card then offers to install the mod it pins. With the mod alone, delete the old `mods/gleaming_crystal/` folder and unzip the new Release in its place. Your saves are gen1recomp's, not the mod's, so they stay.

- When a new version reads more out of the ROM, it extracts the ROM again on its first boot (the same wait, with no bar). Nothing is asked of you.
- A new version says in the [CHANGELOG](../CHANGELOG.md) whether saves of the one before still load.

### From 1.0 to 1.2

- **You need the 3.3.0 ROM** (step 3). The mod asks for it once.
- **You can bring your 1.0 save.** The main menu shows a **1.0 save** row when it finds one, in plain Crystal's slots (the mod alone) or in the 1.0 cartridge's. CONTINUE on a 1.0 save opens the same question. Pick one of two:
  - **Whole save**: story, team, boxes, bag, house, records. You start in the Pokemon Center of the last town where you healed (in your bedroom if you never did), and the day's outbreaks, wanderer and heists are drawn again.
  - **Only Pokemon**: a new game, with the team, the boxes and the Pokemon of both Day-Cares in the PC from the start. They are registered in the Pokedex and count as traded, so the high-level ones obey as you earn badges. Everything else stays behind.
- **The 1.0 save is only read.** What you bring goes to a slot of its own, in the game you are running (a new game takes its slot the first time you save), and the launcher lists it with the others. You can go on playing the old one in 1.0.
- **The 1.2 cartridge is a new one**, "Gleaming Crystal 1.2", beside the 1.0 one in the launcher, and each keeps its own saves. gen1recomp keeps one copy of each mod, so going from one to the other, the card says "This cart will not start" and offers to install the version that cartridge pins. It keeps the ROMs of both, so you give each one once; the first boot after a change reads its ROM again.
- **The MODS list may say "Conflict"** beside Gleaming Crystal 1.2 while the Voxel Mod of the 1.0 cartridge is installed. The 1.2 cartridge starts all the same, because it runs no other mod. If it also needs the ROM, the word covers that notice: look in Details.
- **With the mod alone**, both versions use plain Crystal's save folder: the 1.0 saves stay in their slots, and what you bring gets another one. Do not start a plain New Game in a slot whose 1.0 save you want to keep, and switch the Voxel Mod off.
- **To stay on 1.0**, keep your cartridge or its zip, and do not take the launcher's update to 1.2.

## Where it has been tried

- **Linux**: version 1.0.0 was installed from its Release zip on a clean gen1recomp v0.4.7, following this page, to a new game, a save and a second boot that continues it. The import panel was stood in for by a script; everything else was as written here.
- **Linux, 1.0 and 1.2 side by side**: in the launcher of gen1recomp v0.4.7, the 1.0.2 cartridge with its two mods and the 1.2 cartridge, from one to the other and back, with a save in each that continues and is not touched by the other. This was before 1.2's Release, so a script handed over the zip its cartridge downloads; the hash check ran.
- **Windows**: this is where I play it.
- **macOS and other systems**: untried. gen1recomp runs on them, and the mod should as well, since it is only Lua.

If you play on any of them, a report (working or not) helps.

## Reporting a problem

[Open a bug report](https://github.com/gpicart/gleaming-crystal/issues/new?template=bug_report.md) with a screenshot if you can, the versions of Gleaming Crystal and gen1recomp, and the other mods you have installed. Do not report problems to the Polished Crystal or gen1recomp developers: they do not support this project.
