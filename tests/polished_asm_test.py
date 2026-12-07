#!/usr/bin/env python3
"""ROM-free tests for tools/polished_asm.py, the RGBDS constants interpreter
tools/make_polished_manifest.py runs over polishedcrystal.

Every snippet here is written for the test (no Polished source): the point is
the RGBDS semantics the generator leans on -- macros with arguments,
const_def blocks, if/elif/else, interpolation, charmaps, rsreset.
"""

import os
import sys
import tempfile
from pathlib import Path
from unittest import TestCase, main

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import polished_asm  # noqa: E402

CONST_MACROS = """
MACRO const_def
	if _NARG >= 1
		def const_value = \\1
	else
		def const_value = 0
	endc
	if _NARG >= 2
		def const_inc = \\2
	else
		def const_inc = 1
	endc
ENDM

MACRO const
	DEF \\1 EQU const_value
	redef const_value += const_inc
ENDM

MACRO const_skip
	if _NARG >= 1
		redef const_value += const_inc * (\\1)
	else
		redef const_value += const_inc
	endc
ENDM

MACRO const_next
	def const_value = \\1
ENDM
"""


def run(source, defines=()):
    root = tempfile.mkdtemp()
    with open(os.path.join(root, "const.asm"), "w", encoding="utf-8") as f:
        f.write(CONST_MACROS)
    with open(os.path.join(root, "includes.asm"), "w", encoding="utf-8") as f:
        f.write('INCLUDE "const.asm"\n' + source)
    return polished_asm.run_constants(root, defines)


class Expressions(TestCase):
    def test_numbers_and_precedence(self):
        asm = run("""
DEF A EQU $10 + %101 * 2
DEF B EQU 1 << 4 | 3
DEF C EQU HIGH($1234) + LOW($1234)
DEF D EQU (7 - 9) / 2
DEF E EQU 10 % 4
""")
        self.assertEqual(asm.symbols["A"], 0x10 + 10)
        # In RGBDS `|` binds tighter than `+` but looser than `<<`.
        self.assertEqual(asm.symbols["B"], 19)
        self.assertEqual(asm.symbols["C"], 0x12 + 0x34)
        self.assertEqual(asm.symbols["D"], -1)
        self.assertEqual(asm.symbols["E"], 2)

    def test_unknown_names_leave_the_symbol_undefined(self):
        asm = run("DEF X EQU BANK(SomeLabel)\nDEF Y EQU 3\n")
        self.assertNotIn("X", asm.symbols)
        self.assertEqual(asm.symbols["Y"], 3)


class ConstBlocks(TestCase):
    def test_const_block_with_holes(self):
        asm = run("""
	const_def 1
	const FIRST
	const SECOND
	const_skip
	const FOURTH
	const_next $10
	const SIXTEENTH
DEF NUM_THINGS EQU const_value - 1
	const_def
	const OTHER
""")
        block = asm.const_block("includes.asm", "SECOND")
        self.assertEqual(block[:5], [None, "FIRST", "SECOND", None, "FOURTH"])
        self.assertEqual(block[16], "SIXTEENTH")
        self.assertEqual(asm.symbols["NUM_THINGS"], 16)
        self.assertEqual(asm.const_block("includes.asm", "OTHER"), ["OTHER"])

    def test_macro_arguments_narg_and_unique_labels(self):
        asm = run("""
MACRO pair
	DEF \\1_A EQU \\2
	if _NARG == 3
		DEF \\1_B EQU \\3
	elif _NARG == 2
		DEF \\1_B EQU 0
	else
		fail "no"
	endc
ENDM
	pair ONE, 4, 5
	pair TWO, 6
""")
        self.assertEqual(asm.symbols["ONE_B"], 5)
        self.assertEqual(asm.symbols["TWO_A"], 6)
        self.assertEqual(asm.symbols["TWO_B"], 0)

    def test_defines_pick_if_def_branches(self):
        source = """
if DEF(FAITHFUL)
DEF MODE EQU 1
else
DEF MODE EQU 2
endc
"""
        self.assertEqual(run(source).symbols["MODE"], 2)
        self.assertEqual(run(source, ("FAITHFUL",)).symbols["MODE"], 1)


class Text(TestCase):
    def test_interpolation_and_equs(self):
        asm = run("""
DEF x = 10
DEF name_{02X:x} EQU 3
DEF label EQUS "const_def 5"
	label
	const AT_FIVE
""")
        self.assertEqual(asm.symbols["name_0A"], 3)
        self.assertEqual(asm.symbols["AT_FIVE"], 5)

    def test_charmaps(self):
        asm = run("""
	newcharmap base
	charmap "A", $80
	charmap "<END>", $50
	newcharmap more, base
	charmap "th", $0b
	setcharmap base
DEF CHAR EQU "A"
""")
        self.assertEqual(asm.charmaps["more"], {"A": [0x80], "<END>": [0x50], "th": [0x0b]})
        self.assertNotIn("th", asm.charmaps["base"])
        self.assertEqual(asm.symbols["CHAR"], 0x80)

    def test_rs_structs(self):
        asm = run("""
rsreset
DEF FIELD_A rb
DEF FIELD_B rw
DEF FIELD_C rb 3
DEF STRUCT_LENGTH EQU _RS
""")
        self.assertEqual([asm.symbols[n] for n in ("FIELD_A", "FIELD_B", "FIELD_C")], [0, 1, 3])
        self.assertEqual(asm.symbols["STRUCT_LENGTH"], 6)

    def test_format_value(self):
        self.assertEqual(polished_asm.format_value("02X", 10), "0A")
        self.assertEqual(polished_asm.format_value("#x", 255), "$ff")
        self.assertEqual(polished_asm.format_value("d", -3), "-3")


if __name__ == "__main__":
    main()
