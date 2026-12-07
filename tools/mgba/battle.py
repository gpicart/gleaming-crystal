"""Puts the ROM in a wild battle's menu and saves the state (s_battle.ss0)."""
from rom import *


def party_mon(species, level, moves, hp=300):
    """A 48-byte party struct with the given species, level, moves and HP (fixed DVs, 16 PP each)."""
    b = bytearray(48)
    b[0] = species & 255
    b[2:6] = bytes((list(moves) + [0, 0, 0, 0])[:4])
    b[7] = 1
    b[17:20] = b"\x88\x88\x88"
    b[21] = 1
    b[22:26] = b"\x10\x10\x10\x10"
    b[26] = 100
    b[31] = level
    b[34] = hp >> 8
    b[35] = hp & 255
    b[36] = hp >> 8
    b[37] = hp & 255
    for i in range(38, 48, 2):
        b[i] = 0
        b[i + 1] = 100
    return b


def to_battle(e, species=143, level=50, wild=143, wild_level=50, moves=(33, 0, 0, 0)):
    e.load(os.path.join(WORK, "s_overworld.ss0"))
    e.frames(5)
    e.write("wPartyCount", [1, species & 255, 0xFF])
    mon = party_mon(species, level, moves)
    mon[6:8] = e.read("wPlayerID", 2)  # otherwise it is traded and does not obey
    e.write("wPartyMons", mon)
    # loadwildmon species, form, level / startbattle / reloadmapafterbattle / end
    e.run_script(bytes([0x5C, wild & 255, 1, wild_level, 0x5E, 0x5F, 0x8F]), wait=False)
    for i in range(400):
        e.hold("", 6)
        txt = " ".join(e.screen()[12:]).upper()
        if "FIGHT" in txt:
            return True
        if i % 6 == 5:
            e.press("A", 3, 3)
    e.show("no menu")
    return False


if __name__ == "__main__":
    e = Rom()
    print(to_battle(e))
    e.show("menu")
    e.snap("battle_menu")
    e.save(os.path.join(WORK, "s_battle.ss0"))
    e.press("A", 4, 30)
    e.show("moves")
    e.cmd("QUIT")
