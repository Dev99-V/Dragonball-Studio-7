#!/usr/bin/env python3
"""Build Trung tâm phía tây (`capsule_city_center` — Map 6) (`4800 x 1350`, Owner Approved v0.23.0) — Peaceful West Center Hub:

- 2 seamless panels (`4800 x 1350 px`, `left_x = -240`, `right_x = 4560`, `top_y = -210`, `bottom_y = 1140`):
  - Left/Mid (`ix = 0..2400`, `wx = -240..2160`): Capsule West Center via `local:codex-cli` (0d API), Dragon Ball martial-arts
    gi clothing-shop emblem on the far-left dome building, continuous white elevated monorail bridge behind the tall palm next to
    the teal mushroom tower, standard Capsule City palm trees, ZERO streetlamps, flat Map 5 flagstone sidewalk + red-white curb +
    zero-blur red-brick flowerbed foreground (`iy = 1140..1350`).
  - Center/Right (`ix = 2400..4800`, `wx = 2160..4560`): Modern futuristic Capsule-City glass dome World Martial Arts Tournament
    Stadium + modern teal-glass/gold archway gate with iconic carved horned Oni demon mask crest (`wx = 2870.0`, `header_elev_px = 264.0`
    -> `Đại hội võ thuật`, click-only `<= 20px`), preserving 100% of the wide palm-lined stone entrance walkway (`lối đi vào`),
    a matching modern Capsule registration kiosk (`tòa báo danh`, open empty reception counter for future NPC + matching mini Oni crest)
    placed immediately right of the entrance beside the right palm tree, and the rear urban Capsule City district leading toward
    `Bãi sau thành phố`.
- Color calibration: Exact `-15%` overall HSV saturation reduction (`S * 0.85`) applied cleanly to both the map panorama
  and ambient flying hovercars so tones are calm, balanced, and cohesive without glare/oversaturation.
- Flat interactive walkway: `wy = 889.0` (`iy = 1099`) across the full `4800px` width matching Map 5 `Trung tâm thành phố Capsule`.
- Foreground streetlamps: DISABLED (`foreground_props.enabled = false`, `0` streetlamps).
- Ambient Flying Traffic (`AmbientTrafficLayer`, `z_index = -25`, `1 Draw Call`):
  - 4 crisp hovercars packed into 1 Nearest PNG atlas (`assets/maps/capsule_city_center/fx/flying_cars_atlas.png`)
    looping across 7 smooth open-sky trajectories.
- Peaceful Safe Zone: `peaceful_zone = true`, `monsters_enabled = false` (Son Goku SSJ1 toggle allowed; skills/PK/boss blocked).
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "capsule_city_center"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
FINAL_PRE_SAT_SOURCE = SOURCE_DIR / "capsule_city_center_final_pre_sat_4800x1350.png"

MAP_LEFT_X = -240
MAP_RIGHT_X = 4560
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
EXT_W = MAP_RIGHT_X - MAP_LEFT_X   # 4800
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y   # 1350

TILE_PX = 32
GAMEPLAY_SCALE = 2.0
BASE_GROUND_Y = 889.0
SATURATION_SCALE = 0.85  # Owner 2026-12-03: exact -15% overall color saturation reduction

FLOOR_PROFILE = [
    {"x": float(MAP_LEFT_X), "y": BASE_GROUND_Y},
    {"x": float(MAP_RIGHT_X), "y": BASE_GROUND_Y},
]

# Exact Modern Futuristic Capsule-City Tournament Gate symmetry axis measured on v5:
# outer pillars ix=2945..3275, circular golden emblem & glass double-door seam ix=3110 -> world_x = 3110 - 240 = 2870.0
ARENA_ENTRANCE_WX = 2870.0


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def reduce_hsv_saturation_rgb(img: Image.Image, scale: float = SATURATION_SCALE) -> Image.Image:
    """Exact HSV saturation scaling preserving 100% Hue and Value/luminance crispness."""
    hsv = np.array(img.convert("HSV"), dtype=np.float32)
    hsv[..., 1] = np.clip(np.round(hsv[..., 1] * scale), 0, 255)
    return Image.fromarray(hsv.astype(np.uint8), mode="HSV").convert("RGB")


def reduce_hsv_saturation_rgba(img: Image.Image, scale: float = SATURATION_SCALE) -> Image.Image:
    """Apply exact HSV saturation scaling to RGBA sprite while preserving 100% binary alpha untouched."""
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    alpha = rgba[..., 3]
    rgb_scaled = np.array(reduce_hsv_saturation_rgb(Image.fromarray(rgba[..., :3], mode="RGB"), scale=scale), dtype=np.uint8)
    out = np.zeros_like(rgba)
    out[..., :3] = rgb_scaled
    out[..., 3] = alpha
    out[alpha == 0] = 0
    return Image.fromarray(out, mode="RGBA")


def build_final_panorama_4800() -> tuple[Image.Image, float, float]:
    ensure_gdignore(SOURCE_DIR)
    raw_img = Image.open(FINAL_PRE_SAT_SOURCE).convert("RGB")
    s_before = float(np.array(raw_img.convert("HSV"), dtype=np.float32)[..., 1].mean())
    final_img = reduce_hsv_saturation_rgb(raw_img, scale=SATURATION_SCALE)
    s_after = float(np.array(final_img.convert("HSV"), dtype=np.float32)[..., 1].mean())
    return final_img, s_before, s_after


def build_flying_cars_atlas() -> dict[str, Any]:
    """Harmonize 4-car Nearest PNG atlas (`256x64`, 100% binary alpha) by -15% saturation and configure 7 sky lanes."""
    FX_DIR.mkdir(parents=True, exist_ok=True)
    atlas_path = FX_DIR / "flying_cars_atlas.png"
    src_cars = Image.open(SOURCE_DIR / "flying_cars_atlas.png").convert("RGBA")
    cal_cars = reduce_hsv_saturation_rgba(src_cars, scale=SATURATION_SCALE)
    cal_cars.save(atlas_path, optimize=True)

    # Exact measured tight sprite regions in 256x64 atlas (1px safety pad, 100% binary alpha)
    # All 4 extracted hovercars naturally face LEFT -> flip_x=False moves Left, flip_x=True moves Right!
    sprites_meta = {
        "car_yellow_large": [6, 19, 39, 25],
        "car_orange_red": [53, 23, 31, 17],
        "car_white_saucer": [92, 25, 22, 13],
        "car_orange_sleek": [122, 25, 27, 14],
    }

    lanes = [
        {
            "id": "lane_yellow_p1_high",
            "sprite_id": "car_yellow_large",
            "start_pos": [2380.0, 52.0],
            "end_pos": [-180.0, 26.0],
            "duration_s": 21.0,
            "phase": 0.38,
            "scale": 2.25,
            "flip_x": False,
            "bob_amp_px": 4.2,
            "bob_freq_hz": 0.55,
            "fade_frac": 0.14,
            "max_alpha": 1.0,
        },
        {
            "id": "lane_orange_p1_mid",
            "sprite_id": "car_orange_red",
            "start_pos": [-140.0, 128.0],
            "end_pos": [2580.0, 96.0],
            "duration_s": 23.0,
            "phase": 0.45,
            "scale": 2.05,
            "flip_x": True,
            "bob_amp_px": 3.4,
            "bob_freq_hz": 0.65,
            "fade_frac": 0.14,
            "max_alpha": 0.98,
        },
        {
            "id": "lane_white_center_cruise",
            "sprite_id": "car_white_saucer",
            "start_pos": [3120.0, 174.0],
            "end_pos": [420.0, 146.0],
            "duration_s": 27.0,
            "phase": 0.52,
            "scale": 1.95,
            "flip_x": False,
            "bob_amp_px": 2.6,
            "bob_freq_hz": 0.72,
            "fade_frac": 0.16,
            "max_alpha": 0.94,
        },
        {
            "id": "lane_orange2_p1_lower",
            "sprite_id": "car_orange_sleek",
            "start_pos": [520.0, 212.0],
            "end_pos": [2660.0, 184.0],
            "duration_s": 25.0,
            "phase": 0.36,
            "scale": 1.90,
            "flip_x": True,
            "bob_amp_px": 2.8,
            "bob_freq_hz": 0.68,
            "fade_frac": 0.15,
            "max_alpha": 0.94,
        },
        {
            "id": "lane_yellow_p2_arena",
            "sprite_id": "car_yellow_large",
            "start_pos": [1920.0, 48.0],
            "end_pos": [4500.0, 24.0],
            "duration_s": 22.0,
            "phase": 0.28,
            "scale": 2.05,
            "flip_x": True,
            "bob_amp_px": 4.0,
            "bob_freq_hz": 0.58,
            "fade_frac": 0.14,
            "max_alpha": 0.98,
        },
        {
            "id": "lane_white_p2_high",
            "sprite_id": "car_white_saucer",
            "start_pos": [4480.0, 22.0],
            "end_pos": [2120.0, 50.0],
            "duration_s": 26.0,
            "phase": 0.46,
            "scale": 1.85,
            "flip_x": False,
            "bob_amp_px": 2.4,
            "bob_freq_hz": 0.76,
            "fade_frac": 0.16,
            "max_alpha": 0.92,
        },
        {
            "id": "lane_orange_p2_right",
            "sprite_id": "car_orange_red",
            "start_pos": [4520.0, 96.0],
            "end_pos": [2420.0, 70.0],
            "duration_s": 20.0,
            "phase": 0.22,
            "scale": 1.95,
            "flip_x": False,
            "bob_amp_px": 3.2,
            "bob_freq_hz": 0.64,
            "fade_frac": 0.15,
            "max_alpha": 0.96,
        },
    ]

    return {
        "enabled": True,
        "atlas_path": atlas_path.relative_to(ROOT).as_posix(),
        "atlas_res_path": f"res://{atlas_path.relative_to(ROOT).as_posix()}",
        "atlas_web_path": "/" + atlas_path.relative_to(ROOT).as_posix(),
        "sha256": sha256_file(atlas_path),
        "atlas_size_px": [256, 64],
        "alpha_hardness_pct": 100.0,
        "texture_filter": "nearest",
        "z_index": -25,
        "sprites": sprites_meta,
        "lanes": lanes,
    }


def build_ground_tileset_and_dust(full_u8: np.ndarray) -> tuple[dict[str, Any], dict[str, Any]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)

    top_half = full_u8[1070:1134, 600:1560].copy()
    bot_half = full_u8[1222:1286, 600:1560].copy()
    slab = np.concatenate([top_half, bot_half], axis=0)
    rgba = np.zeros((128, 960, 4), dtype=np.uint8)
    rgba[:, :, :3] = slab
    rgba[:, :, 3] = 255
    ts_path = TILES_DIR / "ground_tileset.png"
    Image.fromarray(rgba).save(ts_path, optimize=True)
    ts_info = {
        "path": ts_path.relative_to(ROOT).as_posix(),
        "res_path": f"res://{ts_path.relative_to(ROOT).as_posix()}",
        "web_path": "/" + ts_path.relative_to(ROOT).as_posix(),
        "sha256": sha256_file(ts_path),
        "tile_px": TILE_PX,
        "columns": 30,
        "rows": 4,
        "image_size_px": [960, 128],
        "alpha_hardness_pct": 100.0,
    }

    fw, fh, frames = 32, 20, 6
    dust_sheet = Image.new("RGBA", (fw * frames, fh), (0, 0, 0, 0))
    base_stone = np.median(full_u8[1050:1135, 600:1800].reshape(-1, 3).astype(np.float32), axis=0)
    c_dark = tuple(int(v) for v in np.clip(base_stone * 0.48, 0, 255)) + (255,)
    c_mid = tuple(int(v) for v in np.clip(base_stone * 0.80, 0, 255)) + (255,)
    c_lit = tuple(int(v) for v in np.clip(base_stone * 1.02, 0, 255)) + (255,)
    puffs = [
        [(10, 15, 3), (21, 15, 3), (15, 16, 2)],
        [(8, 14, 4), (23, 14, 4), (12, 16, 2), (19, 16, 2)],
        [(6, 12, 4), (25, 12, 4), (10, 15, 3), (21, 15, 3)],
        [(4, 11, 3), (27, 11, 3), (8, 14, 2), (23, 14, 2)],
        [(3, 10, 2), (28, 10, 2), (7, 15, 1), (24, 15, 1)],
        [(2, 9, 1), (29, 9, 1)],
    ]
    for fi, pf in enumerate(puffs):
        tile = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        d = ImageDraw.Draw(tile)
        for px, py, rad in pf:
            d.ellipse((px - rad - 1, py - rad - 1, px + rad + 1, py + rad + 1), fill=c_dark)
        for px, py, rad in pf:
            d.ellipse((px - rad, py - rad, px + rad, py + rad), fill=c_mid if fi >= 3 else c_lit)
        dust_sheet.paste(tile, (fi * fw, 0))
    dust_path = FX_DIR / "ground_dust.png"
    dust_sheet.save(dust_path, optimize=True)
    dust_info = {
        "path": dust_path.relative_to(ROOT).as_posix(),
        "res_path": f"res://{dust_path.relative_to(ROOT).as_posix()}",
        "web_path": "/" + dust_path.relative_to(ROOT).as_posix(),
        "sha256": sha256_file(dust_path),
        "frame_size_1x_px": [fw, fh],
        "frame_count": frames,
        "tick_hz": 60,
        "ticks_per_frame": 3,
        "scale": GAMEPLAY_SCALE,
        "anchor_1x_px": [16, 17],
    }
    return ts_info, dust_info


def build_registration_booth_overlay(full_u8: np.ndarray) -> dict[str, Any]:
    from scipy import ndimage
    FX_DIR.mkdir(parents=True, exist_ok=True)
    x0, y0, x1, y1 = 3510, 836, 3746, 974
    crop_rgb = full_u8[y0:y1, x0:x1].copy()
    sub = crop_rgb.astype(np.float32)
    r, g, b = sub[..., 0], sub[..., 1], sub[..., 2]
    brown = (r > b + 30.0) & (g > b + 10.0) & (b < 88.0) & (g < 168.0) & (r > 55.0)
    lbl, _ = ndimage.label(brown)
    seed_lbl = lbl[890 - y0, 3628 - x0]
    hole = ndimage.binary_fill_holes(lbl == seed_lbl)
    ys, xs = np.where(hole)
    overlay = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
    overlay[..., :3] = crop_rgb
    overlay[..., 3] = 255
    overlay[hole, :] = 0
    ov_path = FX_DIR / "registration_booth_overlay.png"
    Image.fromarray(overlay, mode="RGBA").save(ov_path, optimize=True)
    return {
        "enabled": True,
        "window_rect_px": [int(x0 + xs.min() - 240), int(y0 + ys.min() - 210), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)],
        "glass_mode": "open_ticket_counter",
        "glass_overlay_path": ov_path.relative_to(ROOT).as_posix(),
        "glass_overlay_res_path": f"res://{ov_path.relative_to(ROOT).as_posix()}",
        "glass_overlay_web_path": "/" + ov_path.relative_to(ROOT).as_posix(),
        "glass_overlay_sha256": sha256_file(ov_path),
        "glass_overlay_pos": [float(x0 - 240), float(y0 - 210)],
        "glass_overlay_size": [int(x1 - x0), int(y1 - y0)],
        "glass_overlay_z_index": -15,
        "npc_z_index": -16,
        "npcs": [
            {
                "id": "npc_ghi_danh",
                "display_name": "Ghi danh Đại hội",
                "tres_res_path": "res://assets/maps/capsule_city_center/npcs/npc_ghi_danh/npc_ghi_danh.tres",
                "clip": "idle",
                "pos": [3388.0, 742.0],
                "scale": 0.94,
                "anchor_px": [80.0, 144.0],
                "flip_h": False,
                "z_index": -16,
            }
        ],
    }


def main() -> None:
    # Remove unused streetlamp atlas & import from capsule_city_center/fx/ since streetlamps were removed per Owner 2026-12-03
    for stale in (FX_DIR / "streetlamp_atlas.png", FX_DIR / "streetlamp_atlas.png.import"):
        if stale.is_file():
            stale.unlink()

    full_img, s_before, s_after = build_final_panorama_4800()
    assert full_img.size == (EXT_W, EXT_H), f"Expected {(EXT_W, EXT_H)}, got {full_img.size}"
    full_u8 = np.array(full_img, dtype=np.uint8)

    ext_path = MAP_DIR / "capsule-city-center-extended.png"
    full_img.save(ext_path, format="PNG", optimize=True)

    bg_jpg_path = MAP_DIR / "capsule-city-center-bg.jpg"
    full_img.crop((0, 0, 2400, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(
        bg_jpg_path, format="JPEG", quality=93
    )

    ts_info, dust_info = build_ground_tileset_and_dust(full_u8)
    traffic_info = build_flying_cars_atlas()
    booth_info = build_registration_booth_overlay(full_u8)

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "capsule_city_center",
        "display_name": "Trung tâm phía tây",
        "monsters_enabled": False,
        "peaceful_zone": True,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "capsule_city",
                "target_display_name": "Trung tâm thành phố Capsule",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": 6820.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "",
                "target_display_name": "Bãi sau thành phố",
                "pending_next_map": True,
                "pending_notice": "◆ Khu vực Bãi sau thành phố sắp mở!",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": -120.0,
                "facing_left": False,
            },
            "entrances": [
                {
                    "id": "budokai_arena_entrance",
                    "world_x": ARENA_ENTRANCE_WX,
                    "header_world_x": ARENA_ENTRANCE_WX,
                    "header_elev_px": 264.0,
                    "arrow_dir": "up",
                    "portal_width_px": 240.0,
                    "portal_height_px": 150.0,
                    "target_map_id": "budokai_lobby",
                    "target_display_name": "Đại hội võ thuật",
                    "spawn_x": 1192.0,
                    "facing_left": False,
                },
                {
                    "id": "budokai_registration_npc",
                    "world_x": 3388.0,
                    "header_world_x": 3388.0,
                    "header_elev_px": 382.0,
                    "arrow_dir": "down",
                    "portal_width_px": 180.0,
                    "portal_height_px": 150.0,
                    "target_map_id": "",
                    "target_display_name": "Ghi danh Đại hội",
                    "subtitle": "Chạm bảng để đăng ký thi đấu",
                    "interaction_action": "open_budokai_registration_npc",
                    "click_only": True,
                    "reveal_distance_px": 20.0,
                },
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
            "tile_px": 32,
        },
        "map": {
            "background_path": bg_jpg_path.relative_to(ROOT).as_posix(),
            "background_res_path": f"res://{bg_jpg_path.relative_to(ROOT).as_posix()}",
            "background_web_path": "/" + bg_jpg_path.relative_to(ROOT).as_posix(),
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg_path),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "background_path": ext_path.relative_to(ROOT).as_posix(),
                "background_res_path": f"res://{ext_path.relative_to(ROOT).as_posix()}",
                "background_web_path": "/" + ext_path.relative_to(ROOT).as_posix(),
                "sha256": sha256_file(ext_path),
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
                "interactive_water": {"enabled": False},
                "ambient_traffic": traffic_info,
                "vip_booth": booth_info,
                "foreground_props": {
                    "enabled": False,
                    "placements": [],
                },
                "foreground_trees": {
                    "path": "",
                    "res_path": "",
                    "web_path": "",
                    "z_index": -15,
                    "scale": [1.0, 1.0],
                    "placements": [],
                    "auxiliary_props": {
                        "path": "",
                        "res_path": "",
                        "web_path": "",
                        "z_index": -19,
                        "placements": [],
                    },
                },
            },
        },
        "gameplay": {
            "ground_y": BASE_GROUND_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": -120,
            "player_spawn_facing_left_x": 4440,
            "dummy_spawn_x": 640,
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
                "max_y": 889,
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

    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "capsule_city_center",
        "display_name": "Trung tâm phía tây",
        "backdrop": {
            "mode": "original_jpg",
            "path": bg_jpg_path.relative_to(ROOT).as_posix(),
            "res_path": f"res://{bg_jpg_path.relative_to(ROOT).as_posix()}",
            "web_path": "/" + bg_jpg_path.relative_to(ROOT).as_posix(),
            "sha256": sha256_file(bg_jpg_path),
        },
        "tileset": ts_info,
        "ground": {
            "surface_y": BASE_GROUND_Y,
            "surface_top_y": BASE_GROUND_Y - 16.0,
            "render_scale": GAMEPLAY_SCALE,
            "solid": True,
            "floor_profile": FLOOR_PROFILE,
        },
        "platforms": [],
        "dust_fx": dust_info,
        "interactive_water": {"enabled": False},
        "contact_shadow": {
            "enabled": True,
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [22, 24, 30, 58],
            "inner_rgba": [14, 16, 22, 82],
        },
    }

    (MAP_DIR / "arena-stage.json").write_text(json.dumps(stage_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    sat_delta_pct = (s_after / max(1e-6, s_before) - 1.0) * 100.0
    print(
        f"[OK] Built Trung tâm phía tây (capsule_city_center, approved_official): {EXT_W}x{EXT_H}, "
        f"bg_sha={stage_doc['map']['extended_map']['sha256'][:12]}, "
        f"HSV_S={s_before:.1f}->{s_after:.1f} ({sat_delta_pct:+.1f}%), "
        f"streetlamps=0, cars={len(traffic_info['lanes'])} lanes, arena_wx={ARENA_ENTRANCE_WX}"
    )


if __name__ == "__main__":
    main()
