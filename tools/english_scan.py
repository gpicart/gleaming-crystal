#!/usr/bin/env python3
"""The public tree is in English (gpicart, 2026-11-16; docs/dev/publishing.md).

    tools/english_scan.py [--allow FILE] <dir or file>...

Reads every text file under the paths given and prints each line that looks
Spanish, as `path:line: text`:

  * a letter only Spanish uses here: á í ó ú ñ ¿ ¡ (and their capitals), or
    an é that is not Pokémon's ("Poké", "POKé");
  * a word from a short list of Spanish words that are not English words,
    as a whole word in any case (`que`, `pero`, `fase`, `capturas`, ...).

The game's own text is the player's ROM's and is never in the tree, so a hit
is a comment, a doc, a name or a test string written here.  A hit that was
looked at and is English (a charmap row, a line about the glyph `á`) is
listed in the allow file (default tools/english_allow.txt) as
`path<TAB>text the line contains`, or `path` alone for a whole file.

Exits 1 when a hit is not allowed, 0 otherwise.  Binary files (a NUL byte in
the first 8 KiB, or not UTF-8) are skipped.
"""
import os
import re
import sys

WORDS = set("""
que los las pero como esto esta está están porque cuando donde dónde también
hay hacer hecho hechos fase fases hilo hilos captura capturas prueba pruebas
partida juego ahora todos nada siempre nunca mañana después aquí eso
muy más sí sobre entre hasta desde cada otro otra mismo misma puede pueden
tiene tienen hace son fue sus nuestro nuestra gracias falla fallo arreglo
versión opciones casa jugador jugadores nivel niveles combate combates
entrenador guardar cambias pantalla isleños guardería medalla opción
isla islas naranja charlas acerca andando seis
una uno unos unas
tanda escalado mentas tambien mas despues aqui manana
opcion jugar sacar mejor peor ganar perder ninguno ninguna
""".split())
# Phase 38 (the audit's B1): Spanish written without its accents slipped
# past the letters above ("tanda de ideas", "escalado-plan", "mentas-plan"),
# so the list has the unaccented spellings of the commonest words too.

# Left out on purpose, being English or code too: "todo" (TODO, the AGENDA's
# filter), "para" (a text box's paragraph command), "del" (the naming
# screen's Del), "ya" ("Smell ya"), "sin" (math.sin).
WORD = re.compile(r"[A-Za-zÁÉÍÓÚÑáéíóúñü]+")
LETTERS = re.compile(r"[áíóúñ¿¡ÁÍÓÚÑ]")
E_ACUTE = re.compile(r"(?<![Pp][Oo][Kk])[éÉ]")


def spanish(line):
    if LETTERS.search(line) or E_ACUTE.search(line):
        return True
    return any(w.lower() in WORDS for w in WORD.findall(line))


def load_allow(path):
    whole, parts = set(), []
    if not path or not os.path.exists(path):
        return whole, parts
    with open(path, encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            if "\t" in line:
                p, text = line.split("\t", 1)
                parts.append((p, text))
            else:
                whole.add(line.strip())
    return whole, parts


def files_under(paths):
    for p in paths:
        if os.path.isfile(p):
            yield p
            continue
        for root, dirs, names in os.walk(p):
            dirs[:] = sorted(d for d in dirs if d != ".git")
            for n in sorted(names):
                yield os.path.join(root, n)


def read_text(path):
    with open(path, "rb") as f:
        data = f.read()
    if b"\0" in data[:8192]:
        return None
    try:
        return data.decode("utf-8")
    except UnicodeDecodeError:
        return None


def main(argv):
    allow_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "english_allow.txt")
    args = argv[1:]
    if args[:1] == ["--allow"]:
        allow_path, args = args[1], args[2:]
    if not args:
        print(__doc__.strip().split("\n\n")[1], file=sys.stderr)
        return 2
    whole, parts = load_allow(allow_path)
    bad = 0
    for path in files_under(args):
        # Paths in the allow file are relative to the scanned directory.
        rel = path
        for a in args:
            if os.path.isdir(a) and path.startswith(a.rstrip("/") + "/"):
                rel = path[len(a.rstrip("/")) + 1:]
        # A file or folder name is checked as a line of its own.
        name_hit = spanish(re.sub(r"[_./-]", " ", rel))
        if name_hit and rel not in whole and not any(p == rel and t == rel for p, t in parts):
            print(f"{rel}: the name")
            bad += 1
        if rel in whole:
            continue
        text = read_text(path)
        if text is None:
            continue
        for i, line in enumerate(text.split("\n"), 1):
            if not spanish(line):
                continue
            if any(p == rel and t in line for p, t in parts):
                continue
            print(f"{rel}:{i}: {line.strip()[:160]}")
            bad += 1
    print(f"english scan: {bad} line(s) not allowed", file=sys.stderr)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
