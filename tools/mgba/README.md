# mGBA remote: compare against the real ROM

A small harness to drive Polished Crystal 3.2.3 in mGBA from Python, frame by
frame, so the cart's behaviour can be checked against the ROM instead of
against our reading of the disassembly. I wrote it for my own Gen 2 work
and brought it here; nothing in it depends on another engine.

Nothing from the ROM is committed: the ROM, the `.sym`, savestates and
screenshots live in a work directory outside the repository.

## Pieces

| File | What it does |
| --- | --- |
| `remote.lua` | mGBA script: a TCP server on 127.0.0.1 that runs in lockstep (the game only advances when asked). Commands are listed at its top. |
| `start_mgba.ps1` | Windows: starts mGBA muted with the ROM, loads `remote.lua` through UI Automation and minimizes it. |
| `emu.py` | Python client: frames, keys, WRAM/HRAM by symbol from the `.sym`, bus writes, registers, `farcall`, screenshots, savestates. |
| `rom.py` | Polished helpers: the screen as text (tilemap through the 3.2.3 charmap), `warp`, map constants, `run_script` / `callasm` to enter the game's code through a script. |
| `battle.py` | Builds a party mon and gets into a wild battle's menu. |
| `lose_battle.py` | Loses a `BATTLETYPE_CANLOSE` battle (Silver in Cherrygrove, Lyra in the lab, ...) and prints what the ROM says and does. |

## Setup

- mGBA 0.10.5 or later (scripting).
- A work directory, by default `~/Documents/Github/polished-emulador/work`
  (override the base with `MGBA_WORK_DIR`), holding
  `polishedcrystal-3.2.3.gbc`, `polishedcrystal-3.2.3.sym` and the savestates
  the scripts load (`s_overworld.ss0`: any save standing on the overworld).
- The 3.2.3 disassembly (Rangi42/polishedcrystal, tag v3.2.3), by default
  `~/Documents/Github/polishedcrystal-3.2.3` (override with `POLISHED_SRC`).
- `MGBA_REMOTE_PORT` changes the port (7790).

On Windows: `powershell -File tools/mgba/start_mgba.ps1`, then for example
`python tools/mgba/lose_battle.py silver`. Elsewhere, open the ROM in mGBA,
load `remote.lua` from Tools > Scripting, and run the Python side the same way.

## Notes

- Setting the program counter by hand runs garbage in mGBA: enter routines
  through `run_script` or `callasm`.
- Don't minimize mGBA before `remote.lua` is loaded: the script window has to be
  open for UI Automation to reach it.
- About 6,000 frames per second in lockstep on my PC, so whole scripted
  scenes run in seconds.
