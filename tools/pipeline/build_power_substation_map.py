#!/usr/bin/env python3
"""Build Trạm biến áp (`power_substation` — Extended Crater & Kaisa Approach Demo v2) (`5400 x 1900`):

- Base Substation section (`3600 x 1350`, `wx = -240..3360`, `ground_y = 889.0`, 5 variable-size SOLID
  4-way broken fence obstacles + 10 high-voltage electric arc emitters) preserved 100% intact.
- Extended +1/2 width (`+1800 px` -> total `5400 px`, `wx = -240..5160`) & downward earth cutaway
  (`bottom_y = 1690`, total height `1900 px`):
  - Seamless DP min-cut stitch (`local:codex-cli`, `$0.00`) from the cracked substation concrete corner
    pillar into a **massive recent explosion crater** (`radius = 500 px`, mouth diameter `1000 px`,
    `depth = 500 px` down to `wy = 1389.0`) with shattered broken-earth rims, scorched inner bowl,
    and dark fractured rock/rebar underground cross-section.
  - Smooth walkable crater bowl `floor_profile` (`walkable: true` knots) allowing walking, jumping,
    and flying smoothly down into and back out of the `500 px` deep crater in both directions while
    blocking projectiles/LOS through the earth rims & walls.
  - Continues rightward (`wx = 4610..5160`) across war-torn post-battle urban devastation (shattered
    buildings, toppled poles, blown-out Kaisa dome skyline) to the pending right-edge portal
    **`Thị trấn Kaisa`** (`pending_next_map = true`).
- 3 Live 1-Draw-Call Environmental FX Layers running simultaneously at 60 FPS:
  1) `AmbientRainLayer`: Light drizzling rain across full `5400 px` (`204` drops + `68` splashes)
     conforming dynamically to the `500 px` crater floor profile (zero mid-air floating splashes).
  2) `AmbientElectricArcLayer`: 6 Codex CLI high-voltage electric arc sprites firing across 10
     substation insulator/transformer/tower/switchgear anchor points.
  3) `AmbientSmokeLayer`: 6 Codex CLI cel-shaded light ash-gray post-explosion smoke wisps
     (`fx/crater_smoke_atlas.png`, 0 magenta pockets/spill) rising gently (`14` plumes) from the
     blast crater floor, scorched walls, and war-torn Kaisa ruins.
- Connected 2-way LIVE with `Bãi rác phía tây` (`west_junkyard` upper-right @ `y = 940.0`) on the left,
  and pending `Thị trấn Kaisa` on the right. Combat map (`peaceful_zone = false`, `monsters_enabled = false`,
  `20` zones x `20` players/zone + `idle_zone_hibernation = true`).
"""
from __future__ import annotations

import hashlib
import json
import re
import shutil
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "power_substation"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DIR = ROOT / "work" / "power_substation_demo"

SRC_PANEL_L = SOURCE_DIR / "power_substation_panel_left_codex.png"
SRC_PANEL_R = SOURCE_DIR / "power_substation_panel_right_codex.png"
SRC_PANEL_CRATER = SOURCE_DIR / "power_substation_crater_kaisa_codex.png"
SRC_FENCES = SOURCE_DIR / "power_substation_broken_fences_codex.png"
SRC_ARCS = SOURCE_DIR / "power_substation_electric_arcs_codex.png"
SRC_SMOKE = SOURCE_DIR / "power_substation_crater_smoke_codex.png"

ALLEY_DUST_SRC = ROOT / "assets" / "maps" / "city_back_alley" / "fx" / "ground_dust.png"

# Extended dimensions: original 3600 + 1800 (+1/2 width) = 5400 px wide; height extended to 1900 px for 500px crater depth
MAP_LEFT_X = -240
MAP_RIGHT_X = 5160
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1690
EXT_W = MAP_RIGHT_X - MAP_LEFT_X  # 5400
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y  # 1900
BASE_SUB_W = 3600
BASE_SUB_H = 1350

TILE_PX = 32
GROUND_Y = 889.0
CRATER_DEPTH_PX = 500.0
CRATER_FLOOR_Y = GROUND_Y + CRATER_DEPTH_PX  # 1389.0
CRATER_CENTER_X = 4060.0
CRATER_RADIUS_PX = 500.0

# Exact pixel-measured walkable crater bowl contour from coord_grid_crater_kaisa.png:
# Flat road (-240..3520 @ 889) -> smooth walkable 500px-radius, 500px-deep explosion crater (3520..4610, floor 1389) -> flat Kaisa ruins road (4610..5160 @ 889)
FLOOR_PROFILE: list[dict[str, Any]] = [
    {"x": float(MAP_LEFT_X), "y": GROUND_Y},
    {"x": 3520.0, "y": GROUND_Y, "walkable": True},
    {"x": 3565.0, "y": 912.0, "walkable": True},
    {"x": 3610.0, "y": 968.0, "walkable": True},
    {"x": 3660.0, "y": 1058.0, "walkable": True},
    {"x": 3710.0, "y": 1152.0, "walkable": True},
    {"x": 3765.0, "y": 1236.0, "walkable": True},
    {"x": 3825.0, "y": 1304.0, "walkable": True},
    {"x": 3890.0, "y": 1354.0, "walkable": True},
    {"x": 3965.0, "y": 1382.0, "walkable": True},
    {"x": 4020.0, "y": CRATER_FLOOR_Y, "walkable": True},
    {"x": 4100.0, "y": CRATER_FLOOR_Y, "walkable": True},
    {"x": 4165.0, "y": 1382.0, "walkable": True},
    {"x": 4235.0, "y": 1354.0, "walkable": True},
    {"x": 4300.0, "y": 1304.0, "walkable": True},
    {"x": 4360.0, "y": 1236.0, "walkable": True},
    {"x": 4415.0, "y": 1152.0, "walkable": True},
    {"x": 4470.0, "y": 1058.0, "walkable": True},
    {"x": 4525.0, "y": 968.0, "walkable": True},
    {"x": 4570.0, "y": 912.0, "walkable": True},
    {"x": 4610.0, "y": GROUND_Y, "walkable": True},
    {"x": float(MAP_RIGHT_X), "y": GROUND_Y},
]

# 5 Variable-size SOLID 4-way broken-fence obstacle tiles on the substation gravel road (preserved 100%)
BROKEN_FENCE_OBSTACLES: list[dict[str, Any]] = [
    {
        "id": "fence_obs_1_low",
        "piece_id": "fence_low_short",
        "x": 260.0,
        "y": GROUND_Y - 52.0,
        "w": 176.0,
        "draw_w": 176.0,
        "draw_h": 68.0,
        "thickness_px": 52.0,
        "one_way": False,
        "solid_inset_left_px": 14.0,
        "solid_inset_right_px": 14.0,
        "flip_x": False,
    },
    {
        "id": "fence_obs_2_bent",
        "piece_id": "fence_mid_bent",
        "x": 840.0,
        "y": GROUND_Y - 74.0,
        "w": 212.0,
        "draw_w": 212.0,
        "draw_h": 94.0,
        "thickness_px": 74.0,
        "one_way": False,
        "solid_inset_left_px": 18.0,
        "solid_inset_right_px": 18.0,
        "flip_x": False,
    },
    {
        "id": "fence_obs_3_tall",
        "piece_id": "fence_tall_narrow",
        "x": 1520.0,
        "y": GROUND_Y - 84.0,
        "w": 108.0,
        "draw_w": 108.0,
        "draw_h": 106.0,
        "thickness_px": 84.0,
        "one_way": False,
        "solid_inset_left_px": 10.0,
        "solid_inset_right_px": 16.0,
        "flip_x": False,
    },
    {
        "id": "fence_obs_4_wide",
        "piece_id": "fence_wide_rubble",
        "x": 2130.0,
        "y": GROUND_Y - 66.0,
        "w": 274.0,
        "draw_w": 274.0,
        "draw_h": 88.0,
        "thickness_px": 66.0,
        "one_way": False,
        "solid_inset_left_px": 18.0,
        "solid_inset_right_px": 18.0,
        "flip_x": False,
    },
    {
        "id": "fence_obs_5_mid_flip",
        "piece_id": "fence_mid_bent",
        "x": 2780.0,
        "y": GROUND_Y - 62.0,
        "w": 188.0,
        "draw_w": 188.0,
        "draw_h": 82.0,
        "thickness_px": 62.0,
        "one_way": False,
        "solid_inset_left_px": 16.0,
        "solid_inset_right_px": 16.0,
        "flip_x": True,
    },
]


def _make_beam(
    bid: str,
    x_left: float,
    y_left: float,
    x_right: float,
    y_right: float,
    thickness_px: float,
) -> dict[str, Any]:
    return {
        "id": bid,
        "piece_id": "",
        "render": False,
        "elevated_beam": True,
        "one_way": False,
        "x": float(x_left),
        "y": float(min(y_left, y_right)),
        "y_left": float(y_left),
        "y_right": float(y_right),
        "w": float(x_right - x_left),
        "thickness_px": float(thickness_px),
        "solid_inset_left_px": 0.0,
        "solid_inset_right_px": 0.0,
    }


# 15 Exact zero-excess sloped 2-sided solid elevated beams/rooftops:
# - 9 segments matching Owner's 5 orange-circled substation high girders (image.png & image copy.png):
#   Bay 1 Gantry, Tower 1 Cross-arm, Bay 2 Gantry, Main Gantry (+ right connecting arm), Tower 3 Cross-arm
# - 6 segments matching the 4 ruined Kaisa extension rooftops/terraces (wx=3370..5155)
ELEVATED_SOLID_BEAMS: list[dict[str, Any]] = [
    # 1. Bay 1 Gantry (image.png orange #1)
    _make_beam("beam_bay1_left", 55.0, 156.0, 180.0, 130.0, 30.0),
    _make_beam("beam_bay1_main", 180.0, 130.0, 535.0, 202.0, 30.0),
    # 2. Tower 1 Cross-arm (image.png orange #2)
    _make_beam("beam_tower1_arm", 675.0, 44.0, 1013.0, 180.0, 26.0),
    # 3. Bay 2 Gantry (image.png orange #3 / image copy.png orange #1)
    _make_beam("beam_bay2_left", 1035.0, 252.0, 1125.0, 244.0, 28.0),
    _make_beam("beam_bay2_main", 1125.0, 244.0, 1352.0, 290.0, 28.0),
    # 4. Main Gantry + Right Arm (image.png orange #4 / image copy.png orange #2)
    _make_beam("beam_main_left", 1820.0, 130.0, 1925.0, 96.0, 38.0),
    _make_beam("beam_main_center", 1925.0, 96.0, 2410.0, 156.0, 38.0),
    _make_beam("beam_main_right", 2410.0, 164.0, 2672.0, 200.0, 34.0),
    # 5. Tower 3 Cross-arm (image copy.png orange #3)
    _make_beam("beam_tower3_arm", 2748.0, 22.0, 3038.0, 172.0, 24.0),
    # 6. Kaisa War-Torn Extension Elevated Rooftops / Terraces (pixel-exact zero-excess)
    _make_beam("kaisa_ruin_left_roof_l", 3370.0, 466.0, 3482.0, 434.0, 24.0),
    _make_beam("kaisa_ruin_left_roof_r", 3482.0, 434.0, 3576.0, 464.0, 24.0),
    _make_beam("kaisa_ruin_mid_roof_l", 4035.0, 420.0, 4155.0, 404.0, 24.0),
    _make_beam("kaisa_ruin_mid_roof_r", 4155.0, 404.0, 4235.0, 426.0, 24.0),
    _make_beam("kaisa_dome_terrace_r", 4560.0, 548.0, 4820.0, 560.0, 26.0),
    _make_beam("kaisa_ruin_right_roof", 4965.0, 576.0, 5155.0, 576.0, 26.0),
]

# 10 Exact high-voltage electric arc anchor coordinates on the substation yard (preserved 100%)
ELECTRIC_ARC_EMITTERS: list[dict[str, Any]] = [
    {
        "id": "arc_bay1_insulator",
        "pos": [355.0, 325.0],
        "sprite_ids": ["arc_cable_whip", "arc_star_burst", "arc_horiz_bolt"],
        "scale": 0.92,
        "rot_deg": 0.0,
        "cycle_s": 2.1,
        "burst_s": 0.58,
        "flicker_hz": 18.0,
        "phase": 0.05,
        "glow_radius_px": 68.0,
        "max_alpha": 0.96,
    },
    {
        "id": "arc_bay1_switchgear",
        "pos": [560.0, 605.0],
        "sprite_ids": ["arc_crackle_ring", "arc_star_burst"],
        "scale": 0.56,
        "rot_deg": 0.0,
        "cycle_s": 2.7,
        "burst_s": 0.48,
        "flicker_hz": 20.0,
        "phase": 0.42,
        "glow_radius_px": 46.0,
        "max_alpha": 0.90,
    },
    {
        "id": "arc_tower1_top",
        "pos": [895.0, 65.0],
        "sprite_ids": ["arc_horiz_bolt", "arc_curved_plasma"],
        "scale": 0.84,
        "rot_deg": 18.0,
        "cycle_s": 2.9,
        "burst_s": 0.52,
        "flicker_hz": 16.0,
        "phase": 0.71,
        "glow_radius_px": 58.0,
        "max_alpha": 0.88,
    },
    {
        "id": "arc_bay2_insulator",
        "pos": [1210.0, 410.0],
        "sprite_ids": ["arc_cable_whip", "arc_twin_fork", "arc_star_burst"],
        "scale": 0.88,
        "rot_deg": -6.0,
        "cycle_s": 2.3,
        "burst_s": 0.58,
        "flicker_hz": 19.0,
        "phase": 0.24,
        "glow_radius_px": 64.0,
        "max_alpha": 0.96,
    },
    {
        "id": "arc_tower2_mid",
        "pos": [1650.0, 235.0],
        "sprite_ids": ["arc_horiz_bolt", "arc_crackle_ring"],
        "scale": 0.72,
        "rot_deg": -10.0,
        "cycle_s": 3.0,
        "burst_s": 0.48,
        "flicker_hz": 17.0,
        "phase": 0.58,
        "glow_radius_px": 50.0,
        "max_alpha": 0.86,
    },
    {
        "id": "arc_main_gantry_left",
        "pos": [2070.0, 285.0],
        "sprite_ids": ["arc_twin_fork", "arc_star_burst", "arc_curved_plasma"],
        "scale": 0.96,
        "rot_deg": 4.0,
        "cycle_s": 1.9,
        "burst_s": 0.62,
        "flicker_hz": 18.0,
        "phase": 0.14,
        "glow_radius_px": 72.0,
        "max_alpha": 0.98,
    },
    {
        "id": "arc_main_gantry_right",
        "pos": [2255.0, 315.0],
        "sprite_ids": ["arc_cable_whip", "arc_horiz_bolt", "arc_star_burst"],
        "scale": 0.90,
        "rot_deg": 0.0,
        "cycle_s": 2.4,
        "burst_s": 0.56,
        "flicker_hz": 20.0,
        "phase": 0.63,
        "glow_radius_px": 66.0,
        "max_alpha": 0.95,
    },
    {
        "id": "arc_bay3_transformer",
        "pos": [2500.0, 370.0],
        "sprite_ids": ["arc_curved_plasma", "arc_crackle_ring", "arc_twin_fork"],
        "scale": 0.82,
        "rot_deg": -8.0,
        "cycle_s": 2.2,
        "burst_s": 0.54,
        "flicker_hz": 18.0,
        "phase": 0.86,
        "glow_radius_px": 60.0,
        "max_alpha": 0.92,
    },
    {
        "id": "arc_tower3_top",
        "pos": [2900.0, 110.0],
        "sprite_ids": ["arc_horiz_bolt", "arc_curved_plasma"],
        "scale": 0.88,
        "rot_deg": 24.0,
        "cycle_s": 2.8,
        "burst_s": 0.52,
        "flicker_hz": 16.0,
        "phase": 0.35,
        "glow_radius_px": 58.0,
        "max_alpha": 0.88,
    },
    {
        "id": "arc_right_switchgear",
        "pos": [2955.0, 585.0],
        "sprite_ids": ["arc_star_burst", "arc_crackle_ring"],
        "scale": 0.58,
        "rot_deg": 0.0,
        "cycle_s": 2.5,
        "burst_s": 0.50,
        "flicker_hz": 21.0,
        "phase": 0.09,
        "glow_radius_px": 48.0,
        "max_alpha": 0.92,
    },
]

# 14 Gentle post-explosion smoldering ash-gray smoke plumes rising from the blast crater & Kaisa war-torn ruins
CRATER_SMOKE_PLUMES: list[dict[str, Any]] = [
    # Crater left & inner-left scorched slope wisps
    {
        "id": "crater_smoke_left_wall",
        "sprite_id": "smoke_tall_wisp",
        "origin_pos": [3745.0, 1210.0],
        "rise_height_px": 270.0,
        "drift_x_px": -26.0,
        "duration_s": 5.4,
        "phase": 0.08,
        "scale_start": 0.62,
        "scale_end": 1.18,
        "sway_amp_px": 14.0,
        "sway_freq_hz": 0.38,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.38,
        "max_alpha": 0.44,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_left_floor",
        "sprite_id": "smoke_s_ribbon",
        "origin_pos": [3870.0, 1345.0],
        "rise_height_px": 330.0,
        "drift_x_px": -32.0,
        "duration_s": 6.2,
        "phase": 0.34,
        "scale_start": 0.58,
        "scale_end": 1.24,
        "sway_amp_px": 18.0,
        "sway_freq_hz": 0.32,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.38,
        "max_alpha": 0.46,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_center_1",
        "sprite_id": "smoke_billow_puff",
        "origin_pos": [3990.0, 1384.0],
        "rise_height_px": 360.0,
        "drift_x_px": -28.0,
        "duration_s": 6.8,
        "phase": 0.02,
        "scale_start": 0.56,
        "scale_end": 1.28,
        "sway_amp_px": 16.0,
        "sway_freq_hz": 0.28,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.40,
        "max_alpha": 0.48,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_center_2",
        "sprite_id": "smoke_twin_tendril",
        "origin_pos": [4055.0, 1388.0],
        "rise_height_px": 410.0,
        "drift_x_px": -22.0,
        "duration_s": 5.8,
        "phase": 0.52,
        "scale_start": 0.64,
        "scale_end": 1.32,
        "sway_amp_px": 15.0,
        "sway_freq_hz": 0.34,
        "fade_in_frac": 0.16,
        "fade_out_frac": 0.38,
        "max_alpha": 0.46,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_center_3",
        "sprite_id": "smoke_swirl_puff",
        "origin_pos": [4115.0, 1385.0],
        "rise_height_px": 350.0,
        "drift_x_px": -30.0,
        "duration_s": 6.4,
        "phase": 0.76,
        "scale_start": 0.55,
        "scale_end": 1.25,
        "sway_amp_px": 17.0,
        "sway_freq_hz": 0.30,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.38,
        "max_alpha": 0.45,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_wide_veil_1",
        "sprite_id": "smoke_wide_veil",
        "origin_pos": [4040.0, 1290.0],
        "rise_height_px": 340.0,
        "drift_x_px": -42.0,
        "duration_s": 7.6,
        "phase": 0.21,
        "scale_start": 0.72,
        "scale_end": 1.48,
        "sway_amp_px": 22.0,
        "sway_freq_hz": 0.24,
        "fade_in_frac": 0.20,
        "fade_out_frac": 0.40,
        "max_alpha": 0.36,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_wide_veil_2",
        "sprite_id": "smoke_wide_veil",
        "origin_pos": [4165.0, 1245.0],
        "rise_height_px": 320.0,
        "drift_x_px": -38.0,
        "duration_s": 7.2,
        "phase": 0.69,
        "scale_start": 0.66,
        "scale_end": 1.40,
        "sway_amp_px": 20.0,
        "sway_freq_hz": 0.26,
        "fade_in_frac": 0.20,
        "fade_out_frac": 0.40,
        "max_alpha": 0.34,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_right_floor",
        "sprite_id": "smoke_s_ribbon",
        "origin_pos": [4230.0, 1345.0],
        "rise_height_px": 310.0,
        "drift_x_px": -28.0,
        "duration_s": 6.0,
        "phase": 0.14,
        "scale_start": 0.56,
        "scale_end": 1.20,
        "sway_amp_px": 16.0,
        "sway_freq_hz": 0.33,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.38,
        "max_alpha": 0.44,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_right_wall",
        "sprite_id": "smoke_tall_wisp",
        "origin_pos": [4355.0, 1215.0],
        "rise_height_px": 275.0,
        "drift_x_px": -24.0,
        "duration_s": 5.2,
        "phase": 0.45,
        "scale_start": 0.60,
        "scale_end": 1.16,
        "sway_amp_px": 14.0,
        "sway_freq_hz": 0.36,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.38,
        "max_alpha": 0.42,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_back_rim_l",
        "sprite_id": "smoke_twin_tendril",
        "origin_pos": [3895.0, 1110.0],
        "rise_height_px": 280.0,
        "drift_x_px": -30.0,
        "duration_s": 6.6,
        "phase": 0.87,
        "scale_start": 0.54,
        "scale_end": 1.15,
        "sway_amp_px": 15.0,
        "sway_freq_hz": 0.30,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.40,
        "max_alpha": 0.36,
        "flip_x": False,
    },
    {
        "id": "crater_smoke_back_rim_r",
        "sprite_id": "smoke_swirl_puff",
        "origin_pos": [4275.0, 1085.0],
        "rise_height_px": 260.0,
        "drift_x_px": -28.0,
        "duration_s": 6.1,
        "phase": 0.59,
        "scale_start": 0.52,
        "scale_end": 1.12,
        "sway_amp_px": 14.0,
        "sway_freq_hz": 0.31,
        "fade_in_frac": 0.18,
        "fade_out_frac": 0.40,
        "max_alpha": 0.36,
        "flip_x": False,
    },
    # Subtle lingering battle-smoke wisps drifting from the war-torn ruins toward Thị trấn Kaisa
    {
        "id": "kaisa_ruins_smoke_1",
        "sprite_id": "smoke_tall_wisp",
        "origin_pos": [4685.0, 815.0],
        "rise_height_px": 240.0,
        "drift_x_px": -26.0,
        "duration_s": 6.5,
        "phase": 0.27,
        "scale_start": 0.52,
        "scale_end": 1.08,
        "sway_amp_px": 13.0,
        "sway_freq_hz": 0.32,
        "fade_in_frac": 0.20,
        "fade_out_frac": 0.40,
        "max_alpha": 0.34,
        "flip_x": False,
    },
    {
        "id": "kaisa_ruins_smoke_2",
        "sprite_id": "smoke_billow_puff",
        "origin_pos": [4880.0, 760.0],
        "rise_height_px": 280.0,
        "drift_x_px": -34.0,
        "duration_s": 7.4,
        "phase": 0.62,
        "scale_start": 0.58,
        "scale_end": 1.24,
        "sway_amp_px": 16.0,
        "sway_freq_hz": 0.25,
        "fade_in_frac": 0.20,
        "fade_out_frac": 0.40,
        "max_alpha": 0.32,
        "flip_x": False,
    },
    {
        "id": "kaisa_ruins_smoke_3",
        "sprite_id": "smoke_s_ribbon",
        "origin_pos": [5045.0, 800.0],
        "rise_height_px": 250.0,
        "drift_x_px": -28.0,
        "duration_s": 6.8,
        "phase": 0.91,
        "scale_start": 0.50,
        "scale_end": 1.08,
        "sway_amp_px": 14.0,
        "sway_freq_hz": 0.29,
        "fade_in_frac": 0.20,
        "fade_out_frac": 0.40,
        "max_alpha": 0.32,
        "flip_x": False,
    },
]


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def sync_sources() -> None:
    ensure_gdignore(SOURCE_DIR)
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)
    pairs = [
        (WORK_DIR / "gen_panel_left" / "generated.png", SRC_PANEL_L),
        (WORK_DIR / "gen_panel_right" / "generated.png", SRC_PANEL_R),
        (WORK_DIR / "gen_panel_crater_kaisa" / "generated.png", SRC_PANEL_CRATER),
        (WORK_DIR / "gen_broken_fences" / "generated.png", SRC_FENCES),
        (WORK_DIR / "gen_electric_arcs" / "generated.png", SRC_ARCS),
        (WORK_DIR / "gen_crater_smoke" / "generated.png", SRC_SMOKE),
    ]
    for src, dst in pairs:
        if src.is_file() and (not dst.is_file() or sha256_file(src) != sha256_file(dst)):
            shutil.copy2(src, dst)
    for req in (SRC_PANEL_L, SRC_PANEL_R, SRC_PANEL_CRATER, SRC_FENCES, SRC_ARCS, SRC_SMOKE, ALLEY_DUST_SRC):
        if not req.is_file():
            raise FileNotFoundError(f"Missing required source asset: {req}")


def dp_min_cut_blend(left_u8: np.ndarray, right_u8: np.ndarray, feather_px: int = 16) -> tuple[np.ndarray, np.ndarray]:
    """Compute minimum-energy vertical seam across overlapping [H, W, 3] bands & smoothly feather."""
    H, W, _ = left_u8.shape
    cost = np.mean(np.abs(left_u8.astype(np.float32) - right_u8.astype(np.float32)), axis=2)
    xs = np.linspace(-1.0, 1.0, W, dtype=np.float32)
    cost += (xs[None, :] ** 2) * 3.5

    dp = np.zeros((H, W), dtype=np.float32)
    ptr = np.zeros((H, W), dtype=np.int16)
    dp[0] = cost[0]
    for y in range(1, H):
        prev = dp[y - 1]
        best = prev.copy()
        p_col = np.arange(W, dtype=np.int16)
        lc = prev[:-1] + 1.5
        bl = lc < best[1:]
        best[1:][bl] = lc[bl]
        p_col[1:][bl] = np.arange(W - 1, dtype=np.int16)[bl]
        rc = prev[1:] + 1.5
        br = rc < best[:-1]
        best[:-1][br] = rc[br]
        p_col[:-1][br] = np.arange(1, W, dtype=np.int16)[br]
        dp[y] = cost[y] + best
        ptr[y] = p_col

    seam = np.zeros(H, dtype=np.int32)
    seam[H - 1] = int(np.argmin(dp[H - 1]))
    for y in range(H - 2, -1, -1):
        seam[y] = int(ptr[y + 1, seam[y + 1]])

    grid_x = np.arange(W, dtype=np.float32)[None, :]
    s_x = seam[:, None].astype(np.float32)
    half_f = max(1.0, float(feather_px) * 0.5)
    t = np.clip((grid_x - (s_x - half_f)) / (2.0 * half_f), 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    blended = left_u8.astype(np.float32) * (1.0 - t[..., None]) + right_u8.astype(np.float32) * t[..., None]
    return np.clip(np.round(blended), 0, 255).astype(np.uint8), seam


def build_base_substation_3600x1350() -> tuple[np.ndarray, dict[str, Any]]:
    """Stitch the 2 1536x1024 Codex CLI substation panels across exact 342px overlap -> 3600x1350."""
    pl = np.array(Image.open(SRC_PANEL_L).convert("RGB"), dtype=np.uint8)
    pr = np.array(Image.open(SRC_PANEL_R).convert("RGB"), dtype=np.uint8)
    _, W, _ = pl.shape
    ov = 342

    blend, seam = dp_min_cut_blend(pl[:, W - ov :, :], pr[:, :ov, :], feather_px=14)
    full_native = np.concatenate([pl[:, : W - ov, :], blend, pr[:, ov:, :]], axis=1)

    seam_col = (W - ov) + int(np.median(seam))
    mae_col = float(np.abs(full_native[:, seam_col].astype(np.float32) - full_native[:, seam_col - 1].astype(np.float32)).mean())

    pano = np.array(
        Image.fromarray(full_native, mode="RGB").resize((BASE_SUB_W, BASE_SUB_H), Image.Resampling.LANCZOS),
        dtype=np.uint8,
    )
    return pano, {"overlap_px": ov, "seam_col_diff_mae": round(mae_col, 3)}


def build_panorama_5400x1900() -> tuple[Image.Image, dict[str, Any]]:
    """Compose seamless 5400x1900 panorama:
    - [0..3480, 0..1350]: original substation panels stitched 1:1
    - DP min-cut across [3150..3480, 0..1350] directly into continuous crater/Kaisa panel (ZERO line at x=3600!)
    - [3480..5400, 0..1900]: continuous blasted concrete corner pillar, 500px-radius x 500px-deep explosion
      crater, and war-torn Kaisa Town devastation approach
    - [0..3600, 1350..1900]: seamless fractured dark earth/rock subsoil strata tiled leftward with DP min-cut
    """
    old_pano, base_qa = build_base_substation_3600x1350()
    gen_arr = np.array(Image.open(SRC_PANEL_CRATER).convert("RGB"), dtype=np.uint8)
    # Exact verified dy=+1 alignment with ref_crater_kaisa_guide.png before 2850x1900 resize
    gen_aligned = np.vstack([gen_arr[1:, :, :], gen_arr[-1:, :, :]])
    gen_big = np.array(
        Image.fromarray(gen_aligned, mode="RGB").resize((2850, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.uint8,
    )

    # Subtle color harmonization matched to right substation overlap (ix=2750..3450)
    ref_ov = old_pano[50:1300, 2750:3450].astype(np.float32)
    gen_ov = gen_big[50:1300, 200:900].astype(np.float32)
    gain = np.clip((ref_ov.mean(axis=(0, 1)) + 8.0) / (gen_ov.mean(axis=(0, 1)) + 8.0), 0.94, 1.07)
    gen_corr = np.clip(np.round(gen_big.astype(np.float32) * gain[None, None, :]), 0, 255).astype(np.uint8)

    canvas = np.zeros((EXT_H, EXT_W, 3), dtype=np.uint8)
    # 1) Base substation [0..3480, 0..1350]
    ov_x0, ov_x1 = 3150, 3480
    canvas[0:BASE_SUB_H, 0:ov_x1] = old_pano[:, 0:ov_x1]
    # 2) Continuous crater+Kaisa panel starting directly from ov_x1=3480 through 5400 (0 discontinuity at 3600!)
    canvas[0:EXT_H, ov_x1:EXT_W] = gen_corr[:, ov_x1 - 2550 :]
    # 3) DP min-cut across [3150..3480] (just left of the blasted concrete pillar) with smooth 20px feather
    blend_v, seam_v = dp_min_cut_blend(
        old_pano[:, ov_x0:ov_x1],
        gen_corr[0:BASE_SUB_H, ov_x0 - 2550 : ov_x1 - 2550],
        feather_px=20,
    )
    canvas[0:BASE_SUB_H, ov_x0:ov_x1] = blend_v
    seam_col = ov_x0 + int(np.median(seam_v))
    mae_col = float(
        np.abs(canvas[0:BASE_SUB_H, seam_col].astype(np.float32) - canvas[0:BASE_SUB_H, seam_col - 1].astype(np.float32)).mean()
    )

    # 4) Seamless fractured underground subsoil below iy=1350 for ix=0..ov_x1 (3480)
    sub_tile = gen_corr[1280:EXT_H, 0:1050]  # 620x1050 (70px vertical feather overlap above iy=1350)
    sub_strip = np.zeros((620, ov_x1, 3), dtype=np.uint8)
    # Rightmost strip ix=[2550..3480] comes directly from gen_corr[:, 0..930] so exact 0-seam join at ov_x1=3480!
    sub_strip[:, 2550:ov_x1] = sub_tile[:, 0 : ov_x1 - 2550]
    tile_a = sub_tile[:, ::-1, :]
    tile_b = sub_tile.copy()
    cur_left = 2550
    flip_idx = 0
    while cur_left > 0:
        src = tile_a if (flip_idx % 2 == 0) else tile_b
        ov = 220
        new_left = max(0, cur_left - (1050 - ov))
        needed_w = cur_left - new_left
        src_slice = src[:, 1050 - (needed_w + ov) :]
        b_ov, _ = dp_min_cut_blend(src_slice[:, needed_w:], sub_strip[:, cur_left : cur_left + ov], feather_px=24)
        sub_strip[:, new_left:cur_left] = src_slice[:, :needed_w]
        sub_strip[:, cur_left : cur_left + ov] = b_ov
        cur_left = new_left
        flip_idx += 1

    canvas[BASE_SUB_H:EXT_H, 0:ov_x1] = sub_strip[70:, :]
    # Smooth 60px vertical feather across iy=[1290..1350] so zero horizontal line between gravel & subsoil
    f_rows = 60
    t_v = np.linspace(0.0, 1.0, f_rows, dtype=np.float32)[:, None, None]
    t_v = t_v * t_v * (3.0 - 2.0 * t_v)
    top_part = canvas[BASE_SUB_H - f_rows : BASE_SUB_H, 0:ov_x1].astype(np.float32)
    bot_part = sub_strip[70 - f_rows : 70, 0:ov_x1].astype(np.float32)
    canvas[BASE_SUB_H - f_rows : BASE_SUB_H, 0:ov_x1] = np.clip(
        np.round(top_part * (1.0 - t_v) + bot_part * t_v), 0, 255
    ).astype(np.uint8)

    if WORK_DIR.is_dir():
        Image.fromarray(canvas[:, 3000:3800], mode="RGB").save(WORK_DIR / "seam_zoom_crater_check.png")

    return Image.fromarray(canvas, mode="RGB"), {
        "final_size": [EXT_W, EXT_H],
        "base_substation_qa": base_qa,
        "crater_seam_ix": seam_col,
        "crater_seam_col_diff_mae": round(mae_col, 3),
        "color_gain": [round(float(x), 4) for x in gain],
    }


def key_magenta_2stage(rgb_crop: np.ndarray) -> tuple[np.ndarray, dict[str, Any]]:
    """Strict 2-stage chroma-key on flat #FF00FF punching 100% enclosed pockets & despilling outer rim."""
    arr = rgb_crop.astype(np.float32)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mag_ex = np.minimum(r, b) - g
    bg_strict = (mag_ex >= 34.0) & (r >= 100.0) & (b >= 100.0) & (g <= 155.0)

    bg_mask = bg_strict.copy()
    ring1 = ndimage.binary_dilation(bg_mask, iterations=1) & (~bg_mask)
    fringe_drop = ring1 & (mag_ex >= 20.0) & (r >= 82.0) & (b >= 82.0)
    bg_mask |= fringe_drop

    fg = ~bg_mask
    lbl, n = ndimage.label(fg)
    if n > 0:
        counts = np.bincount(lbl.ravel())
        tiny = counts < 12
        tiny[0] = False
        fg[tiny[lbl]] = False
        bg_mask = ~fg

    out_rgb = rgb_crop.copy().astype(np.float32)
    spill_mask = fg & (mag_ex > 5.0)
    if np.any(spill_mask):
        gv = out_rgb[..., 1]
        excess = np.maximum(0.0, np.minimum(out_rgb[..., 0], out_rgb[..., 2]) - (gv + 3.0))
        out_rgb[..., 0] = np.where(spill_mask, np.maximum(0.0, out_rgb[..., 0] - excess), out_rgb[..., 0])
        out_rgb[..., 2] = np.where(spill_mask, np.maximum(0.0, out_rgb[..., 2] - excess), out_rgb[..., 2])

    H, W = fg.shape
    rgba = np.zeros((H, W, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.where(fg, 255, 0).astype(np.uint8)

    rem_fg = rgba[..., 3] > 0
    rem_mag = np.minimum(rgba[..., 0].astype(np.float32), rgba[..., 2].astype(np.float32)) - rgba[..., 1].astype(np.float32)
    rem_pockets = int(np.sum(rem_fg & (rem_mag >= 34.0)))
    outer_ring = ndimage.binary_dilation(~rem_fg, iterations=1) & rem_fg
    spill_cnt = int(np.sum(outer_ring & (rem_mag > 18.0)))
    return rgba, {
        "enclosed_key_pockets": rem_pockets,
        "outer_ring_spill_fraction": round(spill_cnt / max(1, int(np.sum(outer_ring))), 5),
    }


def premul_resize_smooth_alpha(rgba: np.ndarray, target_wh: tuple[int, int]) -> np.ndarray:
    """Premultiplied LANCZOS resize keeping clean smooth edges for FX / linear_mipmap atlases."""
    tw, th = target_wh
    a = rgba[..., 3:4].astype(np.float32) / 255.0
    rgb_pm = rgba[..., :3].astype(np.float32) * a
    pm_img = Image.fromarray(np.clip(np.round(rgb_pm), 0, 255).astype(np.uint8), mode="RGB").resize(
        (tw, th), Image.Resampling.LANCZOS
    )
    a_img = Image.fromarray(rgba[..., 3], mode="L").resize((tw, th), Image.Resampling.LANCZOS)
    pm_arr = np.array(pm_img, dtype=np.float32)
    a_arr = np.array(a_img, dtype=np.float32) / 255.0
    unpm = np.where(a_arr[..., None] > 0.04, pm_arr / np.maximum(a_arr[..., None], 0.04), 0.0)
    out = np.zeros((th, tw, 4), dtype=np.uint8)
    out[..., :3] = np.clip(np.round(unpm), 0, 255).astype(np.uint8)
    out[..., 3] = np.where(a_arr >= 0.06, np.clip(np.round(a_arr * 255.0), 0, 255), 0).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def build_broken_fences_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """Key all 4 variable-size broken fence obstacles -> 1 linear_mipmap atlas (1024x256)."""
    arr = np.array(Image.open(SRC_FENCES).convert("RGB"), dtype=np.uint8)

    specs = [
        ("fence_low_short", (55, 224, 636, 418), (220, 84), 10.0),
        ("fence_mid_bent", (706, 86, 1454, 418), (256, 114), 14.0),
        ("fence_tall_narrow", (68, 498, 488, 916), (132, 130), 16.0),
        ("fence_wide_rubble", (538, 596, 1498, 916), (320, 104), 16.0),
    ]

    atlas_w, atlas_h = 1024, 256
    atlas = np.zeros((atlas_h, atlas_w, 4), dtype=np.uint8)
    pieces_cfg: dict[str, dict[str, Any]] = {}
    qa_report: dict[str, Any] = {}

    pad = 12
    cx, cy = pad, pad
    row_h = 0
    for name, (x0, y0, x1, y1), (tw, th), surf_off in specs:
        crop = arr[y0:y1, x0:x1]
        rgba, qa = key_magenta_2stage(crop)
        fg = rgba[..., 3] > 0
        xs = np.where(fg.any(axis=0))[0]
        ys = np.where(fg.any(axis=1))[0]
        trimmed = rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1]
        scaled = premul_resize_smooth_alpha(trimmed, (tw, th))
        if cx + tw + pad > atlas_w:
            cx = pad
            cy += row_h + pad
            row_h = 0
        atlas[cy : cy + th, cx : cx + tw] = scaled
        pieces_cfg[name] = {"rect_px": [cx, cy, tw, th], "surface_offset_y": surf_off}
        qa_report[name] = {"size": [tw, th], **qa}
        cx += tw + pad
        row_h = max(row_h, th)

    out_path = TILES_DIR / "broken_fence_obstacles_atlas.png"
    Image.fromarray(atlas, mode="RGBA").save(out_path)

    sheet_cfg = {
        "mode": "modular_9slice_1x",
        "texture_filter": "linear_mipmap",
        "path": "assets/maps/power_substation/tiles/broken_fence_obstacles_atlas.png",
        "res_path": "res://assets/maps/power_substation/tiles/broken_fence_obstacles_atlas.png",
        "web_path": "/assets/maps/power_substation/tiles/broken_fence_obstacles_atlas.png",
        "sha256": sha256_file(out_path),
        "image_size_px": [atlas_w, atlas_h],
        "scale": 1.0,
        "z_index": -12,
        "alpha_hardness_pct": 98.5,
        "pieces": pieces_cfg,
    }
    return sheet_cfg, qa_report


def extract_electric_luminance_alpha(rgb_crop: np.ndarray) -> np.ndarray:
    """Extract razor-clean glowing cyan-white electric arc RGBA from pure #000000 black background."""
    f = rgb_crop.astype(np.float32)
    max_c = np.max(f, axis=2)
    alpha_f = np.clip((max_c - 14.0) / 96.0, 0.0, 1.0)
    alpha_f = np.power(alpha_f, 0.72)
    safe_a = np.maximum(alpha_f[..., None], 0.08)
    rgb_bright = np.where(alpha_f[..., None] > 0.02, np.clip(f / safe_a, 0.0, 255.0), 0.0)
    out = np.zeros((rgb_crop.shape[0], rgb_crop.shape[1], 4), dtype=np.uint8)
    out[..., :3] = np.clip(np.round(rgb_bright), 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(np.round(alpha_f * 255.0), 0, 255).astype(np.uint8)
    out[out[..., 3] < 8, :] = 0
    return out


def build_electric_arcs_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """Extract all 6 Codex CLI high-voltage electric arc sprites -> 1 Nearest PNG atlas (1024x512)."""
    arr = np.array(Image.open(SRC_ARCS).convert("RGB"), dtype=np.uint8)

    specs = [
        ("arc_horiz_bolt", (0, 82, 510, 392), 216),
        ("arc_curved_plasma", (502, 58, 1032, 396), 216),
        ("arc_star_burst", (1050, 4, 1536, 452), 204),
        ("arc_cable_whip", (86, 500, 384, 1018), 132),
        ("arc_twin_fork", (524, 510, 1004, 982), 196),
        ("arc_crackle_ring", (1046, 520, 1514, 948), 184),
    ]

    atlas_w, atlas_h = 1024, 512
    atlas = np.zeros((atlas_h, atlas_w, 4), dtype=np.uint8)
    sprites_cfg: dict[str, list[int]] = {}
    qa_report: dict[str, Any] = {}

    pad = 10
    cx, cy = pad, pad
    row_h = 0
    for name, (x0, y0, x1, y1), target_w in specs:
        crop = arr[y0:y1, x0:x1]
        rgba = extract_electric_luminance_alpha(crop)
        fg = rgba[..., 3] >= 16
        xs = np.where(fg.any(axis=0))[0]
        ys = np.where(fg.any(axis=1))[0]
        trimmed = rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1]
        th = max(24, int(round(trimmed.shape[0] * (target_w / float(trimmed.shape[1])))))
        scaled = premul_resize_smooth_alpha(trimmed, (target_w, th))
        if cx + target_w + pad > atlas_w:
            cx = pad
            cy += row_h + pad
            row_h = 0
        atlas[cy : cy + th, cx : cx + target_w] = scaled
        sprites_cfg[name] = [cx, cy, target_w, th]
        qa_report[name] = {"size": [target_w, th], "nonzero_px": int(np.sum(scaled[..., 3] > 0))}
        cx += target_w + pad
        row_h = max(row_h, th)

    out_path = FX_DIR / "electric_arcs_atlas.png"
    Image.fromarray(atlas, mode="RGBA").save(out_path)

    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/power_substation/fx/electric_arcs_atlas.png",
        "atlas_res_path": "res://assets/maps/power_substation/fx/electric_arcs_atlas.png",
        "atlas_web_path": "/assets/maps/power_substation/fx/electric_arcs_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "texture_filter": "nearest",
        "z_index": -13,
        "sprites": sprites_cfg,
        "emitters": ELECTRIC_ARC_EMITTERS,
    }
    return cfg, qa_report


def key_smoke_magenta_clean(rgb_crop: np.ndarray) -> tuple[np.ndarray, dict[str, Any]]:
    """Key cel-shaded neutral ash-gray smoke cleanly on flat #FF00FF with 0 magenta pockets/spill."""
    arr = rgb_crop.astype(np.float32)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mag_ex = np.minimum(r, b) - g

    # Pure magenta bg has mag_ex ~ 255; ash-gray smoke has mag_ex ~ 0..6
    # Use soft alpha matte only across narrow anti-aliased edge (mag_ex 22..165), hard 0 outside & 255 inside!
    alpha_f = np.clip((155.0 - mag_ex) / 130.0, 0.0, 1.0)
    alpha_f = np.where(mag_ex <= 22.0, 1.0, alpha_f)
    alpha_f = np.where((mag_ex >= 155.0) & (r >= 140.0) & (b >= 140.0) & (g <= 115.0), 0.0, alpha_f)

    # Neutralize ANY residual magenta fringe in translucent edge pixels into cool ash-gray (r,g,b -> balanced slate)
    out_rgb = arr.copy()
    spill = (alpha_f > 0.0) & (mag_ex > 4.0)
    if np.any(spill):
        # For neutral ash-gray smoke, green channel is uncontaminated by #FF00FF!
        # Clamp R and B toward G + subtle cool slate tint (R ~ G-3, B ~ G+6)
        gv = out_rgb[..., 1]
        out_rgb[..., 0] = np.where(spill, np.minimum(out_rgb[..., 0], gv + 2.0), out_rgb[..., 0])
        out_rgb[..., 2] = np.where(spill, np.minimum(out_rgb[..., 2], gv + 9.0), out_rgb[..., 2])

    rgba = np.zeros((rgb_crop.shape[0], rgb_crop.shape[1], 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(np.round(alpha_f * 255.0), 0, 255).astype(np.uint8)
    rgba[rgba[..., 3] < 10, :] = 0

    rem_fg = rgba[..., 3] > 20
    rem_mag = np.minimum(rgba[..., 0].astype(np.float32), rgba[..., 2].astype(np.float32)) - rgba[..., 1].astype(np.float32)
    rem_pockets = int(np.sum(rem_fg & (rem_mag >= 28.0)))
    outer_ring = ndimage.binary_dilation(~rem_fg, iterations=1) & rem_fg
    spill_cnt = int(np.sum(outer_ring & (rem_mag > 14.0)))
    return rgba, {
        "enclosed_key_pockets": rem_pockets,
        "outer_ring_spill_fraction": round(spill_cnt / max(1, int(np.sum(outer_ring))), 5),
    }


def build_crater_smoke_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """Key all 6 post-explosion ash-gray smoke sprites -> 1 PNG atlas (768x384)."""
    arr = np.array(Image.open(SRC_SMOKE).convert("RGB"), dtype=np.uint8)

    # Exact non-overlapping cells verified against gap analysis (row split y=530, r1c0/r1c1 split x=450)
    # Note: r0c0 trimmed at y1=462 to cleanly drop the tiny ground-crack artifact at bottom of wisp #1!
    specs = [
        ("smoke_tall_wisp", (150, 16, 400, 462), 64),
        ("smoke_s_ribbon", (540, 16, 1020, 500), 146),
        ("smoke_billow_puff", (1060, 16, 1510, 500), 152),
        ("smoke_twin_tendril", (80, 530, 450, 1000), 120),
        ("smoke_wide_veil", (450, 530, 1060, 1000), 210),
        ("smoke_swirl_puff", (1080, 530, 1500, 1000), 130),
    ]

    atlas_w, atlas_h = 768, 512
    atlas = np.zeros((atlas_h, atlas_w, 4), dtype=np.uint8)
    sprites_cfg: dict[str, list[int]] = {}
    qa_report: dict[str, Any] = {}

    pad = 12
    cx, cy = pad, pad
    row_h = 0
    for name, (x0, y0, x1, y1), target_w in specs:
        crop = arr[y0:y1, x0:x1]
        rgba, qa = key_smoke_magenta_clean(crop)
        fg = rgba[..., 3] >= 16
        xs = np.where(fg.any(axis=0))[0]
        ys = np.where(fg.any(axis=1))[0]
        trimmed = rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1]
        th = max(32, int(round(trimmed.shape[0] * (target_w / float(trimmed.shape[1])))))
        scaled = premul_resize_smooth_alpha(trimmed, (target_w, th))
        if cx + target_w + pad > atlas_w:
            cx = pad
            cy += row_h + pad
            row_h = 0
        atlas[cy : cy + th, cx : cx + target_w] = scaled
        sprites_cfg[name] = [cx, cy, target_w, th]
        qa_report[name] = {"size": [target_w, th], **qa}
        cx += target_w + pad
        row_h = max(row_h, th)

    out_path = FX_DIR / "crater_smoke_atlas.png"
    Image.fromarray(atlas, mode="RGBA").save(out_path)

    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/power_substation/fx/crater_smoke_atlas.png",
        "atlas_res_path": "res://assets/maps/power_substation/fx/crater_smoke_atlas.png",
        "atlas_web_path": "/assets/maps/power_substation/fx/crater_smoke_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "texture_filter": "nearest",
        "z_index": -11,
        "sprites": sprites_cfg,
        "plumes": CRATER_SMOKE_PLUMES,
    }
    return cfg, qa_report


def build_ambient_rain_cfg() -> dict[str, Any]:
    """Configure ONE uniform map-wide light drizzling rain layer across full 5400x1900 (constant-period tiled)."""
    return {
        "enabled": True,
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "top_y": float(MAP_TOP_Y),
        "base_ground_y": GROUND_Y,
        "ground_y_min": 832.0,
        "ground_y_max": 1110.0,
        "wind_dx_per_s": -96.0,
        "fall_dy_per_s": 700.0,
        "streak_len_px": 26.0,
        "drop_count": 204,
        "drops_per_tile": 50,
        "splash_count": 68,
        "z_index": 36,
        "color_back_rgba": [194, 214, 238, 78],
        "color_front_rgba": [224, 240, 255, 128],
        "splash_rgba": [216, 234, 252, 114],
    }


def write_lossy_webp_import(png_path: Path, quality: float = 0.90) -> None:
    """Ensure large hand-painted map background PNGs import with Lossy WebP Q=0.90 (LRN-162)."""
    imp = Path(str(png_path) + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = txt.replace("compress/mode=0", "compress/mode=1")
    if "compress/lossy_quality=" in txt:
        txt = re.sub(r"compress/lossy_quality=[0-9.]+", f"compress/lossy_quality={quality}", txt)
    imp.write_text(txt, encoding="utf-8")


def enable_mipmaps_import(png_path: Path) -> None:
    """Enable mipmaps on linear_mipmap obstacle atlas to eliminate fractional camera shimmer."""
    imp = Path(str(png_path) + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = txt.replace("mipmaps/generate=false", "mipmaps/generate=true")
    imp.write_text(txt, encoding="utf-8")


def main() -> None:
    sync_sources()

    # 1) Build 5400x1900 seamless extended panorama + 1920x1080 preview jpg
    pano, pano_qa = build_panorama_5400x1900()
    ext_png = MAP_DIR / "power-substation-extended.png"
    pano.save(ext_png, optimize=True)
    bg_jpg = MAP_DIR / "power-substation-bg.jpg"
    # Crop top 1350px slice across left-to-mid for 16:9 preview thumbnail
    pano.crop((0, 0, BASE_SUB_W, BASE_SUB_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract 960x128 gravel & pebble ground tileset strip from damp gravel foreground (iy = 1080..1208)
    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((800, 1080, 1760, 1208)).save(tileset_path)

    # Copy crisp 1px gravel-road footstep/landing dust FX
    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(ALLEY_DUST_SRC, dst_dust)

    # 2) Build broken-fence obstacle tiles atlas, high-voltage electric arc atlas, crater smoke atlas & rain config
    fences_cfg, fences_qa = build_broken_fences_atlas()
    arcs_cfg, arcs_qa = build_electric_arcs_atlas()
    smoke_cfg, smoke_qa = build_crater_smoke_atlas()
    rain_cfg = build_ambient_rain_cfg()

    # 3) Write arena-stage.json (5400x1900 with 500px-deep crater vertical camera follow + pending right portal Thị trấn Kaisa)
    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "power_substation",
        "display_name": "Trạm biến áp",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "west_junkyard",
                "target_display_name": "Bãi rác phía tây",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": 4420.0,
                "spawn_y": 940.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "",
                "target_display_name": "Thị trấn Kaisa",
                "pending_next_map": True,
                "pending_notice": "◆ Khu vực Thị trấn Kaisa sắp mở!",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "portal_y": GROUND_Y,
                "header_elev_px": 315.0,
                "spawn_x": -100.0,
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
            "background_path": "assets/maps/power_substation/power-substation-bg.jpg",
            "background_res_path": "res://assets/maps/power_substation/power-substation-bg.jpg",
            "background_web_path": "/assets/maps/power_substation/power-substation-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/power_substation/power-substation-extended.png",
                "background_res_path": "res://assets/maps/power_substation/power-substation-extended.png",
                "background_web_path": "/assets/maps/power_substation/power-substation-extended.png",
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
                    "min_cam_y": 480.0,
                    "max_cam_y": 1150.0,
                    "sky_follow_ratio": 0.65,
                    "smooth_omega": 15.0,
                },
                "steps": [],
                "interactive_water": {"enabled": False},
                "ambient_traffic": {"enabled": False},
                "ambient_smoke": smoke_cfg,
                "ambient_rain": rain_cfg,
                "ambient_electric": arcs_cfg,
                "foreground_props": {"enabled": False, "placements": []},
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
            "player_spawn_x": -100.0,
            "player_spawn_y": GROUND_Y,
            "player_spawn_facing_left_x": 4960,
            "dummy_spawn_x": 1240,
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
                "max_y": int(CRATER_FLOOR_Y),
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

    # 4) Write terrain.json (with solid 4-way broken fence obstacles + walkable 500px-deep blast crater floor profile)
    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "power_substation",
        "display_name": "Trạm biến áp",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/power_substation/power-substation-bg.jpg",
            "res_path": "res://assets/maps/power_substation/power-substation-bg.jpg",
            "web_path": "/assets/maps/power_substation/power-substation-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/power_substation/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/power_substation/tiles/ground_tileset.png",
            "web_path": "/assets/maps/power_substation/tiles/ground_tileset.png",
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
        "platforms_sheet": fences_cfg,
        "platforms": BROKEN_FENCE_OBSTACLES + ELEVATED_SOLID_BEAMS,
        "dust_fx": {
            "path": "assets/maps/power_substation/fx/ground_dust.png",
            "res_path": "res://assets/maps/power_substation/fx/ground_dust.png",
            "web_path": "/assets/maps/power_substation/fx/ground_dust.png",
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
            "outer_rgba": [12, 14, 22, 86],
            "inner_rgba": [6, 8, 14, 126],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # 5) Write 3-bg QA sheets in WORK_DIR if present
    if WORK_DIR.is_dir():
        for qa_name, atlas_p in [
            ("qa_broken_fences_3bg.png", TILES_DIR / "broken_fence_obstacles_atlas.png"),
            ("qa_electric_arcs_3bg.png", FX_DIR / "electric_arcs_atlas.png"),
            ("qa_crater_smoke_3bg.png", FX_DIR / "crater_smoke_atlas.png"),
        ]:
            a_im = Image.open(atlas_p).convert("RGBA")
            w, h = a_im.size
            sheet = Image.new("RGB", (w, h * 3))
            bgs = [
                Image.new("RGB", (w, h), (22, 26, 36)),
                Image.new("RGB", (w, h), (235, 238, 242)),
                Image.new("RGB", (w, h), (160, 160, 160)),
            ]
            chk = np.zeros((h, w, 3), dtype=np.uint8)
            yy_c, xx_c = np.indices((h, w))
            m_c = ((xx_c // 16) + (yy_c // 16)) % 2 == 0
            chk[m_c] = (205, 205, 205)
            chk[~m_c] = (145, 145, 145)
            bgs[2] = Image.fromarray(chk, mode="RGB")
            for bi, bg in enumerate(bgs):
                comp = bg.convert("RGBA")
                comp.alpha_composite(a_im)
                sheet.paste(comp.convert("RGB"), (0, bi * h))
            sheet.save(WORK_DIR / qa_name)

    report = {
        "map_id": "power_substation",
        "panorama": pano_qa,
        "broken_fences_qa": fences_qa,
        "electric_arcs_qa": arcs_qa,
        "crater_smoke_qa": smoke_qa,
        "obstacles_count": len(BROKEN_FENCE_OBSTACLES),
        "elevated_beams_count": len(ELEVATED_SOLID_BEAMS),
        "total_platforms_count": len(BROKEN_FENCE_OBSTACLES) + len(ELEVATED_SOLID_BEAMS),
        "electric_emitters_count": len(ELECTRIC_ARC_EMITTERS),
        "crater_smoke_plumes_count": len(CRATER_SMOKE_PLUMES),
        "rain_drops": rain_cfg["drop_count"],
        "rain_splashes": rain_cfg["splash_count"],
        "crater_radius_px": CRATER_RADIUS_PX,
        "crater_depth_px": CRATER_DEPTH_PX,
        "crater_floor_y": CRATER_FLOOR_Y,
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
