"""Client for the mGBA remote (remote.lua): memory by symbol, keys, screenshots."""
import os, re, socket

KEYS = {"A": 1, "B": 2, "SELECT": 4, "START": 8, "RIGHT": 16, "LEFT": 32, "UP": 64, "DOWN": 128}
# Outside the repository: the ROM, the .sym, savestates and screenshots (none of
# it is ever committed).  WORK holds polishedcrystal-3.2.3.sym and the states.
BASE = os.environ.get("MGBA_WORK_DIR") or os.path.expanduser(os.path.join("~", "Documents", "Github", "polished-emulador"))
WORK = os.path.join(BASE, "work")


class Emu:
    RST_FARCALL = 0xD7

    def __init__(self, port=None):
        port = port or int(os.environ.get("MGBA_REMOTE_PORT", "7790"))
        self.s = socket.create_connection(("127.0.0.1", port), timeout=120)
        self.f = self.s.makefile("r", newline="\n")
        self.sym = {}
        with open(os.path.join(WORK, "polishedcrystal-3.2.3.sym")) as f:
            for line in f:
                m = re.match(r"([0-9a-f]{2}):([0-9a-f]{4}) (\S+)", line)
                if m:
                    self.sym[m.group(3)] = (int(m.group(1), 16), int(m.group(2), 16))

    def cmd(self, line):
        self.s.sendall((line + "\n").encode())
        return self.f.readline().strip()

    def frames(self, n=1):
        return self.cmd(f"F {n}")

    def hold(self, keys, n):
        mask = 0
        for k in keys.split("+"):
            if k:
                mask |= KEYS[k]
        return self.cmd(f"K {mask} {n}")

    def press(self, keys, held=6, after=14):
        self.hold(keys, held)
        self.hold("", after)

    def _wram_off(self, bank, addr):
        if addr < 0xD000:
            return addr - 0xC000
        return (bank or 1) * 0x1000 + addr - 0xD000

    def addr(self, name, delta=0):
        bank, a = self.sym[name]
        return bank, a + delta

    def read(self, name, n=1, delta=0):
        """n bytes from a WRAM/HRAM symbol."""
        bank, a = self.addr(name, delta)
        if a >= 0xFF80:
            return bytes.fromhex(self.cmd(f"RH {a - 0xFF80} {n}"))
        return bytes.fromhex(self.cmd(f"RW {self._wram_off(bank, a)} {n}"))

    def write(self, name, data, delta=0):
        bank, a = self.addr(name, delta)
        if a >= 0xFF80:
            return self.cmd(f"WH {a - 0xFF80} {bytes(data).hex()}")
        return self.cmd(f"WW {self._wram_off(bank, a)} {bytes(data).hex()}")

    def u8(self, name, delta=0):
        return self.read(name, 1, delta)[0]

    def u16be(self, name, delta=0):
        b = self.read(name, 2, delta)
        return b[0] << 8 | b[1]

    def writebus(self, addr, data):
        return self.cmd(f"WB {addr} {bytes(data).hex()}")

    def reg(self, name, value=None):
        if value is None:
            return int(self.cmd(f"REGR {name}"))
        return self.cmd(f"REG {name} {value}")

    def farcall(self, name, stub=0xC800, maxframes=600, regs=None):
        """Calls a game routine: ld a,bank / ld hl,addr / rst FarCall / jr $.
        Memory is left as the routine leaves it: the caller saves and restores state."""
        bank, addr = self.sym[name]
        done = stub - 1
        code = bytes([self.RST_FARCALL, addr & 255, addr >> 8, bank,
                      0x3E, 0x5A, 0xEA, done & 255, done >> 8, 0x18, 0xFE])
        self.writebus(done, bytes(1) + code)
        for k, v in (regs or {}).items():
            self.reg(k, v)
        self.reg("sp", self.sym["wStack"][1])
        self.reg("pc", stub)
        for i in range(maxframes):
            self.frames(1)
            if self.cmd("RB %d 1" % done) == "5a":
                return i + 1
        raise RuntimeError("farcall never returned: " + name + " pc=%04x" % (self.reg("pc") & 0xffff))

    def shot(self, path):
        return self.cmd("SHOT " + os.path.abspath(path))

    def save(self, path):
        return self.cmd("SAVE " + os.path.abspath(path))

    def load(self, path):
        return self.cmd("LOAD " + os.path.abspath(path))
