#!/usr/bin/env python3
"""Writes the numbers of cart/runtime/Addresses.lua from Polished Crystal's .sym.

The cart answers some of the ROM's routines (`callasm`) and some of its RAM
bytes (`readmem`, `writemem`).  Addresses.lua names each by its label; this
puts the address of the version the cart plays next to the name, so a new
version is one run and no label is looked up by hand:

  tools/rom_addresses.py --symbols polishedcrystal-3.3.0.sym
  tools/rom_addresses.py --symbols polishedcrystal-3.3.0.sym --check

To add an address, write its row with any number (`wNewByte = 0x0,`) and run
it.  A label that ends in `.thisasm` is an unnamed `callthisasm` block, whose
real name ends in a number that every build changes: it matches without it.
"""
import argparse
import os
import re
import sys

TABLE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                     "cart", "runtime", "Addresses.lua")
ROW = re.compile(r'^(\s+)(?:\["([\w.]+)"\]|(\w+)) = 0x[0-9a-fA-F]+,(.*)$')
UNNAMED = re.compile(r"(\.thisasm)_u\d+$")
RAM_START = 0xC000


def read_symbols(path):
    """{label: number}: a RAM label's address, a ROM label's bank * 0x10000 + address."""
    symbols = {}
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            match = re.match(r"^([0-9a-fA-F]+):([0-9a-fA-F]+) (\S+)", line)
            if not match:
                continue
            bank, address, label = int(match[1], 16), int(match[2], 16), match[3]
            number = address if address >= RAM_START else bank * 0x10000 + address
            symbols[UNNAMED.sub(r"\1", label)] = number
    return symbols


def rewrite(text, symbols):
    """The table with each row's number from `symbols`, and the labels not there."""
    missing, out = [], []
    for line in text.split("\n"):
        match = ROW.match(line)
        if match:
            indent, quoted, plain, rest = match.groups()
            label = quoted or plain
            if label in symbols:
                number = symbols[label]
                digits = 4 if number >= RAM_START and number < 0x10000 else 6
                key = '["%s"]' % label if quoted else label
                line = "%s%s = 0x%0*x,%s" % (indent, key, digits, number, rest)
            else:
                missing.append(label)
        out.append(line)
    return "\n".join(out), missing


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--symbols", required=True, help="the version's .sym file")
    parser.add_argument("--table", default=TABLE, help="the table to write")
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a number is off")
    options = parser.parse_args()
    with open(options.table, encoding="utf-8") as handle:
        old = handle.read()
    new, missing = rewrite(old, read_symbols(options.symbols))
    for label in missing:
        print("not in the .sym: %s" % label, file=sys.stderr)
    if missing:
        return 1
    if options.check:
        if new != old:
            print("%s is not this version's" % options.table, file=sys.stderr)
        return int(new != old)
    with open(options.table, "w", encoding="utf-8") as handle:
        handle.write(new)
    return 0


if __name__ == "__main__":
    sys.exit(main())
