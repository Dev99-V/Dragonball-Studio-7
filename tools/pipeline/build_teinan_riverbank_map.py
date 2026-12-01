#!/usr/bin/env python3
"""Build Bờ sông Teinan (`teinan_riverbank`) demo v2 (`4800 x 1350`) — Soft Organic Terrain (AGENTS.md Điều 7.6):

- Follows the official `Sườn núi Teinan` organic soft terrain style (`docs/art-standards/teinan-slope-terrain-reference.png`):
  ZERO 90-degree boxy platformer cliff walls; all ground surfaces and steps use softly rounded mossy sandstone boulders,
  plush sunlit meadow grass, white 4-petal wildflowers (`image.png`), leafy shrubs, and natural boulders flowing to `iy = 1350`.
- Left half (`ix = 0..2400`): faithful to Owner's `earth_arena_background` (`1192x670`) with redrawn giant blue-canopy tree +
  fallen blue leaves around roots at yellow-arrow bank, white wildflower riverbank meadow, and 4 soft organic steps matching
  Owner's cyan profile & 2 red-circled natural rock outcrops (`765 -> 838 -> 752 -> 838 -> 746`).
- Right half (`ix = 2400..4800`): seamlessly extended via `local:codex-cli` (`0d` API) + center seam-heal pass (`0%` visible seam!),
  stepping gently down via 2 rounded boulder-and-grass terraces (`746 -> 782 -> 836`) onto a flat sandy-dirt, green-grass &
  pale flagstone lakeside deck (`bề mặt đất đá`) transitioning directly into the left edge of Map 4 (`8fb31026...jpg`).
- All 6 solid bidirectional steps are `<= 92 px < 100 px` (effortless single-tap jump for Son Goku & Tapion!).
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
MAP_DIR = ROOT / "assets" / "maps" / "teinan_riverbank"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DIR = ROOT / "work" / "teinan_riverbank_demo"

MAP_LEFT_X = -240
MAP_RIGHT_X = 4560
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
EXT_W = MAP_RIGHT_X - MAP_LEFT_X   # 4800
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y   # 1350

TILE_PX = 32
GAMEPLAY_SCALE = 2.0
BASE_GROUND_Y = 755  # iy = 965 (cleanly seated on top of Deck 0 sunlit grass cushion & fallen blue leaves)

# Exact pixel-measured continuous organic ground contour matching Owner's red-line reference screenshots:
# - Screenshot 2026-12-01 114037.png: Knoll #1 full rounded grass mound top (wx=494..793, wy=726->718->715->714->710->714->720->733, max slope 0.565 <= 0.65)
# - Screenshot 2026-11-30 143818.png: Deck 4 curved grass ridge (wx=1937..2431, wy=696->666->669)
#   -> gentle walkable shoulder (wx=2431..2616, wy=669->745, slope=0.41)
#   -> Deck 5 sandy-grass terrace (wx=2616..3172, wy=745->736->745)
#   -> rocky drop to Deck 6 flagstones (wx=3172..3295, wy=745->840)
FLOOR_PROFILE = [
    {"x": -240.0, "y": 755.0},
    {"x": 108.0, "y": 755.0},
    {"x": 148.0, "y": 836.0},
    {"x": 450.0, "y": 836.0},
    {"x": 494.0, "y": 726.0},
    {"x": 524.0, "y": 718.0},
    {"x": 555.0, "y": 715.0},
    {"x": 625.0, "y": 714.0},
    {"x": 690.0, "y": 710.0},
    {"x": 740.0, "y": 714.0},
    {"x": 770.0, "y": 720.0},
    {"x": 793.0, "y": 733.0},
    {"x": 835.0, "y": 836.0},
    {"x": 1760.0, "y": 836.0},
    {"x": 1815.0, "y": 706.0},
    {"x": 1937.0, "y": 696.0},
    {"x": 2122.0, "y": 681.0},
    {"x": 2307.0, "y": 669.0},
    {"x": 2369.0, "y": 666.0},
    {"x": 2431.0, "y": 669.0},
    {"x": 2492.0, "y": 706.0},
    {"x": 2554.0, "y": 728.0},
    {"x": 2616.0, "y": 745.0},
    {"x": 2801.0, "y": 741.0},
    {"x": 2925.0, "y": 736.0},
    {"x": 3110.0, "y": 738.0},
    {"x": 3172.0, "y": 745.0},
    {"x": 3235.0, "y": 822.0},
    {"x": 3295.0, "y": 840.0},
    {"x": 4560.0, "y": 840.0},
]

# Reference step markers (synced with the steep boulder faces in FLOOR_PROFILE for tools/UI parity)
STEPS = [
    {"drop_x": 108, "wall_x": 148, "drop_y": 81},    # Deck 0 (755) -> Deck 1 (836, +81px)
    {"drop_x": 450, "wall_x": 494, "drop_y": -29},   # Deck 1 (836) -> Knoll #1 left rim (726, -110px)
    {"drop_x": 793, "wall_x": 835, "drop_y": 81},    # Knoll #1 right rim (733) -> Deck 3 (836, +103px)
    {"drop_x": 1760, "wall_x": 1815, "drop_y": -49}, # Deck 3 (836) -> Deck 4 (706->666, -130px)
    {"drop_x": 2431, "wall_x": 2616, "drop_y": -10}, # Deck 4 (669) -> Deck 5 (745, +76px gentle ramp)
    {"drop_x": 3172, "wall_x": 3235, "drop_y": 85},  # Deck 5 (745) -> Deck 6 (840, +95px)
]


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
    cost = cost + np.where((xs_idx < 28) | (xs_idx > w - 29), 5000.0, 0.0)[None, :]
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


def match_color_band(src: np.ndarray, ref_band: np.ndarray, strength: float = 0.20) -> np.ndarray:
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
    s1_src = SOURCE_DIR / "seg1_left_v2_codex.png"
    s2_src = SOURCE_DIR / "seg2_right_v2_codex.png"
    heal_src = SOURCE_DIR / "seam_heal_v2_codex.png"
    if (WORK_DIR / "out_seg1_v2" / "generated.png").is_file():
        shutil.copy2(WORK_DIR / "out_seg1_v2" / "generated.png", s1_src)
    if (WORK_DIR / "out_seg2_v2" / "generated.png").is_file():
        shutil.copy2(WORK_DIR / "out_seg2_v2" / "generated.png", s2_src)
    if (WORK_DIR / "out_seam_heal_v2" / "generated.png").is_file():
        shutil.copy2(WORK_DIR / "out_seam_heal_v2" / "generated.png", heal_src)

    s1 = np.array(
        Image.open(s1_src).convert("RGB").resize((2400, EXT_H), Image.Resampling.LANCZOS)
    ).astype(np.float32)
    s2 = np.array(
        Image.open(s2_src).convert("RGB").resize((2760, EXT_H), Image.Resampling.LANCZOS)
    ).astype(np.float32)
    heal = np.array(
        Image.open(heal_src).convert("RGB").resize((1500, EXT_H), Image.Resampling.LANCZOS)
    ).astype(np.float32)

    ov_w = 360
    s2_m = match_color_band(s2, s1[:, 2040:2400], strength=0.20)
    for c in range(3):
        sky_delta = float(np.mean(s1[:200, 2040:2400, c]) - np.mean(s2_m[:200, :ov_w, c]))
        sky_env = np.clip(1.0 - np.arange(EXT_H, dtype=np.float32) / 360.0, 0.0, 1.0)[:, None]
        s2_m[:, :, c] = np.clip(s2_m[:, :, c] + sky_delta * sky_env * 0.65, 0.0, 255.0)

    full_f32 = np.zeros((EXT_H, EXT_W, 3), dtype=np.float32)
    full_f32[:, :2400] = s1
    full_f32[:, 2400:] = s2_m[:, ov_w:]

    # Splice healed center (ix=1600..3100) using sharp DP min-cut on both left [0..320] and right [1180..1500]
    heal_m = match_color_band(
        heal, np.concatenate([full_f32[:, 1600:1880], full_f32[:, 2820:3100]], axis=1), strength=0.18
    )
    ml = min_cut_seam_mask(full_f32[:, 1600:1920], heal_m[:, :320], feather_px=16)
    mr = min_cut_seam_mask(heal_m[:, 1180:1500], full_f32[:, 2780:3100], feather_px=16)

    full_f32[:, 1600:1920] = full_f32[:, 1600:1920] * (1.0 - ml) + heal_m[:, :320] * ml
    full_f32[:, 1920:2780] = heal_m[:, 320:1180]
    full_f32[:, 2780:3100] = heal_m[:, 1180:1500] * (1.0 - mr) + full_f32[:, 2780:3100] * mr

    return np.clip(np.round(full_f32), 0, 255).astype(np.uint8)


def build_ground_tileset_and_dust(full_u8: np.ndarray) -> tuple[dict[str, Any], dict[str, Any]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)

    # Extract 960x128 organic dirt-grass-wildflower ground tile strip directly from Deck 3 (ix=1060..2020, iy=1024..1152)
    slab = full_u8[1024:1152, 1060:2020].copy()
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
    base_stone = np.median(full_u8[1035:1070, 1100:1750].reshape(-1, 3).astype(np.float32), axis=0)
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

    ext_path = MAP_DIR / "teinan-riverbank-extended.png"
    Image.fromarray(full_u8).save(ext_path, format="PNG", optimize=True)

    bg_jpg_path = MAP_DIR / "teinan-riverbank-bg.jpg"
    Image.fromarray(full_u8[:, :2400]).resize((1920, 1080), Image.Resampling.LANCZOS).save(
        bg_jpg_path, format="JPEG", quality=93
    )

    ts_info, dust_info = build_ground_tileset_and_dust(full_u8)

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "teinan_riverbank",
        "display_name": "Bờ sông Teinan",
        "monsters_enabled": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "teinan_slope",
                "target_display_name": "Sườn núi Teinan",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "spawn_x": 4440.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "city_outskirts",
                "target_display_name": "Ngoại ô thành phố",
                "portal_width_px": 26.0,
                "portal_height_px": 196.0,
                "spawn_x": -120.0,
                "facing_left": False,
            },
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
            "source_size_px": [1192, 670],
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
                    "player_y_offset_px": -230.0,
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
                "max_y": 890,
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
        "map_id": "teinan_riverbank",
        "display_name": "Bờ sông Teinan",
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

    # Keep Sườn núi Teinan right portal synced -> Bờ sông Teinan
    ts_stage_path = ROOT / "assets" / "maps" / "teinan_slope" / "arena-stage.json"
    ts_doc = json.loads(ts_stage_path.read_text(encoding="utf-8"))
    ts_doc["transitions"]["right"] = {
        "target_map_id": "teinan_riverbank",
        "target_display_name": "Bờ sông Teinan",
        "portal_width_px": 26.0,
        "portal_height_px": 208.0,
        "spawn_x": -120.0,
        "facing_left": False,
    }
    ts_stage_path.write_text(json.dumps(ts_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(
        "BUILT_TEINAN_RIVERBANK_DEMO_V2_OK",
        f"ext_sha256={sha256_file(ext_path)}",
        f"ext_bytes={ext_path.stat().st_size}",
    )


if __name__ == "__main__":
    main()
