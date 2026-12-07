#!/usr/bin/env python3
"""What a gen1recomp pin move breaks for the cart (phase 35, PR 2).

    tools/upstream_diff.sh OLD NEW

OLD and NEW are two gen1recomp checkouts (directories).  Read from them and
from the cart's own source (cart/main.lua, cart/runtime/, cart/tests/), it prints three
lists, which are the static comparison of 2026-11-15 made repeatable:

  1. patched   engine symbols the cart writes (a function it replaces or
               wraps, a table it swaps) whose definition changed between OLD
               and NEW, or that NEW no longer defines;
  2. strings   ids the cart overrides through the `strings` registry that are
               a literal in OLD's sources and not in NEW's (the line goes
               back to the engine's wording, silently);
  3. gone      engine symbols the cart reads that OLD defines and NEW does not.

Static and approximate, by design: an engine module is a file the cart
requires as `local X = require("src....")`; a symbol is `X.name` in the cart;
a definition is a top-level `function M.name` / `function M:name` / `M.name =`
in the module's file, read down to the `end` or `}` at column 0.  A string id
is the first string of an `override(...)` call's argument row, as the cart's
tables spell them (the ids are loaded from the cart's modules by
tools/upstream_diff_ids.lua, so escapes are the cart's own).

It reads; it never edits either checkout.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REQ = re.compile(r'local\s+(\w+)\s*=\s*require\(\s*["\'](src\.[\w.]+)["\']\s*\)')
WRITE = re.compile(r'^\s*(\w+)\.(\w+)\s*=[^=]')
FUNC_WRITE = re.compile(r'^\s*function\s+(\w+)[.:](\w+)\s*\(')
# Phase 38, PR 2: the cart's patches go through cart/runtime/Patch.lua.
PATCH_WRITE = re.compile(r'Patch\.(?:wrap|replace|add|swap)\(\s*(\w+)\s*,\s*"(\w+)"')
READ = re.compile(r'\b(\w+)\.([A-Za-z_]\w*)')


def cart_files():
    out = [os.path.join(ROOT, "cart", "main.lua")]
    for base, _, names in sorted(os.walk(os.path.join(ROOT, "cart", "runtime"))) + sorted(os.walk(os.path.join(ROOT, "cart", "tests"))):
        for n in sorted(names):
            if n.endswith(".lua"):
                out.append(os.path.join(base, n))
    return out


def module_path(checkout, mod):
    rel = mod.replace(".", "/")
    for cand in (rel + ".lua", rel + "/init.lua"):
        p = os.path.join(checkout, cand)
        if os.path.exists(p):
            return p
    return None


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def definitions(text):
    """name -> its definition text, for the module's top-level symbols."""
    lines = text.split("\n")
    defs = {}
    head = re.compile(r'^(?:function\s+\w+[.:](\w+)\s*\(|(?:\w+)\.(\w+)\s*=[^=])')
    for i, line in enumerate(lines):
        m = head.match(line)
        if not m:
            continue
        name = m.group(1) or m.group(2)
        body = [line]
        opens_block = line.startswith("function") or re.search(r'=\s*function\b', line)
        opens_table = re.search(r'=\s*(setmetatable\()?\{\s*(--.*)?$', line)
        closer = "end" if opens_block else ("}" if opens_table else None)
        if closer:
            for j in range(i + 1, len(lines)):
                body.append(lines[j])
                if lines[j].startswith(closer) and (closer == "}" or lines[j].strip() in ("end", "end)")):
                    break
        defs.setdefault(name, []).append("\n".join(body))
    return {k: "\n\n".join(v) for k, v in defs.items()}


def norm(s):
    return re.sub(r'\s+', ' ', s).strip()


def cart_symbols():
    """(module, name) -> {written: set(files), read: set(files)}."""
    syms = {}
    for path in cart_files():
        text = read(path)
        alias = {a: m for a, m in REQ.findall(text)}
        if not alias:
            continue
        rel = os.path.relpath(path, ROOT)
        for line in text.split("\n"):
            code = line.split("--", 1)[0]
            for pat in (WRITE, FUNC_WRITE):
                m = pat.match(code)
                if m and m.group(1) in alias:
                    syms.setdefault((alias[m.group(1)], m.group(2)), {"written": set(), "read": set()})["written"].add(rel)
            for a, n in PATCH_WRITE.findall(code):
                if a in alias:
                    syms.setdefault((alias[a], n), {"written": set(), "read": set()})["written"].add(rel)
            for a, n in READ.findall(code):
                if a in alias:
                    syms.setdefault((alias[a], n), {"written": set(), "read": set()})["read"].add(rel)
    return syms


def engine_sources(checkout):
    chunks = []
    for base, _, names in os.walk(os.path.join(checkout, "src")):
        for n in names:
            if n.endswith(".lua"):
                chunks.append(read(os.path.join(base, n)))
    return "\n".join(chunks)


def spellings(sid):
    base = sid.replace("\\", "\\\\").replace("\n", "\\n").replace("\v", "\\v").replace("\f", "\\f").replace('"', '\\"')
    hexed = "".join(c if ord(c) < 128 else "".join("\\x%02x" % b for b in c.encode("utf-8")) for c in base)
    return ['"' + base + '"', '"' + hexed + '"']


def registry_symbols(checkout, syms):
    """Phase 38, PR 2: the symbols of docs/dev/seams-index.md (the
    cart's Patch registry at load), added to the source's reading: the
    registry knows patches the source spells through a table the regexes
    cannot follow (engine.Vm, a pcall'd require)."""
    path = os.path.join(ROOT, "docs", "polished", "seams-index.md")
    if not os.path.exists(path):
        return
    for line in read(path).split("\n"):
        m = re.match(r'^\| `([\w.]+)` \| ([^|]+) \|', line)
        if not m:
            continue
        parts = m.group(1).split(".")
        for k in range(len(parts) - 1, 0, -1):
            mod = ".".join(parts[:k])
            if module_path(checkout, mod):
                if k == len(parts) - 1:
                    entry = syms.setdefault((mod, parts[-1]), {"written": set(), "read": set()})
                    entry["written"].update("cart/runtime/%s.lua" % b.strip() for b in m.group(2).split(","))
                break


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    old, new = sys.argv[1], sys.argv[2]
    syms = cart_symbols()
    registry_symbols(old, syms)
    cache = {}

    def defs_of(checkout, mod):
        key = (checkout, mod)
        if key not in cache:
            p = module_path(checkout, mod)
            cache[key] = None if p is None else definitions(read(p))
        return cache[key]

    patched, gone = [], []
    for (mod, name), use in sorted(syms.items()):
        dold, dnew = defs_of(old, mod), defs_of(new, mod)
        if dold is None or name not in dold:
            continue  # the cart's own field on an engine table, or not top-level
        if use["written"]:
            if dnew is None or name not in dnew:
                patched.append((mod, name, "gone", use["written"]))
            elif norm(dold[name]) != norm(dnew[name]):
                a, b = dold[name].count("\n") + 1, dnew[name].count("\n") + 1
                patched.append((mod, name, "changed (%d -> %d lines)" % (a, b), use["written"]))
        elif dnew is None or name not in dnew:
            gone.append((mod, name, use["read"]))

    ids = subprocess.run(["luajit", os.path.join(ROOT, "tools", "upstream_diff_ids.lua")], cwd=ROOT,
                         capture_output=True, check=True).stdout.decode("utf-8", "surrogateescape")
    rows = [r.split("\t", 1) for r in ids.split("\0") if r]
    src_old, src_new = engine_sources(old), engine_sources(new)
    lost = {}
    for owner, sid in rows:
        sid = sid.encode("utf-8", "surrogateescape").decode("utf-8", "replace")
        was = any(s in src_old for s in spellings(sid))
        now = any(s in src_new for s in spellings(sid))
        if was and not now:
            lost.setdefault(owner, []).append(sid)

    total_written = sum(1 for (m, n), u in syms.items() if u["written"] and (defs_of(old, m) or {}).get(n))
    print("## patched: %d of the %d engine symbols the cart writes changed or are gone" % (len(patched), total_written))
    for mod, name, what, files in patched:
        print("%s.%s\t%s\t%s" % (mod, name, what, ", ".join(sorted(files))))
    print()
    print("## strings: %d of %d overridden ids are no longer an engine literal" % (sum(len(v) for v in lost.values()), len(rows)))
    for owner in sorted(lost):
        for sid in lost[owner]:
            print("%s\t%s" % (owner, sid.encode("unicode_escape").decode("ascii")))
    print()
    print("## gone: %d engine symbols the cart reads" % len(gone))
    for mod, name, files in gone:
        print("%s.%s\t%s" % (mod, name, ", ".join(sorted(files))))


if __name__ == "__main__":
    main()
