#!/usr/bin/env python3
"""Build DR7-Studio Map #18 `Sau lưng núi Teinan` (`teinan_back`, v0.33.0 official — 4950x1350).

Lush Mount Teinan rear plateau calibrated 1:1 to `Núi Teinan` (`rocky_plateau`) sky, cliff
AND walking-ground tonal contrast (`p10 ~ 75..82`, `luma ~ 136`, natural Mount Teinan greens
`sat ~ 0.56..0.66`, ZERO neon wash-out & ZERO "ghép ảnh" pasted-on feel!), generated 100%
via `local:codex-cli` (`$0.00` API):
1) **Standalone 8-Leg Frieza Spaceship Entity v5 (`942x480 px`, `H_ship = 480.0 px`)**:
   - Front-left cabin bay hatch **OPENED DOWNWARD AS A STEPPED METALLIC BOARDING RAMP
     RESTING SOLIDLY ON THE GROUND** (`wy = 854`) with recessed dark cabin doorway interior,
   - **8 uniform-diameter blue-purple porthole lights** aligned along ONE smooth curve,
   - ALL **8 symmetric grounded spider-claw legs** plunging into **TWO-LAYER UPHEAVED CRACKED
     EARTH MOUNDS** (`8` rear radial cracked sandstone impact slabs + `8` FRONT raised broken
     soil/rock clod ridges jutting upward right around every claw tip + `1` ramp ground pad,
     `0` hollow black pits) + **FULL SOLID 4-WAY 2-convex Tile Box (`one_way=false`)**;
2) **6 Completely Unique Cel-Ink Mount Teinan Tree Species across 9 Treeline Slots (`z_index = -16`)**:
   - Zero twin/clone trees on screen: 6 distinct silhouettes, trunk curves/leans, branch forks,
     branch directions, heights (`524..567 px`, avg `~545 px` = `+65 px` vs `480 px` ship),
     and natural green color temperatures (forest-emerald, sunlit olive-meadow, cool jade,
     spring meadow, woodland moss, pine-emerald);
   - **ALL 9 trunk-covering bushes REMOVED** so every unique gnarled trunk & root is 100% visible!
   - **45 fluttering falling natural-green leaves** (`60 FPS`, 1 Draw Call, `z_index = 22`);
3) **Continuous Low-Grass Hedgerow Beneath Tree Roots Raised +10% (`z_index = -13`)**:
   - 14 overlapping organically-sculpted low meadow grass strips (`wy = 758..765`, `scale_y × 1.10`)
     in calm natural Mount Teinan green harmonizing with ground & fighters;
4) **100% Full Lush Green Lower Cliff Wall (`z_index = 25`)**:
   - 18 overlapping dense natural-green cascading grass/fern/vine panels (`wy = 852..1205`) crowned
     by 20 organically-sculpted rim bushes (gently dipping under the spaceship's front claws so
     every claw's upheaved earth cracks & open ramp stay 100% unobstructed, ZERO bare rock!).
"""

from __future__ import annotations

import hashlib
import json
import math
import re
import shutil
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
WORK_V1_DIR = ROOT / "work" / "teinan_back_v1"
WORK_V2_DIR = ROOT / "work" / "teinan_back_v2"
WORK_V3_DIR = ROOT / "work" / "teinan_back_v3"
WORK_V4_DIR = ROOT / "work" / "teinan_back_v4"
WORK_V5_DIR = ROOT / "work" / "teinan_back_v5"
WORK_V6_DIR = ROOT / "work" / "teinan_back_v6"
WORK_DIR = ROOT / "work" / "teinan_back_v7"
MAP_DIR = ROOT / "assets" / "maps" / "teinan_back"
SRC_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"

ROCKY_DIR = ROOT / "assets" / "maps" / "rocky_plateau"
ROCKY_DUST_SRC = ROCKY_DIR / "fx" / "ground_dust.png"
ROCKY_EXT_SRC = ROCKY_DIR / "rocky-plateau-extended-4steps.png"

EXT_W = 4950  # Exact 3/4 of rocky_plateau (6600 * 3 / 4 = 4950)
EXT_H = 1350
MAP_LEFT_X = -240
MAP_RIGHT_X = 4710  # -240 + 4950
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
GROUND_Y = 840.0
ENTRY_SPAWN_X = 4560.0
TILE_PX = 32

# Standalone Frieza Spaceship exact world geometry (`H_ship = 480.0 px`)
SHIP_WORLD_W = 942.0
SHIP_WORLD_H = 480.0
SHIP_CENTER_X = 325.0
SHIP_BOTTOM_Y = 862.0
SHIP_LEFT_X = SHIP_CENTER_X - SHIP_WORLD_W * 0.5  # -146.0
SHIP_TOP_Y = SHIP_BOTTOM_Y - SHIP_WORLD_H         # 382.0

# Demo v6: 6 completely distinct cel-ink tree species with LUSH WIDENED CANOPIES (+18%..+38% crown spread, trunks preserved 1.00x!)
# (sprite_id, world_x, scale_x, scale_y, flip_x, root_y) — avg height ~545px (+65px taller than 480px ship!)
TREE_TARGET_H = 540.0
TREE_SPECS: list[tuple[str, float, float, float, bool, float]] = [
    ("tree_v5_3_jade_broad",    1175.0, 0.98, 1.00, False, 744.0),  # Broad 4-arm cool jade oak framing spaceship
    ("tree_v5_2_olive_lean",    1635.0, 1.02, 1.03, False, 748.0),  # Slender left-leaning warm olive tree (widened crown!)
    ("tree_v5_5_moss_tall",     2030.0, 1.02, 1.05, False, 745.0),  # Stately tall high-forked multi-dome woodland tree (widened crown!)
    ("tree_v5_1_gnarled_oak",   2485.0, 0.97, 0.99, False, 746.0),  # Thick gnarled right-reaching oak
    ("tree_v5_6_sinuous_split", 2995.0, 1.00, 1.01, False, 748.0),  # Sculptural S-curved split-canopy pine-emerald (widened crown!)
    ("tree_v5_4_meadow_sweep",  3395.0, 0.98, 1.02, False, 744.0),  # Right-leaning fresh sunlit meadow tree (widened crown!)
    ("tree_v5_1_gnarled_oak",   3990.0, 0.95, 0.97, True,  747.0),  # Mirrored left-reaching oak (clear breathing room from #6!)
    ("tree_v5_5_moss_tall",     4355.0, 1.00, 1.04, True,  744.0),  # Mirrored tall woodland tree (2,325px away from #3)
    ("tree_v5_2_olive_lean",    4660.0, 1.02, 1.01, True,  747.0),  # Mirrored right-leaning olive welcoming entry (3,025px away)
]
TREE_XS = [spec[1] for spec in TREE_SPECS]

FLOOR_PROFILE: list[dict[str, Any]] = [
    {"x": float(MAP_LEFT_X), "y": GROUND_Y, "walkable": True},
    {"x": float(MAP_RIGHT_X), "y": GROUND_Y, "walkable": True},
]


def _make_solid_tile_box(bid: str, polygon_pts: list[list[float]]) -> dict[str, Any]:
    xs = [float(p[0]) for p in polygon_pts]
    ys = [float(p[1]) for p in polygon_pts]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    return {
        "id": bid,
        "piece_id": "",
        "render": False,
        "elevated_beam": True,
        "solid_building_box": True,
        "one_way": False,
        "x": min_x,
        "y": min_y,
        "w": max_x - min_x,
        "thickness_px": max_y - min_y,
        "solid_inset_left_px": 0.0,
        "solid_inset_right_px": 0.0,
        "solid_polygon": [[float(p[0]), float(p[1])] for p in polygon_pts],
    }


SOLID_SPACESHIP_BOXES: list[dict[str, Any]] = [
    _make_solid_tile_box(
        "tb_spaceship_hull_main",
        [
            [-60.0, 544.0],
            [-28.0, 514.0],
            [120.0, 422.0],
            [180.0, 399.0],
            [240.0, 387.0],
            [310.0, 382.0],
            [380.0, 386.0],
            [450.0, 399.0],
            [520.0, 424.0],
            [580.0, 459.0],
            [640.0, 506.0],
            [696.0, 554.0],
            [748.0, 622.0],
            [780.0, 712.0],
            [655.0, 844.0],
            [18.0, 844.0],
            [-132.0, 728.0],
            [-100.0, 628.0],
        ],
    ),
    _make_solid_tile_box(
        "tb_spaceship_canopy_dome",
        [
            [-6.0, 504.0],
            [16.0, 462.0],
            [40.0, 438.0],
            [64.0, 428.0],
            [92.0, 425.0],
            [118.0, 427.0],
            [124.0, 502.0],
            [6.0, 548.0],
        ],
    ),
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def ensure_dirs() -> None:
    for d in (MAP_DIR, SRC_DIR, TILES_DIR, FX_DIR):
        d.mkdir(parents=True, exist_ok=True)
    gdignore = SRC_DIR / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")


def sync_sources() -> None:
    copies = [
        (WORK_V3_DIR / "gen_p1_clean_bg" / "generated.png",        SRC_DIR / "teinan_back_v3_panel1_clean.png"),
        (WORK_V2_DIR / "gen_panel2" / "generated.png",             SRC_DIR / "teinan_back_v2_panel2.png"),
        (WORK_V2_DIR / "gen_panel3_clean" / "generated.png",       SRC_DIR / "teinan_back_v2_panel3.png"),
        (WORK_V2_DIR / "gen_panel4" / "generated.png",             SRC_DIR / "teinan_back_v2_panel4.png"),
        (WORK_DIR / "gen_ground_p1_v7" / "generated.png",          SRC_DIR / "teinan_back_v7_ground_p1.png"),
        (WORK_DIR / "gen_ground_p2_v7" / "generated.png",          SRC_DIR / "teinan_back_v7_ground_p2.png"),
        (WORK_DIR / "gen_ground_p3_v7" / "generated.png",          SRC_DIR / "teinan_back_v7_ground_p3.png"),
        (WORK_V5_DIR / "gen_spaceship_v5" / "generated.png",       SRC_DIR / "teinan_back_v5_spaceship.png"),
        (WORK_V5_DIR / "gen_upheaved_cracks_v5" / "generated.png", SRC_DIR / "teinan_back_v5_upheaved_cracks.png"),
        (WORK_V5_DIR / "gen_trees_set_a_v5" / "generated.png",     SRC_DIR / "teinan_back_v5_trees_a.png"),
        (WORK_V5_DIR / "gen_trees_set_b_v5" / "generated.png",     SRC_DIR / "teinan_back_v5_trees_b.png"),
        (WORK_V4_DIR / "gen_fresh_foliage_v4" / "generated.png",   SRC_DIR / "teinan_back_v4_foliage.png"),
        (WORK_V3_DIR / "gen_tree_bush_sheet" / "generated.png",    SRC_DIR / "teinan_back_v3_trees_bushes.png"),
        (WORK_V3_DIR / "gen_leaves_and_cracks" / "generated.png",  SRC_DIR / "teinan_back_v3_leaves_cracks.png"),
        (WORK_V1_DIR / "gen_props" / "generated.png",              SRC_DIR / "teinan_back_v1_props.png"),
    ]
    for src, dst in copies:
        if src.is_file():
            shutil.copy2(src, dst)


def calibrate_mount_teinan(
    rgb_u8: np.ndarray,
    is_sprite: bool = False,
    ship_gentle: bool = False,
    fresh_greenery: bool = False,
    cel_tree: bool = False,
    earth_crack: bool = False,
) -> np.ndarray:
    """Calibrate panorama & sprites 1:1 to `Núi Teinan` (`rocky_plateau`) grounding & contrast!

    Eliminates Demo v4's pasted-on ('ghép ảnh') mismatch by:
    - Restoring deep earthy ground contrast (`p10 ~ 75..82`, `std ~ 42..46`) instead of washed-out `p10=114`,
    - Taming hyper-saturated neon grass (`sat 0.86 -> natural sunlit Mount Teinan 0.56..0.66`),
    - Preserving crisp cel-ink bark/foliage hue diversity across all 6 distinct v5 tree species & cracked earth mounds.
    """
    f = rgb_u8.astype(np.float32) / 255.0
    luma = 0.299 * f[..., 0] + 0.587 * f[..., 1] + 0.114 * f[..., 2]
    if ship_gentle:
        sat_keep = 0.88
        f = luma[..., None] + (f - luma[..., None]) * sat_keep
        shadow_lift = 0.016 * np.power(np.clip(1.0 - luma, 0.0, 1.0), 2.2)
        f[..., 0] += shadow_lift * 0.90
        f[..., 1] += shadow_lift * 0.94
        f[..., 2] += shadow_lift * 1.04
        return np.clip(np.round(f * 255.0), 0, 255).astype(np.uint8)

    if cel_tree:
        # Preserve each of the 6 unique tree species' natural green hues & crisp dark cel-ink bark outlines!
        sat_keep = 0.92
        f = luma[..., None] + (f - luma[..., None]) * sat_keep
        # Gentle daylight warmth matching rocky_plateau without washing out dark leaf crevices
        f = 0.48 + (f - 0.48) * 1.03
        f[..., 0] += 0.008 * np.clip(luma, 0.0, 1.0)
        f[..., 2] -= 0.006 * np.clip(luma, 0.0, 1.0)
        return np.clip(np.round(f * 255.0), 0, 255).astype(np.uint8)

    if earth_crack:
        # Crisp warm Mount Teinan sandstone-brown soil + deep dark ink fracture crevices!
        sat_keep = 0.88
        f = luma[..., None] + (f - luma[..., None]) * sat_keep
        f = 0.46 + (f - 0.46) * 1.06
        f[..., 0] *= 0.99
        f[..., 1] *= 0.97
        f[..., 2] *= 0.95
        return np.clip(np.round(f * 255.0), 0, 255).astype(np.uint8)

    if fresh_greenery:
        # Natural sunlit Mount Teinan botanical green (`sat ~ 0.58..0.66`, ZERO radioactive `sat=0.86` neon glare!)
        mx = np.maximum(np.maximum(f[..., 0], f[..., 1]), f[..., 2])
        mn = np.minimum(np.minimum(f[..., 0], f[..., 1]), f[..., 2])
        pix_sat = np.where(mx > 1e-3, (mx - mn) / np.maximum(mx, 1e-3), 0.0)
        # Compress overly electric greens while keeping deep leaf shadows & sunlit warm-olive leaf tips rich!
        over_sat = np.clip((pix_sat - 0.56) / 0.44, 0.0, 1.0)
        sat_keep = 0.88 - 0.16 * over_sat
        f = luma[..., None] + (f - luma[..., None]) * sat_keep[..., None]
        is_bright_leaf = np.clip((f[..., 1] - f[..., 2]) * 2.5, 0.0, 1.0) * np.clip((luma - 0.35) * 2.0, 0.0, 1.0)
        # Subtle warm sunlit Mount Teinan olive-green daylight harmony + crisp deeper leaf shadows
        f[..., 0] += 0.024 * is_bright_leaf
        f[..., 1] -= 0.016 * over_sat
        f[..., 2] -= 0.008 * is_bright_leaf
        f = 0.46 + (f - 0.46) * 1.07
        return np.clip(np.round(f * 255.0), 0, 255).astype(np.uint8)

    if not is_sprite:
        h = f.shape[0]
        yy = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
        sky_w = np.clip((0.30 - yy) / 0.12, 0.0, 1.0)
        mtn_w = np.clip((yy - 0.18) / 0.14, 0.0, 1.0) * np.clip((0.68 - yy) / 0.12, 0.0, 1.0)
        # Walking ground band: wy = 710..885 -> img_y = 920..1095 -> yy = 0.68..0.81
        gnd_w = np.clip((yy - 0.65) / 0.06, 0.0, 1.0) * np.clip((0.86 - yy) / 0.05, 0.0, 1.0)
        clf_w = np.clip((yy - 0.82) / 0.06, 0.0, 1.0)
        # Keep airy daylight haze ONLY on distant sky/mountains; keep ZERO washed-out lift on walking ground!
        shadow_lift = (0.060 * (1.0 - 0.88 * gnd_w)) * np.power(np.clip(1.0 - luma, 0.0, 1.0), 1.85)
        sat_keep = 0.82 - 0.05 * mtn_w + 0.03 * sky_w - 0.24 * gnd_w + 0.02 * clf_w
        f = luma[..., None] + (f - luma[..., None]) * sat_keep[..., None]
        f[..., 0] += shadow_lift * 0.92 + 0.022 * sky_w + 0.018 * mtn_w + 0.008 * gnd_w
        f[..., 1] += shadow_lift * 0.95 + 0.010 * sky_w + 0.016 * mtn_w - 0.018 * gnd_w
        f[..., 2] += shadow_lift * 1.14 + 0.044 * sky_w + 0.046 * mtn_w + 0.014 * gnd_w
        # Restore rich dark ground crevices & warm earthy depth matching `rocky_plateau` (`sat ~ 0.58`, `p5 ~ 68`, `std ~ 44`)!
        gnd_deep = np.power(np.clip(f, 0.0, 1.0), 1.0 + 0.16 * gnd_w[..., None])
        gnd_deep = 0.51 + (gnd_deep - 0.51) * (0.95 + 0.18 * gnd_w[..., None])
        # Subtle grounding darken right along the playable walking track (wy=775..865) so dark-outlined fighters sit naturally!
        track_w = np.clip((yy - 0.72) / 0.04, 0.0, 1.0) * np.clip((0.82 - yy) / 0.04, 0.0, 1.0)
        f = gnd_deep * (1.0 - 0.045 * track_w[..., None])
    else:
        shadow_lift = 0.025 * np.power(np.clip(1.0 - luma, 0.0, 1.0), 2.0)
        sat_keep = 0.84
        f = luma[..., None] + (f - luma[..., None]) * sat_keep
        f[..., 0] += shadow_lift * 0.88
        f[..., 1] += shadow_lift * 0.90
        f[..., 2] += shadow_lift * 1.00
        f = 0.50 + (f - 0.50) * 1.02
    return np.clip(np.round(f * 255.0), 0, 255).astype(np.uint8)


def _measure_color_metrics(arr_u8: np.ndarray) -> dict[str, float]:
    f = arr_u8.astype(np.float32)
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    sat = np.where(mx > 1e-3, (mx - mn) / np.maximum(mx, 1e-3), 0.0)
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    return {
        "sat_mean": round(float(sat.mean()), 3),
        "luma_mean": round(float(luma.mean()), 1),
        "luma_std": round(float(luma.std()), 1),
        "p5_luma": round(float(np.percentile(luma, 5)), 1),
        "p95_luma": round(float(np.percentile(luma, 95)), 1),
    }


def _dp_mincut_blend(
    left_ov: np.ndarray,
    right_ov: np.ndarray,
    feather: int = 16,
    margin_left: int = 80,
    margin_right: int = 80,
) -> tuple[np.ndarray, float]:
    h, w, _ = left_ov.shape
    diff = np.mean(np.abs(left_ov.astype(np.float32) - right_ov.astype(np.float32)), axis=2)
    d = diff[:, margin_left : w - margin_right]
    dw = d.shape[1]
    cost = np.zeros_like(d)
    back = np.zeros((h, dw), dtype=np.int32)
    cost[0] = d[0]
    for y in range(1, h):
        prev = cost[y - 1]
        c_mid = prev
        c_left = np.concatenate([[1e9], prev[:-1]]) + 1.5
        c_right = np.concatenate([prev[1:], [1e9]]) + 1.5
        stack = np.stack([c_left, c_mid, c_right], axis=0)
        idx = np.argmin(stack, axis=0)
        cost[y] = d[y] + stack[idx, np.arange(dw)]
        back[y] = idx - 1
    seam = np.zeros(h, dtype=np.int32)
    x = int(np.argmin(cost[-1]))
    seam[-1] = x + margin_left
    for y in range(h - 2, -1, -1):
        x = x + int(back[y + 1, x])
        seam[y] = x + margin_left
    xs = np.arange(w, dtype=np.float32)[None, :]
    s = seam[:, None].astype(np.float32)
    alpha = np.clip((xs - (s - feather)) / (2.0 * feather), 0.0, 1.0)[..., None]
    out = np.round(left_ov.astype(np.float32) * (1.0 - alpha) + right_ov.astype(np.float32) * alpha).astype(np.uint8)
    seam_mae = float(np.mean([diff[y, seam[y]] for y in range(h)]))
    return out, seam_mae


def build_panorama_4950x1350() -> tuple[Image.Image, dict[str, Any]]:
    panels = [
        np.array(Image.open(SRC_DIR / "teinan_back_v3_panel1_clean.png").convert("RGB")),
        np.array(Image.open(SRC_DIR / "teinan_back_v2_panel2.png").convert("RGB")),
        np.array(Image.open(SRC_DIR / "teinan_back_v2_panel3.png").convert("RGB")),
        np.array(Image.open(SRC_DIR / "teinan_back_v2_panel4.png").convert("RGB")),
    ]
    h, w, _ = panels[0].shape
    ov = 796
    canvas = panels[0].copy()
    maes: list[float] = []
    for i in range(1, 4):
        nxt = panels[i]
        cw = canvas.shape[1]
        blended, smae = _dp_mincut_blend(canvas[:, cw - ov : cw], nxt[:, :ov], feather=16, margin_left=80, margin_right=80)
        maes.append(round(smae, 3))
        out = np.zeros((h, cw + w - ov, 3), dtype=np.uint8)
        out[:, : cw - ov] = canvas[:, : cw - ov]
        out[:, cw - ov : cw] = blended
        out[:, cw:] = nxt[:, ov:]
        canvas = out

    total_w = int(canvas.shape[1])
    pano_uncal = Image.fromarray(canvas, "RGB").resize((EXT_W, EXT_H), Image.Resampling.LANCZOS)
    pano_cal_arr = calibrate_mount_teinan(np.array(pano_uncal), is_sprite=False)

    # Demo v7: Replace walking ground band (img_y = 918..1180 -> wy = 708..970) with 3-plate DP-mincut stitched
    # ultra-crisp flat 2D Mount Teinan cel-shaded short ground-hugging grass (`cỏ ngắn bám đất`) + flat sandstone plates!
    # Eliminates blurry tilted top-down grass/daisy noise so pixel-art fighters sit 100% grounded on a flat 2D stage!
    g_panels = [
        np.array(Image.open(SRC_DIR / "teinan_back_v7_ground_p1.png").convert("RGB")),
        np.array(Image.open(SRC_DIR / "teinan_back_v7_ground_p2.png").convert("RGB")),
        np.array(Image.open(SRC_DIR / "teinan_back_v7_ground_p3.png").convert("RGB")),
    ]
    gh, gw, _ = g_panels[0].shape
    g_ov = 520
    g_canvas = g_panels[0].copy()
    g_maes: list[float] = []
    for gi in range(1, 3):
        gnxt = g_panels[gi]
        gcw = g_canvas.shape[1]
        gbl, gsmae = _dp_mincut_blend(g_canvas[:, gcw - g_ov : gcw], gnxt[:, :g_ov], feather=18, margin_left=60, margin_right=60)
        g_maes.append(round(gsmae, 3))
        gout = np.zeros((gh, gcw + gw - g_ov, 3), dtype=np.uint8)
        gout[:, : gcw - g_ov] = g_canvas[:, : gcw - g_ov]
        gout[:, gcw - g_ov : gcw] = gbl
        gout[:, gcw:] = gnxt[:, g_ov:]
        g_canvas = gout

    # Crop y=40..724 (rear grass horizon at ~8.5%, flat short-grass + sandstone walking lane at 8.5..71.3%, cliff lip below)
    g_crop = Image.fromarray(g_canvas[40:, :, :], "RGB").resize((EXT_W, 268), Image.Resampling.LANCZOS)
    g_arr = np.array(g_crop).astype(np.float32)
    # Harmonize ground plate brightness/warmth gently to Mount Teinan daylight without washing out crisp cel-ink cracks!
    gluma = 0.299 * g_arr[..., 0] + 0.587 * g_arr[..., 1] + 0.114 * g_arr[..., 2]
    g_arr = gluma[..., None] + (g_arr - gluma[..., None]) * 0.90
    g_arr = np.clip(g_arr * 0.97 + 4.0, 0.0, 255.0)

    sh_f = pano_cal_arr.astype(np.float32)
    # Blend flat short-grass ground plane cleanly across img_y = 916..1184 (wy = 706..974)
    # Top 34px (wy = 706..740) feathers smoothly right behind tree roots & low grass row (100% invisible transition!)
    gy0, gy1 = 916, 916 + 268
    blend_y = np.ones((268, 1, 1), dtype=np.float32)
    blend_y[:34, 0, 0] = np.linspace(0.0, 1.0, 34, dtype=np.float32) ** 1.3
    blend_y[-22:, 0, 0] = np.linspace(1.0, 0.0, 22, dtype=np.float32)
    sh_f[gy0:gy1] = sh_f[gy0:gy1] * (1.0 - blend_y) + g_arr * blend_y

    # Soft natural grounded daylight shadow beneath standalone 8-leg spaceship belly & lowered open boarding ramp
    yy_s, xx_s = np.mgrid[0:EXT_H, 0:EXT_W]
    dist_s = ((xx_s - (SHIP_CENTER_X - MAP_LEFT_X)) / 445.0) ** 2 + ((yy_s - (795.0 - MAP_TOP_Y)) / 84.0) ** 2
    sh_alpha = 0.42 * np.clip(1.0 - dist_s, 0.0, 1.0) ** 1.40
    # Additional grounded shadow right under open boarding ramp foot (wx = -135..-40, wy = 840..862)
    dist_r = ((xx_s - (-88.0 - MAP_LEFT_X)) / 78.0) ** 2 + ((yy_s - (854.0 - MAP_TOP_Y)) / 24.0) ** 2
    sh_alpha = np.maximum(sh_alpha, 0.44 * np.clip(1.0 - dist_r, 0.0, 1.0) ** 1.5)
    sh_f[..., 0] *= (1.0 - sh_alpha * 0.92)
    sh_f[..., 1] *= (1.0 - sh_alpha * 0.88)
    sh_f[..., 2] *= (1.0 - sh_alpha * 0.78)
    # Replace lower cliff drop-off band (y = 1098..1350 -> wy = 888..1140) with deep shaded Mount Teinan botanical backing
    # so ZERO bare brown cliff rock ever peeks through beneath the hanging foreground ferns & vines (#3)!
    cliff_mask = np.clip((yy_s - 1096.0) / 42.0, 0.0, 1.0)
    cliff_deep = np.clip((yy_s - 1142.0) / 38.0, 0.0, 1.0)
    tex_w = 0.5 + 0.5 * np.sin(xx_s * 0.065 + yy_s * 0.03) * np.cos(xx_s * 0.023 - yy_s * 0.05)
    bg_g_r = 26.0 + 16.0 * tex_w
    bg_g_g = 56.0 + 24.0 * tex_w
    bg_g_b = 20.0 + 12.0 * tex_w
    blend_c = np.clip(0.68 * cliff_mask + 0.28 * cliff_deep, 0.0, 0.95)
    sh_f[..., 0] = sh_f[..., 0] * (1.0 - blend_c) + bg_g_r * blend_c
    sh_f[..., 1] = sh_f[..., 1] * (1.0 - blend_c) + bg_g_g * blend_c
    sh_f[..., 2] = sh_f[..., 2] * (1.0 - blend_c) + bg_g_b * blend_c

    pano_cal_arr = np.clip(np.round(sh_f), 0, 255).astype(np.uint8)
    pano = Image.fromarray(pano_cal_arr, "RGB")

    rp_metrics = _measure_color_metrics(np.array(Image.open(ROCKY_EXT_SRC).convert("RGB"))) if ROCKY_EXT_SRC.is_file() else {}
    tb_metrics = _measure_color_metrics(pano_cal_arr)
    tb_gnd_metrics = _measure_color_metrics(pano_cal_arr[960:1080, :])
    rp_gnd_metrics = _measure_color_metrics(np.array(Image.open(ROCKY_EXT_SRC).convert("RGB"))[960:1080, :]) if ROCKY_EXT_SRC.is_file() else {}
    qa = {
        "raw_size_px": [total_w, h],
        "final_size_px": [EXT_W, EXT_H],
        "overlap_px": ov,
        "dp_seam_maes": maes,
        "ground_v7_dp_seam_maes": g_maes,
        "color_rocky_plateau_ssot": rp_metrics,
        "color_teinan_back_v7": tb_metrics,
        "ground_rocky_plateau_ssot": rp_gnd_metrics,
        "ground_teinan_back_v7": tb_gnd_metrics,
    }
    return pano, qa


def _dilate1(m: np.ndarray) -> np.ndarray:
    out = m.copy()
    out[1:, :] |= m[:-1, :]
    out[:-1, :] |= m[1:, :]
    out[:, 1:] |= m[:, :-1]
    out[:, :-1] |= m[:, 1:]
    return out


def _count_enclosed_key_pockets(alpha_u8: np.ndarray, post_mag: np.ndarray) -> int:
    h, w = alpha_u8.shape
    suspect = (alpha_u8 > 0) & (post_mag > 110.0)
    if not np.any(suspect):
        return 0
    visited = np.zeros((h, w), dtype=bool)
    pockets = 0
    ys, xs = np.where(suspect)
    for sy, sx in zip(ys.tolist(), xs.tolist()):
        if visited[sy, sx]:
            continue
        q = deque([(sy, sx)])
        visited[sy, sx] = True
        cnt = 0
        while q:
            cy, cx = q.popleft()
            cnt += 1
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and suspect[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))
        if cnt >= 2:
            pockets += 1
    return pockets


def _key_magenta_strict(rgb_u8: np.ndarray, preserve_pastel_pink: bool = False) -> tuple[np.ndarray, dict[str, Any]]:
    h, w, _ = rgb_u8.shape
    f = rgb_u8.astype(np.float32)
    R, G, B = f[..., 0], f[..., 1], f[..., 2]
    mag_excess = np.minimum(R, B) - G

    if preserve_pastel_pink:
        bg_mask = (mag_excess > 60.0) & (R > 120.0) & (B > 120.0) & (G < 115.0)
    else:
        bg_mask = (mag_excess > 45.0) & (R > 85.0) & (B > 85.0)
    ring1 = _dilate1(bg_mask) & (~bg_mask)
    bg_mask |= ring1 & (mag_excess > 16.0) & (G < 145.0 if preserve_pastel_pink else True)

    ring_post = _dilate1(bg_mask) & (~bg_mask)
    out_r, out_g, out_b = R.copy(), G.copy(), B.copy()
    spill = (ring_post | _dilate1(ring_post)) & (mag_excess > 6.0) & ((G < 150.0) if preserve_pastel_pink else True)
    luma = 0.299 * out_r + 0.587 * out_g + 0.114 * out_b
    out_r = np.where(spill, np.minimum(out_r, np.maximum(out_g + 4.0, luma * 0.72)), out_r)
    out_b = np.where(spill, np.minimum(out_b, np.maximum(out_g + 4.0, luma * 0.74)), out_b)

    bg_mask |= (~bg_mask) & ((np.minimum(out_r, out_b) - out_g) > 110.0) & (out_g < 95.0)
    alpha = np.where(bg_mask, 0, 255).astype(np.uint8)
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.round(out_r), 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.round(out_g), 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.round(out_b), 0, 255).astype(np.uint8)
    rgba[..., 3] = alpha
    rgba[alpha == 0] = 0

    opaque = alpha > 200
    post_mag = np.minimum(rgba[..., 0].astype(np.float32), rgba[..., 2].astype(np.float32)) - rgba[..., 1].astype(np.float32)
    opaque_key_px = int(np.sum(opaque & (post_mag > 110.0) & (rgba[..., 1] < 95)))
    enclosed_pockets = _count_enclosed_key_pockets(alpha, post_mag)
    ring_final = _dilate1(alpha == 0) & (alpha > 0)
    ring_spill = float(np.sum(ring_final & (post_mag > 28.0) & (rgba[..., 1] < 130))) / max(1, int(np.sum(ring_final)))
    hardness_pct = float(np.sum((alpha == 0) | (alpha == 255))) * 100.0 / float(h * w)
    return rgba, {
        "enclosed_key_pockets": enclosed_pockets,
        "opaque_key_px": opaque_key_px,
        "outer_ring_spill": round(ring_spill, 5),
        "alpha_hardness_pct": round(hardness_pct, 2),
    }


def _key_spaceship_preserve_purple(rgb_u8: np.ndarray) -> tuple[np.ndarray, dict[str, Any]]:
    h, w, _ = rgb_u8.shape
    f = rgb_u8.astype(np.float32)
    R, G, B = f[..., 0], f[..., 1], f[..., 2]
    mag_ex = np.minimum(R, B) - G

    cand_ext = (mag_ex > 60.0) & (R > 100.0) & (B > 100.0)
    bg = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if cand_ext[0, x]:
            bg[0, x] = True
            q.append((0, x))
        if cand_ext[h - 1, x]:
            bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if cand_ext[y, 0] and not bg[y, 0]:
            bg[y, 0] = True
            q.append((y, 0))
        if cand_ext[y, w - 1] and not bg[y, w - 1]:
            bg[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and cand_ext[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    interior_lower = (~bg) & (np.arange(h)[:, None] >= 420) & (R > 195.0) & (B > 195.0) & (G < 80.0)
    ys, xs = np.where(interior_lower)
    for sy, sx in zip(ys.tolist(), xs.tolist()):
        if not bg[sy, sx]:
            bg[sy, sx] = True
            q.append((sy, sx))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and cand_ext[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    ring1 = _dilate1(bg) & (~bg)
    bg |= ring1 & (mag_ex > 22.0)
    ring_post = _dilate1(bg) & (~bg)
    out_r, out_g, out_b = R.copy(), G.copy(), B.copy()
    spill = (ring_post | _dilate1(ring_post)) & (mag_ex > 10.0)
    luma = 0.299 * out_r + 0.587 * out_g + 0.114 * out_b
    out_r = np.where(spill, np.minimum(out_r, np.maximum(out_g + 6.0, luma * 0.75)), out_r)
    out_b = np.where(spill, np.minimum(out_b, np.maximum(out_g + 6.0, luma * 0.80)), out_b)

    alpha = np.where(bg, 0, 255).astype(np.uint8)
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.round(out_r), 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.round(out_g), 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.round(out_b), 0, 255).astype(np.uint8)
    rgba[..., 3] = alpha
    rgba[alpha == 0] = 0

    opaque = alpha > 200
    post_mag = np.minimum(rgba[..., 0].astype(np.float32), rgba[..., 2].astype(np.float32)) - rgba[..., 1].astype(np.float32)
    is_true_magenta_px = (rgba[..., 0] > 200) & (rgba[..., 2] > 200) & (rgba[..., 1] < 70) & (post_mag > 150.0)
    opaque_key_px = int(np.sum(opaque & is_true_magenta_px))
    enclosed_pockets = _count_enclosed_key_pockets(alpha, np.where(is_true_magenta_px, post_mag, 0.0))
    ring_final = _dilate1(alpha == 0) & (alpha > 0)
    ring_spill = float(np.sum(ring_final & (post_mag > 28.0))) / max(1, int(np.sum(ring_final)))
    hardness_pct = float(np.sum((alpha == 0) | (alpha == 255))) * 100.0 / float(h * w)
    return rgba, {
        "enclosed_key_pockets": enclosed_pockets,
        "opaque_key_px": opaque_key_px,
        "outer_ring_spill": round(ring_spill, 5),
        "alpha_hardness_pct": round(hardness_pct, 2),
    }


def _find_grid_splits_2x2(ra: np.ndarray, y_lo: float = 0.44, y_hi: float = 0.56) -> tuple[int, int, int]:
    h, w, _ = ra.shape
    is_mag = (ra[..., 0] > 190) & (ra[..., 2] > 190) & (ra[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)
    row_cov = np.sum(non_mag, axis=1)
    split_y = min(range(int(h * y_lo), int(h * y_hi)), key=lambda y: row_cov[y])
    c_top = min(range(int(w * 0.42), int(w * 0.58)), key=lambda x: np.sum(non_mag[:split_y, x]))
    c_bot = min(range(int(w * 0.42), int(w * 0.58)), key=lambda x: np.sum(non_mag[split_y:, x]))
    return split_y, c_top, c_bot


def _find_grid_splits_2x3(ra: np.ndarray) -> tuple[int, int, int, int, int]:
    h, w, _ = ra.shape
    is_mag = (ra[..., 0] > 190) & (ra[..., 2] > 190) & (ra[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)
    row_cov = np.sum(non_mag, axis=1)
    split_y = min(range(int(h * 0.42), int(h * 0.60)), key=lambda y: row_cov[y])

    def find_2_cols(band: np.ndarray) -> tuple[int, int]:
        col_cov = np.sum(band, axis=0)
        c1 = min(range(int(w * 0.28), int(w * 0.40)), key=lambda x: col_cov[x])
        c2 = min(range(int(w * 0.60), int(w * 0.72)), key=lambda x: col_cov[x])
        return c1, c2

    c1t, c2t = find_2_cols(non_mag[:split_y])
    c1b, c2b = find_2_cols(non_mag[split_y:])
    return split_y, c1t, c2t, c1b, c2b


def _find_grid_splits_1x3(ra: np.ndarray) -> tuple[int, int]:
    h, w, _ = ra.shape
    is_mag = (ra[..., 0] > 190) & (ra[..., 2] > 190) & (ra[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)
    col_cov = np.sum(non_mag, axis=0)
    c1 = min(range(int(w * 0.26), int(w * 0.42)), key=lambda x: col_cov[x])
    c2 = min(range(int(w * 0.56), int(w * 0.72)), key=lambda x: col_cov[x])
    return c1, c2


def _measure_tree_root_center_x(im: Image.Image) -> float:
    a = np.array(im)[..., 3] > 128
    h, w = a.shape
    band = a[int(h * 0.88) : h, :]
    _, xs = np.where(band)
    if len(xs) == 0:
        return round(w * 0.5, 1)
    return round(float(xs.mean()), 1)


def _widen_tree_canopy_preserve_trunk(
    im: Image.Image,
    canopy_boost: float,
    y_trunk_frac: float = 0.76,
    y_canopy_frac: float = 0.44,
) -> Image.Image:
    """Anatomically widen a tree's upper canopy & spreading boughs while keeping its lower trunk & roots 1.00x un-squashed!"""
    if canopy_boost <= 1.005:
        return im
    arr = np.array(im).astype(np.float32)
    h, w, _ = arr.shape
    a = arr[..., 3] > 128.0
    bot_band = a[int(h * 0.86) : h, :]
    _, rxs = np.where(bot_band)
    cx_src = float(rxs.mean()) if len(rxs) > 0 else (w * 0.5)

    # Compute exact expanded left/right canvas bounds around root anchor cx_src
    left_span = cx_src * canopy_boost
    right_span = (w - cx_src) * canopy_boost
    out_w = int(math.ceil(left_span + right_span)) + 4
    cx_out = left_span + 2.0

    # Premultiply RGB by alpha for clean artifact-free horizontal interpolation
    alpha_f = arr[..., 3:4] / 255.0
    pm = np.concatenate([arr[..., :3] * alpha_f, arr[..., 3:4]], axis=2)

    out = np.zeros((h, out_w, 4), dtype=np.float32)
    xs_out = np.arange(out_w, dtype=np.float32)
    y_lo = y_canopy_frac * h
    y_hi = y_trunk_frac * h
    for y in range(h):
        if y >= y_hi:
            s = 0.0
        elif y <= y_lo:
            s = 1.0
        else:
            t = (y_hi - float(y)) / max(1.0, y_hi - y_lo)
            s = t * t * (3.0 - 2.0 * t)
        sx = 1.0 + (canopy_boost - 1.0) * s
        x_src = cx_src + (xs_out - cx_out) / sx
        valid = (x_src >= 0.0) & (x_src <= float(w - 1))
        if not np.any(valid):
            continue
        xv = x_src[valid]
        x0 = np.floor(xv).astype(np.int32)
        x1 = np.minimum(x0 + 1, w - 1)
        fr = (xv - x0)[:, None]
        row = pm[y]
        out[y, valid] = row[x0] * (1.0 - fr) + row[x1] * fr

    vis = out[..., 3] >= 64.0
    res = np.zeros((h, out_w, 4), dtype=np.uint8)
    a_safe = np.maximum(out[..., 3:4] / 255.0, 1e-4)
    rgb = np.clip(np.round(out[..., :3] / a_safe), 0, 255).astype(np.uint8)
    res[vis, :3] = rgb[vis]
    res[vis, 3] = 255

    ys_v, xs_v = np.where(res[..., 3] > 20)
    bx0, bx1 = max(0, int(xs_v.min()) - 1), min(out_w, int(xs_v.max()) + 2)
    by0, by1 = max(0, int(ys_v.min()) - 1), min(h, int(ys_v.max()) + 2)
    return Image.fromarray(res[by0:by1, bx0:bx1], "RGBA")


def _extract_scaled_calibrated(
    src: Image.Image,
    box: tuple[int, int, int, int],
    target_w: int,
    name: str,
    preserve_pastel_pink: bool = False,
    target_h_exact: int | None = None,
    width_boost: float = 1.0,
    canopy_widen: tuple[float, float, float] | None = None,
    fresh_greenery: bool = False,
    cel_tree: bool = False,
    earth_crack: bool = False,
) -> tuple[Image.Image, dict[str, Any]]:
    sub = np.array(src.crop(box))
    rgba, qa = _key_magenta_strict(sub, preserve_pastel_pink=preserve_pastel_pink)
    assert qa["enclosed_key_pockets"] == 0, f"{name} has enclosed key pockets!"
    assert qa["opaque_key_px"] == 0, f"{name} has opaque key pixels!"
    assert qa["outer_ring_spill"] <= 0.005, f"{name} spill={qa['outer_ring_spill']}"
    assert qa["alpha_hardness_pct"] == 100.0, f"{name} alpha_hardness={qa['alpha_hardness_pct']}"

    ys, xs = np.where(rgba[..., 3] > 20)
    bx0, bx1 = max(0, int(xs.min()) - 1), min(rgba.shape[1], int(xs.max()) + 2)
    by0, by1 = max(0, int(ys.min()) - 1), min(rgba.shape[0], int(ys.max()) + 2)
    crop = rgba[by0:by1, bx0:bx1].copy()
    crop[..., :3] = calibrate_mount_teinan(
        crop[..., :3],
        is_sprite=True,
        fresh_greenery=fresh_greenery,
        cel_tree=cel_tree,
        earth_crack=earth_crack,
    )
    crop[crop[..., 3] == 0] = 0

    im = Image.fromarray(crop, "RGBA")
    if canopy_widen is not None:
        im = _widen_tree_canopy_preserve_trunk(im, canopy_widen[0], canopy_widen[1], canopy_widen[2])
    if target_h_exact is not None:
        tw = max(16, int(round(im.width * (target_h_exact / float(im.height)) * width_boost)))
        th = target_h_exact
    else:
        tw = target_w
        th = max(16, int(round(im.height * (target_w / float(im.width)))))
    im_scaled = im.resize((tw, th), Image.Resampling.LANCZOS)
    arr = np.array(im_scaled)
    vis = arr[..., 3] >= 36
    arr[~vis] = 0
    arr[vis, 3] = 255
    return Image.fromarray(arr, "RGBA"), qa


def _sculpt_natural_grass_bottom(
    im: Image.Image,
    amp_px: float = 11.0,
    seed: float = 0.0,
    root_shade_px: int = 4,
) -> Image.Image:
    """Eliminate ruler-straight flat bottom cut edges on grass/bush strips while keeping 100% hard binary alpha."""
    arr = np.array(im).copy()
    h, w, _ = arr.shape
    xs = np.arange(w, dtype=np.float32)
    t = xs / max(1.0, float(w - 1))
    # Taper ends smoothly upward + multi-frequency organic grass-clump scallops
    end_taper = np.power(np.clip(np.abs(t - 0.5) * 2.0 - 0.72, 0.0, 0.28) / 0.28, 1.8) * (amp_px * 1.1)
    wave = (
        0.45 * (0.5 + 0.5 * np.sin(xs * 0.085 + seed))
        + 0.35 * (0.5 + 0.5 * np.sin(xs * 0.21 + seed * 2.3 + 1.1))
        + 0.20 * (0.5 + 0.5 * np.sin(xs * 0.47 - seed * 1.7 + 0.4))
    )
    cut_from_bot = np.round(wave * amp_px + end_taper).astype(np.int32)
    alpha = arr[..., 3] > 128
    for x in range(w):
        ys = np.where(alpha[:, x])[0]
        if len(ys) == 0:
            continue
        by = int(ys[-1])
        new_by = max(int(ys[0]) + 4, by - int(cut_from_bot[x]))
        if new_by < by:
            arr[new_by + 1 :, x] = 0
        # Subtle organic dark-emerald ground-contact root shading along bottom 3-4 px
        r0 = max(int(ys[0]), new_by - root_shade_px)
        for ry in range(r0, new_by + 1):
            if arr[ry, x, 3] > 128:
                fac = 0.76 + 0.24 * ((new_by - ry) / max(1.0, float(root_shade_px)))
                arr[ry, x, 0] = int(round(arr[ry, x, 0] * fac * 0.88))
                arr[ry, x, 1] = int(round(arr[ry, x, 1] * fac))
                arr[ry, x, 2] = int(round(arr[ry, x, 2] * fac * 0.86))
    return Image.fromarray(arr, "RGBA")


def build_all_atlases() -> tuple[dict[str, Any], dict[str, Any], dict[str, Any], dict[str, Any], dict[str, Any]]:
    # A) Key standalone v5 8-leg Frieza Spaceship (`942 x 480 px`, OPEN downward ground-touching boarding ramp + 8 uniform aligned lights!)
    ship_src = np.array(Image.open(SRC_DIR / "teinan_back_v5_spaceship.png").convert("RGB"))
    ship_rgba, ship_qa = _key_spaceship_preserve_purple(ship_src)
    assert ship_qa["enclosed_key_pockets"] == 0, f"spaceship enclosed pockets={ship_qa['enclosed_key_pockets']}"
    assert ship_qa["opaque_key_px"] == 0, f"spaceship opaque_key_px={ship_qa['opaque_key_px']}"
    assert ship_qa["outer_ring_spill"] <= 0.005, f"spaceship spill={ship_qa['outer_ring_spill']}"
    assert ship_qa["alpha_hardness_pct"] == 100.0
    sys_y, sys_x = np.where(ship_rgba[..., 3] > 20)
    sx0, sx1 = int(sys_x.min()), int(sys_x.max()) + 1
    sy0, sy1 = int(sys_y.min()), int(sys_y.max()) + 1
    ship_crop = ship_rgba[sy0:sy1, sx0:sx1].copy()
    ship_crop[..., :3] = calibrate_mount_teinan(ship_crop[..., :3], is_sprite=True, ship_gentle=True)
    ship_crop[ship_crop[..., 3] == 0] = 0
    ship_im = Image.fromarray(ship_crop, "RGBA").resize((int(SHIP_WORLD_W), int(SHIP_WORLD_H)), Image.Resampling.LANCZOS)
    s_arr = np.array(ship_im)
    s_vis = s_arr[..., 3] >= 36
    s_arr[~s_vis] = 0
    s_arr[s_vis, 3] = 255
    ship_im = Image.fromarray(s_arr, "RGBA")

    # Dynamically detect all 8 EXACT claw tip world positions (excluding the open ramp at lx=10..105!)
    sw_i, sh_i = int(SHIP_WORLD_W), int(SHIP_WORLD_H)
    alpha_s = np.array(ship_im)[..., 3] > 20
    bot_y_s = np.full(sw_i, -1, dtype=np.int32)
    for x in range(sw_i):
        ys_c = np.where(alpha_s[:, x])[0]
        if len(ys_c) > 0:
            bot_y_s[x] = int(ys_c[-1])
    claw_sectors = [
        (0, 6),       # Leg #1 far-left rear (strictly before open boarding ramp at lx=7..105!)
        (122, 160),   # Leg #2 front-left beside open ramp
        (265, 315),   # Leg #3 front center-left
        (455, 510),   # Leg #4 front center
        (625, 670),   # Leg #5 front center-right
        (755, 800),   # Leg #6 mid-right
        (852, 888),   # Leg #7 rear-right
        (916, 942),   # Leg #8 far-right rear
    ]
    claw_world_tips: list[tuple[float, float]] = []
    for x0_s, x1_s in claw_sectors:
        seg = bot_y_s[x0_s:x1_s]
        lx = x0_s + int(np.argmax(seg))
        ly = int(seg.max())
        claw_world_tips.append((round(SHIP_LEFT_X + lx, 1), round(SHIP_TOP_Y + ly, 1)))

    # B) Extract 6 COMPLETELY UNIQUE cel-ink Mount Teinan tree species with LUSH WIDENED CANOPIES (+18%..+38% crown spread, lower trunks kept 1.00x un-squashed!)
    ta_src = Image.open(SRC_DIR / "teinan_back_v5_trees_a.png").convert("RGB")
    ta_c1, ta_c2 = _find_grid_splits_1x3(np.array(ta_src).astype(np.float32))
    taw, tah = ta_src.size
    t1_im, t1_qa = _extract_scaled_calibrated(ta_src, (0, 0, ta_c1, tah), 700, "tree_v5_1_gnarled_oak", target_h_exact=int(TREE_TARGET_H), canopy_widen=(1.18, 0.78, 0.48), cel_tree=True)
    t2_im, t2_qa = _extract_scaled_calibrated(ta_src, (ta_c1, 0, ta_c2, tah), 500, "tree_v5_2_olive_lean", target_h_exact=int(TREE_TARGET_H), canopy_widen=(1.38, 0.76, 0.42), cel_tree=True)
    t3_im, t3_qa = _extract_scaled_calibrated(ta_src, (ta_c2, 0, taw, tah), 700, "tree_v5_3_jade_broad", target_h_exact=int(TREE_TARGET_H), canopy_widen=(1.18, 0.80, 0.50), cel_tree=True)

    tb_v5_src = Image.open(SRC_DIR / "teinan_back_v5_trees_b.png").convert("RGB")
    tb_c1, tb_c2 = _find_grid_splits_1x3(np.array(tb_v5_src).astype(np.float32))
    tbw5, tbh5 = tb_v5_src.size
    t4_im, t4_qa = _extract_scaled_calibrated(tb_v5_src, (0, 0, tb_c1, tbh5), 600, "tree_v5_4_meadow_sweep", target_h_exact=int(TREE_TARGET_H), canopy_widen=(1.32, 0.76, 0.44), cel_tree=True)
    t5_im, t5_qa = _extract_scaled_calibrated(tb_v5_src, (tb_c1, 0, tb_c2, tbh5), 520, "tree_v5_5_moss_tall", target_h_exact=int(TREE_TARGET_H), canopy_widen=(1.38, 0.62, 0.36), cel_tree=True)
    t6_im, t6_qa = _extract_scaled_calibrated(tb_v5_src, (tb_c2, 0, tbw5, tbh5), 600, "tree_v5_6_sinuous_split", target_h_exact=int(TREE_TARGET_H), canopy_widen=(1.30, 0.78, 0.45), cel_tree=True)

    tree_root_xs: dict[str, float] = {
        "tree_v5_1_gnarled_oak":   _measure_tree_root_center_x(t1_im),
        "tree_v5_2_olive_lean":    _measure_tree_root_center_x(t2_im),
        "tree_v5_3_jade_broad":    _measure_tree_root_center_x(t3_im),
        "tree_v5_4_meadow_sweep":  _measure_tree_root_center_x(t4_im),
        "tree_v5_5_moss_tall":     _measure_tree_root_center_x(t5_im),
        "tree_v5_6_sinuous_split": _measure_tree_root_center_x(t6_im),
    }

    # Overgrown front-cut rim bush (trunk-covering bush REMOVED per Owner!)
    tb_src = Image.open(SRC_DIR / "teinan_back_v3_trees_bushes.png").convert("RGB")
    tba = np.array(tb_src).astype(np.float32)
    tbh, tbw, _ = tba.shape
    tby, _tct, tcb = _find_grid_splits_2x2(tba)
    bush_front_im, bush_front_qa = _extract_scaled_calibrated(
        tb_src, (tcb, tby, tbw, tbh), 360, "bush_front_overgrown",
        preserve_pastel_pink=True, fresh_greenery=True,
    )
    bush_front_im = _sculpt_natural_grass_bottom(bush_front_im, amp_px=18.0, seed=1.7, root_shade_px=5)

    # C) Extract natural Mount Teinan lower-wall dense foliage panels (#3) & +10% taller low horizontal treeline grass strips (#4)!
    fol_src = Image.open(SRC_DIR / "teinan_back_v4_foliage.png").convert("RGB")
    fola = np.array(fol_src).astype(np.float32)
    fh, fw, _ = fola.shape
    fsy, fct, fcb = _find_grid_splits_2x2(fola, y_lo=0.62, y_hi=0.78)
    wall_a_im, wall_a_qa = _extract_scaled_calibrated(
        fol_src, (0, 0, fct, fsy), 420, "bush_lower_wall_dense_a", fresh_greenery=True,
    )
    wall_b_im, wall_b_qa = _extract_scaled_calibrated(
        fol_src, (fct, 0, fw, fsy), 420, "bush_lower_wall_dense_b", fresh_greenery=True,
    )
    low_a_im, low_a_qa = _extract_scaled_calibrated(
        fol_src, (0, fsy, fcb, fh), 420, "grass_row_low_a", fresh_greenery=True,
    )
    low_b_im, low_b_qa = _extract_scaled_calibrated(
        fol_src, (fcb, fsy, fw, fh), 420, "grass_row_low_b", fresh_greenery=True,
    )
    low_a_im = _sculpt_natural_grass_bottom(low_a_im, amp_px=12.0, seed=0.4, root_shade_px=4)
    low_b_im = _sculpt_natural_grass_bottom(low_b_im, amp_px=12.0, seed=3.1, root_shade_px=4)

    # D) Extract TWO-LAYER UPHEAVED CRACKED EARTH MOUNDS (2 rear radial impact slabs + 2 FRONT raised broken soil clod ridges!)
    uc_src = Image.open(SRC_DIR / "teinan_back_v5_upheaved_cracks.png").convert("RGB")
    uca = np.array(uc_src).astype(np.float32)
    uch, ucw, _ = uca.shape
    uc_sy, uc_ct, uc_cb = _find_grid_splits_2x2(uca, y_lo=0.40, y_hi=0.58)
    crack_back_a_im, crack_back_a_qa = _extract_scaled_calibrated(uc_src, (0, 0, uc_ct, uc_sy), 240, "earth_crack_pad_a", earth_crack=True)
    crack_back_b_im, crack_back_b_qa = _extract_scaled_calibrated(uc_src, (uc_ct, 0, ucw, uc_sy), 240, "earth_crack_pad_b", earth_crack=True)
    crack_front_a_im, crack_front_a_qa = _extract_scaled_calibrated(uc_src, (0, uc_sy, uc_cb, uch), 186, "earth_upheave_front_a", earth_crack=True)
    crack_front_b_im, crack_front_b_qa = _extract_scaled_calibrated(uc_src, (uc_cb, uc_sy, ucw, uch), 186, "earth_upheave_front_b", earth_crack=True)

    # Extract 4 natural-green falling leaves
    lc_src = Image.open(SRC_DIR / "teinan_back_v3_leaves_cracks.png").convert("RGB")
    lca = np.array(lc_src).astype(np.float32)
    lch, lcw, _ = lca.shape
    is_mag = (lca[..., 0] > 190) & (lca[..., 2] > 190) & (lca[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)
    lc_split_y = min(range(int(lch * 0.42), int(lch * 0.58)), key=lambda y: np.sum(non_mag[y]))
    col_cov_top = np.sum(non_mag[:lc_split_y], axis=0)
    lc1 = min(range(int(lcw * 0.22), int(lcw * 0.30)), key=lambda x: col_cov_top[x])
    lc2 = min(range(int(lcw * 0.46), int(lcw * 0.54)), key=lambda x: col_cov_top[x])
    lc3 = min(range(int(lcw * 0.70), int(lcw * 0.78)), key=lambda x: col_cov_top[x])
    leaf_specs = [
        ("leaf_olive_curved",  (0, 0, lc1, lc_split_y),    56),
        ("leaf_emerald_vein",  (lc1, 0, lc2, lc_split_y),  56),
        ("leaf_meadow_curl",   (lc2, 0, lc3, lc_split_y),  56),
        ("leaf_twin_twig",     (lc3, 0, lcw, lc_split_y),  64),
    ]
    leaves_packed: list[tuple[str, Image.Image, dict[str, Any]]] = []
    for lname, lbox, ltw in leaf_specs:
        lim, lqa = _extract_scaled_calibrated(lc_src, lbox, ltw, lname, fresh_greenery=True)
        leaves_packed.append((lname, lim, lqa))

    # E) Extract Mount Teinan rocks & grass tufts
    p_src = Image.open(SRC_DIR / "teinan_back_v1_props.png").convert("RGB")
    pa = np.array(p_src).astype(np.float32)
    ph, pw, _ = pa.shape
    psy, pc1t, pc2t, pc1b, pc2b = _find_grid_splits_2x3(pa)
    tuft_im, tuft_qa = _extract_scaled_calibrated(p_src, (0, 0, pc1t, psy), 240, "tuft_grass_fern", fresh_greenery=True)
    slab_im, slab_qa = _extract_scaled_calibrated(p_src, (0, psy, pc1b, ph), 260, "slab_cracked_wildflower", earth_crack=True)

    # F) Pack main props + 6 distinct cel-ink trees + 8-leg open-ramp ship + upheaved earth cracks (`<= 2816 x 2048`, 1 single PNG!)
    packed_main: list[tuple[str, Image.Image, dict[str, Any]]] = [
        ("frieza_spaceship_8leg",   ship_im,          ship_qa),
        ("tree_v5_1_gnarled_oak",   t1_im,            t1_qa),
        ("tree_v5_2_olive_lean",    t2_im,            t2_qa),
        ("tree_v5_3_jade_broad",    t3_im,            t3_qa),
        ("tree_v5_4_meadow_sweep",  t4_im,            t4_qa),
        ("tree_v5_5_moss_tall",     t5_im,            t5_qa),
        ("tree_v5_6_sinuous_split", t6_im,            t6_qa),
        ("bush_lower_wall_dense_a", wall_a_im,        wall_a_qa),
        ("bush_lower_wall_dense_b", wall_b_im,        wall_b_qa),
        ("bush_front_overgrown",    bush_front_im,    bush_front_qa),
        ("grass_row_low_a",         low_a_im,         low_a_qa),
        ("grass_row_low_b",         low_b_im,         low_b_qa),
        ("earth_crack_pad_a",       crack_back_a_im,  crack_back_a_qa),
        ("earth_crack_pad_b",       crack_back_b_im,  crack_back_b_qa),
        ("earth_upheave_front_a",   crack_front_a_im, crack_front_a_qa),
        ("earth_upheave_front_b",   crack_front_b_im, crack_front_b_qa),
        ("slab_cracked_wildflower", slab_im,          slab_qa),
        ("tuft_grass_fern",         tuft_im,          tuft_qa),
    ]

    pad = 16
    atlas_w = 3072
    cx, cy, row_h = pad, pad, 0
    locs: dict[str, tuple[int, int, int, int]] = {}
    for name, im, _ in packed_main:
        iw, ih = im.size
        if cx + iw + pad > atlas_w:
            cx = pad
            cy += row_h + pad
            row_h = 0
        locs[name] = (cx, cy, iw, ih)
        cx += iw + pad
        row_h = max(row_h, ih)
    atlas_h = int(math.ceil((cy + row_h + pad) / 16.0) * 16)
    assert atlas_w <= 4096 and atlas_h <= 4096, f"Atlas {atlas_w}x{atlas_h} exceeds 4096!"
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    sprites_cfg: dict[str, list[int]] = {}
    qa_out: dict[str, Any] = {}
    for name, im, qa in packed_main:
        px, py, iw, ih = locs[name]
        atlas.paste(im, (px, py))
        sprites_cfg[name] = [px, py, iw, ih]
        qa_out[name] = {"size": [iw, ih], **qa}

    atlas_path = TILES_DIR / "teinan_back_props_atlas.png"
    atlas.save(atlas_path, optimize=True)
    atlas_sha = sha256_file(atlas_path)

    if WORK_DIR.is_dir():
        strip = Image.new("RGB", (atlas_w, atlas_h * 2))
        d_bg = Image.new("RGBA", (atlas_w, atlas_h), (26, 30, 38, 255))
        d_bg.alpha_composite(atlas)
        strip.paste(d_bg.convert("RGB"), (0, 0))
        b_bg = Image.new("RGBA", (atlas_w, atlas_h), (105, 178, 232, 255))
        b_bg.alpha_composite(atlas)
        strip.paste(b_bg.convert("RGB"), (0, atlas_h))
        strip.resize((atlas_w // 2, atlas_h), Image.Resampling.LANCZOS).save(WORK_DIR / "qa_props_3bg.png")

    # G) Pack falling green leaves FX atlas
    l_pad = 10
    l_w = 288
    lx, ly, lrh = l_pad, l_pad, 0
    leaf_sprites: dict[str, list[int]] = {}
    leaf_qa_out: dict[str, Any] = {}
    l_locs: dict[str, tuple[int, int, int, int]] = {}
    for lname, lim, _ in leaves_packed:
        iw, ih = lim.size
        if lx + iw + l_pad > l_w:
            lx = l_pad
            ly += lrh + l_pad
            lrh = 0
        l_locs[lname] = (lx, ly, iw, ih)
        lx += iw + l_pad
        lrh = max(lrh, ih)
    l_h = int(math.ceil((ly + lrh + l_pad) / 16.0) * 16)
    leaf_atlas = Image.new("RGBA", (l_w, l_h), (0, 0, 0, 0))
    for lname, lim, lqa in leaves_packed:
        px, py, iw, ih = l_locs[lname]
        leaf_atlas.paste(lim, (px, py))
        leaf_sprites[lname] = [px, py, iw, ih]
        leaf_qa_out[lname] = {"size": [iw, ih], **lqa}
    leaf_atlas_path = FX_DIR / "falling_leaves_atlas.png"
    leaf_atlas.save(leaf_atlas_path, optimize=True)

    # H) `foreground_trees`:
    #    - 9 DIVERSE non-repeating trees drawn from 6 completely distinct cel-ink species (distinct canopies, bark, branch leans, heights 524..567px & natural green hues!)
    #    - `auxiliary_props` (`z_index = 25`, `linear_mipmap`):
    #      * 18 lush natural-green cascading foliage drapes covering 100% of lower cliff wall (`wy = 852..1205`)
    #      * 20 scalloped front rim bushes (dipping gently by +22px under the spaceship's front claws & open ramp so all upheaved earth cracks shine 100% unobstructed!)
    tree_placements: list[dict[str, Any]] = []
    for sid, tx, sx, sy, fx, root_wy in TREE_SPECS:
        rx, ry, rw, rh = sprites_cfg[sid]
        tree_placements.append({
            "region": [float(rx), float(ry), float(rw), float(rh)],
            "trunk_source_x": float(tree_root_xs[sid]),
            "root_bottom_src_y": float(rh - 2),
            "trunk_world_x": tx,
            "rear_grass_world_y": root_wy,
            "scale": [sx, sy],
            "flip_x": fx,
        })

    wa_rx, wa_ry, wa_rw, wa_rh = sprites_cfg["bush_lower_wall_dense_a"]
    wb_rx, wb_ry, wb_rw, wb_rh = sprites_cfg["bush_lower_wall_dense_b"]
    bf_rx, bf_ry, bf_rw, bf_rh = sprites_cfg["bush_front_overgrown"]
    la_rx, la_ry, la_rw, la_rh = sprites_cfg["grass_row_low_a"]
    lb_rx, lb_ry, lb_rw, lb_rh = sprites_cfg["grass_row_low_b"]

    front_wall_placements: list[dict[str, Any]] = []
    # Layer 3A-bottom: 18 overlapping lush cascading foliage drapes covering wy = 876..1215 completely (ZERO bare rock!)
    for i in range(18):
        use_a = (i % 2 == 0)
        rx, ry, rw, rh = (wa_rx, wa_ry, wa_rw, wa_rh) if use_a else (wb_rx, wb_ry, wb_rw, wb_rh)
        wx = round(-140.0 + i * 288.0, 1)
        sc_x = round(0.95 + 0.06 * (i % 3) / 2.0, 3)
        sc_y = round(1.06 + 0.06 * ((i + 1) % 3) / 2.0, 3)
        front_wall_placements.append({
            "region": [float(rx), float(ry), float(rw), float(rh)],
            "anchor_src_px": [round(rw * 0.5, 1), float(rh - 6)],
            "world_x": wx,
            "world_y": round(1210.0 + (i % 2) * 10.0, 1),
            "scale": [sc_x, sc_y],
            "flip_x": (i % 4 >= 2),
        })
    # Layer 3A-upper-rim: 20 refined low-profile grass lip crowns cleanly BELOW the walking floor (`wy_top ~ 872..884`,
    # 32-44px below Goku's boots at wy=840 -> ZERO tall foliage poking up into ankles, 100% calm flat short-grass ground!)
    for i in range(20):
        wx = round(-160.0 + i * 255.0, 1)
        use_bush = (i % 2 == 0)
        if use_bush:
            rx, ry, rw, rh = bf_rx, bf_ry, bf_rw, bf_rh
            sc_x, sc_y = round(0.84 + 0.08 * (i % 3) / 2.0, 3), round(0.56 + 0.06 * (i % 2), 3)
            wy = round(970.0 + (i % 3) * 6.0, 1)
        else:
            rx, ry, rw, rh = (la_rx, la_ry, la_rw, la_rh) if (i % 4 == 1) else (lb_rx, lb_ry, lb_rw, lb_rh)
            sc_x, sc_y = 0.90, 0.86
            wy = round(954.0 + (i % 3) * 5.0, 1)
        front_wall_placements.append({
            "region": [float(rx), float(ry), float(rw), float(rh)],
            "anchor_src_px": [round(rw * 0.5, 1), float(rh - 4)],
            "world_x": wx,
            "world_y": wy,
            "scale": [sc_x, sc_y],
            "flip_x": (i % 3 == 1),
        })

    foreground_trees_cfg = {
        "path": "assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
        "res_path": "res://assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
        "web_path": "/assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
        "sha256": atlas_sha,
        "z_index": -16,
        "texture_filter": "linear_mipmap",
        "scale": [1.0, 1.0],
        "placements": tree_placements,
        "auxiliary_props": {
            "path": "assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
            "res_path": "res://assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
            "web_path": "/assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
            "sha256": atlas_sha,
            "z_index": 25,
            "texture_filter": "linear_mipmap",
            "placements": front_wall_placements,
        },
    }

    # I) `foreground_props` (`z_index = -13`, `linear_mipmap`, painter-ordered!):
    #    1) 8 REAR radial cracked sandstone impact slabs under ALL 8 spaceship claw tips
    #    2) 1 grounded impact pad beneath the lowered open boarding ramp foot (`wx=-88, wy=854`)
    #    3) Standalone v5 8-leg Frieza Spaceship (`942 x 480 px`, open ground-touching boarding ramp + 8 uniform aligned lights!)
    #    4) 8 FRONT UPHEAVED CRACKED EARTH CLOD MOUNDS overlapping & jutting upward right in front of ALL 8 claw tips!
    #    5) ALL trunk-covering bushes REMOVED (`0`); KEEP 14 continuous low-grass strips beneath tree roots RAISED +10% IN HEIGHT!
    #    6) 4 subtle plateau stone slabs & grass tufts along walking surface
    props_placements: list[dict[str, Any]] = []

    for ci, (cwx, cwy) in enumerate(claw_world_tips):
        csid = "earth_crack_pad_a" if (ci % 2 == 0) else "earth_crack_pad_b"
        _, _, csw, csh = sprites_cfg[csid]
        sc = 0.68 if ci in (0, 7) else (0.82 if ci in (1, 6) else 0.96)
        props_placements.append({
            "id": f"prop_tb_ship_crack_back_{ci + 1}",
            "sprite_id": csid,
            "world_x": cwx,
            "world_y": round(cwy + 4.0 * sc, 1),
            "scale": [round(sc, 2), round(sc * 0.78, 2)],
            "flip_x": (ci >= 4),
            "anchor_px": [round(csw * 0.5, 1), round(csh * 0.54, 1)],
        })

    # Ground contact cracked earth pad beneath open boarding ramp bottom edge (wx = -88, wy = 854)
    _, _, rsw, rsh = sprites_cfg["earth_crack_pad_b"]
    props_placements.append({
        "id": "prop_tb_ship_ramp_pad",
        "sprite_id": "earth_crack_pad_b",
        "world_x": -88.0,
        "world_y": 856.0,
        "scale": [0.76, 0.56],
        "flip_x": False,
        "anchor_px": [round(rsw * 0.5, 1), round(rsh * 0.55, 1)],
    })

    _, _, ssw, ssh = sprites_cfg["frieza_spaceship_8leg"]
    props_placements.append({
        "id": "entity_tb_frieza_spaceship",
        "sprite_id": "frieza_spaceship_8leg",
        "world_x": SHIP_CENTER_X,
        "world_y": SHIP_BOTTOM_Y,
        "scale": [1.0, 1.0],
        "flip_x": False,
        "anchor_px": [round(ssw * 0.5, 1), float(ssh)],
    })

    # FRONT UPHEAVED CRACKED EARTH MOUNDS (`đất nứt trồi lên ngay chân tàu`) drawn OVER all 8 claw tips!
    for ci, (cwx, cwy) in enumerate(claw_world_tips):
        fsid = "earth_upheave_front_a" if (ci % 2 == 0) else "earth_upheave_front_b"
        _, _, fsw, fsh = sprites_cfg[fsid]
        sc = 0.72 if ci in (0, 7) else (0.88 if ci in (1, 6) else 1.04)
        props_placements.append({
            "id": f"prop_tb_ship_crack_front_{ci + 1}",
            "sprite_id": fsid,
            "world_x": cwx,
            "world_y": round(cwy + 10.0 * sc, 1),
            "scale": [round(sc, 2), round(sc * 1.06, 2)],
            "flip_x": (ci in (1, 3, 5, 7)),
            "anchor_px": [round(fsw * 0.5, 1), float(fsh - 4)],
        })

    # Trunk-covering bushes REMOVED (`0` trunk bushes); KEEP 14 continuous low-grass strips beneath tree roots RAISED +10% IN HEIGHT!
    for li in range(14):
        lsid = "grass_row_low_a" if (li % 2 == 0) else "grass_row_low_b"
        _, _, lsw, lsh = sprites_cfg[lsid]
        lwx = round(955.0 + li * 285.0, 1)
        lwy = round(758.0 + (li % 3) * 3.5, 1)
        lsc_x = round(0.84 + 0.06 * (li % 2), 3)
        # Exact +10% height increase vs Demo v4 (`0.82..0.90` -> `0.902..0.990`)!
        lsc_y = round((0.82 + 0.08 * ((li + 1) % 3) / 2.0) * 1.10, 3)
        props_placements.append({
            "id": f"prop_tb_low_grass_row_{li + 1}",
            "sprite_id": lsid,
            "world_x": lwx,
            "world_y": lwy,
            "scale": [lsc_x, lsc_y],
            "flip_x": (li % 3 == 1),
            "anchor_px": [round(lsw * 0.5, 1), float(lsh - 4)],
        })

    # Subtle plateau stone/grass accents tucked neatly along rear grass border (`wy = 768..772`) so central walking floor stays 100% clean & flat!
    extra_props = [
        ("prop_tb_slab_1", "slab_cracked_wildflower", 1360.0, 772.0, [0.30, 0.26], False),
        ("prop_tb_tuft_2", "tuft_grass_fern",         2180.0, 768.0, [0.24, 0.24], False),
        ("prop_tb_slab_3", "slab_cracked_wildflower", 3080.0, 772.0, [0.30, 0.26], True),
        ("prop_tb_tuft_4", "tuft_grass_fern",         3920.0, 768.0, [0.24, 0.24], True),
    ]
    for pid, sid, wx, wy, sc, fx in extra_props:
        _, _, sw, sh = sprites_cfg[sid]
        props_placements.append({
            "id": pid,
            "sprite_id": sid,
            "world_x": wx,
            "world_y": wy,
            "scale": sc,
            "flip_x": fx,
            "anchor_px": [round(sw * 0.5, 1), float(sh - 4)],
        })

    foreground_props_cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
        "atlas_res_path": "res://assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
        "atlas_web_path": "/assets/maps/teinan_back/tiles/teinan_back_props_atlas.png",
        "sha256": atlas_sha,
        "atlas_size_px": [atlas_w, atlas_h],
        "z_index": -13,
        "texture_filter": "linear_mipmap",
        "sprites": sprites_cfg,
        "placements": props_placements,
    }

    # J) 45 Falling Fresh-Green Leaves (5 leaves per tree x 9 trees = 45 fluttering leaves!)
    leaf_names = list(leaf_sprites.keys())
    leaf_items: list[dict[str, Any]] = []
    for ti, tx in enumerate(TREE_XS):
        for li in range(5):
            idx_g = ti * 5 + li
            sid = leaf_names[idx_g % len(leaf_names)]
            off_x = -190.0 + li * 95.0 + ((idx_g * 17) % 25 - 12.0)
            leaf_items.append({
                "id": f"leaf_t{ti + 1}_{li + 1}",
                "sprite_id": sid,
                "origin_x": round(tx + off_x, 1),
                "start_y": round(300.0 + (li % 3) * 65.0, 1),
                "ground_y": round(765.0 + (li % 4) * 24.0, 1),
                "duration_s": round(4.8 + (idx_g % 5) * 0.65, 2),
                "drift_x_px": round(-55.0 - (idx_g % 4) * 18.0, 1),
                "sway_amp_px": round(28.0 + (idx_g % 3) * 11.0, 1),
                "sway_freq_hz": round(0.46 + (idx_g % 4) * 0.08, 2),
                "spin_deg_s": round((-18.0 if li % 2 == 0 else 16.0), 1),
                "tilt_amp_deg": round(30.0 + (idx_g % 3) * 8.0, 1),
                "tilt_freq_hz": 0.68,
                "flutter_amp": 0.22,
                "flutter_hz": round(1.8 + (idx_g % 3) * 0.45, 2),
                "scale": round(0.40 + (idx_g % 3) * 0.06, 2),
                "max_alpha": 0.94,
                "phase": round((li / 5.0 + ti * 0.13) % 1.0, 3),
                "hold_ground_frac": 0.16,
                "fade_in_frac": 0.10,
                "fade_out_frac": 0.15,
                "flip_x": (idx_g % 2 == 1),
            })

    falling_leaves_cfg = {
        "enabled": True,
        "motion_mode": "falling_leaves",
        "atlas_path": "assets/maps/teinan_back/fx/falling_leaves_atlas.png",
        "atlas_res_path": "res://assets/maps/teinan_back/fx/falling_leaves_atlas.png",
        "atlas_web_path": "/assets/maps/teinan_back/fx/falling_leaves_atlas.png",
        "sha256": sha256_file(leaf_atlas_path),
        "atlas_size_px": [l_w, l_h],
        "direction": "right_to_left",
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "sync_inverse_fog_wave": False,
        "z_index": 22,
        "texture_filter": "linear_mipmap",
        "sprites": leaf_sprites,
        "items": leaf_items,
    }

    return foreground_trees_cfg, foreground_props_cfg, falling_leaves_cfg, qa_out, {"claw_world_tips": claw_world_tips, "leaves_qa": leaf_qa_out}


def verify_convex_clockwise_polygons() -> None:
    for b in SOLID_SPACESHIP_BOXES:
        pts = b["solid_polygon"]
        n = len(pts)
        assert n >= 3, f"{b['id']} must have >= 3 vertices"
        for i in range(n):
            p0, p1, p2 = pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
            ex1, ey1 = p1[0] - p0[0], p1[1] - p0[1]
            ex2, ey2 = p2[0] - p1[0], p2[1] - p1[1]
            cross = ex1 * ey2 - ey1 * ex2
            assert cross > 0.0, f"{b['id']} vertex {(i + 1) % n} is NOT strictly convex clockwise (cross={cross})"


def write_lossy_webp_import(img_path: Path, quality: float = 0.90) -> None:
    imp = img_path.with_suffix(img_path.suffix + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = re.sub(r"(?m)^compress/mode=\d+$", "compress/mode=1", txt)
    txt = re.sub(r"(?m)^compress/lossy_quality=[0-9.]+$", f"compress/lossy_quality={quality}", txt)
    imp.write_text(txt, encoding="utf-8")


def enable_mipmaps_import(img_path: Path) -> None:
    imp = img_path.with_suffix(img_path.suffix + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = txt.replace("mipmaps/generate=false", "mipmaps/generate=true")
    imp.write_text(txt, encoding="utf-8")


def render_qa_fit_overlays(
    pano: Image.Image,
    trees_cfg: dict[str, Any],
    props_cfg: dict[str, Any],
) -> None:
    if not WORK_DIR.is_dir():
        return
    atlas = Image.open(TILES_DIR / "teinan_back_props_atlas.png").convert("RGBA")
    comp = pano.convert("RGBA")

    for pl in trees_cfg["placements"]:
        rx, ry, rw, rh = [int(v) for v in pl["region"]]
        crop = atlas.crop((rx, ry, rx + rw, ry + rh))
        sx, sy = pl["scale"]
        dw, dh = max(1, int(round(rw * sx))), max(1, int(round(rh * sy)))
        crop = crop.resize((dw, dh), Image.Resampling.LANCZOS)
        if pl.get("flip_x", False):
            crop = crop.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        raw_tx = float(pl["trunk_source_x"])
        eff_tx = (rw - raw_tx) * sx if pl.get("flip_x", False) else raw_tx * sx
        ix = int(round(pl["trunk_world_x"] - eff_tx - MAP_LEFT_X))
        iy = int(round(pl["rear_grass_world_y"] - float(pl["root_bottom_src_y"]) * sy - MAP_TOP_Y))
        comp.alpha_composite(crop, (ix, iy))

    sprites = props_cfg["sprites"]
    for pl in props_cfg["placements"]:
        rx, ry, rw, rh = sprites[pl["sprite_id"]]
        crop = atlas.crop((rx, ry, rx + rw, ry + rh))
        sx, sy = pl["scale"]
        dw, dh = max(1, int(round(rw * sx))), max(1, int(round(rh * sy)))
        crop = crop.resize((dw, dh), Image.Resampling.LANCZOS)
        if pl.get("flip_x", False):
            crop = crop.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        anc_x, anc_y = pl["anchor_px"]
        eff_ax = (rw - anc_x) * sx if pl.get("flip_x", False) else anc_x * sx
        ix = int(round(pl["world_x"] - eff_ax - MAP_LEFT_X))
        iy = int(round(pl["world_y"] - anc_y * sy - MAP_TOP_Y))
        comp.alpha_composite(crop, (ix, iy))

    for ap in trees_cfg["auxiliary_props"]["placements"]:
        rx, ry, rw, rh = [int(v) for v in ap["region"]]
        crop = atlas.crop((rx, ry, rx + rw, ry + rh))
        sx, sy = ap["scale"]
        dw, dh = max(1, int(round(rw * sx))), max(1, int(round(rh * sy)))
        crop = crop.resize((dw, dh), Image.Resampling.LANCZOS)
        if ap.get("flip_x", False):
            crop = crop.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        anc_x, anc_y = ap["anchor_src_px"]
        eff_ax = (rw - anc_x) * sx if ap.get("flip_x", False) else anc_x * sx
        ix = int(round(ap["world_x"] - eff_ax - MAP_LEFT_X))
        iy = int(round(ap["world_y"] - anc_y * sy - MAP_TOP_Y))
        comp.alpha_composite(crop, (ix, iy))

    overlay = Image.new("RGBA", comp.size, (0, 0, 0, 0))
    dr = ImageDraw.Draw(overlay)
    fp_pts = [(int(round(k["x"] - MAP_LEFT_X)), int(round(k["y"] - MAP_TOP_Y))) for k in FLOOR_PROFILE]
    dr.line(fp_pts, fill=(40, 255, 80, 200), width=3)
    for idx, b in enumerate(SOLID_SPACESHIP_BOXES):
        pts = [(int(round(p[0] - MAP_LEFT_X)), int(round(p[1] - MAP_TOP_Y))) for p in b["solid_polygon"]]
        fill_c = (0, 220, 255, 45) if idx == 0 else (255, 80, 255, 55)
        line_c = (0, 255, 255, 255) if idx == 0 else (255, 100, 255, 255)
        dr.polygon(pts, fill=fill_c, outline=line_c)
        dr.line(pts + [pts[0]], fill=line_c, width=3)

    comp.alpha_composite(overlay)
    rgb = comp.convert("RGB")
    for sec in range(4):
        x0 = sec * 1230
        x1 = min(EXT_W, x0 + 1350)
        crop = rgb.crop((x0, 0, x1, EXT_H))
        crop.resize((crop.width // 2, EXT_H // 2), Image.Resampling.LANCZOS).save(
            WORK_DIR / f"qa_fit_teinan_back_sec{sec + 1}.jpg", quality=90
        )


def wire_rocky_plateau_left_portal() -> None:
    rp_stage_path = ROCKY_DIR / "arena-stage.json"
    rp_stage = json.loads(rp_stage_path.read_text(encoding="utf-8"))
    rp_stage.setdefault("transitions", {})["left"] = {
        "target_map_id": "teinan_back",
        "target_display_name": "Sau lưng núi Teinan",
        "portal_width_px": 26.0,
        "portal_height_px": 208.0,
        "spawn_x": ENTRY_SPAWN_X,
        "spawn_y": GROUND_Y,
        "facing_left": True,
    }
    rp_stage_path.write_text(json.dumps(rp_stage, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    rp_terrain_path = ROCKY_DIR / "terrain.json"
    rp_terrain = json.loads(rp_terrain_path.read_text(encoding="utf-8"))
    rp_terrain.setdefault("transitions", {})["left"] = {
        "target_map_id": "teinan_back",
        "target_display_name": "Sau lưng núi Teinan",
        "trigger_zone_width_px": 320.0,
        "spawn_x": ENTRY_SPAWN_X,
        "spawn_y": GROUND_Y,
        "facing_left": True,
    }
    rp_terrain_path.write_text(json.dumps(rp_terrain, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main() -> None:
    verify_convex_clockwise_polygons()
    ensure_dirs()
    sync_sources()

    pano, pano_qa = build_panorama_4950x1350()
    ext_png = MAP_DIR / "teinan-back-extended.png"
    pano.save(ext_png, optimize=True)

    bg_jpg = MAP_DIR / "teinan-back-bg.jpg"
    pano.crop((0, 0, 2400, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((1800, 960, 2760, 1088)).save(tileset_path)

    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(ROCKY_DUST_SRC, dst_dust)

    trees_cfg, props_cfg, leaves_cfg, props_qa, extra_qa = build_all_atlases()
    render_qa_fit_overlays(pano, trees_cfg, props_cfg)

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "teinan_back",
        "display_name": "Sau lưng núi Teinan",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": None,
            "right": {
                "target_map_id": "rocky_plateau",
                "target_display_name": "Núi Teinan",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "spawn_x": -120.0,
                "spawn_y": GROUND_Y,
                "facing_left": False,
            },
            "entrances": [],
        },
        "viewport": {
            "width": 1920,
            "height": 1080,
            "aspect_ratio": "16:9",
            "orientation": "landscape",
            "stretch_mode": "canvas_items",
            "stretch_aspect": "expand",
            "stretch_scale_mode": "fractional",
            "pixel_perfect_toggle_supported": True,
            "pixel_perfect_min_height_px": 1080,
            "renderer": "gl_compatibility",
            "device_profiles_path": "assets/maps/rocky_plateau/device-profiles.json",
            "handheld_orientation_code": 0,
            "ppu_reference": 64,
            "tile_px": TILE_PX,
        },
        "map": {
            "background_path": "assets/maps/teinan_back/teinan-back-bg.jpg",
            "background_res_path": "res://assets/maps/teinan_back/teinan-back-bg.jpg",
            "background_web_path": "/assets/maps/teinan_back/teinan-back-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/teinan_back/teinan-back-extended.png",
                "background_res_path": "res://assets/maps/teinan_back/teinan-back-extended.png",
                "background_web_path": "/assets/maps/teinan_back/teinan-back-extended.png",
                "sha256": sha256_file(ext_png),
                "image_size_px": [EXT_W, EXT_H],
                "world_bounds": {
                    "left_x": MAP_LEFT_X,
                    "right_x": MAP_RIGHT_X,
                    "top_y": MAP_TOP_Y,
                    "bottom_y": MAP_BOTTOM_Y,
                },
                "camera_vertical_follow": {
                    "enabled": True,
                    "player_y_offset_px": -300.0,
                    "min_cam_y": 330.0,
                    "max_cam_y": 600.0,
                    "sky_follow_ratio": 0.65,
                    "smooth_omega": 15.0,
                },
                "steps": [],
                "interactive_water": {"enabled": False},
                "ambient_traffic": {"enabled": False},
                "ambient_rain": {"enabled": False},
                "ambient_electric": {"enabled": False},
                "ambient_fire": {"enabled": False},
                "ambient_lightning": {"enabled": False},
                "ambient_sandstorm": {"enabled": False},
                "ambient_ocean": {"enabled": False},
                "ambient_smoke": {"enabled": False},
                "ambient_fog_wave": {"enabled": False},
                "ambient_wind_debris": leaves_cfg,
                "foreground_props": props_cfg,
                "foreground_trees": trees_cfg,
            },
        },
        "gameplay": {
            "ground_y": GROUND_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": ENTRY_SPAWN_X,
            "player_spawn_y": GROUND_Y,
            "player_spawn_facing_left_x": ENTRY_SPAWN_X,
            "dummy_spawn_x": 1400,
            "character_scale_default": 2,
            "character_scale_options": [1, 2, 3],
            "character_scale_min": 0.5,
            "character_scale_max": 3.0,
            "character_scale_step": 0.05,
            "character_scale_presets": [1, 1.25, 1.5, 1.75, 2, 2.5, 3],
            "texture_filter": "nearest",
            "screen_shake_enabled": False,
            "ground_shadow_ellipse_enabled": False,
            "burrow_dust_scale_default": 2.65,
            "burrow_dust_scale_options": [1, 1.5, 2.25, 2.65],
            "flight": {
                "min_y": -140,
                "max_y": 1060,
                "default_y": 320,
                "screen_middle_y": 460,
                "middle_offset_px": -260,
                "vertical_speed_px_per_s": 240,
            },
            "jump_velocity_px_per_s": -780,
            "gravity_px_per_s2": 2000,
            "utility_ai": {
                "enabled_by_default": False,
                "distance_metric": "body_edge_2d",
                "close_edge_px": 50,
                "mid_max_edge_px": 200,
                "heavy_max_edge_px": 200,
                "attack_cooldown_s": 1.0,
                "light_hits_before_heavy": 2,
                "zone_width_max_px": 500,
                "zone_width_default_px": 480,
                "monster_count_per_map": [0, 0],
                "monster_spacing_max_px": 500,
            },
        },
    }
    (MAP_DIR / "arena-stage.json").write_text(json.dumps(stage_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "teinan_back",
        "display_name": "Sau lưng núi Teinan",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/teinan_back/teinan-back-bg.jpg",
            "res_path": "res://assets/maps/teinan_back/teinan-back-bg.jpg",
            "web_path": "/assets/maps/teinan_back/teinan-back-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/teinan_back/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/teinan_back/tiles/ground_tileset.png",
            "web_path": "/assets/maps/teinan_back/tiles/ground_tileset.png",
            "sha256": sha256_file(tileset_path),
            "tile_px": TILE_PX,
            "columns": 30,
            "rows": 4,
            "image_size_px": [960, 128],
            "alpha_hardness_pct": 100.0,
        },
        "ground": {
            "surface_y": GROUND_Y,
            "surface_top_y": GROUND_Y - 16.0,
            "render_scale": 2.0,
            "solid": True,
            "floor_profile": FLOOR_PROFILE,
        },
        "platforms_sheet": {},
        "platforms": SOLID_SPACESHIP_BOXES,
        "dust_fx": {
            "path": "assets/maps/teinan_back/fx/ground_dust.png",
            "res_path": "res://assets/maps/teinan_back/fx/ground_dust.png",
            "web_path": "/assets/maps/teinan_back/fx/ground_dust.png",
            "sha256": sha256_file(dst_dust),
            "frame_size_1x_px": [32, 20],
            "frame_count": 6,
            "tick_hz": 60,
            "ticks_per_frame": 3,
            "scale": 2.0,
            "anchor_1x_px": [16, 17],
        },
        "interactive_water": {"enabled": False},
        "contact_shadow": {
            "enabled": True,
            "style": "dynamic_pixel_rect",
            "ellipse_forbidden": True,
            "base_half_w_px": 56,
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [24, 30, 14, 108],
            "inner_rgba": [12, 18, 8, 158],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    wire_rocky_plateau_left_portal()
    write_lossy_webp_import(ext_png, quality=0.90)
    write_lossy_webp_import(bg_jpg, quality=0.90)
    enable_mipmaps_import(TILES_DIR / "teinan_back_props_atlas.png")
    enable_mipmaps_import(FX_DIR / "falling_leaves_atlas.png")

    report = {
        "map_id": "teinan_back",
        "demo_status": "approved_official",
        "art_source": "local:codex-cli",
        "spaceship_height_px": SHIP_WORLD_H,
        "tree_height_px": TREE_TARGET_H,
        "tree_minus_ship_px": TREE_TARGET_H - SHIP_WORLD_H,
        "unique_tree_species": 6,
        "atlas_size_px": props_cfg["atlas_size_px"],
        "panorama": pano_qa,
        "props_qa": props_qa,
        "trees_count": len(trees_cfg["placements"]),
        "front_overgrown_bushes_count": len(trees_cfg["auxiliary_props"]["placements"]),
        "props_placements_count": len(props_cfg["placements"]),
        "falling_leaves_count": len(leaves_cfg["items"]),
        "solid_spaceship_polygons_count": len(SOLID_SPACESHIP_BOXES),
        "claw_world_tips": extra_qa["claw_world_tips"],
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
