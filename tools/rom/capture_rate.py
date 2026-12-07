# Runs Polished's GetModifiedCaptureRate on the player's own ROM, headless in
# PyBoy (pip install pyboy), for the cases tests/polished_cart_balls_test.lua
# works by hand, and prints the rate the routine returns and what it left in
# wEnemyMonCatchRate (the Heavy Ball writes into it).
#
#   python3 tools/rom/capture_rate.py polishedcrystal-3.2.3.gbc [heavy2]
#
# The addresses are Polished Crystal 3.2.3's (polishedcrystal-3.2.3.sym): the
# routine at 67:4000, the wEnemyMon* fields in WRAM bank 1.  The routine is
# entered with a return address on the stack that a hook catches.
import sys, io
from pyboy import PyBoy
ROM = sys.argv[1]
pb = PyBoy(ROM, window="null", cgb=True, sound_emulated=False)
pb.set_emulation_speed(0)
for _ in range(1500): pb.tick()
base = io.BytesIO(); pb.save_state(base)

W1 = lambda a, v: pb.memory.__setitem__((1, a), v)
ITEM = dict(POKE_BALL=1, GREAT_BALL=2, ULTRA_BALL=3, MASTER_BALL=4, LEVEL_BALL=6, HEAVY_BALL=11, TIMER_BALL=14, NEST_BALL=15)
STATUS = dict(none=0, sleep=3, poison=1 << 3, burn=1 << 4, freeze=1 << 5, paralyze=1 << 6)
RET = 0x0150  # a ROM0 address the routine's ret lands on (the hook fires there)

def run(ball, species, level, hp, maxhp, rate, status="none", plevel=50, turns=1):
    base.seek(0); pb.load_state(base)
    W1(0xd109, ITEM[ball]); W1(0xd236, 0)  # wCurItem, wBattleType
    for a in (0xd209, 0xd22e, 0xd28b): W1(a, species)
    W1(0xd213, 0); W1(0xd2a0, 0)
    W1(0xd219, level); pb.memory[0xc4b5] = plevel
    W1(0xd21a, STATUS[status])
    W1(0xd21c, hp >> 8); W1(0xd21d, hp & 255)
    W1(0xd21e, maxhp >> 8); W1(0xd21f, maxhp & 255)
    W1(0xd231, rate); W1(0xd26a, turns)
    pb.memory[0xff70] = 1
    out = {}
    def done(ctx):
        if "a" not in out: out["a"] = pb.register_file.A; out["rate"] = pb.memory[1, 0xd231]
    pb.hook_register(0, RET, done, None)
    pb.memory[0x2000] = 0x67; pb.memory[0xff87] = 0x67
    rf = pb.register_file
    sp = 0xdff0
    pb.memory[sp] = RET & 255; pb.memory[sp + 1] = RET >> 8
    rf.SP = sp; rf.PC = 0x4000
    for _ in range(30):
        pb.tick()
        if "a" in out: break
    pb.hook_deregister(0, RET)
    return out.get("a"), out.get("rate")

cases = [
    ("POKE_BALL", 16, 3, 15, 15, 255, "none"),
    ("POKE_BALL", 16, 3, 1, 15, 255, "none"),
    ("POKE_BALL", 16, 3, 15, 15, 255, "sleep"),
    ("POKE_BALL", 16, 3, 15, 15, 255, "paralyze"),
    ("ULTRA_BALL", 143, 30, 300, 300, 25, "none"),
    ("GREAT_BALL", 16, 3, 15, 15, 255, "none"),
    ("POKE_BALL", 16, 3, 255, 255, 1, "none"),
    ("HEAVY_BALL", 16, 3, 15, 15, 255, "none"),
    ("HEAVY_BALL", 143, 30, 300, 300, 25, "none"),
    ("LEVEL_BALL", 16, 9, 15, 15, 45, "none", 40),
    ("NEST_BALL", 16, 35, 15, 15, 45, "none"),
    ("TIMER_BALL", 16, 3, 15, 15, 45, "none", 50, 2),
    ("TIMER_BALL", 16, 3, 15, 15, 45, "none", 50, 11),
]
if len(sys.argv) > 2 and sys.argv[2] == "heavy2":
    cases = [("HEAVY_BALL", 143, 30, 300, 300, 65, "none")]
for c in cases:
    print(c[0], c[1:], "->", run(*c))
