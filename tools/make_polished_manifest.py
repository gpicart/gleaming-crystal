#!/usr/bin/env python3
"""Generate the ROM manifest of Rangi42/polishedcrystal (3.3.0).

Fork phase 1, PR 1 (docs/dev/phase1-plan.md).  Phase 0 ran the Crystal
generator over the Polished tree to see where it broke; this replaces that
probe with a generator of Polished's own.

The manifest is what src/polished/Extractor.lua reads to find its way around
the ROM: constant NAMES in id order, map sizes, charmap rows, the shape of the
script commands and the [bank, address] of every label it reads.  The same
kind of data tools/rom_manifest_crystal.json carries for pokecrystal.  No
table, text or graphic of Polished goes in: those are read out of the
player's own ROM at import time.

The constants come from tools/polished_asm.py, which RUNS the tree's
includes.asm (macros and all) instead of scraping it, because Polished
defines its ids through macros of its own (`trainerclass`, `ext_const`,
`ctxtmap`, `add_tm`...).  Labels come from the build's .sym.

Shape (the keys Crystal's manifest has keep Crystal's names and meaning):

  constants.*Order        id -> name lists; holes are "UNUSED_<id>" strings
                          because the importer's JSON decoder drops nulls
  constants.species       the 9-bit species layout (EGG, forms, ext bit)
  constants.forms         form constant names per species
  constants.items         one id list per item kind (items, key items, TMs...)
  maps / tilesets         per-map group, id, width and height
  charmap                 byte -> text for the default charmap
  fontCharmap             {code, seq} for every byte that prints as a tile
  huffman                 the text decoder's token ranges and table sizes
  textCommands            byte -> text command name ($00 .. NGRAMS_START-1)
  scriptCommands          command id -> {name, size} (operand bytes)
  textLabels              the shared text labels the extractor decodes
  battleAnims             the battle animation tables' id orders, Polished's
                          names (kept out of `constants`, see generate())
  symbols                 label -> [bank, address]

How to get the inputs (outside this repo; neither is committed):
  git clone -b v3.3.0 https://github.com/Rangi42/polishedcrystal
  curl -LO https://github.com/Rangi42/polishedcrystal/releases/download/v3.3.0/polishedcrystal-3.3.0.sym

Usage:
  python3 tools/make_polished_manifest.py \\
      --polished <polishedcrystal checkout> --symbols <polishedcrystal-3.3.0.sym>

It imports gen1recomp's own generator, so run it from a copy in a gen1recomp
checkout's tools/ (with polished_asm.py beside it) and pass --out.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import make_gold_manifest as gold  # noqa: E402
import polished_asm  # noqa: E402
from rom_data import SymbolTable  # noqa: E402

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
POLISHED_SHA1 = "fd653cd1cef00c167c58b61b90bf8944ce02dfa1"
POLISHED_TAG = "v3.3.0"
# polishedcrystal Makefile `crystal` target: no extra -D for the retail build
# (FAITHFUL, HGSS, DEBUG, MONOCHROME, NOIR all come from other goals).
DEFINES = ()

OUT_JSON = os.path.join(REPO_ROOT, "tools", "rom_manifest_polishedcrystal_3_3_0.json")
OUT_REPORT = os.path.join(REPO_ROOT, "docs", "polished", "manifest-report.md")

C = "constants/"


class ManifestError(Exception):
    pass


# ------------------------------------------------------------------ helpers

def named(rows, prefix="UNUSED"):
    """An id-indexed list with its holes named, so JSON keeps the indices."""
    return [name if name else f"{prefix}_{index:02X}" for index, name in enumerate(rows)]


def from_one(rows):
    """Drop row 0 of a `const_def 1` block (the importer lists are 1-based)."""
    if rows and rows[0] is not None:
        raise ManifestError(f"expected an empty row 0, got {rows[0]}")
    return rows[1:]


def expect(cond, message):
    if not cond:
        raise ManifestError(message)


class Source:
    """The polishedcrystal checkout plus its interpreted constants."""

    def __init__(self, root):
        self.root = root
        self.asm = polished_asm.run_constants(root, DEFINES)

    def const(self, name):
        value = self.asm.symbols.get(name)
        expect(isinstance(value, int), f"constant {name} is not defined")
        return value

    def block(self, filename, first, stop=None, macro="const"):
        return self.asm.const_block(C + filename, first, stop=stop, macro=macro)

    def path(self, *parts):
        return os.path.join(self.root, *parts)

    def lines(self, *parts):
        """A source file's lines, comments gone and `if DEF(...)` resolved."""
        return [line.strip() for _, line in gold.read_asm(self.path(*parts), set(DEFINES))]


# ------------------------------------------------------------------ species

def species(src):
    rows = src.block("pokemon_constants.asm", "BULBASAUR")
    num_species = src.const("NUM_SPECIES")
    expect(len(rows) == num_species + 1,
           f"{len(rows) - 1} species rows, NUM_SPECIES says {num_species}")
    order = named(from_one(rows))
    # Row 0 is id 1; id $100 is the hole the 9-bit numbering leaves after EGG.
    expect(order[src.const("EGG") - 1] == "EGG", "EGG is not where it should be")
    layout = {
        "numSpecies": num_species,
        "numPokemon": src.const("NUM_POKEMON"),
        "egg": src.const("EGG"),
        "extSpeciesBit": src.const("MON_EXTSPECIES_F"),
        "extSpeciesMask": src.const("EXTSPECIES_MASK"),
        "formMask": src.const("FORM_MASK"),
        "noForm": src.const("NO_FORM"),
        "plainForm": src.const("PLAIN_FORM"),
        # Tables indexed by "species + variants" run past EGG with one row per
        # (species, form) pair listed in CosmeticSpeciesAndFormTable then
        # VariantSpeciesAndFormTable; the extractor reads those pairs from ROM.
        "firstCosmeticFormIndex": src.const("FIRST_COSMETIC_FORM_MON"),
        "numCosmeticForms": src.const("NUM_COSMETIC_FORMS"),
        "firstVariantFormIndex": src.const("FIRST_VARIANT_FORM_MON"),
        "numVariantForms": src.const("NUM_VARIANT_FORMS"),
    }
    return order, layout


def forms(src, species_order):
    """Form constant names grouped by the species they belong to.

    The *_FORM constants are numbered per species (`ext_const_def` restarts the
    count), so a value alone says nothing; the name prefix says whose it is.
    The regional forms (ALOLAN_FORM...) are shared by many species and are
    listed apart.
    """
    real = sorted((n for n in species_order if not n.startswith("UNUSED")),
                  key=len, reverse=True)
    by_species = {}
    regional = {}
    for name, value, file, _, stack, _ in src.asm.events:
        if file != C + "pokemon_constants.asm" or not name.endswith("_FORM"):
            continue
        if name in ("NO_FORM", "PLAIN_FORM"):
            continue
        owner = next((s for s in real if name.startswith(s + "_")), None)
        if owner is None:
            regional[name] = value
            continue
        by_species.setdefault(owner, {})[name] = value
    expect(by_species.get("UNOWN", {}).get("UNOWN_A_FORM") == 1,
           "UNOWN_A_FORM is not form 1")
    out = {}
    for owner, rows in by_species.items():
        out[owner] = [{"name": n, "form": v}
                      for n, v in sorted(rows.items(), key=lambda kv: kv[1])]
    return {"bySpecies": out,
            "regional": [{"name": n, "form": v}
                         for n, v in sorted(regional.items(), key=lambda kv: kv[1])]}


# ------------------------------------------------------------------ items

def items(src):
    """Polished keeps several item id spaces, each with its own tables."""
    f = "item_constants.asm"
    regular = src.block(f, "MASTER_BALL")
    expect(regular[0] == "NO_ITEM", "item block does not start at NO_ITEM")
    expect(len(regular) - 1 == src.const("NUM_ITEMS"), "NUM_ITEMS mismatch")
    key = from_one(src.block(f, "BICYCLE"))
    expect(len(key) == src.const("NUM_KEY_ITEMS"), "NUM_KEY_ITEMS mismatch")
    apricorns = from_one(src.block(f, "RED_APRICORN"))
    expect(len(apricorns) == src.const("NUM_APRICORNS"), "NUM_APRICORNS mismatch")
    wings = src.block(f, "HEALTH_WING")
    expect(len(wings) == src.const("NUM_WINGS"), "NUM_WINGS mismatch")
    candies = from_one(src.block(f, "EXP_CANDY_XS"))
    expect(len(candies) == src.const("NUM_CANDIES"), "NUM_CANDIES mismatch")
    special = src.block(f, "POKEDEX")
    expect(len(special) == src.const("NUM_SPECIAL_ITEMS"), "NUM_SPECIAL_ITEMS mismatch")
    # add_tm / add_hm / add_mt number every machine and tutor move through
    # `add_tmnum` (MOVE_TMNUM, 1-based); tutors get no TM_ const of their own.
    tmhm = []
    prefix = {"add_tm": "TM_", "add_hm": "HM_", "add_mt": "MT_"}
    for name, value, file, _, stack, _ in src.asm.events:
        if file != C + "tmhm_constants.asm" or not name.endswith("_TMNUM"):
            continue
        kind = next((prefix[m] for m in stack if m in prefix), None)
        if kind is None:
            continue  # an alias (BRICK_BREAK_TMNUM EQU ROCK_SMASH_TMNUM)
        expect(value == len(tmhm) + 1, f"{name} out of order")
        tmhm.append(kind + name[:-len("_TMNUM")])
    expect(len(tmhm) == src.const("NUM_TM_HM_TUTOR"), "NUM_TM_HM_TUTOR mismatch")
    return {
        # Item id -> name, index 0 is NO_ITEM (ItemNames, ItemAttributes...)
        "itemOrder": named(regular),
        # Key item id - 1 -> name (KeyItemNames, KeyItemAttributes)
        "keyItemOrder": named(key),
        "apricornOrder": named(apricorns),
        "wingOrder": named(wings),
        "candyOrder": named(candies),
        "specialItemOrder": named(special),
        # TMHMMoves row -> TM_/HM_/MT_ name; TMs, then HMs, then tutors
        "tmhmOrder": named(tmhm),
        "numTMs": src.const("NUM_TMS"),
        "numHMs": src.const("NUM_HMS"),
        "numTutors": src.const("NUM_TUTORS"),
    }


# ------------------------------------------------------------------ maps

def maps(src):
    groups = {}
    order = []
    for name, value, file, _, stack, _ in src.asm.events:
        if file != C + "map_constants.asm" or "map_const" not in stack:
            continue
        if name.startswith("GROUP_"):
            order.append(name[len("GROUP_"):])
    for name in order:
        groups[name] = {
            "name": name,
            "group": src.const("GROUP_" + name),
            "map": src.const("MAP_" + name),
            "width": src.const(name + "_WIDTH"),
            "height": src.const(name + "_HEIGHT"),
        }
    expect(order and order[0] == "OLIVINE_POKECENTER_1F",
           "map_constants.asm did not run as expected")
    expect(max(m["group"] for m in groups.values()) == src.const("NUM_MAP_GROUPS"),
           "NUM_MAP_GROUPS mismatch")
    return order, groups


# ------------------------------------------------------------------ trainers

def trainer_classes(src):
    classes = []
    members = {}
    for name, value, file, _, stack, _ in src.asm.events:
        if file != C + "trainer_constants.asm":
            continue
        if stack and stack[0] == "trainerclass" and len(stack) == 1:
            if name.startswith("__"):
                continue
            expect(value == len(classes), f"trainer class {name} out of order")
            classes.append(name)
            members[name] = []
        elif stack == ("const",) and classes and name not in polished_asm._COUNTERS:
            if not name.startswith("PHONECONTACT_"):
                members[classes[-1]].append(name)
    expect(classes[:2] == ["TRAINER_NONE", "CAL"], "trainer_constants.asm did not run as expected")
    # Past NUM_TRAINER_CLASSES come classes that only exist for their pic
    # (player sprites, Silhouette...), up to NUM_TRAINER_CLASS_PICS.
    expect(len(classes) - 1 == src.const("NUM_TRAINER_CLASS_PICS"),
           "NUM_TRAINER_CLASS_PICS mismatch")
    return classes, members


def trainer_party_counts(src):
    """How many parties each class's group holds.  A group has no end marker
    and not every party has a constant (data/trainers/parties.asm: "just use
    raw numbers"), so the count comes from the `def_trainer` rows under each
    `def_trainer_class`."""
    counts = {}
    current = None
    for line in src.lines("data", "trainers", "parties.asm"):
        m = re.match(r"def_trainer_class\s+(\w+)$", line)
        if m:
            current = m.group(1)
            counts[current] = 0
        elif re.match(r"def_trainer\s", line):
            expect(current is not None, "def_trainer before def_trainer_class")
            counts[current] += 1
    expect(counts.get("FALKNER"), "parties.asm did not parse as expected")
    return {k: v for k, v in counts.items() if v}


def trainer_pal_order(src):
    """TRAINERPAL_* names by value: the palettes a single trainer has instead
    of its class's (the Kimono Girls, the bikers...).  Value 0 is NONE."""
    rows = []
    for name, value, file, _, stack, _ in src.asm.events:
        if file == C + "trainer_constants.asm" and stack and stack[-1] == "trainerpal" \
                and name.startswith("TRAINERPAL_"):
            while len(rows) <= value:
                rows.append(None)
            rows[value] = name[len("TRAINERPAL_"):]
    expect(len(rows) - 1 == src.const("NUM_TRAINER_PALS"), "NUM_TRAINER_PALS mismatch")
    return named(rows)


def bit_names(src, filename, first, suffix="_F"):
    """A `const` block of bit numbers, named without their suffix."""
    return [n[:-len(suffix)] if n and n.endswith(suffix) else n
            for n in named(src.block(filename, first))]


# ------------------------------------------------------------------ tables named by label

def labels_after(src, path, header, pattern):
    """The labels a pointer table lists, in row order."""
    out = []
    inside = False
    for line in src.lines(path):
        if re.match(rf"{re.escape(header)}::?$", line):
            inside = True
            continue
        if not inside:
            continue
        if re.match(r"\w+::?$", line):
            break
        m = re.match(pattern, line)
        if m:
            out.append(m.group(1))
    expect(out, f"{path}: no rows under {header}")
    return out


def specials(src):
    out = [m.group(1) for line in src.lines("data/events/special_pointers.asm")
           if (m := re.match(r"add_special\s+(\w+)", line))]
    expect(out and out[0] == "WarpToSpawnPoint", "special_pointers.asm did not parse")
    return out


def text_labels(src):
    """Labels of the shared text banks, each owning a string of its own."""
    out = set()
    # Phase 14, PR 6: the Battle Tower trainers' lines (BattleTowerText).
    for folder, name in (("data/text", "battle.asm"), ("data/text", "common.asm"),
                         ("data/text", "std_text.asm"), ("data/battle_tower", "trainer_text.asm")):
        pending = None
        for line in src.lines(folder, name):
            if not line:
                continue
            m = re.match(r"(\w+)::?$", line)
            if m:
                pending = m.group(1)
                continue
            if pending:
                out.add(pending)
                pending = None
    out |= set(CODE_TEXT_LABELS)
    return sorted(out)


# Phase 16, PR 1b: texts that live next to the code that prints them, not in
# the shared text banks.  The cart scripts these scenes itself and used to
# carry the lines as literals; it now reads them out of the player's ROM.
CODE_TEXT_LABELS = [
    # engine/pokemon/party_menu.asm: the Battle Tower's party selection.
    "BT_PartySelect.too_many_mons_text", "BTText_SameSpecies", "BTText_SameItem",
    "BT_SwapRentals.MustSwapBetweenTeams",
    # engine/events/battle_tower/battle_tower.asm: the Factory's hints.
    "Special_BattleTower_NextRentalBattle.NewRentalsText",
    "Special_BattleTower_NextRentalBattle.TradeBeforeBattle",
    "Special_BattleTower_NextRentalBattle.ExpectThese3",
    "Special_BattleTower_NextRentalBattle.ExpectThese2",
    "Special_BattleTower_NextRentalBattle.ExactMonUsingMove",
    "Special_BattleTower_NextRentalBattle.SomeMonUsingMove",
    "Special_BattleTower_NextRentalBattle.NoTypePreference",
    "Special_BattleTower_NextRentalBattle.PrefersType",
    # engine/pokemon/move_mon.asm: Mr. Hyper's training in Celadon.
    "Special_HyperTrain.TrainWhichStat", "Special_HyperTrain.TextCantTrainEgg",
    "Special_HyperTrain.TextNotEnoughLevels", "Special_HyperTrain.TextNotMaxEffort",
    "Special_HyperTrain.TextAlreadyHypedUp",
    # engine/pc/bills_pc_ui.asm and engine/items/pack.asm: Bill's PC.
    "BillsPC_SwapStorage.IsHoldingMail", "BillsPC_SwapStorage.CantStoreMail",
    "BillsPC_LastPartyMon", "BillsPC_Release.ReleasedEgg",
    "BillsPC_Release.ReallyReleaseMon", "BillsPC_Release.WasReleasedOutside",
    "ManageBoxes.ContinueBoxUse", "BillsPC_EggsCantHoldItemsText",
    "BillsPC_Item.ItCanHoldAnItem", "BillsPC_Item.ItemIsSelected",
    "BillsPC_MovedToPackText", "BillsPC_CantPutMailIntoPackText",
    "BillsPC_Change.PickABoxToChangeToText", "BillsPC_Theme.PickAThemeText",
    "MadeHoldText", "CantBeHeldText", "CantPlaceMailInStorageText",
    # The Move Reminder's refusal.
    "MoveReminderNoMovesText",
]


# ------------------------------------------------------------------ text

def charmap(src):
    """Byte -> text for the `default` charmap (first string wins per byte).

    Bytes $0a-$51 are n-grams: PlaceString expands them through NgramStrings
    (or a WRAM name for $4f-$51), which the extractor reads from the ROM.
    The rows here are the names the source gives them.
    """
    out = {}
    for text, values in src.asm.charmaps["default"].items():
        if len(values) != 1:
            continue
        out.setdefault(str(values[0]), text)
    expect(out.get(str(src.const("FIRST_REGULAR_TEXT_CHAR"))) == " ",
           "the default charmap has no space at FIRST_REGULAR_TEXT_CHAR")
    return out


def font_charmap(src):
    """Glyph rows for the renderer: {code, seq} for every byte that is a tile.

    Same shape as Crystal's `fontCharmap`.  Bytes from BATTLEEXTRA_GFX_START
    up print as the tile with that number (PlaceNextChar's _PlaceLiteralChar);
    everything below is a command, an n-gram or a special character.
    """
    first = src.const("BATTLEEXTRA_GFX_START")
    seen = set()
    out = []
    for text, values in src.asm.charmaps["no_ngrams"].items():
        if len(values) != 1 or values[0] < first or values[0] in seen:
            continue
        seen.add(values[0])
        out.append({"code": values[0], "seq": text})
    return sorted(out, key=lambda row: row["code"])


def huffman(src, table):
    """What the text decoder needs besides the tables, which are in the ROM
    (HuffmanPairs, HuffmanContexts and HuffmanTrees: data/text/
    compressed_text.asm).  A token below `firstRegularChar` is a pair of
    letters, one from `firstShiftedToken` to `lastShiftedToken` a control
    character moved up by `tokenShift`, and `escape` a raw byte after it."""
    names = {
        "numTrees": "NUM_HUFFMAN_TREES",
        "firstShiftedChar": "HUFFMAN_FIRST_SHIFTED_CHAR",
        "lastShiftedChar": "HUFFMAN_LAST_SHIFTED_CHAR",
        "firstShiftedToken": "HUFFMAN_FIRST_SHIFTED_TOKEN",
        "lastShiftedToken": "HUFFMAN_LAST_SHIFTED_TOKEN",
        "tokenShift": "HUFFMAN_TOKEN_SHIFT",
        "escape": "HUFFMAN_ESCAPE",
        "ngramsStart": "NGRAMS_START",
        "ngramsVarStart": "NGRAMS_VAR_START",
        "ngramsEnd": "NGRAMS_END",
        "specialsStart": "SPECIALS_START",
        "firstRegularChar": "FIRST_REGULAR_TEXT_CHAR",
        "battleExtraStart": "BATTLEEXTRA_GFX_START",
    }
    out = {key: src.const(name) for key, name in names.items()}
    out["numPairs"] = (table["HuffmanContexts"].address - table["HuffmanPairs"].address) // 2
    expect(0 < out["numPairs"] <= out["firstRegularChar"], "pair tokens overlap the characters")
    cmap = src.asm.charmaps["default"]
    for key, text in (("ctxt", "<CTXT>"), ("terminator", "@"),
                      ("done", "<DONE>"), ("prompt", "<PROMPT>")):
        out[key] = cmap[text][0]
    return out


def text_commands(src):
    """The bytes below NUM_TEXT_COMMANDS, named as the charmap names them."""
    count = src.const("NUM_TEXT_COMMANDS")
    names = {}
    for text, values in src.asm.charmaps["no_ngrams"].items():
        if len(values) == 1 and values[0] < count:
            names.setdefault(values[0], text)
    expect(len(names) == count, "a text command byte has no name")
    return [names[i] for i in range(count)]


# ------------------------------------------------------------------ script commands

# Bytes per call of the data macros a script command body can use
# (macros/data.asm, macros/scripts/maps.asm).  `None` means "count the args".
_DATA_SIZES = {
    "db": 1, "dw": 2, "dba": 3, "dab": 3, "dbw": 3, "dwb": 3, "dt": 3,
    "dd": 4, "bigdw": 2, "dp": 2, "map_id": 2, "dr": 1, "dn": 1,
}


def _sizes(lines, src):
    """Possible byte counts of a macro body, following if/elif/else."""
    results = {0}
    stack = []  # each: (sizes before the if, branch results, current)
    for line in lines:
        if not line:
            continue
        word, _, rest = line.partition(" ")
        w = word.lower()
        if w == "if":
            stack.append((results, set(), None))
            continue
        if w in ("elif", "else"):
            before, done, _ = stack[-1]
            done |= results
            results = before
            stack[-1] = (before, done, None)
            continue
        if w == "endc":
            before, done, _ = stack.pop()
            results = done | results
            continue
        if stack and results is stack[-1][0]:
            results = set(results)
        # The item macros end in `shift` and `\\#`: the script command to run
        # with a full Bag, a command of its own.
        if w in ("assert", "warn", "fail", "shift", "\\#"):
            continue
        if w not in _DATA_SIZES:
            return None
        unit = _DATA_SIZES[w]
        if w == "dn":
            count = len(polished_asm.split_args(rest)) // 2
        elif w in ("dp", "map_id", "dt", "dx"):
            count = 1
        else:
            count = len(polished_asm.split_args(rest)) if rest else 1
        results = {r + unit * count for r in results}
    return results


def script_commands(src):
    commands = {}
    for name, value, file, _, stack, _ in src.asm.events:
        if file == "macros/scripts/events.asm" and name.endswith("_command"):
            commands[value] = name[:-len("_command")]
    total = src.const("NUM_EVENT_COMMANDS")
    expect(sorted(commands) == list(range(total)),
           f"script commands are not 0..{total - 1}")
    shapes = {}
    for macro, body in src.asm.macros.items():
        if src.asm.macro_files.get(macro) != "macros/scripts/events.asm":
            continue
        lines = [polished_asm.strip_comment(text).strip() for _, text in body]
        lines = [line for line in lines if line]
        while lines and lines[0].lower().startswith(("assert", "def ")):
            lines.pop(0)
        if not lines:
            continue
        m = re.match(r"db\s+(\w+)_command$", lines[0])
        if not m:
            continue
        sizes = _sizes(lines[1:], src)
        shapes.setdefault(m.group(1), []).append((macro, sizes))
    out = []
    for value in range(total):
        name = commands[value]
        candidates = shapes.get(name, [])
        own = [s for macro, s in candidates if macro == name] or [s for _, s in candidates]
        expect(own, f"script command {name} has no macro")
        sizes = own[0]
        expect(sizes, f"script command {name}: cannot size its macro")
        row = {"name": name, "size": min(sizes)}
        if len(sizes) > 1:
            # pokepic / cry (party mon or species+form), givepoke (trainer
            # block), giveitem... the extractor decodes these by name.
            row["sizes"] = sorted(sizes)
        out.append(row)
    return out


# ------------------------------------------------------------------ battle animations

A = "battle_anim_constants.asm"


def battle_anim_constants(src):
    """The id orders the battle animation tables index (Polished's own names).

    The keys are the ones Crystal's manifest uses under `constants`.

    The object, function, frameset and OAM set blocks start at 0; the BG
    effects and the graphics start at 1 (`const_def 1`), and row 0 is named
    the way Crystal's manifest names it (END, NONE) so both lists index alike.
    """
    bg = src.block(A, "ANIM_BG_FLASH_INVERTED")
    gfx = src.block(A, "ANIM_GFX_HIT")
    expect(bg[0] is None and gfx[0] is None, "BG effects / anim gfx no longer start at 1")
    bg[0], gfx[0] = "ANIM_BG_END", "ANIM_GFX_NONE"
    out = {
        "battleAnimObjectOrder": named(src.block(A, "ANIM_OBJ_HIT_BIG_YFIX")),
        "battleAnimFuncOrder": named(src.block(A, "BATTLEANIMFUNC_NULL")),
        "battleAnimFramesetOrder": named(src.block(A, "BATTLEANIMFRAMESET_00")),
        "battleAnimOamsetOrder": named(src.block(A, "BATTLEANIMOAMSET_00")),
        "battleBgEffectOrder": named(bg),
        "battleAnimGfxOrder": named(gfx),
        "battleAnimBgPaletteOrder": named(src.block(A, "PAL_BATTLE_BG_PLAYER")),
        "battleAnimObPaletteOrder": named(src.block(A, "PAL_BATTLE_OB_ENEMY")),
        "battleAnimCustomPaletteOrder": named(src.block(A, "PAL_BTLCUSTOM_GRAY")),
    }
    for key, const in (("battleAnimObjectOrder", "NUM_ANIM_OBJS"),
                       ("battleAnimFuncOrder", "NUM_BATTLEANIMFUNCS"),
                       ("battleAnimFramesetOrder", "NUM_BATTLEANIMFRAMESETS"),
                       ("battleAnimOamsetOrder", "NUM_BATTLEANIMOAMSETS"),
                       ("battleAnimCustomPaletteOrder", "NUM_CUSTOM_BATTLE_PALETTES")):
        expect(len(out[key]) == src.const(const), f"{const} mismatch")
    expect(len(out["battleBgEffectOrder"]) == src.const("NUM_ANIM_BGS") + 1, "NUM_ANIM_BGS mismatch")
    expect(len(out["battleAnimGfxOrder"]) == src.const("NUM_ANIM_GFX") + 1, "NUM_ANIM_GFX mismatch")
    return out


def battle_anim_ids(src, move_rows):
    """BattleAnimations' rows past the moves: $100 .. NUM_BATTLE_ANIMS, by name.

    The rows from NUM_ATTACKS + 1 to $ff do not exist (NUM_ATTACKS is $ff); the list is the ANIM_* names from $100 on.
    """
    count = src.const("NUM_BATTLE_ANIMS")
    expect(src.const("NUM_ATTACKS") == 0xFF, "moves no longer fill rows 1..$ff")
    rows = move_rows[0x100:count + 1]
    expect(len(rows) == count + 1 - 0x100 and all(rows), "ANIM_* ids have holes")
    return rows


# ------------------------------------------------------------------ symbols

# Labels the extractor reads, by the stage that reads them.  Pointer tables
# are enough wherever the ROM has one (pics, base data, map groups...): the
# extractor follows the pointers instead of carrying a label per row.
STAGE_SYMBOLS = {
    "text": [
        "HuffmanPairs", "HuffmanContexts", "HuffmanTrees", "NgramStrings", "PluralTable",
        "PokemonNames", "MoveNames", "ItemNames", "KeyItemNames",
        "ApricornNames", "WingNames", "TrainerClassNames", "AbilityNames",
        "NatureNames", "TypeNames", "SpecialItemNames", "CosmeticSpeciesAndFormTable",
        "VariantSpeciesAndFormTable",
    ],
    "font": [
        "FontTiles", "FontNormal", "FontNarrow", "FontBold", "FontItalic",
        "FontSerif", "FontMICR", "FontChicago", "FontUnown", "FontCommon",
        "TextboxSpaceGFX", "Frames", "BattleExtrasGFX", "SignPals",
    ],
    "world": [
        "MapGroupPointers", "Tilesets", "EnvironmentColorsPointers",
        "TilesetBGPalette", "RoofPals", "OvercastRoofPals", "SpecialBGPalettes",
        "PokeCenterPalette", "MartPalette", "MartBluePalette",
        "DarknessBGPalette", "OvercastBGPalette", "GenericMart_BlockData",
        "MapObjectPals", "SingleObjectPals", "DarknessOBPalette", "OvercastOBPalette",
        "PokeCenterSpecialCase", "MartSpecialCase", "MagnetTrainSpecialCase",
        "HiddenGrottoSpecialCase", "HiddenGrottoPalette", "wBGPals1", "CoastSandTileGFX",
        "MapGroupRoofs", "MapGroupRoofGFX", "NewBarkRoofGFX",
        "NewBarkTown_MapAttributes", "SpriteHeaders",
        # The tileset animation programs' functions, bank $3f
        # (docs/dev/tile-anims-plan.md, PR 1): rows name them by address.
        "DoneTileAnimation", "StandingTileFrame", "StandingTileFrame8",
        "ScrollFourTilesUpDownLeftRight", "AnimateFountainTile", "AnimateWaterTile",
        "AnimateCaveWaterTile", "AnimateRockTiles", "AnimateBuoyTiles", "AnimateKantoBuoyTiles",
        "AnimateRainTiles", "AnimateKantoWaterTile", "AnimateFarawayWaterTiles",
        "AnimateSpinnerTile", "AnimateTurbineTiles", "AnimateForestTreeTiles",
        "AnimateFlowerTile", "AnimateKantoFlowerTile", "AnimateLavaBubbleTile1",
        "AnimateLavaBubbleTile2", "AnimateBigStarTile1", "AnimateBigStarTile2",
        "AnimateSmallStarsTile1", "AnimateSmallStarsTile2", "AnimateDoubleStarTile",
        "AnimateWaterBubbleTiles", "AnimateTowerPillarTiles1", "AnimateTowerPillarTiles2",
        "AnimateTowerPillarTiles3", "AnimateTowerPillarTiles4", "AnimateWhirlpoolTiles",
        "AnimateTinyWaterTiles", "AnimateTinyRockTiles", "AnimateLCDTile",
        "AnimateWaterfallTiles", "AnimateGameCornerTiles", "AnimateFlagTiles1",
        "AnimateFlagTiles2", "AnimateFireTiles", "AnimateTorchTile", "AnimateLampLightTiles",
        "AnimateJudgeMachineTiles", "AnimateTubeLightTiles", "FlickeringCaveEntrancePalette",
        "CycleJudgeMachinePalette", "CycleJudgeMachinePalette.JudgeMachinePaletteCycle",
        # and the frames the routines copy (PR 2).
        "AnimateFountainTile.FountainTilePointers", "AnimateFountainTile.FountainTileFrames",
        "AnimateWaterTile.WaterTileFrames", "AnimateCaveWaterTile.CaveWaterTileFrames",
        "AnimateRockTiles.RockTileFrames", "AnimateBuoyTiles.BuoyTileFrames",
        "AnimateKantoBuoyTiles.KantoBuoyTileFrames", "AnimateRainTiles.RainTileFrames",
        "AnimateKantoWaterTile.KantoWaterTileFrames",
        "AnimateFarawayWaterTiles.FarawayWaterTileFrames",
        "AnimateTurbineTiles.TurbineTileFrames", "AnimateFlowerTile.FlowerTileFrames",
        "AnimateKantoFlowerTile.KantoFlowerTileFrames",
        "_FinishAnimateLavaBubbleTile.LavaBubbleFrames",
        "AnimateTowerPillarTiles1.TowerPillarTiles1Pointers",
        "AnimateTowerPillarTiles2.TowerPillarTiles2Pointers",
        "AnimateTowerPillarTiles3.TowerPillarTiles3Pointers",
        "AnimateTowerPillarTiles4.TowerPillarTiles4Pointers",
        "AnimateWhirlpoolTiles.WhirlpoolTileFrames",
        "AnimateWaterfallTiles.WaterfallTileFrames",
        "AnimateGameCornerTiles.GameCornerTileFrames",
    ],
    "pokemon": [
        "BaseData", "EvosAttacksPointers", "EggSpeciesMovesPointers",
        "EvolutionMoves", "GrowthRates",
        "PokemonPicPointers", "PokemonPicSizes", "PokemonPalettes",
        # The pic animations (docs/dev/classic-pic-loop-plan.md, PR 1).
        "AnimationPointers", "AnimationExtraPointers", "BitmasksPointers",
        "MiniIconPointers", "PokedexDataPointerTable", "FootprintPointers",
    ],
    "moves": ["Moves", "MoveDescriptions", "MovePriorities", "TMHMMoves", "TypeMatchups"],
    "items": [
        "ItemAttributes", "ItemDescriptions", "KeyItemAttributes",
        "KeyItemDescriptions", "ExpCandyNames", "ExpCandyDescriptions",
    ],
    "trainers": [
        "TrainerGroups", "TrainerClassAttributes", "TrainerPicPointers",
        "TrainerPalettes", "TrainerClassDVsAndPersonality", "TrainerEncounterMusic",
        "DVSpreads", "EVSpreads",
    ],
    "encounters": [
        "JohtoGrassWildMons", "JohtoWaterWildMons", "KantoGrassWildMons",
        "KantoWaterWildMons", "OrangeGrassWildMons", "OrangeWaterWildMons",
        "SwarmGrassWildMons", "SwarmWaterWildMons", "GrassMonProbTable",
        "WaterMonProbTable", "FishGroups", "FishItems", "FishMonMaps",
        "TreeMonMaps", "RockMonMaps", "TreeMons", "AsleepTreeMons",
        "RoamMaps", "InitRoamMons", "wRoamMon1", "wRoamMon2",
        "ContestMons", "ContestMonsEnd", "BadgeBaseLevels",
        # Phase 7, PR 2: the contest's ten rivals.
        "BugContestantPointers",
        # Phase 7, PR 1b: the hidden grottoes (engine/events/hidden_grottoes.asm).
        "HiddenGrottoData", "HiddenGrottoPokemonIndexes", "HiddenGrottoItems",
        "HiddenGrottoHiddenItems",
    ],
    "pokedex": [
        "PokemonBodyData", "NewPokedexOrder", "AlphabeticalPokedexOrder",
    ],
    "icons": ["HeldItemIcons"],
    # Phase 5: the battle HUD's and the move info box's colours.
    "battleUi": [
        "HPBarInteriorPals", "GenderAndExpBarPals", "StatusIconPals",
        "CategoryIconPals", "TypeIconPals",
    ],
    # Phase 5, PR 3: the summary screen's ability descriptions, item icons
    # and item (caught ball) colours.
    "summaryUi": ["AbilityDescriptions", "ItemIconPointers", "ItemIconPalettes", "Characteristics",
                  "SummaryScreen_Egg.SoonString", "SummaryScreen_Egg.CloseString",
                  "SummaryScreen_Egg.MoreTimeString", "SummaryScreen_Egg.ALotMoreTimeString", "EggPic",
                  # Phase 7, PR 1b: the key items' and the TMs' icons in the text box.
                  "KeyItemIconPointers", "KeyItemIconPalettes", "TMHMTypeIconPals",
                  # and Smeargle's paint for VaryColorsByDVs.
                  "VaryColorsByDVs.SmearglePals", "VaryColorsByDVs.SmeargleShinyPals",
                  # and the grotto mon's colours on the map.
                  "OverworldMonIconColors",
                  # and the Apricorns' icon colours (Kurt's menu, ui/ApricornMenu.lua).
                  "ApricornIconPalettes",
                  # Phase 9, PR 3: the badge in the text box (GiveBadgeScript).
                  "BadgeNames", "JohtoBadgePalettes", "KantoBadgePalettes"],
    # Phase 7, PR 5a: the pack screen's palettes and left column
    # (engine/gfx/cgb_layouts.asm, engine/items/pack.asm).
    "packUi": ["PackPals",
               "Pack_InitGFX.PackLeftColumnTilemapString",
               # Phase 11, PR 1: the mart's buy screen (engine/items/mart.asm,
               # update_item_description.asm, _CGB_BuyMenu).
               "MartMenuPals", "BuyMenu_InitGFX.BuyLeftColumnTilemapString",
               "BagString", "OwnedTMString", "UnownedTMString",
               # Phase 11, PR 3: the new game's gradient (InitIntroGradient,
               # _CGB_IntroPals).
               "IntroGradientPalette",
               # Phase 11, PR 3b: the naming screen's colours (_CGB_NamingScreen:
               # the standard Bill's PC theme, the cursor's OBJ palettes, the
               # gender icons').
               "GetBillsPCThemePalette.ThemePals", "PokegearOBPals", "GenderAndExpBarPals",
               # Phase 12, PR 1: the play style screen (SetInitialOptions):
               # its two BG palettes and the descriptions SELECT shows.
               "SetInitialOptions.BGPalettes",
               "InitialOptionDescriptions.Natures",
               "InitialOptionDescriptions.EVs",
               "InitialOptionDescriptions.Experience",
               "InitialOptionDescriptions.PerfectIVs",
               "InitialOptionsDoneDescription"],
    # Phase 7, PR 5b: the Type Chart's screen (engine/items/type_chart.asm).
    "typeChartUi": ["TypeChartPalettes", "TypeChartBG0GFX", "TypeChartBG1GFX", "TypeChartOBGFX",
                    "TypeChartTilemap", "TypeChartAttrmap", "TypeChartOAMData"],
    # Phase 7, PR 5b2: the Wing Case (engine/items/item_effects.asm).
    "wingUi": ["WingCase_MonSelected.RaisesStat", "WingCase_MonSelected.CancelStr",
               "WingCase_MonSelected.YouDontHaveAny", "WingCase_MonSelected.UseHowManyText",
               "OnlyXWillBeAppliedText", "XWillBeAppliedText", "WingIconPalettes",
               "StatStrings.health", "StatStrings.attack", "StatStrings.defense",
               "StatStrings.speed", "StatStrings.sp_atk", "StatStrings.sp_def"],
    # Phase 9, PR 4b: the Candy Jar and its shop (engine/items/item_effects.asm, mart.asm).
    "candyUi": ["CandyJar_MonSelected.GivesExp", "CandyJar_MonSelected.CancelStr",
                "CandyJar_MonSelected.YouDontHaveAny", "CandyJar_MonSelected.UseHowManyText",
                "CandyJar_MonSelected.CandyExpAmounts", "ExpCandyIconPointers",
                "ExpCandyIconPalette", "ExpCandyMart.Text_ExpCandyMart_Intro",
                "ExpCandyMart.Text_ExpCandyMart_ComeAgain"],
    # Phase 7, PR 5c: the Pokegear (engine/pokegear/pokegear.asm).
    "pokegearUi": ["JohtoMap", "KantoMap", "OrangeMap", "ClockTilemapRLE", "PhoneTilemapRLE",
                   "RadioTilemapRLE", "GetNextTownMapTilePalette.PalMap", "PokegearPals",
                   "PokegearInterfacePals", "PokegearOBPals", "PokegearFlyPalette", "InitPokegearTilemap.switch",
                   "TownMapBubble.Where", "MORN_String", "DAY_String", "NITE_String", "EVE_String",
                   "Flypoints", "PrintHoursMins.String_AM", "PrintHoursMins.String_PM",
                   "_PrintDayOfWeek.Sun", "_PrintDayOfWeek.Mon", "_PrintDayOfWeek.Tues",
                   "_PrintDayOfWeek.Wednes", "_PrintDayOfWeek.Thurs", "_PrintDayOfWeek.Fri",
                   "_PrintDayOfWeek.Satur", "_PrintDayOfWeek.Day", "OaksPkmnTalkName",
                   "PokemonMusicName", "LuckyChannelName",
                   "BuenasPasswordName", "UnknownStationName", "PlacesAndPeopleName",
                   "LetsAllSingName", "PokeFluteStationName"],
    # Phase 12, PR 6a: Bill's PC (engine/pc/bills_pc_ui.asm): the themes,
    # their names, each box's default theme and the screen's fixed colours.
    "pcUi": ["GetBillsPCThemePalette.ThemePals", "BillsPC_ThemeNames", "BillsPC_DefaultBoxThemes",
             "BillsPC_PreviewTheme.BillsPC_CursorPal", "BillsPC_PreviewTheme.BillsPC_PackPal", "_BillsPC_SetCursorMode.CursorPals",
             "GenderAndExpBarPals", "PokegearOBPals"],
    # Phase 14, PR 6: the Battle Tower (engine/events/battle_tower/*.asm,
    # data/battle_tower/*.asm): the trainers, the tier table, the sets and
    # their DV spreads, the classes' overworld sprites and genders, the
    # trainers' line tables and the banned species.
    "battleTower": ["BattleTowerTrainers", "BattleTowerTierTable", "BattleTowerMons",
                    "BattleTower_DVSpreads", "BTTrainerClassSprites", "BTTrainerClassGenders",
                    "BTMaleTrainerTexts", "BTFemaleTrainerTexts", "BTTycoonTexts", "BFHeadTexts",
                    "UberMons"],
    # Phase 7, PR 6: Wonder Trade (engine/events/wonder_trade.asm).
    "wonderTrade": ["WonderTradeOTNames1", "WonderTradeOTNames2", "WonderTradeBaseItems",
                    "WonderTradeRareItems", "ValidPokemonLevels"],
    # Auto-audits plan, PR 4: the in-game trades (data/events/npc_trades.asm).
    "npcTrades": ["NPCTrades"],
    "scripts": [
        "StdScripts", "SpecialsPointers", "ObjectEvent", "MapScenes",
        "InitialEvents", "InitialEngineFlags", "InitialVariableSpritesAndMapScenes",
        "wVariableSprites",
        # The phone and decoration tables, whose scripts no map points at.
        "PhoneContacts", "SpecialPhoneCallList", "SpecialCallOnlyWhenOutside",
        "SpecialCallWhereverYouAre", "WrongNumber.script", "PhoneOutOfAreaScript",
        "PhoneScript_JustTalkToThem", "DecorationDesc_PosterPointers",
        "DecorationDesc_NullPoster", "DecorationDesc_Ornament.OrnamentScript",
        "DecorationDesc_Console.ConsoleScript", "DecorationDesc_GiantOrnament.BigDollScript",
        # Phase 8, PR 4: the bridges' routines (`changebridgeblock`, macros/code.asm)
        # write into wOverworldMapBlocks and end in one of these two.
        "wOverworldMapBlocks", "wWalkingOnBridge", "BufferScreen", "GenericFinishBridge",
    ],
    "marts": [
        "Marts", "BargainShopData", "RooftopSaleData1", "RooftopSaleData2",
        "BlueCardMartData", "ExpCandyShopData",
    ],
    "landmarks": ["Landmarks", "SpawnPoints"],
    # Title and intro: Crystal's movie, with the intro's maps and palettes
    # under older names (engine/movie/intro.asm).
    "movie": [
        "TitleSuicuneUnownsGFX0", "TitleSuicuneUnownsGFX1", "TitleVersionGFX",
        "SuicuneUnownsTilemaps", "TitleLogoGFX", "TitleCrystalGFX", "TitleScreenPalettes",
        "CopyrightGFX", "Scene_UnownsAroundSuicune_AppearUnown.pal",
        "Intro_FadeUnownWordPals.FastFadePalettes", "Intro_FadeUnownWordPals.SlowFadePalettes",
        "Scene_FadeToWhite_ApplyPaletteFade.FadePals",
        "Palette_365ad", "Palette_e5edd", "Palette_e77dd", "Palette_e6d6d", "Palette_e679d",
    ] + [f"IntroTilemap{n:03d}" for n in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 17)],
    "credits": [
        "CreditsPalettes", "CreditsScript", "CreditsStringsPointers",
        "CreditsBorderGFX", "TheEndGFX", "CreditsSequence1GFX", "CreditsSequence2GFX",
    ],
    "audio": ["Music", "SFX", "Cries", "PokemonCries", "WaveSamples", "Drumkits",
              # The record player: the music player's song titles.
              "SongInfo"],
    # Polished 3.3.0 plan, PR 6: the cable car's ride (engine/events/cable_car.asm).
    "cableCar": ["CableCarAssets", "CableCarPalettes"],
    # Phase 35, PR 2: side tables gen1recomp v0.4.7 reads from events.lua.
    "events": ["NonTrainerCallerNames"],
    # Polished's own Pokedex (docs/dev/pokedex-plan.md, PR 1): the
    # screens' tilemaps, palettes, the VWF font and the strings the
    # screens print that are not in a tilemap.
    "pokedexUi": [
        "DexTilemap_Main", "DexTilemap_Description", "DexTilemap_Bio",
        "DexTilemap_Stats", "DexTilemap_Search", "DexTilemap_Mode",
        "DexTilemap_Unown", "DexTilemap_Kanto", "DexTilemap_Johto",
        "DexTilemap_Orange",
        "PokedexPals", "BodyColorPals", "DexModeSearchPals",
        "Pokedex_QuestionMarkPal", "DexAreaPals", "UnownModePals", "TypeIconPals",
        "VWFWidths", "VWFCharacterGFX", "DexDisplayOAMData",
        "Pokedex_Main.ResultString", "PokedexStr_Feet",
        "_Pokedex_Mode.UnownMode", "_Pokedex_Mode.MenuDescriptions",
        "_Pokedex_Search.byNameString", "HatchSpeedNames", "GrowthRateNames",
        "BodyColorNames", "TypeNames", "EggGroupNames", "UnownWords",
    ],
}


# Polished's anims plan, PR 1 (docs/dev/polished-anims-plan.md): the
# battle animation tables.  BattleAnim_0 is there for its bank: every script
# lives in the "Battle Animations" section, and BattleAnimations (a table of
# two-byte pointers in another bank) does not say which bank that is.
STAGE_SYMBOLS["polishedAnims"] = [
    "BattleAnimations", "BattleAnim_0", "BattleAnimObjects", "BattleAnimFrameData",
    "BattleAnimOAMData", "AnimObjGFX", "CustomBattlePalettes", "BattleObjectPals",
]


def symbols(table, extra):
    names = set(extra)
    for group in STAGE_SYMBOLS.values():
        names |= set(group)
    missing = sorted(n for n in names if n not in table.by_name)
    if missing:
        raise ManifestError("labels missing from the .sym: " + ", ".join(missing))
    return {n: [table[n].bank, table[n].address] for n in sorted(names)}


# Graphics the dedicated stages do not read (pics, minis, icons, trainers,
# tilesets and overworld sprites have stages of their own).
GFX_SKIP = {"pokemon", "minis", "icons", "trainers", "tilesets", "sprites"}
GFX_INCBIN = re.compile(r'INCBIN\s+"(gfx/[^"]+?)\.(1bpp|2bpp)(\.lzp)?"\s*$')
GFX_LABEL = re.compile(r"^([A-Za-z_]\w*|\.\w+)::?(.*)$")


def png_size(path):
    """Width and height of a PNG, from its IHDR chunk."""
    with open(path, "rb") as f:
        head = f.read(24)
    expect(head[:8] == b"\x89PNG\r\n\x1a\n", f"{path} is not a PNG")
    return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")


def gfx_rules(src):
    """What the Makefile does to each graphic: rgbgfx -Z (column-major
    tiles), tools/gfx passes that drop or reorder tiles, and `cat` rules
    that build one file from several."""
    rules = {}
    for line in open(src.path("Makefile"), encoding="utf-8"):
        m = re.match(r"^(gfx/\S+?)\.(1bpp|2bpp):\s*(.*)$", line.strip())
        if not m:
            continue
        rule = rules.setdefault(m.group(1), {})
        body = m.group(3)
        if "-Z" in body:
            rule["columns"] = True
        if "tools/gfx" in body and "--" in body:
            rule["altered"] = True
        if "cat $^" in body:
            rule["parts"] = [p.rsplit(".", 1)[0] for p in body.split(";")[0].split()]
    return rules


def gfx_catalog(src, table):
    """Every graphic INCBIN'd under a label (or right after one), with what
    it takes to decode it: 1bpp or 2bpp, compressed or raw, the source PNG's
    size, the tile order, and for raw data the byte count.  Names, sizes and
    addresses only: the graphics stay in the player's ROM."""
    rules = gfx_rules(src)

    def tiles_of(stem, bits):
        rule = rules.get(stem, {})
        if rule.get("altered"):
            return None
        if rule.get("parts"):
            counts = [tiles_of(part, bits) for part in rule["parts"]]
            return None if None in counts else sum(counts)
        png = src.path(stem + ".png")
        if not os.path.isfile(png):
            return None
        w, h = png_size(png)
        return (w // 8) * (h // 8)

    out = {}
    for dirpath, dirs, files in os.walk(src.root):
        dirs[:] = sorted(d for d in dirs if d not in (".git", "tools"))
        for name in sorted(files):
            if not name.endswith(".asm"):
                continue
            parent, label, offset = None, None, 0
            for _, raw in gold.read_asm(os.path.join(dirpath, name), set(DEFINES)):
                line = raw.strip()
                if not line:
                    continue
                m = GFX_LABEL.match(line)
                if m and not line.startswith("INCBIN"):
                    full = m.group(1)
                    if full.startswith("."):
                        full = (parent or "") + full
                    else:
                        parent = full
                    label, offset = (full if full in table.by_name else None), 0
                    line = m.group(2).strip()
                    if not line:
                        continue
                # `table_width` opens a table of graphics (TypeIconGFX,
                # CategoryIconGFX, Frames): the INCBINs after it are the label's.
                if line.startswith("table_width"):
                    continue
                g = GFX_INCBIN.match(line)
                if not g:
                    label = None
                    continue
                stem, bits, lz = g.group(1), int(g.group(2)[0]), bool(g.group(3))
                if label is None or stem.split("/")[1] in GFX_SKIP:
                    label = None
                    continue
                entry = {"label": label, "file": stem[len("gfx/"):], "bits": bits}
                if offset:
                    entry["offset"] = offset
                if lz:
                    entry["lz"] = True
                rule = rules.get(stem, {})
                if rule.get("columns"):
                    entry["columns"] = True
                if rule.get("altered"):
                    entry["altered"] = True
                png = src.path(stem + ".png")
                if os.path.isfile(png):
                    entry["width"], entry["height"] = png_size(png)
                tiles = tiles_of(stem, bits)
                if not lz:
                    if tiles is None:
                        # Pieces after this one cannot be placed.
                        nxt = sorted(s.address for s in table.by_name.values()
                                     if s.bank == table[label].bank
                                     and s.address > table[label].address + offset)
                        tiles = (nxt[0] - table[label].address - offset) // (8 * bits) if nxt else 0
                        entry["sizeFromSymbols"] = True
                    entry["size"] = tiles * 8 * bits
                key = label if not offset else f"{label}+{offset}"
                out[key] = entry
                if lz or entry.get("sizeFromSymbols"):
                    label = None
                else:
                    offset += entry["size"]
    expect(len(out) > 700, f"only {len(out)} graphics found")
    return out


def data_layout(src):
    """Struct offsets and sizes the Pokemon, move and item stages read rows
    with (constants/pokemon_data_constants.asm, battle_constants.asm,
    item_data_constants.asm, item_constants.asm, tmhm_constants.asm)."""
    c = src.const
    return {
        "baseData": {
            "size": c("BASE_DATA_SIZE"),
            "stats": c("BASE_STATS"), "types": c("BASE_TYPES"),
            "catchRate": c("BASE_CATCH_RATE"), "exp": c("BASE_EXP"),
            "items": c("BASE_ITEMS"), "gender": c("BASE_GENDER"),
            "abilities": c("BASE_ABILITIES"), "growthRate": c("BASE_GROWTH_RATE"),
            "eggGroups": c("BASE_EGG_GROUPS"), "evYields": c("BASE_EV_YIELDS"),
            "tmhm": c("BASE_TMHM"),
        },
        "move": {
            "size": c("MOVE_LENGTH"),
            "animation": c("MOVE_ANIM"), "effect": c("MOVE_EFFECT"),
            "power": c("MOVE_POWER"), "type": c("MOVE_TYPE"),
            "accuracy": c("MOVE_ACC"), "pp": c("MOVE_PP"),
            "chance": c("MOVE_CHANCE"), "category": c("MOVE_CATEGORY"),
        },
        "itemAttributes": {
            "size": c("ITEMATTR_STRUCT_LENGTH"),
            "price": c("ITEMATTR_PRICE"), "effect": c("ITEMATTR_EFFECT"),
            "param": c("ITEMATTR_PARAM"), "pocket": c("ITEMATTR_POCKET"),
            "menus": c("ITEMATTR_HELP"),
        },
        "keyItemAttributes": {
            "size": c("KEYITEMATTR_STRUCT_LENGTH"),
            "permissions": c("KEYITEMATTR_PERMISSIONS"), "menus": c("KEYITEMATTR_HELP"),
        },
        "numTmHmTutor": c("NUM_TM_HM_TUTOR"),
        "numExtPokemon": c("NUM_EXT_POKEMON"),
        "numUniquePokemon": c("NUM_UNIQUE_POKEMON"),
        "alwaysItem2": c("ALWAYS_ITEM_2"),
        "genderUnknown": c("GENDER_UNKNOWN"),
        "hatchUnknown": c("HATCH_UNKNOWN"),
    }


def wild_layout(src, table):
    """Record sizes the encounter stage reads rows with
    (constants/pokemon_data_constants.asm, ram/wramx.asm roam_struct)."""
    c = src.const
    return {
        "grassLength": c("GRASS_WILDDATA_LENGTH"),
        "waterLength": c("WATER_WILDDATA_LENGTH"),
        "numGrassMon": c("NUM_GRASSMON"),
        "numWaterMon": c("NUM_WATERMON"),
        "fishGroupLength": c("FISHGROUP_DATA_LENGTH"),
        "numFishGroups": c("NUM_FISHGROUPS"),
        "numRoamMaps": c("NUM_ROAMMON_MAPS"),
        "levelFromBadges": c("LEVEL_FROM_BADGES"),
        "maxLevel": c("MAX_LEVEL"),
        "roamMonLength": table["wRoamMon2"].address - table["wRoamMon1"].address,
        "numBadges": c("NUM_BADGES"),
    }


def trainer_layout(src):
    """TrainerClassAttributes members, the TRNTYPE_* bits of a party's flags
    byte and the personality masks (constants/trainer_data_constants.asm,
    pokemon_data_constants.asm)."""
    c = src.const
    return {
        "attributesSize": c("NUM_TRAINER_ATTRIBUTES"),
        "item1": c("TRNATTR_ITEM1"), "item2": c("TRNATTR_ITEM2"),
        "baseMoney": c("TRNATTR_BASEMONEY"),
        "aiMoveWeights": c("TRNATTR_AI_MOVE_WEIGHTS"),
        "aiItemSwitch": c("TRNATTR_AI_ITEM_SWITCH"),
        "typeBits": {
            "item": c("TRNTYPE_ITEM"), "evs": c("TRNTYPE_EVS"),
            "dvs": c("TRNTYPE_DVS"), "personality": c("TRNTYPE_PERSONALITY"),
            "nickname": c("TRNTYPE_NICKNAME"), "moves": c("TRNTYPE_MOVES"),
        },
        "numMoves": c("NUM_MOVES"),
        "numStats": c("NUM_STATS"),
        "numTrainerClassPics": c("NUM_TRAINER_CLASS_PICS"),
        "numTrainerPals": c("NUM_TRAINER_PALS"),
        "shinyMask": c("SHINY_MASK"), "abilityMask": c("ABILITY_MASK"),
        "natureMask": c("NATURE_MASK"), "genderMask": c("GENDER_MASK"),
        "phoneContactSize": c("PHONE_CONTACT_SIZE"),
        "specialCallSize": c("SPECIALCALL_SIZE"),
        "bodyDataSize": c("BODY_DATA_SIZE"),
    }


def world_layout(src):
    """Struct sizes and flags the world stages read rows with
    (constants/map_data_constants.asm, script_constants.asm,
    tileset_constants.asm, sprite_data_constants.asm)."""
    c = src.const
    return {
        "mapLength": c("MAP_LENGTH"),
        "sceneScriptSize": c("SCENE_SCRIPT_SIZE"),
        "callbackSize": c("CALLBACK_SIZE"),
        "warpEventSize": c("WARP_EVENT_SIZE"),
        "coordEventSize": c("COORD_EVENT_SIZE"),
        "bgEventSize": c("BG_EVENT_SIZE"),
        "objectEventSize": c("OBJECT_EVENT_SIZE"),
        "bgEventItem": c("BGEVENT_ITEM"),
        "connectionBits": {
            "north": c("NORTH_F"), "south": c("SOUTH_F"),
            "west": c("WEST_F"), "east": c("EAST_F"),
        },
        "tilesetLength": c("TILESET_LENGTH"),
        "noRoofTilesets": c("NO_ROOF_TILESETS"),
        "numRoofs": c("NUM_ROOFS"),
        "roofLength": c("ROOF_LENGTH"),
        "spriteDataLength": c("SPRITEDATA_LENGTH"),
        "inDarkness": c("IN_DARKNESS"),
        "numMapGroups": c("NUM_MAP_GROUPS"),
        "spriteMonIcon": c("SPRITE_MON_ICON"),
        "monExtSpeciesBit": c("MON_EXTSPECIES_F"),
        "snowtopTileset": c("TILESET_SNOWTOP_MOUNTAIN"),
        "owTimeOfDayPals": c("NUM_OW_TIME_OF_DAY_PALS"),
        "owIndividualPals": c("NUM_OW_INDIVIDUAL_PALS"),
        "numDaytimes": c("NUM_DAYTIMES"),
    }


# ------------------------------------------------------------------ generate

def generate(root, symbols_path):
    src = Source(root)
    table = SymbolTable(symbols_path)

    species_order, layout = species(src)
    map_order, map_rows = maps(src)
    classes, members = trainer_classes(src)
    party_counts = trainer_party_counts(src)
    music = labels_after(src, "audio/music_pointers.asm", "Music", r"dba\s+(Music_\w+)$")
    sfx = labels_after(src, "audio/sfx_pointers.asm", "SFX", r"fardw\s+(Sfx_\w+)$")
    cries = labels_after(src, "audio/cry_pointers.asm", "Cries", r"dba\s+(Cry_\w+)$")
    expect(len(cries) == src.const("NUM_CRIES"), "NUM_CRIES mismatch")
    std_labels = labels_after(src, "engine/events/std_scripts.asm", "StdScripts",
                              r"dw\s+(\w+)$")
    texts = text_labels(src)
    graphics = gfx_catalog(src, table)
    expect(len(music) == src.const("NUM_MUSIC_SONGS"), "NUM_MUSIC_SONGS mismatch")
    expect(len(sfx) == src.const("NUM_SFX"), "NUM_SFX mismatch")

    std_names = src.block("std_constants.asm", "pokecenternurse")
    expect(len(std_names) == len(std_labels), "std constants and StdScripts disagree")

    tilesets = named(from_one(src.block("tileset_constants.asm", "TILESET_JOHTO_TRADITIONAL")))
    expect(len(tilesets) == src.const("NUM_TILESETS"), "NUM_TILESETS mismatch")
    move_rows = src.block("move_constants.asm", "ACROBATICS")
    expect(move_rows[0] == "NO_MOVE", "move block does not start at NO_MOVE")
    # Move id 1 is row 0, as in Crystal's moveOrder.  The same const_def runs
    # on into the ANIM_* ids past NUM_ATTACKS; those are not moves.
    moves = named(move_rows[1:src.const("NUM_ATTACKS") + 1])
    sprites = named(src.block("sprite_constants.asm", "SPRITE_CHRIS"))
    anim_ids = battle_anim_ids(src, move_rows)

    constants = {
        "source": f"Rangi42/polishedcrystal {POLISHED_TAG} constants/*.asm",
        "speciesOrder": species_order,
        "species": layout,
        "forms": forms(src, species_order),
        "mapGroups": [map_rows[n] for n in map_order],
        "mapOrder": map_order,
        "tilesetOrder": tilesets,
        "moveOrder": moves,
        "types": {n: v for v, n in enumerate(src.block("type_constants.asm", "NORMAL")) if n},
        "specialTypes": src.const("SPECIAL_TYPES"),
        "moveCategoryOrder": named(src.block("type_constants.asm", "PHYSICAL")),
        "abilityOrder": named(src.block("ability_constants.asm", "NO_ABILITY")),
        "natureOrder": named(src.block("nature_constants.asm", "HARDY")),
        "spriteOrder": sprites,
        "numOverworldSprites": src.const("NUM_OVERWORLD_SPRITES"),
        "spritePokemon": src.const("SPRITE_POKEMON"),
        "spriteVars": src.const("SPRITE_VARS"),
        "environmentOrder": named(src.block("map_data_constants.asm", "TOWN")),
        "paletteOrder": named(src.block("map_data_constants.asm", "PALETTE_AUTO")),
        "fishGroupOrder": named(src.block("map_data_constants.asm", "FISHGROUP_SHORE")),
        "spawnOrder": named(src.block("map_data_constants.asm", "SPAWN_HOME")),
        "signOrder": named(src.block("map_data_constants.asm", "SIGN_WOOD")),
        "world": world_layout(src),
        "dataLayout": data_layout(src),
        "genderOrder": named(src.block("pokemon_data_constants.asm", "GENDER_F0")),
        "hatchOrder": named(src.block("pokemon_data_constants.asm", "HATCH_FASTEST")),
        "evolveTimeOrder": named(src.block("pokemon_data_constants.asm", "TR_ANYTIME")),
        "evolveStatOrder": named(src.block("pokemon_data_constants.asm", "ATK_GT_DEF")),
        "martOrder": named(src.block("mart_constants.asm", "MART_CHERRYGROVE")),
        "martTypeOrder": named(src.block("mart_constants.asm", "MARTTYPE_STANDARD")),
        "roofOrder": named(src.block("tileset_constants.asm", "ROOF_NEW_BARK")),
        "spriteTypeOrder": named(from_one(src.block("sprite_data_constants.asm", "WALKING_SPRITE"))),
        "owPaletteOrder": named(src.block("sprite_data_constants.asm", "PAL_OW_RED")),
        "spriteMovementOrder": named(src.block("map_object_constants.asm", "SPRITEMOVEDATA_STILL")),
        "musicOrder": music,
        "sfxOrder": sfx,
        "cryOrder": cries,
        "creditsStringOrder": named(src.block("credits_constants.asm", "SATOSHI_TAJIRI")),
        # const_def -1, -1: the commands count down from $ff.
        "creditsCommands": {n: src.const(n) & 0xff for n in (
            "CREDITS_END", "CREDITS_WAIT", "CREDITS_SCENE", "CREDITS_CLEAR",
            "CREDITS_MUSIC", "CREDITS_WAIT2", "CREDITS_THEEND")},
        "items": items(src),
        "moveEffectOrder": named(src.block("move_effect_constants.asm", "EFFECT_NORMAL_HIT")),
        "growthRateOrder": named(src.block("pokemon_data_constants.asm", "GROWTH_MEDIUM_FAST")),
        "eggGroupOrder": named(src.block("pokemon_data_constants.asm", "EGG_MONSTER")),
        "evolveMethodOrder": named(src.block("pokemon_data_constants.asm", "EVOLVE_LEVEL")),
        "pocketOrder": named(src.block("item_data_constants.asm", "ITEM")),
        "itemMenuOrder": named(src.block("item_data_constants.asm", "ITEMMENU_NOUSE")),
        "heldEffectOrder": named(src.block("item_data_constants.asm", "HELD_NONE"), "HELD_UNUSED"),
        "trainerClassOrder": classes,
        "trainerClassMembers": members,
        "numTrainerClasses": src.const("NUM_TRAINER_CLASSES"),
        "trainerPartyCounts": party_counts,
        "trainerPalOrder": trainer_pal_order(src),
        "trainerLayout": trainer_layout(src),
        "aiFlagOrder": bit_names(src, "trainer_data_constants.asm", "AI_BASIC_F"),
        "aiItemSwitchOrder": bit_names(src, "trainer_data_constants.asm", "SWITCH_OFTEN_F"),
        "wildLayout": wild_layout(src, table),
        "shapeOrder": named(src.block("pokemon_data_constants.asm", "SHAPE_HEAD")),
        "bodyColorOrder": named(src.block("pokemon_data_constants.asm", "BODY_COLOR_RED")),
        "landmarkOrder": named(src.block("landmark_constants.asm", "NEW_BARK_TOWN")),
        "treeMonSetOrder": named(src.block("pokemon_data_constants.asm", "TREEMON_SET_CITY")),
        "stdScriptOrder": std_labels,
        "stdScriptNames": named(std_names),
        "specialOrder": specials(src),
        "mapCallbackOrder": named(src.block("map_setup_constants.asm", "MAPCALLBACK_TILES"),
                                  "MAPCALLBACK_NONE"),
        "floorOrder": named(src.block("script_constants.asm", "FLOOR_B4F")),
        "decoDescOrder": named(src.block("script_constants.asm", "DECODESC_POSTER")),
        "objectTypeOrder": named(src.block("script_constants.asm", "OBJECTTYPE_SCRIPT")),
        "bgEventOrder": named(src.block("script_constants.asm", "BGEVENT_READ")),
        "hiddenGrottoOrder": from_one(src.block("script_constants.asm", "HIDDENGROTTO_ROUTE_32")),
        "grottoContentOrder": named(src.block("ram_constants.asm", "GROTTO_POKEMON")),
        "hiddenGrottoEvents": {name: src.block("event_flags.asm", name).index(name)
                               for name in ("EVENT_SAW_FIRST_HIDDEN_GROTTO",)},
        # SelectRandomBugContestContestants' ten flags, 1A to 10A in order.
        "bugContestFlags": [src.block("event_flags.asm", "EVENT_BUG_CATCHING_CONTESTANT_1A")
                            .index("EVENT_BUG_CATCHING_CONTESTANT_%dA" % n) for n in range(1, 11)],
        "phoneContactOrder": named(src.block("phone_constants.asm", "PHONE_MOM"), "PHONE_UNUSED"),
        "specialCallOrder": named(src.block("phone_constants.asm", "SPECIALCALL_NONE")),
        "engineFlagOrder": named(src.block("engine_flags.asm", "ENGINE_RADIO_CARD")),
    }
    data = {
        "format": 3,
        "generation": 2,
        "engine": "polished",
        "romSha1": POLISHED_SHA1,
        "constants": constants,
        "maps": map_rows,
        "tilesets": {n: {} for n in tilesets if not n.startswith("UNUSED")},
        "charmap": charmap(src),
        "fontCharmap": font_charmap(src),
        "huffman": huffman(src, table),
        "textCommands": text_commands(src),
        "scriptCommands": script_commands(src),
        "textLabels": texts,
        "graphics": graphics,
        # Not under `constants`: the cart merges those over the engine's
        # (Crystal's) constants, and the engine's animation runner reads
        # Crystal's battleAnim*Order there for Crystal's scripts.
        "battleAnims": dict(battle_anim_constants(src), battleAnimIdOrder=anim_ids),
        "symbols": symbols(table, set(music) | set(sfx) | set(cries) | set(texts) | set(std_labels)
                           | {g["label"] for g in graphics.values()}),
    }
    return data, src


# ------------------------------------------------------------------ outputs

def count(value):
    if isinstance(value, (list, dict)):
        return len(value)
    return value


def write_report(data, src):
    c = data["constants"]
    items_ = c["items"]
    rows = [
        ("Species (ids 1..NUM_SPECIES)", len(c["speciesOrder"]),
         f"{c['species']['numPokemon']} real + EGG ({c['species']['egg']}) + 1 hole"),
        ("Species with forms", len(c["forms"]["bySpecies"]),
         f"{len(c['forms']['regional'])} shared regional forms"),
        ("Maps", len(c["mapOrder"]), f"{max(m['group'] for m in c['mapGroups'])} groups"),
        ("Tilesets", len(c["tilesetOrder"]), ""),
        ("Moves", len(c["moveOrder"]), "ids 1..NUM_ATTACKS"),
        ("Items", len(items_["itemOrder"]) - 1, "without NO_ITEM"),
        ("Key items", len(items_["keyItemOrder"]), ""),
        ("TMs / HMs / tutors", len(items_["tmhmOrder"]),
         f"{items_['numTMs']} TMs, {items_['numHMs']} HMs, {items_['numTutors']} tutors"),
        ("Apricorns, wings, candies", len(items_["apricornOrder"]) + len(items_["wingOrder"])
         + len(items_["candyOrder"]), ""),
        ("Abilities", len(c["abilityOrder"]), "with NO_ABILITY"),
        ("Natures", len(c["natureOrder"]), ""),
        ("Trainer classes", len(c["trainerClassOrder"]), "with TRAINER_NONE"),
        ("Overworld sprites", c["numOverworldSprites"], f"{len(c['spriteOrder'])} ids in all"),
        ("Songs", len(c["musicOrder"]), ""),
        ("Sound effects", len(c["sfxOrder"]), ""),
        ("Std scripts", len(c["stdScriptOrder"]), ""),
        ("Specials", len(c["specialOrder"]), ""),
        ("Script commands", len(data["scriptCommands"]),
         f"{sum(1 for r in data['scriptCommands'] if 'sizes' in r)} of variable size"),
        ("Text commands", len(data["textCommands"]), ""),
        ("Charmap", len(data["charmap"]), "named bytes"),
        ("Text labels", len(data["textLabels"]), ""),
        ("Graphics in the catalogue", len(data["graphics"]),
         f"{sum(1 for g in data['graphics'].values() if g.get('lz'))} compressed"),
        ("Symbols", len(data["symbols"]), ""),
    ]
    lines = [
        "# Polished Crystal 3.3.0 manifest: report",
        "",
        "Generated by `tools/make_polished_manifest.py`; do not edit by hand.",
        "",
        "The manifest comes from an interpreter of Polished's constants "
        "(`tools/polished_asm.py`), which runs `includes.asm` with its macros "
        "instead of reading it with regular expressions. It carries names, "
        "sizes and addresses; no Polished table, text or graphics.",
        "",
        "| What | Rows | Note |",
        "| --- | ---: | --- |",
    ]
    for what, n, note in rows:
        lines.append(f"| {what} | {n} | {note} |")
    variable = [r for r in data["scriptCommands"] if "sizes" in r]
    lines += [
        "",
        "## Script commands of variable size",
        "",
        "The size depends on the macro's arguments; the extractor decodes "
        "them by name.",
        "",
        "| Command | Possible bytes |",
        "| --- | --- |",
    ]
    for r in variable:
        lines.append(f"| `{r['name']}` | {', '.join(str(s) for s in r['sizes'])} |")
    unknown = sorted({u[2] for u in src.asm.unknown})
    lines += [
        "",
        "## What the interpreter does not evaluate",
        "",
        "Lines of `includes.asm` the interpreter skips. None of them affects a "
        "constant in the manifest.",
        "",
        "```",
        *unknown,
        "```",
        "",
    ]
    os.makedirs(os.path.dirname(OUT_REPORT), exist_ok=True)
    with open(OUT_REPORT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--polished",
                        help="polishedcrystal v3.3.0 checkout")
    parser.add_argument("--symbols-only", action="store_true",
                        help="only add STAGE_SYMBOLS labels the existing --out lacks, "
                             "from the .sym (no checkout needed)")
    parser.add_argument("--symbols", required=True,
                        help="polishedcrystal-3.3.0.sym from that checkout's build")
    parser.add_argument("--out", default=OUT_JSON)
    args = parser.parse_args()
    if args.symbols_only:
        with open(args.out, encoding="utf-8") as f:
            data = json.load(f)
        table = SymbolTable(os.path.abspath(args.symbols))
        added = {n: v for n, v in symbols(table, ()).items() if n not in data["symbols"]}
        data["symbols"].update(added)
        with open(args.out, "w", encoding="utf-8", newline="\n") as f:
            json.dump(data, f, ensure_ascii=False, indent=2, sort_keys=True)
            f.write("\n")
        print(f"added {len(added)} symbols to {args.out}: {', '.join(sorted(added))}")
        return
    if not args.polished:
        parser.error("--polished is required")
    root = os.path.abspath(args.polished)
    if not os.path.isfile(os.path.join(root, "includes.asm")):
        raise SystemExit(f"{root} is not a polishedcrystal checkout")
    data, src = generate(root, os.path.abspath(args.symbols))
    with open(args.out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")
    write_report(data, src)
    print(f"wrote {args.out}: {len(data['constants']['speciesOrder'])} species, "
          f"{len(data['maps'])} maps, {len(data['scriptCommands'])} script commands, "
          f"{len(data['symbols'])} symbols")


if __name__ == "__main__":
    main()
