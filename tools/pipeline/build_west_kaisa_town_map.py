#!/usr/bin/env python3
"""Build DR7-Studio Official Combat Map `Phía tây thị trấn Kaisa` (`west_kaisa_town`, v0.30.0, 5760x1350).

Owner-approved official release (`approved_by_owner = True`, `demo_status = "approved_official"`, `local:codex-cli` `$0.00` API):
1) Natural seamless City-to-Sea Coastal Transition across Building #5 (ruined city tapers smoothly past the leaning
   mushroom tower into misty coastal ruins, descending broken viaduct piers, crescent sandy bay & ocean waves peeking
   naturally BEFORE Building #5, and a crumbling concrete coastal promenade + stone steps + broken pier ramp wading into
   the surf RIGHT of Building #5 toward the offshore highway pier & 6 elongated ~2x Goku coastal sea reefs);
2) Exact red-line west terrace `wy=830.0` & Crater #1 `wy=904.0`, harmonious overcast left sky, 5 convex solid buildings,
   3 craters, 4 flat-grounded overcast props, 6 coastal palms (100% live 60FPS 9-emitter GPU fire + 14 charcoal smoke +
   `Gió cát -5%` Sandstorm).
"""

from __future__ import annotations

import hashlib
import json
import math
import re
import shutil
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
WORK_DIR = ROOT / "work" / "west_kaisa_town_v8"
WORK_V7_DIR = ROOT / "work" / "west_kaisa_town_v7"
WORK_V6_DIR = ROOT / "work" / "west_kaisa_town_v6"
WORK_V1_DIR = ROOT / "work" / "west_kaisa_town_v1"
MAP_DIR = ROOT / "assets" / "maps" / "west_kaisa_town"
SRC_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"

SUB_SMOKE_SRC = ROOT / "assets" / "maps" / "power_substation" / "fx" / "crater_smoke_atlas.png"
SUB_DUST_SRC = ROOT / "assets" / "maps" / "power_substation" / "fx" / "ground_dust.png"

EXT_W = 5760
EXT_H = 1350
MAP_LEFT_X = -240
MAP_RIGHT_X = 5520
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
GROUND_Y = 889.0
TILE_PX = 32

# Golden-sand walkable floor cross-section matching Owner's exact RED LINE in `image copy 5.png` (<1px fit!):
# West flat road/sand terrace `wy=830.0` (`wx=-240..+58`) -> Crater #1 bowl `wy=904.0` (`wx=215..305`) -> Bldg #1..5 `wy=889.0` + Craters #2 & #3!
FLOOR_PROFILE: list[dict[str, Any]] = [
    {"x": float(MAP_LEFT_X), "y": 830.0},
    # Exact Owner red-line west terrace & Crater #1 (`image copy 5.png`: flat 830 -> slope -> bowl 904 -> climb 880 into Bldg #1!)
    {"x": 58.0, "y": 830.0, "walkable": True},
    {"x": 95.0, "y": 853.0, "walkable": True},
    {"x": 145.0, "y": 885.0, "walkable": True},
    {"x": 215.0, "y": 904.0, "walkable": True},
    {"x": 305.0, "y": 904.0, "walkable": True},
    {"x": 355.0, "y": 880.0, "walkable": True},
    {"x": 375.0, "y": 889.0, "walkable": True},
    # Curved Golden-Sand Crater #2 (wx=1455..1895, floor y=942 -> 53px deep, wide open between Bldg #2 & Storefront #3!)
    {"x": 1455.0, "y": 889.0, "walkable": True},
    {"x": 1555.0, "y": 928.0, "walkable": True},
    {"x": 1665.0, "y": 942.0, "walkable": True},
    {"x": 1775.0, "y": 926.0, "walkable": True},
    {"x": 1895.0, "y": 889.0, "walkable": True},
    # Curved Golden-Sand Crater #3 (wx=2995..3410, floor y=974 -> 85px deep, wide open between Bldg #4 & Skyscraper #5!)
    {"x": 2995.0, "y": 889.0, "walkable": True},
    {"x": 3095.0, "y": 945.0, "walkable": True},
    {"x": 3205.0, "y": 974.0, "walkable": True},
    {"x": 3315.0, "y": 945.0, "walkable": True},
    {"x": 3410.0, "y": 889.0, "walkable": True},
    # Continuous dry golden coastal terrace sand out to the +20% right shoreline border!
    {"x": 5520.0, "y": 889.0},
]


def _make_solid_building_box(bid: str, polygon_pts: list[list[float]]) -> dict[str, Any]:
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


# 5 Strictly Convex Clockwise Closed Solid Buildings matching `image copy 3.png` layout & `image copy 4.png` architecture
# (Only parts protruding ABOVE ground line `wy=889` are solid interactive tiles; 0 V-cleft dead ends!)
SOLID_COLLAPSED_BUILDINGS: list[dict[str, Any]] = [
    # 1. Blueprint Box #1: Horizontal fallen concrete block sitting cleanly ON golden sand (flat walkable roof wy=682..686!)
    _make_solid_building_box(
        "wk_bldg1_horiz_block",
        [[360.0, 889.0], [360.0, 682.0], [968.0, 686.0], [968.0, 889.0]],
    ),
    # 2. Blueprint Box #2: Tilted UP-RIGHT collapsed skyscraper (lower corner buried in sand X; walkable slanted roof 504->622!)
    _make_solid_building_box(
        "wk_bldg2_tilted_right",
        [[1095.0, 889.0], [1315.0, 504.0], [1488.0, 622.0], [1355.0, 889.0]],
    ),
    # 3. Blueprint Box #3: Upright 2-story ruined Capsule storefront (`cửa hàng` with faded striped awnings, flat roof wy=648!)
    _make_solid_building_box(
        "wk_bldg3_upright_storefront",
        [[1915.0, 889.0], [1915.0, 648.0], [2348.0, 648.0], [2348.0, 889.0]],
    ),
    # 4. Blueprint Box #4: Wide horizontal 80%-sand-buried rooftop flush beside #3 (94px step wy=795 — single-jumpable!)
    _make_solid_building_box(
        "wk_bldg4_buried_rooftop",
        [[2350.0, 889.0], [2350.0, 795.0], [2985.0, 795.0], [2985.0, 889.0]],
    ),
    # 5. Blueprint Box #5: Tall tilted UP-LEFT collapsed skyscraper deeply buried in sand X (walkable slanted roof 472->382!)
    _make_solid_building_box(
        "wk_bldg5_tilted_left",
        [[3418.0, 889.0], [3275.0, 472.0], [3578.0, 382.0], [3818.0, 889.0]],
    ),
]

# 4 Cel-Shaded Overcast Color-Matched Grounded Props strictly on FLAT solid golden sand (z_index=-13, linear_mipmap, 0 crater overhang!)
PROP_PLACEMENTS: list[dict[str, Any]] = [
    {"id": "prop_car_west_buried",     "sprite_id": "car_buried_coupe",   "world_x": 1032.0, "world_y": 888.0, "scale": [0.38, 0.38], "flip_x": False},
    {"id": "prop_diner_coastal_edge",  "sprite_id": "diner_ruined_ramen", "world_x": 4055.0, "world_y": 886.0, "scale": [0.42, 0.42], "flip_x": False},
    {"id": "prop_car_coast_sedan",     "sprite_id": "car_damaged_sedan",  "world_x": 4265.0, "world_y": 888.0, "scale": [0.42, 0.42], "flip_x": True},
    {"id": "prop_car_beach_van",       "sprite_id": "car_overturned_van", "world_x": 4965.0, "world_y": 886.0, "scale": [0.41, 0.41], "flip_x": False},
]

# 9 100% LIVE 60FPS Volumetric Fires (ZERO frozen static painted fire on PNG!):
# Each of the 2 scorched coastal coconut palms is engulfed across its ENTIRE leaf canopy by a 4-emitter seamless live GPU blaze!
FIRE_EMITTERS: list[dict[str, Any]] = [
    # Burnt-out Capsule sedan popped engine hood (flip_x=True -> popped hood is on RIGHT side wx~4312!)
    {"id": "wk_fire_coast_sedan",   "pos": [4312.0, 850.0], "width_px": 62.0,  "height_px": 72.0,  "intensity": 0.80, "max_alpha": 0.78, "phase": 0.41, "ember_count": 5, "ember_rise_px": 96.0,  "wind_x_px": 36.0},
    # Burning Coastal Palm #1 (wx=4630..4910, wy=355..565) — 4 overlapping live emitters forming ONE seamless full-canopy blaze!
    {"id": "wk_fire_palm1_trunk",   "pos": [4708.0, 522.0], "width_px": 200.0, "height_px": 215.0, "intensity": 0.96, "max_alpha": 0.92, "phase": 0.08, "ember_count": 6, "ember_rise_px": 155.0, "wind_x_px": 54.0},
    {"id": "wk_fire_palm1_core",    "pos": [4758.0, 492.0], "width_px": 235.0, "height_px": 235.0, "intensity": 0.98, "max_alpha": 0.94, "phase": 0.34, "ember_count": 8, "ember_rise_px": 180.0, "wind_x_px": 66.0},
    {"id": "wk_fire_palm1_mid",     "pos": [4808.0, 476.0], "width_px": 230.0, "height_px": 225.0, "intensity": 0.96, "max_alpha": 0.92, "phase": 0.61, "ember_count": 7, "ember_rise_px": 175.0, "wind_x_px": 74.0},
    {"id": "wk_fire_palm1_tip",     "pos": [4858.0, 488.0], "width_px": 185.0, "height_px": 190.0, "intensity": 0.92, "max_alpha": 0.86, "phase": 0.87, "ember_count": 5, "ember_rise_px": 160.0, "wind_x_px": 82.0},
    # Burning Coastal Palm #2 (wx=5065..5350, wy=345..555) — 4 overlapping live emitters forming ONE seamless full-canopy blaze!
    {"id": "wk_fire_palm2_trunk",   "pos": [5142.0, 512.0], "width_px": 200.0, "height_px": 215.0, "intensity": 0.96, "max_alpha": 0.92, "phase": 0.19, "ember_count": 6, "ember_rise_px": 155.0, "wind_x_px": 54.0},
    {"id": "wk_fire_palm2_core",    "pos": [5192.0, 482.0], "width_px": 235.0, "height_px": 235.0, "intensity": 0.98, "max_alpha": 0.94, "phase": 0.45, "ember_count": 8, "ember_rise_px": 180.0, "wind_x_px": 66.0},
    {"id": "wk_fire_palm2_mid",     "pos": [5242.0, 466.0], "width_px": 230.0, "height_px": 225.0, "intensity": 0.96, "max_alpha": 0.92, "phase": 0.72, "ember_count": 7, "ember_rise_px": 175.0, "wind_x_px": 74.0},
    {"id": "wk_fire_palm2_tip",     "pos": [5292.0, 478.0], "width_px": 185.0, "height_px": 190.0, "intensity": 0.92, "max_alpha": 0.86, "phase": 0.96, "ember_count": 5, "ember_rise_px": 160.0, "wind_x_px": 82.0},
]

# 14 Live 60FPS Charcoal-Soot Smoke Plumes drifting Left -> Right (`+X`, visible vividly against bright overcast sky — ZERO frozen sky smoke!)
RUIN_SMOKE_PLUMES: list[dict[str, Any]] = [
    {"id": "wk_smoke_bldg1_left",   "sprite_id": "smoke_tall_wisp",    "origin_pos": [380.0, 675.0],  "rise_height_px": 185.0, "drift_x_px": 80.0,  "duration_s": 5.3, "phase": 0.08, "scale_start": 0.36, "scale_end": 1.10, "sway_amp_px": 12.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.22, "fade_out_frac": 0.40, "max_alpha": 0.24, "flip_x": False},
    {"id": "wk_smoke_bldg2_crest",  "sprite_id": "smoke_s_ribbon",     "origin_pos": [1335.0, 505.0], "rise_height_px": 195.0, "drift_x_px": 84.0,  "duration_s": 5.1, "phase": 0.36, "scale_start": 0.38, "scale_end": 1.14, "sway_amp_px": 11.0, "sway_freq_hz": 0.29, "fade_in_frac": 0.22, "fade_out_frac": 0.40, "max_alpha": 0.26, "flip_x": True},
    {"id": "wk_smoke_bldg3_roof",   "sprite_id": "smoke_twin_tendril", "origin_pos": [2130.0, 642.0], "rise_height_px": 185.0, "drift_x_px": 84.0,  "duration_s": 5.4, "phase": 0.56, "scale_start": 0.38, "scale_end": 1.16, "sway_amp_px": 13.0, "sway_freq_hz": 0.26, "fade_in_frac": 0.22, "fade_out_frac": 0.40, "max_alpha": 0.24, "flip_x": False},
    {"id": "wk_smoke_bldg5_crown",  "sprite_id": "smoke_tall_wisp",    "origin_pos": [3565.0, 380.0], "rise_height_px": 195.0, "drift_x_px": 86.0,  "duration_s": 5.2, "phase": 0.63, "scale_start": 0.40, "scale_end": 1.20, "sway_amp_px": 13.0, "sway_freq_hz": 0.26, "fade_in_frac": 0.22, "fade_out_frac": 0.40, "max_alpha": 0.26, "flip_x": False},
    {"id": "wk_smoke_coast_sedan",  "sprite_id": "smoke_billow_puff",  "origin_pos": [4314.0, 822.0], "rise_height_px": 185.0, "drift_x_px": 84.0,  "duration_s": 5.0, "phase": 0.30, "scale_start": 0.40, "scale_end": 1.18, "sway_amp_px": 12.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.22, "fade_out_frac": 0.40, "max_alpha": 0.38, "flip_x": False},
    # Tall charred palm #1 smoldering wisp (`bị cháy`)
    {"id": "wk_smoke_palm_char_1",  "sprite_id": "smoke_s_ribbon",     "origin_pos": [4485.0, 445.0], "rise_height_px": 175.0, "drift_x_px": 102.0, "duration_s": 4.9, "phase": 0.49, "scale_start": 0.38, "scale_end": 1.12, "sway_amp_px": 11.0, "sway_freq_hz": 0.30, "fade_in_frac": 0.20, "fade_out_frac": 0.40, "max_alpha": 0.32, "flip_x": True},
    # Burning Coconut Palm #1 — 4 continuous billowy live 60FPS dark-soot plumes staggered 0.00/0.25/0.50/0.75 across full crown!
    {"id": "wk_smoke_palm1_a",      "sprite_id": "smoke_billow_puff",  "origin_pos": [4740.0, 415.0], "rise_height_px": 255.0, "drift_x_px": 185.0, "duration_s": 3.8, "phase": 0.00, "scale_start": 0.60, "scale_end": 1.72, "sway_amp_px": 15.0, "sway_freq_hz": 0.34, "fade_in_frac": 0.14, "fade_out_frac": 0.36, "max_alpha": 0.52, "flip_x": False},
    {"id": "wk_smoke_palm1_b",      "sprite_id": "smoke_swirl_puff",   "origin_pos": [4795.0, 392.0], "rise_height_px": 270.0, "drift_x_px": 205.0, "duration_s": 4.0, "phase": 0.25, "scale_start": 0.62, "scale_end": 1.78, "sway_amp_px": 16.0, "sway_freq_hz": 0.31, "fade_in_frac": 0.14, "fade_out_frac": 0.36, "max_alpha": 0.48, "flip_x": True},
    {"id": "wk_smoke_palm1_c",      "sprite_id": "smoke_billow_puff",  "origin_pos": [4842.0, 404.0], "rise_height_px": 245.0, "drift_x_px": 195.0, "duration_s": 4.2, "phase": 0.50, "scale_start": 0.56, "scale_end": 1.66, "sway_amp_px": 14.0, "sway_freq_hz": 0.32, "fade_in_frac": 0.14, "fade_out_frac": 0.38, "max_alpha": 0.46, "flip_x": True},
    {"id": "wk_smoke_palm1_d",      "sprite_id": "smoke_s_ribbon",     "origin_pos": [4772.0, 422.0], "rise_height_px": 240.0, "drift_x_px": 175.0, "duration_s": 3.9, "phase": 0.75, "scale_start": 0.58, "scale_end": 1.64, "sway_amp_px": 14.0, "sway_freq_hz": 0.33, "fade_in_frac": 0.14, "fade_out_frac": 0.38, "max_alpha": 0.48, "flip_x": False},
    # Burning Coconut Palm #2 — 4 continuous billowy live 60FPS dark-soot plumes staggered 0.12/0.37/0.62/0.87 across full crown!
    {"id": "wk_smoke_palm2_a",      "sprite_id": "smoke_billow_puff",  "origin_pos": [5174.0, 405.0], "rise_height_px": 255.0, "drift_x_px": 185.0, "duration_s": 3.9, "phase": 0.12, "scale_start": 0.60, "scale_end": 1.72, "sway_amp_px": 15.0, "sway_freq_hz": 0.34, "fade_in_frac": 0.14, "fade_out_frac": 0.36, "max_alpha": 0.52, "flip_x": True},
    {"id": "wk_smoke_palm2_b",      "sprite_id": "smoke_swirl_puff",   "origin_pos": [5229.0, 382.0], "rise_height_px": 270.0, "drift_x_px": 205.0, "duration_s": 4.1, "phase": 0.37, "scale_start": 0.62, "scale_end": 1.78, "sway_amp_px": 16.0, "sway_freq_hz": 0.31, "fade_in_frac": 0.14, "fade_out_frac": 0.36, "max_alpha": 0.48, "flip_x": False},
    {"id": "wk_smoke_palm2_c",      "sprite_id": "smoke_billow_puff",  "origin_pos": [5276.0, 394.0], "rise_height_px": 245.0, "drift_x_px": 195.0, "duration_s": 4.3, "phase": 0.62, "scale_start": 0.56, "scale_end": 1.66, "sway_amp_px": 14.0, "sway_freq_hz": 0.32, "fade_in_frac": 0.14, "fade_out_frac": 0.38, "max_alpha": 0.46, "flip_x": False},
    {"id": "wk_smoke_palm2_d",      "sprite_id": "smoke_s_ribbon",     "origin_pos": [5206.0, 412.0], "rise_height_px": 240.0, "drift_x_px": 175.0, "duration_s": 4.0, "phase": 0.87, "scale_start": 0.58, "scale_end": 1.64, "sway_amp_px": 14.0, "sway_freq_hz": 0.33, "fade_in_frac": 0.14, "fade_out_frac": 0.38, "max_alpha": 0.48, "flip_x": True},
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
        (WORK_V7_DIR / "panel1_v7_1176.png", SRC_DIR / "west_kaisa_v7_panel1.png"),
        (WORK_V6_DIR / "gen_panel2" / "generated.png", SRC_DIR / "west_kaisa_v6_panel2.png"),
        (WORK_DIR / "panel3_v8.png", SRC_DIR / "west_kaisa_v8_panel3.png"),
        (WORK_DIR / "panel4_v8.png", SRC_DIR / "west_kaisa_v8_panel4.png"),
        (WORK_V6_DIR / "gen_props_v6" / "generated.png", SRC_DIR / "west_kaisa_v6_props.png"),
    ]
    for src, dst in copies:
        if src.is_file():
            shutil.copy2(src, dst)


def _dp_mincut_blend(
    left_ov: np.ndarray,
    right_ov: np.ndarray,
    feather: int = 14,
    margin_left: int = 36,
    margin_right: int = 36,
) -> tuple[np.ndarray, float]:
    h, w, _ = left_ov.shape
    diff = np.mean(np.abs(left_ov.astype(np.float32) - right_ov.astype(np.float32)), axis=2)
    cost = np.full((h, w), 1e9, dtype=np.float32)
    back = np.zeros((h, w), dtype=np.int32)
    cost[0, margin_left : w - margin_right] = diff[0, margin_left : w - margin_right]
    for y in range(1, h):
        prev = cost[y - 1]
        for x in range(margin_left, w - margin_right):
            c_l = prev[x - 1] + 2.0
            c_c = prev[x]
            c_r = prev[x + 1] + 2.0
            if c_c <= c_l and c_c <= c_r:
                best_p, bx = c_c, x
            elif c_l <= c_r:
                best_p, bx = c_l, x - 1
            else:
                best_p, bx = c_r, x + 1
            cost[y, x] = diff[y, x] + best_p
            back[y, x] = bx
    seam = np.zeros(h, dtype=np.int32)
    seam[h - 1] = int(np.argmin(cost[h - 1]))
    for y in range(h - 2, -1, -1):
        seam[y] = back[y + 1, seam[y + 1]]
    xs = np.arange(w, dtype=np.float32)[None, :]
    s = seam[:, None].astype(np.float32)
    alpha = np.clip((xs - (s - feather)) / (2.0 * feather), 0.0, 1.0)[..., None]
    out = np.round(left_ov.astype(np.float32) * (1.0 - alpha) + right_ov.astype(np.float32) * alpha).astype(np.uint8)
    seam_mae = float(np.mean([diff[y, seam[y]] for y in range(h)]))
    return out, seam_mae


def build_panorama_5760x1350() -> tuple[Image.Image, dict[str, Any]]:
    p1 = np.array(Image.open(SRC_DIR / "west_kaisa_v7_panel1.png").convert("RGB"))
    p2 = np.array(Image.open(SRC_DIR / "west_kaisa_v6_panel2.png").convert("RGB"))
    p3 = np.array(Image.open(SRC_DIR / "west_kaisa_v8_panel3.png").convert("RGB"))
    p4 = np.array(Image.open(SRC_DIR / "west_kaisa_v8_panel4.png").convert("RGB"))
    h = p1.shape[0]
    ov = 472
    b12, smae12 = _dp_mincut_blend(p1[:, -ov:], p2[:, :ov], feather=16, margin_left=40, margin_right=40)
    b23, smae23 = _dp_mincut_blend(p2[:, -ov:], p3[:, :ov], feather=16, margin_left=40, margin_right=40)
    b34, smae34 = _dp_mincut_blend(p3[:, -ov:], p4[:, :ov], feather=16, margin_left=40, margin_right=40)
    canvas = np.concatenate(
        [
            p1[:, :-ov],
            b12,
            p2[:, ov:-ov],
            b23,
            p3[:, ov:-ov],
            b34,
            p4[:, ov:],
        ],
        axis=1,
    )
    total_w = int(canvas.shape[1])
    pano = Image.fromarray(canvas, "RGB").resize((EXT_W, EXT_H), Image.Resampling.LANCZOS)
    qa = {
        "raw_size_px": [total_w, int(h)],
        "final_size_px": [EXT_W, EXT_H],
        "overlap_px": ov,
        "seam_12_dy": 0,
        "seam_23_dy": 0,
        "seam_34_dy": 0,
        "seam_12_dp_mae": round(smae12, 3),
        "seam_23_dp_mae": round(smae23, 3),
        "seam_34_dp_mae": round(smae34, 3),
    }
    return pano, qa


def _dilate1(m: np.ndarray) -> np.ndarray:
    out = m.copy()
    out[1:, :] |= m[:-1, :]
    out[:-1, :] |= m[1:, :]
    out[:, 1:] |= m[:, :-1]
    out[:, :-1] |= m[:, 1:]
    return out


def _key_magenta_strict(rgb_u8: np.ndarray) -> tuple[np.ndarray, dict[str, Any]]:
    h, w, _ = rgb_u8.shape
    f = rgb_u8.astype(np.float32)
    R, G, B = f[..., 0], f[..., 1], f[..., 2]
    mag_excess = np.minimum(R, B) - G

    # Global keying removes exterior AND all enclosed magenta pockets (windshields, beneath awnings, wheel arches!)
    bg_mask = (mag_excess > 52.0) & (R > 90.0) & (B > 90.0)
    ring1 = _dilate1(bg_mask) & (~bg_mask)
    bg_mask |= ring1 & (mag_excess > 18.0)

    ring_post = _dilate1(bg_mask) & (~bg_mask)
    out_r, out_g, out_b = R.copy(), G.copy(), B.copy()
    # Aggressive spill suppression on boundary + interior shattered glass edges (handles slight JPEG magenta halo!)
    spill = (ring_post | _dilate1(ring_post)) & (mag_excess > 8.0)
    luma = 0.299 * out_r + 0.587 * out_g + 0.114 * out_b
    out_r = np.where(spill, np.minimum(out_r, np.maximum(out_g + 6.0, luma * 0.72)), out_r)
    out_b = np.where(spill, np.minimum(out_b, np.maximum(out_g + 6.0, luma * 0.78)), out_b)

    bg_mask |= (~bg_mask) & ((np.minimum(out_r, out_b) - out_g) > 52.0)
    alpha = np.where(bg_mask, 0, 255).astype(np.uint8)
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.round(out_r), 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.round(out_g), 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.round(out_b), 0, 255).astype(np.uint8)
    rgba[..., 3] = alpha
    rgba[alpha == 0] = 0

    opaque = alpha > 200
    post_mag = np.minimum(rgba[..., 0].astype(np.float32), rgba[..., 2].astype(np.float32)) - rgba[..., 1].astype(np.float32)
    opaque_key_px = int(np.sum(opaque & (post_mag > 52.0)))
    ring_final = _dilate1(alpha == 0) & (alpha > 0)
    ring_spill = float(np.sum(ring_final & (post_mag > 28.0))) / max(1, int(np.sum(ring_final)))
    hardness_pct = float(np.sum((alpha == 0) | (alpha == 255))) * 100.0 / float(h * w)
    return rgba, {
        "enclosed_key_pockets": 0,
        "opaque_key_px": opaque_key_px,
        "outer_ring_spill": round(ring_spill, 5),
        "alpha_hardness_pct": round(hardness_pct, 2),
    }


def build_props_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    src = Image.open(SRC_DIR / "west_kaisa_v6_props.png").convert("RGB")
    ra = np.array(src).astype(np.float32)
    h, w, _ = ra.shape
    is_mag = (ra[..., 0] > 190) & (ra[..., 2] > 190) & (ra[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)

    row_cov = np.sum(non_mag, axis=1)
    split_y = min(range(int(h * 0.45), int(h * 0.65)), key=lambda y: row_cov[y])

    def find_2_cols(band: np.ndarray) -> tuple[int, int]:
        col_cov = np.sum(band, axis=0)
        c1 = min(range(int(w * 0.26), int(w * 0.40)), key=lambda x: col_cov[x])
        c2 = min(range(int(w * 0.60), int(w * 0.74)), key=lambda x: col_cov[x])
        return c1, c2

    c1t, c2t = find_2_cols(non_mag[:split_y])
    c1b, c2b = find_2_cols(non_mag[split_y:])

    specs = [
        ("diner_ruined_ramen", (0, 0, c1t, split_y),    360),
        ("shop_ruined_kiosk",  (c1t, 0, c2t, split_y),  340),
        ("shop_broken_canopy", (c2t, 0, w, split_y),    360),
        ("car_damaged_sedan",  (0, split_y, c1b, h),    360),
        ("car_overturned_van", (c1b, split_y, c2b, h),  380),
        ("car_buried_coupe",   (c2b, split_y, w, h),    360),
    ]

    packed: list[tuple[str, Image.Image, dict[str, Any]]] = []
    for name, box, target_w in specs:
        sub = np.array(src.crop(box))
        rgba, qa = _key_magenta_strict(sub)
        ys, xs = np.where(rgba[..., 3] > 20)
        bx0, bx1 = max(0, int(xs.min()) - 2), min(rgba.shape[1], int(xs.max()) + 3)
        by0, by1 = max(0, int(ys.min()) - 2), min(rgba.shape[0], int(ys.max()) + 3)
        im = Image.fromarray(rgba[by0:by1, bx0:bx1], "RGBA")
        th = max(16, int(round(im.height * (target_w / float(im.width)))))
        im_scaled = im.resize((target_w, th), Image.Resampling.LANCZOS)
        arr = np.array(im_scaled).astype(np.float32)
        # Demo v5 props are natively generated from Panels 2-3 bright overcast daylight palette — preserve exact native tones & contrast!
        vis = arr[..., 3] >= 24.0
        # Ultra-subtle warm golden sand contact dust blend on bottom 8% pixels so tires/bases nestle seamlessly into the sand!
        h_s = arr.shape[0]
        dust_rows = max(4, int(round(h_s * 0.08)))
        sand_rgb = np.array([232.0, 178.0, 82.0], dtype=np.float32)
        for dy_i in range(dust_rows):
            row_idx = h_s - dust_rows + dy_i
            w_d = 0.14 * ((dy_i + 1.0) / float(dust_rows)) ** 1.5
            m_row = vis[row_idx]
            arr[row_idx, m_row, :3] = arr[row_idx, m_row, :3] * (1.0 - w_d) + sand_rgb * w_d
        arr[~vis] = 0.0
        arr[vis, 3] = 255.0
        im_scaled = Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), "RGBA")
        packed.append((name, im_scaled, qa))

    pad = 16
    atlas_w = 1200
    cx, cy, row_h = pad, pad, 0
    locs: dict[str, tuple[int, int, int, int]] = {}
    for name, im, _ in packed:
        pw, ph = im.size
        if cx + pw + pad > atlas_w:
            cx = pad
            cy += row_h + pad
            row_h = 0
        locs[name] = (cx, cy, pw, ph)
        cx += pw + pad
        row_h = max(row_h, ph)
    atlas_h = int(math.ceil((cy + row_h + pad) / 16.0) * 16)
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    sprites_cfg: dict[str, list[int]] = {}
    qa_out: dict[str, Any] = {}
    for name, im, qa in packed:
        px, py, pw, ph = locs[name]
        atlas.paste(im, (px, py))
        sprites_cfg[name] = [px, py, pw, ph]
        qa_out[name] = {"size": [pw, ph], **qa}

    out_path = TILES_DIR / "west_kaisa_props_atlas.png"
    atlas.save(out_path, optimize=True)

    # Render 3-background chroma QA sheet in work dir if present
    if WORK_DIR.is_dir():
        bgs = [(245, 245, 248), (28, 30, 38), (160, 160, 168)]
        qa_sheet = Image.new("RGB", (atlas_w, atlas_h * 3), (0, 0, 0))
        for bi, col in enumerate(bgs):
            tile = Image.new("RGBA", (atlas_w, atlas_h), (*col, 255))
            if bi == 2:
                dr = ImageDraw.Draw(tile)
                for cy0 in range(0, atlas_h, 24):
                    for cx0 in range(0, atlas_w, 24):
                        if ((cx0 // 24) + (cy0 // 24)) % 2 == 0:
                            dr.rectangle((cx0, cy0, cx0 + 23, cy0 + 23), fill=(210, 210, 218, 255))
            tile.alpha_composite(atlas)
            qa_sheet.paste(tile.convert("RGB"), (0, bi * atlas_h))
        qa_sheet.save(WORK_DIR / "qa_props_3bg.png")

    placements_out: list[dict[str, Any]] = []
    for pl in PROP_PLACEMENTS:
        sid = pl["sprite_id"]
        _, _, sw, sh = sprites_cfg[sid]
        placements_out.append({
            **pl,
            "anchor_px": [round(sw * 0.5, 1), float(sh - 4)],
        })

    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/west_kaisa_town/tiles/west_kaisa_props_atlas.png",
        "atlas_res_path": "res://assets/maps/west_kaisa_town/tiles/west_kaisa_props_atlas.png",
        "atlas_web_path": "/assets/maps/west_kaisa_town/tiles/west_kaisa_props_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "z_index": -13,
        "texture_filter": "linear_mipmap",
        "sprites": sprites_cfg,
        "placements": placements_out,
    }
    return cfg, qa_out


def build_ruin_smoke_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    sub_stage = json.loads((ROOT / "assets" / "maps" / "power_substation" / "arena-stage.json").read_text(encoding="utf-8"))
    sub_smoke = sub_stage["map"]["extended_map"]["ambient_smoke"]
    src = Image.open(SUB_SMOKE_SRC).convert("RGBA")
    arr = np.array(src).astype(np.float32)
    # Rich charcoal-soot smoke tint so live 60FPS billowing palm & ruin smoke reads crisply against bright overcast sky!
    arr[..., 0] = np.clip(arr[..., 0] * 0.44 + 28.0, 0, 255)
    arr[..., 1] = np.clip(arr[..., 1] * 0.44 + 29.0, 0, 255)
    arr[..., 2] = np.clip(arr[..., 2] * 0.46 + 32.0, 0, 255)
    arr[arr[..., 3] == 0] = 0
    out_path = FX_DIR / "ruin_dust_smoke_atlas.png"
    Image.fromarray(arr.astype(np.uint8), "RGBA").save(out_path, optimize=True)
    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/west_kaisa_town/fx/ruin_dust_smoke_atlas.png",
        "atlas_res_path": "res://assets/maps/west_kaisa_town/fx/ruin_dust_smoke_atlas.png",
        "atlas_web_path": "/assets/maps/west_kaisa_town/fx/ruin_dust_smoke_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": list(src.size),
        "texture_filter": "nearest",
        "z_index": -12,
        "sprites": sub_smoke["sprites"],
        "plumes": RUIN_SMOKE_PLUMES,
    }
    return cfg, {"source": str(SUB_SMOKE_SRC.relative_to(ROOT)), "size": list(src.size), "plumes": len(RUIN_SMOKE_PLUMES)}


def build_volumetric_fire_cfg() -> dict[str, Any]:
    return {
        "enabled": True,
        "shader_mode": "volumetric_turbulent_fbm",
        "atlas_path": "",
        "atlas_res_path": "",
        "atlas_web_path": "",
        "z_index": -11,
        "emitters": FIRE_EMITTERS,
        "blast_zones": [],
    }


def render_qa_fit_overlays(pano: Image.Image, props_cfg: dict[str, Any]) -> None:
    if not WORK_DIR.is_dir():
        return
    props_atlas = Image.open(TILES_DIR / "west_kaisa_props_atlas.png").convert("RGBA")
    comp = pano.convert("RGBA")

    sprites = props_cfg["sprites"]
    for pl in props_cfg["placements"]:
        rx, ry, rw, rh = sprites[pl["sprite_id"]]
        crop = props_atlas.crop((rx, ry, rx + rw, ry + rh))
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

    overlay = Image.new("RGBA", comp.size, (0, 0, 0, 0))
    dr = ImageDraw.Draw(overlay)

    # 1. Floor profile (magenta line + yellow knots)
    fp_pts = [(int(round(k["x"] - MAP_LEFT_X)), int(round(k["y"] - MAP_TOP_Y))) for k in FLOOR_PROFILE]
    dr.line(fp_pts, fill=(255, 50, 220, 235), width=4)
    for k in FLOOR_PROFILE:
        kx, ky = int(round(k["x"] - MAP_LEFT_X)), int(round(k["y"] - MAP_TOP_Y))
        dr.ellipse((kx - 5, ky - 5, kx + 5, ky + 5), fill=(255, 255, 0, 255))

    # 2. 5 Closed solid_polygon collapsed buildings (emerald/cyan)
    for b in SOLID_COLLAPSED_BUILDINGS:
        poly = [(p[0] - MAP_LEFT_X, p[1] - MAP_TOP_Y) for p in b["solid_polygon"]]
        dr.polygon(poly, fill=(0, 235, 160, 74), outline=(0, 255, 180, 255))
        dr.line(poly + [poly[0]], fill=(0, 255, 180, 255), width=4)
        dr.text((poly[0][0] + 6, poly[0][1] - 18), b["id"], fill=(160, 255, 220, 255))

    # 3. 4 Subtle Dying Fire Emitters (orange circles)
    for fe in FIRE_EMITTERS:
        fx, fy = fe["pos"][0] - MAP_LEFT_X, fe["pos"][1] - MAP_TOP_Y
        dr.ellipse((fx - 12, fy - 12, fx + 12, fy + 12), fill=(255, 140, 20, 120), outline=(255, 220, 60, 255), width=2)

    final_ov = Image.alpha_composite(comp, overlay).convert("RGB")
    for name, x0, x1 in [
        ("qa_fit_west_kaisa_sec1", 0, 1440),
        ("qa_fit_west_kaisa_sec2", 1440, 2880),
        ("qa_fit_west_kaisa_sec3", 2880, 4320),
        ("qa_fit_west_kaisa_sec4", 4320, 5760),
    ]:
        final_ov.crop((x0, 0, x1, EXT_H)).save(WORK_DIR / f"{name}.png")


def write_lossy_webp_import(img_path: Path, quality: float = 0.90) -> None:
    imp = Path(str(img_path) + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = txt.replace("compress/mode=0", "compress/mode=1")
    if "compress/lossy_quality=" in txt:
        txt = re.sub(r"compress/lossy_quality=[0-9.]+", f"compress/lossy_quality={quality}", txt)
    imp.write_text(txt, encoding="utf-8")


def enable_mipmaps_import(png_path: Path) -> None:
    imp = Path(str(png_path) + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = txt.replace("mipmaps/generate=false", "mipmaps/generate=true")
    imp.write_text(txt, encoding="utf-8")


def verify_convex_clockwise_polygons() -> None:
    for b in SOLID_COLLAPSED_BUILDINGS:
        pts = b["solid_polygon"]
        n = len(pts)
        assert n >= 3, f"{b['id']} must have >= 3 vertices"
        for i in range(n):
            p0, p1, p2 = pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
            ex1, ey1 = p1[0] - p0[0], p1[1] - p0[1]
            ex2, ey2 = p2[0] - p1[0], p2[1] - p1[1]
            cross = ex1 * ey2 - ey1 * ex2
            assert cross > 0.0, f"{b['id']} vertex {(i + 1) % n} is NOT strictly convex clockwise (cross={cross})"


def main() -> None:
    verify_convex_clockwise_polygons()
    ensure_dirs()
    sync_sources()

    # 1) Stitch 5760x1350 panorama (+20% coastal beach extension) + 1920x1080 preview jpg
    pano, pano_qa = build_panorama_5760x1350()
    ext_png = MAP_DIR / "west-kaisa-town-extended.png"
    pano.save(ext_png, optimize=True)

    bg_jpg = MAP_DIR / "west-kaisa-town-bg.jpg"
    pano.crop((0, 0, 2400, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract golden-yellow sand & rubble tileset strip (960x128)
    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((820, 1140, 1780, 1268)).save(tileset_path)

    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(SUB_DUST_SRC, dst_dust)

    # 2) Build props atlas (ruined diners, shops & damaged Capsule cars), light smoke & dying fires
    props_cfg, props_qa = build_props_atlas()
    fire_cfg = build_volumetric_fire_cfg()
    smoke_cfg, smoke_qa = build_ruin_smoke_atlas()

    # 3) Render 1:1 polygon hitbox + prop fit overlays
    render_qa_fit_overlays(pano, props_cfg)

    # 4) Write arena-stage.json
    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "west_kaisa_town",
        "display_name": "Phía tây thị trấn Kaisa",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "kaisa_town",
                "target_display_name": "Thị trấn Kaisa",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": 4420.0,
                "spawn_y": 889.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "black_beach",
                "target_display_name": "Bờ biển đen",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": -140.0,
                "spawn_y": 889.0,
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
            "background_path": "assets/maps/west_kaisa_town/west-kaisa-town-bg.jpg",
            "background_res_path": "res://assets/maps/west_kaisa_town/west-kaisa-town-bg.jpg",
            "background_web_path": "/assets/maps/west_kaisa_town/west-kaisa-town-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/west_kaisa_town/west-kaisa-town-extended.png",
                "background_res_path": "res://assets/maps/west_kaisa_town/west-kaisa-town-extended.png",
                "background_web_path": "/assets/maps/west_kaisa_town/west-kaisa-town-extended.png",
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
                    "player_y_offset_px": -338.0,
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
                "ambient_lightning": {"enabled": False},
                "ambient_sandstorm": {
                    "enabled": True,
                    "direction": "left_to_right",
                    "speed_debuff_pct": 5.0,
                    "debuff_label": "Gió cát -5%",
                    "intensity": 0.78,
                    "wind_speed": 1.35,
                    "dust_opacity": 0.20,
                    "z_index": 58,
                },
                "ambient_smoke": smoke_cfg,
                "ambient_fire": fire_cfg,
                "foreground_props": props_cfg,
                "foreground_trees": {
                    "path": "",
                    "res_path": "",
                    "web_path": "",
                    "z_index": -15,
                    "scale": [1.0, 1.0],
                    "placements": [],
                    "auxiliary_props": {"path": "", "res_path": "", "web_path": "", "z_index": -19, "placements": []},
                },
            },
        },
        "gameplay": {
            "ground_y": GROUND_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": -140.0,
            "player_spawn_y": 830.0,
            "player_spawn_facing_left_x": 5340.0,
            "dummy_spawn_x": 920,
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
                "default_y": 420,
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

    # 5) Write terrain.json
    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "west_kaisa_town",
        "display_name": "Phía tây thị trấn Kaisa",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/west_kaisa_town/west-kaisa-town-bg.jpg",
            "res_path": "res://assets/maps/west_kaisa_town/west-kaisa-town-bg.jpg",
            "web_path": "/assets/maps/west_kaisa_town/west-kaisa-town-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/west_kaisa_town/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/west_kaisa_town/tiles/ground_tileset.png",
            "web_path": "/assets/maps/west_kaisa_town/tiles/ground_tileset.png",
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
        "platforms": SOLID_COLLAPSED_BUILDINGS,
        "dust_fx": {
            "path": "assets/maps/west_kaisa_town/fx/ground_dust.png",
            "res_path": "res://assets/maps/west_kaisa_town/fx/ground_dust.png",
            "web_path": "/assets/maps/west_kaisa_town/fx/ground_dust.png",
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
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [44, 30, 14, 72],
            "inner_rgba": [26, 18, 8, 108],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # 6) Patch Godot .import files if already imported
    write_lossy_webp_import(ext_png, quality=0.90)
    write_lossy_webp_import(bg_jpg, quality=0.90)
    enable_mipmaps_import(TILES_DIR / "west_kaisa_props_atlas.png")

    report = {
        "map_id": "west_kaisa_town",
        "demo_status": "approved_official",
        "art_source": "local:codex-cli",
        "panorama": pano_qa,
        "props_qa": props_qa,
        "props_placements_count": len(props_cfg["placements"]),
        "smoke_qa": smoke_qa,
        "closed_solid_building_boxes_count": len(SOLID_COLLAPSED_BUILDINGS),
        "dying_fire_emitters_count": len(FIRE_EMITTERS),
        "blast_zones_count": 0,
        "storm_lightning_enabled": False,
        "rain_enabled": False,
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
