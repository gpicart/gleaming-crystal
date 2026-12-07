# The double faint in the ROM (phase 34, PR 2: docs/dev/phase34.md, "The
# double faint"), headless in PyBoy (pip install pyboy).
#
#   python3 tools/rom/double_faint.py polishedcrystal-3.2.3.gbc polishedcrystal-3.2.3.sym
#
# A trainer's last Pokemon and the player's lead go down on the same turn:
# the foe's Tackle knocks out the lead (1 HP, only Growl), and the sandstorm
# at the end of the turn knocks out the foe (1 HP, its types made Normal).
# The party has a second, healthy mon.  The question is whether the forced
# "Which PKMN?" list opens before the battle is won: the line says whether
# the second mon was sent out while the battle was still on (the input
# presses DOWN and A once the lead is down, which picks it from the list),
# and when the foe went down.  A control case gives the foe 300 HP: the
# lead's faint then opens the list.  SHOTS=<dir> saves the screen every 48
# frames after the lead's faint.
#
# Each start is a new game's save (walk_cells.py's), the party written by
# hand, `loadtrainer` (class 32, member 1) and `startbattle` by script, as
# exp_parity.py does; once the battle is on, the HP, the foe's moves and
# types and the weather are written once.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mgba"))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pyboy_emu import PyBoyEmu
import walk_cells
from exp_parity import party_mon, run_script

PIDGEY, SNORLAX = 16, 143
SHOTS = os.environ.get("SHOTS")
TACKLE, GROWL = 33, 45


def case(e, weather, delay, foe_hp=1):
    e.load(e.cache)
    e.frames(delay)
    e.write("wPartyCount", [2, PIDGEY, SNORLAX, 0xFF])
    e.write("wPartyMons", party_mon(e, PIDGEY, 20, 0, False, moves=(GROWL,)), 0)
    e.write("wPartyMons", party_mon(e, SNORLAX, 20, 0, False), 48)
    run_script(e, bytes([0x5D, 32, 1, 0x5E, 0x5F, 0x8F]))  # loadtrainer, startbattle, reloadmapafterbattle, end
    seen, armed, lead_down, sent, won, frames = False, False, None, None, None, 0
    for i in range(4000):
        e.frames(4)
        frames += 4
        if e.u8("wBattleMode"):
            seen = True
            if not armed and e.u8("wEnemyMonHP", 1) > 1 and e.u8("wBattleMonSpecies") == PIDGEY:
                armed = True
                e.write("wOTPartyCount", [1])
                e.write("wEnemyMonHP", [foe_hp >> 8, foe_hp & 255])
                e.write("wBattleMonHP", [0, 1])
                e.write("wEnemyMonMoves", [TACKLE, 0, 0, 0])
                e.write("wEnemyMonType1", [0, 0])
                e.write("wBattleWeather", [weather])
                e.write("wWeatherCount", [5])
            if armed and lead_down is None and e.u8("wBattleMonHP") == 0 and e.u8("wBattleMonHP", 1) == 0:
                lead_down = frames
            if armed and sent is None and e.u8("wBattleMonSpecies") == SNORLAX:
                sent = (frames, e.u8("wEnemyMonHP") * 256 + e.u8("wEnemyMonHP", 1))
            if armed and won is None and e.u8("wEnemyMonHP") == 0 and e.u8("wEnemyMonHP", 1) == 0:
                won = frames
            if won is not None and frames - won > 600:
                break   # the win's lines are on; what follows is not this question's
            if SHOTS and lead_down is not None and (frames - lead_down) % 48 == 0 and frames - lead_down <= 900:
                e.shot(os.path.join(SHOTS, "df-%d-%d-%d.png" % (foe_hp, weather, frames - lead_down)))
            if lead_down is None:
                if i % 8 == 7:
                    e.press("A", 3, 3)
            elif i % 8 == 3:
                e.press("DOWN", 3, 3)
            elif i % 8 == 7:
                e.press("A", 3, 3)
        elif seen:
            break
    return {"armed": armed, "lead_down": lead_down, "sent": sent, "won": won}


def main():
    rom, sym = sys.argv[1:3]
    e = PyBoyEmu(rom, sym)
    e.cache = os.path.join(os.environ.get("WORK", "/tmp"), "walk_cells_newgame.state")
    walk_cells.new_game(e, e.cache)
    weather = int(os.environ.get("WEATHER", "3"))   # Polished's WEATHER_SANDSTORM
    for foe_hp, label in ((1, "the foe at 1 HP (the double faint)"), (300, "the foe at 300 HP (a plain faint)")):
        for delay in (10, 37):
            r = case(e, weather, delay, foe_hp)
            print("%s, delay %d: lead down at frame %s; second mon sent %s; foe down %s" % (
                label, delay, r["lead_down"],
                "at frame %d with the foe at %d HP" % r["sent"] if r["sent"] else "never",
                "at frame %d" % r["won"] if r["won"] else "never"))
            sys.stdout.flush()


if __name__ == "__main__":
    main()
