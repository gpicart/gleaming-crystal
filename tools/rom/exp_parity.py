# The experience Polished pays in real battles, read from the player's own
# ROM headless in PyBoy (pip install pyboy), for tests/polished_cart_exp_test.lua
# (phase 33, PR 2: docs/dev/phase33.md, "Experience against the ROM").
#
#   python3 tools/rom/exp_parity.py polishedcrystal-3.2.3.gbc polishedcrystal-3.2.3.sym
#
# Each case starts from a new game's save (walk_cells.py's), writes the party
# (species, level, held item, the player's ID or another one), the EXP GAIN
# option, and starts a battle by script: loadwildmon or loadtrainer, then
# startbattle.  Once the battle is on, the foe's HP is set to 1 and the
# participants' mask (one byte per foe at $c51d, SetParticipant's) to the
# case's; A is pressed until the battle is over (FIGHT, the first move).  The
# experience each party mon gained is its experience after minus before.
#
# It prints a Lua table, one row per case: the inputs the cart's
# Experience.amount takes and the ROM's numbers (tests/fixtures/exp_parity_rom.lua).  The ROM and the .sym stay outside the
# repository, and so does the table: it is a local file, ignored by git
# (docs/dev/audit.md).
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mgba"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pyboy_emu import PyBoyEmu
import walk_cells

# Polished 3.2.3's ids (its constants, read from GiveExperiencePoints and
# GetExpShareParticipants in the ROM: cp $93 and cp $78).
LUCKY_EGG, EXP_SHARE = 0x93, 0x78
TACKLE = 33
SPECIES = {"PIDGEY": 16, "PIDGEOTTO": 17, "PIDGEOT": 18, "EKANS": 23, "CHANSEY": 113, "TAUROS": 128,
           "DITTO": 132, "SNORLAX": 143, "SUICUNE": 245, "RATTATA": 19, "SENTRET": 161}
BASE_DATA, BASE_SIZE, BASE_EXP = (0x11, 0x4B18), 0x22, 9   # BaseData; wCurBaseData's size; wBaseExp
PARTICIPANTS = 0xC51D  # ResetParticipants / GetParticipantsNotFainted
NEW_EXP_BIT = 6        # wInitialOptions: GiveExperiencePoints calls GetNewBaseExp on bit 6

# name, mode, party [(species, level, item, traded)], foe (species, level) or
# trainer (class, id), participant mask
CASES = [
    ("old, foe under the party", "old", [("SNORLAX", 20, 0, False)], ("PIDGEY", 5), 1),
    ("old, foe at the party's level", "old", [("SNORLAX", 20, 0, False)], ("PIDGEY", 20), 1),
    ("old, foe over the party", "old", [("SNORLAX", 10, 0, False)], ("PIDGEY", 40), 1),
    ("old, a big base", "old", [("SNORLAX", 30, 0, False)], ("CHANSEY", 30), 1),
    ("old, traded", "old", [("SNORLAX", 20, 0, True)], ("TAUROS", 20), 1),
    ("old, Lucky Egg", "old", [("SNORLAX", 20, LUCKY_EGG, False)], ("TAUROS", 20), 1),
    ("old, traded and Lucky Egg", "old", [("SNORLAX", 20, LUCKY_EGG, True)], ("TAUROS", 20), 1),
    ("old, two participants", "old", [("SNORLAX", 20, 0, False), ("SNORLAX", 20, 0, False)], ("TAUROS", 20), 3),
    ("old, Exp. Share on a bench mon", "old", [("SNORLAX", 20, 0, False), ("SNORLAX", 20, EXP_SHARE, False)], ("TAUROS", 20), 1),
    ("old, Exp. Share on the participant", "old", [("SNORLAX", 20, EXP_SHARE, False), ("SNORLAX", 20, 0, False)], ("TAUROS", 20), 1),
    ("old, two participants and a holder", "old",
     [("SNORLAX", 20, 0, False), ("SNORLAX", 20, 0, False), ("SNORLAX", 20, EXP_SHARE, False)], ("TAUROS", 20), 3),
    ("old, two participants, one holds", "old",
     [("SNORLAX", 20, EXP_SHARE, False), ("SNORLAX", 20, 0, False)], ("TAUROS", 20), 3),
    ("new, foe under the party", "new", [("SNORLAX", 40, 0, False)], ("PIDGEY", 20), 1),
    ("new, foe at the party's level", "new", [("SNORLAX", 40, 0, False)], ("PIDGEY", 40), 1),
    ("new, foe over the party", "new", [("SNORLAX", 20, 0, False)], ("PIDGEY", 40), 1),
    ("new, basic stage", "new", [("SNORLAX", 30, 0, False)], ("EKANS", 30), 1),
    ("new, first stage", "new", [("SNORLAX", 30, 0, False)], ("PIDGEOTTO", 30), 1),
    ("new, second stage", "new", [("SNORLAX", 30, 0, False)], ("PIDGEOT", 30), 1),
    ("new, never evolves", "new", [("SNORLAX", 30, 0, False)], ("TAUROS", 30), 1),
    ("new, no egg species", "new", [("SNORLAX", 30, 0, False)], ("DITTO", 30), 1),
    ("new, a legendary", "new", [("SNORLAX", 50, 0, False)], ("SUICUNE", 40), 1),
    ("new, Chansey's exception", "new", [("SNORLAX", 30, 0, False)], ("CHANSEY", 30), 1),
    ("new, Exp. Share and two participants", "new",
     [("SNORLAX", 30, 0, False), ("SNORLAX", 25, 0, False), ("SNORLAX", 35, EXP_SHARE, False)], ("TAUROS", 30), 3),
    ("old, a trainer", "old", [("SNORLAX", 20, 0, False)], ("trainer", 32, 1), 1),
    ("new, a trainer, traded, Lucky Egg", "new", [("SNORLAX", 20, LUCKY_EGG, True)], ("trainer", 32, 1), 1),
]


def party_mon(e, species, level, item, traded, moves=(TACKLE,)):
    b = bytearray(48)
    b[0] = species
    b[1] = item
    b[2:6] = bytes((list(moves) + [0, 0, 0, 0])[:4])
    pid = e.read("wPlayerID", 2)
    b[6:8] = bytes([pid[0] ^ 0x5A, pid[1] ^ 0xA5]) if traded else pid
    exp = 5 * level ** 3 // 4   # the level's first point on the slow curve (Snorlax's)
    b[8:11] = bytes([exp >> 16 & 255, exp >> 8 & 255, exp & 255])
    b[17:20] = b"\x88\x88\x88"
    b[21] = 1
    b[22:26] = b"\x23\x23\x23\x23"
    b[26] = 100
    b[31] = level
    for i in (34, 36):          # HP and max HP
        b[i], b[i + 1] = 0x03, 0x00
    for i in range(38, 48, 2):  # the stats
        b[i], b[i + 1] = 0x01, 0x00
    return b


def run_script(e, code, stub=0xC800):
    e.writebus(stub, code)
    e.write("hScriptBank", [1])
    e.write("hScriptPos", [stub & 255, stub >> 8])
    e.write("wScriptRunning", [0xFF])
    e.write("wScriptMode", [1])


def exp_of(e, i):
    raw = e.read("wPartyMons", 3, 48 * i + 8)
    return raw[0] << 16 | raw[1] << 8 | raw[2]


def base_exp(e, species):
    bank, a = BASE_DATA
    return e.pb.memory[bank, a + (species - 1) * BASE_SIZE + BASE_EXP]


def base_stats(e, species):
    """HP, Attack, Defense, Speed, Sp. Atk, Sp. Def (GetNewBaseExp sums them)."""
    bank, a = BASE_DATA
    return [e.pb.memory[bank, a + (species - 1) * BASE_SIZE + i] for i in range(6)]


def battle(e, case, delay=10):
    name, mode, party, foe, mask = case
    e.load(e.cache)
    e.frames(delay)
    opts = e.u8("wInitialOptions")
    opts = opts | (1 << NEW_EXP_BIT) if mode == "new" else opts & ~(1 << NEW_EXP_BIT)
    e.write("wInitialOptions", [opts])
    e.write("wPartyCount", [len(party)] + [SPECIES[p[0]] for p in party] + [0xFF])
    for i, (sp, lv, item, traded) in enumerate(party):
        e.write("wPartyMons", party_mon(e, SPECIES[sp], lv, item, traded), 48 * i)
    if foe[0] == "trainer":
        code = bytes([0x5D, foe[1], foe[2], 0x5E, 0x5F, 0x8F])   # loadtrainer, startbattle, reloadmapafterbattle, end
    else:
        code = bytes([0x5C, SPECIES[foe[0]], 1, foe[1], 0x5E, 0x5F, 0x8F])  # loadwildmon species, form, level
    run_script(e, code)
    seen, foes = False, []
    for i in range(3000):
        e.frames(4)
        if e.u8("wBattleMode"):
            if not seen:
                seen = True
            sp, lv = e.u8("wEnemyMonSpecies"), e.u8("wEnemyMonLevel")
            if sp and (not foes or foes[-1] != (sp, lv)) and e.u8("wEnemyMonHP", 1) | e.u8("wEnemyMonHP") > 1:
                foes.append((sp, lv))
            if e.u8("wEnemyMonHP") or e.u8("wEnemyMonHP", 1) > 1:
                e.write("wEnemyMonHP", [0, 1])
            e.writebus(PARTICIPANTS, [mask])
            if foe[0] == "trainer":
                e.write("wOTPartyCount", [1])
        elif seen:
            e.frames(60)   # the battle is over; the experience is paid
            break
        if i % 8 == 7:
            e.press("A", 3, 3)
    gained = [exp_of(e, i) - 5 * p[1] ** 3 // 4 for i, p in enumerate(party)]
    levels = [e.u8("wPartyMons", 48 * i + 31) for i in range(len(party))]
    return gained, levels, foes


def main():
    rom, sym = sys.argv[1:3]
    e = PyBoyEmu(rom, sym)
    e.cache = os.path.join(os.environ.get("WORK", "/tmp"), "walk_cells_newgame.state")
    walk_cells.new_game(e, e.cache)
    names = {v: k for k, v in SPECIES.items()}
    print("-- Measured on Polished Crystal 3.2.3 by tools/rom/exp_parity.py (phase 33, PR 2).")
    print("-- Per battle: the foe, its level, base experience and base stats (BaseData), then per party")
    print("-- mon its level, held item, traded or not, whether it fought, and the experience")
    print("-- the ROM paid it.  tests/polished_cart_exp_test.lua checks the cart against these.")
    print("return {")
    for case in CASES:
        name, mode, party, foe, mask = case
        if os.environ.get("ONLY") and os.environ["ONLY"] not in name:
            continue
        # A wild foe can end the battle itself (Whirlwind): no experience.
        # Another start, a few frames later, rolls other moves.
        for delay in (10, 37, 71, 113):
            gained, levels, foes = battle(e, case, delay)
            if any(gained):
                break
        sp, lv = foes[0] if foes else (0, 0)
        mons = []
        for i, (s, l, item, traded) in enumerate(party):
            item_name = {0: "nil", LUCKY_EGG: '"LUCKY_EGG"', EXP_SHARE: '"EXP_SHARE"'}[item]
            mons.append("{ level = %d, item = %s, traded = %s, participant = %s, gained = %d%s }" % (
                l, item_name, str(traded).lower(), str(bool(mask >> i & 1)).lower(), gained[i],
                "" if levels[i] == l else ", leveled = %d" % levels[i]))
        st = base_stats(e, sp) if sp else [0] * 6
        print('{ name = "%s", mode = "%s", trainer = %s, foe = "%s", foeLevel = %d, baseExp = %d,\n'
              '  baseStats = { hp = %d, attack = %d, defense = %d, speed = %d, specialAttack = %d, specialDefense = %d },\n'
              '  party = { %s } },' % (
            name, mode, str(foe[0] == "trainer").lower(), names.get(sp, sp), lv, base_exp(e, sp) if sp else 0,
            *st, ",\n    ".join(mons)))
        sys.stdout.flush()
    print("}")


if __name__ == "__main__":
    main()
