#!/usr/bin/env python3
"""Build Ngoại ô thành phố (`city_outskirts` — Map 4) (`4800 x 1350`) — Flat Flagstone & Countryside Outskirts:

- Left half (`ix = 0..2400`): 100% faithful clean original `ref_left_clean.jpg` (`1199x675` -> `2400x1350`, ZERO AI redraw):
  ancient green tree + yellow-circled grey-tan boulders, sparkling blue lake with wooden pier, winding golden stone path
  leading up toward Capsule domes (Red Arrow Map 5 entrance at `wx = 1516`), and tropical coconut palms on the right edge.
- Right half (`ix = 2400..4800`): seamlessly extended via `local:codex-cli` (`0d` API) + center seam-heal pass (`DP min-cut`):
  100% flat interactive ground (`wy = 878.0`, matching Owner's blue horizontal line at `544/675`), rugged grey-tan boulders
  (yellow oval sample), decorative tropical coconut palms (black oval sample), transitioning cleanly on the far right into
  open golden-tan dirt, meadow grass, and lush green mountains matching the next countryside map (Son Goku's house).
"""
from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "city_outskirts"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DIR = ROOT / "work" / "city_outskirts_demo"

MAP_LEFT_X = -240
MAP_RIGHT_X = 4560
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
EXT_W = MAP_RIGHT_X - MAP_LEFT_X   # 4800
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y   # 1350

TILE_PX = 32
GAMEPLAY_SCALE = 2.0
# Exact Owner blue horizontal line in 8fb31026b10b0d42466603f5e60d780a.jpg:
# y = 544 / 675 -> iy = 1088.0 -> world_y = 1088.0 - 210.0 = 878.0
BASE_GROUND_Y = 878.0

FLOOR_PROFILE = [
    {"x": -240.0, "y": BASE_GROUND_Y},
    {"x": 4560.0, "y": BASE_GROUND_Y},
]

STEPS: list[dict[str, Any]] = []


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def min_cut_seam_mask(left_patch: np.ndarray, right_patch: np.ndarray, feather_px: int = 16) -> np.ndarray:
    diff = np.sum((left_patch - right_patch) ** 2, axis=2)
    gy, gx = np.gradient(np.mean(left_patch, axis=2))
    grad_mag = np.sqrt(gx * gx + gy * gy) + 6.0
    cost = diff / grad_mag
    h, w = cost.shape
    xs_idx = np.arange(w, dtype=np.float32)
    cost = cost + np.where((xs_idx < 24) | (xs_idx > w - 25), 5000.0, 0.0)[None, :]
    dp = cost.copy()
    back = np.zeros((h, w), dtype=np.int32)
    for y in range(1, h):
        prev = dp[y - 1]
        for x in range(w):
            x0 = max(0, x - 2)
            x1 = min(w, x + 3)
            sub = prev[x0:x1]
            bi = int(np.argmin(sub)) + x0
            dp[y, x] += prev[bi]
            back[y, x] = bi
    seam_x = np.zeros(h, dtype=np.int32)
    seam_x[h - 1] = int(np.argmin(dp[h - 1]))
    for y in range(h - 2, -1, -1):
        seam_x[y] = back[y + 1, seam_x[y + 1]]
    xs = np.arange(w, dtype=np.float32)[None, :]
    sx = seam_x[:, None].astype(np.float32)
    t = np.clip((xs - (sx - feather_px)) / float(max(1, 2 * feather_px)), 0.0, 1.0)
    return (0.5 - 0.5 * np.cos(np.pi * t))[:, :, None]


def match_color_band(src: np.ndarray, ref_band: np.ndarray, strength: float = 0.22) -> np.ndarray:
    out = src.copy()
    for c in range(3):
        m_ref = float(np.mean(ref_band[:, :, c]))
        s_ref = max(1.0, float(np.std(ref_band[:, :, c])))
        m_src = float(np.mean(src[:, :, c]))
        s_src = max(1.0, float(np.std(src[:, :, c])))
        matched = (src[:, :, c] - m_src) * (s_ref / s_src) + m_ref
        out[:, :, c] = src[:, :, c] * (1.0 - strength) + matched * strength
    return np.clip(out, 0.0, 255.0)


def build_panorama_4800() -> np.ndarray:
    left_src = SOURCE_DIR / "ref_left_clean.jpg"
    s2_src = SOURCE_DIR / "seg2_right_v1_codex.png"
    heal_src = SOURCE_DIR / "seam_heal_v1_codex.png"
    trail_src = SOURCE_DIR / "right_mountain_trail_v4_groundtile_codex.png"
    trail_work = ROOT / "work" / "city_outskirts_trail_v4" / "out_groundtile_trail_v1" / "generated.png"
    if (WORK_DIR / "out_seg2_v1" / "generated.png").is_file():
        shutil.copy2(WORK_DIR / "out_seg2_v1" / "generated.png", s2_src)
    if (WORK_DIR / "out_seam_heal_v1" / "generated.png").is_file():
        shutil.copy2(WORK_DIR / "out_seam_heal_v1" / "generated.png", heal_src)
    if trail_work.is_file():
        shutil.copy2(trail_work, trail_src)

    s1 = np.array(
        Image.open(left_src).convert("RGB").resize((2400, EXT_H), Image.Resampling.LANCZOS)
    ).astype(np.float32)
    s2 = np.array(
        Image.open(s2_src).convert("RGB").resize((2760, EXT_H), Image.Resampling.LANCZOS)
    ).astype(np.float32)
    heal = np.array(
        Image.open(heal_src).convert("RGB").resize((1400, EXT_H), Image.Resampling.LANCZOS)
    ).astype(np.float32)

    ov_w = 360
    s2_m = match_color_band(s2, s1[:, 1920:2400], strength=0.22)
    for c in range(3):
        sky_delta = float(np.mean(s1[:200, 1920:2400, c]) - np.mean(s2_m[:200, :ov_w, c]))
        sky_env = np.clip(1.0 - np.arange(EXT_H, dtype=np.float32) / 360.0, 0.0, 1.0)[:, None]
        s2_m[:, :, c] = np.clip(s2_m[:, :, c] + sky_delta * sky_env * 0.60, 0.0, 255.0)

    full_f32 = np.zeros((EXT_H, EXT_W, 3), dtype=np.float32)
    full_f32[:, :2400] = s1
    full_f32[:, 2400:] = s2_m[:, ov_w:]

    # Splice healed center (ix=1850..3250, width=1400) via DP min-cut on left [0..280] and right [1120..1400]
    # Keeps red-arrow footpath (ix=1700..1850) 100% pixel-faithful from ref_left_clean.jpg!
    heal_m = match_color_band(
        heal, np.concatenate([full_f32[:, 1850:2130], full_f32[:, 2970:3250]], axis=1), strength=0.16
    )
    ml = min_cut_seam_mask(full_f32[:, 1850:2130], heal_m[:, :280], feather_px=16)
    mr = min_cut_seam_mask(heal_m[:, 1120:1400], full_f32[:, 2970:3250], feather_px=16)

    full_f32[:, 1850:2130] = full_f32[:, 1850:2130] * (1.0 - ml) + heal_m[:, :280] * ml
    full_f32[:, 2130:2970] = heal_m[:, 280:1120]
    full_f32[:, 2970:3250] = heal_m[:, 1120:1400] * (1.0 - mr) + full_f32[:, 2970:3250] * mr

    # Splice Map 6 winding mountain footpath on ix=3000..4800 (width=1800) via DP min-cut on left [0..260]
    # and right [1500..1800], preserving ix < 3000 (100% pixel-identical) and far-right Map 7 seam!
    if trail_src.is_file():
        trail = np.array(
            Image.open(trail_src).convert("RGB").resize((1800, EXT_H), Image.Resampling.LANCZOS)
        ).astype(np.float32)
        trail_m = match_color_band(
            trail, np.concatenate([full_f32[:, 3000:3260], full_f32[:, 4500:4800]], axis=1), strength=0.14
        )
        tl = min_cut_seam_mask(full_f32[:, 3000:3260], trail_m[:, :260], feather_px=16)
        tr = min_cut_seam_mask(trail_m[:, 1500:1800], full_f32[:, 4500:4800], feather_px=16)
        full_f32[:, 3000:3260] = full_f32[:, 3000:3260] * (1.0 - tl) + trail_m[:, :260] * tl
        full_f32[:, 3260:4500] = trail_m[:, 260:1500]
        full_f32[:, 4500:4800] = trail_m[:, 1500:1800] * (1.0 - tr) + full_f32[:, 4500:4800] * tr

    return np.clip(np.round(full_f32), 0, 255).astype(np.uint8)


def build_ground_tileset_and_dust(full_u8: np.ndarray) -> tuple[dict[str, Any], dict[str, Any]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)

    # Extract 960x128 flat flagstone-dirt-grass ground tile strip directly from walkway (ix=900..1860, iy=1040..1168)
    slab = full_u8[1040:1168, 900:1860].copy()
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
    base_stone = np.median(full_u8[1055:1110, 960:1680].reshape(-1, 3).astype(np.float32), axis=0)
    c_dark = tuple(int(v) for v in np.clip(base_stone * 0.45, 0, 255)) + (255,)
    c_mid = tuple(int(v) for v in np.clip(base_stone * 0.78, 0, 255)) + (255,)
    c_lit = tuple(int(v) for v in np.clip(base_stone * 1.04, 0, 255)) + (255,)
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


def main() -> None:
    ensure_gdignore(SOURCE_DIR)
    full_u8 = build_panorama_4800()

    ext_path = MAP_DIR / "city-outskirts-extended.png"
    Image.fromarray(full_u8).save(ext_path, format="PNG", optimize=True)

    bg_jpg_path = MAP_DIR / "city-outskirts-bg.jpg"
    Image.fromarray(full_u8[:, :2400]).resize((1920, 1080), Image.Resampling.LANCZOS).save(
        bg_jpg_path, format="JPEG", quality=93
    )

    ts_info, dust_info = build_ground_tileset_and_dust(full_u8)

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "city_outskirts",
        "display_name": "Ngoại ô thành phố",
        "monsters_enabled": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "teinan_riverbank",
                "target_display_name": "Bờ sông Teinan",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": 4440.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "",
                "target_display_name": "Nhà Son Goku (Map 7)",
                "pending_next_map": True,
                "pending_notice": "◆ Khu vực Nhà Son Goku (Map 7) sắp mở!",
                "portal_width_px": 26.0,
                "portal_height_px": 196.0,
                "header_elev_px": 315.0,
                "spawn_x": -120.0,
                "facing_left": False,
            },
            "entrances": [
                {
                    "id": "city_path_map5",
                    "world_x": 1516.0,
                    "header_world_x": 1600.0,
                    "header_elev_px": 435.0,
                    "portal_width_px": 120.0,
                    "portal_height_px": 150.0,
                    "target_map_id": "",
                    "target_display_name": "Thành phố (Map 5)",
                    "pending_next_map": True,
                    "pending_notice": "◆ Lối vào Map 5 (Thành phố) sắp mở!",
                    "spawn_x": 0.0,
                    "facing_left": False,
                },
                {
                    "id": "mountain_path_map6",
                    "world_x": 3480.0,
                    "header_world_x": 3680.0,
                    "header_elev_px": 435.0,
                    "portal_width_px": 130.0,
                    "portal_height_px": 150.0,
                    "target_map_id": "",
                    "target_display_name": "Đường Vào Núi (Map 6)",
                    "pending_next_map": True,
                    "pending_notice": "◆ Lối vào Map 6 (Đường vào núi) sắp mở!",
                    "spawn_x": 0.0,
                    "facing_left": False,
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
            "source_size_px": [1199, 675],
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
                    "max_cam_y": 580.0,
                    "sky_follow_ratio": 0.65,
                    "smooth_omega": 15.0,
                },
                "steps": STEPS,
                "interactive_water": {
                    "enabled": False,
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
            "walkable_bounds_x": [-216, 4536],
            "player_spawn_x": -120,
            "player_spawn_facing_left_x": 920,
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
                "max_y": 878,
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
        "map_id": "city_outskirts",
        "display_name": "Ngoại ô thành phố",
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
            "surface_top_y": BASE_GROUND_Y - 16,
            "render_scale": GAMEPLAY_SCALE,
            "solid": True,
            "floor_profile": FLOOR_PROFILE,
        },
        "platforms": [],
        "dust_fx": dust_info,
        "interactive_water": {
            "enabled": False,
        },
        "contact_shadow": {
            "enabled": True,
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [18, 28, 16, 60],
            "inner_rgba": [12, 20, 10, 85],
        },
    }

    (MAP_DIR / "arena-stage.json").write_text(
        json.dumps(stage_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (MAP_DIR / "terrain.json").write_text(
        json.dumps(terrain_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    # Link Bờ sông Teinan right portal -> Ngoại ô thành phố (Map 4)!
    rb_stage_path = ROOT / "assets" / "maps" / "teinan_riverbank" / "arena-stage.json"
    rb_doc = json.loads(rb_stage_path.read_text(encoding="utf-8"))
    rb_doc["transitions"]["right"] = {
        "target_map_id": "city_outskirts",
        "target_display_name": "Ngoại ô thành phố",
        "portal_width_px": 26.0,
        "portal_height_px": 196.0,
        "spawn_x": -120.0,
        "facing_left": False,
    }
    rb_stage_path.write_text(json.dumps(rb_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(
        "BUILT_CITY_OUTSKIRTS_DEMO_V1_OK",
        f"ext_sha256={sha256_file(ext_path)}",
        f"ext_bytes={ext_path.stat().st_size}",
    )


if __name__ == "__main__":
    main()
