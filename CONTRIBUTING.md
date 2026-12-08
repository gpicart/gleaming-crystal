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
