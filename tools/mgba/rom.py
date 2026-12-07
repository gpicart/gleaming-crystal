"""Helpers on top of Emu for Polished Crystal 3.2.3: the screen as text, warps, scripts."""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu import Emu, WORK

# The 3.2.3 disassembly (Rangi42/polishedcrystal at tag v3.2.3): the charmap and
# the map constants come from it.
PC = os.environ.get("POLISHED_SRC") or os.path.expanduser(os.path.join("~", "Documents", "Github", "polishedcrystal-3.2.3"))
_cm = {}
with open(os.path.join(PC, "constants", "charmap.asm"), encoding="utf-8") as f:
    for line in f:
        m = re.search(r'(?:charmap|ctxtmap)\s+"([^"]+)",\s*\$([0-9a-fA-F]{2})', line)
        if m:
            v = int(m.group(2), 16)
            s = m.group(1)
            if v not in _cm or len(s) < len(_cm[v]):
                _cm[v] = s


def decode(b):
    out = []
    for c in b:
        if c == 0x7F:
            out.append(" ")
            continue
        s = _cm.get(c)
        if s is None or (s.startswith("<") and c >= 0x60):
            out.append(".")
        else:
            out.append(s if len(s) <= 2 else ".")
    return "".join(out)


class Rom(Emu):
    def screen(self):
        raw = self.read("wTilemap", 360)
        return [decode(raw[i:i + 20]) for i in range(0, 360, 20)]

    def show(self, tag=""):
        print("--- " + tag)
        for l in self.screen():
            if l.strip():
                print("|" + l)
        sys.stdout.flush()

    def mapid(self):
        return self.u8("wMapGroup"), self.u8("wMapNumber"), self.u8("wXCoord"), self.u8("wYCoord")

    def warp(self, group, number, x, y):
        self.write("wMapGroup", [group, number, y, x])
        self.write("wDefaultSpawnpoint", [0xFF])
        self.write("hMapEntryMethod", [0xF1])
        self.write("wMapStatus", [1])
        return self.frames(90)

    def snap(self, tag):
        p = os.path.join(WORK, "shots", tag + ".png")
        self.shot(p)
        return p


MAPS = {}
_group = 0
with open(os.path.join(PC, "constants", "map_constants.asm"), encoding="utf-8") as f:
    n = 0
    for line in f:
        if line.startswith("\tnewgroup"):
            _group += 1
            n = 0
        m = re.match(r"\tmap_const\s+(\w+)", line)
        if m:
            n += 1
            MAPS[m.group(1)] = (_group, n)


def _run_script(self, code, stub=0xC800, maxframes=600, wait=True):
    """Runs script bytes from WRAM0, like CallScript (with the game on the map)."""
    self.writebus(stub, code)
    bank = "hScriptBank" if "hScriptBank" in self.sym else "wScriptBank"
    pos = "hScriptPos" if "hScriptPos" in self.sym else "wScriptPos"
    self.write(bank, [1])
    self.write(pos, [stub & 255, stub >> 8])
    self.write("wScriptRunning", [0xFF])
    self.write("wScriptMode", [1])
    if not wait:
        return 0
    for i in range(maxframes):
        self.frames(1)
        if i > 0 and self.u8("wScriptRunning") == 0:
            return i
    raise RuntimeError("script never finished")


def _callasm(self, name, **kw):
    bank, addr = self.sym[name]
    return self.run_script(bytes([0x0E, bank, addr & 255, addr >> 8, 0x8F]), **kw)


Rom.run_script = _run_script
Rom.callasm = _callasm
