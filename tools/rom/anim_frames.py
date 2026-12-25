# Plays Polished's battle animations in the player's own ROM, headless in
# PyBoy (pip install pyboy), and writes the animation state of every frame,
# for tools/anim_compare.lua (Polished's anims plan, PR 1:
# docs/dev/polished-anims-plan.md, "The work").
#
#   python3 tools/rom/anim_frames.py ROM SYM OUT.json [IDS] [PARAMS]
#
# IDS is a comma list of animation ids (decimal or 0x..), a range "1-255", or
# "all" (default): every move row 1..$ff and every ANIM_* row from $100 to
# NUM_BATTLE_ANIMS.  Each id is played once per hBattleTurn and once per
# wBattleAnimParam in PARAMS (a comma list, default "0"): the param is what
# a script's anim_jumpif tests (Solar Beam's charge turn, Curse's Ghost
# version, a multi-hit's hit number).  The entries are keyed "id/turn/param".
#
# How one animation is started: a new game's save (walk_cells.py's) is put
# in a wild battle, run until the battle menu (BattleMenu), and saved.  For
# each id that state is loaded, wFXAnimIDLo/Hi, hBattleTurn,
# wBattleAnimParam, wNumHits and wChangedStat are set, and the CPU is sent to
# a stub in WRAM that does `farcall PlayBattleAnim` and then spins.  A hook
# on RunBattleAnimScript.done records one entry per pass of the frame loop
# (command, BG effects, objects), which is exactly one step() of the engine's
# AnimRunner.
#
# Each frame records: the ten object structs (24 bytes each), the five BG
# effect structs, wShadowOAM, wBGP/wOBP0/wOBP1, hSCX/hSCY and the animation
# flags.  The output is ROM-derived: it stays outside the repository.
import json
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mgba"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pyboy_emu import PyBoyEmu  # noqa: E402
import walk_cells, exp_parity  # noqa: E402

STUB = "wLinkOTMailMetadata"  # 82 bytes of WRAM0 only a link trade uses
NUM_STRUCTS, STRUCT_LEN = 10, 0x18
NUM_BG, BG_LEN = 5, 4
MAX_FRAMES = 3000
NUM_BATTLE_ANIMS = 0x11A  # constants/move_constants.asm at v3.3.0


def to_battle_menu(e, state):
    if os.path.exists(state):
        e.load(state)
        return
    walk_cells.new_game(e, e.cache)
    e.load(e.cache)
    e.frames(10)
    e.write("wPartyCount", [1, 143, 0xFF])
    e.write("wPartyMons", exp_parity.party_mon(e, 143, 50, 0, False))
    # loadwildmon SNORLAX, 0, 50 / startbattle / reloadmapafterbattle / end
    exp_parity.run_script(e, bytes([0x5C, 143, 0, 50, 0x5E, 0x5F, 0x8F]), e.sym[STUB][1])
    hit = {"menu": False}
    bank, addr = e.sym["BattleMenu"]
    e.pb.hook_register(bank, addr, lambda ctx: ctx.update(menu=True), hit)
    for i in range(3000):
        e.frames(4)
        if hit["menu"]:
            break
        if i % 20 == 19:
            e.press("A", 3, 3)
    e.pb.hook_deregister(bank, addr)
    if not hit["menu"]:
        raise SystemExit("the battle menu never came up")
    e.frames(30)
    e.save(state)


def play(e, state, anim_id, turn, param=0):
    e.load(state)
    e.write("wFXAnimIDLo", [anim_id & 0xFF])
    e.write("wFXAnimIDHi", [anim_id >> 8])
    e.write("hBattleTurn", [turn])
    e.write("wBattleAnimParam", [param])
    e.write("wNumHits", [0])
    e.write("wChangedStat", [0])
    bank, addr = e.sym["PlayBattleAnim"]
    # nop (a halted CPU wakes one byte past PC) / rst FarCall / dwb PlayBattleAnim, BANK(PlayBattleAnim) /
    # ld a, 1 / ld [stub + $10], a / jr @  (the byte says it returned)
    stub = e.sym[STUB][1]
    flag = stub + 0x10
    e.writebus(flag, b"\x00")
    e.writebus(stub, bytes([0x00, 0xD7, addr & 0xFF, addr >> 8, bank,
                            0x3E, 0x01, 0xEA, flag & 0xFF, flag >> 8, 0x18, 0xFE]))
    # VBlank crashes the game on code that runs from RAM (ERR_EXECUTING_RAM),
    # except while it is already reporting a crash.
    e.write("hCrashCode", [1])
    frames = []

    def snap(_):
        frames.append({
            "s": e.read("wActiveAnimObjects", NUM_STRUCTS * STRUCT_LEN).hex(),
            "b": e.read("wActiveBGEffects", NUM_BG * BG_LEN).hex(),
            "o": e.read("wShadowOAM", 160).hex(),
            "p": e.read("wBGP", 3).hex(),
            "c": e.read("hSCX", 2).hex(),
            "f": e.read("wBattleAnimFlags", 1).hex(),
        })

    dbank, daddr = e.sym["RunBattleAnimScript.done"]
    e.pb.hook_register(dbank, daddr, snap, None)
    e.pb.register_file.PC = stub
    done = False
    for _ in range(MAX_FRAMES):
        e.pb.tick()
        if e.pb.memory[flag] == 1:
            done = True
            break
    e.pb.hook_deregister(dbank, daddr)
    return frames, done


def parse_ids(text):
    if text in ("", "all"):
        return list(range(1, 0x100)) + list(range(0x100, NUM_BATTLE_ANIMS + 1))
    out = []
    for part in text.split(","):
        if "-" in part:
            a, b = part.split("-")
            out.extend(range(int(a, 0), int(b, 0) + 1))
        else:
            out.append(int(part, 0))
    return out


def main():
    rom, sym, out = sys.argv[1:4]
    ids = parse_ids(sys.argv[4] if len(sys.argv) > 4 else "all")
    params = [int(p, 0) for p in (sys.argv[5] if len(sys.argv) > 5 else "0").split(",")]
    work = os.environ.get("WORK", "/tmp")
    e = PyBoyEmu(rom, sym)
    e.cache = os.path.join(work, "walk_cells_newgame.state")
    state = os.path.join(work, "anim_frames_battle.state")
    to_battle_menu(e, state)
    result = {"ids": {}}
    for n, anim_id in enumerate(ids):
        for param in params:
            for turn in (0, 1):
                frames, done = play(e, state, anim_id, turn, param)
                result["ids"]["%d/%d/%d" % (anim_id, turn, param)] = {"done": done, "frames": frames}
        if n % 20 == 19:
            print("%d/%d" % (n + 1, len(ids)), file=sys.stderr)
    with open(out, "w") as f:
        json.dump(result, f)
    print("wrote %s: %d animations" % (out, len(result["ids"])))


if __name__ == "__main__":
    main()
