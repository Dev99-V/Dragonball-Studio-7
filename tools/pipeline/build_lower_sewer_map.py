#!/usr/bin/env python3
"""Build Hạ lưu cống ngầm (`lower_sewer` — Demo Concept v1) (`3600 x 1350`):

- Exact same world size & camera envelope as `Sau lưng thành phố` (`city_back_alley`):
  `3600 x 1350 px`, `left_x = -240`, `right_x = 3360`, `top_y = -210`, `bottom_y = 1140`,
  `walkable_bounds_x = [-216, 3336]`.
- Connected 2-way LIVE with the lower-right canal bottom portal of `Bãi rác phía tây`
  (`west_junkyard`, `edge_extra:right_canal_lower` @ `y = 2220.0`).
- Continuous 2-panel `local:codex-cli` Dragon Ball cel-shaded panorama (`1536x1024` x 2,
  exact `342 px` overlap DP min-cut stitch -> `2730x1024` -> `3600x1350`, `dy = 0 px` seam):
  1) Left entry (`ix = 0..460`): Broken rusted iron floodgate arch opening directly from
     the twilight concrete drainage canal of `Bãi rác phía tây`.
  2) Center main tunnel (`ix = 460..2800`): Monumental vaulted underground concrete sewer
     tunnel with overhead pipes, valves, 3 caged warm amber maintenance lamps casting
     golden reflections on the water, 3 recessed circular side-culverts dripping algae
     slime (emitting live toxic smoke FX), and rusted iron maintenance ladder.
  3) Right deep outfall (`ix = 2800..3600`): Towering industrial concrete sluice chamber
     with heavy iron hoist gears, chains, and closed dark outfall grate leading deeper
     underground.
- Interactive dirty sewer canal floor (`ground_y = 889.0`, `bed_world_y = 889.0`,
  `WATERLINE_WORLD_Y = 734.0`, `wade_depth_px = 7.0`, `speed_multiplier = 1.0`):
  - Semi-translucent 8-frame `C∞` dual-phase horizontally-tiled sewer water flow
    (`fx/sewer_water_surface.png`, `1 Draw Call`, `z = -16`) preserving warm lamp
    reflections underneath.
  - Matching 8-frame ankle-submersion rim (`fx/sewer_water_ankle_rim.png`, `z = 31`).
  - 13-frame muddy splash FX (`fx/dirty_water_splash.png`, `100%` binary alpha).
  - 20 animated floating trash props (`fx/floating_debris_atlas.png`, 12 back `z=-13`
    + 8 front `z=32`) drifting left-to-right downstream.
  - 10 animated toxic sewer smoke plumes (`fx/sewer_smoke_atlas.png`, `z=-15`,
    `1 Draw Call`) rising from all 3 side-culverts and deep sluice grate mist.
- Combat map (`peaceful_zone = false`, skills & PK enabled), pending monsters
  (`monsters_enabled = false`), standard zoning (`20` zones x `20` players/zone +
  `idle_zone_hibernation = true`).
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
from PIL import Image

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "lower_sewer"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DIR = ROOT / "work" / "lower_sewer_demo"

SRC_PANEL_L = SOURCE_DIR / "lower_sewer_panel_left_codex.png"
SRC_PANEL_R = SOURCE_DIR / "lower_sewer_panel_right_codex.png"

WEST_WATER_SRC = ROOT / "assets" / "maps" / "west_junkyard" / "source" / "west_junkyard_dirty_water_codex.png"
WEST_SPLASH_SRC = ROOT / "assets" / "maps" / "west_junkyard" / "fx" / "dirty_water_splash.png"
WEST_DEBRIS_SRC = ROOT / "assets" / "maps" / "west_junkyard" / "fx" / "floating_debris_atlas.png"
ALLEY_DUST_SRC = ROOT / "assets" / "maps" / "city_back_alley" / "fx" / "ground_dust.png"
ALLEY_SMOKE_SRC = ROOT / "assets" / "maps" / "city_back_alley" / "fx" / "sewer_smoke_atlas.png"

# Exact dimensions matching city_back_alley (`Sau lưng thành phố`)
MAP_LEFT_X = -240
MAP_RIGHT_X = 3360
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
EXT_W = MAP_RIGHT_X - MAP_LEFT_X  # 3600
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y  # 1350

TILE_PX = 32
SEWER_BED_Y = 889.0
WATERLINE_IY = 944
WATERLINE_WORLD_Y = float(WATERLINE_IY + MAP_TOP_Y)  # 734.0
WATER_STRIP_H = EXT_H - WATERLINE_IY  # 406 px

FLOOR_PROFILE = [
    {"x": float(MAP_LEFT_X), "y": SEWER_BED_Y},
    {"x": float(MAP_RIGHT_X), "y": SEWER_BED_Y},
]

# Measured centers of the 3 circular wall culverts + 2 deep sluice grate mist emitters on 3600x1350:
# (id, world_x, world_y, scale_mul, max_alpha)
SMOKE_EMITTERS_WORLD: list[tuple[str, float, float, float, float]] = [
    ("culvert_l1", 662.0, 412.0, 0.96, 0.56),
    ("culvert_m2", 1390.0, 411.0, 0.98, 0.56),
    ("culvert_r3_big", 2216.0, 406.0, 1.18, 0.58),
    ("sluice_mist_l", 2780.0, 625.0, 1.10, 0.42),
    ("sluice_mist_r", 3010.0, 625.0, 1.10, 0.42),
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
    ]
    for src, dst in pairs:
        if src.is_file() and (not dst.is_file() or sha256_file(src) != sha256_file(dst)):
            shutil.copy2(src, dst)
    for req in (SRC_PANEL_L, SRC_PANEL_R, WEST_WATER_SRC, WEST_SPLASH_SRC, WEST_DEBRIS_SRC, ALLEY_DUST_SRC, ALLEY_SMOKE_SRC):
        if not req.is_file():
            raise FileNotFoundError(f"Missing required source asset: {req}")


def dp_min_cut_blend(left_u8: np.ndarray, right_u8: np.ndarray, feather_px: int = 14) -> tuple[np.ndarray, np.ndarray]:
    """Compute minimum-energy vertical seam across overlapping [H, W, 3] bands & smoothly feather."""
    H, W, _ = left_u8.shape
    cost = np.mean(np.abs(left_u8.astype(np.float32) - right_u8.astype(np.float32)), axis=2)
    xs = np.linspace(-1.0, 1.0, W, dtype=np.float32)
    cost += (xs[None, :] ** 2) * 3.0

    dp = np.zeros((H, W), dtype=np.float32)
    ptr = np.zeros((H, W), dtype=np.int16)
    dp[0] = cost[0]
    for y in range(1, H):
        prev = dp[y - 1]
        best = prev.copy()
        p_col = np.arange(W, dtype=np.int16)
        left_cand = prev[:-1] + 1.5
        better_l = left_cand < best[1:]
        best[1:][better_l] = left_cand[better_l]
        p_col[1:][better_l] = np.arange(W - 1, dtype=np.int16)[better_l]
        right_cand = prev[1:] + 1.5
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


def build_panorama_3600x1350() -> tuple[Image.Image, dict[str, Any]]:
    """Stitch the 2 1536x1024 Codex CLI sewer panels across exact 342px overlap -> 3600x1350."""
    pl = np.array(Image.open(SRC_PANEL_L).convert("RGB"), dtype=np.uint8)
    pr = np.array(Image.open(SRC_PANEL_R).convert("RGB"), dtype=np.uint8)
    H, W, _ = pl.shape
    ov = 342

    blend, seam = dp_min_cut_blend(pl[:, W - ov :, :], pr[:, :ov, :], feather_px=14)
    full_native = np.concatenate([pl[:, : W - ov, :], blend, pr[:, ov:, :]], axis=1)

    seam_col = (W - ov) + int(np.median(seam))
    mae_col = float(np.abs(full_native[:, seam_col].astype(np.float32) - full_native[:, seam_col - 1].astype(np.float32)).mean())

    pano = Image.fromarray(full_native, mode="RGB").resize((EXT_W, EXT_H), Image.Resampling.LANCZOS)
    return pano, {
        "native_size": [int(full_native.shape[1]), int(full_native.shape[0])],
        "final_size": [EXT_W, EXT_H],
        "overlap_px": ov,
        "seam_col_diff_mae": round(mae_col, 3),
    }


def _make_seamless_horizontal(img_f32: np.ndarray, blend_w: int = 192) -> np.ndarray:
    """Create a horizontally periodic seamless [H, W-bw, 3] water strip."""
    _, W, _ = img_f32.shape
    bw = min(blend_w, W // 4)
    t = np.linspace(0.0, 1.0, bw, dtype=np.float32)
    t = t * t * (3.0 - 2.0 * t)
    core_w = W - bw
    overlap = img_f32[:, :bw, :] * t[None, :, None] + img_f32[:, core_w:, :] * (1.0 - t[None, :, None])
    return np.concatenate([overlap, img_f32[:, bw:core_w, :]], axis=1)


def build_sewer_water_assets(pano: Image.Image) -> dict[str, Any]:
    """Build interactive underground sewer water layers matching `lower-sewer-extended.png`:
    1) Semi-translucent 8-frame C-infinity horizontally tiled sewer water flow (2400x1624, 2x4 of 1200x406)
       color-matched to the tunnel's dark murky olive water while preserving warm lamp reflections beneath.
    2) 8-frame ankle-submersion rim (2400x112, 2x4 of 1200x28, z=31) sampled from the animated strip.
    3) 13-frame dirty canal splash FX (reused from west_junkyard, 100% hard alpha).
    """
    pano_arr = np.array(pano, dtype=np.float32)
    target_mean_rgb = pano_arr[WATERLINE_IY + 18 : EXT_H - 8, :, :].mean(axis=(0, 1))

    src_w = np.array(Image.open(WEST_WATER_SRC).convert("RGB"), dtype=np.float32)
    # Match source texture mean tone cleanly to lower_sewer's darker subterranean water
    src_mean_rgb = np.maximum(1.0, src_w.mean(axis=(0, 1)))
    color_gain = np.clip(target_mean_rgb / src_mean_rgb, 0.55, 1.15)
    toned_w = np.clip(src_w * color_gain[None, None, :], 0.0, 255.0)

    seamless_raw = _make_seamless_horizontal(toned_w, blend_w=192)
    fw, fh = 1200, WATER_STRIP_H  # 1200 x 406 -> 2x4 atlas = 2400 x 1624 <= 4096
    base_tile = np.array(
        Image.fromarray(np.clip(seamless_raw, 0, 255).astype(np.uint8), mode="RGB").resize((fw, fh), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )

    y_idx = np.arange(fh, dtype=np.float32)
    top_alpha = np.clip((y_idx - 3.0) / 22.0, 0.0, 1.0)
    top_alpha = top_alpha * top_alpha * (3.0 - 2.0 * top_alpha)
    # Deliberate semi-translucent body (0.48..0.64) so the 4 painted warm-amber tunnel lamp
    # reflections + twilight archway sheen glow vividly right through the moving water surface!
    water_alpha_row = top_alpha * (0.48 + 0.16 * np.clip(y_idx / float(fh), 0.0, 1.0))

    n_frames = 8
    cols, rows = 2, 4
    surf_atlas = np.zeros((fh * rows, fw * cols, 4), dtype=np.uint8)
    yy, xx = np.meshgrid(np.arange(fh, dtype=np.float32), np.arange(fw, dtype=np.float32), indexing="ij")

    for fi in range(n_frames):
        u = float(fi) / float(n_frames)
        p0 = u
        p1 = (u + 0.5) % 1.0
        w0 = 0.5 * (1.0 - math.cos(2.0 * math.pi * p0))
        w1 = 0.5 * (1.0 - math.cos(2.0 * math.pi * p1))

        wave_dx0 = 9.0 * np.sin(2.0 * math.pi * (yy / 54.0 + u)) + 4.5 * np.cos(2.0 * math.pi * (xx / 300.0 - u))
        wave_dy0 = 2.0 * np.sin(2.0 * math.pi * (xx / 240.0 + u))
        sx0 = np.mod(np.round(xx - p0 * 180.0 + wave_dx0).astype(np.int32), fw)
        sy0 = np.clip(np.round(yy + wave_dy0).astype(np.int32), 0, fh - 1)

        wave_dx1 = 9.0 * np.sin(2.0 * math.pi * (yy / 54.0 + p1)) + 4.5 * np.cos(2.0 * math.pi * (xx / 300.0 - p1))
        wave_dy1 = 2.0 * np.sin(2.0 * math.pi * (xx / 240.0 + p1))
        sx1 = np.mod(np.round(xx - p1 * 180.0 + wave_dx1).astype(np.int32), fw)
        sy1 = np.clip(np.round(yy + wave_dy1).astype(np.int32), 0, fh - 1)

        sample0 = base_tile[sy0, sx0]
        sample1 = base_tile[sy1, sx1]
        denom = math.sqrt(w0 * w0 + w1 * w1)
        a0 = w0 / denom
        a1 = w1 / denom
        mean_rgb = base_tile.mean(axis=(0, 1), keepdims=True)
        blended_rgb = mean_rgb + (sample0 - mean_rgb) * a0 + (sample1 - mean_rgb) * a1

        # Subtle drifting olive-gold surface crest highlights
        shimmer = 0.5 + 0.5 * np.sin(2.0 * math.pi * (xx / 150.0 - u) + np.sin(yy / 13.0) * 1.5)
        shimmer_band = (shimmer > 0.89).astype(np.float32) * (0.09 * top_alpha[:, None])
        blended_rgb = blended_rgb * (1.0 - shimmer_band[..., None]) + np.array([150.0, 146.0, 92.0]) * shimmer_band[..., None]

        c = fi % cols
        r = fi // cols
        frame_rgba = np.zeros((fh, fw, 4), dtype=np.uint8)
        frame_rgba[..., :3] = np.clip(np.round(blended_rgb), 0, 255).astype(np.uint8)
        frame_rgba[..., 3] = np.clip(np.round(water_alpha_row[:, None] * 255.0), 0, 255).astype(np.uint8)
        surf_atlas[r * fh : (r + 1) * fh, c * fw : (c + 1) * fw] = frame_rgba

    surf_path = FX_DIR / "sewer_water_surface.png"
    Image.fromarray(surf_atlas, mode="RGBA").save(surf_path)

    # 2) Ankle rim strip sampled directly from animated sewer surface at wy = SEWER_BED_Y - 8 = 881.0
    rim_w, rim_h = 1200, 28
    rim_atlas = np.zeros((rim_h * rows, rim_w * cols, 4), dtype=np.uint8)
    rim_y0 = int(round((SEWER_BED_Y - 8.0) - WATERLINE_WORLD_Y))  # 147 px inside 406px strip
    ry = np.arange(rim_h, dtype=np.float32)[:, None]
    top_env = np.clip(ry / 6.0, 0.0, 1.0)
    bot_env = np.clip((float(rim_h - 1) - ry) / 10.0, 0.0, 1.0)
    env = (top_env * top_env * (3.0 - 2.0 * top_env)) * (bot_env * bot_env * (3.0 - 2.0 * bot_env))
    for fi in range(n_frames):
        c = fi % cols
        r = fi // cols
        surf_frame = surf_atlas[r * fh : (r + 1) * fh, c * fw : (c + 1) * fw]
        strip = surf_frame[rim_y0 : rim_y0 + rim_h, :, :].copy()
        strip[..., 3] = np.clip(np.round(env * 204.0), 0, 255).astype(np.uint8)
        rim_atlas[r * rim_h : (r + 1) * rim_h, c * rim_w : (c + 1) * rim_w] = strip

    rim_path = FX_DIR / "sewer_water_ankle_rim.png"
    Image.fromarray(rim_atlas, mode="RGBA").save(rim_path)

    # 3) Dirty splash FX (13f 60Hz Nearest, 100% hard alpha)
    splash_path = FX_DIR / "dirty_water_splash.png"
    shutil.copy2(WEST_SPLASH_SRC, splash_path)

    return {
        "enabled": True,
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "width_px": float(EXT_W),
        "bed_world_y": SEWER_BED_Y,
        "wade_depth_px": 7.0,
        "speed_multiplier": 1.0,
        "waterfall_spray_min_x": 0.0,
        "waterfall_spray_max_x": -1.0,
        "ripple_foam_rgba": [186, 184, 128, 224],
        "ripple_ring_rgba": [84, 92, 46, 200],
        "river_surface_anim": {
            "path": "assets/maps/lower_sewer/fx/sewer_water_surface.png",
            "res_path": "res://assets/maps/lower_sewer/fx/sewer_water_surface.png",
            "web_path": "/assets/maps/lower_sewer/fx/sewer_water_surface.png",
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
            "path": "assets/maps/lower_sewer/fx/sewer_water_ankle_rim.png",
            "res_path": "res://assets/maps/lower_sewer/fx/sewer_water_ankle_rim.png",
            "web_path": "/assets/maps/lower_sewer/fx/sewer_water_ankle_rim.png",
            "sha256": sha256_file(rim_path),
            "tiled_horizontal": True,
            "span_width_px": float(EXT_W),
            "frame_size_px": [rim_w, rim_h],
            "hframes": cols,
            "vframes": rows,
            "frame_count": n_frames,
            "ticks_per_frame": 6.0,
            "world_pos": [float(MAP_LEFT_X), SEWER_BED_Y - 8.0],
            "z_index": 31,
        },
        "splash_fx": {
            "path": "assets/maps/lower_sewer/fx/dirty_water_splash.png",
            "res_path": "res://assets/maps/lower_sewer/fx/dirty_water_splash.png",
            "web_path": "/assets/maps/lower_sewer/fx/dirty_water_splash.png",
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


def build_floating_debris_cfg() -> dict[str, Any]:
    """Mount 20 animated floating sewer debris items drifting downstream across 3600px."""
    dst_atlas = FX_DIR / "floating_debris_atlas.png"
    shutil.copy2(WEST_DEBRIS_SRC, dst_atlas)

    sprites_cfg = {
        "oil_drum": [8, 8, 108, 46],
        "trash_bag": [124, 8, 88, 55],
        "wood_raft": [220, 8, 116, 43],
        "car_tire": [344, 8, 94, 47],
        "bottles_cans": [446, 8, 76, 38],
        "capsule_scrap": [530, 8, 118, 55],
        "wet_cardboard": [656, 8, 92, 43],
        "algae_debris": [756, 8, 98, 36],
    }

    # 12 back-water lane items (wy = 776..848, z=-13) + 8 front-water lane items (wy = 955..1068, z=32)
    back_order = [
        ("algae_debris", -40.0, 782.0, 12.0, 2.2, 0.38, 1.8, 0.06, 0.88, False),
        ("trash_bag", 240.0, 826.0, 16.5, 3.4, 0.48, 3.2, 0.21, 0.86, False),
        ("oil_drum", 540.0, 792.0, 13.5, 2.8, 0.42, 2.6, 0.37, 0.90, True),
        ("bottles_cans", 840.0, 840.0, 18.5, 3.8, 0.54, 3.8, 0.52, 0.88, False),
        ("wood_raft", 1160.0, 804.0, 14.5, 2.9, 0.44, 2.5, 0.68, 0.90, False),
        ("car_tire", 1480.0, 836.0, 13.0, 2.7, 0.40, 2.3, 0.84, 0.88, True),
        ("wet_cardboard", 1780.0, 786.0, 16.0, 3.2, 0.47, 3.0, 0.14, 0.86, False),
        ("capsule_scrap", 2080.0, 824.0, 11.8, 2.4, 0.36, 2.0, 0.31, 0.92, False),
        ("algae_debris", 2380.0, 796.0, 12.2, 2.3, 0.39, 1.9, 0.49, 0.92, True),
        ("trash_bag", 2680.0, 842.0, 17.0, 3.5, 0.50, 3.4, 0.66, 0.88, True),
        ("bottles_cans", 2960.0, 798.0, 19.0, 3.9, 0.56, 4.0, 0.82, 0.90, True),
        ("oil_drum", 3220.0, 830.0, 13.2, 2.9, 0.41, 2.7, 0.95, 0.88, False),
    ]
    front_order = [
        ("bottles_cans", 120.0, 972.0, 21.0, 4.0, 0.54, 3.8, 0.11, 1.02, False),
        ("trash_bag", 560.0, 1038.0, 19.5, 3.7, 0.48, 3.4, 0.28, 1.00, True),
        ("wood_raft", 1020.0, 984.0, 18.0, 3.3, 0.45, 2.7, 0.44, 1.04, False),
        ("algae_debris", 1460.0, 1054.0, 15.5, 2.6, 0.40, 2.0, 0.60, 1.04, True),
        ("oil_drum", 1900.0, 992.0, 17.5, 3.4, 0.43, 2.9, 0.75, 1.02, True),
        ("car_tire", 2360.0, 1044.0, 17.0, 3.2, 0.42, 2.8, 0.90, 1.00, False),
        ("wet_cardboard", 2800.0, 978.0, 19.8, 3.8, 0.49, 3.5, 0.19, 1.00, False),
        ("capsule_scrap", 3180.0, 1048.0, 16.2, 3.0, 0.38, 2.4, 0.53, 1.02, True),
    ]

    items: list[dict[str, Any]] = []
    for idx, row in enumerate(back_order):
        sid, sx, by, spd, bamp, bfreq, tilt, ph, sc, fx = row
        items.append({
            "id": f"sewer_debris_back_{idx:02d}",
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
            "id": f"sewer_debris_front_{idx:02d}",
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

    return {
        "enabled": True,
        "atlas_path": "assets/maps/lower_sewer/fx/floating_debris_atlas.png",
        "atlas_res_path": "res://assets/maps/lower_sewer/fx/floating_debris_atlas.png",
        "atlas_web_path": "/assets/maps/lower_sewer/fx/floating_debris_atlas.png",
        "sha256": sha256_file(dst_atlas),
        "atlas_size_px": [1024, 192],
        "alpha_hardness_pct": 100.0,
        "texture_filter": "nearest",
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "z_index": -13,
        "front_z_index": 32,
        "waterline_ripple_rgba": [164, 166, 110, 168],
        "waterline_shadow_rgba": [20, 24, 12, 165],
        "sprites": sprites_cfg,
        "items": items,
    }


def build_ambient_smoke_cfg() -> dict[str, Any]:
    """Mount 10 subtle toxic sewer smoke plumes rising from all 3 side-culverts + deep sluice grate."""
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
    for ci, (cid, cx, cy, sc_mul, max_a) in enumerate(SMOKE_EMITTERS_WORLD):
        plumes.append({
            "id": f"{cid}_wavy_0",
            "sprite_id": "smoke_stink_wavy" if ci % 2 == 0 else "smoke_small_curl",
            "origin_pos": [round(cx - 12.0, 1), round(cy + 14.0, 1)],
            "rise_height_px": round(136.0 * sc_mul, 1),
            "drift_x_px": 14.0 if ci % 2 == 0 else -12.0,
            "duration_s": 4.2 + (ci % 3) * 0.45,
            "phase": round((ci * 0.19) % 1.0, 2),
            "scale_start": round(0.44 * sc_mul, 2),
            "scale_end": round(0.96 * sc_mul, 2),
            "sway_amp_px": 9.0,
            "sway_freq_hz": 0.44,
            "fade_in_frac": 0.20,
            "fade_out_frac": 0.38,
            "max_alpha": max_a,
            "flip_x": (ci % 2 == 1),
        })
        plumes.append({
            "id": f"{cid}_wisp_1",
            "sprite_id": "smoke_ribbon_wisp" if ci % 2 == 0 else "smoke_billow_mid",
            "origin_pos": [round(cx + 12.0, 1), round(cy + 8.0, 1)],
            "rise_height_px": round(156.0 * sc_mul, 1),
            "drift_x_px": -10.0 if ci % 2 == 0 else 16.0,
            "duration_s": 4.8 + (ci % 2) * 0.55,
            "phase": round((ci * 0.19 + 0.50) % 1.0, 2),
            "scale_start": round(0.40 * sc_mul, 2),
            "scale_end": round(0.90 * sc_mul, 2),
            "sway_amp_px": 11.0,
            "sway_freq_hz": 0.38,
            "fade_in_frac": 0.22,
            "fade_out_frac": 0.38,
            "max_alpha": round(max_a * 0.88, 2),
            "flip_x": (ci % 2 == 0),
        })
    return {
        "enabled": True,
        "atlas_path": "assets/maps/lower_sewer/fx/sewer_smoke_atlas.png",
        "atlas_res_path": "res://assets/maps/lower_sewer/fx/sewer_smoke_atlas.png",
        "atlas_web_path": "/assets/maps/lower_sewer/fx/sewer_smoke_atlas.png",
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
        txt = re.sub(r"compress/lossy_quality=[0-9.]+", f"compress/lossy_quality={quality}", txt)
    imp.write_text(txt, encoding="utf-8")


def main() -> None:
    sync_sources()

    # 1) Build 3600x1350 seamless stitched underground sewer panorama + 1920x1080 preview jpg
    pano, pano_qa = build_panorama_3600x1350()
    ext_png = MAP_DIR / "lower-sewer-extended.png"
    pano.save(ext_png, optimize=True)
    bg_jpg = MAP_DIR / "lower-sewer-bg.jpg"
    pano.resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract 960x128 tileset strip from mossy concrete & sewer water edge for terrain.json parity
    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((800, 910, 1760, 1038)).save(tileset_path)

    # Copy crisp 1px dust FX
    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(ALLEY_DUST_SRC, dst_dust)

    # 2) Build interactive sewer water, floating debris & culvert smoke FX
    water_cfg = build_sewer_water_assets(pano)
    debris_cfg = build_floating_debris_cfg()
    smoke_cfg = build_ambient_smoke_cfg()

    # 3) Write arena-stage.json (exact dimensions & camera vertical envelope of city_back_alley)
    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "lower_sewer",
        "display_name": "Hạ lưu cống ngầm",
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
                "spawn_y": 2220.0,
                "facing_left": True,
            },
            "right": None,
            "entrances": [
                {
                    "id": "to_bungel_city",
                    "target_map_id": "bungel_city",
                    "target_display_name": "Thành phố Bungel",
                    "subtitle": "Chạm / bấm bảng để trèo lên phố",
                    "world_x": 2890.0,
                    "header_world_x": 2890.0,
                    "portal_width_px": 220.0,
                    "portal_height_px": 220.0,
                    "header_elev_px": 320.0,
                    "reveal_distance_px": 20.0,
                    "click_only": True,
                    "arrow_dir": "up",
                    "spawn_x": -70.0,
                    "spawn_y": 955.0,
                    "facing_left": False,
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
            "background_path": "assets/maps/lower_sewer/lower-sewer-bg.jpg",
            "background_res_path": "res://assets/maps/lower_sewer/lower-sewer-bg.jpg",
            "background_web_path": "/assets/maps/lower_sewer/lower-sewer-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/lower_sewer/lower-sewer-extended.png",
                "background_res_path": "res://assets/maps/lower_sewer/lower-sewer-extended.png",
                "background_web_path": "/assets/maps/lower_sewer/lower-sewer-extended.png",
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
                    "max_cam_y": 595.0,
                    "sky_follow_ratio": 0.65,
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
            "ground_y": SEWER_BED_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": -100.0,
            "player_spawn_y": SEWER_BED_Y,
            "player_spawn_facing_left_x": 3180,
            "dummy_spawn_x": 1560,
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
                "min_y": -110,
                "max_y": int(SEWER_BED_Y),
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

    # 4) Write terrain.json
    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "lower_sewer",
        "display_name": "Hạ lưu cống ngầm",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/lower_sewer/lower-sewer-bg.jpg",
            "res_path": "res://assets/maps/lower_sewer/lower-sewer-bg.jpg",
            "web_path": "/assets/maps/lower_sewer/lower-sewer-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/lower_sewer/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/lower_sewer/tiles/ground_tileset.png",
            "web_path": "/assets/maps/lower_sewer/tiles/ground_tileset.png",
            "sha256": sha256_file(tileset_path),
            "tile_px": TILE_PX,
            "columns": 30,
            "rows": 4,
            "image_size_px": [960, 128],
            "alpha_hardness_pct": 100.0,
        },
        "ground": {
            "surface_y": SEWER_BED_Y,
            "surface_top_y": SEWER_BED_Y - 16.0,
            "render_scale": 2.0,
            "solid": True,
            "floor_profile": FLOOR_PROFILE,
        },
        "platforms": [],
        "dust_fx": {
            "path": "assets/maps/lower_sewer/fx/ground_dust.png",
            "res_path": "res://assets/maps/lower_sewer/fx/ground_dust.png",
            "web_path": "/assets/maps/lower_sewer/fx/ground_dust.png",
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
            "outer_rgba": [10, 12, 16, 86],
            "inner_rgba": [6, 8, 12, 124],
            "water_outer_rgba": [22, 26, 12, 88],
            "water_inner_rgba": [12, 16, 6, 128],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    report = {
        "map_id": "lower_sewer",
        "panorama": pano_qa,
        "waterline_world_y": WATERLINE_WORLD_Y,
        "sewer_bed_y": SEWER_BED_Y,
        "debris_items_count": len(debris_cfg["items"]),
        "smoke_plumes_count": len(smoke_cfg["plumes"]),
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
