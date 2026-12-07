#!/usr/bin/env python3
"""The content half of tools/audit.sh: scans git blobs for ROM bytes,
caches and Polished Crystal's text.

    tools/audit_scan.py --ours REV [--rom FILE]... [--cache DIR] [--all]

Reads blob ids and paths from `git rev-list --objects` itself and checks:

  * every blob in the whole history (--all) or only the blobs our own
    commits added (REV..every ref) for
      - the Game Boy header's Nintendo logo (any GB/GBC ROM or a dump of one),
      - a cache's marker file (`rom-cache-v<N>-polished:<sha1>` alone in a
        file, as an extracted cache's *.complete files are),
      - with --rom: any 32 consecutive bytes of that ROM.  The ROM is indexed
        by every 16-byte window that has at least 8 distinct byte values and is
        not a counting run (zeros, fills, blank tiles and alphabets say
        nothing), and a blob is
        read at a stride of 16, and two windows in a row are a finding: a
        copied run of 47 bytes or more is found wherever it starts (a lone
        window is a constant both happen to hold);
  * with --cache (the cart's extracted Polished cache, polished-vNN): the
    text of the blobs our own commits added, for a string of the cache's
    data/generated/*.lua copied whole or in part (dialogue,
    names, descriptions), after both sides drop control codes ({PROMPT}...),
    escapes and line breaks.  The cache is indexed by every 40-character
    window and a blob is read at a stride of 8, so a run of 47 characters or
    more is found.

It prints one line per finding, `KIND<TAB>path<TAB>blob<TAB>detail`, and a
summary on stderr.  Exit status 0 always: tools/audit.sh decides what fails.
Nothing it reads is written anywhere.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

NINTENDO_LOGO = bytes.fromhex(
    "CEED6666CC0D000B03730083000C000D0008111F8889000E"
    "DCCC6EE6DDDDD999BBBB67636E0EECCCDDDC999FBBB9333E"
)
# A cache's "complete" marker files hold one line each, nothing else.
CACHE_MARKERS = re.compile(
    rb"\A(cart-convert-v\d+:)?rom-cache-v\d+-[a-z0-9_]+:[0-9a-f]{40}\s*\Z"
)
WINDOW = 16
RUN = 2
TEXT_WINDOW = 40
TEXT_STRIDE = 8


def git(*args: str) -> bytes:
    return subprocess.run(["git", *args], check=True, capture_output=True).stdout


def blobs(revs: list[str]) -> dict[str, str]:
    """blob id -> one path it was seen at, for every blob reachable from revs."""
    out: dict[str, str] = {}
    listing = git("rev-list", "--objects", *revs).decode("utf-8", "replace")
    ids = []
    paths = {}
    for line in listing.splitlines():
        oid, _, path = line.partition(" ")
        if path:
            ids.append(oid)
            paths[oid] = path
    if not ids:
        return out
    kinds = git_batch_check(ids)
    for oid in ids:
        if kinds.get(oid) == "blob" and oid not in out:
            out[oid] = paths[oid]
    return out


def git_batch_check(ids: list[str]) -> dict[str, str]:
    proc = subprocess.run(
        ["git", "cat-file", "--batch-check=%(objectname) %(objecttype)"],
        input="\n".join(ids).encode(), check=True, capture_output=True,
    )
    kinds = {}
    for line in proc.stdout.decode().splitlines():
        oid, kind = line.split(" ", 1)
        kinds[oid] = kind
    return kinds


def read_blobs(ids: list[str]):
    """Yields (id, bytes) through one `git cat-file --batch`."""
    proc = subprocess.Popen(
        ["git", "cat-file", "--batch"], stdin=subprocess.PIPE, stdout=subprocess.PIPE
    )
    assert proc.stdin and proc.stdout
    for oid in ids:
        proc.stdin.write(oid.encode() + b"\n")
        proc.stdin.flush()
        header = proc.stdout.readline().split()
        size = int(header[2])
        data = proc.stdout.read(size)
        proc.stdout.read(1)
        yield oid, data
    proc.stdin.close()
    proc.wait()


def rom_index(path: Path) -> dict[bytes, int]:
    """Every telling 16-byte window of the ROM -> where it first is."""
    rom = path.read_bytes()
    index: dict[bytes, int] = {}
    for i in range(len(rom) - WINDOW + 1):
        w = rom[i : i + WINDOW]
        # A run like "ABCDEFGH..." is in every font table, not a copy.
        if len(set(w)) >= 8 and not all(w[k + 1] - w[k] == 1 for k in range(WINDOW - 1)):
            index.setdefault(w, i)
    return index


CONTROL = re.compile(r"\{[A-Z_0-9 ]*\}|\\[0-9]{1,3}|\\[nrtvfab]|<[A-Z_]+>")
NOT_PROSE = re.compile(r"ROM:|[+_=\[\]]|\.(asm|lua|md)\b")
CAMEL = re.compile(r"\b[A-Z][a-z]+[A-Z][A-Za-z]*\b")
LUA_STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')


def normalize(text: str) -> str:
    text = CONTROL.sub(" ", text)
    return " ".join(text.split())


def text_index(cache: Path) -> set[str]:
    index: set[str] = set()
    for f in sorted((cache / "data" / "generated").glob("*.lua")):
        for m in LUA_STRING.finditer(f.read_text("utf-8", "replace")):
            s = normalize(m.group(1))
            # Only the game's prose: not the provenance notes the extractor
            # writes next to its data ("ROM:Label + Label"), which are ours.
            if len(s) < TEXT_WINDOW or " " not in s or NOT_PROSE.search(s):
                continue
            if len(CAMEL.findall(s)) >= 2:
                continue
            for i in range(len(s) - TEXT_WINDOW + 1):
                index.add(s[i : i + TEXT_WINDOW])
    return index


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ours", required=True, help='the last commit that is not ours ("none": every commit is ours)')
    ap.add_argument("--rom", action="append", default=[], type=Path)
    ap.add_argument("--cache", type=Path)
    ap.add_argument("--all", action="store_true", help="byte checks on the whole history")
    args = ap.parse_args()

    ours = blobs(["--all"] if args.ours == "none" else ["--all", "--not", args.ours])
    every = blobs(["--all"]) if args.all else ours
    print(f"blobs: {len(every)} scanned for bytes, {len(ours)} of them ours", file=sys.stderr)

    roms = [(p.name, rom_index(p)) for p in args.rom]
    texts = text_index(args.cache) if args.cache else set()
    if args.cache:
        print(f"text index: {len(texts)} windows of {TEXT_WINDOW} characters", file=sys.stderr)

    found = 0
    for oid, data in read_blobs(list(every)):
        path = every[oid]
        if NINTENDO_LOGO in data:
            print(f"ROM-HEADER\t{path}\t{oid}\tthe Nintendo logo at {data.find(NINTENDO_LOGO):#x}")
            found += 1
        m = CACHE_MARKERS.search(data)
        if m:
            print(f"CACHE-MARKER\t{path}\t{oid}\t{m.group(0).decode()}")
            found += 1
        for name, index in roms:
            hits, run, longest, last = 0, 0, 0, None
            for i in range(0, len(data) - WINDOW + 1, WINDOW):
                at = index.get(data[i : i + WINDOW])
                if at is None:
                    run, last = 0, None
                    continue
                hits += 1
                # In a row in the blob AND in the ROM.
                run = run + 1 if last is not None and at == last + WINDOW else 1
                last = at
                longest = max(longest, run)
            # A copy is a run: two windows in a row (47 bytes or more).  A
            # lone window is a constant both happen to hold (an HTTP header
            # in the mobile adapter's code, a table in a DLL).
            if longest >= RUN:
                print(f"ROM-BYTES\t{path}\t{oid}\t{hits} windows of 16 bytes from {name}, "
                      f"{longest} in a row")
                found += 1
        if texts and oid in ours:
            try:
                s = normalize(data.decode("utf-8"))
            except UnicodeDecodeError:
                continue
            seen = []
            for i in range(0, len(s) - TEXT_WINDOW + 1, TEXT_STRIDE):
                w = s[i : i + TEXT_WINDOW]
                if w in texts and not (seen and seen[-1][1] > i - TEXT_WINDOW):
                    seen.append((w, i))
            seen = [w for w, _ in seen]
            if seen:
                print(f"ROM-TEXT\t{path}\t{oid}\t{len(seen)}: " + " | ".join(seen[:3]))
                found += 1
    print(f"findings: {found}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
