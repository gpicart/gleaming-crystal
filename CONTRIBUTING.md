# Working on this repository

Gleaming Crystal is developed here, in the open: every change is a pull
request to `main`. This page is the short list of rules a pull request
follows. To report a problem or ask for a feature, see the
[README](README.md#reporting-a-problem).

## The rules

- **English.** Code, comments, docs, commit messages and pull requests are
  in English.
- **No private name or address.** Commits are made with a GitHub no-reply
  address (`<id>+<login>@users.noreply.github.com`), as author and as
  committer. Turn on "Keep my email addresses private" in GitHub's e-mail
  settings before your first commit.
- **No ROM and nothing extracted from one**: no ROM, save, state, cartridge,
  cache or game data, and no Polished Crystal text. The player supplies
  their own ROM ([docs/dev/audit.md](docs/dev/audit.md)).
- **No file over 1 MiB**, and no screenshots or mock-ups in the repository.
- **One squashed commit per pull request.** `main` takes squash merges only.
- **A feature starts with a plan.** New features are brainstormed, then
  written as `docs/dev/<feature>-plan.md` (listed in
  [docs/dev/README.md](docs/dev/README.md)) before any code. Bug fixes and
  very small changes skip this.
- **What the player sees is written down.** A change the player can notice
  adds its line to `CHANGELOG.md` and updates `docs/extras.md` (and the
  README, if it is big) in the same pull request.

## Before a pull request

    tools/upstream.sh                      # gen1recomp at the pinned commit, and the cart built on it
    scripts/test.sh                        # every suite; no ROM needed
    tools/lint.sh                          # luacheck, under its ceiling
    tools/public_check.sh --no-release     # English, names, ROM data, file sizes
    tools/identity_check.sh origin/main..HEAD

The CI runs the same checks on every pull request, and they must pass
before it merges. The game drivers (`cart/README.md`) need LOVE and both
ROMs and run on the developer's computer, on the areas the change touches.

Releases are described in [docs/dev/releasing.md](docs/dev/releasing.md).

## The repository

- `cart/`: the mod. Its README says how to build it, install it and run the test drivers, and maps its modules.
- `src/polished/`: the extractor. It reads the player's Polished ROM into the mod's cache on first boot.
- `tools/`: the ROM manifest and its generator, `upstream.sh` (checks out the pinned gen1recomp in `.upstream/`), `cart_run.sh` and `drivers.sh` (run the drivers on it), and `audit.sh`.
- `tests/`: the Polished tests. Run them with `scripts/test.sh`, after `tools/upstream.sh`.
- `docs/dev/`: the project's engineering notes, indexed in [its README](docs/dev/README.md), among them [cart-seams.md](docs/dev/cart-seams.md), which lists every place the cart reaches past the mod API.

gen1recomp itself is not in this repository. The cart is pinned to its release v0.4.7 (commit `b4bb287`), and `tools/upstream.sh` checks out that commit unchanged. Newer releases are accepted too, with no upper bound; v0.4.8 to v0.4.20 are tested.

### What this repository does not include

- No ROM, no extracted game data, and no graphics, text or music from any game. The player supplies a ROM they own, and the data is extracted from it on their computer. What the repository does hold is names and addresses to find things in that ROM (`tools/rom_manifest_polishedcrystal_3_3_0.json`, made from Polished Crystal's public source) and saves the mod's own tests wrote; [docs/dev/audit.md](docs/dev/audit.md) lists them.
- No Polished Crystal graphics, music, maps, text or data. Polished Crystal 3.3.0 is the ROM the player downloads or builds from Rangi42's public source; this project only reads it. What the mod does have is its own code for Polished's rules, written by reading that source, with Rangi42's OK. [docs/dev/audit.md](docs/dev/audit.md) is the check.

### ROMs

| Game | File | SHA-1 |
| --- | --- | --- |
| Pokemon Crystal 1.1, the base game, imported by gen1recomp | - | `f2f52230b536214ef7c9924f483392993e226cfb` |
| Polished Crystal 3.3.0, given to the cart | `polishedcrystal-3.3.0.gbc` | `fd653cd1cef00c167c58b61b90bf8944ce02dfa1` |
| Polished Crystal 3.2.3, given to the cart of the 1.x releases (branch `1.x`) | `polishedcrystal-3.2.3.gbc` | `6930b48af5844d373e3c9130f26d6dd1084cf4ed` |
