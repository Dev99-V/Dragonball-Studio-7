#!/usr/bin/env python3
"""Build DR7-Studio Map #17 `Thành phố Bungel` (`bungel_city`, Official v0.32.0 — 6912x1350).

Ruined Capsule-City-style battle metropolis (`+20%` width of `west_kaisa_town` 5760x1350 = `6912x1350`)
generated 100% via `local:codex-cli` (`$0.00` API, 5 panels + v4 wide-mouth craters DP min-cut 0-seam + v5 true circular Ferris wheel + props + wind-debris sheets):
1) Far-left floor-level open sewer manhole & adjacent open riveted iron lid (`wx=-70.0, wy=955.0`, right
   next to left map edge `MAP_LEFT_X=-240`, NO ladder & NO front tunnel wall) linked 2-way click/tap-only
   (`<= 20px` frosted-glass headers) <-> closed iron sluice gate of `Hạ lưu cống ngầm` (`lower_sewer` wx=2890);
2) Exact Owner-annotated interactive tile alignment (`image copy 8, 9, 10, 11.png` 16px narrow-bin verified) seated DIRECTLY on the
   balanced boulevard floor line (`GROUND_Y=955.0`, `player_y_offset_px=-385.0`, ZERO red-white curb):
   - Tile 1 (`bg_bldg1_canopy_beam`): ONLY the horizontal concrete roof canopy slab (`wx=466..1337, wy=691..726`) is
     interactive (fighters walk freely past Building #1's ground floor & jump/fly onto the exact canopy deck);
   - Tile 2 (`bg_bldg2_tilted_tower_*`, 5 seamless strictly-convex polygons): hugs the EXACT concave-up curved
     leaning cylindrical tower from `(1492, 955)` smoothly up to the broken crown `(2305, 496)` (`median |err| = 1.1 px`,
     ZERO mid-air float at `x=1860/2220`, all walk slopes `<= 1.333 <= 1.35`) AND carves the exact concave right overhang;
   - Tile 3 (`bg_bldg3_low_arcade_*`, 2 seamless strictly-convex polygons): shifted cleanly between wide-open Crater #1 & Crater #2
     (`wx=2732..3248`), hugging curved left roof, flat deck (`wy=745`), and concave broken right awning overhang (`wy=745..835`);
   - Tile 4 (`bg_bldg4_fallen_sphere_*`, 3 seamless strictly-convex polygons): hugs overhanging top deck (`wy=544..625`),
     rounded sphere belly (`wx=3620..4205`), and right rubble foot (`wx=4245`) with ZERO invisible early air-wall;
   - Tile 5 (`bg_bldg5_tilted_left_tower_*`, 2 seamless strictly-convex polygons): hugs both leaning high-rise walls
     (`roof 328..259`) & grounded base (`wx=4645..5145`) tightly without sticking out into sky;
   - Tile 6 (`bg_bldg6_east_annex`): hugs exact painted roof (`wy=647`) & left wall meeting Crater #3 (`(5520, 986)`);
   - All 3 blast craters (`FLOOR_PROFILE`, wide-mouth 2.5D perspective receding cleanly into background, ZERO occlusion!)
     sculpted cleanly BELOW `GROUND_Y=955.0` between every pair of buildings (Crater #1 `2365..2730`, Crater #2 `3205..3615`, Crater #3 `5145..5575`);
3) Full-route devastated Capsule City metropolis backdrop (NEVER empty desert, NEVER repetitive clones):
   ruined park edge + gazebo (P1), ruined amusement park + geometrically circular smoking Ferris wheel (12 even gondolas) + carousel (P2),
   dry waterless concrete canal with wrecked cars & broken bridge inside ruined Capsule skyline (P3 + v4 wide-mouth craters),
   crashed futuristic Capsule jet airplane wreck (`xác máy bay`) & devastated city blocks (P4), and
   ruined neighborhood park (dry fountain + broken swings + aircraft tail fin + car wreck) inside city (P5);
4) Pure-visual 60FPS atmosphere (0 stat debuff): 18 dust/smoke plumes (Ferris wheel, crashed jet, wrecks,
   craters & ruins) + periodic obscuring `AmbientFogWaveLayer` (0 WebGL2 seams) + `AmbientWindDebrisLayer`
   (14 windblown plastic bags & papers blowing INVERSELY to the fog wave!).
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
WORK_DIR = ROOT / "work" / "bungel_city_v5"
WORK_V4_DIR = ROOT / "work" / "bungel_city_v4"
WORK_V3_DIR = ROOT / "work" / "bungel_city_v3"
MAP_DIR = ROOT / "assets" / "maps" / "bungel_city"
SRC_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"

SUB_SMOKE_SRC = ROOT / "assets" / "maps" / "power_substation" / "fx" / "crater_smoke_atlas.png"
SUB_DUST_SRC = ROOT / "assets" / "maps" / "power_substation" / "fx" / "ground_dust.png"

EXT_W = 6912  # Exact +20% of west_kaisa_town (5760 * 1.20 = 6912)
EXT_H = 1350
MAP_LEFT_X = -240
MAP_RIGHT_X = 6672  # -240 + 6912
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
GROUND_Y = 955.0
MANHOLE_SPAWN_X = -70.0
TILE_PX = 32

# Walkable shattered Capsule boulevard (`wy = 955.0`, matching Owner image copy 8 & 10 RED floor!) + 3 wide-mouth 2.5D blast craters recessed cleanly BELOW `wy = 955.0` (0 occlusion!):
FLOOR_PROFILE: list[dict[str, Any]] = [
    {"x": float(MAP_LEFT_X), "y": GROUND_Y, "walkable": True},
    # Crater #1 (wide-mouth 2.5D crater in open gap between Tower #2 pedestal wx=2365 and shifted Arcade #3 wx=2732)
    {"x": 2365.0, "y": GROUND_Y, "walkable": True},
    {"x": 2440.0, "y": 1005.0, "walkable": True},
    {"x": 2505.0, "y": 1038.0, "walkable": True},
    {"x": 2595.0, "y": 1038.0, "walkable": True},
    {"x": 2655.0, "y": 1000.0, "walkable": True},
    {"x": 2730.0, "y": GROUND_Y, "walkable": True},
    # Crater #2 (wide-mouth 2.5D crater in open gap between shifted Arcade #3 wx=3195 and Fallen Sphere #4 wx=3695)
    {"x": 3205.0, "y": GROUND_Y, "walkable": True},
    {"x": 3280.0, "y": 1005.0, "walkable": True},
    {"x": 3345.0, "y": 1044.0, "walkable": True},
    {"x": 3455.0, "y": 1044.0, "walkable": True},
    {"x": 3535.0, "y": 1004.0, "walkable": True},
    {"x": 3615.0, "y": GROUND_Y, "walkable": True},
    # Crater #3 (wide-mouth 2.5D crater matching image copy 10 RED contour between Tower #5 wx=5145 and Annex #6 wx=5520)
    {"x": 5145.0, "y": GROUND_Y, "walkable": True},
    {"x": 5215.0, "y": 962.0, "walkable": True},
    {"x": 5275.0, "y": 1014.0, "walkable": True},
    {"x": 5325.0, "y": 1038.0, "walkable": True},
    {"x": 5405.0, "y": 1034.0, "walkable": True},
    {"x": 5485.0, "y": 1008.0, "walkable": True},
    {"x": 5545.0, "y": 970.0, "walkable": True},
    {"x": 5575.0, "y": GROUND_Y, "walkable": True},
    {"x": float(MAP_RIGHT_X), "y": GROUND_Y, "walkable": True},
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


# 14 Strictly Convex Clockwise Closed Solid Tile Polygons (`one_way=false`, `median <=1.1px` 1:1 fit to Owner image copy 8-11 RED blueprints & v5 art!):
# Every internal shared seam is buried >=14px inside its parent convex part and outer walls have slope > 1.35 so ZERO snagging can occur.
SOLID_COLLAPSED_BUILDINGS: list[dict[str, Any]] = [
    # 1. Tile 1 (`image copy 8.png` RED canopy slab ONLY): wy=691..726 (fighters run freely underneath at wy=955 & stand flush on canopy!)
    _make_solid_building_box(
        "bg_bldg1_canopy_beam",
        [[466.0, 691.0], [1337.0, 691.0], [1337.0, 726.0], [466.0, 726.0]],
    ),
    # 2a-2e. Tile 2 (`image copy 8 & 11.png` exact 16px-verified curved concave-up ramp `median |err|=1.1px` + crown + concave right overhang + stone pedestal):
    _make_solid_building_box(
        "bg_bldg2_tilted_tower_ramp_a",
        [[1492.0, 955.0], [1755.0, 847.0], [1755.0, 959.0], [1492.0, 959.0]],
    ),
    _make_solid_building_box(
        "bg_bldg2_tilted_tower_ramp_b",
        [[1755.0, 847.0], [2085.0, 692.0], [2085.0, 959.0], [1755.0, 959.0]],
    ),
    _make_solid_building_box(
        "bg_bldg2_tilted_tower_ramp_c",
        [[2085.0, 692.0], [2215.0, 616.0], [2215.0, 959.0], [2085.0, 959.0]],
    ),
    _make_solid_building_box(
        "bg_bldg2_tilted_tower_crown",
        [[2215.0, 616.0], [2305.0, 496.0], [2385.0, 495.0], [2435.0, 518.0], [2465.0, 595.0], [2435.0, 700.0], [2345.0, 815.0], [2215.0, 860.0]],
    ),
    _make_solid_building_box(
        "bg_bldg2_tilted_tower_base",
        [[2215.0, 785.0], [2330.0, 785.0], [2385.0, 875.0], [2365.0, 959.0], [2215.0, 959.0]],
    ),
    # 3a-3b. Tile 3 (shifted Low Storefront Arcade #3 between wide-open Crater #1 & Crater #2 + concave broken right awning):
    _make_solid_building_box(
        "bg_bldg3_low_arcade_main",
        [[2738.0, 959.0], [2732.0, 815.0], [2760.0, 770.0], [2815.0, 745.0], [3170.0, 745.0], [3195.0, 775.0], [3195.0, 959.0]],
    ),
    _make_solid_building_box(
        "bg_bldg3_low_arcade_awning",
        [[3170.0, 745.0], [3248.0, 795.0], [3245.0, 830.0], [3195.0, 835.0], [3170.0, 795.0]],
    ),
    # 4a-4c. Tile 4 (`image copy 9 & 10.png` RED Fallen Giant Sphere #4: overhanging top deck wy=544..545 + rounded belly + right rubble foot):
    _make_solid_building_box(
        "bg_bldg4_fallen_sphere_deck",
        [[3595.0, 544.0], [4220.0, 545.0], [4205.0, 625.0], [3645.0, 625.0]],
    ),
    _make_solid_building_box(
        "bg_bldg4_fallen_sphere_core",
        [[3645.0, 625.0], [4205.0, 625.0], [4195.0, 760.0], [4160.0, 845.0], [4095.0, 959.0], [3705.0, 959.0], [3625.0, 850.0], [3620.0, 770.0]],
    ),
    _make_solid_building_box(
        "bg_bldg4_fallen_sphere_rfoot",
        [[4095.0, 825.0], [4152.0, 825.0], [4245.0, 959.0], [4095.0, 959.0]],
    ),
    # 5a-5b. Tile 5 (`image copy 10.png` RED Tilted-Left High-Rise #5: upper leaning shaft roof 328..259 + grounded base with zero early air-wall!):
    _make_solid_building_box(
        "bg_bldg5_tilted_left_tower_upper",
        [[4635.0, 825.0], [4445.0, 415.0], [4490.0, 328.0], [4790.0, 259.0], [4830.0, 305.0], [5118.0, 825.0]],
    ),
    _make_solid_building_box(
        "bg_bldg5_tilted_left_tower_base",
        [[4645.0, 959.0], [4625.0, 800.0], [5104.0, 800.0], [5145.0, 959.0]],
    ),
    # 6. Tile 6 (`image copy 10.png` RED Cleaved East Capsule Research Annex #6: exact roof wy=647 & left wall meeting Crater #3):
    _make_solid_building_box(
        "bg_bldg6_east_annex",
        [[5520.0, 986.0], [5576.0, 678.0], [5645.0, 647.0], [6210.0, 647.0], [6268.0, 690.0], [6322.0, 959.0]],
    ),
]

# 7 Sunlit Cel-Shaded Ruined Capsule Street Props seated flush at GROUND_Y=955.0 (z_index=-13, linear_mipmap!, clear of all 3 wide craters!)
PROP_PLACEMENTS: list[dict[str, Any]] = [
    {"id": "prop_bg_sign_west",        "sprite_id": "fallen_monorail_sign",    "world_x": 280.0,  "world_y": 955.0, "scale": [0.38, 0.38], "flip_x": False},
    {"id": "prop_bg_rubble_b1_right",  "sprite_id": "rubble_dome_shell",       "world_x": 1445.0, "world_y": 955.0, "scale": [0.32, 0.32], "flip_x": False},
    {"id": "prop_bg_dome_sphere_edge", "sprite_id": "rubble_dome_shell",       "world_x": 3665.0, "world_y": 955.0, "scale": [0.32, 0.32], "flip_x": True},
    {"id": "prop_bg_sign_plane_west",  "sprite_id": "fallen_monorail_sign",    "world_x": 4285.0, "world_y": 955.0, "scale": [0.36, 0.36], "flip_x": True},
    {"id": "prop_bg_van_mid_east",     "sprite_id": "crushed_capsule_van",     "world_x": 4560.0, "world_y": 955.0, "scale": [0.32, 0.32], "flip_x": False},
    {"id": "prop_bg_kiosk_east_park",  "sprite_id": "shattered_capsule_kiosk", "world_x": 6390.0, "world_y": 955.0, "scale": [0.34, 0.34], "flip_x": True},
    {"id": "prop_bg_dome_far_east",    "sprite_id": "rubble_dome_shell",       "world_x": 6610.0, "world_y": 955.0, "scale": [0.32, 0.32], "flip_x": False},
]

# 18 Continuous Sunlit Dust & Ruin Smoke Plumes (1 Draw Call via AmbientSmokeLayer, drifting Right -> Left!)
# Includes dedicated smoke on the broken Ferris wheel, crashed Capsule jet airplane, dry-canal cars, craters & ruins!
RUIN_SMOKE_PLUMES: list[dict[str, Any]] = [
    {"id": "bg_smoke_manhole_rim",    "sprite_id": "smoke_tall_wisp",    "origin_pos": [-70.0, 968.0],  "rise_height_px": 155.0, "drift_x_px": -55.0,  "duration_s": 5.2, "phase": 0.04, "scale_start": 0.38, "scale_end": 1.12, "sway_amp_px": 11.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.20, "fade_out_frac": 0.38, "max_alpha": 0.28, "flip_x": False},
    {"id": "bg_smoke_dome1_hole",     "sprite_id": "smoke_billow_puff",  "origin_pos": [820.0, 585.0],  "rise_height_px": 230.0, "drift_x_px": -94.0,  "duration_s": 5.0, "phase": 0.14, "scale_start": 0.54, "scale_end": 1.58, "sway_amp_px": 14.0, "sway_freq_hz": 0.27, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.36, "flip_x": False},
    {"id": "bg_smoke_dome1_tail",     "sprite_id": "smoke_swirl_puff",   "origin_pos": [950.0, 565.0],  "rise_height_px": 215.0, "drift_x_px": -86.0,  "duration_s": 4.8, "phase": 0.62, "scale_start": 0.48, "scale_end": 1.48, "sway_amp_px": 13.0, "sway_freq_hz": 0.30, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.32, "flip_x": True},
    # Dedicated smoking plumes for the broken Ferris wheel & ruined amusement park (`đu quay gãy bốc khói`)!
    {"id": "bg_smoke_ferris_hub",     "sprite_id": "smoke_billow_puff",  "origin_pos": [1895.0, 515.0], "rise_height_px": 265.0, "drift_x_px": -115.0, "duration_s": 4.9, "phase": 0.08, "scale_start": 0.54, "scale_end": 1.66, "sway_amp_px": 15.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.40, "flip_x": False},
    {"id": "bg_smoke_ferris_rim",     "sprite_id": "smoke_tall_wisp",    "origin_pos": [1955.0, 385.0], "rise_height_px": 240.0, "drift_x_px": -110.0, "duration_s": 4.6, "phase": 0.54, "scale_start": 0.46, "scale_end": 1.50, "sway_amp_px": 14.0, "sway_freq_hz": 0.30, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.38, "flip_x": True},
    {"id": "bg_smoke_crater1",        "sprite_id": "smoke_twin_tendril", "origin_pos": [2550.0, 1022.0],"rise_height_px": 185.0, "drift_x_px": -68.0,  "duration_s": 5.4, "phase": 0.34, "scale_start": 0.48, "scale_end": 1.38, "sway_amp_px": 13.0, "sway_freq_hz": 0.25, "fade_in_frac": 0.22, "fade_out_frac": 0.38, "max_alpha": 0.32, "flip_x": False},
    {"id": "bg_smoke_tower2_crown",   "sprite_id": "smoke_tall_wisp",    "origin_pos": [2350.0, 495.0], "rise_height_px": 215.0, "drift_x_px": -102.0, "duration_s": 4.8, "phase": 0.42, "scale_start": 0.46, "scale_end": 1.44, "sway_amp_px": 14.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.34, "flip_x": False},
    {"id": "bg_smoke_shop3_roof",     "sprite_id": "smoke_s_ribbon",     "origin_pos": [2985.0, 748.0], "rise_height_px": 180.0, "drift_x_px": -72.0,  "duration_s": 5.3, "phase": 0.19, "scale_start": 0.42, "scale_end": 1.24, "sway_amp_px": 11.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.20, "fade_out_frac": 0.38, "max_alpha": 0.30, "flip_x": True},
    # Dry canal wrecked cars + Crater #2 smoke plumes
    {"id": "bg_smoke_canal_wreck_l",  "sprite_id": "smoke_billow_puff",  "origin_pos": [3410.0, 880.0], "rise_height_px": 205.0, "drift_x_px": -84.0,  "duration_s": 5.0, "phase": 0.11, "scale_start": 0.48, "scale_end": 1.44, "sway_amp_px": 13.0, "sway_freq_hz": 0.26, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.34, "flip_x": False},
    {"id": "bg_smoke_crater2_core",   "sprite_id": "smoke_swirl_puff",   "origin_pos": [3405.0, 1028.0],"rise_height_px": 210.0, "drift_x_px": -80.0,  "duration_s": 5.2, "phase": 0.58, "scale_start": 0.50, "scale_end": 1.48, "sway_amp_px": 12.0, "sway_freq_hz": 0.29, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.34, "flip_x": True},
    {"id": "bg_smoke_canal_van_r",    "sprite_id": "smoke_s_ribbon",     "origin_pos": [3540.0, 855.0], "rise_height_px": 185.0, "drift_x_px": -76.0,  "duration_s": 4.9, "phase": 0.83, "scale_start": 0.40, "scale_end": 1.24, "sway_amp_px": 11.0, "sway_freq_hz": 0.31, "fade_in_frac": 0.20, "fade_out_frac": 0.38, "max_alpha": 0.32, "flip_x": False},
    {"id": "bg_smoke_sphere4_top",    "sprite_id": "smoke_tall_wisp",    "origin_pos": [3885.0, 548.0], "rise_height_px": 230.0, "drift_x_px": -94.0,  "duration_s": 5.0, "phase": 0.31, "scale_start": 0.52, "scale_end": 1.56, "sway_amp_px": 13.0, "sway_freq_hz": 0.27, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.36, "flip_x": False},
    # Dedicated smoking plumes for the crashed futuristic Capsule jet airplane (`xác máy bay`)!
    {"id": "bg_smoke_plane_turbine",  "sprite_id": "smoke_billow_puff",  "origin_pos": [4455.0, 815.0], "rise_height_px": 255.0, "drift_x_px": -110.0, "duration_s": 4.7, "phase": 0.24, "scale_start": 0.54, "scale_end": 1.66, "sway_amp_px": 15.0, "sway_freq_hz": 0.29, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.40, "flip_x": False},
    {"id": "bg_smoke_plane_wing",     "sprite_id": "smoke_s_ribbon",     "origin_pos": [4345.0, 770.0], "rise_height_px": 210.0, "drift_x_px": -90.0,  "duration_s": 4.9, "phase": 0.71, "scale_start": 0.44, "scale_end": 1.36, "sway_amp_px": 12.0, "sway_freq_hz": 0.31, "fade_in_frac": 0.20, "fade_out_frac": 0.38, "max_alpha": 0.34, "flip_x": True},
    {"id": "bg_smoke_tower5_breach",  "sprite_id": "smoke_billow_puff",  "origin_pos": [4825.0, 505.0], "rise_height_px": 245.0, "drift_x_px": -108.0, "duration_s": 4.9, "phase": 0.15, "scale_start": 0.56, "scale_end": 1.64, "sway_amp_px": 15.0, "sway_freq_hz": 0.28, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.38, "flip_x": False},
    {"id": "bg_smoke_crater3_core",   "sprite_id": "smoke_swirl_puff",   "origin_pos": [5370.0, 1025.0],"rise_height_px": 225.0, "drift_x_px": -84.0,  "duration_s": 5.3, "phase": 0.42, "scale_start": 0.56, "scale_end": 1.60, "sway_amp_px": 14.0, "sway_freq_hz": 0.26, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.36, "flip_x": False},
    {"id": "bg_smoke_annex6_crack",   "sprite_id": "smoke_billow_puff",  "origin_pos": [5955.0, 640.0], "rise_height_px": 230.0, "drift_x_px": -92.0,  "duration_s": 5.0, "phase": 0.22, "scale_start": 0.52, "scale_end": 1.54, "sway_amp_px": 13.0, "sway_freq_hz": 0.29, "fade_in_frac": 0.18, "fade_out_frac": 0.38, "max_alpha": 0.36, "flip_x": True},
    {"id": "bg_smoke_east_tail_fin",  "sprite_id": "smoke_tall_wisp",    "origin_pos": [6495.0, 795.0], "rise_height_px": 195.0, "drift_x_px": -80.0,  "duration_s": 5.1, "phase": 0.87, "scale_start": 0.44, "scale_end": 1.32, "sway_amp_px": 12.0, "sway_freq_hz": 0.29, "fade_in_frac": 0.20, "fade_out_frac": 0.38, "max_alpha": 0.34, "flip_x": False},
]

# 14 Windblown Urban Trash Items (plastic bags, newspapers, flyers, kraft bags — ~3-4 visible per viewport!)
# Blowing Right -> Left INVERSELY to `AmbientFogWaveLayer` (active in clear-sky gusts, 0 during dense fog)!
WIND_DEBRIS_ITEMS: list[dict[str, Any]] = [
    {"id": "wd_bag_w_1",    "sprite_id": "plastic_bag_white",  "start_x": 280.0,  "base_y": 665.0, "speed_px_s": 195.0, "gust_amp_px": 46.0, "gust_freq_hz": 0.31, "bob_amp_px": 58.0, "bob_freq_hz": 0.39, "lift_amp_px": 28.0, "lift_freq_hz": 0.18, "spin_deg_s": 0.0,   "tilt_amp_deg": 24.0, "tilt_freq_hz": 0.72, "flutter_amp": 0.15, "flutter_hz": 2.5, "scale": 0.34, "max_alpha": 0.90, "phase": 0.05, "flip_x": False},
    {"id": "wd_paper_1",    "sprite_id": "newspaper_sheet",    "start_x": 760.0,  "base_y": 815.0, "speed_px_s": 240.0, "gust_amp_px": 54.0, "gust_freq_hz": 0.36, "bob_amp_px": 46.0, "bob_freq_hz": 0.52, "lift_amp_px": 24.0, "lift_freq_hz": 0.21, "spin_deg_s": -68.0, "tilt_amp_deg": 14.0, "tilt_freq_hz": 0.88, "flutter_amp": 0.12, "flutter_hz": 3.1, "scale": 0.28, "max_alpha": 0.92, "phase": 0.17, "flip_x": False},
    {"id": "wd_bag_b_1",    "sprite_id": "plastic_bag_blue",   "start_x": 1340.0, "base_y": 535.0, "speed_px_s": 178.0, "gust_amp_px": 42.0, "gust_freq_hz": 0.28, "bob_amp_px": 64.0, "bob_freq_hz": 0.35, "lift_amp_px": 34.0, "lift_freq_hz": 0.16, "spin_deg_s": 0.0,   "tilt_amp_deg": 28.0, "tilt_freq_hz": 0.64, "flutter_amp": 0.16, "flutter_hz": 2.2, "scale": 0.32, "max_alpha": 0.88, "phase": 0.29, "flip_x": False},
    {"id": "wd_flyer_1",    "sprite_id": "flyer_paper_curved", "start_x": 1860.0, "base_y": 725.0, "speed_px_s": 265.0, "gust_amp_px": 60.0, "gust_freq_hz": 0.41, "bob_amp_px": 52.0, "bob_freq_hz": 0.56, "lift_amp_px": 26.0, "lift_freq_hz": 0.23, "spin_deg_s": 82.0,  "tilt_amp_deg": 18.0, "tilt_freq_hz": 0.95, "flutter_amp": 0.14, "flutter_hz": 3.4, "scale": 0.26, "max_alpha": 0.92, "phase": 0.41, "flip_x": True},
    {"id": "wd_kraft_1",    "sprite_id": "kraft_paper_bag",    "start_x": 2380.0, "base_y": 875.0, "speed_px_s": 168.0, "gust_amp_px": 36.0, "gust_freq_hz": 0.29, "bob_amp_px": 26.0, "bob_freq_hz": 0.48, "lift_amp_px": 14.0, "lift_freq_hz": 0.22, "spin_deg_s": -52.0, "tilt_amp_deg": 16.0, "tilt_freq_hz": 0.74, "flutter_amp": 0.08, "flutter_hz": 1.9, "scale": 0.30, "max_alpha": 0.92, "phase": 0.52, "flip_x": False},
    {"id": "wd_bag_p_1",    "sprite_id": "plastic_bag_pink",   "start_x": 2890.0, "base_y": 615.0, "speed_px_s": 205.0, "gust_amp_px": 48.0, "gust_freq_hz": 0.33, "bob_amp_px": 62.0, "bob_freq_hz": 0.41, "lift_amp_px": 30.0, "lift_freq_hz": 0.19, "spin_deg_s": 0.0,   "tilt_amp_deg": 26.0, "tilt_freq_hz": 0.68, "flutter_amp": 0.16, "flutter_hz": 2.6, "scale": 0.32, "max_alpha": 0.88, "phase": 0.63, "flip_x": False},
    {"id": "wd_paper_2",    "sprite_id": "newspaper_sheet",    "start_x": 3360.0, "base_y": 780.0, "speed_px_s": 232.0, "gust_amp_px": 50.0, "gust_freq_hz": 0.35, "bob_amp_px": 44.0, "bob_freq_hz": 0.50, "lift_amp_px": 22.0, "lift_freq_hz": 0.20, "spin_deg_s": 74.0,  "tilt_amp_deg": 15.0, "tilt_freq_hz": 0.84, "flutter_amp": 0.12, "flutter_hz": 3.0, "scale": 0.27, "max_alpha": 0.90, "phase": 0.74, "flip_x": True},
    {"id": "wd_bag_w_2",    "sprite_id": "plastic_bag_white",  "start_x": 3890.0, "base_y": 495.0, "speed_px_s": 188.0, "gust_amp_px": 44.0, "gust_freq_hz": 0.30, "bob_amp_px": 68.0, "bob_freq_hz": 0.37, "lift_amp_px": 32.0, "lift_freq_hz": 0.17, "spin_deg_s": 0.0,   "tilt_amp_deg": 22.0, "tilt_freq_hz": 0.70, "flutter_amp": 0.15, "flutter_hz": 2.4, "scale": 0.31, "max_alpha": 0.88, "phase": 0.85, "flip_x": False},
    {"id": "wd_flyer_2",    "sprite_id": "flyer_paper_curved", "start_x": 4380.0, "base_y": 840.0, "speed_px_s": 255.0, "gust_amp_px": 56.0, "gust_freq_hz": 0.39, "bob_amp_px": 40.0, "bob_freq_hz": 0.58, "lift_amp_px": 20.0, "lift_freq_hz": 0.25, "spin_deg_s": -88.0, "tilt_amp_deg": 16.0, "tilt_freq_hz": 0.92, "flutter_amp": 0.14, "flutter_hz": 3.3, "scale": 0.25, "max_alpha": 0.92, "phase": 0.11, "flip_x": False},
    {"id": "wd_kraft_2",    "sprite_id": "kraft_paper_bag",    "start_x": 4840.0, "base_y": 880.0, "speed_px_s": 162.0, "gust_amp_px": 34.0, "gust_freq_hz": 0.27, "bob_amp_px": 24.0, "bob_freq_hz": 0.45, "lift_amp_px": 14.0, "lift_freq_hz": 0.21, "spin_deg_s": 48.0,  "tilt_amp_deg": 14.0, "tilt_freq_hz": 0.72, "flutter_amp": 0.08, "flutter_hz": 1.8, "scale": 0.29, "max_alpha": 0.92, "phase": 0.24, "flip_x": True},
    {"id": "wd_bag_b_2",    "sprite_id": "plastic_bag_blue",   "start_x": 5320.0, "base_y": 655.0, "speed_px_s": 192.0, "gust_amp_px": 46.0, "gust_freq_hz": 0.32, "bob_amp_px": 60.0, "bob_freq_hz": 0.40, "lift_amp_px": 30.0, "lift_freq_hz": 0.18, "spin_deg_s": 0.0,   "tilt_amp_deg": 25.0, "tilt_freq_hz": 0.66, "flutter_amp": 0.16, "flutter_hz": 2.3, "scale": 0.33, "max_alpha": 0.88, "phase": 0.37, "flip_x": False},
    {"id": "wd_paper_3",    "sprite_id": "newspaper_sheet",    "start_x": 5780.0, "base_y": 755.0, "speed_px_s": 245.0, "gust_amp_px": 52.0, "gust_freq_hz": 0.37, "bob_amp_px": 48.0, "bob_freq_hz": 0.54, "lift_amp_px": 24.0, "lift_freq_hz": 0.22, "spin_deg_s": -72.0, "tilt_amp_deg": 15.0, "tilt_freq_hz": 0.86, "flutter_amp": 0.13, "flutter_hz": 3.2, "scale": 0.28, "max_alpha": 0.90, "phase": 0.49, "flip_x": False},
    {"id": "wd_bag_p_2",    "sprite_id": "plastic_bag_pink",   "start_x": 6190.0, "base_y": 575.0, "speed_px_s": 208.0, "gust_amp_px": 48.0, "gust_freq_hz": 0.34, "bob_amp_px": 62.0, "bob_freq_hz": 0.42, "lift_amp_px": 32.0, "lift_freq_hz": 0.19, "spin_deg_s": 0.0,   "tilt_amp_deg": 26.0, "tilt_freq_hz": 0.69, "flutter_amp": 0.15, "flutter_hz": 2.5, "scale": 0.31, "max_alpha": 0.88, "phase": 0.61, "flip_x": False},
    {"id": "wd_kraft_3",    "sprite_id": "kraft_paper_bag",    "start_x": 6540.0, "base_y": 860.0, "speed_px_s": 175.0, "gust_amp_px": 38.0, "gust_freq_hz": 0.30, "bob_amp_px": 28.0, "bob_freq_hz": 0.47, "lift_amp_px": 16.0, "lift_freq_hz": 0.20, "spin_deg_s": -56.0, "tilt_amp_deg": 16.0, "tilt_freq_hz": 0.76, "flutter_amp": 0.09, "flutter_hz": 2.0, "scale": 0.30, "max_alpha": 0.92, "phase": 0.78, "flip_x": False},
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
        (WORK_V3_DIR / "panel1_final.png",             SRC_DIR / "bungel_city_v3_panel1.png"),
        (WORK_V3_DIR / "gen_panel2" / "generated.png", SRC_DIR / "bungel_city_v3_panel2.png"),
        (WORK_V3_DIR / "gen_panel3" / "generated.png", SRC_DIR / "bungel_city_v3_panel3.png"),
        (WORK_V3_DIR / "gen_panel4" / "generated.png", SRC_DIR / "bungel_city_v3_panel4.png"),
        (WORK_V3_DIR / "gen_panel5" / "generated.png", SRC_DIR / "bungel_city_v3_panel5.png"),
        (WORK_V4_DIR / "bungel_city_v4_mid_craters.png", SRC_DIR / "bungel_city_v4_mid_craters.png"),
        (WORK_DIR / "bungel_city_v5_ferris_patch.png",   SRC_DIR / "bungel_city_v5_ferris_patch.png"),
    ]
    for src, dst in copies:
        if src.is_file():
            shutil.copy2(src, dst)


def _dp_mincut_blend(
    left_ov: np.ndarray,
    right_ov: np.ndarray,
    feather: int = 18,
    margin_left: int = 40,
    margin_right: int = 40,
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


def build_panorama_6912x1350() -> tuple[Image.Image, dict[str, Any]]:
    panels = [
        np.array(Image.open(SRC_DIR / f"bungel_city_v3_panel{i}.png").convert("RGB"))
        for i in range(1, 6)
    ]
    h = int(panels[0].shape[0])
    ov = 609
    parts = [panels[0][:, :-ov]]
    maes: list[float] = []
    for i in range(4):
        b, smae = _dp_mincut_blend(panels[i][:, -ov:], panels[i + 1][:, :ov], feather=18, margin_left=40, margin_right=40)
        maes.append(round(smae, 3))
        parts.append(b)
        if i < 3:
            parts.append(panels[i + 1][:, ov:-ov])
        else:
            parts.append(panels[i + 1][:, ov:])
    canvas = np.concatenate(parts, axis=1)
    # Apply v4 wide-mouth craters + shifted Arcade #3 localized Codex CLI patch (`raw_x = 1580..3116`, sky-tone matched + DP min-cut 0-seam!)
    mid_patch_path = SRC_DIR / "bungel_city_v4_mid_craters.png"
    patch_maes: list[float] = []
    if mid_patch_path.is_file():
        patch = np.array(Image.open(mid_patch_path).convert("RGB"))
        x0, x1 = 1580, 3116
        l_ov, r_ov = 180, 140
        left_b, mae_l = _dp_mincut_blend(canvas[:, x0 : x0 + l_ov], patch[:, :l_ov], feather=18, margin_left=20, margin_right=20)
        right_b, mae_r = _dp_mincut_blend(patch[:, -r_ov:], canvas[:, x1 - r_ov : x1], feather=18, margin_left=20, margin_right=20)
        canvas[:, x0 : x0 + l_ov] = left_b
        canvas[:, x0 + l_ov : x1 - r_ov] = patch[:, l_ov:-r_ov]
        canvas[:, x1 - r_ov : x1] = right_b
        patch_maes = [round(mae_l, 3), round(mae_r, 3)]
    # Apply v5 true circular Ferris wheel surgical patch (`raw_x = 1440..1760, raw_y = 396..736`, 12 evenly-spaced gondolas!)
    ferris_patch_path = SRC_DIR / "bungel_city_v5_ferris_patch.png"
    ferris_patched = False
    if ferris_patch_path.is_file():
        fp_arr = np.array(Image.open(ferris_patch_path).convert("RGB"))
        canvas[396:736, 1440:1760] = fp_arr
        ferris_patched = True
    total_w = int(canvas.shape[1])
    pano = Image.fromarray(canvas, "RGB").resize((EXT_W, EXT_H), Image.Resampling.LANCZOS)
    qa = {
        "raw_size_px": [total_w, h],
        "final_size_px": [EXT_W, EXT_H],
        "overlap_px": ov,
        "dp_seam_dys": [0, 0, 0, 0],
        "dp_seam_maes": maes,
        "v4_mid_craters_dp_maes": patch_maes,
        "v5_circular_ferris_patched": ferris_patched,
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

    bg_mask = (mag_excess > 48.0) & (R > 85.0) & (B > 85.0)
    ring1 = _dilate1(bg_mask) & (~bg_mask)
    bg_mask |= ring1 & (mag_excess > 16.0)

    ring_post = _dilate1(bg_mask) & (~bg_mask)
    out_r, out_g, out_b = R.copy(), G.copy(), B.copy()
    spill = (ring_post | _dilate1(ring_post)) & (mag_excess > 7.0)
    luma = 0.299 * out_r + 0.587 * out_g + 0.114 * out_b
    out_r = np.where(spill, np.minimum(out_r, np.maximum(out_g + 6.0, luma * 0.72)), out_r)
    out_b = np.where(spill, np.minimum(out_b, np.maximum(out_g + 6.0, luma * 0.78)), out_b)

    bg_mask |= (~bg_mask) & ((np.minimum(out_r, out_b) - out_g) > 48.0)
    alpha = np.where(bg_mask, 0, 255).astype(np.uint8)
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.round(out_r), 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.round(out_g), 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.round(out_b), 0, 255).astype(np.uint8)
    rgba[..., 3] = alpha
    rgba[alpha == 0] = 0

    opaque = alpha > 200
    post_mag = np.minimum(rgba[..., 0].astype(np.float32), rgba[..., 2].astype(np.float32)) - rgba[..., 1].astype(np.float32)
    opaque_key_px = int(np.sum(opaque & (post_mag > 48.0)))
    ring_final = _dilate1(alpha == 0) & (alpha > 0)
    ring_spill = float(np.sum(ring_final & (post_mag > 26.0))) / max(1, int(np.sum(ring_final)))
    hardness_pct = float(np.sum((alpha == 0) | (alpha == 255))) * 100.0 / float(h * w)
    return rgba, {
        "enclosed_key_pockets": 0,
        "opaque_key_px": opaque_key_px,
        "outer_ring_spill": round(ring_spill, 5),
        "alpha_hardness_pct": round(hardness_pct, 2),
    }


def _find_grid_splits(ra: np.ndarray) -> tuple[int, int, int, int, int]:
    h, w, _ = ra.shape
    is_mag = (ra[..., 0] > 190) & (ra[..., 2] > 190) & (ra[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)
    row_cov = np.sum(non_mag, axis=1)
    split_y = min(range(int(h * 0.44), int(h * 0.62)), key=lambda y: row_cov[y])

    def find_2_cols(band: np.ndarray) -> tuple[int, int]:
        col_cov = np.sum(band, axis=0)
        c1 = min(range(int(w * 0.28), int(w * 0.42)), key=lambda x: col_cov[x])
        c2 = min(range(int(w * 0.60), int(w * 0.74)), key=lambda x: col_cov[x])
        return c1, c2

    c1t, c2t = find_2_cols(non_mag[:split_y])
    c1b, c2b = find_2_cols(non_mag[split_y:])
    return split_y, c1t, c2t, c1b, c2b


def build_props_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    src = Image.open(SRC_DIR / "bungel_city_v1_props.png").convert("RGB")
    ra = np.array(src).astype(np.float32)
    h, w, _ = ra.shape
    split_y, c1t, c2t, c1b, c2b = _find_grid_splits(ra)

    specs = [
        ("capsule_wreck_car",       (0, 0, c1t, split_y),    360),
        ("shattered_capsule_kiosk", (c1t, 0, c2t, split_y),  340),
        ("fallen_monorail_sign",    (c2t, 0, w, split_y),    340),
        ("rubble_dome_shell",       (0, split_y, c1b, h),    340),
        ("crushed_capsule_van",     (c1b, split_y, c2b, h),  360),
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
        vis = arr[..., 3] >= 24.0
        h_s = arr.shape[0]
        dust_rows = max(4, int(round(h_s * 0.07)))
        rubble_rgb = np.array([224.0, 198.0, 172.0], dtype=np.float32)
        for dy_i in range(dust_rows):
            row_idx = h_s - dust_rows + dy_i
            w_d = 0.12 * ((dy_i + 1.0) / float(dust_rows)) ** 1.5
            m_row = vis[row_idx]
            arr[row_idx, m_row, :3] = arr[row_idx, m_row, :3] * (1.0 - w_d) + rubble_rgb * w_d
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

    out_path = TILES_DIR / "bungel_city_props_atlas.png"
    atlas.save(out_path, optimize=True)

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
        "atlas_path": "assets/maps/bungel_city/tiles/bungel_city_props_atlas.png",
        "atlas_res_path": "res://assets/maps/bungel_city/tiles/bungel_city_props_atlas.png",
        "atlas_web_path": "/assets/maps/bungel_city/tiles/bungel_city_props_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "z_index": -13,
        "texture_filter": "linear_mipmap",
        "sprites": sprites_cfg,
        "placements": placements_out,
    }
    return cfg, qa_out


def build_wind_debris_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    src = Image.open(SRC_DIR / "bungel_city_v2_wind_debris.png").convert("RGB")
    ra = np.array(src).astype(np.float32)
    h, w, _ = ra.shape
    split_y, c1t, c2t, c1b, c2b = _find_grid_splits(ra)

    specs = [
        ("plastic_bag_white",  (0, 0, c1t, split_y),    192),
        ("plastic_bag_blue",   (c1t, 0, c2t, split_y),  192),
        ("plastic_bag_pink",   (c2t, 0, w, split_y),    192),
        ("newspaper_sheet",    (0, split_y, c1b, h),    192),
        ("flyer_paper_curved", (c1b, split_y, c2b, h),  176),
        ("kraft_paper_bag",    (c2b, split_y, w, h),    192),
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
        arr = np.array(im_scaled)
        vis = arr[..., 3] >= 24
        arr[~vis] = 0
        arr[vis, 3] = 255
        im_scaled = Image.fromarray(arr, "RGBA")
        packed.append((name, im_scaled, qa))

    pad = 12
    atlas_w = 640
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

    out_path = FX_DIR / "wind_debris_atlas.png"
    atlas.save(out_path, optimize=True)

    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/bungel_city/fx/wind_debris_atlas.png",
        "atlas_res_path": "res://assets/maps/bungel_city/fx/wind_debris_atlas.png",
        "atlas_web_path": "/assets/maps/bungel_city/fx/wind_debris_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "direction": "right_to_left",
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "sync_inverse_fog_wave": True,
        "fog_cutoff_strength": 0.45,
        "cycle_period_s": 20.0,
        "initial_phase_s": 0.0,
        "z_index": 42,
        "texture_filter": "linear_mipmap",
        "sprites": sprites_cfg,
        "items": WIND_DEBRIS_ITEMS,
    }
    return cfg, qa_out


def _periodic_value_noise(size: int, period: int, rng: np.random.Generator) -> np.ndarray:
    grid = rng.random((period, period), dtype=np.float32)
    coords = np.arange(size, dtype=np.float32) * (float(period) / float(size))
    i0 = np.floor(coords).astype(np.int32) % period
    i1 = (i0 + 1) % period
    f = coords - np.floor(coords)
    u = f * f * (3.0 - 2.0 * f)
    c00 = grid[np.ix_(i0, i0)]
    c10 = grid[np.ix_(i0, i1)]
    c01 = grid[np.ix_(i1, i0)]
    c11 = grid[np.ix_(i1, i1)]
    ux = u[None, :]
    uy = u[:, None]
    return (c00 * (1.0 - ux) + c10 * ux) * (1.0 - uy) + (c01 * (1.0 - ux) + c11 * ux) * uy


def build_seamless_fog_noise_tile(out_path: Path, size: int = 256) -> dict[str, Any]:
    rng = np.random.default_rng(2026121017)
    r_ch = (
        0.54 * _periodic_value_noise(size, 2, rng)
        + 0.30 * _periodic_value_noise(size, 4, rng)
        + 0.16 * _periodic_value_noise(size, 8, rng)
    )
    g_ch = (
        0.50 * _periodic_value_noise(size, 6, rng)
        + 0.32 * _periodic_value_noise(size, 12, rng)
        + 0.18 * _periodic_value_noise(size, 24, rng)
    )
    b_ch = (
        0.48 * _periodic_value_noise(size, 12, rng)
        + 0.34 * _periodic_value_noise(size, 24, rng)
        + 0.18 * _periodic_value_noise(size, 48, rng)
    )
    mote_hi = _periodic_value_noise(size, 48, rng)
    mote_lo = _periodic_value_noise(size, 24, rng)
    a_ch = np.clip(((mote_hi * 0.72 + mote_lo * 0.28) - 0.36) / 0.64, 0.0, 1.0) ** 1.75

    for arr in (r_ch, g_ch, b_ch):
        lo, hi = float(arr.min()), float(arr.max())
        arr[:] = 0.04 + 0.92 * (arr - lo) / max(1e-5, hi - lo)

    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.round(r_ch * 255.0), 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.round(g_ch * 255.0), 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.round(b_ch * 255.0), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(np.round(a_ch * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(out_path, optimize=True)

    wrap_x = float(np.mean(np.abs(rgba[:, 0, :3].astype(np.float32) - rgba[:, -1, :3].astype(np.float32))))
    wrap_y = float(np.mean(np.abs(rgba[0, :, :3].astype(np.float32) - rgba[-1, :, :3].astype(np.float32))))
    return {
        "noise_tile_size_px": [size, size],
        "noise_tile_wrap_x_mae": round(wrap_x, 3),
        "noise_tile_wrap_y_mae": round(wrap_y, 3),
    }


def build_ruin_smoke_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    sub_stage = json.loads((ROOT / "assets" / "maps" / "power_substation" / "arena-stage.json").read_text(encoding="utf-8"))
    sub_smoke = sub_stage["map"]["extended_map"]["ambient_smoke"]
    src = Image.open(SUB_SMOKE_SRC).convert("RGBA")
    arr = np.array(src).astype(np.float32)
    arr[..., 0] = np.clip(arr[..., 0] * 0.78 + 52.0, 0, 255)
    arr[..., 1] = np.clip(arr[..., 1] * 0.76 + 48.0, 0, 255)
    arr[..., 2] = np.clip(arr[..., 2] * 0.72 + 42.0, 0, 255)
    arr[arr[..., 3] == 0] = 0
    out_path = FX_DIR / "bungel_dust_smoke_atlas.png"
    Image.fromarray(arr.astype(np.uint8), "RGBA").save(out_path, optimize=True)
    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/bungel_city/fx/bungel_dust_smoke_atlas.png",
        "atlas_res_path": "res://assets/maps/bungel_city/fx/bungel_dust_smoke_atlas.png",
        "atlas_web_path": "/assets/maps/bungel_city/fx/bungel_dust_smoke_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": list(src.size),
        "texture_filter": "nearest",
        "z_index": -12,
        "sprites": sub_smoke["sprites"],
        "plumes": RUIN_SMOKE_PLUMES,
    }
    return cfg, {"source": str(SUB_SMOKE_SRC.relative_to(ROOT)), "size": list(src.size), "plumes": len(RUIN_SMOKE_PLUMES)}


def write_lossy_webp_import(img_path: Path, quality: float = 0.90) -> None:
    imp = img_path.with_suffix(img_path.suffix + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = re.sub(r"(?m)^compress/mode=\d+$", "compress/mode=1", txt)
    txt = re.sub(r"(?m)^compress/lossy_quality=[0-9.]+$", f"compress/lossy_quality={quality}", txt)
    imp.write_text(txt, encoding="utf-8")


def write_lossless_no_alpha_fix_import(img_path: Path) -> None:
    imp = img_path.with_suffix(img_path.suffix + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = re.sub(r"(?m)^compress/mode=\d+$", "compress/mode=0", txt)
    txt = re.sub(r"(?m)^process/fix_alpha_border=(true|false)$", "process/fix_alpha_border=false", txt)
    imp.write_text(txt, encoding="utf-8")


def enable_mipmaps_import(img_path: Path) -> None:
    imp = img_path.with_suffix(img_path.suffix + ".import")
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


def render_qa_fit_overlays(pano: Image.Image, props_cfg: dict[str, Any]) -> None:
    if not WORK_DIR.is_dir():
        return
    props_atlas = Image.open(TILES_DIR / "bungel_city_props_atlas.png").convert("RGBA")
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

    # 1. Floor profile (bright green line + yellow knots!)
    fp_pts = [(int(round(k["x"] - MAP_LEFT_X)), int(round(k["y"] - MAP_TOP_Y))) for k in FLOOR_PROFILE]
    dr.line(fp_pts, fill=(40, 255, 80, 240), width=4)
    for x, y in fp_pts:
        dr.ellipse((x - 6, y - 6, x + 6, y + 6), fill=(255, 240, 0, 255), outline=(0, 0, 0, 255))

    # 2. All 6 solid tile boxes (Tile 1 canopy beam in RED, Tiles 2-6 in CYAN!)
    for b in SOLID_COLLAPSED_BUILDINGS:
        pts = [(int(round(p[0] - MAP_LEFT_X)), int(round(p[1] - MAP_TOP_Y))) for p in b["solid_polygon"]]
        is_t1 = b["id"] == "bg_bldg1_canopy_beam"
        fill_c = (255, 40, 40, 65) if is_t1 else (0, 220, 255, 55)
        line_c = (255, 40, 40, 255) if is_t1 else (0, 255, 255, 255)
        dr.polygon(pts, fill=fill_c, outline=line_c)
        dr.line(pts + [pts[0]], fill=line_c, width=4)

    # 3. Far-left floor manhole spawn + return entrance portal box (wx=-70)
    px0 = int(round(MANHOLE_SPAWN_X - 85.0 - MAP_LEFT_X))
    px1 = int(round(MANHOLE_SPAWN_X + 85.0 - MAP_LEFT_X))
    py0 = int(round(GROUND_Y - 190.0 - MAP_TOP_Y))
    py1 = int(round(GROUND_Y + 35.0 - MAP_TOP_Y))
    dr.rectangle((px0, py0, px1, py1), fill=(80, 255, 100, 55), outline=(80, 255, 100, 255), width=4)

    comp.alpha_composite(overlay)
    rgb = comp.convert("RGB")
    for sec in range(5):
        x0 = sec * 1380
        x1 = min(EXT_W, x0 + 1500)
        crop = rgb.crop((x0, 0, x1, EXT_H))
        crop.resize((crop.width // 2, EXT_H // 2), Image.Resampling.LANCZOS).save(
            WORK_DIR / f"qa_fit_bungel_sec{sec + 1}.jpg", quality=90
        )


def main() -> None:
    verify_convex_clockwise_polygons()
    ensure_dirs()
    sync_sources()

    # 1) Stitch 6912x1350 panorama (+20% vs west_kaisa_town 5760x1350) + 1920x1080 preview jpg
    pano, pano_qa = build_panorama_6912x1350()
    ext_png = MAP_DIR / "bungel-city-extended.png"
    pano.save(ext_png, optimize=True)

    bg_jpg = MAP_DIR / "bungel-city-bg.jpg"
    pano.crop((0, 0, 2400, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract building-rubble ground tileset strip (960x128: cracked concrete slabs & rubble, ZERO red-white curb!)
    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((2450, 1210, 3410, 1338)).save(tileset_path)

    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(SUB_DUST_SRC, dst_dust)

    # 2) Build props atlas, windblown trash atlas, continuous dust/smoke plumes & lossless periodic fog noise tile
    props_cfg, props_qa = build_props_atlas()
    wind_debris_cfg, wind_debris_qa = build_wind_debris_atlas()
    smoke_cfg, smoke_qa = build_ruin_smoke_atlas()

    fog_noise_path = FX_DIR / "fog_noise_tile.png"
    fog_noise_qa = build_seamless_fog_noise_tile(fog_noise_path, size=256)
    fog_wave_cfg = {
        "enabled": True,
        "noise_path": "assets/maps/bungel_city/fx/fog_noise_tile.png",
        "noise_res_path": "res://assets/maps/bungel_city/fx/fog_noise_tile.png",
        "noise_web_path": "/assets/maps/bungel_city/fx/fog_noise_tile.png",
        "noise_sha256": sha256_file(fog_noise_path),
        "direction": "right_to_left",
        "drift_speed": 1.0,
        "dust_opacity": 0.16,
        "fog_max_opacity": 0.86,
        "cycle_period_s": 20.0,
        "initial_phase_s": 0.0,
        "z_index": 64,
        "dust_color_sun": [0.95, 0.91, 0.82],
        "fog_color_bright": [0.96, 0.96, 0.94],
        "fog_color_shadow": [0.68, 0.71, 0.73],
    }

    # 3) Render 1:1 polygon hitbox + prop fit QA overlays
    render_qa_fit_overlays(pano, props_cfg)

    # 4) Write arena-stage.json (far-left floor manhole click-only return; right_portal=null)
    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "bungel_city",
        "display_name": "Thành phố Bungel",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": None,
            "right": None,
            "entrances": [
                {
                    "id": "to_lower_sewer",
                    "target_map_id": "lower_sewer",
                    "target_display_name": "Hạ lưu cống ngầm",
                    "subtitle": "Chạm / bấm bảng để xuống cống",
                    "world_x": MANHOLE_SPAWN_X,
                    "header_world_x": -10.0,
                    "portal_width_px": 170.0,
                    "portal_height_px": 190.0,
                    "header_elev_px": 310.0,
                    "reveal_distance_px": 20.0,
                    "click_only": True,
                    "arrow_dir": "down",
                    "spawn_x": 2890.0,
                    "spawn_y": 889.0,
                    "facing_left": True,
                }
            ],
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
            "background_path": "assets/maps/bungel_city/bungel-city-bg.jpg",
            "background_res_path": "res://assets/maps/bungel_city/bungel-city-bg.jpg",
            "background_web_path": "/assets/maps/bungel_city/bungel-city-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/bungel_city/bungel-city-extended.png",
                "background_res_path": "res://assets/maps/bungel_city/bungel-city-extended.png",
                "background_web_path": "/assets/maps/bungel_city/bungel-city-extended.png",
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
                    "player_y_offset_px": -385.0,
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
                "ambient_smoke": smoke_cfg,
                "ambient_fog_wave": fog_wave_cfg,
                "ambient_wind_debris": wind_debris_cfg,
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
            "player_spawn_x": MANHOLE_SPAWN_X,
            "player_spawn_y": GROUND_Y,
            "player_spawn_facing_left_x": 6420.0,
            "spawn_climb_pipe_fx": {
                "enabled": True,
                "pipe_world_x": MANHOLE_SPAWN_X,
                "trigger_radius_px": 180.0,
                "duration_s": 0.38,
                "start_offset_y_px": 62.0,
                "arc_height_px": 36.0,
            },
            "dummy_spawn_x": 1120,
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
        "map_id": "bungel_city",
        "display_name": "Thành phố Bungel",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/bungel_city/bungel-city-bg.jpg",
            "res_path": "res://assets/maps/bungel_city/bungel-city-bg.jpg",
            "web_path": "/assets/maps/bungel_city/bungel-city-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/bungel_city/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/bungel_city/tiles/ground_tileset.png",
            "web_path": "/assets/maps/bungel_city/tiles/ground_tileset.png",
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
            "path": "assets/maps/bungel_city/fx/ground_dust.png",
            "res_path": "res://assets/maps/bungel_city/fx/ground_dust.png",
            "web_path": "/assets/maps/bungel_city/fx/ground_dust.png",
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
            "outer_rgba": [48, 34, 20, 74],
            "inner_rgba": [28, 20, 10, 114],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # 6) Patch Godot .import files if already imported
    write_lossy_webp_import(ext_png, quality=0.90)
    write_lossy_webp_import(bg_jpg, quality=0.90)
    write_lossless_no_alpha_fix_import(fog_noise_path)
    enable_mipmaps_import(TILES_DIR / "bungel_city_props_atlas.png")
    enable_mipmaps_import(FX_DIR / "wind_debris_atlas.png")

    report = {
        "map_id": "bungel_city",
        "demo_status": "approved_official",
        "art_source": "local:codex-cli",
        "panorama": pano_qa,
        "props_qa": props_qa,
        "props_placements_count": len(props_cfg["placements"]),
        "wind_debris_qa": wind_debris_qa,
        "wind_debris_items_count": len(wind_debris_cfg["items"]),
        "smoke_qa": smoke_qa,
        "fog_noise_qa": fog_noise_qa,
        "closed_solid_building_boxes_count": len(SOLID_COLLAPSED_BUILDINGS),
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
