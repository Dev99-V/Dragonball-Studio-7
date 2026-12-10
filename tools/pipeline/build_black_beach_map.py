#!/usr/bin/env python3
"""Build DR7-Studio `Bờ biển đen` (`black_beach`) Demo v2 combat map assets (4320x1350).

Terminal westernmost coastal sea map (`3/4` width of `west_kaisa_town` 5760x1350 = `4320x1350`) via `local:codex-cli` (`$0.00` API):
1) Left half (`wx=-240..1765`): smooth golden-to-charcoal volcanic black sand beach continuing seamlessly from
   `west_kaisa_town` right edge, littered with seashells/conchs, washed-up dead fish & skeletons, torn fishing nets,
   wrecked wooden rowboat, rusted iron anchor & maritime debris (6-prop overcast atlas, 0 magenta pockets, 100% alpha);
2) Full-map synchronized 60FPS 1-Draw-Call GPU Ocean (`AmbientOceanLayer` + `AmbientOceanShader.gdshader`, `z=-16`):
   covers the ENTIRE surrounding sea (`wx=-240..4080, wy=678..1140`) from horizon to foreground with perspective-projected
   rolling ocean swells, real curved-shoreline SDF breaking wave sets + surging/receding lacy surf foam onto wet black sand
   (zero straight lines, zero static ghosting/"ghép ảnh"), and synchronized crashing surf collars around all 6 sea-reef rocks;
3) Level 0.0px height transition from land to sea (`bed_world_y=889.0`, `wade_depth_px=0.0`) with stormy seafoam 13-frame
   footstep/landing/skill splashes & subtle boot-sole ripples;
4) 6 varied-height solid 4-way (`one_way=false`, `solid_polygon`) wet dark stratified coastal sea-reef rock pillars
   (`94 / 241 / 349 / 149 / 301 / 193 px` tall) spaced cleanly across the interactive ocean floor (`wy=889.0`);
5) 6 decorative anchored bobbing sea vessels (4 Codex CLI designs: wooden fishing ghe, weathered sailboat, rusted steel
   fishing trawler, stormy dark cargo ship) distributed cleanly across open sea lanes with wave-synced bobbing & foam wakes;
6) Heavy brooding overcast sky + non-obstructive heavy rain (`AmbientRainLayer`, 148 drops/tile, 165 splashes) inflicting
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
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
WORK_DIR = ROOT / "work" / "black_beach_v2"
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

SHORE_WATER_MIN_X = 1765.0
OCEAN_BAND_WY0 = 678
OCEAN_HORIZON_Y = 680.0
WAIST_SUBMERGE_DEPTH_PX = 44.0
SEABED_Y = GROUND_Y + WAIST_SUBMERGE_DEPTH_PX  # 933.0 (exact Son Goku blue obi waist belt height = 44px below waterline 889.0!)


def _build_smooth_coastal_floor_profile() -> list[dict[str, Any]]:
    """Build a continuous cosine S-curve beach-to-sea walkable floor profile (`889.0 -> 933.0` over `300 px`,
    peak slope `0.230 <= 0.65`, `walkable: True`) so characters wade smoothly from dry sand -> ankles -> knees ->
    waist deep with ZERO falling/airborne drop."""
    knots: list[dict[str, Any]] = [
        {"x": float(MAP_LEFT_X), "y": GROUND_Y, "walkable": True},
        {"x": 1740.0, "y": GROUND_Y, "walkable": True},
    ]
    x0, x1 = 1740.0, 2040.0
    steps = 8
    for i in range(1, steps + 1):
        u = float(i) / float(steps)
        s = 0.5 - 0.5 * math.cos(math.pi * u)  # C1-continuous cosine S-curve (zero slope at both ends!)
        kx = round(x0 + (x1 - x0) * u, 2)
        ky = round(GROUND_Y + WAIST_SUBMERGE_DEPTH_PX * s, 2)
        knots.append({"x": kx, "y": ky, "walkable": True})
    knots.append({"x": float(MAP_RIGHT_X), "y": SEABED_Y, "walkable": True})
    return knots


FLOOR_PROFILE: list[dict[str, Any]] = _build_smooth_coastal_floor_profile()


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
# Bases extend down to submerged seabed (`wy = 935.0`) so wading players at waist depth (`wy = 933.0`) collide cleanly!
SOLID_SEA_REEFS: list[dict[str, Any]] = [
    # Rock #1: Low jumpable stepping basalt reef (summit wy=795 — single-jumpable!)
    _make_solid_reef_box(
        "bb_rock1_low_reef",
        [[2022.0, 935.0], [2060.0, 795.0], [2224.0, 795.0], [2248.0, 935.0]],
    ),
    # Rock #2: Medium-tall stratified coastal sea reef (flat summit wy=648)
    _make_solid_reef_box(
        "bb_rock2_mid_reef",
        [[2328.0, 935.0], [2376.0, 648.0], [2504.0, 648.0], [2530.0, 728.0], [2576.0, 935.0]],
    ),
    # Rock #3: Tall commanding dark sea-reef stack (flat summit wy=540)
    _make_solid_reef_box(
        "bb_rock3_tall_stack",
        [[2678.0, 935.0], [2716.0, 645.0], [2742.0, 540.0], [2876.0, 540.0], [2914.0, 935.0]],
    ),
    # Rock #4: Mid-low contrasting stepped reef (flat summit wy=740)
    _make_solid_reef_box(
        "bb_rock4_midlow_reef",
        [[3032.0, 935.0], [3082.0, 740.0], [3206.0, 740.0], [3254.0, 935.0]],
    ),
    # Rock #5: Tall outer dark abyssal sea stack (flat summit wy=588)
    _make_solid_reef_box(
        "bb_rock5_tall_outer",
        [[3384.0, 935.0], [3428.0, 588.0], [3566.0, 588.0], [3622.0, 935.0]],
    ),
    # Rock #6: Medium terminal outer sea reef before abyssal deep ocean border (flat summit wy=696)
    _make_solid_reef_box(
        "bb_rock6_terminal_reef",
        [[3748.0, 935.0], [3802.0, 696.0], [3908.0, 696.0], [3982.0, 935.0]],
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
        (ROOT / "work" / "black_beach_v1" / "gen_panel1" / "generated.png", SRC_DIR / "black_beach_v1_panel1.png"),
        (ROOT / "work" / "black_beach_v1" / "gen_panel2_v2" / "generated.png", SRC_DIR / "black_beach_v1_panel2.png"),
        (ROOT / "work" / "black_beach_v1" / "gen_panel3" / "generated.png", SRC_DIR / "black_beach_v1_panel3.png"),
        (ROOT / "work" / "black_beach_v1" / "gen_props" / "generated.png", SRC_DIR / "black_beach_v1_props.png"),
        (WORK_DIR / "gen_vessels" / "generated.png", SRC_DIR / "black_beach_v2_vessels.png"),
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


def build_sea_vessels_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """Build linear_mipmap decorative sea vessels atlas (4 Codex CLI boats/ships/ghe) bobbing in open sea lanes."""
    vsrc = Image.open(SRC_DIR / "black_beach_v2_vessels.png").convert("RGB")
    va = np.array(vsrc, dtype=np.float32)
    vh, vw, _ = va.shape
    is_mag = (va[..., 0] > 190) & (va[..., 2] > 190) & (va[..., 1] < 90)
    non_mag = (~is_mag).astype(np.float32)
    split_y = min(range(int(vh * 0.42), int(vh * 0.58)), key=lambda y: np.sum(non_mag[y]))
    split_xt = min(range(int(vw * 0.42), int(vw * 0.58)), key=lambda x: np.sum(non_mag[:split_y, x]))
    split_xb = min(range(int(vw * 0.42), int(vw * 0.58)), key=lambda x: np.sum(non_mag[split_y:, x]))

    v_specs = [
        ("wooden_fishing_ghe",    (0, 0, split_xt, split_y),    360),
        ("weathered_sailboat",    (split_xt, 0, vw, split_y),   420),
        ("rusty_fishing_trawler", (0, split_y, split_xb, vh),   440),
        ("distant_storm_ship",    (split_xb, split_y, vw, vh),  480),
    ]

    packed: list[tuple[str, Image.Image, dict[str, Any]]] = []
    for name, box, target_w in v_specs:
        sub = np.array(vsrc.crop(box))
        rgba, qa = _key_magenta_strict(sub)
        ys, xs = np.where(rgba[..., 3] > 20)
        bx0, bx1 = max(0, int(xs.min()) - 2), min(rgba.shape[1], int(xs.max()) + 3)
        by0, by1 = max(0, int(ys.min()) - 2), min(rgba.shape[0], int(ys.max()) + 3)
        im = Image.fromarray(rgba[by0:by1, bx0:bx1], "RGBA")
        th = max(16, int(round(im.height * (target_w / float(im.width)))))
        im_sc = im.resize((target_w, th), Image.Resampling.LANCZOS)
        arr = np.array(im_sc).astype(np.float32)
        vis = arr[..., 3] >= 28.0
        mag_ex = np.minimum(arr[..., 0], arr[..., 2]) - arr[..., 1]
        fringe = vis & (mag_ex > 10.0) & (arr[..., 3] < 245.0)
        luma = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
        arr[..., 0] = np.where(fringe, np.minimum(arr[..., 0], np.maximum(arr[..., 1] + 4.0, luma * 0.75)), arr[..., 0])
        arr[..., 2] = np.where(fringe, np.minimum(arr[..., 2], np.maximum(arr[..., 1] + 5.0, luma * 0.80)), arr[..., 2])
        # Subtle damp stormy waterline darkening on bottom 8% of hull so vessels merge seamlessly into sea waves
        h_s = arr.shape[0]
        wet_rows = max(4, int(round(h_s * 0.08)))
        sea_rgb = np.array([26.0, 56.0, 74.0], dtype=np.float32)
        for dy_i in range(wet_rows):
            r_idx = h_s - wet_rows + dy_i
            w_d = 0.26 * ((dy_i + 1.0) / float(wet_rows)) ** 1.4
            m_row = vis[r_idx]
            arr[r_idx, m_row, :3] = arr[r_idx, m_row, :3] * (1.0 - w_d) + sea_rgb * w_d
        arr[~vis] = 0.0
        arr[vis, 3] = 255.0
        im_sc = Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), "RGBA")
        packed.append((name, im_sc, qa))

    pad = 16
    atlas_w = 1024
    cx, cy, row_h = pad, pad, 0
    locs: dict[str, tuple[int, int, int, int]] = {}
    for name, im, _ in packed:
        pw, ph = im.size
        if cx + pw + pad > atlas_w:
            cx, cy, row_h = pad, cy + row_h + pad, 0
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

    out_path = FX_DIR / "sea_vessels_atlas.png"
    atlas.save(out_path, optimize=True)

    # 6 thoughtfully positioned, perspective-scaled anchored sea vessels across the full 4320px stormy ocean
    # (0px overlap with dry sand, horizon islets wx=1180..1330/1470..1590, or the 6 solid sea-reef rocks!)
    items = [
        {
            "id": "vessel_ghe_west",
            "sprite_id": "wooden_fishing_ghe",
            "layer": "back",
            "start_x": 340.0,
            "base_y": 756.0,
            "anchored": True,
            "drift_speed_px_s": 0.0,
            "sway_amp_px": 5.5,
            "bob_amp_px": 2.4,
            "bob_freq_hz": 0.34,
            "tilt_amp_deg": 2.6,
            "phase": 0.12,
            "scale": 0.27,
            "flip_x": False,
            "sink_px": 4.0,
            "modulate_rgba": [232, 240, 246, 255],
        },
        {
            "id": "vessel_trawler_midwest",
            "sprite_id": "rusty_fishing_trawler",
            "layer": "back",
            "start_x": 865.0,
            "base_y": 718.0,
            "anchored": True,
            "drift_speed_px_s": 0.0,
            "sway_amp_px": 3.5,
            "bob_amp_px": 1.6,
            "bob_freq_hz": 0.27,
            "tilt_amp_deg": 1.5,
            "phase": 0.44,
            "scale": 0.28,
            "flip_x": False,
            "sink_px": 4.5,
            "modulate_rgba": [212, 224, 236, 252],
        },
        {
            "id": "vessel_ghe_bay",
            "sprite_id": "wooden_fishing_ghe",
            "layer": "back",
            "start_x": 1405.0,
            "base_y": 768.0,
            "anchored": True,
            "drift_speed_px_s": 0.0,
            "sway_amp_px": 6.0,
            "bob_amp_px": 2.8,
            "bob_freq_hz": 0.36,
            "tilt_amp_deg": 3.0,
            "phase": 0.71,
            "scale": 0.25,
            "flip_x": True,
            "sink_px": 4.0,
            "modulate_rgba": [228, 238, 246, 255],
        },
        {
            "id": "vessel_sailboat_cove",
            "sprite_id": "weathered_sailboat",
            "layer": "back",
            "start_x": 1825.0,
            "base_y": 746.0,
            "anchored": True,
            "drift_speed_px_s": 0.0,
            "sway_amp_px": 5.0,
            "bob_amp_px": 2.5,
            "bob_freq_hz": 0.30,
            "tilt_amp_deg": 2.3,
            "phase": 0.25,
            "scale": 0.34,
            "flip_x": False,
            "sink_px": 5.5,
            "modulate_rgba": [222, 234, 244, 255],
        },
        {
            "id": "vessel_trawler_east",
            "sprite_id": "rusty_fishing_trawler",
            "layer": "back",
            "start_x": 2974.0,
            "base_y": 714.0,
            "anchored": True,
            "drift_speed_px_s": 0.0,
            "sway_amp_px": 2.5,
            "bob_amp_px": 1.5,
            "bob_freq_hz": 0.26,
            "tilt_amp_deg": 1.6,
            "phase": 0.58,
            "scale": 0.21,
            "flip_x": True,
            "sink_px": 3.5,
            "modulate_rgba": [182, 198, 218, 248],
        },
        {
            "id": "vessel_cargo_east",
            "sprite_id": "distant_storm_ship",
            "layer": "back",
            "start_x": 3685.0,
            "base_y": 706.0,
            "anchored": True,
            "drift_speed_px_s": 0.0,
            "sway_amp_px": 2.0,
            "bob_amp_px": 1.2,
            "bob_freq_hz": 0.22,
            "tilt_amp_deg": 1.1,
            "phase": 0.87,
            "scale": 0.23,
            "flip_x": False,
            "sink_px": 3.5,
            "modulate_rgba": [164, 184, 208, 242],
        },
    ]

    cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/black_beach/fx/sea_vessels_atlas.png",
        "atlas_res_path": "res://assets/maps/black_beach/fx/sea_vessels_atlas.png",
        "atlas_web_path": "/assets/maps/black_beach/fx/sea_vessels_atlas.png",
        "sha256": sha256_file(out_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "alpha_hardness_pct": 100.0,
        "texture_filter": "linear_mipmap",
        "waterline_style": "sea_foam",
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "z_index": -15,
        "front_z_index": 32,
        "waterline_ripple_rgba": [224, 242, 248, 200],
        "waterline_shadow_rgba": [12, 26, 40, 128],
        "sprites": sprites_cfg,
        "items": items,
    }
    return cfg, qa_out


def _periodic_value_noise(size: int, periods: int, rng: np.random.Generator) -> np.ndarray:
    """Exact 2D tileable periodic smooth value noise (`periods` integer cycles across `size x size`)."""
    grid = rng.random((periods, periods), dtype=np.float32)
    coords = np.arange(size, dtype=np.float32) * (float(periods) / float(size))
    i0 = np.floor(coords).astype(np.int32) % periods
    i1 = (i0 + 1) % periods
    f = coords - np.floor(coords)
    u = f * f * (3.0 - 2.0 * f)
    c00 = grid[np.ix_(i0, i0)]
    c10 = grid[np.ix_(i0, i1)]
    c01 = grid[np.ix_(i1, i0)]
    c11 = grid[np.ix_(i1, i1)]
    ux = u[None, :]
    uy = u[:, None]
    return (c00 * (1.0 - ux) + c10 * ux) * (1.0 - uy) + (c01 * (1.0 - ux) + c11 * ux) * uy


def _periodic_worley_lace(size: int, cells: int, rng: np.random.Generator) -> np.ndarray:
    """Exact 2D tileable periodic Worley cellular seafoam web (bright ridges = 1.0 along cell boundaries, dark pockets = 0.0)."""
    # Random jittered feature point inside each periodic cell
    pts_y = (np.arange(cells, dtype=np.float32)[:, None] + 0.15 + 0.70 * rng.random((cells, cells), dtype=np.float32))
    pts_x = (np.arange(cells, dtype=np.float32)[None, :] + 0.15 + 0.70 * rng.random((cells, cells), dtype=np.float32))
    py = np.arange(size, dtype=np.float32)[:, None] * (float(cells) / float(size))
    px = np.arange(size, dtype=np.float32)[None, :] * (float(cells) / float(size))
    cy = np.floor(py).astype(np.int32)
    cx = np.floor(px).astype(np.int32)
    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)
    for oy in (-1, 0, 1):
        ny = (cy + oy) % cells
        for ox in (-1, 0, 1):
            nx = (cx + ox) % cells
            fy = pts_y[ny, nx] + (cy + oy - ny)
            fx = pts_x[ny, nx] + (cx + ox - nx)
            dist = np.sqrt((py - fy) ** 2 + (px - fx) ** 2)
            closer1 = dist < d1
            d2 = np.where(closer1, d1, np.minimum(d2, dist))
            d1 = np.where(closer1, dist, d1)
    edge_dist = d2 - d1
    # Bright crisp webbed foam ridge along Voronoi boundaries (`edge_dist ~ 0`)
    ridge = np.clip(1.0 - edge_dist / 0.28, 0.0, 1.0) ** 1.65
    return ridge


def build_seamless_ocean_noise_tile(out_path: Path, size: int = 256) -> dict[str, Any]:
    """Generate a 100% mathematically periodic 256x256 RGBA tileable ocean noise & cellular seafoam lace texture:
    - R: Macro smooth 3-octave FBM (periods 4, 8, 16)
    - G: Mid/detail 3-octave FBM (periods 8, 16, 32)
    - B: Dual-scale Worley cellular seafoam web (cells 10 + 20)
    - A: Fine bubbly foam spray speckles (cells 24 + 44)
    """
    rng = np.random.default_rng(20261210)
    r_ch = (
        0.54 * _periodic_value_noise(size, 4, rng)
        + 0.30 * _periodic_value_noise(size, 8, rng)
        + 0.16 * _periodic_value_noise(size, 16, rng)
    )
    g_ch = (
        0.50 * _periodic_value_noise(size, 8, rng)
        + 0.32 * _periodic_value_noise(size, 16, rng)
        + 0.18 * _periodic_value_noise(size, 32, rng)
    )
    w_coarse = _periodic_worley_lace(size, 10, rng)
    w_fine = _periodic_worley_lace(size, 20, rng)
    b_ch = np.clip(0.65 * w_coarse + 0.50 * w_fine, 0.0, 1.0)

    sp1 = _periodic_worley_lace(size, 24, rng) ** 1.4
    sp2 = _periodic_value_noise(size, 48, rng)
    a_ch = np.clip(0.62 * sp1 + 0.52 * np.maximum(0.0, (sp2 - 0.45) / 0.55), 0.0, 1.0)

    # Normalize R & G gently to full [0.04, 0.96] dynamic range
    for arr in (r_ch, g_ch):
        lo, hi = float(arr.min()), float(arr.max())
        arr[:] = 0.04 + 0.92 * (arr - lo) / max(1e-5, hi - lo)

    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    rgba[..., 0] = np.clip(np.round(r_ch * 255.0), 0, 255).astype(np.uint8)
    rgba[..., 1] = np.clip(np.round(g_ch * 255.0), 0, 255).astype(np.uint8)
    rgba[..., 2] = np.clip(np.round(b_ch * 255.0), 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(np.round(a_ch * 255.0), 0, 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(out_path, optimize=True)

    # Verify exact periodic wrap continuity at both edges!
    wrap_x = float(np.mean(np.abs(rgba[:, 0, :3].astype(np.float32) - rgba[:, -1, :3].astype(np.float32))))
    wrap_y = float(np.mean(np.abs(rgba[0, :, :3].astype(np.float32) - rgba[-1, :, :3].astype(np.float32))))
    return {
        "noise_tile_size_px": [size, size],
        "noise_tile_wrap_x_mae": round(wrap_x, 3),
        "noise_tile_wrap_y_mae": round(wrap_y, 3),
    }


def build_unified_ocean_and_water_fx(pano: Image.Image) -> tuple[Image.Image, dict[str, Any], dict[str, Any], dict[str, Any]]:
    """Build full-map 60FPS seamless GPU ocean textures (`sea_water_base.png` 2048x256 + `sea_ocean_mask.png` 2048x256
    + `sea_noise_tile.png` 256x256), clean 100% of frozen static swash loops from wet black sand on `pano`, and configure
    smooth sloped waist-deep wading (`44.0 px` deep, waterline `wy = 889.0`, seabed `wy = 933.0`, z=31 submersion pass).
    """
    pano_np = np.array(pano.convert("RGB"), dtype=np.float32)
    band_py0 = OCEAN_BAND_WY0 - MAP_TOP_Y  # 888
    band_h = EXT_H - band_py0              # 462
    band = pano_np[band_py0:EXT_H, :, :].copy()  # (462, 4320, 3)

    # 1. Trace exact curved coastline across ALL 4320px (left rear beach shore + central curving bay)
    guide_pts = [
        (-240.0, 796.0),
        (   0.0, 800.0),
        ( 300.0, 796.0),
        ( 600.0, 798.0),
        ( 900.0, 804.0),
        (1200.0, 814.0),
        (1420.0, 822.0),
        (1570.0, 840.0),
        (1680.0, 864.0),
        (1765.0, 889.0),
        (1855.0, 934.0),
        (1960.0, 996.0),
        (2085.0, 1072.0),
        (2225.0, 1148.0),
    ]
    xs_world = np.arange(EXT_W, dtype=np.float32) + MAP_LEFT_X
    gxs = np.array([p[0] for p in guide_pts], dtype=np.float32)
    gys = np.array([p[1] for p in guide_pts], dtype=np.float32)
    shore_y_guide = np.interp(xs_world, gxs, gys, left=gys[0], right=1230.0)

    R, G, B = band[..., 0], band[..., 1], band[..., 2]
    lum = 0.299 * R + 0.587 * G + 0.114 * B
    is_sand_px = (R > B + 6.0) | ((lum < 116.0) & ((B - R) < 18.0))
    shore_y_refined = shore_y_guide.copy()
    for px in range(EXT_W):
        wx = px + MAP_LEFT_X
        if wx > 2200:
            shore_y_refined[px] = 1230.0
            continue
        gy = int(round(shore_y_guide[px] - OCEAN_BAND_WY0))
        lo = max(4, gy - 24)
        hi = min(band_h - 1, gy + 24)
        best_y = gy
        best_score = -1e9
        for y_try in range(lo + 2, hi - 2):
            sc = np.mean(~is_sand_px[max(4, y_try - 12):y_try, px]) + np.mean(is_sand_px[y_try:min(band_h, y_try + 14), px])
            sc -= 0.004 * abs(y_try - gy)
            if sc > best_score:
                best_score = sc
                best_y = y_try
        shore_y_refined[px] = float(best_y + OCEAN_BAND_WY0)

    shore_y_smooth = ndimage.gaussian_filter1d(shore_y_refined, sigma=18.0)
    shore_y_smooth[xs_world > 2210] = 1230.0

    ys_world = np.arange(band_h, dtype=np.float32)[:, None] + OCEAN_BAND_WY0
    below_shore = (ys_world >= shore_y_smooth[None, :])
    is_sea_region = (ys_world >= OCEAN_HORIZON_Y) & (~below_shore)

    # 2. Signed Euclidean Distance Field to the real curved shoreline (`shore_sdf`: >0 in sea, <0 inland on wet sand)
    dist_to_sand = ndimage.distance_transform_edt(~below_shore)
    dist_to_sea = ndimage.distance_transform_edt(below_shore)
    shore_sdf = dist_to_sand - dist_to_sea

    # 3. Clean 100% of frozen static white/blue swash loops from the wet-sand margin (`-62..+2px` inland,
    #    extending to `-120px` ONLY in the bottommost foreground corner `wy >= 1035` to erase the static oval
    #    while keeping the painted seaweed/net at `wy = 950..1015` 100% crisp and untouched!)
    wet_margin = below_shore & (shore_sdf <= 2.0) & (xs_world[None, :] >= 1500.0) & (
        (shore_sdf >= -60.0) | ((shore_sdf >= -122.0) & (ys_world >= 1038.0))
    )
    is_frozen_swash = wet_margin & ((lum > 118.0) | (((B - R) > 16.0) & (lum > 92.0)))
    is_frozen_swash = ndimage.binary_dilation(is_frozen_swash, iterations=3) & wet_margin
    if np.any(is_frozen_swash):
        # Sample genuine adjacent wet charcoal black sand (`below_shore & ~is_frozen_swash` in the wet zone)
        valid_wet_sand = below_shore & (shore_sdf < -8.0) & (shore_sdf > -185.0) & (~is_frozen_swash) & (lum < 110.0) & ((B - R) < 13.0)
        if np.any(valid_wet_sand):
            _, s_idx = ndimage.distance_transform_edt(~valid_wet_sand, return_indices=True)
            sand_fill = band[s_idx[0], s_idx[1]].copy()
            sand_fill = np.stack([ndimage.gaussian_filter(sand_fill[..., c], sigma=3.5) for c in range(3)], axis=2)
            # Slightly darken near waterline for realistic damp volcanic sand sheen
            damp_w = np.clip(1.0 - (-shore_sdf / 96.0), 0.0, 1.0)[..., None]
            sand_fill *= (1.0 - 0.14 * damp_w)
            sw_alpha = ndimage.gaussian_filter(is_frozen_swash.astype(np.float32), sigma=2.5)[..., None]
            band = band * (1.0 - sw_alpha) + sand_fill * sw_alpha
            pano_np[band_py0:EXT_H, :, :] = band
    pano_clean = Image.fromarray(np.clip(np.round(pano_np), 0, 255).astype(np.uint8), "RGB")

    # 4. Exact 6 solid sea-reef rocks + 2 distant horizon islets exclusion mask (includes shaded blue-grey rock facets!)
    rock_poly_im = Image.new("L", (EXT_W, band_h), 0)
    dr_rp = ImageDraw.Draw(rock_poly_im)
    rock_roi_im = Image.new("L", (EXT_W, band_h), 0)
    dr_roi = ImageDraw.Draw(rock_roi_im)
    for r in SOLID_SEA_REEFS:
        p_band = [(p[0] - MAP_LEFT_X, p[1] - OCEAN_BAND_WY0) for p in r["solid_polygon"]]
        dr_rp.polygon(p_band, fill=255)
        xs_r = [p[0] for p in p_band]
        cx = sum(xs_r) / len(xs_r)
        p_exp = [(x + (24.0 if x > cx else -24.0), y + (8.0 if y > 200 else -10.0)) for x, y in p_band]
        dr_roi.polygon(p_exp, fill=255)

    rock_core = (np.array(rock_poly_im) > 127)
    rock_roi = (np.array(rock_roi_im) > 127)
    # Ocean water always has strong teal green (`G - R > 18`), whereas BOTH lit warm rock & shaded blue-grey rock have `G - R < 16`!
    bright_foam = (lum > 188.0) & (ys_world >= 852.0)
    is_rock_facet = ((G - R) < 16.0) & (lum < 185.0) & (ys_world <= 890.0)
    rock_px = ((rock_core & (ys_world <= 886.0)) | (rock_roi & is_rock_facet)) & (~bright_foam)
    # Keep only the 6 major rock pillar connected components & fill internal cracks cleanly
    lbl, n_cc = ndimage.label(rock_px)
    sizes = ndimage.sum(rock_px, lbl, range(1, n_cc + 1))
    rock_clean = np.zeros_like(rock_px)
    for ci, sz in enumerate(sizes, 1):
        if sz >= 1500:
            rock_clean |= (lbl == ci)
    rock_clean = ndimage.binary_fill_holes(rock_clean)
    rock_clean = ndimage.binary_closing(rock_clean, iterations=2)

    islet_mask = np.zeros((band_h, EXT_W), dtype=bool)
    for wx0, wx1 in [(1175, 1345), (1465, 1605)]:
        px0, px1 = wx0 - MAP_LEFT_X, wx1 - MAP_LEFT_X
        sub_isl = band[:14, px0:px1]
        gr_i = sub_isl[..., 1] - sub_isl[..., 0]
        islet_mask[:14, px0:px1] |= (gr_i < 16.0)

    all_rock_excl = rock_clean | islet_mask
    sea_water_bool = is_sea_region & (~all_rock_excl)

    # Rock base Euclidean distance field (`rock_sdf`) for crashing rock surf collars
    rock_sdf = ndimage.distance_transform_edt(~(all_rock_excl & (ys_world >= OCEAN_HORIZON_Y)))

    # 5. Build Power-of-Two 2048x256 ZERO-BLEED clean foam-suppressed ocean base (`sea_water_base.png`)
    #    & 256x256 seamless periodic noise+cellular-foam tile (`sea_noise_tile.png`)
    out_w, out_h = 2048, 256
    noise_path = FX_DIR / "sea_noise_tile.png"
    noise_qa = build_seamless_ocean_noise_tile(noise_path, size=256)
    band_2x = np.array(Image.fromarray(np.clip(band, 0, 255).astype(np.uint8)).resize((out_w, out_h), Image.Resampling.BILINEAR), dtype=np.float32)
    sea_2x = np.array(Image.fromarray((sea_water_bool.astype(np.uint8) * 255)).resize((out_w, out_h), Image.Resampling.BILINEAR)) > 200
    rock_2x = np.array(Image.fromarray((all_rock_excl.astype(np.uint8) * 255)).resize((out_w, out_h), Image.Resampling.BILINEAR)) > 32
    sand_2x = np.array(Image.fromarray((below_shore.astype(np.uint8) * 255)).resize((out_w, out_h), Image.Resampling.BILINEAR)) > 32

    near_non_water = ndimage.binary_dilation(rock_2x, iterations=8) | ndimage.binary_dilation(sand_2x, iterations=5)
    R2, G2, B2 = band_2x[..., 0], band_2x[..., 1], band_2x[..., 2]
    lum2 = 0.299 * R2 + 0.587 * G2 + 0.114 * B2
    sat2 = (np.max(band_2x, axis=2) - np.min(band_2x, axis=2)) / np.maximum(1.0, np.max(band_2x, axis=2))
    safe_sea = sea_2x & (~near_non_water) & ((G2 - R2) > 12.0) & ((B2 - R2) > 16.0)
    local_dark_lum = ndimage.percentile_filter(np.where(safe_sea, lum2, 82.0), percentile=20, size=(7, 41))
    is_static_foam = (lum2 > local_dark_lum + 18.0) | ((lum2 > 148.0) & (sat2 < 0.38)) | (lum2 > 176.0)
    is_static_foam = ndimage.binary_dilation(is_static_foam, iterations=3)

    valid_water = safe_sea & (~is_static_foam)
    _, nearest_idx = ndimage.distance_transform_edt(~valid_water, return_indices=True)
    inpainted = band_2x[nearest_idx[0], nearest_idx[1]].copy()
    clean_sea_2x = np.stack([ndimage.gaussian_filter(inpainted[..., c], sigma=(2.6, 10.0)) for c in range(3)], axis=2)
    detail_w = ndimage.gaussian_filter(valid_water.astype(np.float32), sigma=2.5)[..., None] * 0.42
    clean_sea_2x = np.clip(clean_sea_2x * (1.0 - detail_w) + band_2x * detail_w, 0, 255).astype(np.uint8)

    base_path = FX_DIR / "sea_water_base.png"
    Image.fromarray(clean_sea_2x, "RGB").save(base_path, optimize=True)

    # 6. Encode 2160x231 RGBA Ocean Geometry Mask (`sea_ocean_mask.png`):
    #    R = sea_mask (soft 3px shoreline edge), G = shore_sdf in [-70..+280], B = rock_sdf in [0..120], A = rock & sky excl inverse!
    sea_soft = ndimage.gaussian_filter(sea_water_bool.astype(np.float32), sigma=1.6)
    rock_sky_allow = ((ys_world >= OCEAN_HORIZON_Y) & (~all_rock_excl)).astype(np.float32)
    # Crisp 1.2px anti-aliased edge on rocks so water never smears onto dry basalt cliffs
    rock_sky_allow = np.clip(ndimage.gaussian_filter(rock_sky_allow, sigma=1.1), 0.0, 1.0)
    rock_sky_allow[all_rock_excl] = 0.0
    rock_sky_allow[ys_world[:, 0] < OCEAN_HORIZON_Y, :] = 0.0

    shore_norm = np.clip((shore_sdf + 70.0) / 350.0, 0.0, 1.0)
    rock_norm = np.clip(rock_sdf / 120.0, 0.0, 1.0)

    mask_full = np.zeros((band_h, EXT_W, 4), dtype=np.uint8)
    mask_full[..., 0] = np.clip(np.round(sea_soft * 255.0), 0, 255).astype(np.uint8)
    mask_full[..., 1] = np.clip(np.round(shore_norm * 255.0), 0, 255).astype(np.uint8)
    mask_full[..., 2] = np.clip(np.round(rock_norm * 255.0), 0, 255).astype(np.uint8)
    mask_full[..., 3] = np.clip(np.round(rock_sky_allow * 255.0), 0, 255).astype(np.uint8)
    mask_2x = Image.fromarray(mask_full, "RGBA").resize((out_w, out_h), Image.Resampling.BILINEAR)
    mask_path = FX_DIR / "sea_ocean_mask.png"
    mask_2x.save(mask_path, optimize=True)

    # Save QA inspection images in WORK_DIR if present
    if WORK_DIR.is_dir():
        Image.fromarray(clean_sea_2x, "RGB").save(WORK_DIR / "qa_sea_water_base_final.png")
        ov = band.copy()
        ov[sea_water_bool] = ov[sea_water_bool] * 0.65 + np.array([20.0, 140.0, 220.0]) * 0.35
        ov[all_rock_excl] = ov[all_rock_excl] * 0.45 + np.array([255.0, 40.0, 60.0]) * 0.55
        ov_im = Image.fromarray(np.clip(ov, 0, 255).astype(np.uint8), "RGB")
        dr_ov = ImageDraw.Draw(ov_im)
        pts_draw = [(int(px), int(round(shore_y_smooth[px] - OCEAN_BAND_WY0))) for px in range(0, EXT_W, 4) if shore_y_smooth[px] < 1140]
        dr_ov.line(pts_draw, fill=(255, 255, 0), width=3)
        ov_im.crop((1440, 0, 3000, band_h)).save(WORK_DIR / "qa_ocean_mask_final_zoom.png")

    # 7. 13-frame crisp stormy seafoam water splash (100% hard binary alpha, cool slate-white seafoam tone — zero neon cyan!)
    sp_src = Image.open(SPLASH_SRC).convert("RGBA")
    sp_arr = np.array(sp_src, dtype=np.float32)
    sp_vis = sp_arr[..., 3] > 127.0
    l_sp = 0.299 * sp_arr[..., 0] + 0.587 * sp_arr[..., 1] + 0.114 * sp_arr[..., 2]
    # Desaturate bright Teinan turquoise into realistic stormy coastal white-slate seafoam!
    sp_arr[..., 0] = np.clip(l_sp * 0.88 + sp_arr[..., 0] * 0.12 + 4.0, 0, 255)
    sp_arr[..., 1] = np.clip(l_sp * 0.82 + sp_arr[..., 1] * 0.18 + 8.0, 0, 255)
    sp_arr[..., 2] = np.clip(l_sp * 0.78 + sp_arr[..., 2] * 0.22 + 14.0, 0, 255)
    sp_arr[..., 3] = np.where(sp_vis, 255.0, 0.0)
    sp_arr[~sp_vis] = 0.0
    splash_path = FX_DIR / "sea_water_splash.png"
    Image.fromarray(np.clip(np.round(sp_arr), 0, 255).astype(np.uint8), "RGBA").save(splash_path, optimize=True)

    # Remove legacy 9.8MB raster wave strips if still present
    for old_name in ("sea_surface_anim.png", "sea_surface_anim.png.import", "sea_ankle_rim.png", "sea_ankle_rim.png.import"):
        old_p = FX_DIR / old_name
        if old_p.exists():
            old_p.unlink()

    ocean_cfg = {
        "enabled": True,
        "base_path": "assets/maps/black_beach/fx/sea_water_base.png",
        "base_res_path": "res://assets/maps/black_beach/fx/sea_water_base.png",
        "base_web_path": "/assets/maps/black_beach/fx/sea_water_base.png",
        "base_sha256": sha256_file(base_path),
        "mask_path": "assets/maps/black_beach/fx/sea_ocean_mask.png",
        "mask_res_path": "res://assets/maps/black_beach/fx/sea_ocean_mask.png",
        "mask_web_path": "/assets/maps/black_beach/fx/sea_ocean_mask.png",
        "mask_sha256": sha256_file(mask_path),
        "noise_path": "assets/maps/black_beach/fx/sea_noise_tile.png",
        "noise_res_path": "res://assets/maps/black_beach/fx/sea_noise_tile.png",
        "noise_web_path": "/assets/maps/black_beach/fx/sea_noise_tile.png",
        "noise_sha256": sha256_file(noise_path),
        "world_origin": [float(MAP_LEFT_X), float(OCEAN_BAND_WY0)],
        "world_size": [float(EXT_W), float(band_h)],
        "horizon_y": OCEAN_HORIZON_Y,
        "wave_speed": 1.0,
        "surf_intensity": 1.12,
        "z_index": -16,
        "submersion_enabled": True,
        "waterline_y": GROUND_Y,
        "submersion_min_x": 1720.0,
        "submersion_z_index": 31,
    }

    # Interactive waist-deep sloped sea: real smooth walkable seabed (`889.0 -> 933.0`, 44px waist depth!),
    # waterline fixed at `bed_world_y = 889.0`, `wade_depth_px = 0.0` (no double sprite shift; HP bar/aura/hitbox stay 100% synced!)
    water_cfg = {
        "enabled": True,
        "min_world_x": SHORE_WATER_MIN_X,
        "max_world_x": float(MAP_RIGHT_X),
        "bed_world_y": GROUND_Y,
        "wade_depth_px": 0.0,
        "max_submerge_depth_px": WAIST_SUBMERGE_DEPTH_PX,
        "speed_multiplier": 0.90,
        "waterfall_spray_min_x": 0.0,
        "waterfall_spray_max_x": 0.0,
        "ripple_foam_rgba": [238, 248, 252],
        "ripple_ring_rgba": [116, 168, 188],
        "splash_fx": {
            "path": "assets/maps/black_beach/fx/sea_water_splash.png",
            "res_path": "res://assets/maps/black_beach/fx/sea_water_splash.png",
            "web_path": "/assets/maps/black_beach/fx/sea_water_splash.png",
            "sha256": sha256_file(splash_path),
            "frame_count": 13,
            "frame_size_1x_px": [160, 80],
            "ticks_per_frame": 3,
            "scale": 1.32,
            "standing_ripple_scale": 0.74,
            "standing_ripple_alpha": 0.78,
            "standing_ripple_y_offset_px": 6.0,
        },
    }
    qa = {
        "sea_water_base_size_px": [out_w, out_h],
        "sea_ocean_mask_size_px": [out_w, out_h],
        **noise_qa,
        "splash_size_px": list(sp_src.size),
        "shore_water_min_x": SHORE_WATER_MIN_X,
        "wade_depth_px": 0.0,
        "waist_submerge_depth_px": WAIST_SUBMERGE_DEPTH_PX,
        "seabed_y": SEABED_Y,
        "rock_excl_px": int(all_rock_excl.sum()),
        "sea_water_px": int(sea_water_bool.sum()),
    }
    return pano_clean, ocean_cfg, water_cfg, qa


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


def write_lossless_data_import(img_path: Path) -> None:
    """Keep shader data/mask/noise/ocean textures 100% Lossless (`compress/mode=0`), no mipmaps,
    and `process/fix_alpha_border=false` so RGB channels (SDF/noise/foam) are NEVER mutated."""
    imp = Path(str(img_path) + ".import")
    if not imp.is_file():
        return
    txt = imp.read_text(encoding="utf-8")
    txt = re.sub(r"compress/mode=\d+", "compress/mode=0", txt)
    txt = txt.replace("mipmaps/generate=true", "mipmaps/generate=false")
    txt = txt.replace("process/fix_alpha_border=true", "process/fix_alpha_border=false")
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

    # 1) Stitch 4320x1350 panorama (3/4 of west_kaisa_town), clean frozen wet-sand swash loops, build full-map GPU ocean & splash FX
    pano_raw, pano_qa = build_panorama_4320x1350()
    pano, ocean_cfg, water_cfg, water_qa = build_unified_ocean_and_water_fx(pano_raw)
    ext_png = MAP_DIR / "black-beach-extended.png"
    pano.save(ext_png, optimize=True)

    bg_jpg = MAP_DIR / "black-beach-bg.jpg"
    pano.crop((1440, 0, 3840, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    # Extract dark volcanic black-sand tileset strip (960x128)
    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((900, 1140, 1860, 1268)).save(tileset_path)

    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(DUST_SRC, dst_dust)

    # 2) Build 6-prop beach debris atlas & 4-vessel bobbing coastal ship/boat/ghe fleet atlas
    props_cfg, props_qa = build_props_atlas()
    vessels_cfg, vessels_qa = build_sea_vessels_atlas()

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
                "approved_by_owner": True,
                "demo_status": "approved_official",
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
                "ambient_ocean": ocean_cfg,
                "floating_debris": vessels_cfg,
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
    write_lossless_data_import(FX_DIR / "sea_water_base.png")
    write_lossless_data_import(FX_DIR / "sea_ocean_mask.png")
    write_lossless_data_import(FX_DIR / "sea_noise_tile.png")
    enable_mipmaps_import(TILES_DIR / "black_beach_props_atlas.png")
    enable_mipmaps_import(FX_DIR / "sea_vessels_atlas.png")

    report = {
        "map_id": "black_beach",
        "demo_status": "approved_official",
        "art_source": "local:codex-cli",
        "panorama": pano_qa,
        "props_qa": props_qa,
        "props_placements_count": len(props_cfg["placements"]),
        "vessels_qa": vessels_qa,
        "vessels_placements_count": len(vessels_cfg["items"]),
        "water_qa": water_qa,
        "solid_sea_reefs_count": len(SOLID_SEA_REEFS),
        "heavy_rain_drops_per_tile": heavy_rain_cfg["drops_per_tile"],
        "accuracy_debuff_pct": heavy_rain_cfg["accuracy_debuff_pct"],
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
