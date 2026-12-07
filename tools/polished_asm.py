#!/usr/bin/env python3
"""A small RGBDS interpreter for the constants side of polishedcrystal.

tools/make_polished_manifest.py needs the ORDER and the VALUE of thousands of
constants (species, forms, items by list, script commands, charmaps...).  The
pret trees that make_gold_manifest.py reads define those with a handful of
fixed patterns, so it scrapes them with regexes.  Polished Crystal defines
them through its own macros (`trainerclass`, `ext_const`, `ctxtmap`, `const`
inside `rsreset` blocks, `{02X:x}` interpolation...), and a regex per pattern
would be a second, worse copy of each macro.

So this runs the asm instead: it follows `includes.asm`, defines every MACRO
it meets, expands macro calls with their arguments, and evaluates DEF / EQU /
EQUS / `=` / RB, `if` / `elif` / `else`, `rept` / `for`, `charmap` and the
`{...}` interpolation.  Everything that emits bytes (SECTION, db, labels) is
outside its job and ignored.  What it hands back:

  * `symbols`: name -> value (int or str) after the whole run;
  * `events`: every numeric definition in order, with the file, the line and
    the stack of macros it came from, which is how a caller asks "the names
    the `const` macro defined in pokemon_constants.asm, in order";
  * `charmaps`: charmap name -> {string: [byte, ...]};
  * `macros`: name -> body lines, for callers that read a macro's shape
    (tools/make_polished_manifest.py sizes script commands from them).

Nothing here is specific to Polished beyond the defines a build passes; the
reader is clean-room, written from the RGBDS manual, not from rgbds' source.
"""

from __future__ import annotations

import os
import re

__all__ = ["Interpreter", "Unknown", "AsmError"]


class AsmError(Exception):
    pass


class Unknown(Exception):
    """An expression names something this interpreter does not know.

    Labels (BANK(), addresses) are the usual case: they only exist after
    linking, and no constant the manifest needs depends on one.
    """


# ---------------------------------------------------------------- lexing

def strip_comment(line):
    out = []
    quote = None
    i = 0
    while i < len(line):
        ch = line[i]
        if quote:
            out.append(ch)
            if ch == "\\" and i + 1 < len(line):
                out.append(line[i + 1])
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch == '"':
            quote = ch
            out.append(ch)
        elif ch == ";":
            break
        else:
            out.append(ch)
        i += 1
    return "".join(out).rstrip()


def split_args(text):
    """Split macro / directive arguments on top-level commas."""
    args, cur, depth, quote = [], [], 0, None
    i = 0
    while i < len(text):
        ch = text[i]
        if quote:
            cur.append(ch)
            if ch == "\\" and i + 1 < len(text):
                cur.append(text[i + 1])
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch == '"':
            quote = ch
            cur.append(ch)
        elif ch == "(":
            depth += 1
            cur.append(ch)
        elif ch == ")":
            depth -= 1
            cur.append(ch)
        elif ch == "," and depth == 0:
            args.append("".join(cur).strip())
            cur = []
        else:
            cur.append(ch)
        i += 1
    tail = "".join(cur).strip()
    if tail or args:
        args.append(tail)
    return args


def unquote(text):
    text = text.strip()
    if len(text) >= 2 and text[0] == '"' and text[-1] == '"':
        body = text[1:-1]
        return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(
            m.group(1), m.group(1)), body)
    raise AsmError(f"not a string: {text}")


_TOKEN = re.compile(r"""
    (?P<ws>\s+)
  | (?P<hex>\$[0-9A-Fa-f_]+)
  | (?P<oct>&[0-7_]+)
  | (?P<dec>[0-9][0-9_]*(?:\.[0-9]+)?)
  | (?P<str>"(?:\\.|[^"\\])*")
  | (?P<chr>'(?:\\.|[^'\\])+')
  | (?P<id>[A-Za-z_.#@][A-Za-z0-9_.#@]*)
  | (?P<op>\*\*|<<|>>>|>>|<=|>=|==|!=|&&|\|\||[-+*/%&|^~!<>()?:,])
""", re.X)


def tokenize(text):
    out = []
    pos = 0
    prev = None
    while pos < len(text):
        # `%0101` is binary unless it follows something that ends an operand.
        if text[pos] == "%" and (prev is None or prev[0] == "op" and prev[1] != ")"):
            m = re.match(r"%([01_]+)", text[pos:])
            if m:
                tok = ("num", int(m.group(1).replace("_", ""), 2))
                out.append(tok)
                prev = tok
                pos += m.end()
                continue
        m = _TOKEN.match(text, pos)
        if not m:
            raise AsmError(f"cannot read expression at {text[pos:]!r}")
        pos = m.end()
        kind = m.lastgroup
        value = m.group(kind)
        if kind == "ws":
            continue
        if kind == "hex":
            tok = ("num", int(value[1:].replace("_", ""), 16))
        elif kind == "oct":
            tok = ("num", int(value[1:].replace("_", ""), 8))
        elif kind == "dec":
            if "." in value:
                raise Unknown(f"fixed-point literal {value}")
            tok = ("num", int(value.replace("_", "")))
        elif kind == "str":
            tok = ("str", unquote(value))
        elif kind == "chr":
            tok = ("chr", value[1:-1])
        elif kind == "id":
            tok = ("id", value)
        else:
            tok = ("op", value)
        out.append(tok)
        prev = tok
    return out


# RGBDS operator precedence, loosest first (rgbasm(5) "Numeric expressions").
_BINARY = [
    ("||",),
    ("&&",),
    ("==", "!=", "<=", ">=", "<", ">"),
    ("+", "-"),
    ("&", "|", "^"),
    ("<<", ">>", ">>>"),
    ("*", "/", "%"),
    ("**",),
]


def _trunc_div(a, b):
    if b == 0:
        raise AsmError("division by zero")
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


def _apply(op, a, b):
    if op == "||":
        return int(bool(a) or bool(b))
    if op == "&&":
        return int(bool(a) and bool(b))
    if op == "==":
        return int(a == b)
    if op == "!=":
        return int(a != b)
    if op == "<=":
        return int(a <= b)
    if op == ">=":
        return int(a >= b)
    if op == "<":
        return int(a < b)
    if op == ">":
        return int(a > b)
    if op == "+":
        return a + b
    if op == "-":
        return a - b
    if op == "&":
        return a & b
    if op == "|":
        return a | b
    if op == "^":
        return a ^ b
    if op == "<<":
        return a << b
    if op in (">>", ">>>"):
        return a >> b
    if op == "*":
        return a * b
    if op == "/":
        return _trunc_div(a, b)
    if op == "%":
        return a - _trunc_div(a, b) * b
    if op == "**":
        return a ** b
    raise AsmError(op)


class _Parser:
    def __init__(self, tokens, interp):
        self.tokens = tokens
        self.pos = 0
        self.interp = interp

    def peek(self):
        return self.tokens[self.pos] if self.pos < len(self.tokens) else (None, None)

    def take(self):
        tok = self.peek()
        self.pos += 1
        return tok

    def expect(self, value):
        tok = self.take()
        if tok != ("op", value):
            raise AsmError(f"expected {value}, got {tok}")

    def parse(self):
        value = self.ternary()
        if self.pos != len(self.tokens):
            raise AsmError(f"trailing tokens {self.tokens[self.pos:]}")
        return value

    def ternary(self):
        cond = self.binary(0)
        if self.peek() == ("op", "?"):
            self.take()
            a = self.ternary()
            self.expect(":")
            b = self.ternary()
            return a if cond else b
        return cond

    def binary(self, level):
        if level == len(_BINARY):
            return self.unary()
        left = self.binary(level + 1)
        while True:
            kind, value = self.peek()
            if kind == "op" and value in _BINARY[level]:
                self.take()
                right = self.binary(level + 1)
                left = _apply(value, left, right)
            else:
                return left

    def unary(self):
        kind, value = self.peek()
        if kind == "op" and value in ("-", "+", "~", "!"):
            self.take()
            operand = self.unary()
            return {"-": -operand, "+": operand, "~": ~operand,
                    "!": int(not operand)}[value]
        return self.primary()

    def args(self):
        self.expect("(")
        out = []
        if self.peek() == ("op", ")"):
            self.take()
            return out
        while True:
            kind, value = self.peek()
            if kind == "str":
                self.take()
                out.append(value)
            elif kind == "id" and self.tokens[self.pos + 1:self.pos + 2] in (
                    [("op", ",")], [("op", ")")]) and self.interp.is_string(value):
                # A bare EQUS name passed where a function wants a string.
                self.take()
                out.append(self.interp.symbols[value])
            else:
                out.append(self.ternary())
            tok = self.take()
            if tok == ("op", ")"):
                return out
            if tok != ("op", ","):
                raise AsmError(f"bad argument list near {tok}")

    def primary(self):
        kind, value = self.take()
        if kind == "num":
            return value
        if kind == "chr":
            return self.interp.charval(value)
        if kind == "str":
            # A one-character string in an expression is its charmap value.
            return self.interp.charval(value)
        if kind == "op" and value == "(":
            inner = self.ternary()
            self.expect(")")
            return inner
        if kind == "id":
            upper = value.upper()
            if self.peek() == ("op", "(") and upper in _FUNCTIONS:
                if upper in ("DEF", "ISCONST"):
                    self.expect("(")
                    name = self.take()
                    self.expect(")")
                    if upper == "DEF":
                        return int(name[1] in self.interp.symbols
                                   or name[1] in self.interp.macros)
                    try:
                        self.interp.value(name[1])
                        return 1
                    except Unknown:
                        return 0
                return _FUNCTIONS[upper](self.interp, *self.args())
            if upper == "_NARG":
                return self.interp.narg()
            return self.interp.value(value)
        raise AsmError(f"unexpected {kind} {value}")


def _high(_, v):
    return (v >> 8) & 0xFF


def _low(_, v):
    return v & 0xFF


def _strlen(_, s):
    if not isinstance(s, str):
        raise AsmError("STRLEN wants a string")
    return len(s)


def _charval(interp, s, index=None):
    return interp.charval(s if index is None else s, index)


def _unknown(name):
    def fn(*_):
        raise Unknown(name)
    return fn


_FUNCTIONS = {
    "HIGH": _high,
    "LOW": _low,
    "STRLEN": _strlen,
    "CHARVAL": _charval,
    "MIN": lambda _, *v: min(v),
    "MAX": lambda _, *v: max(v),
    "BITWIDTH": lambda _, v: v.bit_length(),
    "DEF": None,
    "ISCONST": None,
    "BANK": _unknown("BANK"),
    "SIZEOF": _unknown("SIZEOF"),
    "STARTOF": _unknown("STARTOF"),
}


# ---------------------------------------------------------------- formatting

def format_value(spec, value):
    """RGBDS `{fmt:symbol}` formatting for the parts Polished uses."""
    m = re.fullmatch(r"([+ ])?(#)?(-)?(0)?(\d+)?(?:\.(\d+))?([duxXbos])?", spec)
    if not m:
        raise AsmError(f"unsupported format {spec!r}")
    sign, prefix, left, zero, width, _, kind = m.groups()
    kind = kind or ("s" if isinstance(value, str) else "d")
    if kind == "s":
        text = str(value)
    else:
        if isinstance(value, str):
            raise AsmError(f"format {spec} on a string")
        if kind in ("u", "x", "X", "b", "o"):
            value &= 0xFFFFFFFF
        text = {"d": str(abs(value)), "u": str(value), "x": f"{value:x}",
                "X": f"{value:X}", "b": f"{value:b}", "o": f"{value:o}"}[kind]
        if prefix:
            text = {"x": "$", "X": "$", "b": "%", "o": "&"}.get(kind, "") + text
        if kind == "d" and value < 0:
            text = "-" + text
        elif sign and kind == "d":
            text = sign + text
    if width:
        w = int(width)
        if left:
            text = text.ljust(w)
        elif zero and kind != "s":
            neg = text.startswith("-")
            body = text[1:] if neg else text
            text = ("-" if neg else "") + body.rjust(w - (1 if neg else 0), "0")
        else:
            text = text.rjust(w)
    return text


# ---------------------------------------------------------------- interpreter

class _Frame:
    __slots__ = ("name", "args", "unique", "shift")

    def __init__(self, name, args, unique):
        self.name = name
        self.args = args
        self.unique = unique
        self.shift = 0


_STATEMENT = re.compile(r"\s*([A-Za-z_.#@\\][\w.#@\\{}:]*)(?::{1,2})?\s*(.*)$")
_IGNORED = {
    "ASSERT", "STATIC_ASSERT", "WARN", "FAIL", "PRINTLN", "PRINT", "OPT",
    "PUSHO", "POPO", "EXPORT", "PURGE", "LOAD", "ENDL", "SECTION", "ENDSECTION",
    "PUSHS", "POPS", "DB", "DW", "DL", "DS", "INCBIN", "ALIGN", "UNION",
    "NEXTU", "ENDU", "INCHARMAP",
}


class Interpreter:
    def __init__(self, root, defines=()):
        self.root = root
        self.symbols = {}
        self.strings = set()
        self.macros = {}
        self.macro_files = {}
        self.events = []
        self.charmaps = {"main": {}}
        self.charmap_order = ["main"]
        self.charmap = "main"
        self.charmap_stack = []
        self.frames = []
        self.unique = 0
        self.block = 0
        self.unknown = []
        self.file = None
        self.lineno = 0
        for name in defines:
            self.define(name, 1)
        self.symbols["_RS"] = 0

    # ---- symbol access

    def is_string(self, name):
        return name in self.strings

    def value(self, name):
        if name in self.symbols:
            v = self.symbols[name]
            if name in self.strings:
                # An EQUS used inside an expression is expanded as text.
                return self.eval(v)
            return v
        raise Unknown(name)

    def narg(self):
        if not self.frames:
            raise AsmError("_NARG outside a macro")
        frame = self.frames[-1]
        return max(0, len(frame.args) - frame.shift)

    def charval(self, text, index=None):
        cmap = self.charmaps[self.charmap]
        if index is not None:
            # CHARVAL(string, index): the index-th byte the string maps to.
            if text in cmap:
                return cmap[text][index]
            raise Unknown(f"CHARVAL({text!r})")
        if text in cmap:
            values = cmap[text]
            return values[0] if len(values) == 1 else values[0]
        if len(text) == 1:
            return ord(text)
        raise Unknown(f"character {text!r}")

    def define(self, name, value, string=False):
        self.symbols[name] = value
        if string:
            self.strings.add(name)
        else:
            self.strings.discard(name)
            self.events.append((name, value, self.file, self.lineno,
                                tuple(f.name for f in self.frames), self.block))

    # ---- expressions

    def eval(self, text):
        text = self.interpolate(text)
        return _Parser(tokenize(text), self).parse()

    def try_eval(self, text):
        try:
            return self.eval(text)
        except Unknown as exc:
            self.unknown.append((self.file, self.lineno, str(exc)))
            return None

    def interpolate(self, text):
        # Innermost first, so `{node_prefix_{02X:x}}` resolves its inside.
        for _ in range(16):
            m = re.search(r"\{([^{}]*)\}", text)
            if not m:
                return text
            inner = m.group(1)
            if ":" in inner:
                spec, name = inner.split(":", 1)
            else:
                spec, name = "", inner
            name = name.strip()
            if name not in self.symbols:
                raise Unknown(name)
            value = self.symbols[name]
            if name in self.strings:
                text = text[:m.start()] + (format_value(spec, value) if spec else value) + text[m.end():]
            else:
                text = text[:m.start()] + (format_value(spec, value) if spec else "$" + format(value & 0xFFFFFFFF, "X")) + text[m.end():]
        raise AsmError("interpolation too deep")

    # ---- macro arguments

    def substitute(self, line):
        if not self.frames:
            return line
        frame = self.frames[-1]
        args = frame.args[frame.shift:]

        def arg(n):
            return args[n - 1] if 0 < n <= len(args) else ""

        def repl(m):
            token = m.group(1)
            if token == "@":
                return f"_u{frame.unique}"
            if token == "#":
                return ", ".join(args)
            if token.startswith("<"):
                inner = token[1:-1]
                n = int(inner) if inner.lstrip("-").isdigit() else self.eval(inner)
                return arg(n)
            if token.isdigit():
                return arg(int(token))
            return "\\" + token
        return re.sub(r"\\(@|#|<[^>]+>|[1-9])", repl, line)

    # ---- files

    def path(self, name):
        return os.path.join(self.root, name)

    def run_file(self, name):
        with open(self.path(name), encoding="utf-8") as f:
            raw = f.read().split("\n")
        lines = []
        pending = ""
        for i, line in enumerate(raw, 1):
            line = strip_comment(line)
            if line.endswith("\\") and not line.endswith("\\\\"):
                pending += line[:-1]
                continue
            lines.append((i, pending + line))
            pending = ""
        saved = (self.file, self.lineno)
        self.file = name
        self.run_lines(lines)
        self.file, self.lineno = saved

    # ---- the statement loop

    def run_lines(self, lines):
        i = 0
        cond = []  # stack of [taking, any_taken, parent_taking]
        while i < len(lines):
            self.lineno, raw = lines[i]
            i += 1
            line = self.substitute(raw).strip()
            if not line:
                continue
            word = line.split(None, 1)[0].rstrip(":").upper()
            rest = line[len(line.split(None, 1)[0]):].strip()
            active = all(c[0] for c in cond)

            if word == "IF":
                if active:
                    taking = bool(self.cond(rest))
                    cond.append([taking, taking, True])
                else:
                    cond.append([False, True, False])
                continue
            if word == "ELIF":
                top = cond[-1]
                if top[2] and not top[1]:
                    taking = bool(self.cond(rest))
                    top[0], top[1] = taking, taking
                else:
                    top[0] = False
                continue
            if word == "ELSE":
                top = cond[-1]
                top[0] = top[2] and not top[1]
                top[1] = True
                continue
            if word == "ENDC":
                cond.pop()
                continue
            if word in ("MACRO", "MACRO?", "REPT", "FOR"):
                # Collect the block body, minding nesting, before deciding.
                body, i = self.collect(lines, i, word)
                if not active:
                    continue
                if word.startswith("MACRO"):
                    name = rest.strip().rstrip(":")
                    self.macros[name] = body
                    self.macro_files[name] = self.file
                elif word == "REPT":
                    count = self.eval(rest)
                    try:
                        for _ in range(count):
                            self.unique += 1
                            self.run_block(body)
                    except _Break:
                        pass
                else:
                    self.run_for(rest, body)
                continue
            if not active:
                continue
            if word == "BREAK":
                raise _Break()
            if word == "SHIFT":
                self.frames[-1].shift += self.eval(rest) if rest else 1
                continue
            try:
                self.statement(line)
            except (AsmError, Unknown) as exc:
                self.unknown.append((self.file, self.lineno, f"{type(exc).__name__}: {exc}"))
        if cond:
            raise AsmError(f"{self.file}: unterminated if")

    def run_block(self, body):
        self.run_lines(body)

    def run_for(self, rest, body):
        args = split_args(rest)
        var = args[0]
        nums = [self.eval(a) for a in args[1:]]
        if len(nums) == 1:
            start, stop, step = 0, nums[0], 1
        elif len(nums) == 2:
            start, stop, step = nums[0], nums[1], 1
        else:
            start, stop, step = nums
        v = start
        try:
            while (v < stop) if step > 0 else (v > stop):
                self.define(var, v)
                self.unique += 1
                self.run_lines(body)
                v += step
        except _Break:
            pass

    def collect(self, lines, i, opener):
        depth = 1
        body = []
        while i < len(lines):
            lineno, raw = lines[i]
            i += 1
            word = (raw.strip().split(None, 1) or [""])[0].upper()
            if word in ("MACRO", "MACRO?") and opener.startswith("MACRO"):
                depth += 1
            elif word in ("REPT", "FOR") and not opener.startswith("MACRO"):
                depth += 1
            elif word == "ENDM" and opener.startswith("MACRO"):
                depth -= 1
            elif word == "ENDR" and not opener.startswith("MACRO"):
                depth -= 1
            if depth == 0:
                return body, i
            body.append((lineno, raw))
        raise AsmError(f"{self.file}: {opener} without its end")

    def cond(self, text):
        try:
            return self.eval(text)
        except Unknown as exc:
            self.unknown.append((self.file, self.lineno, f"if: {exc}"))
            return 0

    def statement(self, line):
        m = re.match(r"(?i)(?:re)?def\s+(.*)$", line)
        if m:
            return self.definition(m.group(1), line.lower().startswith("redef"))
        # `NAME EQU value` / `NAME = value` without DEF (older RGBDS syntax).
        m = re.match(r"([A-Za-z_][\w.#@]*)\s+(EQU|EQUS|=|RB|RW|RL)\b(.*)$", line, re.I)
        if m and m.group(1).upper() not in ("DEF", "REDEF"):
            return self.definition(line, False)
        first, _, rest = line.partition(" ")
        first = self.interpolate(first) if "{" in first else first
        rest = rest.strip()
        upper = first.upper()
        if first.endswith(":"):
            return  # a label
        if upper in _IGNORED:
            return
        if upper == "INCLUDE":
            return self.run_file(unquote(rest))
        if upper == "CHARMAP":
            args = split_args(rest)
            key = unquote(args[0])
            values = [self.eval(a) for a in args[1:]]
            self.charmaps[self.charmap][key] = values
            return
        if upper == "NEWCHARMAP":
            args = split_args(rest)
            name = args[0]
            base = dict(self.charmaps[args[1]]) if len(args) > 1 else {}
            self.charmaps[name] = base
            self.charmap_order.append(name)
            self.charmap = name
            return
        if upper == "SETCHARMAP":
            self.charmap = rest.strip()
            return
        if upper == "PUSHC":
            self.charmap_stack.append(self.charmap)
            if rest:
                self.charmap = rest.strip()
            return
        if upper == "POPC":
            self.charmap = self.charmap_stack.pop()
            return
        if upper == "RSRESET":
            self.symbols["_RS"] = 0
            return
        if upper == "RSSET":
            self.symbols["_RS"] = self.eval(rest)
            return
        if first in self.macros:
            return self.call(first, split_args(rest) if rest else [])
        if first in self.strings:
            # An EQUS used as a statement expands into that statement.
            return self.statement((self.symbols[first] + " " + rest).strip())
        self.unknown.append((self.file, self.lineno, f"statement: {first}"))

    def definition(self, text, redef):
        text = text.strip()
        m = re.match(r"([^\s=]+)\s*(EQUS|EQU|=|\+=|-=|\*=|/=|\|=|&=|<<=|>>=|RB|RW|RL)\s*(.*)$",
                     text, re.I)
        if not m:
            raise AsmError(f"{self.file}:{self.lineno}: bad DEF {text}")
        name, op, expr = m.group(1), m.group(2).upper(), m.group(3).strip()
        if "{" in name:
            name = self.interpolate(name)
        if op == "EQUS":
            if expr.startswith("#"):
                # Raw string: #"..." or #name.
                raw = expr[1:].strip()
                value = unquote(raw) if raw.startswith('"') else self.symbols[raw]
            else:
                value = unquote(self.interpolate(expr)) if '"' in expr else str(self.eval(expr))
            self.define(name, value, string=True)
            return
        if op in ("RB", "RW", "RL"):
            size = self.eval(expr) if expr else 1
            unit = {"RB": 1, "RW": 2, "RL": 4}[op]
            self.define(name, self.symbols["_RS"])
            self.symbols["_RS"] += size * unit
            return
        if op in ("EQU", "="):
            value = self.try_eval(expr)
            if value is None:
                self.symbols.pop(name, None)
                return
            self.define(name, value)
            return
        current = self.symbols.get(name)
        operand = self.try_eval(expr)
        if current is None or operand is None:
            self.symbols.pop(name, None)
            return
        self.define(name, _apply(op[:-1], current, operand))

    def call(self, name, args):
        if name == "const_def":
            # Each const_def opens a numbering of its own; events carry the
            # count so a caller can pull one block out of a file that stacks
            # several (script_constants.asm has a dozen).
            self.block += 1
        self.unique += 1
        self.frames.append(_Frame(name, args, self.unique))
        try:
            self.run_lines(self.macros[name])
        except _Break:
            pass
        finally:
            self.frames.pop()

    # ---- queries

    def defined_in(self, filename, macro=None):
        """Numeric definitions made while running `filename`, in order.

        With `macro`, only those made inside a call to that macro (at any
        depth), which separates `const FOO` rows from the DEFs around them.
        """
        out = []
        for name, value, file, _, stack, _ in self.events:
            if file != filename:
                continue
            if macro is not None and macro not in stack:
                continue
            out.append((name, value))
        return out


    def const_block(self, filename, first, stop=None, macro="const"):
        """One const_def block as an id-indexed list of names.

        `first` is any name the block's `const` rows define; the list starts
        at value 0 and holes (const_skip, const_next) are None.  `stop` ends
        the block early at that name (exclusive).
        """
        rows = [e for e in self.events if e[2] == filename and e[4]
                and e[4][-1] == macro and e[0] not in _COUNTERS]
        start = next((e for e in rows if e[0] == first), None)
        if start is None:
            raise AsmError(f"{filename}: no `{macro} {first}`")
        out = []
        for name, value, _, _, _, block in rows:
            if block != start[5]:
                continue
            if name == stop:
                break
            while len(out) <= value:
                out.append(None)
            out[value] = name
        return out


# The counters the const macros keep for themselves (macros/const.asm).
_COUNTERS = {"const_value", "const_inc"}


class _Break(Exception):
    pass


def run_constants(root, defines=()):
    """Run polishedcrystal's includes.asm: every constant and macro."""
    interp = Interpreter(root, defines)
    interp.run_file("includes.asm")
    return interp
