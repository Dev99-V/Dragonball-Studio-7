#!/usr/bin/env python3
"""Build Sảnh chờ ghi danh Đại hội võ thuật (`budokai_lobby` v3 — 100% Single-Shot Seamless, Zero Stitching) (`2400 x 1350`):

- Eliminates 100% of v2 stitched wing artifacts (no pasted pillars, no flat-to-dome ceiling breaks,
  no chopped benches, no blurred floor tile seams!) by rendering directly from the single cohesive
  hand-crafted Dragon Ball anime lobby scene (`assets/maps/budokai_lobby/source/lobby_v2_center_raw.jpg`, 1376x768)
  at aspect-preserving 1.744x LANCZOS (`2400 x 1340` + 10px clean bottom floor continuation -> exact `2400 x 1350`).
- Balanced proportions relative to ~125 px Hero (`Son Goku` / `Tapion` @ 1.0x):
  - Right waiting benches: ~118 px total backrest height (< 125 px Hero), ~45 px seat cushion height (knee level).
  - Left holographic registration kiosk: natural waist-high counter + glowing tournament bracket screen.
  - Center main double glass doors with Oni-mask crest (looking out to West Center palm avenue):
    centered at `ix = 1192` (`world_x = 1192.0`), where players spawn right on the red entrance carpet (`wy = 890.0`).
- Transitions (Owner 2026-12-04):
  - NO manual entrance portal to `budokai_arena` (fighters transition AUTOMATICALLY via Budokai Tournament matchmaking).
  - Single click-only proximity (`<= 20px`) exit portal at the CENTER glass doors (`world_x = 1192.0`) returning to
    `capsule_city_center` (`wx = 2870.0`).
- Peaceful Safe Zone: `peaceful_zone = true`, `monsters_enabled = false` (Son Goku SSJ1 toggle allowed; PK/skills blocked).
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "budokai_lobby"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DEMO_DIR = ROOT / "work" / "budokai_demo"

SRC_CENTER_V2 = SOURCE_DIR / "lobby_v2_center_raw.jpg"

MAP_LEFT_X = 0
MAP_RIGHT_X = 2400
MAP_TOP_Y = -270
MAP_BOTTOM_Y = 1080
EXT_W = MAP_RIGHT_X - MAP_LEFT_X   # 2400
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y   # 1350

TILE_PX = 32
GAMEPLAY_SCALE = 2.0
# Owner black ground line (`Screenshot 2026-12-04 123641.png`, y=458 -> world_y=968.5):
# Cleanly IN FRONT OF all waiting benches, red door carpet & registration kiosk along foreground tile grout line!
BASE_GROUND_Y = 968.0
# Door horizontal center in source 1376x768 is x=683.5 -> * 1.744186 = ix 1192 -> world_x = 1192.0!
CENTER_ENTRANCE_WX = 1192.0

FLOOR_PROFILE = [
    {"x": float(MAP_LEFT_X), "y": BASE_GROUND_Y},
    {"x": float(MAP_RIGHT_X), "y": BASE_GROUND_Y},
]


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def build_seamless_lobby_2400() -> tuple[Image.Image, dict[str, float]]:
    """Build 100% single-shot seamless 2400x1350 lobby directly from `lobby_v2_center_raw.jpg` (ZERO stitching!)."""
    ensure_gdignore(SOURCE_DIR)
    if not SRC_CENTER_V2.exists():
        raise FileNotFoundError(f"Missing lobby center source: {SRC_CENTER_V2}")

    src = Image.open(SRC_CENTER_V2).convert("RGB")
    rw, rh = src.size  # 1376 x 768
    sc = float(EXT_W) / float(rw)  # 1.744186
    nh = int(round(rh * sc))       # 1340
    resized = np.array(src.resize((EXT_W, nh), Image.Resampling.LANCZOS), dtype=np.uint8)

    canvas = np.zeros((EXT_H, EXT_W, 3), dtype=np.uint8)
    canvas[0:nh, :] = resized
    # Cleanly extend final 10px bottom stone floor edge by repeating the unobstructed bottom tile row
    if nh < EXT_H:
        canvas[nh:EXT_H, :] = resized[nh - 1:nh, :]

    # Measure exact back-right bench height in output pixels (source y=604..672 = 68px -> * 1.744 = ~118.6px < 125px Goku)
    bench_h_px = round(68.0 * sc, 1)
    seat_h_px = round(26.0 * sc, 1)
    door_center_ix = round(683.5 * sc, 1)
    mat_center_iy = round(664.0 * sc, 1)
    metrics = {
        "scale": round(sc, 4),
        "bench_height_px": bench_h_px,
        "bench_seat_height_px": seat_h_px,
        "door_center_ix": door_center_ix,
        "mat_center_iy": mat_center_iy,
        "floor_iy": int(BASE_GROUND_Y - MAP_TOP_Y),
        "stitch_seams": 0,
    }
    return Image.fromarray(canvas, mode="RGB"), metrics


def build_tileset_and_dust(bg_u8: np.ndarray) -> tuple[dict[str, Any], dict[str, Any]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)

    bg_im = Image.fromarray(bg_u8, mode="RGB")
    tiles = [
        bg_im.crop((920, 1200, 952, 1232)).convert("RGBA"),
        bg_im.crop((1420, 1200, 1452, 1232)).convert("RGBA"),
        bg_im.crop((1160, 1250, 1192, 1282)).convert("RGBA"),
        bg_im.crop((620, 1240, 652, 1272)).convert("RGBA"),
    ]
    sheet = Image.new("RGBA", (TILE_PX * len(tiles), TILE_PX), (0, 0, 0, 0))
    for i, t in enumerate(tiles):
        ta = np.array(t, dtype=np.uint8)
        ta[:, :, 3] = 255
        sheet.paste(Image.fromarray(ta, mode="RGBA"), (i * TILE_PX, 0))
    ts_path = TILES_DIR / "ground_tileset.png"
    sheet.save(ts_path, optimize=True)
    ts_info = {
        "path": ts_path.relative_to(ROOT).as_posix(),
        "res_path": f"res://{ts_path.relative_to(ROOT).as_posix()}",
        "web_path": "/" + ts_path.relative_to(ROOT).as_posix(),
        "sha256": sha256_file(ts_path),
        "tile_px": TILE_PX,
        "columns": len(tiles),
        "rows": 1,
        "image_size_px": [TILE_PX * len(tiles), TILE_PX],
        "alpha_hardness_pct": 100.0,
    }

    fw, fh, frames = 32, 20, 6
    dust_sheet = Image.new("RGBA", (fw * frames, fh), (0, 0, 0, 0))
    base_stone = np.median(bg_u8[1180:1300, 900:1500].reshape(-1, 3).astype(np.float32), axis=0)
    c_dark = tuple(int(v) for v in np.clip(base_stone * 0.52, 0, 255)) + (255,)
    c_mid = tuple(int(v) for v in np.clip(base_stone * 0.80, 0, 255)) + (255,)
    c_lit = tuple(int(v) for v in np.clip(base_stone * 1.00, 0, 255)) + (255,)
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
    MAP_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DEMO_DIR.mkdir(parents=True, exist_ok=True)

    bg_img, metrics = build_seamless_lobby_2400()
    bg_path = MAP_DIR / "budokai-lobby-extended.png"
    bg_img.save(bg_path, optimize=True)
    bg_img.resize((1600, 900), Image.Resampling.LANCZOS).save(WORK_DEMO_DIR / "qa_lobby_v3_full.jpg", quality=92)

    bg_u8 = np.array(bg_img, dtype=np.uint8)
    ts_info, dust_info = build_tileset_and_dust(bg_u8)

    transitions = {
        "left": None,
        "right": None,
        "entrances": [
            {
                "id": "capsule_city_center_exit",
                "world_x": CENTER_ENTRANCE_WX,
                "header_world_x": CENTER_ENTRANCE_WX,
                "header_elev_px": 310.0,
                "arrow_dir": "down",
                "portal_width_px": 280.0,
                "portal_height_px": 150.0,
                "target_map_id": "capsule_city_center",
                "target_display_name": "Trung tâm phía tây",
                "spawn_x": 2870.0,
                "facing_left": False,
                "click_only": True,
                "reveal_distance_px": 20.0,
            },
            {
                "id": "budokai_bracket_kiosk",
                "world_x": 430.0,
                "header_world_x": 430.0,
                "header_elev_px": 350.0,
                "arrow_dir": "up",
                "portal_width_px": 340.0,
                "portal_height_px": 200.0,
                "target_map_id": "",
                "target_display_name": "Bảng đấu Đại hội",
                "interaction_action": "open_budokai_bracket",
                "click_only": True,
                "reveal_distance_px": 120.0,
            },
            {
                "id": "budokai_live_tv",
                "world_x": 1950.0,
                "header_world_x": 1950.0,
                "header_elev_px": 360.0,
                "arrow_dir": "up",
                "portal_width_px": 340.0,
                "portal_height_px": 200.0,
                "target_map_id": "",
                "target_display_name": "Tivi Trực Tiếp",
                "interaction_action": "enter_budokai_spectator",
                "click_only": True,
                "reveal_distance_px": 140.0,
            },
        ],
    }

    terrain_doc = {
        "schema": "dr7-studio.map_terrain.v2",
        "map_id": "budokai_lobby",
        "display_name": "Sảnh chờ ghi danh",
        "art_source": "modern_budokai_lobby_demo_v3_seamless",
        "approved_by_owner": True,
        "demo_status": "pending_owner_human_test",
        "fixed_single_view": False,
        "has_transition_header": True,
        "monsters_enabled": False,
        "peaceful_zone": True,
        "budokai_lobby": True,
        "transitions": transitions,
        "backdrop": {
            "mode": "original_jpg",
            "bg_path": bg_path.relative_to(ROOT).as_posix(),
            "bg_res_path": f"res://{bg_path.relative_to(ROOT).as_posix()}",
            "bg_web_path": "/" + bg_path.relative_to(ROOT).as_posix(),
            "sha256": sha256_file(bg_path),
            "image_size_px": [EXT_W, EXT_H],
            "world_bounds": {
                "left_x": MAP_LEFT_X,
                "right_x": MAP_RIGHT_X,
                "top_y": MAP_TOP_Y,
                "bottom_y": MAP_BOTTOM_Y,
            },
        },
        "viewport": {"width": 1920, "height": 1080, "ppu_reference": 64, "tile_px": TILE_PX},
        "ground": {
            "ground_y": BASE_GROUND_Y,
            "surface_top_y": round(BASE_GROUND_Y - 16.0, 1),
            "render_scale": int(GAMEPLAY_SCALE),
            "floor_profile": FLOOR_PROFILE,
        },
        "tileset": ts_info,
        "ground_dust": dust_info,
        "platforms": [],
        "npc_slots": [
            {
                "id": "budokai_registration_desk",
                "label": "Quầy ghi danh Đại hội",
                "world_x": 450.0,
                "floor_y": BASE_GROUND_Y,
                "status": "empty_ready_for_npc",
            }
        ],
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "budokai_lobby",
        "display_name": "Sảnh chờ ghi danh",
        "approved_by_owner": True,
        "demo_status": "pending_owner_human_test",
        "fixed_single_view": False,
        "has_transition_header": True,
        "monsters_enabled": False,
        "peaceful_zone": True,
        "budokai_lobby": True,
        "transitions": transitions,
        "viewport": {
            "width": 1920,
            "height": 1080,
            "reference_device": "Redmi K70E (2460x1080)",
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
            "background_path": bg_path.relative_to(ROOT).as_posix(),
            "background_res_path": f"res://{bg_path.relative_to(ROOT).as_posix()}",
            "background_web_path": "/" + bg_path.relative_to(ROOT).as_posix(),
            "source_size_px": [EXT_W, EXT_H],
            "sha256": sha256_file(bg_path),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "enabled": True,
                "approved_by_owner": True,
                "demo_status": "pending_owner_human_test",
                "background_path": bg_path.relative_to(ROOT).as_posix(),
                "background_res_path": f"res://{bg_path.relative_to(ROOT).as_posix()}",
                "background_web_path": "/" + bg_path.relative_to(ROOT).as_posix(),
                "sha256": sha256_file(bg_path),
                "image_size_px": [EXT_W, EXT_H],
                "world_bounds": {
                    "left_x": MAP_LEFT_X,
                    "right_x": MAP_RIGHT_X,
                    "top_y": MAP_TOP_Y,
                    "bottom_y": MAP_BOTTOM_Y,
                },
                "camera_vertical_follow": {
                    "enabled": True,
                    "min_top_y": MAP_TOP_Y,
                    "max_top_y": 0,
                },
                "steps": [],
            },
        },
        "gameplay": {
            "ground_y": BASE_GROUND_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": CENTER_ENTRANCE_WX,
            "player_spawn_facing_left_x": CENTER_ENTRANCE_WX,
            "dummy_spawn_x": 1680,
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
                "min_y": 120,
                "max_y": int(BASE_GROUND_Y),
                "default_y": 540,
                "screen_middle_y": 520,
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

    # Lossy WebP Q=0.90 for hand-painted backdrop (keeps Web/APK crisp & lightweight)
    imp_p = bg_path.with_name(bg_path.name + ".import")
    if imp_p.exists():
        txt = imp_p.read_text(encoding="utf-8")
        txt = txt.replace("compress/mode=0", "compress/mode=1")
        if "compress/lossy_quality=" not in txt:
            txt = txt.replace("compress/mode=1", "compress/mode=1\ncompress/lossy_quality=0.9")
        imp_p.write_text(txt, encoding="utf-8")

    print(
        json.dumps(
            {
                "status": "ok",
                "map_id": "budokai_lobby",
                "size_px": [EXT_W, EXT_H],
                "bg_sha256": sha256_file(bg_path),
                "player_spawn_x": CENTER_ENTRANCE_WX,
                "metrics": metrics,
            },
            indent=2,
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()
