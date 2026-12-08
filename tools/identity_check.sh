#!/usr/bin/env bash
# No private name or address in this repository's history or pull requests
# (docs/dev/public-development-plan.md, decision 5 and PR 1).
#
#   tools/identity_check.sh [<revision range>]      (default: HEAD, the whole history)
#
# For every commit of the range:
#   * the author's and the committer's address is a GitHub no-reply one
#     (<id>+<login>@users.noreply.github.com or <login>@users.noreply...)
#     or noreply@github.com (the committer of a merge made on the website);
#   * every other address the message holds (a Co-Authored-By or
#     Signed-off-by line) is one of those or noreply@anthropic.com, the
#     assistant's co-author line;
#   * neither the names nor the message hold the author's nickname: the
#     public name is gpicart.
#
# The pull request's title and body, when the environment gives them
# (PR_TITLE, PR_BODY; the CI does), are checked the same way: no nickname,
# and no address but those.
#
# Exit 1 on a finding, each printed as `commit<TAB>what`.
set -euo pipefail
RANGE="${1:-HEAD}"

python3 -I - "$RANGE" <<'PY'
import os, re, subprocess, sys

rng = sys.argv[1]
NICK = re.compile(r"\b" + "ca" + "pi" + r"\b", re.I)  # split, so the file does not match itself
GITHUB = re.compile(r"^(?:[0-9]+\+)?[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?@users\.noreply\.github\.com$", re.I)
EXTRA = {"noreply@github.com"}           # the website's own commits
IN_TEXT = EXTRA | {"noreply@anthropic.com"}  # the assistant's co-author line
EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+")

def identity_ok(addr):
    return bool(GITHUB.match(addr)) or addr.lower() in EXTRA

def text_findings(text):
    out = []
    if NICK.search(text):
        out.append("the author's nickname")
    for addr in sorted(set(EMAIL.findall(text))):
        if not (GITHUB.match(addr) or addr.lower() in IN_TEXT):
            out.append("an address that is not a no-reply one: " + addr)
    return out

SEP, END = "\x1f", "\x1e"
fmt = SEP.join(["%H", "%an", "%ae", "%cn", "%ce", "%B"]) + END
try:
    log = subprocess.run(["git", "log", "--format=" + fmt, rng, "--"],
                         check=True, capture_output=True, text=True).stdout
except subprocess.CalledProcessError as e:
    sys.stderr.write(e.stderr)
    sys.exit(2)

bad = 0
count = 0
def report(who, what):
    global bad
    print(f"{who}\t{what}")
    bad += 1

for rec in log.split(END):
    rec = rec.lstrip("\n")
    if not rec:
        continue
    sha, an, ae, cn, ce, body = rec.split(SEP, 5)
    count += 1
    short = sha[:10]
    for role, name, addr in (("author", an, ae), ("committer", cn, ce)):
        if not identity_ok(addr):
            report(short, f"{role} address is not a no-reply one: {addr}")
        if NICK.search(name):
            report(short, f"{role} name holds the author's nickname")
    for f in text_findings(body):
        report(short, "message: " + f)

checked = f"{count} commit(s) of {rng}"
for var in ("PR_TITLE", "PR_BODY"):
    text = os.environ.get(var)
    if text is None:
        continue
    checked += f", {var}"
    for f in text_findings(text):
        report(var, f)

print(f"identity check: {checked}; {bad} finding(s)", file=sys.stderr)
sys.exit(1 if bad else 0)
PY
