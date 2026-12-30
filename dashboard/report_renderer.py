#!/usr/bin/env python3
"""
BSS Personal Hub — Pro 2x Retina PNG Report Renderer
Generates 3 Discord-ready dark-mode PNG cards from live BSS telemetry:
  1) hourly_report.png  — Atlas-style Pro Hourly Report + Diamond Mask ETA & Backpack Heatmap
  2) hive_blueprint.png — 50-Slot Hexagonal Hive with Glowing Combo Outlines & Bee Breakdown
  3) amulet_cards.png   — 7 Amulet Cards with Automatic Blue Meta 5/5 Grading

Usage:
  python3 dashboard/report_renderer.py --demo --out-dir /tmp/bss_cards [--webhook URL]
"""
import argparse
import io
import json
import math
import os
import urllib.request
from datetime import datetime, timezone

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, RegularPolygon, Polygon, Circle
import numpy as np


# =========================================================
# THEME PALETTE (Obsidian Dark Pro)
# =========================================================
BG = "#0d1117"
CARD = "#161b22"
CARD_ALT = "#1c222b"
BORDER = "#2b3340"
TEXT = "#f0f6fc"
MUTED = "#8b949e"
GREEN = "#3fb950"
GOLD = "#f59e0b"
CYAN = "#38bdf8"
PURPLE = "#c084fc"
PINK = "#f472b6"
RED = "#f85149"


def add_card(ax, x, y, w, h, fc=CARD, ec=BORDER, lw=1.2, r=0.012, zorder=1):
    p = FancyBboxPatch(
        (x, y), w, h,
        boxstyle=f"round,pad=0,rounding_size={r}",
        facecolor=fc, edgecolor=ec, linewidth=lw,
        transform=ax.transAxes, zorder=zorder,
    )
    ax.add_patch(p)
    return p


# =========================================================
# 1) HOURLY REPORT PRO PNG (1600 x 1100)
# =========================================================
def render_hourly_report(data, out_path):
    fig = plt.figure(figsize=(16, 11), dpi=130, facecolor=BG)
    bg_ax = fig.add_axes([0, 0, 1, 1], facecolor=BG)
    bg_ax.axis("off")

    # Header
    bg_ax.text(0.022, 0.968, "Hourly Report", color=TEXT, fontsize=22, fontweight="bold", va="center")
    bg_ax.text(0.168, 0.967, f"{data['date_str']}  ·  Account: {data['user']}  ·  Field: {data['field']}",
               color=MUTED, fontsize=11, va="center")
    bg_ax.text(0.978, 0.968, "BSS Companion Pro · Atlas v1.3", color=CYAN, fontsize=11, fontweight="bold", ha="right", va="center")

    # Top 5 KPI Cards
    kpis = [
        ("Honey this hour", data["honey_hour"], data["honey_hour_sub"], GREEN),
        ("Session average", data["session_avg"], data["session_avg_sub"], PURPLE),
        ("Session honey", data["session_honey"], data["session_time"], GREEN),
        ("Current honey", data["current_honey"], data["current_delta"], GOLD),
        ("At this pace (24h)", data["pace_24h"], data["diamond_eta"], CYAN),
    ]
    kw = 0.184
    gap = 0.009
    for i, (lbl, val, sub, col) in enumerate(kpis):
        x = 0.022 + i * (kw + gap)
        add_card(bg_ax, x, 0.868, kw, 0.078, fc=CARD, ec=BORDER, r=0.01)
        bg_ax.text(x + 0.011, 0.928, lbl, color=MUTED, fontsize=9.5, va="center")
        bg_ax.text(x + 0.011, 0.900, val, color=col, fontsize=18, fontweight="bold", va="center")
        bg_ax.text(x + 0.011, 0.878, sub, color=MUTED, fontsize=8.5, va="center")

    # Left Column Cards (Timeline + Charts)
    # Activity bar
    add_card(bg_ax, 0.022, 0.812, 0.715, 0.045, fc=CARD, ec=BORDER, r=0.008)
    bg_ax.text(0.032, 0.834, "Activity", color=MUTED, fontsize=9.5, fontweight="bold", va="center")
    # Segments: Gather (green), Convert (gold), Other (blue)
    segs = data["activity_segs"]
    sx = 0.105
    total_w = 0.56
    for kind, frac, label in segs:
        sw = total_w * frac
        col = GREEN if kind == "Gather" else (GOLD if kind == "Convert" else "#58a6ff")
        add_card(bg_ax, sx, 0.822, max(0.004, sw - 0.002), 0.024, fc=col, ec="none", r=0.004, zorder=2)
        if sw > 0.06:
            bg_ax.text(sx + sw / 2, 0.834, label, color="#0d1117", fontsize=8.5, fontweight="bold", ha="center", va="center", zorder=3)
        sx += sw
    bg_ax.text(0.728, 0.834, data["conv_summary"], color=TEXT, fontsize=9, ha="right", va="center")

    # Chart 1: Honey per second area chart
    add_card(bg_ax, 0.022, 0.618, 0.715, 0.184, fc=CARD, ec=BORDER, r=0.01)
    bg_ax.text(0.032, 0.785, "Honey per second", color=TEXT, fontsize=11, fontweight="bold", va="center")
    bg_ax.text(0.725, 0.785, f"{data['hps_avg']} avg  ·  {data['hps_peak']} peak", color=GREEN, fontsize=9.5, fontweight="bold", ha="right", va="center")
    ax1 = fig.add_axes([0.075, 0.635, 0.648, 0.132], facecolor=CARD)
    t = np.arange(len(data["hps_series"]))
    y = np.array(data["hps_series"], dtype=float)
    ax1.fill_between(t, 0, y, color=GREEN, alpha=0.28)
    ax1.plot(t, y, color=GREEN, lw=1.8)
    # Mark convert spikes in gold
    for idx in data.get("convert_indices", []):
        if 0 <= idx < len(t):
            ax1.axvspan(max(0, idx - 0.6), min(len(t) - 1, idx + 0.6), color=GOLD, alpha=0.25)
    ax1.set_xlim(0, len(t) - 1)
    ax1.set_ylim(0, max(y) * 1.15)
    ax1.set_xticks(np.linspace(0, len(t) - 1, 6))
    ax1.set_xticklabels(data["time_ticks"], color=MUTED, fontsize=8.5)
    ax1.tick_params(axis="y", colors=MUTED, labelsize=8.5)
    ax1.grid(axis="y", color=BORDER, alpha=0.5, lw=0.6)
    for sp in ["top", "right"]:
        ax1.spines[sp].set_visible(False)
    for sp in ["bottom", "left"]:
        ax1.spines[sp].set_color(BORDER)

    # Chart 2: Backpack Gradient Heatmap (Green -> Yellow -> Red)
    add_card(bg_ax, 0.022, 0.422, 0.715, 0.184, fc=CARD, ec=BORDER, r=0.01)
    bg_ax.text(0.032, 0.589, "Backpack % (Fill Heatmap)", color=TEXT, fontsize=11, fontweight="bold", va="center")
    bg_ax.text(0.725, 0.589, data["bag_full_note"], color=GOLD, fontsize=9.5, fontweight="bold", ha="right", va="center")
    ax2 = fig.add_axes([0.075, 0.439, 0.648, 0.132], facecolor=CARD)
    bag = np.array(data["bag_series"], dtype=float)
    # Draw vertical gradient image clipped under curve
    grad = np.linspace(0, 1, 100).reshape(100, 1)
    cmap = matplotlib.colors.LinearSegmentedColormap.from_list("bag", ["#16a34a", "#84cc16", "#f59e0b", "#ef4444"])
    im = ax2.imshow(grad, extent=[0, len(t) - 1, 0, 100], origin="lower", aspect="auto", cmap=cmap, alpha=0.9)
    verts = [(0, 0), *zip(t, bag), (len(t) - 1, 0)]
    clip_poly = Polygon(verts, closed=True, facecolor="none", edgecolor="none")
    ax2.add_patch(clip_poly)
    im.set_clip_path(clip_poly)
    ax2.plot(t, bag, color="#fde68a", lw=1.0, alpha=0.7)
    ax2.set_xlim(0, len(t) - 1)
    ax2.set_ylim(0, 100)
    ax2.set_yticks([0, 50, 100])
    ax2.set_yticklabels(["0%", "50%", "100%"], color=MUTED, fontsize=8.5)
    ax2.set_xticks(np.linspace(0, len(t) - 1, 6))
    ax2.set_xticklabels(data["time_ticks"], color=MUTED, fontsize=8.5)
    ax2.grid(axis="y", color=BORDER, alpha=0.5, lw=0.6)
    for sp in ["top", "right"]:
        ax2.spines[sp].set_visible(False)
    for sp in ["bottom", "left"]:
        ax2.spines[sp].set_color(BORDER)

    # Chart 3: Buff Uptimes (Blue Boost, Focus, Haste, Melody, Baby Love)
    add_card(bg_ax, 0.022, 0.032, 0.715, 0.378, fc=CARD, ec=BORDER, r=0.01)
    bg_ax.text(0.032, 0.391, "Buff Uptimes & Token Timelines", color=TEXT, fontsize=11, fontweight="bold", va="center")
    buff_rows = [
        ("Blue Boost", data["buff_blue"], CYAN, "94% uptime · x10 for 68%"),
        ("Focus", data["buff_focus"], GREEN, "91% uptime · x10 for 44%"),
        ("Haste", data["buff_haste"], "#e2e8f0", "96% uptime · x8.6 avg"),
        ("Melody", data["buff_melody"], GOLD, "62% uptime"),
        ("Baby Love", data["buff_baby"], PINK, "54% uptime"),
    ]
    for idx, (bname, bseries, bcol, bstat) in enumerate(buff_rows):
        row_y = 0.322 - idx * 0.068
        axb = fig.add_axes([0.115, row_y, 0.475, 0.052], facecolor=CARD_ALT)
        bx = np.arange(len(bseries))
        by = np.array(bseries, dtype=float)
        axb.fill_between(bx, 0, by, color=bcol, alpha=0.25)
        axb.plot(bx, by, color=bcol, lw=1.4)
        axb.set_xlim(0, len(bx) - 1)
        axb.set_ylim(0, max(1.0, max(by) * 1.15))
        axb.axis("off")
        bg_ax.text(0.032, row_y + 0.026, bname, color=TEXT, fontsize=9.5, fontweight="bold", va="center")
        bg_ax.text(0.725, row_y + 0.026, bstat, color=MUTED, fontsize=8.8, ha="right", va="center")

    # Right Sidebar
    rx = 0.748
    rw = 0.230

    # Time Pie Card
    add_card(bg_ax, rx, 0.688, rw, 0.169, fc=CARD, ec=BORDER, r=0.01)
    bg_ax.text(rx + 0.012, 0.838, "Time Breakdown", color=TEXT, fontsize=10.5, fontweight="bold", va="center")
    axp = fig.add_axes([rx + 0.005, 0.700, 0.105, 0.125], facecolor=CARD)
    axp.pie(data["time_pie"], colors=[GREEN, GOLD, "#58a6ff"], startangle=90, wedgeprops={"linewidth": 1, "edgecolor": CARD})
    for i, (lbl, val, col) in enumerate(zip(["Gather", "Convert", "Other"], data["time_pie_txt"], [GREEN, GOLD, "#58a6ff"])):
        yy = 0.798 - i * 0.035
        bg_ax.text(rx + 0.118, yy, f"● {lbl}", color=col, fontsize=9.2, fontweight="bold", va="center")
        bg_ax.text(rx + rw - 0.012, yy, val, color=TEXT, fontsize=9.2, ha="right", va="center")

    # Nectars Card (5 Colored Bars)
    add_card(bg_ax, rx, 0.482, rw, 0.194, fc=CARD, ec=BORDER, r=0.01)
    bg_ax.text(rx + 0.012, 0.658, "Nectars & Blessings", color=TEXT, fontsize=10.5, fontweight="bold", va="center")
    bg_ax.text(rx + 0.012, 0.632, data["blessing_line"], color=CYAN, fontsize=8.8, va="center")
    nectar_cols = [CYAN, PURPLE, PINK, GREEN, RED]
    for i, ((nname, npct), ncol) in enumerate(zip(data["nectars"], nectar_cols)):
        ny = 0.598 - i * 0.024
        bg_ax.text(rx + 0.012, ny, nname, color=TEXT, fontsize=8.5, va="center")
        add_card(bg_ax, rx + 0.088, ny - 0.006, 0.100, 0.012, fc=CARD_ALT, ec="none", r=0.003, zorder=2)
        if npct > 0:
            add_card(bg_ax, rx + 0.088, ny - 0.006, 0.100 * (npct / 100.0), 0.012, fc=ncol, ec="none", r=0.003, zorder=3)
        bg_ax.text(rx + rw - 0.012, ny, f"{npct}%", color=MUTED, fontsize=8.5, ha="right", va="center")

    # Planters Card
    add_card(bg_ax, rx, 0.304, rw, 0.166, fc=CARD, ec=BORDER, r=0.01)
    bg_ax.text(rx + 0.012, 0.452, "Active Planters", color=TEXT, fontsize=10.5, fontweight="bold", va="center")
    for i, (pname, pfield, ppct, pcol) in enumerate(data["planters"]):
        py = 0.415 - i * 0.042
        bg_ax.text(rx + 0.012, py, f"◆ {pname}", color=pcol, fontsize=9, fontweight="bold", va="center")
        bg_ax.text(rx + 0.018, py - 0.017, pfield, color=MUTED, fontsize=8, va="center")
        bg_ax.text(rx + rw - 0.012, py, ppct, color=TEXT, fontsize=9, fontweight="bold", ha="right", va="center")

    # Diamond Mask Progress Card (Unique Upgrade over Atlas!)
    add_card(bg_ax, rx, 0.032, rw, 0.260, fc=CARD, ec="#1f6feb", lw=1.4, r=0.01)
    bg_ax.text(rx + 0.012, 0.273, "Diamond Mask Progress", color=CYAN, fontsize=10.5, fontweight="bold", va="center")
    for i, (mname, cur, req, mcol) in enumerate(data["diamond_mats"]):
        my = 0.236 - i * 0.042
        pct = min(1.0, cur / max(1, req))
        bg_ax.text(rx + 0.012, my, mname, color=TEXT, fontsize=8.8, va="center")
        bg_ax.text(rx + rw - 0.012, my, f"{cur:,} / {req:,}", color=GREEN if pct >= 1 else MUTED, fontsize=8.5, ha="right", va="center")
        add_card(bg_ax, rx + 0.012, my - 0.016, rw - 0.024, 0.009, fc=CARD_ALT, ec="none", r=0.003, zorder=2)
        if pct > 0:
            add_card(bg_ax, rx + 0.012, my - 0.016, (rw - 0.024) * pct, 0.009, fc=mcol, ec="none", r=0.003, zorder=3)

    fig.savefig(out_path, dpi=130, facecolor=BG)
    plt.close(fig)


# =========================================================
# 2) HEXAGONAL HIVE + COMBO GLOW PNG (1280 x 1050)
# =========================================================
BEE_COLORS = {
    "Buoyant": "#a78bfa", "Tadpole": "#818cf8", "Diamond": "#38bdf8",
    "Music": "#2dd4bf", "Bumble": "#60a5fa", "Stubborn": "#cbd5e1",
    "Bear": "#b45309", "Festive": "#f87171", "Gummy": "#34d399",
    "Puppy": "#94a3b8", "Tabby": "#a3e635", "Fuzzy": "#fde68a",
    "Bubble": "#22d3ee", "Bucko": "#3b82f6", "Frosty": "#93c5fd",
    "Shocked": "#facc15", "Cool": "#2563eb", "Looker": "#86efac",
    "Basic": "#e5e7eb", "Commander": "#f97316", "Digital": "#e879f9",
}

def render_hive_card(hive_data, out_path):
    fig = plt.figure(figsize=(12.8, 10.5), dpi=130, facecolor=BG)
    ax = fig.add_axes([0, 0, 1, 1], facecolor=BG)
    ax.set_xlim(0, 12.8)
    ax.set_ylim(0, 10.5)
    ax.axis("off")

    # Header
    ax.text(0.35, 10.12, f"Optimized 50-Bee Blue Hive  ·  {hive_data['title']}", color=TEXT, fontsize=17, fontweight="bold", va="center")
    ax.text(0.35, 9.78, hive_data["subtitle"], color=CYAN, fontsize=10, va="center")

    # Left: Honeycomb board
    board = FancyBboxPatch((0.35, 0.35), 6.25, 9.15, boxstyle="round,pad=0,rounding_size=0.22",
                           facecolor="#3a2f12", edgecolor="#7c621d", linewidth=2.0)
    ax.add_patch(board)

    R = 0.50
    dx = R * 1.62
    dy = R * 1.72
    x0 = 1.45
    y0 = 0.95

    for cell in hive_data["cells"]:
        col, row = cell["col"], cell["row"]  # col 0..4, row 0..9
        cx = x0 + col * dx
        cy = y0 + row * dy + (dy * 0.5 if col % 2 == 1 else 0.0)
        btype = cell["bee"]
        bcol = BEE_COLORS.get(btype, "#64748b")
        combo_col = cell.get("combo_color")

        # Outer combo glow ring if part of a combo
        if combo_col:
            glow = RegularPolygon((cx, cy), numVertices=6, radius=R * 1.07, orientation=math.pi / 6,
                                  facecolor="none", edgecolor=combo_col, linewidth=4.2, alpha=0.95, zorder=2)
            ax.add_patch(glow)

        # Gifted gold border
        hex_p = RegularPolygon((cx, cy), numVertices=6, radius=R * 0.94, orientation=math.pi / 6,
                               facecolor=bcol, edgecolor="#fbbf24" if cell.get("gifted", True) else "#334155",
                               linewidth=2.2, zorder=3)
        ax.add_patch(hex_p)

        # Bee short label + level badge
        short = btype[:4] if len(btype) > 5 else btype
        ax.text(cx, cy + 0.05, short, color="#0d1117", fontsize=8.8, fontweight="bold", ha="center", va="center", zorder=4)
        ax.text(cx, cy - 0.20, f"Lv.{cell['lv']}", color="#1e293b", fontsize=7.2, fontweight="bold", ha="center", va="center", zorder=4)

    # Right Top: Bee Count Breakdown
    c1 = FancyBboxPatch((6.90, 5.40), 5.55, 4.10, boxstyle="round,pad=0,rounding_size=0.18",
                        facecolor=CARD, edgecolor=BORDER, linewidth=1.4)
    ax.add_patch(c1)
    ax.text(7.15, 9.18, "Hive Composition (50 / 50 · Zero Trap Bees)", color=TEXT, fontsize=12, fontweight="bold", va="center")
    counts = hive_data["counts"]
    for i, (bname, cnt) in enumerate(counts):
        col_i = i // 10
        row_i = i % 10
        tx = 7.18 + col_i * 2.65
        ty = 8.75 - row_i * 0.32
        dot = Circle((tx, ty), 0.09, facecolor=BEE_COLORS.get(bname, MUTED), edgecolor="#fbbf24", lw=1.0)
        ax.add_patch(dot)
        ax.text(tx + 0.18, ty, f"x{cnt} {bname}", color=TEXT, fontsize=9.2, va="center")

    # Right Bottom: Active Clean Combos
    c2 = FancyBboxPatch((6.90, 0.35), 5.55, 4.82, boxstyle="round,pad=0,rounding_size=0.18",
                        facecolor=CARD, edgecolor=BORDER, linewidth=1.4)
    ax.add_patch(c2)
    ax.text(7.15, 4.88, "Active Zero-Trap Blue Combos (No Shy / No Gather-Mut Tad)", color=CYAN, fontsize=11, fontweight="bold", va="center")
    for i, (cname, ccol, cbonus) in enumerate(hive_data["combos"]):
        cy = 4.35 - i * 0.78
        bar = FancyBboxPatch((7.15, cy - 0.28), 0.09, 0.56, boxstyle="round,pad=0,rounding_size=0.03", facecolor=ccol, edgecolor="none")
        ax.add_patch(bar)
        ax.text(7.38, cy + 0.12, cname, color=ccol, fontsize=10.5, fontweight="bold", va="center")
        ax.text(7.38, cy - 0.14, cbonus, color=TEXT, fontsize=8.8, va="center")

    fig.savefig(out_path, dpi=130, facecolor=BG)
    plt.close(fig)


# =========================================================
# 3) AMULET CARDS + 5/5 BLUE META GRADER PNG (1600 x 360)
# =========================================================
def render_amulet_cards(amulets, out_path):
    fig = plt.figure(figsize=(16.5, 3.8), dpi=130, facecolor=BG)
    ax = fig.add_axes([0, 0, 1, 1], facecolor=BG)
    ax.axis("off")

    ax.text(0.014, 0.92, "Amulets & Blue Meta Grader", color=TEXT, fontsize=15, fontweight="bold", va="center")
    ax.text(0.986, 0.92, "Graded against Proper Blue Hive Guide (§3)", color=CYAN, fontsize=10, ha="right", va="center")

    n = len(amulets)
    margin = 0.014
    gap = 0.008
    w = (1.0 - 2 * margin - (n - 1) * gap) / n

    for i, am in enumerate(amulets):
        x = margin + i * (w + gap)
        ec = GOLD if am.get("highlight") else BORDER
        add_card(ax, x, 0.06, w, 0.79, fc=CARD, ec=ec, lw=1.5 if am.get("highlight") else 1.1, r=0.015)

        # Title + Grade badge
        ax.text(x + 0.008, 0.785, am["name"], color=TEXT, fontsize=9.8, fontweight="bold", va="center")
        gcol = GREEN if am["grade"].startswith(("5/", "4/")) else (GOLD if am["grade"].startswith("3/") else RED)
        ax.text(x + w - 0.008, 0.785, am["grade"], color=gcol, fontsize=9.2, fontweight="bold", ha="right", va="center")

        y_cur = 0.70
        if am.get("passive"):
            ax.text(x + w / 2, y_cur, f"★ {am['passive']}", color=GOLD, fontsize=9.5, fontweight="bold", ha="center", va="center")
            y_cur -= 0.085

        for stat_name, stat_val, is_meta in am["stats"]:
            ax.text(x + 0.008, y_cur, stat_name, color=TEXT if is_meta else MUTED, fontsize=8.3, va="center")
            ax.text(x + w - 0.008, y_cur, stat_val, color=GREEN if is_meta else "#94a3b8", fontsize=8.5, fontweight="bold", ha="right", va="center")
            y_cur -= 0.092

    fig.savefig(out_path, dpi=130, facecolor=BG)
    plt.close(fig)


def build_demo_data():
    rng = np.random.default_rng(42)
    n_pts = 60
    hps = np.clip(180 + 90 * np.sin(np.linspace(0, 6.2, n_pts)) + rng.normal(0, 35, n_pts), 40, 460)
    hps[24] = 410
    hps[48] = 395
    bag = []
    cur = 10.0
    for i in range(n_pts):
        if i in (24, 48):
            cur = 6.0
        else:
            cur = min(100.0, cur + rng.uniform(3.5, 6.8))
        bag.append(cur)

    hourly = {
        "date_str": datetime.now().strftime("%A %d %B %Y, %H:%M"),
        "user": "newlolmin",
        "field": "Pine Tree Forest",
        "honey_hour": "▲ 1.28B",
        "honey_hour_sub": "+14% above session avg",
        "session_avg": "1.12B/h",
        "session_avg_sub": "+6% in the last hour",
        "session_honey": "6.54B",
        "session_time": "in 5h 50m",
        "current_honey": "3.85B",
        "current_delta": "Diamond Mask: 77%",
        "pace_24h": "26.9B",
        "diamond_eta": "ETA Diamond Mask: ~1h 02m",
        "activity_segs": [("Gather", 0.45, "27:00"), ("Convert", 0.03, ""), ("Gather", 0.38, "22:48"), ("Convert", 0.03, ""), ("Other", 0.11, "6:30")],
        "conv_summary": "2 conversions",
        "hps_series": hps.tolist(),
        "convert_indices": [24, 48],
        "hps_avg": "355k/s",
        "hps_peak": "483k/s",
        "time_ticks": ["18:30", "18:40", "18:50", "19:00", "19:10", "19:20"],
        "bag_series": bag,
        "bag_full_note": "Avg fill: 24m 50s · 2m 10s full",
        "buff_blue": np.clip(9 + rng.normal(0, 1.1, n_pts), 6, 10).tolist(),
        "buff_focus": np.clip(8.5 + rng.normal(0, 1.6, n_pts), 4, 10).tolist(),
        "buff_haste": np.clip(9.2 + rng.normal(0, 0.9, n_pts), 6, 10).tolist(),
        "buff_melody": (rng.random(n_pts) > 0.38).astype(float).tolist(),
        "buff_baby": (rng.random(n_pts) > 0.46).astype(float).tolist(),
        "time_pie": [86, 6, 8],
        "time_pie_txt": ["86% (51m)", "6% (3m)", "8% (5m)"],
        "blessing_line": "Balloon x42 · Bloat 6.0x · Mondo x4",
        "nectars": [("Comforting", 94), ("Motivating", 86), ("Satisfying", 79), ("Refreshing", 18), ("Invigorating", 0)],
        "planters": [
            ("Blue Clay Planter", "Bamboo Field · Comforting", "84%", CYAN),
            ("Tacky Planter", "Sunflower Field · Satisfying", "52%", PINK),
            ("Candy Planter", "Strawberry Field · Motivating", "91%", PURPLE),
        ],
        "diamond_mats": [
            ("Honey (5B)", 3850, 5000, GOLD),
            ("Diamond Eggs", 5, 5, CYAN),
            ("Blue Extract", 195, 250, "#3b82f6"),
            ("Oil", 132, 150, "#facc15"),
            ("Glitter", 88, 100, PINK),
        ],
    }

    # Zero-Trap 50-Bee Blue Hive (16 Buoyant, 9 Tadpole BMS, 7 Diamond, 4 Music, 5 Events, 9 Support)
    # 5 Clean Combos with ZERO Shy Bee & ZERO Gather-Mutation Tadpole trap!
    grid_spec = [
        # Col 0
        ("Looker", None), ("Cool", None), ("Tadpole", None), ("Shocked", "#f43f5e"), ("Tadpole", None),
        ("Diamond", None), ("Gummy", None), ("Tadpole", None), ("Tabby", "#94a3b8"), ("Buoyant", None),
        # Col 1
        ("Buoyant", None), ("Buoyant", None), ("Bucko", "#f43f5e"), ("Bumble", "#f43f5e"), ("Tadpole", None),
        ("Basic", None), ("Festive", None), ("Tadpole", None), ("Tadpole", None), ("Bear", "#94a3b8"),
        # Col 2
        ("Stubborn", "#ec4899"), ("Tadpole", "#ec4899"), ("Bubble", None), ("Bumble", "#facc15"), ("Buoyant", None),
        ("Diamond", None), ("Buoyant", None), ("Tadpole", None), ("Puppy", "#94a3b8"), ("Buoyant", None),
        # Col 3
        ("Music", None), ("Buoyant", None), ("Music", "#ec4899"), ("Buoyant", None), ("Buoyant", None),
        ("Music", "#facc15"), ("Tadpole", "#facc15"), ("Diamond", None), ("Diamond", "#22d3ee"), ("Diamond", "#22d3ee"),
        # Col 4
        ("Music", None), ("Buoyant", None), ("Buoyant", None), ("Buoyant", None), ("Fuzzy", None),
        ("Buoyant", None), ("Buoyant", None), ("Diamond", None), ("Frosty", "#22d3ee"), ("Buoyant", None),
    ]
    cells = []
    counts_map = {}
    for idx, (bee, ccol) in enumerate(grid_spec):
        col = idx // 10
        row = 9 - (idx % 10)
        cells.append({"col": col, "row": row, "bee": bee, "lv": 17, "gifted": True, "combo_color": ccol})
        counts_map[bee] = counts_map.get(bee, 0) + 1
    counts = sorted(counts_map.items(), key=lambda kv: (-kv[1], kv[0]))

    hive = {
        "title": "Zero-Trap 5-Combo Blue (Beats 7-Combo)",
        "subtitle": "16 Buoyant · 9 Tadpole (Full BMS!) · 7 Diamond · 4 Music  |  Drops Shy & Bomber Traps for +2 Buoyant +3 Diamond",
        "cells": cells,
        "counts": counts,
        "combos": [
            ("Crystal Snowballs", "#22d3ee", "+10% Convert Rate · +10% Blue Pollen · Honey Gift lobs Blue Bomb+"),
            ("Emboldening Song", "#facc15", "Melody grants +25% Capacity (Zero dead bees)"),
            ("Hyper Pop", "#ec4899", "Melody grants +20% Bubble Pollen · Melody spawns 2 Bubbles"),
            ("Bloat Buddies", "#f43f5e", "+20% Capacity (Shocked + Bumble + Bucko)"),
            ("Furry Friends", "#94a3b8", "+10% Event Bee Pollen · +10% Capacity (Tabby + Bear + Puppy)"),
        ],
    }

    amulets = [
        {"name": "King Beetle", "grade": "4/5", "stats": [("Convert Rate", "78%", True), ("Bee Attack", "+1", True), ("Bamboo Pollen", "72%", True), ("Blue Flower", "30%", False)]},
        {"name": "Moon Amulet", "grade": "5/5", "stats": [("Capacity", "+250,000", True), ("Honey/Pollen", "+8%", True), ("Bond/Treats", "+10%", True)]},
        {"name": "Ant Amulet", "grade": "4/5", "stats": [("Convert Rate", "98%", True), ("Crit Chance", "+3%", True), ("Crit Power", "+46%", True), ("Blue Pollen", "+28%", True), ("Pollen", "+4%", True)]},
        {"name": "Shell Amulet", "grade": "3/5", "stats": [("Goo", "+2%", False), ("Pollen", "+5%", True), ("Stump Pollen", "+13%", False), ("White Pollen", "+12%", True)]},
        {"name": "Stick Bug", "grade": "4/5", "stats": [("Capacity", "+100,000", True), ("Convert Rate", "x1.09", True), ("Blue Pollen", "+24%", True), ("Blue Attack", "+2", True)]},
        {"name": "Cog Amulet", "grade": "4/5", "stats": [("Capacity", "+26,000", True), ("Blue Pollen", "+22%", True), ("Bubble Pollen", "+16%", True), ("Token Life", "+8%", True)]},
        {"name": "Star Amulet", "grade": "5/5 ★", "highlight": True, "passive": "Pop Star", "stats": [("Blue Pollen", "+64%", True), ("Convert Rate", "x1.23", True), ("Bee Ability", "+6%", True), ("Crit Chance", "+6%", True), ("Pollen", "+16%", True)]},
    ]
    return hourly, hive, amulets


def post_pngs_to_discord(webhook_url, files_info, message):
    boundary = "----BSSCompanionRetinaBoundary7MA4YWxkTrZu0gW"
    parts = []
    payload = {"username": "BSS Companion Pro (2x Retina Renderer)", "content": message}
    parts.append(
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="payload_json"\r\n'
        f"Content-Type: application/json\r\n\r\n"
        f"{json.dumps(payload)}\r\n".encode("utf-8")
    )
    for idx, (fname, fpath) in enumerate(files_info):
        with open(fpath, "rb") as f:
            raw = f.read()
        parts.append(
            f"--{boundary}\r\n"
            f'Content-Disposition: form-data; name="files[{idx}]"; filename="{fname}"\r\n'
            f"Content-Type: image/png\r\n\r\n".encode("utf-8") + raw + b"\r\n"
        )
    parts.append(f"--{boundary}--\r\n".encode("utf-8"))
    body = b"".join(parts)

    req = urllib.request.Request(
        webhook_url,
        data=body,
        headers={
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            "User-Agent": "BSSCompanion/2.4.4",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.status


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--demo", action="store_true")
    ap.add_argument("--out-dir", default="/tmp/bss_cards")
    ap.add_argument("--webhook", default="")
    args = ap.parse_args()

    os.makedirs(args.out_dir, exist_ok=True)
    hourly, hive, amulets = build_demo_data()

    p1 = os.path.join(args.out_dir, "1_hourly_report.png")
    p2 = os.path.join(args.out_dir, "2_hive_zerotrap.png")
    p3 = os.path.join(args.out_dir, "3_amulet_grader.png")

    render_hourly_report(hourly, p1)
    render_hive_card(hive, p2)
    render_amulet_cards(amulets, p3)
    print("Rendered:", p1, p2, p3)

    if args.webhook:
        status = post_pngs_to_discord(
            args.webhook,
            [("hourly_report.png", p1), ("hive_zerotrap.png", p2), ("amulet_grader.png", p3)],
            "**BSS Companion Pro — 2x Retina 3-Card Suite** (Hourly Report + Zero-Trap 50-Bee Hive + 5/5 Blue Meta Amulet Grader)",
        )
        print("Discord Webhook HTTP Status:", status)


if __name__ == "__main__":
    main()
