# Plan: development moves to this repository

Until 1.0.1 the game was written in a private repository and every release
was a filtered copy of it: `tools/publish_tree.sh` wrote the public tree,
checked it, and the tree was pushed here as one commit. gpicart asked
(2026-12-08) whether development should simply happen here, and approved the
direction in the thread ("OK").

The copy step is the reason. It broke at every release: the private tree
drifted out of the checks between two releases (lines not in English, the
lint count over its ceiling, a text line too wide), and the push itself once
left a private e-mail address as the committer of a commit on `main`. A
repository that is checked on every pull request cannot drift.

## What was looked at

- The private tree holds 222 files this one does not (4.6 MB): 75 phase
  plans and reports, about 140 mock-up pictures in the feature folders of
  `docs/dev/`, the playtest checklist, the publishing checklist, and the two
  fixtures read from the ROM (`tests/fixtures/boss_parties_rom.lua`,
  `tests/fixtures/exp_parity_rom.lua`). Everything else is the same file in
  both.
- The private repository has no open pull request. Two fixes for the 3D
  mode are being written there now.
- This repository: no issue, no fork, `main` not protected, the three merge
  methods allowed. The CI runs on every push and pull request to `main`
  (lint under its ceiling, the unit suites, `tools/audit.sh`).
- A merge by rebase makes the person who presses the button the committer,
  with the account's primary address. A squash made on the website takes the
  account's address too, unless the account keeps its address private.
- The two ROM fixtures are written by `tools/rom/boss_parties.py` and
  `tools/rom/exp_parity.py` from the player's own ROM. They need not be
  stored anywhere: whoever has the ROM can write them again.

## Decisions

1. **The private repository is frozen, not moved.** It stays as the archive
   of the phases' notes and of the old history. Nothing is deleted there and
   nothing of its history comes here: its commits carry a private address.
2. **Mock-ups and test pictures stay out of the repository.** The plans are
   published, as they already are; their pictures are not.
3. **`tools/publish_tree.sh` retires.** Its checks run in the CI on every
   pull request instead.
4. **Squash is the only merge method**, one commit per pull request.
5. **No private name or address anywhere public**: not in a commit's author
   or committer, not in a pull request's text. Pull requests say
   "Requested by gpicart".
6. **The ROM fixtures are local files**, ignored by git, written by their
   tools. Their tests go on skipping without them.

## What is not a script's job

These are the owner's, by hand, before PR 2 merges:

- GitHub, Settings, Emails: "Keep my email addresses private" and "Block
  command line pushes that expose my email". This is the lock that matters:
  the merge button runs no hook of ours.
- This repository's settings: squash only, delete the branch on merge, and
  `main` protected (the CI's job required, no force-push).
- The private repository: archived once PR 2 is in.

## The pull requests

### PR 1: the checks `publish_tree.sh` made, in the CI

- `tools/public_check.sh`, from the second half of `publish_tree.sh`, run on
  the repository itself: the English scan, the author's nickname, no ROM,
  save or extracted data by path, no file over 1 MiB, and
  `tools/release.sh` building a zip.
- A new check, `tools/identity_check.sh`: every commit the pull request adds
  (and, on `main`, every commit of the history) has an author and a
  committer whose address is a GitHub no-reply one or `noreply@github.com`.
  The assistant's co-author line is allowed. The CI passes the pull
  request's title and body to it as well: the nickname there fails the run.
- `.gitignore`: the two ROM fixtures. `docs/dev/audit.md` says where they
  come from now.
- A unit suite for each check, with a tree and a history made for the test.

### PR 2: the cut

- The last sync: what merged in the private repository after 1.0.1 comes
  here as one pull request per change, by patch (the paths are the same). A
  change not merged there by the day of the cut is reopened here instead.
- `tools/publish_tree.sh` is deleted, with its mentions (`audit_allow.txt`,
  `full-cart-plan.md` keeps its text as history).
- `ci.yml` loses the comment about the private repository.
- `docs/dev/README.md` becomes a file kept by hand; a test checks that every
  `*-plan.md` is listed in it.

### PR 3: how to work here, written down

- `docs/dev/releasing.md`: the release from this repository. `main` green,
  version and CHANGELOG date, the audit with the ROMs, tag, `tools/release.sh
  --github`, the Release's five files. It replaces the private checklist.
- `CONTRIBUTING.md`, short: English, the no-reply address, the checks to run
  before a pull request, squash.
- README: the line about how the game is developed, if one is needed.

## Outside the repository

- The project's default repository becomes this one; the private one stays
  attached read-only for the archive.
- The owner's PC gets a clone of this repository for the game drivers, and
  the driver helper points at it.
- Development zips stay where they are (the project's files), built from
  this repository's `main`.

## Order and risk

PR 1 can merge at once: it only adds checks, and the tree already passes
them. PR 2 is the cut and waits for the two fixes in flight and for the
owner's settings. PR 3 follows. If something goes wrong after the cut the
private repository is still there, whole; going back is pointing the project
at it again.

## Changes made while coding

- **PR 2, the last sync, was one pull request, not one per change.** The
  three changes written after 1.0.1 touched the same lines of the CHANGELOG
  and the same version number in `Convert.lua`, so they came together.
- **PR 2, `ci.yml`**: the comment about the private repository was already
  gone (the tree published as 1.0.0 had its triggers on).
- **PR 3, the README**: one line under "For developers" pointing at
  `CONTRIBUTING.md`; nothing else was needed.
