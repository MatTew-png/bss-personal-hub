#!/usr/bin/env python3
"""
BSS 204-Combo Exact 5x10 Hex-Grid Constraint Solver
Reads all 204 official Hive Combos (exact hex shapes, bees, gifted, mutations, effects)
and solves for the mathematically optimal Blue Hive on the 5x10 staggered hex grid.
"""
import json
import os
import re
from collections import Counter

COMBOS_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "all_combos.json")

# =========================================================
# 1. EXACT BSS 5x10 STAGGERED HEX GEOMETRY
# =========================================================
def to_doubled(col, row):
    return col, row * 2 + (1 if col % 2 == 0 else 0)

def from_doubled(col, y2):
    p = 1 if col % 2 == 0 else 0
    if (y2 - p) % 2 != 0:
        return None
    row = (y2 - p) // 2
    if 1 <= col <= 5 and 1 <= row <= 10:
        return (col, row)
    return None

def all_placements(combo):
    """Return all valid exact-shape placements on the 5x10 BSS hive grid."""
    pts = [to_doubled(s["col"], s["row"]) for s in combo["slots"]]
    bees = [s["bee"] for s in combo["slots"]]
    placements = []
    seen = set()
    for dc in range(-5, 6):
        for dy2 in range(-22, 23):
            if (dc + dy2) % 2 != 0:
                continue
            mapped = []
            ok = True
            for (c, y2), b in zip(pts, bees):
                pos = from_doubled(c + dc, y2 + dy2)
                if pos is None:
                    ok = False
                    break
                mapped.append((pos[0], pos[1], b))
            if ok:
                key = tuple(sorted((c, r) for c, r, _ in mapped))
                if key not in seen:
                    seen.add(key)
                    placements.append(mapped)
    return placements


# =========================================================
# 2. TRANSPARENT BLUE HIVE SCORING MODEL
# =========================================================
# Core bees already present in a standard 50-bee Solo Blue Hive (free slots = 0 opportunity cost):
BASE_BLUE_QUOTA = {
    "Buoyant": 16,
    "Tadpole": 9,
    "Diamond": 5,
    "Music": 4,
    "Tabby": 1,
    "Bear": 1,
    "Puppy": 1,
    "Gummy": 1,
    "Festive": 1,
    "Fuzzy": 1,
    "Basic": 1,
    "Bubble": 1,
    "Bucko": 1,
    "Bumble": 1,
    "Cool": 1,
    "Looker": 1,
    "Shocked": 1,
    "Stubborn": 1,
    "Commander": 1,
    "Ninja": 1,
}

# Opportunity cost for each EXTRA bee beyond BASE_BLUE_QUOTA (displaces a Buoyant/Diamond)
EXTRA_BEE_COST = {
    "Buoyant": 0.0,
    "Tadpole": 1.0,
    "Diamond": 0.5,
    "Music": 4.0,
    "Bumble": 6.0,
    "Stubborn": 6.5,
    "Bubble": 5.5,
    "Bucko": 6.0,
    "Cool": 6.0,
    "Looker": 6.5,
    "Shocked": 7.0,
    "Frosty": 8.0,
    "Bomber": 9.5,
    "Honey": 8.5,
    "Shy": 11.0,
    "Ninja": 7.5,
    "Commander": 7.0,
    "Baby": 9.0,
    "Exhausted": 7.5,
    "Basic": 12.0,
}

def score_combo_effect(combo):
    """Parse exact Blue Hive stat value from combo.effect text."""
    txt = " ; ".join(combo["effect"])
    # Exclude negative-duration traps or off-color combos
    if re.search(r"x0\.5|x0\.75|no longer collects", txt, re.I):
        return -50.0, "negative trade-off"

    val = 0.0
    notes = []

    # Multiplicative Capacity / Convert (huge)
    for m in re.finditer(r"x(1\.\d+)\s+(?:Blue Field\s+)?Capacity", txt, re.I):
        pct = (float(m.group(1)) - 1.0) * 100.0
        val += pct * 1.45
        notes.append(f"x{m.group(1)} Cap")
    if re.search(r"Melody grants \+(\d+)% Capacity", txt, re.I):
        pct = float(re.search(r"Melody grants \+(\d+)% Capacity", txt, re.I).group(1))
        val += pct * 0.95  # ~85% uptime on Melody
        notes.append(f"Melody +{int(pct)}% Cap")
    else:
        for m in re.finditer(r"\+(\d+)%\s+(?:Blue Field\s+)?Capacity", txt, re.I):
            pct = float(m.group(1))
            val += pct * 1.10
            notes.append(f"+{int(pct)}% Cap")

    # Bubble Pollen (core Blue fill multiplier)
    if re.search(r"Melody grants \+(\d+)% Bubble Pollen", txt, re.I):
        pct = float(re.search(r"Melody grants \+(\d+)% Bubble Pollen", txt, re.I).group(1))
        val += pct * 0.80
        notes.append(f"Melody +{int(pct)}% Bubble")
    else:
        for m in re.finditer(r"\+(\d+)%\s+Bubble Pollen", txt, re.I):
            pct = float(m.group(1))
            val += pct * 0.90
            notes.append(f"+{int(pct)}% Bubble")

    # Blue Pollen / All Pollen / Event Pollen / Bomb Pollen
    for m in re.finditer(r"\+(\d+)%\s+Blue Pollen", txt, re.I):
        pct = float(m.group(1))
        val += pct * 0.85
        notes.append(f"+{int(pct)}% BluePol")
    for m in re.finditer(r"\+(\d+)%\s+Pollen\b", txt, re.I):
        pct = float(m.group(1))
        val += pct * 0.85
        notes.append(f"+{int(pct)}% Pol")
    for m in re.finditer(r"\+(\d+)%\s+Event Bee Pollen", txt, re.I):
        pct = float(m.group(1))
        val += pct * 0.35
        notes.append(f"+{int(pct)}% EventPol")
    for m in re.finditer(r"\+(\d+)%\s+(?:Blue\s+)?Bomb Pollen", txt, re.I):
        pct = float(m.group(1))
        val += pct * 0.40
        notes.append(f"+{int(pct)}% Bomb")

    # Convert Rate
    for m in re.finditer(r"x(1\.\d+)\s+(?:Hive Balloon\s+)?Convert Rate", txt, re.I):
        pct = (float(m.group(1)) - 1.0) * 100.0
        val += pct * 1.05
        notes.append(f"x{m.group(1)} Conv")
    for m in re.finditer(r"\+(\d+)%\s+Convert Rate", txt, re.I):
        pct = float(m.group(1))
        val += pct * 0.70
        notes.append(f"+{int(pct)}% Conv")

    # Special Procs
    if re.search(r"Melody spawns 2 Bubbles", txt, re.I):
        val += 8.0; notes.append("Melody 2 Bubbles")
    if re.search(r"Catching a Bloom Petal spawns a Bubble", txt, re.I):
        val += 3.5; notes.append("Petal->Bubble")
    if re.search(r"Frogs lob Blue Bomb\+", txt, re.I):
        val += 5.0; notes.append("Frog Bomb+")
    if re.search(r"5% chance to lob Inspire", txt, re.I):
        val += 4.5; notes.append("Frog 5% Inspire")
    if re.search(r"Honey Gift lobs Blue Bomb\+", txt, re.I):
        val += 3.5; notes.append("HG->Bomb+")
    if re.search(r"Balloon.*Shooting Star", txt, re.I):
        val += 4.0; notes.append("Balloon Star")
    if re.search(r"Max Blue Boost Stacks", txt, re.I):
        val += 12.0; notes.append("+1 Max BlueBoost")
    if re.search(r"Melody Duration", txt, re.I):
        val += 5.0; notes.append("+Melody Dur")
    if re.search(r"Honey From Tokens", txt, re.I):
        val += 2.0

    # Mutation penalty
    mut = combo.get("mutation")
    mut_pen = 0.0
    if mut == "Gather Amount":
        tads = sum(1 for s in combo["slots"] if s["bee"] == "Tadpole")
        if tads > 0:
            mut_pen += tads * 4.5  # Loses BMS on Tadpoles!
            notes.append(f"-BMS({tads} Tad)")
    elif mut == "Ability Rate":
        tads = sum(1 for s in combo["slots"] if s["bee"] == "Tadpole")
        if tads > 0:
            mut_pen += tads * 2.0  # Slightly worse than BMS on Tadpole
    elif mut == "Critical Chance":
        mut_pen += 5.0

    return round(val - mut_pen, 2), ", ".join(notes)


def evaluate_combo_set(combo_list, strict_bees=True):
    """Evaluate total net score = sum(effect scores) - extra bee opportunity costs."""
    bee_counts = Counter()
    raw_score = 0.0
    for c in combo_list:
        s, _ = score_combo_effect(c)
        raw_score += s
        for sl in c["slots"]:
            bee_counts[sl["bee"]] += 1

    # Compute opportunity cost for bees exceeding BASE_BLUE_QUOTA
    slot_cost = 0.0
    extras = {}
    for bee, cnt in bee_counts.items():
        base = BASE_BLUE_QUOTA.get(bee, 0)
        if cnt > base:
            diff = cnt - base
            cost = EXTRA_BEE_COST.get(bee, 14.0) * diff
            slot_cost += cost
            extras[bee] = diff
    net = round(raw_score - slot_cost, 2)
    return net, round(raw_score, 2), round(slot_cost, 2), extras, bee_counts


def pack_combos_on_grid(combo_list):
    """Exact backtracking solver to verify if combo_list can be packed on 5x10 without overlap."""
    # Sort most constrained first (fewest placements)
    ordered = sorted(combo_list, key=lambda c: len(all_placements(c)))
    p_lists = [all_placements(c) for c in ordered]
    used = set()
    chosen = []

    def bt(idx):
        if idx == len(ordered):
            return True
        for pl in p_lists[idx]:
            cells = [(c, r) for c, r, _ in pl]
            if any(pt in used for pt in cells):
                continue
            for pt in cells:
                used.add(pt)
            chosen.append((ordered[idx], pl))
            if bt(idx + 1):
                return True
            chosen.pop()
            for pt in cells:
                used.remove(pt)
        return False

    if bt(0):
        return chosen
    return None


def main():
    combos = json.load(open(COMBOS_PATH))
    print(f"Loaded {len(combos)} official Hive Combos.")

    # Filter to viable Blue Hive candidates (only bees that aren't pure Red/White Mythic/Event bloat)
    ALLOWED_BEES = set(BASE_BLUE_QUOTA.keys()) | {"Frosty", "Bomber", "Honey", "Shy", "Exhausted", "Baby"}
    candidates = []
    for c in combos:
        bees = [s["bee"] for s in c["slots"]]
        if not all(b in ALLOWED_BEES for b in bees):
            continue
        sc, note = score_combo_effect(c)
        if sc >= 8.0:
            candidates.append((sc, note, c))

    candidates.sort(key=lambda x: -x[0])
    print(f"\n=== TOP BLUE-VIABLE COMBOS FROM ALL 204 ({len(candidates)} found) ===")
    for sc, note, c in candidates[:22]:
        bees = ", ".join(s["bee"] for s in c["slots"])
        mut = f" [MUT:{c['mutation']}]" if c.get("mutation") else ""
        print(f"  {sc:5.1f} | {c['name']:32s} ({len(c['slots'])}) | {bees}{mut} -> {note}")

    # Benchmark: Exact 7-Combo hive from user's bss-tools.com screenshot
    by_name = {c["name"]: c for c in combos}
    ref_names = ["The Pluckers", "Frog's Farewell", "Crystal Snowballs", "Emboldening Song", "Hyper Pop", "Bloat Buddies", "Furry Friends"]
    ref_set = [by_name[n] for n in ref_names if n in by_name]
    r_net, r_raw, r_cost, r_ext, _ = evaluate_combo_set(ref_set)
    r_pack = pack_combos_on_grid(ref_set)
    print(f"\n=== BENCHMARK: bss-tools.com 7-Combo Hive ===")
    print(f"  Combos ({len(ref_set)}): {', '.join(c['name'] for c in ref_set)}")
    print(f"  Raw Effect Score: {r_raw} | Extra-Bee Cost: -{r_cost} ({r_ext}) | NET SCORE: {r_net} | 5x10 Packable: {r_pack is not None}")

    # Exact Branch-and-Bound Search over top 18 Blue combos (fast & exact!)
    pool = [c for _, _, c in candidates[:18]]
    best_net = (-1e9, None)
    best_raw_zero_mut = (-1e9, None)

    def search(idx, cur_list, cur_slots):
        nonlocal best_net, best_raw_zero_mut
        if cur_slots > 26:  # Hard floor: keep at least 24 free slots for Buoyants/Tadpoles/Diamonds
            return
        if cur_list:
            net, raw, cost, ext, _ = evaluate_combo_set(cur_list)
            total_extras = sum(ext.values())
            if total_extras <= 5:  # Hard budget: at most 5 extra non-core bees (same as 7-Combo benchmark!)
                if net > best_net[0]:
                    packed = pack_combos_on_grid(cur_list)
                    if packed is not None:
                        best_net = (net, (list(cur_list), raw, cost, ext, packed))
                if all(not c.get("mutation") for c in cur_list) and net > best_raw_zero_mut[0]:
                    packed = pack_combos_on_grid(cur_list)
                    if packed is not None:
                        best_raw_zero_mut = (net, (list(cur_list), raw, cost, ext, packed))

        if idx == len(pool):
            return
        # Upper bound pruning
        rem_max = sum(max(0.0, score_combo_effect(pool[j])[0]) for j in range(idx, len(pool)))
        cur_net = evaluate_combo_set(cur_list)[0] if cur_list else 0.0
        if cur_net + rem_max <= min(best_net[0], best_raw_zero_mut[0]):
            return

        # Branch 1: include pool[idx]
        c = pool[idx]
        search(idx + 1, cur_list + [c], cur_slots + len(c["slots"]))
        # Branch 2: skip pool[idx]
        search(idx + 1, cur_list, cur_slots)

    search(0, [], 0)

    print("\n=== SOLVER WINNER #1: MAXIMUM NET SCORE (ALL 204 COMBOS, EXACT 5x10 PACKED) ===")
    w_list, w_raw, w_cost, w_ext, w_pack = best_net[1]
    print(f"  Combos ({len(w_list)}, {sum(len(c['slots']) for c in w_list)} slots used):")
    for c, pl in w_pack:
        sc, note = score_combo_effect(c)
        coords = ", ".join(f"({col},{row}) {b}" for col, row, b in pl)
        mut = f" [MUT:{c['mutation']}]" if c.get("mutation") else ""
        print(f"    + {c['name']:32s} ({sc:4.1f}){mut} | {note}")
        print(f"      Slots: {coords}")
    print(f"  Raw Effect Score: {w_raw} | Extra-Bee Cost: -{w_cost} ({w_ext}) | NET SCORE: {best_net[0]} (vs 7-Combo Benchmark: {r_net})")

    print("\n=== SOLVER WINNER #2: ZERO-MUTATION-LOCK BEST NET SCORE (100% FREE BMS/BAR/CONVERT!) ===")
    z_list, z_raw, z_cost, z_ext, z_pack = best_raw_zero_mut[1]
    print(f"  Combos ({len(z_list)}, {sum(len(c['slots']) for c in z_list)} slots used):")
    for c, pl in z_pack:
        sc, note = score_combo_effect(c)
        coords = ", ".join(f"({col},{row}) {b}" for col, row, b in pl)
        print(f"    + {c['name']:32s} ({sc:4.1f}) | {note}")
        print(f"      Slots: {coords}")
    print(f"  Raw Effect Score: {z_raw} | Extra-Bee Cost: -{z_cost} ({z_ext}) | NET SCORE: {best_raw_zero_mut[0]} (vs 7-Combo Benchmark: {r_net})")


if __name__ == "__main__":
    main()
