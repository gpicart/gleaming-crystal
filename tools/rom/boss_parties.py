# The bosses' parties as the player's own ROM builds them, headless in
# PyBoy (pip install pyboy), for cart/tests/drivers/bossparity.lua (phase 33,
# PR 2: docs/dev/phase33.md, "The bosses against the ROM").
#
#   python3 tools/rom/boss_parties.py polishedcrystal-3.2.3.gbc polishedcrystal-3.2.3.sym PAIRS [BADGES]
#
# PAIRS is bossparity.lua's BOSSPARITY_DUMP list ("NAME class member" per
# line).  For each pair, from a new game's save (walk_cells.py's), the
# script loadtrainer class, member / startbattle runs, and once the battle
# is on, wOTPartyCount and each wOTPartyMon's species (with the form byte's
# extended-species bit: the byte plus 255, the cart's index) and level are
# read.  BADGES "all" sets the sixteen badges first (wJohtoBadges,
# wKantoBadges), to see whether a party follows them.  Prints the Lua table tests/fixtures/boss_parties_rom.lua holds.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mgba"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pyboy_emu import PyBoyEmu
import walk_cells, exp_parity

MON = 48          # a party struct
FORM = 0x15       # MON_FORM; EXTSPECIES_MASK $20 is the species' ninth bit
LEVEL = 0x1F


def party(e, cls, member, badges):
    e.load(e.cache)
    e.frames(10)
    if badges == "all":
        e.write("wJohtoBadges", [0xFF])
        e.write("wKantoBadges", [0xFF])
    e.write("wPartyCount", [1, 143, 0xFF])
    e.write("wPartyMons", exp_parity.party_mon(e, 143, 50, 0, False))
    exp_parity.run_script(e, bytes([0x5D, cls, member, 0x5E, 0x5F, 0x8F]))
    for _ in range(600):
        e.frames(4)
        if e.u8("wBattleMode") and e.u8("wOTPartyCount"):
            e.frames(30)
            break
    out = []
    for i in range(e.u8("wOTPartyCount")):
        sp = e.u8("wOTPartyMon1", MON * i)
        ext = e.u8("wOTPartyMon1", MON * i + FORM) & 0x20
        # An extended species is the byte after 255 ($100 is no species): the
        # cart's index for it (Gliscor's byte 19 is the cart's 274).
        out.append((sp + (255 if ext else 0), e.u8("wOTPartyMon1", MON * i + LEVEL)))
    return out


def main():
    rom, sym, pairs = sys.argv[1:4]
    badges = sys.argv[4] if len(sys.argv) > 4 else "none"
    e = PyBoyEmu(rom, sym)
    e.cache = os.path.join(os.environ.get("WORK", "/tmp"), "walk_cells_newgame.state")
    walk_cells.new_game(e, e.cache)
    print("-- Read from Polished Crystal 3.2.3 by tools/rom/boss_parties.py (phase 33, PR 2),")
    print("-- badges: %s.  Per party: the class and member loadtrainer takes, and each" % badges)
    print("-- mon's species index (an extended species is its byte plus 255) and level.")
    print("return {")
    for line in open(pairs):
        name, cls, member = line.split()
        mons = party(e, int(cls), int(member), badges)
        print('  { name = "%s", class = %s, member = %s, party = { %s } },' % (
            name, cls, member, ", ".join("{ species = %d, level = %d }" % m for m in mons)))
        sys.stdout.flush()
    print("}")


if __name__ == "__main__":
    main()
