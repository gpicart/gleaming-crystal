#!/usr/bin/env python3
"""tools/public_check.sh and tools/identity_check.sh on a tree and a history
made for the test (docs/dev/public-development-plan.md, PR 1).

    python3 tests/polished_public_checks_test.py

Each case builds a small git repository in a temporary folder with this
repository's tools/ copied in, then runs the check on it and looks at the
exit code and the output. No network, no ROM, no .upstream (public_check runs
with --no-release).
"""
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NICK = "Ca" + "pi"  # split, so this file passes the check it tests
NOREPLY = "13629898+gpicart@users.noreply.github.com"

FAILED = []


def check(name, cond, detail=""):
    print(("ok   " if cond else "FAIL ") + name)
    if not cond:
        FAILED.append(name)
        if detail:
            print("     " + detail.replace("\n", "\n     "))


def git(repo, *args, env=None):
    full = dict(os.environ)
    full.update(env or {})
    return subprocess.run(["git", "-C", repo] + list(args), check=True,
                          capture_output=True, text=True, env=full).stdout


def commit(repo, message, author=("gpicart", NOREPLY), committer=None):
    committer = committer or author
    git(repo, "add", "-A")
    git(repo, "commit", "-q", "--allow-empty", "-m", message, env={
        "GIT_AUTHOR_NAME": author[0], "GIT_AUTHOR_EMAIL": author[1],
        "GIT_COMMITTER_NAME": committer[0], "GIT_COMMITTER_EMAIL": committer[1],
    })
    return git(repo, "rev-parse", "HEAD").strip()


def new_repo():
    repo = tempfile.mkdtemp(prefix="public-check-")
    git(repo, "init", "-q")
    os.makedirs(os.path.join(repo, "tools"))
    for f in ("public_check.sh", "identity_check.sh", "english_scan.py", "english_allow.txt"):
        shutil.copy2(os.path.join(ROOT, "tools", f), os.path.join(repo, "tools", f))
    write(repo, "README.md", "# A game\n\nRead it in English.\n")
    commit(repo, "First commit")
    return repo


def write(repo, path, text, mode="w"):
    full = os.path.join(repo, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, mode) as f:
        f.write(text)


def run(repo, script, *args, env=None):
    full = dict(os.environ)
    for k in ("PR_TITLE", "PR_BODY"):
        full.pop(k, None)
    full.update(env or {})
    p = subprocess.run(["bash", os.path.join(repo, "tools", script)] + list(args),
                       cwd=repo, capture_output=True, text=True, env=full)
    return p.returncode, p.stdout + p.stderr


def public(repo):
    return run(repo, "public_check.sh", "--no-release", repo)


# ------------------------------------------------------------ public_check
repo = new_repo()
code, out = public(repo)
check("public_check: a clean tree passes", code == 0, out)

write(repo, "docs/notes.md", "Esto es una prueba del juego.\n")
code, out = public(repo)
check("public_check: a Spanish line fails", code == 1 and "docs/notes.md:1" in out, out)
os.remove(os.path.join(repo, "docs/notes.md"))

write(repo, "src/a.lua", "-- asked by " + NICK + "\nreturn 1\n")
code, out = public(repo)
check("public_check: the nickname in an untracked file fails", code == 1 and "src/a.lua:1" in out, out)
commit(repo, "a")
code, out = public(repo)
check("public_check: the nickname in a tracked file fails", code == 1 and "src/a.lua:1" in out, out)
write(repo, "src/a.lua", "-- capital letters, escapist\nreturn 1\n")
code, out = public(repo)
check("public_check: a word holding the nickname passes", code == 0, out)

write(repo, "baseroms/game.gbc", "x")
code, out = public(repo)
check("public_check: a ROM by path fails", code == 1 and "baseroms/game.gbc" in out, out)
os.remove(os.path.join(repo, "baseroms/game.gbc"))

write(repo, "tests/fixtures/exp_parity_rom.lua", "return {}\n")
code, out = public(repo)
check("public_check: a ROM fixture not ignored fails", code == 1 and "exp_parity_rom.lua" in out, out)
write(repo, ".gitignore", "tests/fixtures/exp_parity_rom.lua\n")
code, out = public(repo)
check("public_check: a ROM fixture ignored by git passes", code == 0, out)
git(repo, "add", "-f", "tests/fixtures/exp_parity_rom.lua")
code, out = public(repo)
check("public_check: a ROM fixture forced into the index fails", code == 1 and "exp_parity_rom.lua" in out, out)
git(repo, "rm", "-q", "--cached", "tests/fixtures/exp_parity_rom.lua")

write(repo, "big.txt", "a" * (1024 * 1024 + 1))
code, out = public(repo)
check("public_check: a file over 1 MiB fails", code == 1 and "big.txt" in out, out)
os.remove(os.path.join(repo, "big.txt"))

write(repo, "dist/big.txt", "a" * (1024 * 1024 + 1))
write(repo, ".gitignore", "tests/fixtures/exp_parity_rom.lua\ndist/\n")
code, out = public(repo)
check("public_check: an ignored big file passes", code == 0, out)
shutil.rmtree(repo)

# ---------------------------------------------------------- identity_check
repo = new_repo()
code, out = run(repo, "identity_check.sh")
check("identity_check: no-reply author and committer pass", code == 0, out)

base = git(repo, "rev-parse", "HEAD").strip()
commit(repo, "Squash on the website", committer=("GitHub", "noreply@github.com"))
commit(repo, "With the assistant\n\nCo-Authored-By: Claude <noreply@anthropic.com>\n")
commit(repo, "Another contributor", author=("someone", "someone@users.noreply.github.com"))
code, out = run(repo, "identity_check.sh", base + "..HEAD")
check("identity_check: the website's committer, the assistant's line and another no-reply pass", code == 0, out)

bad = commit(repo, "Private author", author=("gpicart", "someone@example.com"),
             committer=("gpicart", NOREPLY))
code, out = run(repo, "identity_check.sh", base + "..HEAD")
check("identity_check: a private author address fails",
      code == 1 and bad[:10] in out and "author address" in out, out)
code, out = run(repo, "identity_check.sh", bad + "..HEAD")
check("identity_check: a range after the bad commit passes", code == 0, out)

bad = commit(repo, "Private committer", committer=("gpicart", "someone@example.com"))
code, out = run(repo, "identity_check.sh", "HEAD~1..HEAD")
check("identity_check: a private committer address fails",
      code == 1 and bad[:10] in out and "committer address" in out, out)

bad = commit(repo, "Nickname in the name", author=(NICK, NOREPLY))
code, out = run(repo, "identity_check.sh", "HEAD~1..HEAD")
check("identity_check: the nickname as a name fails", code == 1 and "author name" in out, out)

bad = commit(repo, "Fix asked by " + NICK.lower())
code, out = run(repo, "identity_check.sh", "HEAD~1..HEAD")
check("identity_check: the nickname in a message fails", code == 1 and "message" in out, out)

bad = commit(repo, "Fix\n\nSigned-off-by: gpicart <someone@example.com>\n")
code, out = run(repo, "identity_check.sh", "HEAD~1..HEAD")
check("identity_check: a private address in a message fails", code == 1 and "someone@example.com" in out, out)

code, out = run(repo, "identity_check.sh", "HEAD..HEAD",
                env={"PR_TITLE": "Add the checks", "PR_BODY": "Requested by **gpicart**\n"})
check("identity_check: a clean pull request text passes", code == 0, out)
code, out = run(repo, "identity_check.sh", "HEAD..HEAD",
                env={"PR_TITLE": "Add the checks", "PR_BODY": "_Requested by **" + NICK + "**_\n"})
check("identity_check: the nickname in the pull request body fails", code == 1 and "PR_BODY" in out, out)
code, out = run(repo, "identity_check.sh", "HEAD..HEAD",
                env={"PR_TITLE": "For " + NICK, "PR_BODY": ""})
check("identity_check: the nickname in the pull request title fails", code == 1 and "PR_TITLE" in out, out)
code, out = run(repo, "identity_check.sh", "no-such-ref")
check("identity_check: an unknown range is an error, not a pass", code == 2, out)
shutil.rmtree(repo)

# ------------------------------------------------- docs/dev's index
# docs/dev/README.md is kept by hand since tools/publish_tree.sh retired
# (docs/dev/public-development-plan.md, PR 2): every plan has its line.
dev = os.path.join(ROOT, "docs", "dev")
index = open(os.path.join(dev, "README.md"), encoding="utf-8").read()
missing = sorted(f for f in os.listdir(dev)
                 if f.endswith("-plan.md") and "(" + f + ")" not in index)
check("docs/dev/README.md lists every plan", not missing, "\n".join(missing))
check("tools/publish_tree.sh is retired",
      not os.path.exists(os.path.join(ROOT, "tools", "publish_tree.sh")))


# ------------------------------------------------- release.sh and CRLF
# A Windows clone has core.autocrlf on; the Release zip must hold the
# committed bytes all the same (1.0.2).  Needs .upstream and luajit, as
# tools/release.sh does; skipped without them.
if os.path.isdir(os.path.join(ROOT, ".upstream")) and shutil.which(os.environ.get("LUA", "luajit")):
    import zipfile
    out = tempfile.mkdtemp()
    env = dict(os.environ, GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="core.autocrlf", GIT_CONFIG_VALUE_0="true")
    p = subprocess.run([os.path.join(ROOT, "tools", "release.sh"), out], cwd=ROOT, env=env,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    zips = [f for f in os.listdir(out) if f.endswith(".zip")]
    check("release.sh builds with core.autocrlf on", p.returncode == 0 and len(zips) == 1, p.stdout[-600:])
    if zips:
        z = zipfile.ZipFile(os.path.join(out, zips[0]))
        crlf = [n for n in z.namelist() if n.endswith((".lua", ".md", ".json")) and b"\r\n" in z.read(n)]
        check("release.sh: no CRLF in the zip with core.autocrlf on", not crlf, "\n".join(crlf[:10]))
    shutil.rmtree(out)
else:
    print("skip release.sh and CRLF (no .upstream or no luajit)")

print(f"public checks: {len(FAILED)} failure(s)")
sys.exit(1 if FAILED else 0)
