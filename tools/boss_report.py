#!/usr/bin/env python3
"""The boss report (docs/dev/boss-sets-plan.md): reads a tools/boss_report.sh
run (seedN.tsv from tools/ai_audit.lua's human policy, teams.tsv, sets.json)
and prints, per boss battle and DIFFICULTY: the AI's wins over the seeds,
the player's Pokemon knocked out, each set move's uses against its chances
(a dead slot is under DEAD percent of them), the moves that failed and the
switches.  With --base, every number reads before -> after; with --page, the
review page: each boss's old team beside the new one.

    python3 tools/boss_report.py DIR [--base DIR] [--page FILE.html] [--tactics]

--tactics reads a run on tools/boss_tactics.lua's test teams and prints the
tactics list: how the AI plays each tactic's moves.
"""
import argparse
import collections as C
import csv
import glob
import html
import json
import os

DEAD = 3.0  # percent: a set move used in fewer of its chances is a dead slot
MIN_CHANCES = 10


def load_runs(d):
    rows = []
    for path in sorted(glob.glob(os.path.join(d, "seed*.tsv"))):
        seed = os.path.basename(path)[4:-4]
        with open(path) as f:
            for r in csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE):
                r["seed"] = seed
                rows.append(r)
    return rows


def load_teams(d):
    path = os.path.join(d, "teams.tsv")
    out = C.OrderedDict()
    if not os.path.exists(path):
        return out
    with open(path) as f:
        for r in csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE):
            key = (r["diff"], r["member"])
            slot = int(r["slot"])
            team = out.setdefault(key, {})
            team.setdefault(slot, r)
    return {k: [v[i] for i in sorted(v)] for k, v in out.items()}


def load_sets(d):
    path = os.path.join(d, "sets.json")
    return {t["id"]: t for t in json.load(open(path))} if os.path.exists(path) else {}


def measure(rows):
    """Per (diff, member): battles, AI wins, KOs, turns, moves, failed, switches."""
    out = C.OrderedDict()
    for r in rows:
        key = (r["diff"], r["member"])
        m = out.setdefault(key, {"battles": 0, "wins": 0, "kos": 0, "turns": 0, "switches": 0, "items": 0,
                                 "chances": C.Counter(), "uses": C.Counter(), "failed": C.Counter(),
                                 "badges": r["badges"], "class": r["class"]})
        if r["act"] == "END":
            m["battles"] += 1
            if int(r["pAlive"]) == 0:
                m["wins"] += 1
            m["kos"] += int(r.get("pTeam") or 6) - int(r["pAlive"])
            m["turns"] += int(r["turn"])
            continue
        if r["act"] == "switch":
            m["switches"] += 1
        elif r["act"] == "item":
            m["items"] += 1
        elif r["act"] == "move" and r["chosen"]:
            sp = r["eSpecies"]
            for part in (r["scores"] or "").split("|"):
                if part:
                    m["chances"][(sp, part.split(":")[0])] += 1
            m["uses"][(sp, r["chosen"])] += 1
            if "failed" in r["result"] or "immune" in r["result"]:
                m["failed"][(sp, r["chosen"])] += 1
    return out


def pct(a, b):
    return 100.0 * a / b if b else 0.0


def fmt_rate(m):
    return "%d/%d (%d%%)" % (m["wins"], m["battles"], round(pct(m["wins"], m["battles"])))


def dead_slots(m):
    dead = []
    for (sp, mv), n in sorted(m["chances"].items()):
        if n >= MIN_CHANCES and pct(m["uses"][(sp, mv)], n) < DEAD:
            dead.append("%s %s %d/%d" % (sp, mv, m["uses"][(sp, mv)], n))
    return dead


def bands(meas, diff):
    """The AI's wins per badge band over the battles of the run."""
    out = C.OrderedDict()
    for (d, _), m in meas.items():
        if d != diff:
            continue
        b = int(m["badges"])
        band = "0" if b == 0 else "1-2" if b <= 2 else "3-4" if b <= 4 else "5-7" if b <= 7 else "8" if b == 8 else "9+"
        w = out.setdefault(band, [0, 0])
        w[0] += m["wins"]
        w[1] += m["battles"]
    return out


def report(after, before=None):
    for diff in sorted({d for d, _ in after}):
        print("=" * 78)
        print("DIFFICULTY %s" % diff)
        ba, bb = bands(after, diff), bands(before or {}, diff)
        for band, (w, n) in ba.items():
            line = "  AI wins, %s badges: %d/%d (%d%%)" % (band, w, n, round(pct(w, n)))
            if band in bb:
                w0, n0 = bb[band]
                line = "  AI wins, %s badges: %d/%d (%d%%) -> %d/%d (%d%%)" % (band, w0, n0, round(pct(w0, n0)), w, n,
                                                                            round(pct(w, n)))
            print(line)
        for (d, member), m in after.items():
            if d != diff:
                continue
            b = (before or {}).get((d, member))
            n = max(1, m["battles"])
            line = "%-12s %d badges  AI wins %s  player KOs %.1f  turns %.1f  switches %d" % (
                member, int(m["badges"]), fmt_rate(m), m["kos"] / n, m["turns"] / n, m["switches"])
            if b:
                nb = max(1, b["battles"])
                line = "%-12s %d badges  AI wins %s -> %s  player KOs %.1f -> %.1f  turns %.1f -> %.1f" % (
                    member, int(m["badges"]), fmt_rate(b), fmt_rate(m), b["kos"] / nb, m["kos"] / n, b["turns"] / nb,
                    m["turns"] / n)
            print(line)
            dead = dead_slots(m)
            if dead:
                print("    dead slots (under %d%% of their chances): %s" % (DEAD, "; ".join(dead)))
            failed = ["%s %s %d/%d" % (sp, mv, k, m["uses"][(sp, mv)]) for (sp, mv), k in sorted(m["failed"].items())]
            if failed:
                print("    failed or immune: %s" % "; ".join(failed))


# ------------------------------------------------------------------ the page
CSS = """
:root { --bg:#fbfaf7; --fg:#1d1d1f; --muted:#6b6b70; --card:#ffffff; --line:#e4e1da; --new:#0f6b4f; --old:#8a5a00;
  --chg:#fff2cc; --chgfg:#6b4e00; --bad:#a3261b; }
@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) { --bg:#16161a; --fg:#ececf0; --muted:#9a9aa3;
  --card:#1f1f25; --line:#33333b; --new:#5fd3a6; --old:#e0b25a; --chg:#3a3218; --chgfg:#f3d98a; --bad:#ff8a7a; } }
:root[data-theme="dark"] { --bg:#16161a; --fg:#ececf0; --muted:#9a9aa3; --card:#1f1f25; --line:#33333b; --new:#5fd3a6;
  --old:#e0b25a; --chg:#3a3218; --chgfg:#f3d98a; --bad:#ff8a7a; }
* { box-sizing:border-box; }
body { margin:0; background:var(--bg); color:var(--fg); font:15px/1.45 system-ui, -apple-system, "Segoe UI", sans-serif; }
main { max-width:1100px; margin:0 auto; padding:24px 16px 64px; }
h1 { font-size:24px; margin:0 0 4px; } h2 { font-size:19px; margin:32px 0 4px; }
.sub { color:var(--muted); margin:0 0 16px; }
.plan { margin:4px 0 12px; }
.grid { display:grid; grid-template-columns:1fr 1fr; gap:12px; }
@media (max-width:760px) { .grid { grid-template-columns:1fr; } }
.side { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:10px 12px; overflow-x:auto; }
.side h3 { margin:0 0 6px; font-size:14px; text-transform:uppercase; letter-spacing:.04em; }
.old h3 { color:var(--old); } .new h3 { color:var(--new); }
table { border-collapse:collapse; width:100%; font-size:13px; }
td { padding:4px 6px; border-top:1px solid var(--line); vertical-align:top; }
td.sp { font-weight:600; white-space:nowrap; }
.mv { color:var(--muted); }
tr.chg td { background:var(--chg); color:var(--chgfg); }
.why { font-size:12px; font-style:italic; }
.rate { font-variant-numeric:tabular-nums; }
.bands td { font-variant-numeric:tabular-nums; }
.warn { color:var(--bad); font-weight:600; }
"""


def nice(s):
    return s.replace("__", ". ").replace("_", " ").title() if s else ""


def team_table(rows, changed=None, why=None):
    out = ["<table>"]
    for r in rows:
        sp = r["species"]
        cls = ' class="chg"' if changed and sp in changed else ""
        extra = ""
        if why and sp in why:
            extra = '<div class="why">was %s: %s</div>' % (html.escape(nice(why[sp][0])), html.escape(why[sp][1]))
        out.append('<tr%s><td class="sp">%s %s</td><td>%s<br>%s · %s</td><td class="mv">%s</td></tr>' % (
            cls, html.escape(nice(sp)), html.escape(r["level"]), html.escape(nice(r["item"]) or "no item"),
            html.escape(nice(r["ability"])), html.escape(nice(r["nature"])),
            html.escape(", ".join(nice(x) for x in r["moves"].split(",") if x)) + extra))
    out.append("</table>")
    return "\n".join(out)


def page(path, after, before, teams_a, teams_b, sets):
    parts = ["<!doctype html><html lang=en><head><meta charset=utf-8>",
             '<meta name=viewport content="width=device-width,initial-scale=1">',
             "<title>Boss teams review</title><style>%s</style></head><body><main>" % CSS,
             "<h1>Boss teams review</h1>",
             '<p class="sub">Hard, the battle as it starts (the team at the badges it is met with). Old: the team on '
             'the commit before. New: the written team. A highlighted row is a species change.</p>']
    diffs = sorted({d for d, _ in after})
    parts.append("<h2>AI wins against the simulated player, by badge band</h2>")
    parts.append('<table class="bands"><tr><td></td>%s</tr>' % "".join("<td>%s before</td><td>%s after</td>" % (d, d)
                                                                    for d in diffs))
    band_names = []
    for d in diffs:
        for b in bands(after, d):
            if b not in band_names:
                band_names.append(b)
    for band in band_names:
        cells = []
        for d in diffs:
            for meas in (before or {}, after):
                w = bands(meas, d).get(band)
                txt = "%d/%d (%d%%)" % (w[0], w[1], round(pct(*w))) if w else "–"
                if w and w[1] and w[0] == w[1]:
                    txt = '<span class="warn">%s</span>' % txt
                cells.append("<td>%s</td>" % txt)
        parts.append("<tr><td>%s badges</td>%s</tr>" % (band, "".join(cells)))
    parts.append("</table>")
    for tid, t in sets.items():
        key = ("hard", tid)
        new = teams_a.get(key, [])
        old = teams_b.get(key, [])
        if not new:
            continue
        m, b = after.get(key), (before or {}).get(key)
        rate = ""
        if m:
            rate = "AI wins on Hard: %s%s" % (fmt_rate(b) + " → " if b else "", fmt_rate(m))
            mu = after.get(("ultra", tid))
            bu = (before or {}).get(("ultra", tid))
            if mu:
                rate += " · Ultra: %s%s" % (fmt_rate(bu) + " → " if bu else "", fmt_rate(mu))
        old_species = {r["species"] for r in old}
        changed = {r["species"] for r in new if r["species"] not in old_species} if old else set()
        why = {r["species"]: (r["was"], r.get("why", "")) for r in t["rows"] if r.get("was")}
        parts.append("<h2>%s <span class=sub>· %d badges</span></h2>" % (html.escape(tid), t["badges"]))
        parts.append('<p class="plan">%s</p><p class="sub rate">%s</p>' % (html.escape(t["plan"]), html.escape(rate)))
        parts.append('<div class="grid"><div class="side old"><h3>Old</h3>%s</div><div class="side new"><h3>New</h3>%s'
                     '</div></div>' % (team_table(old) if old else "<p class=sub>(no run before)</p>",
                                       team_table(new, changed, why)))
    parts.append("</main></body></html>")
    with open(path, "w") as f:
        f.write("\n".join(parts))
    print("page: %s" % path)


# --------------------------------------------------------------- the tactics
TACTICS = C.OrderedDict([
    ("hazards", {"SPIKES", "TOXIC_SPIKES", "STEALTH_ROCK"}),
    ("screens", {"REFLECT", "LIGHT_SCREEN"}),
    ("weather", {"RAIN_DANCE", "SUNNY_DAY", "SANDSTORM", "HAIL"}),
    ("toxic stall", {"TOXIC", "PROTECT"}),
    ("set-up", {"SWORDS_DANCE", "DRAGON_DANCE", "CALM_MIND", "NASTY_PLOT", "BULK_UP", "CURSE", "SHELL_SMASH",
                "AGILITY", "QUIVER_DANCE", "BELLY_DRUM"}),
    ("priority", {"QUICK_ATTACK", "ICE_SHARD", "MACH_PUNCH", "BULLET_PUNCH", "AQUA_JET", "EXTREMESPEED",
                  "SUCKER_PUNCH"}),
    ("pivoting", {"U_TURN", "VOLT_SWITCH", "BATON_PASS"}),
    ("trick room", {"TRICK_ROOM"}),
    ("sacrifice", {"DESTINY_BOND", "EXPLOSION", "SELFDESTRUCT"}),
    ("rest", {"REST", "SLEEP_TALK"}),
    ("substitute", {"SUBSTITUTE"}),
    ("encore and disable", {"ENCORE", "DISABLE"}),
    ("counter", {"COUNTER", "MIRROR_COAT"}),
    ("phazing", {"ROAR", "WHIRLWIND", "HAZE"}),
    ("leech seed", {"LEECH_SEED"}),
    ("perish trap", {"PERISH_SONG", "MEAN_LOOK"}),
    # The boss-sets touch-up's PR 2: the four new moves and decision 9's
    # archetypes (docs/dev/boss-sets-touchup-plan.md).
    ("foul play", {"FOUL_PLAY"}),
    ("nuke", {"DRACO_METEOR"}),
    ("two-turn", {"PHANTOM_FORCE"}),
    ("multi-hit", {"TRIPLE_AXEL", "DUAL_CHOP"}),
    ("weakening", {"SNARL", "STRUGGLE_BUG", "MUD_SHOT"}),
    ("spreader", {"LAVA_PLUME", "DISCHARGE"}),
    ("revenge", {"SHADOW_SNEAK", "VACUUM_WAVE"}),
])

# What the plain tactics columns miss about the new moves: Draco Meteor's
# uses with the user's Sp. Atk already down, Phantom Force's with and
# without its Power Herb, and the share of the user's attacking turns a
# move takes against the set's other attacks.
NEW_MOVES = ("FOUL_PLAY", "DRACO_METEOR", "PHANTOM_FORCE", "TRIPLE_AXEL", "DUAL_CHOP", "SNARL", "STRUGGLE_BUG",
             "MUD_SHOT", "LAVA_PLUME", "DISCHARGE", "SHADOW_SNEAK", "VACUUM_WAVE")


def stage(stages, name):
    for x in (stages or "").split(","):
        if "=" in x and x.split("=")[0] == name:
            return int(x.split("=")[1])
    return 0


def new_moves(rows):
    """Per new move: chances and uses split by the user's state."""
    stats = C.OrderedDict()
    for r in rows:
        if r["act"] != "move" or not r["chosen"]:
            continue
        in_set = [p.split(":")[0] for p in (r["scores"] or "").split("|") if p]
        for mv in in_set:
            if mv not in NEW_MOVES:
                continue
            s = stats.setdefault((r["eSpecies"], mv), C.Counter())
            dropped = stage(r["eStages"], "specialAttack") < 0
            herb = "POWER_HERB" in (r["eItem"] or "")
            s["chances"] += 1
            s["chances_dropped"] += dropped
            s["chances_herb"] += herb
            if r["chosen"] == mv:
                s["uses"] += 1
                s["uses_dropped"] += dropped
                s["uses_herb"] += herb
                if "failed" in r["result"] or "immune" in r["result"]:
                    s["failed"] += 1
                if "missed" in r["result"]:
                    s["missed"] += 1
    print("=" * 78)
    print("THE NEW MOVES (boss-sets touch-up, PR 2)")
    print("%-12s %-14s %8s %7s %7s %7s %14s %14s" % ("species", "move", "chances", "used%", "failed", "missed",
                                                       "SpA down used", "herb used"))
    for (sp, mv), s in stats.items():
        down = "%d/%d" % (s["uses_dropped"], s["chances_dropped"]) if s["chances_dropped"] else "-"
        herb = "%d/%d" % (s["uses_herb"], s["chances_herb"]) if mv == "PHANTOM_FORCE" else "-"
        print("%-12s %-14s %8d %6.1f%% %7d %7d %14s %14s" % (sp, mv, s["chances"], pct(s["uses"], s["chances"]),
                                                            s["failed"], s["missed"], down, herb))


def tactics(rows):
    """Per tactic move: chances, uses, failed, the enemy's HP when used, the
    player's stages when used, uses on the first turn of a Pokemon."""
    stats = C.OrderedDict()
    for r in rows:
        if r["act"] != "move" or not r["chosen"]:
            continue
        probe = r["class"]
        in_set = [p.split(":")[0] for p in (r["scores"] or "").split("|") if p]
        for mv in in_set:
            for name, moves in TACTICS.items():
                if mv in moves:
                    s = stats.setdefault((name, mv), {"chances": 0, "uses": 0, "failed": 0, "hp": [], "pboost": 0,
                                                      "probes": set(), "low": 0})
                    s["chances"] += 1
                    s["probes"].add(probe)
                    if r["chosen"] == mv:
                        s["uses"] += 1
                        if "failed" in r["result"] or "immune" in r["result"]:
                            s["failed"] += 1
                        s["hp"].append(int(r["eHp"] or 0))
                        if int(r["eHp"] or 0) <= 33:
                            s["low"] += 1
                        if any(int(x.split("=")[1]) > 0 for x in (r["pStages"] or "").split(",") if "=" in x):
                            s["pboost"] += 1
    print("=" * 78)
    print("THE TACTICS (test teams of tools/boss_tactics.lua, human policy)")
    print("%-20s %-14s %8s %7s %7s %8s %8s %8s" % ("tactic", "move", "chances", "used%", "failed", "avg HP%",
                                                   "at <1/3", "p boost"))
    for (name, mv), s in stats.items():
        hp = sum(s["hp"]) / len(s["hp"]) if s["hp"] else 0
        print("%-20s %-14s %8d %6.1f%% %7d %8.0f %8d %8d" % (name, mv, s["chances"], pct(s["uses"], s["chances"]),
                                                            s["failed"], hp, s["low"], s["pboost"]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--base")
    ap.add_argument("--page")
    ap.add_argument("--tactics", action="store_true")
    a = ap.parse_args()
    rows = load_runs(a.dir)
    if a.tactics:
        tactics(rows)
        new_moves(rows)
        report(measure(rows))
        return
    after = measure(rows)
    before = measure(load_runs(a.base)) if a.base else None
    report(after, before)
    if a.page:
        page(a.page, after, before, load_teams(a.dir), load_teams(a.base) if a.base else {}, load_sets(a.dir))


if __name__ == "__main__":
    main()
