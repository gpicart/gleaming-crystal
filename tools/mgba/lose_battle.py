"""Loses a BATTLETYPE_CANLOSE battle in the ROM: runs the map's script with a
Magikarp at 1 HP and prints the texts that come up, plus money and party HP
before and after.  The reference for how Silver in Cherrygrove and Lyra in Elm's
lab must play out when the player loses.

Usage: lose_battle.py silver|lyra|lyra_totodile|elm|route42|stanly|mtmoon
Needs the savestate s_overworld.ss0 (any save on the overworld) in WORK."""
import re
import sys
from rom import *
from battle import party_mon


def consts(path, name):
    n = 0
    for line in open(os.path.join(PC, path), encoding="utf-8"):
        m = re.match(r"\s*const_next\s+(\d+)", line)
        if m:
            n = int(m.group(1))
            continue
        m = re.match(r"\s*const_skip\s*(\d*)", line)
        if m:
            n += int(m.group(1) or 1)
            continue
        m = re.match(r"\s*const\s+(\w+)", line)
        if m:
            if m.group(1) == name:
                return n
            n += 1
    raise SystemExit("no " + name)


def op(name):
    return consts(os.path.join("macros", "scripts", "events.asm"), name)


def event(name):
    return consts(os.path.join("constants", "event_flags.asm"), name)


# map (by its constant, so the numbers come from the 3.2.3 source), tile, scene, script, events to set and to clear, whether a textbox opens first
CASES = {
    "silver": dict(map="CHERRYGROVE_CITY", at=(33, 7), scene=("wCherrygroveCitySceneID", 1), label="CherrygroveRivalTriggerSouth"),
    "lyra": dict(map="ELMS_LAB", at=(4, 6), scene=("wElmsLabSceneID", 6), label="LyraBattleScript",
                 clear=["EVENT_LYRA_IN_ELMS_LAB"]),
    "lyra_totodile": dict(map="ELMS_LAB", at=(4, 6), scene=("wElmsLabSceneID", 6), label="LyraBattleScript",
                          clear=["EVENT_LYRA_IN_ELMS_LAB"], set=["EVENT_GOT_TOTODILE_FROM_ELM"]),
    "elm": dict(map="ELMS_LAB", at=(5, 3), label="ElmAskBattleScript", open=True),
    "mtmoon": dict(map="MOUNT_MOON_1F", at=(11, 22), scene=("wMountMoon1FSceneID", 0), clear=["EVENT_MT_MOON_RIVAL"],
                   label="MountMoon1FTrigger0.RivalBattle"),
    "route42": dict(map="ROUTE_42", at=(12, 8), label="Route42LyraScript"),
    "stanly": dict(map="FAST_SHIP_CABINS_NNW_NNE_NE", at=(4, 27), label="FastShipLazySailorScript",
                   clear=["EVENT_FAST_SHIP_CABINS_NNW_NNE_NE_SAILOR"]),
}
case = CASES[sys.argv[1]]
e = Rom()
e.load(os.path.join(WORK, "s_overworld.ss0"))
e.frames(5)
e.write("wPartyCount", [1, 129, 0xFF])
mon = party_mon(129, 5, (150, 0, 0, 0), hp=1)
mon[6:8] = e.read("wPlayerID", 2)
e.write("wPartyMons", mon)
pre = []
for name in case.get("set", []):
    n = event(name)
    pre += [op("setevent_command"), n & 255, n >> 8]
for name in case.get("clear", []):
    n = event(name)
    pre += [op("clearevent_command"), n & 255, n >> 8]
if pre:
    e.run_script(bytes(pre + [op("end_command")]))
if "scene" in case:
    e.write(case["scene"][0], [case["scene"][1]])
group, number = MAPS[case["map"]]
e.warp(group, number, case["at"][0], case["at"][1])
e.frames(60)
print("before: map", e.mapid(), "money", list(e.read("wMoney", 3)))
if "label" in case:
    bank, addr = e.sym[case["label"]]
    e.write("wMapScriptsBank", [bank])  # warp does not set it, and the loss text comes from it
    code = [op("opentext_command")] if case.get("open") else []
    e.run_script(bytes(code + [op("farsjump_command"), bank, addr & 255, addr >> 8]), wait=False)
seen = []
still = 0
fainted = 0
for _ in range(2500):
    e.frames(4)
    still += 1
    if still > 25:
        e.press("A", 4, 4)
        still = 0
    if "Fight" in " ".join(e.screen()[12:]):  # the battle recomputes HP
        e.write("wBattleMonHP", [0, 1])
    rows = [r.strip(" │┃") for r in e.screen()[14:17]]
    text = " ".join(r for r in rows if r)
    if "fainted" in text:
        fainted += 1
    if text and (not seen or seen[-1] != text):
        seen.append(text)
        still = 0
    if fainted and e.u8("wScriptRunning") == 0 and "Fight" not in text:
        break
keep = [t for i, t in enumerate(seen) if i + 1 == len(seen) or not seen[i + 1].startswith(t)]
for t in keep:
    if not t.startswith(("d d", "le")):
        print(t)
print("after: map", e.mapid(), "HP", list(e.read("wPartyMon1HP", 2)), "money", list(e.read("wMoney", 3)))
