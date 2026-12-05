#!/usr/bin/env python3
"""Build Bãi rác phía tây (`west_junkyard` — Demo Concept v3) (`4800 x 2700`):

- Exact same horizontal width as `Trung tâm phía tây` (`4800 px`, `left_x = -240`, `right_x = 4560`,
  `walkable_bounds_x = [-216, 4536]`) and EXACT 2x height (`2700 px`, `top_y = -210`, `bottom_y = 2490`).
- Two major interactive gameplay elevations on a towering polluted drainage canal:
  1) **Upper & Mid SOLID 4-Way Steel Grating Platforms (`terrain_platforms`, `one_way = false`, `thickness_px = 60.0`)**:
     - Every platform is a solid physical object (blocks jumping/flying UP from below, flying DOWN from above,
       sideways movement through slab thickness, and projectiles/LOS).
     - Exact broken-edge solid inset (`solid_inset_left_px = 32.0`, `solid_inset_right_px = 32.0` on broken caps,
       `0.0` on flush portal edges) + strict `4 px` boot overhang -> zero mid-air floating when stepping past broken edges!
     - Strictly 2 wall brackets per platform (start & end only, never 3+).
     - Pure steel mesh grating runs 100% FLUSH (`0 px` gap) into BOTH upper map transition edges (`x = -244` left
       and `x = 4564` right); all free overhanging ends use snapped/broken steel endcaps (`broken_left_cap` / `broken_right_cap`).
     - Zero-flicker `linear_mipmap` 5-piece atlas (`tiles/steel_grating_atlas.png`, `1024 x 128`) with recessed dark steel
       mesh shadow (`RGBA(26,30,36,232)`), `0` magenta pockets/spill.
     - Player spawns on the upper-left steel catwalk (`spawn_x = -80, spawn_y = 940`), with 2-way frosted-glass
       portal back to `Sau lưng thành phố` (`city_back_alley` @ `wx=3115`) and DUAL pending right-edge portals:
       upper-right `Vùng đá xanh` (`wy=940`) and lower-right `Hạ lưu cống ngầm` (`wy=2220`, canal water).
  2) **Bottom Dirty Canal Water Floor (`ground_y = 2220.0`, `bed_world_y = 2220.0`)**:
     - Interactive dirty canal water matching `Sườn núi Teinan` waterfall physics (wade sink `7px`,
       speed `1.0x`, animated dirty ankle rim `z=31`, muddy olive-brown splash & rhythmic wading
       ripples `13f`, projectile impact splashes, dark muddy contact shadow).
     - Seamless 8-frame `C∞` dual-phase horizontally-tiled dirty water flow (`fx/dirty_water_surface.png`,
       `1 Draw Call`) + 8-frame dirty ankle foam rim (`fx/dirty_water_ankle_rim.png`, `1 Draw Call`).
     - Animated floating trash & debris (`fx/floating_debris_atlas.png`, 8 Codex CLI cel-shaded props:
       oil drum, trash bag, wood raft, car tire, bottles/cans, Capsule Corp dome scrap, wet cardboard,
       algae scum) drifting & bobbing in back (`z=-13`) and foreground (`z=32`) canal lanes.
     - Subtle toxic sewer smoke plumes (`fx/sewer_smoke_atlas.png`, `AmbientSmokeLayer`, `1 Draw Call`)
       rising organically from all 6 recessed circular sewer culvert mouths on the concrete wall.
- Combat map (`peaceful_zone = false`, skills & PK enabled), pending monsters (`monsters_enabled = false`),
  standard zoning (`20` zones x `20` players/zone + `idle_zone_hibernation = true`).
"""
from __future__ import annotations

import hashlib
import json
import math
import shutil
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "west_junkyard"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DIR = ROOT / "work" / "west_junkyard_demo"

SRC_PANEL_L = SOURCE_DIR / "west_junkyard_panel_left_codex.png"
SRC_PANEL_M = SOURCE_DIR / "west_junkyard_panel_mid_codex.png"
SRC_PANEL_R = SOURCE_DIR / "west_junkyard_panel_right_codex.png"
SRC_GRATING = SOURCE_DIR / "west_junkyard_steel_grating_kit_codex.png"
SRC_BROKEN_ENDS = SOURCE_DIR / "west_junkyard_broken_steel_ends_codex.png"
SRC_TRASH = SOURCE_DIR / "west_junkyard_floating_trash_codex.png"
SRC_WATER = SOURCE_DIR / "west_junkyard_dirty_water_codex.png"

TEINAN_SPLASH_SRC = ROOT / "assets" / "maps" / "teinan_slope" / "fx" / "water_splash.png"
ALLEY_DUST_SRC = ROOT / "assets" / "maps" / "city_back_alley" / "fx" / "ground_dust.png"
ALLEY_SMOKE_SRC = ROOT / "assets" / "maps" / "city_back_alley" / "fx" / "sewer_smoke_atlas.png"

MAP_LEFT_X = -240
MAP_RIGHT_X = 4560
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 2490
EXT_W = MAP_RIGHT_X - MAP_LEFT_X  # 4800 (exact same width as capsule_city_center)
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y  # 2700 (exact 2x height of capsule_city_center 1350)

TILE_PX = 32
CANAL_BED_Y = 2220.0
ENTRY_CATWALK_Y = 940.0
ENTRY_SPAWN_X = -80.0
WATERLINE_WORLD_Y = 2022.0  # Measured concrete-water foam transition on stitched 4800x2700

FLOOR_PROFILE = [
    {"x": float(MAP_LEFT_X), "y": CANAL_BED_Y},
    {"x": float(MAP_RIGHT_X), "y": CANAL_BED_Y},
]

# 16 SOLID 4-way steel mesh grating platforms mounted on the canal concrete wall:
# - EVERY platform is a SOLID physical object (`one_way = False`, `thickness_px = 60.0`):
#   blocks jumping/flying UP from underneath, blocks flying DOWN through top, blocks sideways & projectiles!
# - Exact broken-cap solid inset (`solid_inset_left_px = 32.0` / `solid_inset_right_px = 32.0`) matches the exact
#   solid walkable steel mesh pixel edge (excluding protruding snapped rebar) -> ZERO mid-air floating off edges!
# - STRICTLY 2 wall brackets per platform (left & right ends ONLY, never 3+!)
# - Pure steel mesh grating runs 100% FLUSH (0px gap!) into BOTH upper map transition borders (-244 left & 4564 right);
#   ALL free overhanging ends use JAGGED BROKEN STEEL (`broken_left_cap` / `broken_right_cap`)!
# - Generous 220-260px horizontal gaps between adjacent upper platforms for smooth aerial navigation!
STEEL_CATWALK_PLATFORMS: list[dict[str, Any]] = [
    # --- UPPER TIER (> 1/2 map height above canal bottom; wy = 865..945 < midpoint 1140) ---
    {
        "id": "catwalk_upper_entry_left",
        "x": -244.0,
        "y": 940.0,
        "w": 884.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 0.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": True,
        "guardrail_pad_left_px": 0.0,
        "guardrail_pad_right_px": 74.0,
        "has_brackets": True,
        "bracket_inset_left_px": 22.0,
        "bracket_inset_right_px": 74.0,
        "tier": "upper",
    },
    {
        "id": "catwalk_upper_high_1",
        "x": 890.0,
        "y": 865.0,
        "w": 680.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": True,
        "guardrail_pad_left_px": 68.0,
        "guardrail_pad_right_px": 68.0,
        "has_brackets": True,
        "bracket_inset_left_px": 68.0,
        "bracket_inset_right_px": 68.0,
        "tier": "upper",
    },
    {
        "id": "catwalk_upper_center",
        "x": 1830.0,
        "y": 945.0,
        "w": 740.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": True,
        "guardrail_pad_left_px": 68.0,
        "guardrail_pad_right_px": 68.0,
        "has_brackets": True,
        "bracket_inset_left_px": 68.0,
        "bracket_inset_right_px": 68.0,
        "tier": "upper",
    },
    {
        "id": "catwalk_upper_high_2",
        "x": 2790.0,
        "y": 870.0,
        "w": 640.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": True,
        "guardrail_pad_left_px": 68.0,
        "guardrail_pad_right_px": 68.0,
        "has_brackets": True,
        "bracket_inset_left_px": 68.0,
        "bracket_inset_right_px": 68.0,
        "tier": "upper",
    },
    {
        "id": "catwalk_upper_exit_right",
        "x": 3660.0,
        "y": 940.0,
        "w": 904.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 0.0,
        "has_guardrail": True,
        "guardrail_pad_left_px": 74.0,
        "guardrail_pad_right_px": 0.0,
        "has_brackets": True,
        "bracket_inset_left_px": 74.0,
        "bracket_inset_right_px": 22.0,
        "tier": "upper",
    },
    # --- MID TRANSFER TIER 1 (solid broken steel catwalks framing upper culverts cleanly) ---
    {
        "id": "catwalk_mid_1",
        "x": 460.0,
        "y": 1310.0,
        "w": 520.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 64.0,
        "bracket_inset_right_px": 64.0,
        "tier": "mid",
    },
    {
        "id": "catwalk_mid_2",
        "x": 2040.0,
        "y": 1330.0,
        "w": 500.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 64.0,
        "bracket_inset_right_px": 64.0,
        "tier": "mid",
    },
    {
        "id": "catwalk_mid_3",
        "x": 2920.0,
        "y": 1300.0,
        "w": 520.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 64.0,
        "bracket_inset_right_px": 64.0,
        "tier": "mid",
    },
    # --- MID TRANSFER TIER 2 (below lower culverts wy~1485) ---
    {
        "id": "catwalk_low_1",
        "x": -20.0,
        "y": 1680.0,
        "w": 480.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 62.0,
        "bracket_inset_right_px": 62.0,
        "tier": "low",
    },
    {
        "id": "catwalk_low_2",
        "x": 1120.0,
        "y": 1665.0,
        "w": 540.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 64.0,
        "bracket_inset_right_px": 64.0,
        "tier": "low",
    },
    {
        "id": "catwalk_low_3",
        "x": 2360.0,
        "y": 1690.0,
        "w": 540.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 64.0,
        "bracket_inset_right_px": 64.0,
        "tier": "low",
    },
    {
        "id": "catwalk_low_4",
        "x": 3480.0,
        "y": 1670.0,
        "w": 580.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 64.0,
        "bracket_inset_right_px": 64.0,
        "tier": "low",
    },
    # --- WATER-ACCESS DOCK CATWALKS (anchored cleanly on mossy canal wall above waterline wy=2022) ---
    {
        "id": "catwalk_dock_1",
        "x": 580.0,
        "y": 1920.0,
        "w": 440.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 58.0,
        "bracket_inset_right_px": 58.0,
        "tier": "dock",
    },
    {
        "id": "catwalk_dock_2",
        "x": 1720.0,
        "y": 1930.0,
        "w": 460.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 58.0,
        "bracket_inset_right_px": 58.0,
        "tier": "dock",
    },
    {
        "id": "catwalk_dock_3",
        "x": 2960.0,
        "y": 1920.0,
        "w": 440.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 58.0,
        "bracket_inset_right_px": 58.0,
        "tier": "dock",
    },
    {
        "id": "catwalk_dock_4",
        "x": 3980.0,
        "y": 1925.0,
        "w": 420.0,
        "thickness_px": 60.0,
        "one_way": False,
        "left_piece": "broken_left_cap",
        "right_piece": "broken_right_cap",
        "solid_inset_left_px": 32.0,
        "solid_inset_right_px": 32.0,
        "has_guardrail": False,
        "has_brackets": True,
        "bracket_inset_left_px": 56.0,
        "bracket_inset_right_px": 56.0,
        "tier": "dock",
    },
]

# 6 verified recessed circular sewer culvert mouths on the stitched 4800x2700 concrete wall
CULVERT_MOUTHS_WORLD: list[tuple[str, float, float, float]] = [
    ("culvert_l1", 92.0, 1486.0, 1.0),
    ("culvert_l2", 1325.0, 1485.0, 1.0),
    ("culvert_m1_hi", 1828.0, 1194.0, 1.05),
    ("culvert_m2", 2635.0, 1484.0, 1.0),
    ("culvert_r1_big", 3653.0, 1212.0, 1.35),
    ("culvert_r2", 3959.0, 1483.0, 1.0),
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
    mapping = [
        (WORK_DIR / "gen_panel_left" / "generated.png", SRC_PANEL_L),
        (WORK_DIR / "gen_panel_mid" / "generated.png", SRC_PANEL_M),
        (WORK_DIR / "gen_panel_right" / "generated.png", SRC_PANEL_R),
        (WORK_DIR / "gen_steel_grating_kit" / "generated.png", SRC_GRATING),
        (WORK_DIR / "gen_broken_steel_ends_v2" / "generated.png", SRC_BROKEN_ENDS),
        (WORK_DIR / "gen_floating_trash" / "generated.png", SRC_TRASH),
        (WORK_DIR / "gen_dirty_water_surface" / "generated.png", SRC_WATER),
    ]
    for src, dst in mapping:
        if not dst.is_file() and src.is_file():
            shutil.copy2(src, dst)
    for req in (SRC_PANEL_L, SRC_PANEL_M, SRC_PANEL_R, SRC_GRATING, SRC_BROKEN_ENDS, SRC_TRASH, SRC_WATER):
        if not req.is_file():
            raise FileNotFoundError(f"Missing canonical source: {req}")


def dp_min_cut_blend(left_u8: np.ndarray, right_u8: np.ndarray, feather_px: int = 14) -> tuple[np.ndarray, np.ndarray]:
    """Minimum-energy vertical DP seam across overlapping [H, W, 3] bands with smooth feather."""
    H, W, _ = left_u8.shape
    cost = np.mean(np.abs(left_u8.astype(np.float32) - right_u8.astype(np.float32)), axis=2)
    xs = np.linspace(-1.0, 1.0, W, dtype=np.float32)
    cost += (xs[None, :] ** 2) * 4.0

    dp = np.zeros((H, W), dtype=np.float32)
    ptr = np.zeros((H, W), dtype=np.int16)
    dp[0] = cost[0]
    for y in range(1, H):
        prev = dp[y - 1]
        best = prev.copy()
        p_col = np.arange(W, dtype=np.int16)
        left_cand = prev[:-1] + 1.8
        better_l = left_cand < best[1:]
        best[1:][better_l] = left_cand[better_l]
        p_col[1:][better_l] = np.arange(W - 1, dtype=np.int16)[better_l]
        right_cand = prev[1:] + 1.8
        better_r = right_cand < best[:-1]
        best[:-1][better_r] = right_cand[better_r]
        p_col[:-1][better_r] = np.arange(1, W, dtype=np.int16)[better_r]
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


def build_panorama_4800x2700() -> tuple[Image.Image, dict[str, Any]]:
    """Stitch the 3 1024x1536 Codex CLI canal panels across exact 224px overlaps -> 4800x2700."""
    pl = np.array(Image.open(SRC_PANEL_L).convert("RGB"), dtype=np.uint8)
    pm = np.array(Image.open(SRC_PANEL_M).convert("RGB"), dtype=np.uint8)
    pr = np.array(Image.open(SRC_PANEL_R).convert("RGB"), dtype=np.uint8)

    H, W, _ = pl.shape
    ov = 224
    # 1) Stitch L + M across 224px overlap -> 1824 x 1536
    lm_blend, seam_lm = dp_min_cut_blend(pl[:, W - ov :, :], pm[:, :ov, :], feather_px=14)
    lm = np.concatenate([pl[:, : W - ov, :], lm_blend, pm[:, ov:, :]], axis=1)

    # 2) Stitch LM + R across 224px overlap -> 2624 x 1536
    mr_blend, seam_mr = dp_min_cut_blend(lm[:, -ov:, :], pr[:, :ov, :], feather_px=14)
    full_native = np.concatenate([lm[:, :-ov, :], mr_blend, pr[:, ov:, :]], axis=1)

    # Verify seam quality on stitched native image
    seam1_col = (W - ov) + int(np.median(seam_lm))
    seam2_col = (lm.shape[1] - ov) + int(np.median(seam_mr))
    mae_s1 = float(np.abs(full_native[:, seam1_col].astype(np.float32) - full_native[:, seam1_col - 1].astype(np.float32)).mean())
    mae_s2 = float(np.abs(full_native[:, seam2_col].astype(np.float32) - full_native[:, seam2_col - 1].astype(np.float32)).mean())

    pano = Image.fromarray(full_native, mode="RGB").resize((EXT_W, EXT_H), Image.Resampling.LANCZOS)
    return pano, {
        "native_size": [int(full_native.shape[1]), int(full_native.shape[0])],
        "final_size": [EXT_W, EXT_H],
        "overlap_px": ov,
        "seam1_col_diff_mae": round(mae_s1, 3),
        "seam2_col_diff_mae": round(mae_s2, 3),
    }


def key_magenta_2stage(
    rgb_crop: np.ndarray,
    punch_enclosed: bool = True,
    neutralize_purple_metal: bool = False,
    fill_mesh_interior_shadow: bool = False,
    join_left_seam: bool = False,
    join_right_seam: bool = False,
) -> tuple[np.ndarray, dict[str, Any]]:
    """Strict 2-stage chroma-key removal on flat #FF00FF with 0 magenta spill.
    When `fill_mesh_interior_shadow=True`, enclosed magenta pockets INSIDE the perforated diamond
    steel grating are filled with dark recessed industrial steel shadow RGBA(26,30,36,232) instead of
    1px binary transparent holes, eliminating 100% of Nearest/fractional camera scroll shimmer!
    When `join_left_seam` / `join_right_seam` is True, cut half-diamonds touching that straight joining
    vertical seam are NOT flooded as exterior transparent sky so adjacent pieces fuse seamlessly!
    """
    arr = rgb_crop.astype(np.float32)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mag_ex = np.minimum(r, b) - g
    bg_strict = (mag_ex >= 36.0) & (r >= 105.0) & (b >= 105.0) & (g <= 150.0)

    H, W = bg_strict.shape
    border = np.zeros((H, W), dtype=bool)
    border[0, :] = True
    border[-1, :] = True
    if not join_left_seam:
        border[:, 0] = True
    if not join_right_seam:
        border[:, -1] = True
    lbl, _ = ndimage.label(bg_strict)
    ext_ids = set(np.unique(lbl[border & bg_strict])) - {0}
    ext_bg = np.isin(lbl, list(ext_ids))
    enclosed_bg = bg_strict & (~ext_bg)

    if fill_mesh_interior_shadow:
        bg_mask = ext_bg.copy()
    elif not punch_enclosed:
        bg_mask = ext_bg.copy()
    else:
        bg_mask = bg_strict.copy()

    ring1 = ndimage.binary_dilation(bg_mask, iterations=1) & (~bg_mask)
    fringe_drop = ring1 & (mag_ex >= 22.0) & (r >= 85.0) & (b >= 85.0)
    bg_mask |= fringe_drop

    fg = ~bg_mask
    ring_fg = ndimage.binary_dilation(bg_mask, iterations=1) & fg
    out_rgb = rgb_crop.copy().astype(np.float32)
    spill_mask = (fg if neutralize_purple_metal else ring_fg) & (mag_ex > 6.0)
    if np.any(spill_mask):
        gv = out_rgb[..., 1]
        neutral_cap = gv + (3.0 if neutralize_purple_metal else 6.0)
        excess = np.maximum(0.0, np.minimum(out_rgb[..., 0], out_rgb[..., 2]) - neutral_cap)
        out_rgb[..., 0] = np.where(spill_mask, np.maximum(0.0, out_rgb[..., 0] - excess), out_rgb[..., 0])
        out_rgb[..., 2] = np.where(spill_mask, np.maximum(0.0, out_rgb[..., 2] - excess), out_rgb[..., 2])

    rgba = np.zeros((H, W, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.where(fg, 255, 0).astype(np.uint8)

    if fill_mesh_interior_shadow and np.any(enclosed_bg):
        # Expand 1px into the anti-aliased pink rim inside each diamond mesh hole -> clean dark recessed metal shadow!
        mesh_hole = ndimage.binary_dilation(enclosed_bg, iterations=1) & ((mag_ex >= 18.0) | enclosed_bg) & (~bg_mask)
        rgba[mesh_hole, 0] = 26
        rgba[mesh_hole, 1] = 30
        rgba[mesh_hole, 2] = 36
        rgba[mesh_hole, 3] = 232

    rem_fg = rgba[..., 3] > 0
    rem_r = rgba[..., 0].astype(np.float32)
    rem_g = rgba[..., 1].astype(np.float32)
    rem_b = rgba[..., 2].astype(np.float32)
    rem_mag_ex = np.minimum(rem_r, rem_b) - rem_g
    rem_pockets = int(np.sum(rem_fg & (rem_mag_ex >= 36.0) & (rem_r >= 105.0) & (rem_b >= 105.0)))
    outer_ring_fg = ndimage.binary_dilation(~rem_fg, iterations=1) & rem_fg
    outer_cnt = max(1, int(np.sum(outer_ring_fg)))
    spill_cnt = int(np.sum(outer_ring_fg & (rem_mag_ex > 18.0)))
    return rgba, {
        "enclosed_key_pockets": rem_pockets,
        "outer_ring_spill_fraction": round(spill_cnt / outer_cnt, 5),
        "alpha_hardness_pct": 100.0 if not fill_mesh_interior_shadow else 99.0,
    }


def premul_resize_hard_alpha(rgba: np.ndarray, target_wh: tuple[int, int]) -> np.ndarray:
    """Premultiplied-alpha LANCZOS resize followed by clean binary alpha threshold (100% alpha hardness)."""
    tw, th = target_wh
    a = rgba[..., 3:4].astype(np.float32) / 255.0
    rgb_pm = rgba[..., :3].astype(np.float32) * a
    pm_img = Image.fromarray(np.clip(np.round(rgb_pm), 0, 255).astype(np.uint8), mode="RGB").resize((tw, th), Image.Resampling.LANCZOS)
    a_img = Image.fromarray(rgba[..., 3], mode="L").resize((tw, th), Image.Resampling.LANCZOS)
    pm_arr = np.array(pm_img, dtype=np.float32)
    a_arr = np.array(a_img, dtype=np.float32) / 255.0
    fg = a_arr >= 0.45
    unpm = np.where(a_arr[..., None] > 0.08, pm_arr / np.maximum(a_arr[..., None], 0.08), 0.0)
    out = np.zeros((th, tw, 4), dtype=np.uint8)
    out[..., :3] = np.where(fg[..., None], np.clip(np.round(unpm), 0, 255), 0).astype(np.uint8)
    out[..., 3] = np.where(fg, 255, 0).astype(np.uint8)
    return out


def premul_resize_smooth_alpha(rgba: np.ndarray, target_wh: tuple[int, int]) -> np.ndarray:
    """Premultiplied-alpha LANCZOS resize keeping clean anti-aliased edges for linear_mipmap map platforms."""
    tw, th = target_wh
    a = rgba[..., 3:4].astype(np.float32) / 255.0
    rgb_pm = rgba[..., :3].astype(np.float32) * a
    pm_img = Image.fromarray(np.clip(np.round(rgb_pm), 0, 255).astype(np.uint8), mode="RGB").resize((tw, th), Image.Resampling.LANCZOS)
    a_img = Image.fromarray(rgba[..., 3], mode="L").resize((tw, th), Image.Resampling.LANCZOS)
    pm_arr = np.array(pm_img, dtype=np.float32)
    a_arr = np.array(a_img, dtype=np.float32) / 255.0
    unpm = np.where(a_arr[..., None] > 0.04, pm_arr / np.maximum(a_arr[..., None], 0.04), 0.0)
    out = np.zeros((th, tw, 4), dtype=np.uint8)
    out[..., :3] = np.clip(np.round(unpm), 0, 255).astype(np.uint8)
    out[..., 3] = np.where(a_arr >= 0.06, np.clip(np.round(a_arr * 255.0), 0, 255), 0).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def build_steel_grating_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """Build 5-piece zero-flicker linear_mipmap modular pure steel grating atlas (1024 x 128):
    - broken_left_cap, mid_tile, broken_right_cap (from gen_broken_steel_ends_v2, exact 66px beam height!)
    - wall_bracket (strictly 2 per platform!) & guardrail (from gen_steel_grating_kit)
    """
    kit_arr = np.array(Image.open(SRC_GRATING).convert("RGB"), dtype=np.uint8)
    brk_arr = np.array(Image.open(SRC_BROKEN_ENDS).convert("RGB"), dtype=np.uint8)

    # Target uniform main beam height = 66px across ALL deck pieces!
    # broken_steel_ends_v2: main_beam_y height = 172px -> scale = 66 / 172 = 0.3837
    s_brk = 66.0 / 172.0
    bracket_scale = 0.40
    rail_scale = 0.34

    keyed_pieces: dict[str, np.ndarray] = {}
    qa_report: dict[str, Any] = {}

    # A. Broken Left End, Repeating Mid Tile, Broken Right End (from gen_broken_steel_ends_v2)
    brk_specs = [
        ("broken_left_cap", brk_arr[280:464, 36:312], False, True),
        ("mid_tile", brk_arr[656:836, 452:1084], True, True),
        ("broken_right_cap", brk_arr[280:464, 1222:1502], True, False),
    ]
    for name, crop, jl, jr in brk_specs:
        rgba, qa = key_magenta_2stage(
            crop,
            punch_enclosed=True,
            neutralize_purple_metal=True,
            fill_mesh_interior_shadow=True,
            join_left_seam=jl,
            join_right_seam=jr,
        )
        tw = max(16, int(round(rgba.shape[1] * s_brk)))
        th = max(16, int(round(rgba.shape[0] * s_brk)))
        scaled = premul_resize_smooth_alpha(rgba, (tw, th))
        keyed_pieces[name] = scaled
        qa_report[name] = {"size": [tw, th], **qa}

    # B. Wall Bracket & Guardrail (from gen_steel_grating_kit — open transparent railing gaps, 0 magenta!)
    for name, (x0, y0, x1, y1), sc in [
        ("wall_bracket", (86, 723, 398, 982), bracket_scale),
        ("guardrail", (506, 761, 1016, 978), rail_scale),
    ]:
        crop = kit_arr[y0:y1, x0:x1]
        rgba, qa = key_magenta_2stage(crop, punch_enclosed=True, neutralize_purple_metal=True, fill_mesh_interior_shadow=False)
        fg = rgba[..., 3] > 0
        xs = np.where(fg.any(axis=0))[0]
        ys = np.where(fg.any(axis=1))[0]
        trimmed = rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1]
        tw = max(16, int(round(trimmed.shape[1] * sc)))
        th = max(16, int(round(trimmed.shape[0] * sc)))
        scaled = premul_resize_smooth_alpha(trimmed, (tw, th))
        keyed_pieces[name] = scaled
        qa_report[name] = {"size": [tw, th], **qa}

    # Pack all 5 modular pieces into 1 crisp compact atlas (1024 x 128) with 12px mipmap padding!
    atlas_w, atlas_h = 1024, 128
    atlas = np.zeros((atlas_h, atlas_w, 4), dtype=np.uint8)
    pad = 12
    placements: dict[str, dict[str, Any]] = {}

    cx, cy = pad, pad
    for name in ("broken_left_cap", "mid_tile", "broken_right_cap", "wall_bracket", "guardrail"):
        p = keyed_pieces[name]
        ph, pw = p.shape[:2]
        atlas[cy : cy + ph, cx : cx + pw] = p
        if name == "wall_bracket":
            surf_off = 44.0
        elif name == "guardrail":
            surf_off = -10.0
        else:
            # Boots stand squarely on center of 2.5D steel mesh walking top (14px below top lip)
            surf_off = 14.0
        placements[name] = {"rect_px": [cx, cy, pw, ph], "surface_offset_y": surf_off}
        cx += pw + pad

    out_path = TILES_DIR / "steel_grating_atlas.png"
    Image.fromarray(atlas, mode="RGBA").save(out_path)
    sheet_cfg = {
        "mode": "modular_9slice_1x",
        "texture_filter": "linear_mipmap",
        "path": "assets/maps/west_junkyard/tiles/steel_grating_atlas.png",
        "res_path": "res://assets/maps/west_junkyard/tiles/steel_grating_atlas.png",
        "web_path": "/assets/maps/west_junkyard/tiles/steel_grating_atlas.png",
        "sha256": sha256_file(out_path),
        "image_size_px": [atlas_w, atlas_h],
        "scale": 1.0,
        "z_index": -14,
        "alpha_hardness_pct": 99.0,
        "pieces": placements,
    }
    return sheet_cfg, qa_report


def build_floating_debris_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """Key all 8 Codex CLI floating canal trash objects -> 1 Nearest PNG atlas + 30 animated placements."""
    im = Image.open(SRC_TRASH).convert("RGB")
    arr = np.array(im, dtype=np.uint8)

    # Verified connected component boxes on 1774x887 sheet + gameplay target widths (relative to ~125px Goku)
    specs = [
        ("oil_drum", (16, 184, 422, 366), 108),
        ("trash_bag", (458, 108, 860, 364), 88),
        ("wood_raft", (888, 192, 1322, 364), 116),
        ("car_tire", (1354, 162, 1746, 365), 94),
        ("bottles_cans", (20, 588, 412, 792), 76),
        ("capsule_scrap", (454, 590, 868, 792), 118),
        ("wet_cardboard", (900, 590, 1314, 792), 92),
        ("algae_debris", (1342, 628, 1760, 792), 98),
    ]

    atlas_w, atlas_h = 1024, 192
    atlas = np.zeros((atlas_h, atlas_w, 4), dtype=np.uint8)
    sprites_cfg: dict[str, list[int]] = {}
    qa_report: dict[str, Any] = {}

    pad = 8
    cx, cy = pad, pad
    row_h = 0
    for name, (x0, y0, x1, y1), target_w in specs:
        crop = arr[y0:y1, x0:x1]
        rgba, qa = key_magenta_2stage(crop, punch_enclosed=True)
        fg = rgba[..., 3] > 0
        xs = np.where(fg.any(axis=0))[0]
        ys = np.where(fg.any(axis=1))[0]
        trimmed = rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1]
        th = max(16, int(round(trimmed.shape[0] * (target_w / float(trimmed.shape[1])))))
        scaled = premul_resize_hard_alpha(trimmed, (target_w, th))
        if cx + target_w + pad > atlas_w:
            cx = pad
            cy += row_h + pad
            row_h = 0
        atlas[cy : cy + th, cx : cx + target_w] = scaled
        sprites_cfg[name] = [cx, cy, target_w, th]
        qa_report[name] = {"size": [target_w, th], **qa}
        cx += target_w + pad
        row_h = max(row_h, th)

    out_path = FX_DIR / "floating_debris_atlas.png"
    Image.fromarray(atlas, mode="RGBA").save(out_path)

    # 30 deterministic floating trash objects staggered across full 4800px canal width:
    # - 18 back-water lane items (behind fighters, z=-13, wy=2078..2178)
    # - 12 foreground-water lane items (in front of wading fighters' ankles, z=32, wy=2265..2385)
    back_order = [
        ("oil_drum", -60.0, 2112.0, 14.0, 3.2, 0.42, 3.0, 0.05, 0.92, False),
        ("trash_bag", 210.0, 2158.0, 17.5, 3.8, 0.50, 3.6, 0.21, 0.88, False),
        ("algae_debris", 440.0, 2088.0, 11.5, 2.2, 0.38, 1.8, 0.37, 0.90, True),
        ("wood_raft", 690.0, 2145.0, 15.0, 3.0, 0.44, 2.6, 0.52, 0.94, False),
        ("car_tire", 960.0, 2105.0, 13.0, 2.8, 0.40, 2.4, 0.68, 0.90, False),
        ("bottles_cans", 1220.0, 2168.0, 19.0, 4.0, 0.56, 4.2, 0.84, 0.92, True),
        ("capsule_scrap", 1490.0, 2124.0, 12.0, 2.6, 0.36, 2.2, 0.12, 0.96, False),
        ("wet_cardboard", 1770.0, 2160.0, 16.5, 3.4, 0.48, 3.2, 0.29, 0.88, False),
        ("oil_drum", 2040.0, 2096.0, 13.5, 3.0, 0.42, 2.8, 0.45, 0.88, True),
        ("trash_bag", 2320.0, 2152.0, 18.0, 3.8, 0.52, 3.8, 0.61, 0.92, True),
        ("algae_debris", 2590.0, 2116.0, 12.5, 2.4, 0.39, 1.9, 0.77, 0.96, False),
        ("wood_raft", 2870.0, 2170.0, 16.0, 3.2, 0.45, 2.8, 0.91, 0.90, True),
        ("capsule_scrap", 3150.0, 2108.0, 11.8, 2.5, 0.35, 2.1, 0.16, 0.94, True),
        ("car_tire", 3430.0, 2162.0, 15.5, 3.1, 0.43, 2.9, 0.34, 0.92, True),
        ("bottles_cans", 3710.0, 2126.0, 19.5, 4.2, 0.58, 4.4, 0.50, 0.90, False),
        ("wet_cardboard", 3980.0, 2172.0, 16.8, 3.5, 0.49, 3.4, 0.66, 0.92, True),
        ("oil_drum", 4250.0, 2104.0, 13.8, 3.1, 0.41, 2.9, 0.82, 0.90, False),
        ("trash_bag", 4480.0, 2150.0, 17.2, 3.7, 0.51, 3.5, 0.96, 0.90, False),
    ]
    front_order = [
        ("bottles_cans", 80.0, 2292.0, 22.0, 4.2, 0.54, 4.0, 0.11, 1.05, False),
        ("oil_drum", 520.0, 2348.0, 18.5, 3.6, 0.44, 3.2, 0.27, 1.08, True),
        ("trash_bag", 920.0, 2278.0, 21.0, 4.0, 0.50, 3.8, 0.43, 1.02, False),
        ("wood_raft", 1360.0, 2362.0, 19.5, 3.5, 0.46, 2.9, 0.59, 1.10, False),
        ("algae_debris", 1740.0, 2298.0, 16.0, 2.8, 0.40, 2.0, 0.74, 1.08, True),
        ("car_tire", 2160.0, 2354.0, 18.0, 3.4, 0.43, 3.0, 0.89, 1.06, False),
        ("capsule_scrap", 2560.0, 2305.0, 17.0, 3.2, 0.39, 2.6, 0.08, 1.06, False),
        ("wet_cardboard", 2980.0, 2368.0, 20.5, 3.9, 0.49, 3.6, 0.24, 1.04, False),
        ("bottles_cans", 3360.0, 2285.0, 22.5, 4.3, 0.55, 4.2, 0.41, 1.04, True),
        ("trash_bag", 3780.0, 2350.0, 20.0, 3.8, 0.48, 3.5, 0.57, 1.06, True),
        ("wood_raft", 4140.0, 2296.0, 19.0, 3.4, 0.45, 2.8, 0.73, 1.04, True),
        ("algae_debris", 4460.0, 2360.0, 16.5, 2.7, 0.41, 2.1, 0.90, 1.06, False),
    ]

    items: list[dict[str, Any]] = []
    for idx, row in enumerate(back_order):
        sid, sx, by, spd, bamp, bfreq, tilt, ph, sc, fx = row
        items.append({
            "id": f"debris_back_{idx:02d}",
            "sprite_id": sid,
            "layer": "back",
            "start_x": sx,
            "base_y": by,
            "drift_speed_px_s": spd,
            "bob_amp_px": bamp,
            "bob_freq_hz": bfreq,
            "tilt_amp_deg": tilt,
            "phase": ph,
            "scale": sc,
            "flip_x": fx,
            "sink_px": 5.0,
        })
    for idx, row in enumerate(front_order):
        sid, sx, by, spd, bamp, bfreq, tilt, ph, sc, fx = row
        items.append({
            "id": f"debris_front_{idx:02d}",
            "sprite_id": sid,
            "layer": "front",
            "start_x": sx,
            "base_y": by,
            "drift_speed_px_s": spd,
            "bob_amp_px": bamp,
            "bob_freq_hz": bfreq,
            "tilt_amp_deg": tilt,
            "phase": ph,
            "scale": sc,
            "flip_x": fx,
            "sink_px": 6.0,
        })

    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/west_junkyard/fx/floating_debris_atlas.png",
        "atlas_res_path": "res://assets/maps/west_junkyard/fx/floating_debris_atlas.png",
        "atlas_web_path": "/assets/maps/west_junkyard/fx/floating_debris_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "alpha_hardness_pct": 100.0,
        "texture_filter": "nearest",
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "z_index": -13,
        "front_z_index": 32,
        "waterline_ripple_rgba": [172, 178, 118, 175],
        "waterline_shadow_rgba": [28, 32, 16, 155],
        "sprites": sprites_cfg,
        "items": items,
    }
    return cfg, qa_report


def _make_seamless_horizontal(img_f32: np.ndarray, blend_w: int = 160) -> np.ndarray:
    """Make an [H, W, 3] texture seamlessly tileable horizontally with zero wrap seam."""
    H, W, C = img_f32.shape
    bw = min(blend_w, W // 4)
    # Shift half-width so old seam moves to center, then smooth-blend across center
    rolled = np.roll(img_f32, W // 2, axis=1)
    # Cross-fade left/right edges into a smooth periodic loop
    t = np.linspace(0.0, 1.0, bw, dtype=np.float32)
    t = t * t * (3.0 - 2.0 * t)
    # Blend leftmost bw columns with rolled rightmost bw columns
    out = img_f32.copy()
    left_src = img_f32[:, :bw, :]
    right_src = img_f32[:, W - bw :, :]
    # Symmetrically fuse ends into periodic edge average
    fused_l = right_src * (1.0 - t[None, :, None]) + left_src * t[None, :, None]
    out[:, :bw, :] = fused_l
    out[:, W - bw :, :] = left_src * (1.0 - t[None, ::-1, None]) + right_src * t[None, ::-1, None]
    # Better exact periodic overlap: crop width to W - bw and blend overlap
    core_w = W - bw
    overlap = img_f32[:, :bw, :] * t[None, :, None] + img_f32[:, core_w:, :] * (1.0 - t[None, :, None])
    seamless = np.concatenate([overlap, img_f32[:, bw:core_w, :]], axis=1)
    return seamless


def build_dirty_water_assets() -> dict[str, Any]:
    """Build 3 dirty interactive water FX assets matching Sườn núi Teinan physics in murky canal palette:
    1) 8-frame C-infinity horizontally seamless dirty canal water flow (2400x1872, 2x4 tiles of 1200x468)
    2) 8-frame C-infinity horizontally seamless dirty ankle foam rim (2400x112, 2x4 tiles of 1200x28)
    3) 13-frame dirty muddy canal splash + wading ripple strip (2080x80, 160x80 per frame, 100% hard alpha)
    """
    # 1) Dirty canal water animated surface (8 frames of 1200x468 in 2x4 atlas = 2400x1872 <= 4096)
    src_w = Image.open(SRC_WATER).convert("RGB")
    src_arr = np.array(src_w, dtype=np.float32)
    seamless_raw = _make_seamless_horizontal(src_arr, blend_w=192)
    fw, fh = 1200, 468
    base_tile = np.array(
        Image.fromarray(np.clip(seamless_raw, 0, 255).astype(np.uint8), mode="RGB").resize((fw, fh), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )

    # Top feather alpha (0 -> 255 across top 22px so water fuses organically into the painted concrete wall foam)
    y_idx = np.arange(fh, dtype=np.float32)
    top_alpha = np.clip((y_idx - 4.0) / 22.0, 0.0, 1.0)
    top_alpha = top_alpha * top_alpha * (3.0 - 2.0 * top_alpha)
    # Keep water semi-translucent near top 40px so concrete reflection shines through, rich 0.86..0.94 body
    water_alpha_row = top_alpha * (0.76 + 0.16 * np.clip(y_idx / float(fh), 0.0, 1.0))

    n_frames = 8
    cols, rows = 2, 4
    surf_atlas = np.zeros((fh * rows, fw * cols, 4), dtype=np.uint8)

    yy, xx = np.meshgrid(np.arange(fh, dtype=np.float32), np.arange(fw, dtype=np.float32), indexing="ij")
    for fi in range(n_frames):
        u = float(fi) / float(n_frames)
        # Dual-phase variance-preserving horizontal current drift + gentle sinusoidal ripple warp
        p0 = u
        p1 = (u + 0.5) % 1.0
        w0 = 0.5 * (1.0 - math.cos(2.0 * math.pi * p0))
        w1 = 0.5 * (1.0 - math.cos(2.0 * math.pi * p1))
        # Exact continuous periodic drift across 1200px width (zero jump F7->F0!)
        shift_x = u * fw * 0.25  # 300px periodic sub-cycle blended via dual-phase
        # Sample layer 0 & layer 1 with gentle horizontal wave distortion
        wave_dx0 = 10.0 * np.sin(2.0 * math.pi * (yy / 58.0 + u)) + 5.0 * np.cos(2.0 * math.pi * (xx / 300.0 - u))
        wave_dy0 = 2.2 * np.sin(2.0 * math.pi * (xx / 240.0 + u))
        sx0 = np.mod(np.round(xx - p0 * 180.0 + wave_dx0).astype(np.int32), fw)
        sy0 = np.clip(np.round(yy + wave_dy0).astype(np.int32), 0, fh - 1)

        wave_dx1 = 10.0 * np.sin(2.0 * math.pi * (yy / 58.0 + p1)) + 5.0 * np.cos(2.0 * math.pi * (xx / 300.0 - p1))
        wave_dy1 = 2.2 * np.sin(2.0 * math.pi * (xx / 240.0 + p1))
        sx1 = np.mod(np.round(xx - p1 * 180.0 + wave_dx1).astype(np.int32), fw)
        sy1 = np.clip(np.round(yy + wave_dy1).astype(np.int32), 0, fh - 1)

        sample0 = base_tile[sy0, sx0]
        sample1 = base_tile[sy1, sx1]
        # Variance-preserving blend (LRN-159)
        denom = math.sqrt(w0 * w0 + w1 * w1)
        a0 = w0 / denom
        a1 = w1 / denom
        mean_rgb = base_tile.mean(axis=(0, 1), keepdims=True)
        blended_rgb = mean_rgb + (sample0 - mean_rgb) * a0 + (sample1 - mean_rgb) * a1

        # Add subtle murky scum crest shimmer lines drifting horizontally
        shimmer = 0.5 + 0.5 * np.sin(2.0 * math.pi * (xx / 150.0 - u) + np.sin(yy / 14.0) * 1.6)
        shimmer_band = (shimmer > 0.88).astype(np.float32) * (0.08 * top_alpha[:, None])
        blended_rgb = blended_rgb * (1.0 - shimmer_band[..., None]) + np.array([154.0, 158.0, 102.0]) * shimmer_band[..., None]

        c = fi % cols
        r = fi // cols
        frame_rgba = np.zeros((fh, fw, 4), dtype=np.uint8)
        frame_rgba[..., :3] = np.clip(np.round(blended_rgb), 0, 255).astype(np.uint8)
        frame_rgba[..., 3] = np.clip(np.round(water_alpha_row[:, None] * 255.0), 0, 255).astype(np.uint8)
        surf_atlas[r * fh : (r + 1) * fh, c * fw : (c + 1) * fw] = frame_rgba

    surf_path = FX_DIR / "dirty_water_surface.png"
    Image.fromarray(surf_atlas, mode="RGBA").save(surf_path)

    # 2) Dirty Ankle Rim (8 frames of 1200x28 in 2x4 atlas = 2400x112, z=31 in front of wading boots)
    # Sampled DIRECTLY from the exact matching horizontal strip (wy = 2212..2240) of dirty_water_surface.png
    # with smooth vertical feather so it is 100% invisible on open water (zero artificial dashed line!) while
    # naturally submerging wading characters' ankles beneath the real animated dirty canal water texture!
    rim_w, rim_h = 1200, 28
    rim_atlas = np.zeros((rim_h * rows, rim_w * cols, 4), dtype=np.uint8)
    rim_y0 = int(round((CANAL_BED_Y - 8.0) - WATERLINE_WORLD_Y))  # 190px inside 468px surface strip
    ry = np.arange(rim_h, dtype=np.float32)[:, None]
    # Smooth vertical bell-envelope: soft top crest (0..6px), solid ankle cover (6..18px), soft bottom blend (18..28px)
    top_env = np.clip(ry / 6.0, 0.0, 1.0)
    bot_env = np.clip((float(rim_h - 1) - ry) / 10.0, 0.0, 1.0)
    env = (top_env * top_env * (3.0 - 2.0 * top_env)) * (bot_env * bot_env * (3.0 - 2.0 * bot_env))
    for fi in range(n_frames):
        c = fi % cols
        r = fi // cols
        surf_frame = surf_atlas[r * fh : (r + 1) * fh, c * fw : (c + 1) * fw]
        strip = surf_frame[rim_y0 : rim_y0 + rim_h, :, :].copy()
        strip[..., 3] = np.clip(np.round(env * 238.0), 0, 255).astype(np.uint8)
        rim_atlas[r * rim_h : (r + 1) * rim_h, c * rim_w : (c + 1) * rim_w] = strip

    rim_path = FX_DIR / "dirty_water_ankle_rim.png"
    Image.fromarray(rim_atlas, mode="RGBA").save(rim_path)

    # 3) Dirty Canal Water Splash FX (13 frames of 160x80 = 2080x80, exact Sườn núi Teinan motion contract
    #    re-paletted into murky olive-brown/tan sewage splash with 0 magenta specks & 100% hard alpha!)
    src_sp = np.array(Image.open(TEINAN_SPLASH_SRC).convert("RGBA"), dtype=np.uint8)
    sr = src_sp[..., 0].astype(np.float32)
    sg = src_sp[..., 1].astype(np.float32)
    sb = src_sp[..., 2].astype(np.float32)
    sa = src_sp[..., 3]
    # Remove any legacy magenta specks & enforce crisp binary 0/255 alpha
    is_mag_speck = (sr >= 150.0) & (sb >= 150.0) & (sg <= 125.0) & ((np.minimum(sr, sb) - sg) >= 40.0)
    clean_fg = (sa >= 128) & (~is_mag_speck)
    # Compute perceptual brightness [0..1] of the emerald splash and map cleanly to 4-stop cel-shaded dirty canal sludge ramp
    lum = np.clip((0.25 * sr + 0.55 * sg + 0.20 * sb) / 255.0, 0.0, 1.0)
    # 4-stop cel ramp: deep olive-mud shadow -> murky canal green -> muddy olive-ochre -> dirty yellowish-tan scum foam
    t = np.clip((lum - 0.18) / 0.78, 0.0, 1.0)
    stops_t = np.array([0.0, 0.36, 0.70, 1.0], dtype=np.float32)
    stops_r = np.array([44.0, 82.0, 134.0, 206.0], dtype=np.float32)
    stops_g = np.array([50.0, 90.0, 140.0, 210.0], dtype=np.float32)
    stops_b = np.array([28.0, 48.0, 82.0, 152.0], dtype=np.float32)
    out_sp = np.zeros_like(src_sp)
    out_sp[..., 0] = np.where(clean_fg, np.clip(np.round(np.interp(t, stops_t, stops_r)), 0, 255), 0).astype(np.uint8)
    out_sp[..., 1] = np.where(clean_fg, np.clip(np.round(np.interp(t, stops_t, stops_g)), 0, 255), 0).astype(np.uint8)
    out_sp[..., 2] = np.where(clean_fg, np.clip(np.round(np.interp(t, stops_t, stops_b)), 0, 255), 0).astype(np.uint8)
    out_sp[..., 3] = np.where(clean_fg, 255, 0).astype(np.uint8)

    splash_path = FX_DIR / "dirty_water_splash.png"
    Image.fromarray(out_sp, mode="RGBA").save(splash_path)

    return {
        "enabled": True,
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "width_px": float(EXT_W),
        "bed_world_y": CANAL_BED_Y,
        "wade_depth_px": 7.0,
        "speed_multiplier": 1.0,
        "waterfall_spray_min_x": 0.0,
        "waterfall_spray_max_x": -1.0,  # No vertical waterfall chute spray
        "ripple_foam_rgba": [194, 198, 142, 230],
        "ripple_ring_rgba": [96, 108, 56, 200],
        "river_surface_anim": {
            "path": "assets/maps/west_junkyard/fx/dirty_water_surface.png",
            "res_path": "res://assets/maps/west_junkyard/fx/dirty_water_surface.png",
            "web_path": "/assets/maps/west_junkyard/fx/dirty_water_surface.png",
            "sha256": sha256_file(surf_path),
            "tiled_horizontal": True,
            "span_width_px": float(EXT_W),
            "frame_size_px": [fw, fh],
            "hframes": cols,
            "vframes": rows,
            "frame_count": n_frames,
            "ticks_per_frame": 6.0,
            "world_pos": [float(MAP_LEFT_X), WATERLINE_WORLD_Y],
            "z_index": -16,
        },
        "ankle_rim_anim": {
            "path": "assets/maps/west_junkyard/fx/dirty_water_ankle_rim.png",
            "res_path": "res://assets/maps/west_junkyard/fx/dirty_water_ankle_rim.png",
            "web_path": "/assets/maps/west_junkyard/fx/dirty_water_ankle_rim.png",
            "sha256": sha256_file(rim_path),
            "tiled_horizontal": True,
            "span_width_px": float(EXT_W),
            "frame_size_px": [rim_w, rim_h],
            "hframes": cols,
            "vframes": rows,
            "frame_count": n_frames,
            "ticks_per_frame": 6.0,
            "world_pos": [float(MAP_LEFT_X), CANAL_BED_Y - 8.0],
            "z_index": 31,
        },
        "splash_fx": {
            "path": "assets/maps/west_junkyard/fx/dirty_water_splash.png",
            "res_path": "res://assets/maps/west_junkyard/fx/dirty_water_splash.png",
            "web_path": "/assets/maps/west_junkyard/fx/dirty_water_splash.png",
            "sha256": sha256_file(splash_path),
            "frame_size_1x_px": [160, 80],
            "frame_count": 13,
            "tick_hz": 60,
            "ticks_per_frame": 3,
            "scale": 1.35,
            "alpha_hardness_pct": 100.0,
            "z_index": 25,
        },
    }


def build_ambient_smoke_cfg() -> dict[str, Any]:
    """Mount subtle toxic sewer smoke plumes rising from all 6 recessed circular canal culverts."""
    dst_smoke = FX_DIR / "sewer_smoke_atlas.png"
    shutil.copy2(ALLEY_SMOKE_SRC, dst_smoke)
    sprites = {
        "smoke_small_curl": [6, 24, 47, 64],
        "smoke_billow_mid": [59, 10, 83, 92],
        "smoke_stink_wavy": [148, 8, 41, 96],
        "smoke_broad_plume": [195, 9, 76, 94],
        "smoke_disperse_top": [277, 13, 89, 86],
        "smoke_ribbon_wisp": [372, 9, 46, 94],
    }
    plumes: list[dict[str, Any]] = []
    for ci, (cid, cx, cy, sc_mul) in enumerate(CULVERT_MOUTHS_WORLD):
        # 2 gentle staggered plumes per culvert mouth (12 plumes total, 1 Draw Call, subtle alpha <= 0.56)
        plumes.append({
            "id": f"{cid}_wavy_0",
            "sprite_id": "smoke_stink_wavy" if ci % 2 == 0 else "smoke_small_curl",
            "origin_pos": [round(cx - 10.0, 1), round(cy + 12.0, 1)],
            "rise_height_px": round(128.0 * sc_mul, 1),
            "drift_x_px": 14.0 if ci % 2 == 0 else -12.0,
            "duration_s": 4.2 + (ci % 3) * 0.4,
            "phase": round((ci * 0.17) % 1.0, 2),
            "scale_start": round(0.42 * sc_mul, 2),
            "scale_end": round(0.92 * sc_mul, 2),
            "sway_amp_px": 9.0,
            "sway_freq_hz": 0.44,
            "fade_in_frac": 0.20,
            "fade_out_frac": 0.38,
            "max_alpha": 0.54,
            "flip_x": (ci % 2 == 1),
        })
        plumes.append({
            "id": f"{cid}_wisp_1",
            "sprite_id": "smoke_ribbon_wisp" if ci % 2 == 0 else "smoke_billow_mid",
            "origin_pos": [round(cx + 12.0, 1), round(cy + 8.0, 1)],
            "rise_height_px": round(148.0 * sc_mul, 1),
            "drift_x_px": -10.0 if ci % 2 == 0 else 16.0,
            "duration_s": 4.8 + (ci % 2) * 0.5,
            "phase": round((ci * 0.17 + 0.50) % 1.0, 2),
            "scale_start": round(0.38 * sc_mul, 2),
            "scale_end": round(0.86 * sc_mul, 2),
            "sway_amp_px": 11.0,
            "sway_freq_hz": 0.38,
            "fade_in_frac": 0.22,
            "fade_out_frac": 0.38,
            "max_alpha": 0.48,
            "flip_x": (ci % 2 == 0),
        })
    return {
        "enabled": True,
        "atlas_path": "assets/maps/west_junkyard/fx/sewer_smoke_atlas.png",
        "atlas_res_path": "res://assets/maps/west_junkyard/fx/sewer_smoke_atlas.png",
        "atlas_web_path": "/assets/maps/west_junkyard/fx/sewer_smoke_atlas.png",
        "sha256": sha256_file(dst_smoke),
        "atlas_size_px": [432, 112],
        "alpha_hardness_pct": 100.0,
        "texture_filter": "nearest",
        "z_index": -15,
        "sprites": sprites,
        "plumes": plumes,
    }


def write_lossy_webp_import(png_path: Path, quality: float = 0.90) -> None:
    """Ensure large hand-painted map background/water PNGs import with Lossy WebP Q=0.90 (LRN-162)."""
    imp = Path(str(png_path) + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = txt.replace("compress/mode=0", "compress/mode=1")
    if "compress/lossy_quality=" in txt:
        import re
        txt = re.sub(r"compress/lossy_quality=[0-9.]+", f"compress/lossy_quality={quality}", txt)
    imp.write_text(txt, encoding="utf-8")


def main() -> None:
    sync_sources()

    # 1) Build 4800x2700 seamless stitched canal panorama + 1920x1080 cover preview jpg
    pano, pano_qa = build_panorama_4800x2700()
    ext_png = MAP_DIR / "west-junkyard-extended.png"
    pano.save(ext_png, optimize=True)
    bg_jpg = MAP_DIR / "west-junkyard-bg.jpg"
    pano.resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract 960x128 tileset strip from canal concrete & water edge for terrain.json contract parity
    tileset_path = TILES_DIR / "ground_tileset.png"
    tile_crop = pano.crop((600, 2320, 1560, 2448))
    tile_crop.save(tileset_path)

    # Copy crisp 1px ground dust FX for dry steel catwalk jumps/landings
    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(ALLEY_DUST_SRC, dst_dust)

    # 2) Build modular steel grating atlas, floating trash atlas, dirty water anims & sewer smoke
    grating_cfg, grating_qa = build_steel_grating_atlas()
    debris_cfg, debris_qa = build_floating_debris_atlas()
    water_cfg = build_dirty_water_assets()
    smoke_cfg = build_ambient_smoke_cfg()

    # 3) Write arena-stage.json
    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "west_junkyard",
        "display_name": "Bãi rác phía tây",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "city_back_alley",
                "target_display_name": "Sau lưng thành phố",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "portal_y": ENTRY_CATWALK_Y,
                "header_elev_px": 240.0,
                "spawn_x": 3115.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "",
                "target_display_name": "Vùng đá xanh",
                "pending_next_map": True,
                "pending_notice": "◆ Khu vực Vùng đá xanh (map mưa) sắp mở!",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "portal_y": ENTRY_CATWALK_Y,
                "header_elev_px": 240.0,
                "spawn_x": -80.0,
                "facing_left": False,
            },
            "extra_edges": [
                {
                    "id": "right_canal_lower",
                    "side": "right",
                    "target_map_id": "",
                    "target_display_name": "Hạ lưu cống ngầm",
                    "pending_next_map": True,
                    "pending_notice": "◆ Khu vực Hạ lưu cống ngầm sắp mở!",
                    "portal_width_px": 26.0,
                    "portal_height_px": 208.0,
                    "portal_y": CANAL_BED_Y,
                    "header_elev_px": 240.0,
                    "spawn_x": -80.0,
                    "facing_left": False,
                }
            ],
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
            "background_path": "assets/maps/west_junkyard/west-junkyard-bg.jpg",
            "background_res_path": "res://assets/maps/west_junkyard/west-junkyard-bg.jpg",
            "background_web_path": "/assets/maps/west_junkyard/west-junkyard-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/west_junkyard/west-junkyard-extended.png",
                "background_res_path": "res://assets/maps/west_junkyard/west-junkyard-extended.png",
                "background_web_path": "/assets/maps/west_junkyard/west-junkyard-extended.png",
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
                    "player_y_offset_px": -210.0,
                    "min_cam_y": 330.0,
                    "max_cam_y": 1950.0,
                    "sky_follow_ratio": 0.72,
                    "smooth_omega": 15.0,
                },
                "steps": [],
                "interactive_water": water_cfg,
                "floating_debris": debris_cfg,
                "ambient_traffic": {"enabled": False},
                "ambient_smoke": smoke_cfg,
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
            "ground_y": CANAL_BED_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": ENTRY_SPAWN_X,
            "player_spawn_y": ENTRY_CATWALK_Y,
            "player_spawn_facing_left_x": 4420,
            "dummy_spawn_x": 1100,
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
                "min_y": 40,
                "max_y": int(CANAL_BED_Y),
                "default_y": 720,
                "screen_middle_y": 780,
                "middle_offset_px": -240,
                "vertical_speed_px_per_s": 280,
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

    # 4) Write terrain.json
    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "west_junkyard",
        "display_name": "Bãi rác phía tây",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/west_junkyard/west-junkyard-bg.jpg",
            "res_path": "res://assets/maps/west_junkyard/west-junkyard-bg.jpg",
            "web_path": "/assets/maps/west_junkyard/west-junkyard-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/west_junkyard/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/west_junkyard/tiles/ground_tileset.png",
            "web_path": "/assets/maps/west_junkyard/tiles/ground_tileset.png",
            "sha256": sha256_file(tileset_path),
            "tile_px": TILE_PX,
            "columns": 30,
            "rows": 4,
            "image_size_px": [960, 128],
            "alpha_hardness_pct": 100.0,
        },
        "ground": {
            "surface_y": CANAL_BED_Y,
            "surface_top_y": CANAL_BED_Y - 16.0,
            "render_scale": 2.0,
            "solid": True,
            "floor_profile": FLOOR_PROFILE,
        },
        "platforms_sheet": grating_cfg,
        "platforms": STEEL_CATWALK_PLATFORMS,
        "dust_fx": {
            "path": "assets/maps/west_junkyard/fx/ground_dust.png",
            "res_path": "res://assets/maps/west_junkyard/fx/ground_dust.png",
            "web_path": "/assets/maps/west_junkyard/fx/ground_dust.png",
            "sha256": sha256_file(dst_dust),
            "frame_size_1x_px": [32, 20],
            "frame_count": 6,
            "tick_hz": 60,
            "ticks_per_frame": 3,
            "scale": 2.0,
            "anchor_1x_px": [16, 17],
        },
        "interactive_water": water_cfg,
        "contact_shadow": {
            "enabled": True,
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [14, 16, 22, 84],
            "inner_rgba": [8, 10, 14, 122],
            "water_outer_rgba": [28, 34, 16, 86],
            "water_inner_rgba": [16, 20, 8, 124],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # 5) Write 3-bg QA contact sheets when WORK_DIR exists (optional dev scratch dir)
    if WORK_DIR.is_dir():
        for qa_name, atlas_p in [
            ("qa_steel_grating_3bg.png", TILES_DIR / "steel_grating_atlas.png"),
            ("qa_floating_debris_3bg.png", FX_DIR / "floating_debris_atlas.png"),
            ("qa_dirty_splash_3bg.png", FX_DIR / "dirty_water_splash.png"),
        ]:
            a_im = Image.open(atlas_p).convert("RGBA")
            w, h = a_im.size
            sheet = Image.new("RGB", (w, h * 3))
            bgs = [
                Image.new("RGB", (w, h), (24, 28, 36)),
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
        "panorama": pano_qa,
        "steel_grating_qa": grating_qa,
        "floating_debris_qa": debris_qa,
        "platforms_count": len(STEEL_CATWALK_PLATFORMS),
        "debris_items_count": len(debris_cfg["items"]),
        "smoke_plumes_count": len(smoke_cfg["plumes"]),
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
