"""A drop-in for emu.py's Emu that runs the ROM headless in PyBoy (pip install pyboy).

The same methods as the mGBA remote client (frames, hold, press, read, write,
writebus, u8, shot, save, load), so rom.py's Rom helpers run on it unchanged:

    import pyboy_emu, rom
    e = pyboy_emu.make_rom("polishedcrystal-3.2.3.gbc", "polishedcrystal-3.2.3.sym")

The ROM and the .sym stay outside the repository.  About 1650 frames a second.
"""
import re

KEYS = {"A": "a", "B": "b", "SELECT": "select", "START": "start",
        "RIGHT": "right", "LEFT": "left", "UP": "up", "DOWN": "down"}


class PyBoyEmu:
    def __init__(self, rom_path, sym_path):
        from pyboy import PyBoy
        self.pb = PyBoy(rom_path, window="null", cgb=True, sound_emulated=False)
        self.pb.set_emulation_speed(0)
        self.sym = {}
        with open(sym_path) as f:
            for line in f:
                m = re.match(r"([0-9a-f]{2}):([0-9a-f]{4}) (\S+)", line)
                if m:
                    self.sym[m.group(3)] = (int(m.group(1), 16), int(m.group(2), 16))
        self.held = set()

    def frames(self, n=1):
        for _ in range(n):
            self.pb.tick()
        return "ok"

    def hold(self, keys, n):
        want = {KEYS[k] for k in keys.split("+") if k}
        for k in self.held - want:
            self.pb.button_release(k)
        for k in want - self.held:
            self.pb.button_press(k)
        self.held = want
        return self.frames(n)

    def press(self, keys, held=6, after=14):
        self.hold(keys, held)
        self.hold("", after)

    def addr(self, name, delta=0):
        bank, a = self.sym[name]
        return bank, a + delta

    def _get(self, bank, a):
        if 0xD000 <= a < 0xE000:
            return self.pb.memory[max(bank, 1), a]
        return self.pb.memory[a]

    def _set(self, bank, a, v):
        if 0xD000 <= a < 0xE000:
            self.pb.memory[max(bank, 1), a] = v
        else:
            self.pb.memory[a] = v

    def read(self, name, n=1, delta=0):
        bank, a = self.addr(name, delta)
        return bytes(self._get(bank, a + i) for i in range(n))

    def write(self, name, data, delta=0):
        bank, a = self.addr(name, delta)
        for i, v in enumerate(bytes(data)):
            self._set(bank, a + i, v)
        return "ok"

    def u8(self, name, delta=0):
        return self.read(name, 1, delta)[0]

    def writebus(self, addr, data):
        for i, v in enumerate(bytes(data)):
            self.pb.memory[addr + i] = v
        return "ok"

    def shot(self, path):
        self.pb.screen.image.convert("RGB").save(path)
        return path

    def save(self, path):
        with open(path, "wb") as f:
            self.pb.save_state(f)

    def load(self, path):
        with open(path, "rb") as f:
            self.pb.load_state(f)


def make_rom(rom_path, sym_path):
    """rom.py's Rom (screen, warp, run_script, callasm) over PyBoy."""
    import rom
    cls = type("PyBoyRom", (PyBoyEmu,), {k: v for k, v in vars(rom.Rom).items() if not k.startswith("__")})
    return cls(rom_path, sym_path)
