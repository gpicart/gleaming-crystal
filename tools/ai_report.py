#!/usr/bin/env python3
"""The battle AI report: reads tools/ai_audit.lua's TSV and prints, per
DIFFICULTY, the audit's table, the moves that failed, the status moves'
use against their chances and the switches by reason
(docs/dev/battle-ai-audit-plan.md).

    python3 tools/ai_report.py AFTER.tsv [--base BEFORE.tsv]

With --base each number reads "before -> after".
"""
import argparse
import collections as C
import csv
import sys

SLEEP = {"HYPNOSIS", "SLEEP_POWDER", "SING", "SPORE", "LOVELY_KISS", "GRASSWHISTLE", "YAWN", "DARK_VOID"}
PARALYSIS = {"THUNDER_WAVE", "STUN_SPORE", "GLARE"}
STAT_DOWN = {"LEER", "GROWL", "SCREECH", "TAIL_WHIP", "STRING_SHOT", "CHARM", "SCARY_FACE", "FAKE_TEARS",
             "METAL_SOUND", "FEATHERDANCE", "SAND_ATTACK", "SMOKESCREEN", "FLASH", "KINESIS", "SWEET_SCENT"}
HAZARDS = {"SPIKES", "TOXIC_SPIKES", "STEALTH_ROCK"}
BADGES = ("0", "1-2", "3-4", "5-7", "8", "9+")


SACRIFICES = {"EXPLOSION", "SELFDESTRUCT", "SELF_DESTRUCT", "FINAL_GAMBIT"}
HEAL_ITEMS = {"FULL_RESTORE", "MAX_POTION", "HYPER_POTION", "SUPER_POTION", "POTION", "FRESH_WATER", "SODA_POP",
              "LEMONADE", "MOOMOO_MILK", "BERRY_JUICE", "ENERGYPOWDER", "ENERGY_ROOT"}

def bucket(b):
    b = int(b)
    return "0" if b == 0 else "1-2" if b <= 2 else "3-4" if b <= 4 else "5-7" if b <= 7 else "8" if b == 8 else "9+"


def load(path):
    with open(path) as f:
        return list(csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE))


def measure(rows, diff):
    R = [r for r in rows if r["diff"] == diff]
    if not R:
        return None
    m = {}
    ends = [r for r in R if r["act"] == "END"]
    n = max(1, len(ends))
    m["battles"] = len(ends)
    m["AI wins"] = sum(1 for r in ends if int(r["pAlive"]) == 0)
    bosses = [r for r in ends if r["boss"] == "1"]
    m["bosses"] = len(bosses)
    m["bosses that win"] = sum(1 for r in bosses if int(r["pAlive"]) == 0)
    m["player KOs per battle"] = round(sum(int(r.get("pTeam") or 6) - int(r["pAlive"]) for r in ends) / n, 2)
    m["turns per battle"] = round(sum(int(r["turn"]) for r in ends) / n, 1)
    # The AI's win rate per badge band, ordinary trainers and bosses apart
    # (the measure the human policy is for: the ladder against a player).
    for k in BADGES:
        for label, boss in (("ordinary", "0"), ("bosses", "1")):
            band = [r for r in ends if bucket(r["badges"]) == k and r["boss"] == boss]
            if band:
                won = sum(1 for r in band if int(r["pAlive"]) == 0)
                m["  AI wins, %s, %s badges" % (label, k)] = "%d/%d (%d%%)" % (won, len(band), round(100 * won / len(band)))
    P = [r for r in R if r["act"] != "END"]
    m["player switches"] = sum(1 for r in P if r["pMove"].startswith("switch:"))
    m["player potions"] = sum(1 for r in P if r["pMove"].startswith("item:"))
    D = [r for r in R if r["act"] in ("move", "switch", "item")]
    acts = C.Counter(r["act"] for r in D)
    m["switches"], m["items"] = acts["switch"], acts["item"]
    M = [r for r in D if r["act"] == "move" and r["chosen"]]
    free = [r for r in M if "|" in r["scores"]]
    m["free choices"] = len(free)
    m["non-damaging %"] = round(100 * sum(1 for r in free if r["power"] == "0") / max(1, len(free)), 1)
    mixed = 0
    for r in free:
        t = r["tied"].split(",")
        if len(t) < 2:
            continue
        pw = {p.split(":")[0]: int(p.split(":")[2]) for p in r["scores"].split("|")}
        if any(pw.get(i, 0) > 0 for i in t) and any(pw.get(i, 0) == 0 for i in t):
            mixed += 1
    m["attack-vs-status ties %"] = round(100 * mixed / max(1, len(free)), 1)
    ko = C.defaultdict(lambda: [0, 0])
    for r in free:
        # Explosion and Self-Destruct knock out at the cost of the user: not
        # a KO the AI should always take (AiSacrifice.lua).
        kos = [m for m in r["koMoves"].split(",") if m and m not in SACRIFICES]
        if kos:
            k = bucket(r["badges"])
            ko[k][0] += 1
            if r["chosen"] not in kos:
                ko[k][1] += 1
    tot = [sum(v[0] for v in ko.values()), sum(v[1] for v in ko.values())]
    m["KO not taken %"] = round(100 * tot[1] / max(1, tot[0]), 1)
    for k in BADGES:
        if ko[k][0]:
            m["  KO not taken %%, %s badges" % k] = round(100 * ko[k][1] / ko[k][0], 1)
    fail, used = C.Counter(), C.Counter()
    for r in M:
        used[r["chosen"]] += 1
        if "failed" in r["result"] or "immune" in r["result"]:
            fail[r["chosen"]] += 1
    m["failed or immune moves"] = sum(fail.values())
    m["_fail"], m["_used"] = fail, used
    # status moves: used against the choices where the move was in the set
    chances, uses = C.Counter(), C.Counter()
    for r in free:
        for p in r["scores"].split("|"):
            mid, _, power = p.split(":")
            if power == "0":
                chances[mid] += 1
        if r["power"] == "0":
            uses[r["chosen"]] += 1
    m["_chances"], m["_uses"] = chances, uses

    def group(moves, healthy=True):
        av = [r for r in free if any(x in moves for x in r["eMoves"].split(",")) and not (healthy and r["pStatus"])]
        return len(av), sum(1 for r in av if r["chosen"] in moves)
    m["_sleep"], m["_para"] = group(SLEEP), group(PARALYSIS)
    m["_hazards"] = group(HAZARDS, False)
    m["sleep used %"] = round(100 * m["_sleep"][1] / max(1, m["_sleep"][0]), 1)
    m["paralysis used %"] = round(100 * m["_para"][1] / max(1, m["_para"][0]), 1)
    m["Swagger uses"] = used["SWAGGER"]
    fresh, prev = set(), None
    for r in R:
        key = (r["class"], r["member"], r["pSpecies"])
        if key != prev:
            fresh.add(id(r))
        prev = key
    m["stat-downs on a fresh player Pokemon"] = sum(1 for r in free if r["chosen"] in STAT_DOWN and id(r) in fresh)
    low = [r for r in free if int(r["eHp"]) <= 25]
    m["status moves at a quarter HP or less"] = sum(1 for r in low if r["power"] == "0")
    sw = [r for r in D if r["act"] == "switch"]
    m["switches at a quarter HP or less"] = sum(1 for r in sw if int(r["eHp"]) <= 25)
    # the second audit (docs/dev/ai-trainers-difficulty-plan.md): healing
    # and switching with a knock-out in hand, sleep moves per battle, a
    # status move repeated.  An item row's "chosen" is the item (older TSVs
    # leave it empty: every item counts as a heal).
    heals = [r for r in D if r["act"] == "item" and (r["chosen"] in HEAL_ITEMS or not r["chosen"])]
    m["heal items"] = len(heals)
    m["heal items with a KO available"] = sum(1 for r in heals if r["koMoves"])
    m["heal items above half HP"] = sum(1 for r in heals if int(r["eHp"]) > 50)
    m["switches with a KO available"] = sum(1 for r in sw if r["koMoves"])
    # Switch loops (playtest 2026-12-02: three Gengar took turns against one
    # Scizor): a switch on the enemy's turn right after a switch, and the
    # switches against one player Pokemon, per battle.
    b2b, per, prev = 0, C.Counter(), None
    for r in R:
        if r["act"] == "switch":
            per[(r["badges"], r["class"], r["member"], r["pSpecies"])] += 1
            if (prev is not None and prev["act"] == "switch" and prev["class"] == r["class"]
                    and prev["member"] == r["member"] and int(r["turn"]) == int(prev["turn"]) + 1):
                b2b += 1
        prev = r
    m["switches the turn after a switch"] = b2b
    m["3+ switches against one player Pokemon"] = sum(1 for v in per.values() if v >= 3)
    sleeps = C.Counter((r["class"], r["member"]) for r in M if r["chosen"] in SLEEP)
    m["battles with 4+ sleep moves"] = sum(1 for v in sleeps.values() if v >= 4)
    m["most sleep moves in a battle"] = max(sleeps.values()) if sleeps else 0
    runs, n, prev = 0, 0, None
    for r in D:
        key = (r["class"], r["member"], r["eSpecies"], r["chosen"])
        status = r["act"] == "move" and r["power"] == "0"
        if status and key == prev:
            n += 1
            if n == 3:
                runs += 1
        else:
            n = 1 if status else 0
        prev = key if status else None
    m["same status move 3 turns running"] = runs
    why = C.Counter()
    for r in sw:
        parts = [w for w in r["why"].split(",") if w and w != "locked"]
        if "notouch" in parts:
            why["no attack touches"] += 1
        elif "race" in parts:
            why["losing the race to a set-up"] += 1
        elif any(w == "threatKO+slower" for w in parts):
            # the driver's "+slower": the user is slower (or the threat has priority)
            why["a faster player knocks it out"] += 1
        elif any(w.startswith("threatKO") for w in parts):
            why["a slower player knocks it out"] += 1
        elif any(w.startswith("polished") for w in parts):
            why["Polished's matchup"] += 1
        else:
            why["other"] += 1
    m["_why"] = why
    return m


def fmt(a, b):
    if b is None:
        return str(a)
    return "%s -> %s" % (b, a) if a != b else str(a)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("tsv")
    ap.add_argument("--base")
    ap.add_argument("--top", type=int, default=20)
    o = ap.parse_args()
    rows = load(o.tsv)
    base = load(o.base) if o.base else None
    diffs = [d for d in ("normal", "hard", "ultra") if any(r["diff"] == d for r in rows)]
    for diff in diffs:
        m = measure(rows, diff)
        bm = measure(base, diff) if base else None
        print("=" * 70)
        print("DIFFICULTY %s%s" % (diff, "  (before -> after)" if bm else ""))
        for k, v in m.items():
            if k.startswith("_"):
                continue
            print("  %-40s %s" % (k, fmt(v, bm.get(k) if bm else None)))
        print("  switches by reason:")
        for k in sorted(set(m["_why"]) | set(bm["_why"] if bm else [])):
            print("    %-38s %s" % (k, fmt(m["_why"][k], bm["_why"][k] if bm else None)))
        print("  failed or immune, by move (failed/used):")
        keys = set(k for k, _ in m["_fail"].most_common(o.top))
        if bm:
            keys |= set(k for k, _ in bm["_fail"].most_common(o.top))
        keys = sorted(keys, key=lambda k: -max(m["_fail"][k], bm["_fail"][k] if bm else 0))
        for k in keys:
            now = "%d/%d" % (m["_fail"][k], m["_used"][k])
            before = "%d/%d" % (bm["_fail"][k], bm["_used"][k]) if bm else None
            print("    %-24s %s" % (k, fmt(now, before)))
        print("  status moves, used / chances (in the set on a free choice):")
        keys = set(k for k, _ in m["_uses"].most_common(o.top))
        if bm:
            keys |= set(k for k, _ in bm["_uses"].most_common(o.top))
        keys = sorted(keys, key=lambda k: -max(m["_uses"][k], bm["_uses"][k] if bm else 0))
        for k in keys:
            now = "%d/%d" % (m["_uses"][k], m["_chances"][k])
            before = "%d/%d" % (bm["_uses"][k], bm["_chances"][k]) if bm else None
            print("    %-24s %s" % (k, fmt(now, before)))
        for k, label in (("_sleep", "sleep moves on a healthy target"), ("_para", "paralysis on a healthy target"),
                         ("_hazards", "Spikes and other hazards")):
            now = "%d/%d" % (m[k][1], m[k][0])
            before = "%d/%d" % (bm[k][1], bm[k][0]) if bm else None
            print("  %-40s %s" % (label + " (used/chances)", fmt(now, before)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
