# Runs Polished's VaryColorsByDVs on the player's own ROM, headless in PyBoy
# (pip install pyboy), for random colours and DVs, and prints one line per
# case: the two RGB555 colours in, the DV bytes, the species, the shiny
# byte, and the two colours out.  cart/tests/... compares the cart's
# VaryColors.vary against these lines (tests/polished_cart_vary_test.lua
# carries a few of them).
#
#   python3 tools/rom/vary_colors.py polishedcrystal-3.2.3.gbc [count]
#
# Addresses are Polished Crystal 3.2.3's (polishedcrystal-3.2.3.sym): the
# routine at 02:7a3e, wColorVary* in WRAM bank 5, wInitialOptions at cff6
# (bit 2 is COLOR_VARY_OPT).  The colours sit at c000; the routine is
# entered with a return address on the stack that a hook catches.
import sys, io, random
from pyboy import PyBoy
ROM = sys.argv[1]
COUNT = int(sys.argv[2]) if len(sys.argv) > 2 else 12
pb = PyBoy(ROM, window="null", cgb=True, sound_emulated=False)
pb.set_emulation_speed(0)
for _ in range(1500): pb.tick()
base = io.BytesIO(); pb.save_state(base)
RET = 0x0150
SMEARGLE = 235

def run(c1, c2, dvs, species, shiny):
    base.seek(0); pb.load_state(base)
    for i, w in enumerate((c1, c2)):
        pb.memory[0xc000 + i * 2] = w & 255; pb.memory[0xc001 + i * 2] = w >> 8
    pb.memory[0xcff6] = pb.memory[0xcff6] | 4
    for i, b in enumerate(dvs): pb.memory[5, 0xde95 + i] = b
    pb.memory[5, 0xde98] = species; pb.memory[5, 0xde99] = 0; pb.memory[5, 0xde9a] = shiny
    out = {}
    def done(ctx): out["done"] = True
    pb.hook_register(0, RET, done, None)
    pb.memory[0x2000] = 2; pb.memory[0xff87] = 2
    rf = pb.register_file
    sp = 0xdff0
    pb.memory[sp] = RET & 255; pb.memory[sp + 1] = RET >> 8
    rf.SP = sp; rf.PC = 0x7a3e; rf.HL = 0xc000
    for _ in range(30):
        pb.tick()
        if out: break
    pb.hook_deregister(0, RET)
    w = [pb.memory[0xc000 + i * 2] | pb.memory[0xc001 + i * 2] << 8 for i in range(2)]
    return w

rng = random.Random(7)
cases = [(0x7fff & rng.getrandbits(15), 0x7fff & rng.getrandbits(15),
          [rng.getrandbits(8) for _ in range(3)], 1, 0) for _ in range(COUNT)]
cases += [(0x0000, 0x7fff, [0x28, 0x82, 0x2f], 1, 0), (0x0421, 0x7bde, [0x82, 0x28, 0xf2], 1, 0),
          (0x1234, 0x4321, [0x5a, 0xa5, 0x3c], SMEARGLE, 0), (0x1234, 0x4321, [0x5a, 0xa7, 0x3c], SMEARGLE, 0x20)]
for c1, c2, dvs, species, shiny in cases:
    o1, o2 = run(c1, c2, dvs, species, shiny)
    print("%04x %04x %02x%02x%02x %d %02x -> %04x %04x" % (c1, c2, dvs[0], dvs[1], dvs[2], species, shiny, o1, o2))
