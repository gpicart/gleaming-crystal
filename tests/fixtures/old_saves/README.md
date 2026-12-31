# Old saves (phase 32, PR 4)

Saves written by earlier versions of the cart, kept as that version wrote
them. `tests/polished_old_saves_test.lua` loads each one through today's
load path (decode, migrate, normalize, validate) in every PR's battery, and
`cart/tests/drivers/oldsaves.lua` brings four of them to 2.0 and continues
them in the game (with `OLD_SAVES_CHAIN=1`, six, for the story drivers to
play on from).

## How they were made

For each version, a git worktree at the commit the phase closed on, with
the engine at the version that commit pins (`tools/upstream.sh`), and that
version's own story drivers run from a new game:

    tools/drivers.sh --fresh --jobs 1 cherrygrove violet azalea goldenrod

The drivers' checkpoints (`<segment>-start.save`, written by the cart's
`SaveSerializer` of that version) are the saves. Two are kept per version:
an early one and a late one (below).

| Fixture | Phase | Commit |
| --- | --- | --- |
| `phase11-early`, `phase11-late` | 11 | `4db0fe1f^` |
| `phase16-early`, `phase16-late` | 16 | `7f2845c8^` |
| `phase20-early`, `phase20-late` | 20 | `bfe0e95e` |
| `phase24-early`, `phase24-late` | 24 | `3da3ab26` |
| `phase27-early`, `phase27-late` | 27 | `326dfbf` |
| `phase30-early`, `phase30-late` | 30 | `528b283` |

`-early` is `azalea-start` (one badge, after Falkner), `-late` is
`goldenrod-end` (three badges, after Whitney). Those four drivers are the
ones every version since phase 11 has and can run from a new game in a few
minutes, so the late saves hold that version's state of the story and its
always-on systems (options, DexNav, the Day Care, the Polished bag), not
the late extras (the house, the cup, the facilities): those need a save
deep in the game that no old version's own drivers write from a new game.

## Phase 32's deep saves (phase 33, PR 3)

Four saves from phase 32's long run (`tools/longrun.sh --fresh`, main
`57dcdd7`, 2026-11-12), taken from the zip it packed for the PC
(`longrun-saves.zip` among phase 32's files, kept outside the repository). The zip's slot files
are the long run's checkpoints, written by the same `SaveSerializer`, so
they are copied as they are.

| Fixture | The long run's save | Where it is |
| --- | --- | --- |
| `phase32-house` | `10-mahogany` | the house bought, six badges |
| `phase32-league` | `16-league` | before the League, eight badges |
| `phase32-red` | `26-silver` | before Oak, Kukui and Red, sixteen badges |
| `phase32-extras` | `37-heist` | the extras' last: the facilities, the cup, the finale |

`oldsaves.lua` continues `phase32-extras` and reads what only a deep save
fills: COMPLETION's rows (sixteen badges and more) and the cup's record.

Without a cache, the unit test's sanity check no longer counts the bag's
pockets (`checks.lua`): with no item data every id counted as ITEM, and the
deep saves' TMs and key items overfilled it. The drivers, which have the
game's items, still count them.
