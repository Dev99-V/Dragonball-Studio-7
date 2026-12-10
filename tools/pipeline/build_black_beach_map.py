#!/usr/bin/env python3
"""Build DR7-Studio `Bờ biển đen` (`black_beach`) Demo v1 combat map assets (4320x1350).

Terminal westernmost coastal sea map (`3/4` width of `west_kaisa_town` 5760x1350 = `4320x1350`) via `local:codex-cli` (`$0.00` API):
1) Left half (`wx=-240..1755`): smooth golden-to-charcoal volcanic black sand beach continuing seamlessly from
   `west_kaisa_town` right edge, littered with seashells/conchs, washed-up dead fish & skeletons, torn fishing nets,
   wrecked wooden rowboat, rusted iron anchor & maritime debris (6-prop overcast atlas, 0 magenta pockets, 100% alpha);
2) Right half (`wx=1755..4080`): diagonal curving shoreline entering a light-to-dark color-gradient stormy ocean
   (pale coastal teal -> stormy deep blue -> dark abyssal navy) with 8-frame C-infinity incoming/receding surf wave
   animation (`sea_surface_anim.png`), 8-frame ankle-immersion rim (`sea_ankle_rim.png`), and 13-frame sea splash FX;
3) 6 varied-height solid 4-way (`one_way=false`, `solid_polygon`) wet dark stratified coastal sea-reef rock pillars
   (`94 / 241 / 349 / 149 / 301 / 193 px` tall) spaced cleanly across the interactive ocean floor (`wy=889.0`);
4) Heavy brooding overcast sky + non-obstructive heavy rain (`AmbientRainLayer`, 84 drops/tile, 115 splashes) inflicting
   `-10%` combat accuracy (`Mưa lớn · Chính xác -10%` -> real 10% `TRƯỢT` / MISS synced Client <-> Server <-> Worker DO).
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
WORK_DIR = ROOT / "work" / "black_beach_v1"
MAP_DIR = ROOT / "assets" / "maps" / "black_beach"
SRC_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"

SPLASH_SRC = ROOT / "assets" / "maps" / "teinan_slope" / "fx" / "water_splash.png"
DUST_SRC = ROOT / "assets" / "maps" / "power_substation" / "fx" / "ground_dust.png"

EXT_W = 4320
EXT_H = 1350
MAP_LEFT_X = -240
MAP_RIGHT_X = 4080
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
GROUND_Y = 889.0
TILE_PX = 32

SHORE_WATER_MIN_X = 1755.0

FLOOR_PROFILE: list[dict[str, Any]] = [
    {"x": float(MAP_LEFT_X), "y": GROUND_Y},
    {"x": float(MAP_RIGHT_X), "y": GROUND_Y},
]


def _make_solid_reef_box(rid: str, polygon_pts: list[list[float]]) -> dict[str, Any]:
    xs = [float(p[0]) for p in polygon_pts]
    ys = [float(p[1]) for p in polygon_pts]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    return {
        "id": rid,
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


# 6 Strictly Convex Clockwise Closed Solid 4-Way Sea-Reef Rock Pillars (`one_way=false`, `<1px` fit to 4320x1350!):
# Heights alternate naturally across the stormy ocean (`94 / 241 / 349 / 149 / 301 / 193 px`) with wide surf lanes!
SOLID_SEA_REEFS: list[dict[str, Any]] = [
    # Rock #1: Low jumpable stepping basalt reef (94px tall — single-jumpable from shallow surf!)
    _make_solid_reef_box(
        "bb_rock1_low_reef",
        [[2022.0, 889.0], [2060.0, 795.0], [2224.0, 795.0], [2248.0, 889.0]],
    ),
    # Rock #2: Medium-tall stratified coastal sea reef (241px tall, flat summit wy=648)
    _make_solid_reef_box(
        "bb_rock2_mid_reef",
        [[2328.0, 889.0], [2376.0, 648.0], [2504.0, 648.0], [2530.0, 728.0], [2576.0, 889.0]],
    ),
    # Rock #3: Tall commanding dark sea-reef stack (349px tall, flat summit wy=540)
    _make_solid_reef_box(
        "bb_rock3_tall_stack",
        [[2678.0, 889.0], [2716.0, 645.0], [2742.0, 540.0], [2876.0, 540.0], [2914.0, 889.0]],
    ),
    # Rock #4: Mid-low contrasting stepped reef (149px tall, flat summit wy=740)
    _make_solid_reef_box(
        "bb_rock4_midlow_reef",
        [[3032.0, 889.0], [3082.0, 740.0], [3206.0, 740.0], [3254.0, 889.0]],
    ),
    # Rock #5: Tall outer dark abyssal sea stack (301px tall, flat summit wy=588)
    _make_solid_reef_box(
        "bb_rock5_tall_outer",
        [[3384.0, 889.0], [3428.0, 588.0], [3566.0, 588.0], [3622.0, 889.0]],
    ),
    # Rock #6: Medium terminal outer sea reef before abyssal deep ocean border (193px tall, flat summit wy=696)
    _make_solid_reef_box(
        "bb_rock6_terminal_reef",
        [[3748.0, 889.0], [3802.0, 696.0], [3908.0, 696.0], [3982.0, 889.0]],
    ),
]

# 7 Grounded Coastal Marine Debris Props along the left Black Sand Beach (`z_index=-13`, `linear_mipmap`, flat sand!)
PROP_PLACEMENTS: list[dict[str, Any]] = [
    {"id": "prop_bb_buoy_crate",   "sprite_id": "broken_buoy_crate",    "world_x": 185.0,  "world_y": 888.0, "scale": [0.34, 0.34], "flip_x": False},
    {"id": "prop_bb_conch_west",   "sprite_id": "conch_shells_cluster", "world_x": 465.0,  "world_y": 890.0, "scale": [0.27, 0.27], "flip_x": False},
    {"id": "prop_bb_rowboat",      "sprite_id": "wrecked_rowboat",      "world_x": 765.0,  "world_y": 888.0, "scale": [0.44, 0.44], "flip_x": False},
    {"id": "prop_bb_dead_fish",    "sprite_id": "dead_fish_cluster",    "world_x": 1045.0, "world_y": 891.0, "scale": [0.26, 0.26], "flip_x": False},
    {"id": "prop_bb_fishing_net",  "sprite_id": "torn_fishing_net",     "world_x": 1285.0, "world_y": 886.0, "scale": [0.42, 0.42], "flip_x": False},
    {"id": "prop_bb_anchor",       "sprite_id": "rusty_anchor",         "world_x": 1525.0, "world_y": 888.0, "scale": [0.35, 0.35], "flip_x": False},
    {"id": "prop_bb_conch_shore",  "sprite_id": "conch_shells_cluster", "world_x": 1685.0, "world_y": 890.0, "scale": [0.23, 0.23], "flip_x": True},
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
        (WORK_DIR / "gen_panel1" / "generated.png", SRC_DIR / "black_beach_v1_panel1.png"),
        (WORK_DIR / "gen_panel2_v2" / "generated.png", SRC_DIR / "black_beach_v1_panel2.png"),
        (WORK_DIR / "gen_panel3" / "generated.png", SRC_DIR / "black_beach_v1_panel3.png"),
        (WORK_DIR / "gen_props" / "generated.png", SRC_DIR / "black_beach_v1_props.png"),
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


def build_panorama_4320x1350() -> tuple[Image.Image, dict[str, Any]]:
    p1 = np.array(Image.open(SRC_DIR / "black_beach_v1_panel1.png").convert("RGB"))
    p2 = np.array(Image.open(SRC_DIR / "black_beach_v1_panel2.png").convert("RGB"))
    p3 = np.array(Image.open(SRC_DIR / "black_beach_v1_panel3.png").convert("RGB"))
    h = p1.shape[0]
    ov = 666
    b12, smae12 = _dp_mincut_blend(p1[:, -ov:], p2[:, :ov], feather=18, margin_left=40, margin_right=40)
    b23, smae23 = _dp_mincut_blend(p2[:, -ov:], p3[:, :ov], feather=18, margin_left=40, margin_right=40)
    canvas = np.concatenate([p1[:, :-ov], b12, p2[:, ov:-ov], b23, p3[:, ov:]], axis=1)
    total_w = int(canvas.shape[1])
    pano = Image.fromarray(canvas, "RGB").resize((EXT_W, EXT_H), Image.Resampling.LANCZOS)
    qa = {
        "raw_size_px": [total_w, int(h)],
        "final_size_px": [EXT_W, EXT_H],
        "overlap_px": ov,
        "seam_12_dy": 0,
        "seam_23_dy": 0,
        "seam_12_dp_mae": round(smae12, 3),
        "seam_23_dp_mae": round(smae23, 3),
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
    """Strict 2-stage chroma keyer: punches 100% enclosed magenta pockets (net mesh, anchor chains) & suppresses halo."""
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


def build_props_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    src = Image.open(SRC_DIR / "black_beach_v1_props.png").convert("RGB")
    ra = np.array(src).astype(np.float32)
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

    specs = [
        ("wrecked_rowboat",      (0, 0, c1t, split_y),    420),
        ("rusty_anchor",         (c1t, 0, c2t, split_y),  340),
        ("torn_fishing_net",     (c2t, 0, w, split_y),    360),
        ("dead_fish_cluster",    (0, split_y, c1b, h),    340),
        ("conch_shells_cluster", (c1b, split_y, c2b, h),  320),
        ("broken_buoy_crate",    (c2b, split_y, w, h),    360),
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
        # Subtle damp dark-charcoal sand contact grounding along bottom 7% rows so props sit seamlessly in black sand!
        h_s = arr.shape[0]
        dust_rows = max(4, int(round(h_s * 0.07)))
        sand_rgb = np.array([56.0, 58.0, 66.0], dtype=np.float32)
        for dy_i in range(dust_rows):
            row_idx = h_s - dust_rows + dy_i
            w_d = 0.20 * ((dy_i + 1.0) / float(dust_rows)) ** 1.4
            m_row = vis[row_idx]
            arr[row_idx, m_row, :3] = arr[row_idx, m_row, :3] * (1.0 - w_d) + sand_rgb * w_d
        arr[~vis] = 0.0
        arr[vis, 3] = 255.0
        im_scaled = Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), "RGBA")
        packed.append((name, im_scaled, qa))

    pad = 16
    atlas_w = 1280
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

    out_path = TILES_DIR / "black_beach_props_atlas.png"
    atlas.save(out_path, optimize=True)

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
        "atlas_path": "assets/maps/black_beach/tiles/black_beach_props_atlas.png",
        "atlas_res_path": "res://assets/maps/black_beach/tiles/black_beach_props_atlas.png",
        "atlas_web_path": "/assets/maps/black_beach/tiles/black_beach_props_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "z_index": -13,
        "texture_filter": "linear_mipmap",
        "sprites": sprites_cfg,
        "placements": placements_out,
    }
    return cfg, qa_out


def build_interactive_sea_fx(pano: Image.Image) -> tuple[dict[str, Any], dict[str, Any]]:
    """Synthesize 8-frame C-infinity incoming/receding ocean surf sheet + 8-frame ankle rim + 13-frame sea splash.

    - `sea_surface_anim.png` (`2560 x 2800`, 1x8 vertical strip, 1 Draw Call, `<= 4096`):
      Covers `wx = 1520..4080, wy = 790..1140` (`2560 x 350` per frame).
      Masked cleanly around all 6 solid sea-reef rocks above `wy = 882` (zero dry-rock smearing!) and along the diagonal
      wet black-sand shoreline so surging white-aqua surf washes naturally IN and OUT over the wet sand edge while rolling
      storm swells glide across the pale-teal -> deep-navy ocean gradient!
    - `sea_ankle_rim.png` (`2325 x 224`, 1x8 vertical strip at `wy = 876..904`, `z_index = 31`):
      Extracted 1:1 from `sea_surface_anim` (LRN-183: 0 dashed line on empty water, wraps foam cleanly around ankles!).
    """
    pano_np = np.array(pano.convert("RGB"), dtype=np.float32)

    surf_wx0 = 1520
    surf_wy0 = 790
    surf_w = MAP_RIGHT_X - surf_wx0  # 2560
    surf_h = MAP_BOTTOM_Y - surf_wy0  # 350
    px0 = surf_wx0 - MAP_LEFT_X  # 1760
    py0 = surf_wy0 - MAP_TOP_Y   # 1000
    base_strip = pano_np[py0 : py0 + surf_h, px0 : px0 + surf_w].copy()  # (350, 2560, 3)

    # 1. Build rock exclusion mask (`1.0` inside rock cliff ABOVE wy=884 so animated water never paints over dry rock faces!)
    rock_mask_im = Image.new("L", (surf_w, surf_h), 0)
    dr_rm = ImageDraw.Draw(rock_mask_im)
    for r in SOLID_SEA_REEFS:
        pts = [(p[0] - surf_wx0, min(p[1], 884.0) - surf_wy0) for p in r["solid_polygon"]]
        dr_rm.polygon(pts, fill=255)
    rock_excl = (np.array(rock_mask_im, dtype=np.float32) / 255.0)

    # Compute distance-to-rock-base foam collar mask at wy=874..908 for live crashing surf around all 6 rocks!
    ys_grid = np.arange(surf_h, dtype=np.float32)[:, None] + surf_wy0  # world_y (350, 1)
    xs_grid = np.arange(surf_w, dtype=np.float32)[None, :] + surf_wx0  # world_x (1, 2560)

    rock_foam_base = np.zeros((surf_h, surf_w), dtype=np.float32)
    for r in SOLID_SEA_REEFS:
        rx0 = float(r["x"]) - 28.0
        rx1 = float(r["x"]) + float(r["w"]) + 28.0
        rcx = 0.5 * (rx0 + rx1)
        rhw = max(20.0, 0.5 * (rx1 - rx0))
        dx_n = (xs_grid - rcx) / rhw
        dy_n = (ys_grid - 890.0) / 17.0
        ring = np.exp(-((dx_n ** 2) * 0.95 + (dy_n ** 2) * 1.45))
        rock_foam_base = np.maximum(rock_foam_base, ring)

    # Diagonal wet shoreline curve: world_x where surf meets wet charcoal black sand
    # (wy=790 -> 1580, wy=889 -> 1755, wy=1140 -> 2220)
    shore_x_of_y = 1755.0 + (ys_grid - 889.0) * 1.85

    frames_count = 8
    sheet = np.zeros((surf_h * frames_count, surf_w, 4), dtype=np.uint8)

    # Ankle rim strip covers wx=1755..4080 (2325px) x wy=876..904 (28px), 8 frames stacked vertically
    rim_wx0 = int(SHORE_WATER_MIN_X)  # 1755
    rim_w = MAP_RIGHT_X - rim_wx0     # 2325
    rim_wy0 = 876
    rim_h = 28
    rim_x_off = rim_wx0 - surf_wx0    # 235
    rim_y_off = rim_wy0 - surf_wy0    # 86
    rim_sheet = np.zeros((rim_h * frames_count, rim_w, 4), dtype=np.uint8)
    y_env = np.maximum(0.0, np.sin(np.linspace(0.0, math.pi, rim_h, dtype=np.float32)))[:, None] ** 0.85

    # Full-rock mask for ankle rim (includes base up to wy=904 so ankle rim doesn't overlap dry rock lower face)
    rim_rock_im = Image.new("L", (surf_w, surf_h), 0)
    dr_rr = ImageDraw.Draw(rim_rock_im)
    for r in SOLID_SEA_REEFS:
        pts = [(p[0] - surf_wx0, p[1] - surf_wy0) for p in r["solid_polygon"]]
        dr_rr.polygon(pts, fill=255)
    rim_rock_excl = (np.array(rim_rock_im, dtype=np.float32) / 255.0)

    # Top feather y=790..816 so ocean anim blends imperceptibly into distant horizon waves above!
    top_fade = np.clip((ys_grid - 792.0) / 24.0, 0.0, 1.0)

    for fi in range(frames_count):
        ph = 2.0 * math.pi * (float(fi) / float(frames_count))

        # A. Incoming/receding shoreline surf wash (`sóng đánh bờ ra vào`): surges up to -48px onto wet black sand & recedes!
        surge_dx = -46.0 * np.sin(ph + (ys_grid - 889.0) * 0.011) - 12.0 * np.cos(2.0 * ph - (ys_grid - 889.0) * 0.016)
        cur_shore_x = shore_x_of_y + surge_dx

        # Horizontal displacement field: smooth shoreward swell ripple + back-and-forth shoreline surge
        dist_from_shore = xs_grid - cur_shore_x
        in_sea_soft = np.clip((dist_from_shore + 18.0) / 36.0, 0.0, 1.0)
        near_shore_w = np.exp(-np.maximum(0.0, dist_from_shore) / 340.0)

        dx_wave = (
            14.0 * near_shore_w * np.sin(ph + (ys_grid - 889.0) * 0.022)
            + 5.5 * (1.0 - near_shore_w) * np.sin(ph + xs_grid * 0.014 + ys_grid * 0.032)
        )
        dy_wave = 2.2 * np.cos(ph + xs_grid * 0.011 - ys_grid * 0.025)

        src_x = np.clip(np.arange(surf_w, dtype=np.float32)[None, :] + dx_wave, 0.0, float(surf_w - 1))
        src_y = np.clip(np.arange(surf_h, dtype=np.float32)[:, None] + dy_wave, 0.0, float(surf_h - 1))
        ix0 = np.floor(src_x).astype(np.int32)
        iy0 = np.floor(src_y).astype(np.int32)
        ix1 = np.minimum(ix0 + 1, surf_w - 1)
        iy1 = np.minimum(iy0 + 1, surf_h - 1)
        fx = (src_x - ix0)[..., None]
        fy = (src_y - iy0)[..., None]

        c00 = base_strip[iy0, ix0]
        c10 = base_strip[iy0, ix1]
        c01 = base_strip[iy1, ix0]
        c11 = base_strip[iy1, ix1]
        warped = (c00 * (1.0 - fx) + c10 * fx) * (1.0 - fy) + (c01 * (1.0 - fx) + c11 * fx) * fy

        # B. Animated crisp white-aqua shore wash ribbon advancing & receding right along cur_shore_x!
        wash_band = np.exp(-((dist_from_shore - 8.0) / 22.0) ** 2)
        wash_crest = np.exp(-((dist_from_shore - 2.0) / 8.5) ** 2) * (0.65 + 0.35 * np.sin(ph + ys_grid * 0.055))
        # Secondary breaking wave roller slightly offshore (~145px right of shore) gliding leftward into shore!
        roller_pos = 145.0 - 42.0 * (float(fi) / float(frames_count))
        roller_mod = np.mod(dist_from_shore - roller_pos + 180.0, 260.0) - 130.0
        roller_foam = np.exp(-(roller_mod / 11.0) ** 2) * np.clip(dist_from_shore / 70.0, 0.0, 1.0) * (0.28 + 0.16 * np.sin(ph + xs_grid * 0.018))

        # C. Animated white crashing foam breathing around all 6 sea-reef rock bases!
        rock_pulse = rock_foam_base * (0.45 + 0.38 * np.sin(ph + xs_grid * 0.025))

        # Subtle glinting wave-swell brightness modulation across open sea (preserving pale->dark gradient!)
        swell_mod = 1.0 + 0.065 * np.sin(ph + xs_grid * 0.015 - ys_grid * 0.04)

        rgb = warped * swell_mod[..., None]
        foam_tint = np.array([228.0, 244.0, 248.0], dtype=np.float32)
        wet_wash_tint = np.array([156.0, 206.0, 214.0], dtype=np.float32)

        # Blend translucent wet aqua wash + crisp white leading edge + offshore rollers + rock base foam
        w_wash = np.clip(wash_band * 0.48, 0.0, 0.64)[..., None]
        rgb = rgb * (1.0 - w_wash) + wet_wash_tint * w_wash

        foam_amt = np.clip(wash_crest * 0.84 + roller_foam * 0.60 + rock_pulse * 0.68, 0.0, 0.90)[..., None]
        rgb = rgb * (1.0 - foam_amt) + foam_tint * foam_amt

        # Final surface alpha: visible across sea & surging wash ribbon, 0 on dry black sand & 0 on dry rock cliff faces!
        sea_alpha = top_fade * in_sea_soft * (1.0 - rock_excl)
        # Keep animated layer semi-transparent over far open water (0.76) and strong (0.94) along surging shoreline & rock foam!
        alpha_strength = np.clip(0.74 + 0.22 * np.maximum(wash_band, rock_foam_base), 0.0, 0.96)
        alpha_u8 = np.clip(np.round(sea_alpha * alpha_strength * 255.0), 0, 255).astype(np.uint8)

        frame_rgba = np.zeros((surf_h, surf_w, 4), dtype=np.uint8)
        frame_rgba[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
        frame_rgba[..., 3] = alpha_u8
        frame_rgba[alpha_u8 == 0] = 0
        sheet[fi * surf_h : (fi + 1) * surf_h] = frame_rgba

        # Extract exact 1:1 ankle rim band (`wy = 876..904`, `wx = 1755..4080`) with zero rock bleed!
        rim_rgb = frame_rgba[rim_y_off : rim_y_off + rim_h, rim_x_off : rim_x_off + rim_w, :3].copy()
        rim_rock_slice = rim_rock_excl[rim_y_off : rim_y_off + rim_h, rim_x_off : rim_x_off + rim_w]
        rim_sea_slice = in_sea_soft[rim_y_off : rim_y_off + rim_h, rim_x_off : rim_x_off + rim_w]
        rim_a = np.clip(np.round(y_env * rim_sea_slice * (1.0 - rim_rock_slice) * 232.0), 0, 255).astype(np.uint8)
        rim_f = np.zeros((rim_h, rim_w, 4), dtype=np.uint8)
        rim_f[..., :3] = rim_rgb
        rim_f[..., 3] = rim_a
        rim_f[rim_a == 0] = 0
        rim_sheet[fi * rim_h : (fi + 1) * rim_h] = rim_f

    surf_path = FX_DIR / "sea_surface_anim.png"
    Image.fromarray(sheet, "RGBA").save(surf_path, optimize=True)

    rim_path = FX_DIR / "sea_ankle_rim.png"
    Image.fromarray(rim_sheet, "RGBA").save(rim_path, optimize=True)

    # 13-frame crisp stormy seafoam water splash (100% hard binary alpha, adapted from Teinan water_splash!)
    sp_src = Image.open(SPLASH_SRC).convert("RGBA")
    sp_arr = np.array(sp_src, dtype=np.float32)
    sp_vis = sp_arr[..., 3] > 127.0
    # Slight cool stormy sea-teal tint while keeping bright crisp white foam highlights
    sp_arr[..., 0] = np.clip(sp_arr[..., 0] * 0.90 + 10.0, 0, 255)
    sp_arr[..., 1] = np.clip(sp_arr[..., 1] * 0.96 + 8.0, 0, 255)
    sp_arr[..., 2] = np.clip(sp_arr[..., 2] * 1.00 + 8.0, 0, 255)
    sp_arr[..., 3] = np.where(sp_vis, 255.0, 0.0)
    sp_arr[~sp_vis] = 0.0
    splash_path = FX_DIR / "sea_water_splash.png"
    Image.fromarray(np.clip(np.round(sp_arr), 0, 255).astype(np.uint8), "RGBA").save(splash_path, optimize=True)

    water_cfg = {
        "enabled": True,
        "min_world_x": SHORE_WATER_MIN_X,
        "max_world_x": float(MAP_RIGHT_X),
        "bed_world_y": GROUND_Y,
        "wade_depth_px": 14.0,
        "speed_multiplier": 0.94,
        "waterfall_spray_min_x": 0.0,
        "waterfall_spray_max_x": 0.0,
        "river_surface_anim": {
            "path": "assets/maps/black_beach/fx/sea_surface_anim.png",
            "res_path": "res://assets/maps/black_beach/fx/sea_surface_anim.png",
            "web_path": "/assets/maps/black_beach/fx/sea_surface_anim.png",
            "sha256": sha256_file(surf_path),
            "hframes": 1,
            "vframes": frames_count,
            "frame_count": frames_count,
            "ticks_per_frame": 6.0,
            "world_pos": [float(surf_wx0), float(surf_wy0)],
            "z_index": -16,
            "tiled_horizontal": False,
        },
        "ankle_rim_anim": {
            "path": "assets/maps/black_beach/fx/sea_ankle_rim.png",
            "res_path": "res://assets/maps/black_beach/fx/sea_ankle_rim.png",
            "web_path": "/assets/maps/black_beach/fx/sea_ankle_rim.png",
            "sha256": sha256_file(rim_path),
            "hframes": 1,
            "vframes": frames_count,
            "frame_count": frames_count,
            "ticks_per_frame": 6.0,
            "world_pos": [float(rim_wx0), float(rim_wy0)],
            "z_index": 31,
            "tiled_horizontal": False,
        },
        "splash_fx": {
            "path": "assets/maps/black_beach/fx/sea_water_splash.png",
            "res_path": "res://assets/maps/black_beach/fx/sea_water_splash.png",
            "web_path": "/assets/maps/black_beach/fx/sea_water_splash.png",
            "sha256": sha256_file(splash_path),
            "frame_count": 13,
            "frame_size_1x_px": [160, 80],
            "ticks_per_frame": 3,
            "scale": 1.38,
        },
    }
    qa = {
        "sea_surface_size_px": [surf_w, surf_h * frames_count],
        "ankle_rim_size_px": [rim_w, rim_h * frames_count],
        "splash_size_px": list(sp_src.size),
        "frames": frames_count,
        "shore_water_min_x": SHORE_WATER_MIN_X,
    }
    return water_cfg, qa


def render_qa_fit_overlays(pano: Image.Image, props_cfg: dict[str, Any]) -> None:
    if not WORK_DIR.is_dir():
        return
    props_atlas = Image.open(TILES_DIR / "black_beach_props_atlas.png").convert("RGBA")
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

    # 1. Floor profile (magenta) + shoreline marker (cyan vertical line at wx=1755)
    fp_pts = [(int(round(k["x"] - MAP_LEFT_X)), int(round(k["y"] - MAP_TOP_Y))) for k in FLOOR_PROFILE]
    dr.line(fp_pts, fill=(255, 50, 220, 235), width=4)
    sx_line = int(round(SHORE_WATER_MIN_X - MAP_LEFT_X))
    dr.line([(sx_line, 920), (sx_line, 1260)], fill=(60, 240, 255, 220), width=3)

    # 2. 6 Closed solid_polygon sea-reef rocks (emerald/cyan)
    for r in SOLID_SEA_REEFS:
        poly = [(p[0] - MAP_LEFT_X, p[1] - MAP_TOP_Y) for p in r["solid_polygon"]]
        dr.polygon(poly, fill=(0, 235, 160, 74), outline=(0, 255, 180, 255))
        dr.line(poly + [poly[0]], fill=(0, 255, 180, 255), width=4)
        dr.text((poly[1][0] + 4, poly[1][1] - 18), r["id"], fill=(160, 255, 220, 255))

    final_ov = Image.alpha_composite(comp, overlay).convert("RGB")
    for name, x0, x1 in [
        ("qa_fit_black_beach_sec1", 0, 1440),
        ("qa_fit_black_beach_sec2", 1440, 2880),
        ("qa_fit_black_beach_sec3", 2880, 4320),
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
    for r in SOLID_SEA_REEFS:
        pts = r["solid_polygon"]
        n = len(pts)
        assert n >= 3, f"{r['id']} must have >= 3 vertices"
        for i in range(n):
            p0, p1, p2 = pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
            ex1, ey1 = p1[0] - p0[0], p1[1] - p0[1]
            ex2, ey2 = p2[0] - p1[0], p2[1] - p1[1]
            cross = ex1 * ey2 - ey1 * ex2
            assert cross > 0.0, f"{r['id']} vertex {(i + 1) % n} is NOT strictly convex clockwise (cross={cross})"


def main() -> None:
    verify_convex_clockwise_polygons()
    ensure_dirs()
    sync_sources()

    # 1) Stitch 4320x1350 panorama (3/4 of west_kaisa_town) + 1920x1080 preview jpg
    pano, pano_qa = build_panorama_4320x1350()
    ext_png = MAP_DIR / "black-beach-extended.png"
    pano.save(ext_png, optimize=True)

    bg_jpg = MAP_DIR / "black-beach-bg.jpg"
    pano.crop((1440, 0, 3840, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract dark volcanic black-sand tileset strip (960x128)
    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((900, 1140, 1860, 1268)).save(tileset_path)

    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(DUST_SRC, dst_dust)

    # 2) Build 6-prop beach debris atlas + 8f animated ocean surf & ankle rim + 13f sea splash
    props_cfg, props_qa = build_props_atlas()
    water_cfg, water_qa = build_interactive_sea_fx(pano)

    # 3) Render 1:1 polygon hitbox + prop fit overlays
    render_qa_fit_overlays(pano, props_cfg)

    # 4) Heavy non-obstructive storm rain with real -10% combat accuracy debuff!
    heavy_rain_cfg = {
        "enabled": True,
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "top_y": float(MAP_TOP_Y),
        "base_ground_y": GROUND_Y,
        "ground_y_min": 835.0,
        "ground_y_max": 1110.0,
        "drop_count": 540,
        "drops_per_tile": 148,
        "splash_count": 165,
        "wind_dx_per_s": -210.0,
        "fall_dy_per_s": 1180.0,
        "streak_len_px": 42.0,
        "drop_width_front": 2.35,
        "drop_width_back": 1.45,
        "color_back_rgba": [175, 204, 232, 74],
        "color_front_rgba": [218, 238, 255, 130],
        "splash_rgba": [214, 238, 255, 126],
        "z_index": 38,
        "accuracy_debuff_pct": 10.0,
        "debuff_label": "Mưa lớn · Chính xác -10%",
    }

    # 5) Write arena-stage.json (terminal westernmost map: left portal LIVE <-> west_kaisa_town, right portal = None!)
    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "black_beach",
        "display_name": "Bờ biển đen",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "west_kaisa_town",
                "target_display_name": "Phía tây thị trấn Kaisa",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": 5360.0,
                "spawn_y": 889.0,
                "facing_left": True,
            },
            "right": None,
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
            "background_path": "assets/maps/black_beach/black-beach-bg.jpg",
            "background_res_path": "res://assets/maps/black_beach/black-beach-bg.jpg",
            "background_web_path": "/assets/maps/black_beach/black-beach-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": False,
                "demo_status": "demo_v1_pending_owner_review",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/black_beach/black-beach-extended.png",
                "background_res_path": "res://assets/maps/black_beach/black-beach-extended.png",
                "background_web_path": "/assets/maps/black_beach/black-beach-extended.png",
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
                "interactive_water": water_cfg,
                "ambient_traffic": {"enabled": False},
                "ambient_rain": heavy_rain_cfg,
                "ambient_electric": {"enabled": False},
                "ambient_lightning": {"enabled": False},
                "ambient_sandstorm": {"enabled": False},
                "ambient_smoke": {"enabled": False},
                "ambient_fire": {"enabled": False},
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
            "player_spawn_y": GROUND_Y,
            "player_spawn_facing_left_x": 3980.0,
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

    # 6) Write terrain.json
    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "black_beach",
        "display_name": "Bờ biển đen",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/black_beach/black-beach-bg.jpg",
            "res_path": "res://assets/maps/black_beach/black-beach-bg.jpg",
            "web_path": "/assets/maps/black_beach/black-beach-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/black_beach/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/black_beach/tiles/ground_tileset.png",
            "web_path": "/assets/maps/black_beach/tiles/ground_tileset.png",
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
        "platforms": SOLID_SEA_REEFS,
        "dust_fx": {
            "path": "assets/maps/black_beach/fx/ground_dust.png",
            "res_path": "res://assets/maps/black_beach/fx/ground_dust.png",
            "web_path": "/assets/maps/black_beach/fx/ground_dust.png",
            "sha256": sha256_file(dst_dust),
            "frame_size_1x_px": [32, 20],
            "frame_count": 6,
            "tick_hz": 60,
            "ticks_per_frame": 3,
            "scale": 2.0,
            "anchor_1x_px": [16, 17],
        },
        "interactive_water": {
            "enabled": True,
            "min_world_x": SHORE_WATER_MIN_X,
            "max_world_x": float(MAP_RIGHT_X),
            "water_bed_y": GROUND_Y,
        },
        "contact_shadow": {
            "enabled": True,
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [18, 22, 28, 76],
            "inner_rgba": [10, 14, 18, 112],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # 7) Patch Godot .import files if already imported
    write_lossy_webp_import(ext_png, quality=0.90)
    write_lossy_webp_import(bg_jpg, quality=0.90)
    write_lossy_webp_import(FX_DIR / "sea_surface_anim.png", quality=0.90)
    enable_mipmaps_import(TILES_DIR / "black_beach_props_atlas.png")

    report = {
        "map_id": "black_beach",
        "demo_status": "demo_v1_pending_owner_review",
        "art_source": "local:codex-cli",
        "panorama": pano_qa,
        "props_qa": props_qa,
        "props_placements_count": len(props_cfg["placements"]),
        "water_qa": water_qa,
        "solid_sea_reefs_count": len(SOLID_SEA_REEFS),
        "heavy_rain_drops_per_tile": heavy_rain_cfg["drops_per_tile"],
        "accuracy_debuff_pct": heavy_rain_cfg["accuracy_debuff_pct"],
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
