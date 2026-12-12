#!/usr/bin/env python3
"""Build DR7-Studio Official Map #19 `Cánh đồng Kirin` (`kirin_field`, v0.34.0 — 3600x4096).

100% standalone rebuild from 9 canonical `local:codex-cli` (`$0.00` API) source PNGs archived under
`assets/maps/kirin_field/source/` (+ `.gdignore`):
1) **True Topmost Railing Occlusion (`z_index = 42`, strictly ABOVE Hero eff z = 30 & Boss z = 40)**
   and **Sheer Translucent Clouds Above Entities (`z_index = 43`, 40 bidirectional clouds, 1 Draw Call)**.
2) **Seamless Korin Tower Geometry & Statue Ordering**:
   - `3600x4096` (`3/4` `city_outskirts` width, WebGL2/Mobile 4096 safe cap), `+20%` taller Korin Tower
     (`1800 px` dome, `758 px` Upper Sky Pillar to pending top flight portal `Cung điện Thiên Đàn`),
     golden statue pedestal cleanly in front of rear balcony railing, collar-rim seamless pillar joins,
     and sunlit-harmonized meadow flora & tower base.
3) **9 Solid Tile Boxes (`one_way = false`, synced 1:1 Client ⇄ Headless Server ⇄ Cloudflare `worker.js`)**:
   - Dome roof (`15-vertex` convex solid), Balcony veranda, Left stair ledge, Curved stair slope,
     Lower doorway floor, Lotus stone base terrace, Base plinth, Base waist, and 1st Lotus collar
     (stopped at `y = 225.0`; upper shaft remains freely crossable in flight).
4) **Solo Personal Instance (`zoned: false, personal_instance: true, zone_count: 1, max_players_per_zone: 1`)**
   with peaceful zone until quest & 2-way below-floor click-only return portal to `city_outskirts`.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
MAP_DIR = ROOT / "assets" / "maps" / "kirin_field"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"

CITY_OUTSKIRTS_DIR = ROOT / "assets" / "maps" / "city_outskirts"
ROCKY_DUST_SRC = ROOT / "assets" / "maps" / "rocky_plateau" / "fx" / "ground_dust.png"

# World geometry — Width = 3600 (3/4 city_outskirts), Height = 4096 (exact WebGL2/Mobile 4096 safe cap!)
EXT_W = 3600
EXT_H = 4096
LOWER_H = 1350
UPPER_H = EXT_H - LOWER_H  # 2746

MAP_LEFT_X = -240
MAP_RIGHT_X = 3360   # -240 + 3600
MAP_TOP_Y = -2956    # 1140 - 4096
MAP_BOTTOM_Y = 1140
GROUND_Y = 878.0
ENTRY_SPAWN_X = 40.0
MIN_FLIGHT_Y = -2780.0
TILE_PX = 32

# Korin Tower Demo v2 geometry (+20% height = +540 px higher dome vs v1, 1800 px dome width, upper sky pillar to MAP_TOP_Y!)
TOWER_CENTER_X = 2340.0
TOWER_BASE_BOTTOM_Y = 860.0
TOWER_DOME_PEAK_TARGET_Y = -2198.0   # Demo v1 was -1658.1 -> exact +540 px (+20% tower height!)
TOWER_HEAD_TARGET_W = 1800.0         # Exact 1/2 of 3600 px Kirin Field width

FLOOR_PROFILE: list[dict[str, Any]] = [
    {"x": float(MAP_LEFT_X), "y": GROUND_Y, "walkable": True},
    {"x": float(MAP_RIGHT_X), "y": GROUND_Y, "walkable": True},
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def ensure_dirs() -> None:
    for d in (MAP_DIR, TILES_DIR, FX_DIR):
        d.mkdir(parents=True, exist_ok=True)


def dp_min_cut_seam(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """Compute minimum-energy vertical seam across overlapping RGB arrays (H, W, 3)."""
    h, w, _ = a.shape
    diff = np.mean(np.abs(a.astype(np.float32) - b.astype(np.float32)), axis=2)
    margin = max(12, w // 6)
    diff[:, :margin] += 400.0
    diff[:, w - margin:] += 400.0

    cost = np.zeros((h, w), dtype=np.float32)
    back = np.zeros((h, w), dtype=np.int16)
    cost[0] = diff[0]
    for y in range(1, h):
        prev = cost[y - 1]
        c_left = np.concatenate(([1e9], prev[:-1]))
        c_mid = prev
        c_right = np.concatenate((prev[1:], [1e9]))
        stacked = np.stack([c_left, c_mid, c_right], axis=0)
        idx = np.argmin(stacked, axis=0)
        cost[y] = diff[y] + stacked[idx, np.arange(w)]
        back[y] = idx - 1

    seam = np.zeros(h, dtype=np.int32)
    seam[h - 1] = int(np.argmin(cost[h - 1]))
    for y in range(h - 2, -1, -1):
        seam[y] = int(np.clip(seam[y + 1] + back[y + 1, seam[y + 1]], 0, w - 1))
    return seam


def build_panorama_3600x4096() -> tuple[Image.Image, dict[str, Any]]:
    """Stitch seamless 3600x1350 green-grass flower field (with connecting stepping-stone trail) + 3600x2746 high-altitude anime sky."""
    p_left = Image.open(SOURCE_DIR / "kirin_v3_panel_left.png").convert("RGB")
    p_right = Image.open(SOURCE_DIR / "kirin_v2_panel_right.png").convert("RGB")
    sky_src = Image.open(SOURCE_DIR / "kirin_v1_sky_upper.png").convert("RGB")

    pw = 2025
    left_s = np.array(p_left.resize((pw, LOWER_H), Image.Resampling.LANCZOS), dtype=np.float32)
    right_s = np.array(p_right.resize((pw, LOWER_H), Image.Resampling.LANCZOS), dtype=np.float32)
    ov = pw * 2 - EXT_W  # 450

    ov_l = left_s[:, pw - ov:]
    ov_r = right_s[:, :ov]
    seam = dp_min_cut_seam(ov_l, ov_r)
    seam_mae = float(np.mean([np.mean(np.abs(ov_l[y, seam[y]] - ov_r[y, seam[y]])) for y in range(LOWER_H)]))

    lower = np.zeros((LOWER_H, EXT_W, 3), dtype=np.float32)
    lower[:, :pw - ov] = left_s[:, :pw - ov]
    lower[:, pw:] = right_s[:, ov:]

    xs_ov = np.arange(ov, dtype=np.float32)[None, :]
    seam_f = seam[:, None].astype(np.float32)
    alpha_r = np.clip((xs_ov - (seam_f - 14.0)) / 28.0, 0.0, 1.0)
    alpha_r = alpha_r * alpha_r * (3.0 - 2.0 * alpha_r)
    lower[:, pw - ov:pw] = ov_l * (1.0 - alpha_r[:, :, None]) + ov_r * alpha_r[:, :, None]

    # Upper sky canvas (`3600 x (2746 + 190)`): keep crisp cloud sea along mid-sky and smooth cerulean above!
    blend_h = 190
    upper_raw_h = UPPER_H + blend_h  # 2936
    sky_resized = np.array(sky_src.resize((EXT_W, upper_raw_h), Image.Resampling.LANCZOS), dtype=np.float32)

    target_join_rgb = lower[:24].mean(axis=0)
    k_w = 181
    pad_t = np.pad(target_join_rgb, ((k_w // 2, k_w // 2), (0, 0)), mode="edge")
    cs = np.cumsum(np.vstack([np.zeros((1, 3), dtype=np.float32), pad_t]), axis=0)
    target_smooth = (cs[k_w:] - cs[:-k_w]) / float(k_w)

    ys_u = np.linspace(0.0, 1.0, upper_raw_h, dtype=np.float32)[:, None]
    w_match = np.clip((ys_u - 0.62) / 0.34, 0.0, 1.0)
    w_match = w_match * w_match * (3.0 - 2.0 * w_match)

    airy_cerulean = np.array([42.0, 178.0, 248.0], dtype=np.float32)
    blended_join = target_smooth * 0.58 + airy_cerulean[None, :] * 0.42

    ly = np.linspace(0.0, 1.0, 190, dtype=np.float32)[:, None]
    lw = (1.0 - ly) * (1.0 - ly)
    lower_top = lower[:190].copy()
    l_cloud = np.clip((lower_top[:, :, 0] - 150.0) / 80.0, 0.0, 1.0)
    l_eff = lw * (1.0 - 0.90 * l_cloud)
    lower[:190] = lower_top * (1.0 - l_eff[:, :, None]) + blended_join[None, :, :] * l_eff[:, :, None]

    sky_r = sky_resized[:, :, 0]
    cloud_protect = np.clip((sky_r - 170.0) / 60.0, 0.0, 1.0)
    eff_w = w_match * (1.0 - 0.88 * cloud_protect)
    sky_harmonized = sky_resized * (1.0 - eff_w[:, :, None]) + blended_join[None, :, :] * eff_w[:, :, None]

    full = np.zeros((EXT_H, EXT_W, 3), dtype=np.float32)
    full[:UPPER_H] = sky_harmonized[:UPPER_H]
    full[UPPER_H + blend_h:] = lower[blend_h:]

    tb = np.linspace(0.0, 1.0, blend_h, dtype=np.float32)[:, None, None]
    tb_smooth = tb * tb * (3.0 - 2.0 * tb)
    full[UPPER_H:UPPER_H + blend_h] = (
        sky_harmonized[UPPER_H:UPPER_H + blend_h] * (1.0 - tb_smooth)
        + lower[:blend_h] * tb_smooth
    )

    pano_img = Image.fromarray(np.clip(np.round(full), 0, 255).astype(np.uint8), mode="RGB")
    join_mae = float(np.mean(np.abs(full[UPPER_H - 1] - full[UPPER_H + 1])))
    qa = {
        "size_px": [EXT_W, EXT_H],
        "lower_overlap_px": ov,
        "dp_seam_mae": round(seam_mae, 3),
        "sky_join_mae": round(join_mae, 3),
        "lower_luma_mean": round(float(np.mean(0.299 * lower[:, :, 0] + 0.587 * lower[:, :, 1] + 0.114 * lower[:, :, 2])), 2),
    }
    return pano_img, qa


def key_magenta_sprite(
    img_rgb: Image.Image,
    *,
    strict_for_pink_flowers: bool = False,
) -> tuple[Image.Image, dict[str, Any]]:
    """Two-stage Constitution chroma keying: punch 100% outer & enclosed magenta pockets + 1px despill."""
    arr = np.array(img_rgb.convert("RGB"), dtype=np.int16)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    if strict_for_pink_flowers:
        core_key = (r >= 205) & (b >= 205) & (g <= 58) & (np.abs(r - b) <= 45)
        fringe_key = (r >= 175) & (b >= 175) & (g <= 95) & (np.abs(r - b) <= 55) & ((np.minimum(r, b) - g) >= 85)
    else:
        core_key = (r >= 115) & (b >= 115) & ((np.minimum(r, b) - g) >= 28)
        fringe_key = (r >= 95) & (b >= 95) & ((np.minimum(r, b) - g) >= 18)

    alpha = np.where(core_key, 0, 255).astype(np.uint8)
    for _ in range(2):
        trans = alpha == 0
        near_trans = np.zeros_like(trans)
        near_trans[1:, :] |= trans[:-1, :]
        near_trans[:-1, :] |= trans[1:, :]
        near_trans[:, 1:] |= trans[:, :-1]
        near_trans[:, :-1] |= trans[:, 1:]
        alpha[near_trans & fringe_key] = 0

    out_rgb = arr.copy()
    trans = alpha == 0
    rim = np.zeros_like(trans)
    rim[1:, :] |= trans[:-1, :]
    rim[:-1, :] |= trans[1:, :]
    rim[:, 1:] |= trans[:, :-1]
    rim[:, :-1] |= trans[:, 1:]
    rim &= (alpha == 255)

    ry, rx = np.where(rim)
    for y, x in zip(ry.tolist(), rx.tolist()):
        pr, pg, pb = int(out_rgb[y, x, 0]), int(out_rgb[y, x, 1]), int(out_rgb[y, x, 2])
        spill = min(pr, pb) - pg
        if spill > 18:
            nr_list, ng_list, nb_list = [], [], []
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and alpha[ny, nx] == 255 and not rim[ny, nx]:
                        nr_list.append(int(arr[ny, nx, 0]))
                        ng_list.append(int(arr[ny, nx, 1]))
                        nb_list.append(int(arr[ny, nx, 2]))
            if nr_list:
                out_rgb[y, x, 0] = int(round(sum(nr_list) / len(nr_list)))
                out_rgb[y, x, 1] = int(round(sum(ng_list) / len(ng_list)))
                out_rgb[y, x, 2] = int(round(sum(nb_list) / len(nb_list)))
            if not strict_for_pink_flowers and (min(int(out_rgb[y, x, 0]), int(out_rgb[y, x, 2])) - int(out_rgb[y, x, 1])) > 16:
                cap = min(255, int(out_rgb[y, x, 1]) + 12)
                out_rgb[y, x, 0] = min(int(out_rgb[y, x, 0]), cap)
                out_rgb[y, x, 2] = min(int(out_rgb[y, x, 2]), cap)

    out_rgb[alpha == 0] = 0

    opaque_key_px = int((core_key & (alpha > 0)).sum())
    rim_count = int(rim.sum())
    rim_spill_px = int((((np.minimum(out_rgb[:, :, 0], out_rgb[:, :, 2]) - out_rgb[:, :, 1]) > 42) & rim).sum())
    if strict_for_pink_flowers:
        rim_spill_px = int((((out_rgb[:, :, 0] > 205) & (out_rgb[:, :, 2] > 205) & (out_rgb[:, :, 1] < 55)) & rim).sum())
    outer_ring_spill = float(rim_spill_px) / float(max(1, rim_count))

    enclosed_key_pockets = 0
    if opaque_key_px > 0:
        visited = np.zeros((h, w), dtype=bool)
        rem_mask = core_key & (alpha > 0)
        ys_k, xs_k = np.where(rem_mask)
        for sy, sx in zip(ys_k.tolist(), xs_k.tolist()):
            if visited[sy, sx]:
                continue
            enclosed_key_pockets += 1
            q = deque([(sy, sx)])
            visited[sy, sx] = True
            while q:
                cy, cx = q.popleft()
                for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < h and 0 <= nx < w and rem_mask[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        q.append((ny, nx))

    hard_px = int(((alpha == 0) | (alpha == 255)).sum())
    alpha_hardness_pct = 100.0 * float(hard_px) / float(h * w)

    rgba = np.dstack([np.clip(out_rgb, 0, 255).astype(np.uint8), alpha])
    return Image.fromarray(rgba, mode="RGBA"), {
        "enclosed_key_pockets": enclosed_key_pockets,
        "opaque_key_px": opaque_key_px,
        "outer_ring_spill_fraction": round(outer_ring_spill, 5),
        "alpha_hardness_pct": round(alpha_hardness_pct, 2),
    }


def crop_rgba_tight(img: Image.Image, pad: int = 2) -> tuple[Image.Image, tuple[int, int, int, int]]:
    arr = np.array(img)
    ys, xs = np.where(arr[:, :, 3] > 0)
    if len(xs) == 0:
        return img, (0, 0, img.width, img.height)
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(img.width, int(xs.max()) + 1 + pad)
    y1 = min(img.height, int(ys.max()) + 1 + pad)
    return img.crop((x0, y0, x1, y1)), (x0, y0, x1, y1)


def extract_soft_cloud_rgba(crop_rgb: Image.Image) -> Image.Image:
    """Convert pure-black-background white anime clouds into clean soft-alpha RGBA (0 dark fringes!)."""
    arr = np.array(crop_rgb.convert("RGB"), dtype=np.float32) / 255.0
    lum = np.max(arr, axis=2)
    a = np.clip((lum - 0.025) / 0.90, 0.0, 1.0)
    a = np.power(a, 0.88)
    h, w = a.shape
    fade_x = np.minimum(np.arange(w, dtype=np.float32), np.arange(w - 1, -1, -1, dtype=np.float32))
    fade_y = np.minimum(np.arange(h, dtype=np.float32), np.arange(h - 1, -1, -1, dtype=np.float32))
    edge_mask = np.clip(np.minimum(fade_x[None, :], fade_y[:, None]) / 8.0, 0.0, 1.0)
    a *= edge_mask

    denom = np.maximum(lum, 0.06)[:, :, None]
    unpre = np.clip(arr / denom, 0.0, 1.0)
    lift = np.clip((0.35 - lum) / 0.35, 0.0, 1.0)[:, :, None]
    ice_white = np.array([[[0.96, 0.985, 1.0]]], dtype=np.float32)
    clean_rgb = unpre * (1.0 - 0.80 * lift) + ice_white * (0.80 * lift)
    clean_rgb = np.clip(clean_rgb * 0.25 + np.maximum(clean_rgb, 0.84) * 0.75, 0.0, 1.0)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(np.round(clean_rgb * 255.0), 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(np.round(a * 255.0), 0, 255).astype(np.uint8)
    rgba[rgba[:, :, 3] < 3] = 0
    return Image.fromarray(rgba, mode="RGBA")


def build_clouds_atlas_and_cfg() -> tuple[dict[str, Any], dict[str, Any]]:
    """Pack 6 soft translucent drifting anime clouds via 2D Connected-Component Ownership
    + 40 bidirectional items spanning ALL altitudes (lower shaft, balcony, dome roof, & upper sky pillar!).
    """
    raw = Image.open(SOURCE_DIR / "kirin_v1_clouds.png").convert("RGB")
    full_soft = extract_soft_cloud_rgba(raw)
    f_arr = np.array(full_soft)
    h, w, _ = f_arr.shape

    mask = f_arr[:, :, 3] >= 12
    dil = mask.copy()
    for _ in range(5):
        nd = dil.copy()
        nd[1:, :] |= dil[:-1, :]
        nd[:-1, :] |= dil[1:, :]
        nd[:, 1:] |= dil[:, :-1]
        nd[:, :-1] |= dil[:, 1:]
        dil = nd

    ds = 4
    small = dil[::ds, ::ds]
    sh, sw = small.shape
    labels = np.zeros((sh, sw), dtype=np.int32)
    comps: list[tuple[int, int, int, int, int, int]] = []
    cur_lbl = 0
    for sy in range(sh):
        for sx in range(sw):
            if small[sy, sx] and labels[sy, sx] == 0:
                cur_lbl += 1
                q = deque([(sy, sx)])
                labels[sy, sx] = cur_lbl
                x0 = x1 = sx
                y0 = y1 = sy
                area = 0
                while q:
                    cy, cx = q.popleft()
                    area += 1
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < sh and 0 <= nx < sw and small[ny, nx] and labels[ny, nx] == 0:
                            labels[ny, nx] = cur_lbl
                            q.append((ny, nx))
                comps.append((area, cur_lbl, x0 * ds, y0 * ds, min(w, (x1 + 1) * ds), min(h, (y1 + 1) * ds)))

    comps.sort(key=lambda t: t[0], reverse=True)
    top6 = comps[:6]
    top6.sort(key=lambda t: (int(((t[3] + t[5]) * 0.5) // (h / 3.0)), (t[2] + t[4]) * 0.5))
    cloud_names = [
        "cloud_veil_long",
        "cloud_cumulus_tall",
        "cloud_puff_wide",
        "cloud_ribbon_drift",
        "cloud_tuft_soft",
        "cloud_bank_ethereal",
    ]
    lbl_full = np.repeat(np.repeat(labels, ds, axis=0), ds, axis=1)[:h, :w]

    extracted: list[tuple[str, Image.Image]] = []
    for cid, (_area, lid, bx0, by0, bx1, by1) in zip(cloud_names, top6):
        pad_c = 12
        cx0 = max(0, bx0 - pad_c)
        cy0 = max(0, by0 - pad_c)
        cx1 = min(w, bx1 + pad_c)
        cy1 = min(h, by1 + pad_c)
        sub = f_arr[cy0:cy1, cx0:cx1].copy()
        sub_lbl = lbl_full[cy0:cy1, cx0:cx1]
        sub[(sub_lbl > 0) & (sub_lbl != lid)] = 0
        tight, _ = crop_rgba_tight(Image.fromarray(sub, mode="RGBA"), pad=4)
        if tight.width > 540:
            nh = max(32, int(round(tight.height * (540.0 / tight.width))))
            tight = tight.resize((540, nh), Image.Resampling.LANCZOS)
        extracted.append((cid, tight))

    pad = 16
    col_w = max(im.width for _, im in extracted)
    row_hs = [
        max(extracted[0][1].height, extracted[1][1].height),
        max(extracted[2][1].height, extracted[3][1].height),
        max(extracted[4][1].height, extracted[5][1].height),
    ]
    atlas_w = ((pad * 3 + col_w * 2 + 31) // 32) * 32
    atlas_h = ((pad * 4 + sum(row_hs) + 31) // 32) * 32
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    sprites: dict[str, list[int]] = {}

    y_cur = pad
    for ri in range(3):
        for ci in range(2):
            cid, cim = extracted[ri * 2 + ci]
            px = pad + ci * (col_w + pad)
            atlas.paste(cim, (px, y_cur))
            sprites[cid] = [px, y_cur, cim.width, cim.height]
        y_cur += row_hs[ri] + pad

    atlas_path = FX_DIR / "kirin_clouds_atlas.png"
    atlas.save(atlas_path, optimize=True)

    # 40 sheer translucent clouds drifting BACK & FORTH (`dir_sign = +1 / -1`) across ALL 4 altitude bands!
    # Every cloud uses sheer `max_alpha = 0.30..0.46` so Goku/Tapion stay 100% visible through every cloud!
    cloud_specs = [
        # Band 1 — Lower pillar shaft (wy = +160 .. -340) [7 clouds]
        ("cld_b1_01", "cloud_veil_long",     340.0,   145.0,  1.0, 22.0, 1.45, 1.08, 0.34, 10.0, 0.09, 0.04, False),
        ("cld_b1_02", "cloud_bank_ethereal", 1920.0,   65.0, -1.0, 26.0, 1.55, 1.15, 0.39, 12.0, 0.08, 0.21, False),
        ("cld_b1_03", "cloud_ribbon_drift",  2780.0,  160.0, -1.0, 19.0, 1.42, 1.05, 0.33,  9.0, 0.10, 0.47, True),
        ("cld_b1_04", "cloud_puff_wide",     1120.0,  -65.0,  1.0, 24.0, 1.38, 1.05, 0.37, 11.0, 0.08, 0.70, False),
        ("cld_b1_05", "cloud_cumulus_tall",  2360.0, -140.0,  1.0, 17.0, 1.48, 1.12, 0.38, 12.0, 0.07, 0.16, True),
        ("cld_b1_06", "cloud_veil_long",     3120.0, -245.0, -1.0, 28.0, 1.52, 1.06, 0.35,  8.0, 0.11, 0.62, False),
        ("cld_b1_07", "cloud_bank_ethereal",  780.0, -320.0,  1.0, 27.0, 1.65, 1.20, 0.41, 14.0, 0.08, 0.11, False),
        # Band 2 — Mid-upper pillar shaft (+20% extended shaft band: wy = -380 .. -1080) [9 clouds]
        ("cld_b2_01", "cloud_ribbon_drift",  2140.0, -420.0, -1.0, 32.0, 1.65, 1.15, 0.42, 12.0, 0.09, 0.34, False),
        ("cld_b2_02", "cloud_cumulus_tall",  1520.0, -530.0,  1.0, 21.0, 1.58, 1.16, 0.42, 15.0, 0.07, 0.56, False),
        ("cld_b2_03", "cloud_puff_wide",     2560.0, -610.0, -1.0, 25.0, 1.62, 1.18, 0.43, 13.0, 0.08, 0.79, True),
        ("cld_b2_04", "cloud_veil_long",     2020.0, -700.0,  1.0, 34.0, 1.75, 1.12, 0.40, 10.0, 0.10, 0.27, True),
        ("cld_b2_05", "cloud_bank_ethereal", 3020.0, -785.0, -1.0, 23.0, 1.68, 1.20, 0.43, 14.0, 0.08, 0.88, False),
        ("cld_b2_06", "cloud_tuft_soft",     1840.0, -865.0, -1.0, 36.0, 1.32, 1.05, 0.38, 11.0, 0.11, 0.42, False),
        ("cld_b2_07", "cloud_ribbon_drift",   360.0, -920.0,  1.0, 27.0, 1.58, 1.12, 0.39, 12.0, 0.09, 0.67, False),
        ("cld_b2_08", "cloud_puff_wide",     2280.0, -985.0,  1.0, 24.0, 1.64, 1.14, 0.42, 12.0, 0.08, 0.19, False),
        ("cld_b2_09", "cloud_bank_ethereal", 1240.0, -1060.0, -1.0, 29.0, 1.70, 1.18, 0.41, 13.0, 0.09, 0.53, True),
        # Band 3 — HIGH TOWER TIER: Lower Bowl, Staircase, Balcony Veranda & Dome Roof (wy = -1140 .. -2160) [12 clouds!]
        ("cld_b3_01", "cloud_veil_long",     1740.0, -1180.0,  1.0, 30.0, 1.72, 1.08, 0.40, 10.0, 0.09, 0.08, False),
        ("cld_b3_02", "cloud_ribbon_drift",  2680.0, -1260.0, -1.0, 26.0, 1.68, 1.08, 0.42, 11.0, 0.08, 0.31, True),
        ("cld_b3_03", "cloud_puff_wide",     1160.0, -1355.0,  1.0, 23.0, 1.56, 1.10, 0.40, 12.0, 0.08, 0.64, False),
        ("cld_b3_04", "cloud_bank_ethereal", 2240.0, -1440.0, -1.0, 28.0, 1.72, 1.14, 0.41, 11.0, 0.09, 0.17, False),
        ("cld_b3_05", "cloud_veil_long",     2880.0, -1525.0,  1.0, 33.0, 1.78, 1.06, 0.39,  9.0, 0.10, 0.49, True),
        ("cld_b3_06", "cloud_cumulus_tall",  1660.0, -1620.0, -1.0, 22.0, 1.55, 1.10, 0.40, 12.0, 0.07, 0.77, False),
        ("cld_b3_07", "cloud_ribbon_drift",  2440.0, -1720.0,  1.0, 31.0, 1.70, 1.08, 0.41, 10.0, 0.09, 0.25, False),
        ("cld_b3_08", "cloud_tuft_soft",     1960.0, -1815.0, -1.0, 27.0, 1.38, 1.02, 0.37, 10.0, 0.10, 0.85, True),
        ("cld_b3_09", "cloud_bank_ethereal",  860.0, -1890.0,  1.0, 24.0, 1.65, 1.12, 0.39, 12.0, 0.08, 0.41, False),
        ("cld_b3_10", "cloud_puff_wide",     2720.0, -1975.0, -1.0, 25.0, 1.60, 1.10, 0.41, 11.0, 0.08, 0.68, True),
        ("cld_b3_11", "cloud_veil_long",     2140.0, -2065.0,  1.0, 32.0, 1.76, 1.06, 0.40,  9.0, 0.09, 0.12, False),
        ("cld_b3_12", "cloud_ribbon_drift",  1480.0, -2145.0, -1.0, 28.0, 1.66, 1.05, 0.41, 10.0, 0.09, 0.59, False),
        # Band 4 — UPPER SKY PILLAR TO `Cung điện Thiên Đàn` (wy = -2220 .. -2880) [12 clouds!]
        ("cld_b4_01", "cloud_bank_ethereal", 2320.0, -2240.0,  1.0, 26.0, 1.72, 1.12, 0.42, 11.0, 0.08, 0.06, False),
        ("cld_b4_02", "cloud_veil_long",     2960.0, -2315.0, -1.0, 34.0, 1.74, 1.04, 0.39,  9.0, 0.10, 0.38, True),
        ("cld_b4_03", "cloud_puff_wide",     1740.0, -2385.0,  1.0, 24.0, 1.58, 1.08, 0.41, 11.0, 0.08, 0.72, False),
        ("cld_b4_04", "cloud_cumulus_tall",  2560.0, -2460.0, -1.0, 21.0, 1.56, 1.12, 0.42, 12.0, 0.07, 0.19, True),
        ("cld_b4_05", "cloud_ribbon_drift",  2080.0, -2535.0,  1.0, 30.0, 1.68, 1.06, 0.40, 10.0, 0.09, 0.51, False),
        ("cld_b4_06", "cloud_tuft_soft",     2460.0, -2605.0, -1.0, 29.0, 1.38, 1.00, 0.37,  9.0, 0.10, 0.83, False),
        ("cld_b4_07", "cloud_bank_ethereal", 1420.0, -2670.0,  1.0, 25.0, 1.66, 1.12, 0.41, 11.0, 0.08, 0.28, True),
        ("cld_b4_08", "cloud_veil_long",     2340.0, -2730.0, -1.0, 32.0, 1.76, 1.04, 0.39,  9.0, 0.09, 0.65, False),
        ("cld_b4_09", "cloud_puff_wide",     2840.0, -2795.0,  1.0, 23.0, 1.56, 1.08, 0.40, 10.0, 0.08, 0.14, False),
        ("cld_b4_10", "cloud_ribbon_drift",  1920.0, -2855.0, -1.0, 27.0, 1.66, 1.04, 0.38,  8.0, 0.09, 0.46, True),
        ("cld_b4_11", "cloud_cumulus_tall",   680.0, -2490.0,  1.0, 22.0, 1.52, 1.10, 0.36, 11.0, 0.07, 0.77, False),
        ("cld_b4_12", "cloud_bank_ethereal", 3160.0, -2620.0, -1.0, 24.0, 1.60, 1.10, 0.37, 10.0, 0.08, 0.91, False),
    ]

    items = []
    for (cid, sid, sx, by, dsign, spd, sc, scy, ma, bamp, bfreq, ph, flx) in cloud_specs:
        items.append({
            "id": cid,
            "sprite_id": sid,
            "start_x": sx,
            "base_y": by,
            "dir_sign": dsign,
            "speed_px_s": spd,
            "gust_amp_px": 0.0,
            "gust_freq_hz": 0.1,
            "bob_amp_px": bamp,
            "bob_freq_hz": bfreq,
            "lift_amp_px": 0.0,
            "lift_freq_hz": 0.1,
            "spin_deg_s": 0.0,
            "tilt_amp_deg": 0.0,
            "tilt_freq_hz": 0.1,
            "flutter_amp": 0.0,
            "flutter_hz": 0.1,
            "scale": sc,
            "scale_y": scy,
            "max_alpha": ma,
            "phase": ph,
            "flip_x": flx,
        })

    clouds_cfg = {
        "enabled": True,
        "motion_mode": "drifting_clouds",
        "atlas_path": "assets/maps/kirin_field/fx/kirin_clouds_atlas.png",
        "atlas_res_path": "res://assets/maps/kirin_field/fx/kirin_clouds_atlas.png",
        "atlas_web_path": "/assets/maps/kirin_field/fx/kirin_clouds_atlas.png",
        "sha256": sha256_file(atlas_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "direction": "bidirectional",
        "min_world_x": float(MAP_LEFT_X),
        "max_world_x": float(MAP_RIGHT_X),
        "sync_inverse_fog_wave": False,
        "z_index": 43,
        "texture_filter": "linear_mipmap",
        "sprites": sprites,
        "items": items,
    }
    return clouds_cfg, {"atlas_size_px": [atlas_w, atlas_h], "cloud_count": len(items)}


def clean_largest_components(rgba_img: Image.Image, min_ratio: float = 0.04) -> Image.Image:
    """Drop tiny stray edge-cut grass/leaf fragments while keeping all real petals/stems."""
    arr = np.array(rgba_img)
    fg = arr[:, :, 3] > 0
    h, w = fg.shape
    vis = np.zeros((h, w), dtype=bool)
    comps: list[list[tuple[int, int]]] = []
    for sy in range(h):
        for sx in range(w):
            if fg[sy, sx] and not vis[sy, sx]:
                q = deque([(sy, sx)])
                vis[sy, sx] = True
                pts: list[tuple[int, int]] = []
                while q:
                    cy, cx = q.popleft()
                    pts.append((cy, cx))
                    for ddy, ddx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + ddy, cx + ddx
                        if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                comps.append(pts)
    if not comps:
        return rgba_img
    max_a = max(len(c) for c in comps)
    out = np.zeros_like(arr)
    for c in comps:
        if len(c) >= max(24, int(max_a * min_ratio)):
            for cy, cx in c:
                out[cy, cx] = arr[cy, cx]
    return Image.fromarray(out, mode="RGBA")


def harmonize_flora_to_meadow(rgba_img: Image.Image, *, lift_stones: bool = False) -> Image.Image:
    """Harmonize dark olive foliage & harsh shadows in flora props to match bright sunlit Kirin Field meadow
    while preserving crisp cel-ink outlines and vibrant flower petals (`image copy 5.png`)."""
    arr = np.array(rgba_img, dtype=np.float32)
    op = arr[:, :, 3] > 128
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    luma = 0.299 * r + 0.587 * g + 0.114 * b

    not_ink = op & (maxc >= 46.0)
    is_green = not_ink & (g > r + 4.0) & (g > b + 6.0)
    g_norm = np.clip(g / 255.0, 0.0, 1.0)
    g_lifted = np.power(g_norm, 0.72) * 255.0
    g_new = np.clip(g * 0.22 + g_lifted * 0.78 + 12.0, 0.0, 245.0)
    r_new = np.clip(r * 0.72 + g_new * 0.28 + 8.0, 0.0, 232.0)
    b_new = np.clip(b * 0.74 + 4.0, 0.0, 145.0)

    r_out = np.where(is_green, r_new, r)
    g_out = np.where(is_green, g_new, g)
    b_out = np.where(is_green, b_new, b)

    is_foliage_shadow = op & (maxc >= 30.0) & (maxc < 72.0) & (g >= r - 2.0) & (g >= b)
    r_out = np.where(is_foliage_shadow, np.clip(r_out * 1.15 + 14.0, 0, 255), r_out)
    g_out = np.where(is_foliage_shadow, np.clip(g_out * 1.38 + 26.0, 0, 255), g_out)
    b_out = np.where(is_foliage_shadow, np.clip(b_out * 0.90 + 6.0, 0, 255), b_out)

    if lift_stones:
        sat = maxc - minc
        is_grey_stone = not_ink & (~is_green) & (sat < 36.0) & (luma >= 48.0) & (luma <= 185.0)
        r_out = np.where(is_grey_stone, np.clip(r_out * 1.18 + 26.0, 0, 238), r_out)
        g_out = np.where(is_grey_stone, np.clip(g_out * 1.13 + 22.0, 0, 228), g_out)
        b_out = np.where(is_grey_stone, np.clip(b_out * 0.98 + 10.0, 0, 200), b_out)

    is_petal = not_ink & (~is_green) & (luma > 85.0) & ((maxc - minc) >= 30.0)
    r_out = np.where(is_petal, np.clip(r_out * 1.05 + 6.0, 0, 255), r_out)
    g_out = np.where(is_petal, np.clip(g_out * 1.05 + 5.0, 0, 255), g_out)
    b_out = np.where(is_petal, np.clip(b_out * 1.03 + 4.0, 0, 255), b_out)

    out = arr.copy()
    out[:, :, 0] = r_out
    out[:, :, 1] = g_out
    out[:, :, 2] = b_out
    out[arr[:, :, 3] == 0] = 0
    return Image.fromarray(np.clip(np.round(out), 0, 255).astype(np.uint8), mode="RGBA")


def patch_statue_in_front_of_railing(head_raw: Image.Image) -> Image.Image:
    """Surgically composite the Codex CLI golden stepped pedestal cleanly IN FRONT OF the white balcony railing
    while preserving 100% of the surrounding columns, railing bars, dome, and stairs."""
    patch_path = SOURCE_DIR / "kirin_v4_statue_patch.png"
    if not patch_path.is_file():
        return head_raw
    patch_480 = Image.open(patch_path).convert("RGB").resize((480, 320), Image.Resampling.LANCZOS)
    ref_480 = head_raw.crop((528, 330, 1008, 650))
    al_arr = np.array(patch_480, dtype=np.uint8)
    al_i = al_arr.astype(np.int16)
    r, g, b = al_i[:, :, 0], al_i[:, :, 1], al_i[:, :, 2]
    is_mag = (r >= 115) & (b >= 115) & ((np.minimum(r, b) - g) >= 28)
    is_gold = (~is_mag) & ((r - b) >= 42) & (g >= 60) & (r >= 110)
    is_white_rail = (~is_mag) & (b >= 135) & ((r - b) < 42)
    yy, xx = np.mgrid[0:320, 0:480]
    roi = (xx >= 158) & (xx <= 322) & (yy >= 175) & (yy <= 246)
    allowed = roi & (~is_mag) & (~is_white_rail)

    gold_seed = is_gold & roi
    vis = np.zeros_like(gold_seed)
    best_comp: list[tuple[int, int]] = []
    for sy, sx in zip(*np.where(gold_seed)):
        if vis[sy, sx]:
            continue
        q = deque([(int(sy), int(sx))])
        vis[sy, sx] = True
        comp: list[tuple[int, int]] = []
        while q:
            cy, cx = q.popleft()
            comp.append((cy, cx))
            for ddy, ddx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + ddy, cx + ddx
                if 0 <= ny < 320 and 0 <= nx < 480 and allowed[ny, nx] and not vis[ny, nx]:
                    vis[ny, nx] = True
                    q.append((ny, nx))
        if len(comp) > len(best_comp):
            best_comp = comp

    ped_mask = np.zeros((320, 480), dtype=bool)
    for cy, cx in best_comp:
        ped_mask[cy, cx] = True
    d1 = ped_mask.copy()
    d1[1:, :] |= ped_mask[:-1, :]
    d1[:-1, :] |= ped_mask[1:, :]
    d1[:, 1:] |= ped_mask[:, :-1]
    d1[:, :-1] |= ped_mask[:, 1:]
    ped_mask = d1 & allowed

    out_480 = np.array(ref_480).copy()
    out_480[ped_mask] = al_arr[ped_mask]
    merged = head_raw.copy()
    merged.paste(Image.fromarray(out_480, mode="RGB"), (528, 330))
    return merged


def build_tower_and_flora_atlas(
    pano: Image.Image,
    *,
    preview_out: Path | None = None,
) -> tuple[dict[str, Any], dict[str, Any], list[dict[str, Any]], dict[str, Any]]:
    """Key Korin Tower v4 (statue pedestal in front of railing, collar-rim seamless pillar joins,
    sunlit-harmonized meadow flora + tower base), standalone foreground stair rail (`z=42`),
    and 9 solid Tile Boxes (`one_way = False`) into ONE PNG atlas <= 4096x4096.
    """
    qa_all: dict[str, Any] = {}

    # 1. Key Tower Head v2 + surgical Codex CLI statue-in-front-of-railing patch
    head_raw = patch_statue_in_front_of_railing(
        Image.open(SOURCE_DIR / "kirin_v2_tower_head.png").convert("RGB")
    )
    head_rgba, qa_head = key_magenta_sprite(head_raw, strict_for_pink_flowers=False)
    head_tight, head_box = crop_rgba_tight(head_rgba, pad=2)
    hx0, hy0, hx1, hy1 = head_box
    head_arr = np.array(head_tight)
    head_fg = head_arr[:, :, 3] > 0

    row_spans = []
    for y in range(head_tight.height):
        xs = np.where(head_fg[y])[0]
        if len(xs):
            row_spans.append((int(xs.max() - xs.min() + 1), int(xs.min()), int(xs.max())))
    max_span_px, _, _ = max(row_spans, key=lambda t: t[0])
    head_scale = TOWER_HEAD_TARGET_W / float(max_span_px)  # ~1.5680

    # Measure EXACT straight vertical cylinders on bottom neck (y=1002..1020, w=82) & top neck (y=2..11, w=48)
    bot_cyl_rows = [np.where(head_fg[y])[0] for y in range(head_tight.height - 22, head_tight.height - 4) if head_fg[y].any()]
    neck_cx_local = float(np.median([(r.min() + r.max()) * 0.5 for r in bot_cyl_rows]))
    neck_w_local = float(np.median([r.max() - r.min() + 1 for r in bot_cyl_rows]))
    neck_world_w = neck_w_local * head_scale

    top_cyl_rows = [np.where(head_fg[y])[0] for y in range(2, 12) if head_fg[y].any()]
    top_neck_cx_local = float(np.median([(r.min() + r.max()) * 0.5 for r in top_cyl_rows]))
    top_neck_w_local = float(np.median([r.max() - r.min() + 1 for r in top_cyl_rows]))
    top_neck_world_w = top_neck_w_local * head_scale

    # Trim head_tight cleanly at its crisp horizontal black collar rims (bottom y=1001, top y=12) while keeping
    # exact canvas size (1152x1024) so all `raw_to_world` coordinates stay 0.0 px identical & collars sit seamlessly OVER shafts!
    ht_trim_arr = head_arr.copy()
    ht_trim_arr[1001:, :, :] = 0
    ht_trim_arr[:12, :, :] = 0
    head_tight_trimmed = Image.fromarray(ht_trim_arr, mode="RGBA")

    qa_all["tower_head_v2"] = {
        **qa_head,
        "size_px": [head_tight.width, head_tight.height],
        "world_scale": round(head_scale, 4),
        "bot_neck_world_w": round(neck_world_w, 1),
        "top_neck_world_w": round(top_neck_world_w, 1),
    }

    # 1b. Key Foreground Left-to-Staircase-to-Archway Railing (`tower_stair_rail_v2` -> z_index=42 strictly ABOVE Hero eff z=30 & Boss z=40!)
    rail_raw = Image.open(SOURCE_DIR / "kirin_v2_tower_stair_rail.png").convert("RGB")
    rail_rgba, qa_rail = key_magenta_sprite(rail_raw, strict_for_pink_flowers=False)
    ra = np.array(rail_rgba, dtype=np.int16)
    r_op = ra[:, :, 3] == 255
    rr, rg, rb = ra[:, :, 0], ra[:, :, 1], ra[:, :, 2]
    light_stone = r_op & (np.maximum(np.maximum(rr, rg), rb) >= 90)
    pink_cast = light_stone & ((rb - rg) > 4)
    if np.any(pink_cast):
        ra[:, :, 1] = np.where(pink_cast, np.minimum(255, np.maximum(rg, (rr * 96) // 100)), rg)
        ra[:, :, 2] = np.where(pink_cast, np.minimum(rb, (ra[:, :, 1] * 86) // 100), rb)
    rail_rgba = Image.fromarray(np.clip(ra, 0, 255).astype(np.uint8), mode="RGBA")
    rail_tight, rail_box = crop_rgba_tight(rail_rgba, pad=2)
    rx0, ry0, rx1, ry1 = rail_box
    qa_all["tower_stair_rail_v2"] = {**qa_rail, "size_px": [rail_tight.width, rail_tight.height], "raw_bbox": list(rail_box)}

    # 2. Key Tower Pillar Shaft & Base (`tower_pillar`) — strict_for_pink_flowers=False on base eliminates 100% magenta flower fringe!
    pil_raw = Image.open(SOURCE_DIR / "kirin_v1_tower_pillar.png").convert("RGB")
    pw_raw, ph_raw = pil_raw.size
    split_x = 450
    shaft_rgba, qa_shaft = key_magenta_sprite(pil_raw.crop((0, 0, split_x, ph_raw)), strict_for_pink_flowers=False)
    base_rgba, qa_base = key_magenta_sprite(pil_raw.crop((split_x, 0, pw_raw, ph_raw)), strict_for_pink_flowers=False)
    shaft_crop, _ = crop_rgba_tight(shaft_rgba, pad=2)
    base_crop, _ = crop_rgba_tight(base_rgba, pad=2)
    qa_pil = {
        "enclosed_key_pockets": qa_shaft["enclosed_key_pockets"] + qa_base["enclosed_key_pockets"],
        "opaque_key_px": qa_shaft["opaque_key_px"] + qa_base["opaque_key_px"],
        "outer_ring_spill_fraction": max(qa_shaft["outer_ring_spill_fraction"], qa_base["outer_ring_spill_fraction"]),
        "alpha_hardness_pct": min(qa_shaft["alpha_hardness_pct"], qa_base["alpha_hardness_pct"]),
    }

    # Measure EXACT straight cylinder widths (0.0 px width mismatch across head / lower shaft / base / upper sky pillar!)
    sc_arr = np.array(shaft_crop)
    sc_fg = sc_arr[:, :, 3] > 0
    shaft_cyl_rows = [np.where(sc_fg[y])[0] for y in range(220, 286) if sc_fg[y].any()]
    shaft_cyl_w = float(np.median([r.max() - r.min() + 1 for r in shaft_cyl_rows]))   # 63.0
    shaft_cx_local = float(np.median([(r.min() + r.max()) * 0.5 for r in shaft_cyl_rows]))

    b_arr = np.array(base_crop)
    b_fg = b_arr[:, :, 3] > 0
    base_top_rows = [np.where(b_fg[y])[0] for y in range(4, 42) if b_fg[y].any()]
    base_neck_w = float(np.median([r.max() - r.min() + 1 for r in base_top_rows]))   # 65.0
    base_cx_local = float(np.median([(r.min() + r.max()) * 0.5 for r in base_top_rows]))

    shaft_scale = neck_world_w / shaft_cyl_w       # Exact 1:1 width match (128.57 px)
    base_scale = neck_world_w / base_neck_w        # Exact 1:1 width match (128.57 px)
    top_pillar_scale = top_neck_world_w / shaft_cyl_w  # Exact 1:1 width match (75.26 px)

    # Trim base_crop cleanly at its crisp top lotus collar rim (y=57) and harmonize bottom grass/flowers band to sunlit meadow!
    base_arr_mod = b_arr.copy()
    base_arr_mod[:57, :, :] = 0
    bot_grass_band = Image.fromarray(base_arr_mod[base_crop.height - 180:, :, :], mode="RGBA")
    bot_grass_harm = harmonize_flora_to_meadow(bot_grass_band, lift_stones=False)
    base_arr_mod[base_crop.height - 180:, :, :] = np.array(bot_grass_harm)
    base_crop_clean = Image.fromarray(base_arr_mod, mode="RGBA")

    # Pack ONE intact seamless shaft region (`shaft_pack`: rows 245..762 covering straight cylinders & 3 intact lotus collars!)
    shaft_pack_y0 = 245
    shaft_pack = shaft_crop.crop((0, shaft_pack_y0, shaft_crop.width, 765))
    qa_all["tower_pillar"] = {
        **qa_pil,
        "shaft_size": [shaft_pack.width, shaft_pack.height],
        "base_size": [base_crop_clean.width, base_crop_clean.height],
        "shaft_scale": round(shaft_scale, 4),
        "base_scale": round(base_scale, 4),
        "top_pillar_scale": round(top_pillar_scale, 4),
    }

    # 3. Key 6 Wildflower Clusters (`flora`) — drop stray edge fragments & harmonize foliage/stones to bright sunlit meadow
    flora_raw = Image.open(SOURCE_DIR / "kirin_v1_flora.png").convert("RGB")
    flora_rgba, qa_flora = key_magenta_sprite(flora_raw, strict_for_pink_flowers=True)
    fw, fh = flora_rgba.size
    flora_cells = [
        ("flora_fg_daisy",   (0, 0, fw // 3, fh // 2)),
        ("flora_fg_poppy",   (fw // 3, 0, 2 * fw // 3, fh // 2)),
        ("flora_border_low", (2 * fw // 3, 0, fw, fh // 2)),
        ("flora_base_pink",  (0, fh // 2, fw // 3, fh)),
        ("flora_stone_moss", (fw // 3, fh // 2, 2 * fw // 3, fh)),
        ("flora_fg_mixed",   (2 * fw // 3, fh // 2, fw, fh)),
    ]
    flora_crops: dict[str, Image.Image] = {}
    for fid, fbox in flora_cells:
        fc, _ = crop_rgba_tight(flora_rgba.crop(fbox), pad=2)
        fc = clean_largest_components(fc, min_ratio=0.04)
        fc, _ = crop_rgba_tight(fc, pad=2)
        fc = harmonize_flora_to_meadow(fc, lift_stones=(fid == "flora_stone_moss"))
        if fc.width > 460:
            nh = max(32, int(round(fc.height * (460.0 / fc.width))))
            fc = fc.resize((460, nh), Image.Resampling.LANCZOS)
            fa = np.array(fc)
            fa[:, :, 3] = np.where(fa[:, :, 3] >= 128, 255, 0).astype(np.uint8)
            fa[fa[:, :, 3] == 0] = 0
            fc = Image.fromarray(fa, mode="RGBA")
        flora_crops[fid] = fc
    qa_all["flora_sheet"] = qa_flora

    # 4. Pack ALL 10 sprites into ONE compact PNG <= 2048x2560!
    pad = 12
    r1_w = pad + head_tight_trimmed.width + pad + shaft_pack.width + pad + base_crop_clean.width + pad
    r1_h = max(head_tight_trimmed.height, shaft_pack.height, base_crop_clean.height)
    f_list = list(flora_crops.items())
    r2_items = [("tower_stair_rail_v2", rail_tight)] + f_list[:2]
    r3_items = f_list[2:]
    r2_w = pad + sum(im.width + pad for _, im in r2_items)
    r2_h = max(im.height for _, im in r2_items)
    r3_w = pad + sum(im.width + pad for _, im in r3_items)
    r3_h = max(im.height for _, im in r3_items)

    atlas_w = ((max(r1_w, r2_w, r3_w) + 31) // 32) * 32
    atlas_h = ((pad + r1_h + pad + r2_h + pad + r3_h + pad + 31) // 32) * 32
    assert atlas_w <= 4096 and atlas_h <= 4096, f"Atlas exceeds 4096x4096: {atlas_w}x{atlas_h}"

    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    sprites: dict[str, list[int]] = {}

    x_cur = pad
    atlas.paste(head_tight_trimmed, (x_cur, pad))
    sprites["tower_head"] = [x_cur, pad, head_tight_trimmed.width, head_tight_trimmed.height]
    x_cur += head_tight_trimmed.width + pad

    atlas.paste(shaft_pack, (x_cur, pad))
    sprites["tower_pillar_shaft"] = [x_cur, pad, shaft_pack.width, shaft_pack.height]
    x_cur += shaft_pack.width + pad

    atlas.paste(base_crop_clean, (x_cur, pad))
    sprites["tower_pillar_base"] = [x_cur, pad, base_crop_clean.width, base_crop_clean.height]

    y_r2 = pad + r1_h + pad
    x_cur = pad
    for sid, sim in r2_items:
        atlas.paste(sim, (x_cur, y_r2))
        sprites[sid] = [x_cur, y_r2, sim.width, sim.height]
        x_cur += sim.width + pad

    y_r3 = y_r2 + r2_h + pad
    x_cur = pad
    for sid, sim in r3_items:
        atlas.paste(sim, (x_cur, y_r3))
        sprites[sid] = [x_cur, y_r3, sim.width, sim.height]
        x_cur += sim.width + pad

    atlas_path = TILES_DIR / "kirin_tower_props_atlas.png"
    atlas.save(atlas_path, optimize=True)

    # 5. Compute exact world placement — DRAW SHAFTS FIRST, THEN BASE & HEAD ON TOP so natural crisp black collar rims
    #    hide both joins 100% seamlessly (`image copy 6.png`: 0 chopped rings, 0 width step, 0 seam lines!)
    dome_peak_local_y = 132.0 - float(hy0)
    head_top_world_y = TOWER_DOME_PEAK_TARGET_Y - dome_peak_local_y * head_scale  # ~ -2404.97
    head_bottom_world_y = head_top_world_y + head_tight.height * head_scale       # ~ -799.39
    head_left_world_x = TOWER_CENTER_X - neck_cx_local * head_scale
    top_pillar_world_x = head_left_world_x + top_neck_cx_local * head_scale

    y_head_bot_rim = head_top_world_y + 1001.0 * head_scale                          # ~ -835.46
    y_head_top_rim = head_top_world_y + 12.0 * head_scale                            # ~ -2386.15
    y_base_top_rim = TOWER_BASE_BOTTOM_Y - (base_crop_clean.height - 57.0) * base_scale  # ~ -461.32

    sh_rx, sh_ry, sh_rw, sh_rh = sprites["tower_pillar_shaft"]
    props_placements: list[dict[str, Any]] = []

    # 5a. ONE single seamless lower pillar bridge (`shaft_crop` rows 245..439 = `shaft_pack` rows 0..194):
    #     straight cylinder top & bottom, 1 intact carved lotus collar centered cleanly, tucked ~11 px behind BOTH black collar rims!
    low_bridge_h = 194
    sprites["tower_pillar_shaft_low_1"] = [sh_rx, sh_ry, sh_rw, low_bridge_h]
    y_bridge_center = 0.5 * (y_head_bot_rim + y_base_top_rim)
    y_bridge_bot = y_bridge_center + (low_bridge_h * shaft_scale) * 0.5
    props_placements.append({
        "id": "kirin_tower_shaft_1",
        "sprite_id": "tower_pillar_shaft_low_1",
        "world_x": TOWER_CENTER_X,
        "world_y": round(y_bridge_bot, 2),
        "anchor_px": [round(shaft_cx_local, 2), float(low_bridge_h)],
        "scale": [round(shaft_scale, 4), round(shaft_scale, 4)],
        "flip_x": False,
    })

    # 5b. UPPER SKY PILLAR extending from head's top lotus collar rim (`y_head_top_rim`) straight up past `MAP_TOP_Y = -2956`
    #     (tucked 16 px cleanly behind head's top black collar rim, straight cylinder at bottom!)
    up_bot_y = y_head_top_rim + 16.0
    up_top_y = float(MAP_TOP_Y) - 16.0
    up_need_h = max(0.0, up_bot_y - up_top_y)
    up_src_h = max(16, min(sh_rh, int(round(up_need_h / top_pillar_scale))))
    sprites["tower_pillar_shaft_upper"] = [sh_rx, sh_ry + (sh_rh - up_src_h), sh_rw, up_src_h]
    props_placements.append({
        "id": "kirin_tower_upper_sky_pillar",
        "sprite_id": "tower_pillar_shaft_upper",
        "world_x": round(top_pillar_world_x, 2),
        "world_y": round(up_bot_y, 2),
        "anchor_px": [round(shaft_cx_local, 2), float(up_src_h)],
        "scale": [round(top_pillar_scale, 4), round(top_pillar_scale, 4)],
        "flip_x": False,
    })

    # 5c. Grounded lotus stone base (`wy = 860`) drawn AFTER shaft so its crisp top lotus collar rim cleanly masks the bottom join!
    props_placements.append({
        "id": "kirin_tower_base",
        "sprite_id": "tower_pillar_base",
        "world_x": TOWER_CENTER_X,
        "world_y": TOWER_BASE_BOTTOM_Y,
        "anchor_px": [round(base_cx_local, 2), float(base_crop_clean.height)],
        "scale": [round(base_scale, 4), round(base_scale, 4)],
        "flip_x": False,
    })

    # 5d. Tower Lookout Dome Head (`1800 px` wide, statue pedestal in front of railing!) drawn AFTER shafts so both collar rims mask joins cleanly!
    props_placements.append({
        "id": "kirin_tower_head",
        "sprite_id": "tower_head",
        "world_x": TOWER_CENTER_X,
        "world_y": round(head_bottom_world_y, 2),
        "anchor_px": [round(neck_cx_local, 2), float(head_tight.height)],
        "scale": [round(head_scale, 4), round(head_scale, 4)],
        "flip_x": False,
    })

    # 5e. Sunlit-harmonized meadow wildflowers & stones flanking the grounded tower base (`z = -16`, `image copy 5.png`)
    base_half_w = (base_crop_clean.width * base_scale) * 0.44
    rear_flora_specs = [
        ("base_flora_l1", "flora_base_pink",  TOWER_CENTER_X - base_half_w - 58.0, 864.0, 0.72, False),
        ("base_flora_r1", "flora_base_pink",  TOWER_CENTER_X + base_half_w + 52.0, 864.0, 0.70, True),
        ("base_stone_l",  "flora_stone_moss", TOWER_CENTER_X - base_half_w - 190.0, 866.0, 0.62, False),
        ("base_stone_r",  "flora_stone_moss", TOWER_CENTER_X + base_half_w + 180.0, 866.0, 0.58, True),
    ]
    for (pid, sid, wx, wy, sc, flx) in rear_flora_specs:
        sw, sh = sprites[sid][2], sprites[sid][3]
        props_placements.append({
            "id": pid,
            "sprite_id": sid,
            "world_x": wx,
            "world_y": wy,
            "anchor_px": [round(sw * 0.5, 1), float(sh)],
            "scale": [sc, sc],
            "flip_x": flx,
        })

    foreground_props_cfg = {
        "enabled": True,
        "atlas_path": "assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
        "atlas_res_path": "res://assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
        "atlas_web_path": "/assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
        "sha256": sha256_file(atlas_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "z_index": -16,
        "texture_filter": "linear_mipmap",
        "sprites": sprites,
        "placements": props_placements,
    }

    # 6. Topmost Foreground Layer (`z_index = 42`, strictly ABOVE Hero effective z=30, Remote z=32, Boss z=40, BELOW HP bar z=45!):
    #    (a) Foreground Left-to-Curved-Staircase & Lower Archway Railing (`tower_stair_rail_v2`) aligned 1:1 with `tower_head_v2`!
    #    (b) Lush foreground wildflower clusters below walking feet (`wy >= 948`), parted cleanly around the new stepping-stone trail mouth (`x = -100 .. +215`)!
    def raw_to_world(rx: float, ry: float) -> tuple[float, float]:
        lx = rx - float(hx0)
        ly = ry - float(hy0)
        return (
            round(head_left_world_x + lx * head_scale, 1),
            round(head_top_world_y + ly * head_scale, 1),
        )

    # Pixel-exact world placement of `tower_stair_rail_v2` (`dy = +2.0` raw px locks bottom curb 0.0 px flush with doorway lip!)
    rail_wx0, rail_wy0 = raw_to_world(float(rx0), float(ry0) + 2.0)
    rail_reg = sprites["tower_stair_rail_v2"]

    fg_aux_placements: list[dict[str, Any]] = [
        {
            "region": rail_reg,
            "anchor_src_px": [0.0, 0.0],
            "world_x": rail_wx0,
            "world_y": rail_wy0,
            "scale": [round(head_scale, 4), round(head_scale, 4)],
            "flip_x": False,
        }
    ]
    fg_cycle = ["flora_fg_daisy", "flora_fg_poppy", "flora_fg_mixed"]
    # Left edge flower cluster flanking the left side of the stepping-stone trail (keeps x = -100..+215 100% open!)
    fl_left_sid = "flora_fg_daisy"
    fl_rx, fl_ry, fl_rw, fl_rh = sprites[fl_left_sid]
    fg_aux_placements.append({
        "region": [fl_rx, fl_ry, fl_rw, fl_rh],
        "anchor_src_px": [round(fl_rw * 0.5, 1), float(fl_rh)],
        "world_x": -215.0,
        "world_y": 1144.0,
        "scale": [0.64, 0.64],
        "flip_x": False,
    })
    # Right of the stepping-stone trail across the entire rest of the meadow (`x >= 385`)
    xs_fg = list(range(385, 3360, 285))
    for i, wx in enumerate(xs_fg):
        sid = fg_cycle[(i + 1) % len(fg_cycle)]
        rx, ry, rw, rh = sprites[sid]
        sc_x = 0.82 + 0.08 * ((i * 3) % 3)
        sc_y = 0.72 + 0.06 * (i % 3)
        fg_aux_placements.append({
            "region": [rx, ry, rw, rh],
            "anchor_src_px": [round(rw * 0.5, 1), float(rh)],
            "world_x": float(wx),
            "world_y": 1142.0 + float((i % 3) * 6),
            "scale": [round(sc_x, 3), round(sc_y, 3)],
            "flip_x": bool(i % 2 == 1),
        })

    # Keep 1 sunlit-harmonized mossy meadow stone nestled along the rear wildflower border (`wy = 774`)
    # so `_setup_foreground_trees` mounts `auxiliary_props` cleanly without sticking out into the walking grass!
    foreground_trees_cfg = {
        "path": "assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
        "res_path": "res://assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
        "web_path": "/assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
        "sha256": sha256_file(atlas_path),
        "z_index": -16,
        "texture_filter": "linear_mipmap",
        "scale": [1.0, 1.0],
        "placements": [
            {
                "region": sprites["flora_stone_moss"],
                "trunk_source_x": round(sprites["flora_stone_moss"][2] * 0.5, 1),
                "root_bottom_src_y": float(sprites["flora_stone_moss"][3]),
                "trunk_world_x": 760.0,
                "rear_grass_world_y": 774.0,
                "scale": [0.44, 0.44],
                "flip_x": False,
            }
        ],
        "auxiliary_props": {
            "path": "assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
            "res_path": "res://assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
            "web_path": "/assets/maps/kirin_field/tiles/kirin_tower_props_atlas.png",
            "sha256": sha256_file(atlas_path),
            "z_index": 42,
            "texture_filter": "linear_mipmap",
            "placements": fg_aux_placements,
        },
    }

    # 7. Compute EXACT 6 Solid Tile Boxes (`one_way = False`) per Owner feedback (`image copy 5/7/8.png`):
    #    - `kirin_tower_dome_roof` (`image copy 8.png` red outline): strictly convex solid dome cap + golden studded band
    #      ONLY (`lx = 84..1068` => `wx = 1569.5..3112.0`, peak `y = -2198.0`, bottom chord right along bottom of golden band
    #      `ly = 284 => wy = -1959.5`) — blocks upward flight from veranda, 0 drop-through on DOWN, extra headroom under zigzag!
    #    - `kirin_tower_balcony_floor`: solid deck (`x = 1682.0..3237.5`, `y = -1494.0`, `th = 24.0`, `open_left_edge = True`).
    #    - `kirin_tower_stair_top_ledge` + `kirin_tower_stair_slope` + `kirin_tower_lower_door_floor` (`image copy 7.png` red line):
    #      lower doorway floor lowered to `raw ry = 742.3 => wy = -1241.0` so character boots sit 0.0 px flush on doorway threshold!
    #    - `kirin_tower_base_terrace` (`image copy 5.png` blue outline): solid circular lotus stone base ledge
    #      (`x = 2120.5..2560.5`, `w = 440.0`, `y = 582.0`, `th = 32.0`, 139 px clear above walking player head on meadow)!
    def snap_half(v: float) -> float:
        return round(v * 2.0) / 2.0

    dome_local_xs = [
        84, 102, 130, 168, 225, 300, 385, 470, 540, 576,
        612, 682, 767, 852, 927, 984, 1022, 1050, 1068,
    ]
    dome_top_pts: list[list[float]] = []
    for lx in dome_local_xs:
        lx_clamped = max(0, min(head_tight.width - 1, lx))
        if 525 <= lx_clamped <= 627:
            ly = 132.0 + ((lx_clamped - 576.0) / 55.0) ** 2 * 3.8
        else:
            col_ys = np.where(head_fg[:, lx_clamped])[0]
            col_ys = col_ys[col_ys <= 284]
            ly = float(col_ys.min()) if len(col_ys) else 284.0
        wx, wy = raw_to_world(float(lx_clamped + hx0), float(ly + hy0))
        dome_top_pts.append([snap_half(wx), snap_half(wy)])

    # Strict Andrew's upper convex hull (clockwise in Y-down screen coords)
    upper_hull: list[list[float]] = []
    for pt in dome_top_pts:
        while len(upper_hull) >= 2:
            a, b = upper_hull[-2], upper_hull[-1]
            cross = (b[0] - a[0]) * (pt[1] - b[1]) - (b[1] - a[1]) * (pt[0] - b[0])
            if cross < 0.0:
                upper_hull.pop()
            else:
                break
        upper_hull.append(pt)
    dome_top_pts = upper_hull
    # Bottom chord right along the bottom edge of the golden studded band (`ly = 284 -> wy = -1959.5`)
    ceil_wx_r, dome_bot_y_raw = raw_to_world(float(1068 + hx0), float(284 + hy0))
    ceil_wx_l, _ = raw_to_world(float(84 + hx0), float(284 + hy0))
    dome_bot_y = snap_half(dome_bot_y_raw)
    ceil_wx_r = snap_half(ceil_wx_r)
    ceil_wx_l = snap_half(ceil_wx_l)
    dome_poly = dome_top_pts + [
        [ceil_wx_r, dome_bot_y],
        [ceil_wx_l, dome_bot_y],
    ]
    # De-duplicate consecutive identical vertices if outer corner already sits at dome_bot_y
    clean_dome_poly: list[list[float]] = []
    for pt in dome_poly:
        if not clean_dome_poly or abs(pt[0] - clean_dome_poly[-1][0]) > 0.25 or abs(pt[1] - clean_dome_poly[-1][1]) > 0.25:
            clean_dome_poly.append(pt)
    if len(clean_dome_poly) >= 2 and abs(clean_dome_poly[0][0] - clean_dome_poly[-1][0]) <= 0.25 and abs(clean_dome_poly[0][1] - clean_dome_poly[-1][1]) <= 0.25:
        clean_dome_poly.pop()
    dome_poly = clean_dome_poly
    dome_xs = [p[0] for p in dome_poly]
    dome_ys = [p[1] for p in dome_poly]

    bal_x0, bal_y = raw_to_world(348.0, 581.0)
    bal_x1, _ = raw_to_world(1340.0, 581.0)
    bal_x0, bal_x1, bal_y = snap_half(bal_x0), snap_half(bal_x1), snap_half(bal_y)

    st_ledge_x0, st_ledge_y = raw_to_world(196.0, 581.0)
    st_ledge_x1, _ = raw_to_world(278.0, 581.0)
    # Lower doorway floor aligned 0.0 px flush with Owner red line in `image copy 7.png` (`raw ry = 742.3 -> wy = -1241.0`)
    st_bot_x, st_bot_y = raw_to_world(515.0, 742.3)
    door_end_x, _ = raw_to_world(674.0, 742.3)
    st_ledge_x0, st_ledge_x1, st_ledge_y = snap_half(st_ledge_x0), snap_half(st_ledge_x1), snap_half(st_ledge_y)
    st_bot_x, st_bot_y, door_end_x = snap_half(st_bot_x), snap_half(st_bot_y), snap_half(door_end_x)

    # Lotus stone base terrace + flared pillar base up to 1st lotus collar (`image copy 9.png` red outline):
    # - `kirin_tower_base_terrace`: wide circular outer stone terrace (`2120.5..2560.5`, `y = 582.0`, `th = 32.0`)
    # - `kirin_tower_base_plinth`, `kirin_tower_base_waist`, `kirin_tower_base_lotus_collar`: 3 strictly convex solid
    #   blocks rising from the terrace (`582.0`) to the top of the 1st bulging lotus collar (`225.0`, NO tile above!)
    #   so players standing on left/right terrace shelves CANNOT walk through the column and detour cleanly around!
    base_terrace_x0 = snap_half(TOWER_CENTER_X + (109.0 - base_cx_local) * base_scale)
    base_terrace_x1 = snap_half(TOWER_CENTER_X + (331.5 - base_cx_local) * base_scale)
    base_terrace_y = snap_half(TOWER_BASE_BOTTOM_Y - (base_crop_clean.height - 584.5) * base_scale)

    base_plinth_poly: list[list[float]] = [
        [2235.0, 516.0], [2445.0, 516.0],
        [2458.5, 540.0], [2458.5, base_terrace_y],
        [2223.5, base_terrace_y], [2223.5, 540.0],
    ]
    base_waist_poly: list[list[float]] = [
        [2274.0, 310.0], [2408.0, 310.0],
        [2427.0, 516.0], [2255.0, 516.0],
    ]
    base_lotus_collar_poly: list[list[float]] = [
        [2276.5, 225.0], [2405.5, 225.0],
        [2423.0, 264.5], [2423.0, 280.5], [2408.0, 310.0],
        [2274.0, 310.0], [2259.0, 280.5], [2259.0, 264.5],
    ]

    def make_solid_poly_platform(pid: str, poly: list[list[float]]) -> dict[str, Any]:
        for i in range(len(poly)):
            a, b, c = poly[i], poly[(i + 1) % len(poly)], poly[(i + 2) % len(poly)]
            cross = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
            assert cross >= -1e-3, f"{pid} non-convex at vertex {i}: cross={cross}"
        pxs = [p[0] for p in poly]
        pys = [p[1] for p in poly]
        return {
            "id": pid,
            "piece_id": "",
            "render": False,
            "elevated_beam": True,
            "one_way": False,
            "x": min(pxs),
            "y": min(pys),
            "w": round(max(pxs) - min(pxs), 1),
            "thickness_px": round(max(pys) - min(pys), 1),
            "solid_inset_left_px": 0.0,
            "solid_inset_right_px": 0.0,
            "solid_polygon": poly,
        }

    platforms: list[dict[str, Any]] = [
        make_solid_poly_platform("kirin_tower_dome_roof", dome_poly),
        {
            "id": "kirin_tower_balcony_floor",
            "piece_id": "",
            "render": False,
            "elevated_beam": True,
            "one_way": False,
            "open_left_edge": True,
            "x": bal_x0,
            "y": bal_y,
            "y_left": bal_y,
            "y_right": bal_y,
            "w": round(bal_x1 - bal_x0, 1),
            "thickness_px": 24.0,
            "solid_inset_left_px": 0.0,
            "solid_inset_right_px": 0.0,
        },
        {
            "id": "kirin_tower_stair_top_ledge",
            "piece_id": "",
            "render": False,
            "elevated_beam": True,
            "one_way": False,
            "open_right_edge": True,
            "x": st_ledge_x0,
            "y": st_ledge_y,
            "y_left": st_ledge_y,
            "y_right": st_ledge_y,
            "w": round(st_ledge_x1 - st_ledge_x0, 1),
            "thickness_px": 24.0,
            "solid_inset_left_px": 0.0,
            "solid_inset_right_px": 0.0,
        },
        {
            "id": "kirin_tower_stair_slope",
            "piece_id": "",
            "render": False,
            "elevated_beam": True,
            "one_way": False,
            "x": st_ledge_x1,
            "y": st_ledge_y,
            "y_left": st_ledge_y,
            "y_right": st_bot_y,
            "w": round(st_bot_x - st_ledge_x1, 1),
            "thickness_px": 34.0,
            "solid_inset_left_px": 0.0,
            "solid_inset_right_px": 0.0,
        },
        {
            "id": "kirin_tower_lower_door_floor",
            "piece_id": "",
            "render": False,
            "elevated_beam": True,
            "one_way": False,
            "open_left_edge": True,
            "x": st_bot_x,
            "y": st_bot_y,
            "y_left": st_bot_y,
            "y_right": st_bot_y,
            "w": round(door_end_x - st_bot_x, 1),
            "thickness_px": 34.0,
            "solid_inset_left_px": 0.0,
            "solid_inset_right_px": 0.0,
        },
        {
            "id": "kirin_tower_base_terrace",
            "piece_id": "",
            "render": False,
            "elevated_beam": True,
            "one_way": False,
            "x": base_terrace_x0,
            "y": base_terrace_y,
            "y_left": base_terrace_y,
            "y_right": base_terrace_y,
            "w": round(base_terrace_x1 - base_terrace_x0, 1),
            "thickness_px": 32.0,
            "solid_inset_left_px": 0.0,
            "solid_inset_right_px": 0.0,
        },
        make_solid_poly_platform("kirin_tower_base_plinth", base_plinth_poly),
        make_solid_poly_platform("kirin_tower_base_waist", base_waist_poly),
        make_solid_poly_platform("kirin_tower_base_lotus_collar", base_lotus_collar_poly),
    ]

    for i in range(len(dome_poly)):
        a = dome_poly[i]
        b = dome_poly[(i + 1) % len(dome_poly)]
        c = dome_poly[(i + 2) % len(dome_poly)]
        cross = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
        assert cross >= -1e-3, f"kirin_tower_dome_roof non-convex at vertex {i}: cross={cross}"

    # 8. Optional Visual QA Full Map Preview (only written when --preview path is explicitly provided)
    if preview_out is not None:
        preview = pano.copy().convert("RGBA")
        for pl in props_placements:
            rx, ry, rw, rh = sprites[pl["sprite_id"]]
            crop = atlas.crop((rx, ry, rx + rw, ry + rh))
            if pl.get("flip_x"):
                crop = crop.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            sw = max(1, int(round(rw * pl["scale"][0])))
            sh = max(1, int(round(rh * pl["scale"][1])))
            crop_s = crop.resize((sw, sh), Image.Resampling.LANCZOS)
            ax = (rw - pl["anchor_px"][0]) if pl.get("flip_x") else pl["anchor_px"][0]
            ay = pl["anchor_px"][1]
            px = int(round(pl["world_x"] - ax * pl["scale"][0] - MAP_LEFT_X))
            py = int(round(pl["world_y"] - ay * pl["scale"][1] - MAP_TOP_Y))
            preview.alpha_composite(crop_s, (px, py))

        rrx, rry, rrw, rrh = rail_reg
        rcrop = atlas.crop((rrx, rry, rrx + rrw, rry + rrh)).resize(
            (max(1, int(round(rrw * head_scale))), max(1, int(round(rrh * head_scale)))),
            Image.Resampling.LANCZOS,
        )
        preview.alpha_composite(rcrop, (int(round(rail_wx0 - MAP_LEFT_X)), int(round(rail_wy0 - MAP_TOP_Y))))

        preview_out.parent.mkdir(parents=True, exist_ok=True)
        full_prev = preview.convert("RGB")
        full_prev.resize((1080, int(round(EXT_H * 1080.0 / EXT_W))), Image.Resampling.LANCZOS).save(
            preview_out, quality=88
        )

    qa_all["atlas_size_px"] = [atlas_w, atlas_h]
    qa_all["tower_geometry"] = {
        "center_x": TOWER_CENTER_X,
        "top_pillar_x": round(top_pillar_world_x, 1),
        "head_width_px": TOWER_HEAD_TARGET_W,
        "tower_height_to_dome_top_px": round(TOWER_BASE_BOTTOM_Y - TOWER_DOME_PEAK_TARGET_Y, 1),
        "upper_sky_pillar_height_px": round(TOWER_DOME_PEAK_TARGET_Y - MAP_TOP_Y, 1),
        "dome_peak_y": dome_top_pts[len(dome_top_pts) // 2][1],
        "balcony_y": bal_y,
        "balcony_x_span": [bal_x0, bal_x1],
        "lower_door_y": st_bot_y,
        "lower_door_x_span": [st_bot_x, door_end_x],
        "stair_slope": round((st_bot_y - st_ledge_y) / max(1.0, st_bot_x - st_ledge_x1), 3),
        "front_stair_rail_world_pos": [rail_wx0, rail_wy0],
    }
    return foreground_props_cfg, foreground_trees_cfg, platforms, qa_all


def wire_city_outskirts_kirin_portal() -> None:
    """Connect `city_outskirts` `mountain_path_map6` click-only entrance to `kirin_field` spawn x=40."""
    co_stage_path = CITY_OUTSKIRTS_DIR / "arena-stage.json"
    co_stage = json.loads(co_stage_path.read_text(encoding="utf-8"))
    entrances = co_stage.setdefault("transitions", {}).setdefault("entrances", [])
    updated = False
    for ent in entrances:
        if isinstance(ent, dict) and ent.get("id") == "mountain_path_map6":
            ent["target_map_id"] = "kirin_field"
            ent["target_display_name"] = "Cánh đồng Kirin"
            ent["pending_next_map"] = False
            ent.pop("pending_notice", None)
            ent["spawn_x"] = ENTRY_SPAWN_X
            ent["spawn_y"] = GROUND_Y
            ent["facing_left"] = False
            updated = True
            break
    assert updated, "Failed to locate mountain_path_map6 entrance in city_outskirts/arena-stage.json"
    co_stage_path.write_text(json.dumps(co_stage, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def write_lossy_webp_import(img_path: Path, quality: float = 0.90) -> None:
    imp_path = img_path.with_name(img_path.name + ".import")
    rel = img_path.relative_to(ROOT).as_posix()
    imp_path.write_text(
        f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
        f'[deps]\n\nsource_file="res://{rel}"\n\n'
        f'[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/lossy_quality={quality:.2f}\n'
        f'mipmaps/generate=false\nprocess/fix_alpha_border=false\n',
        encoding="utf-8",
    )


def enable_mipmaps_import(img_path: Path, quality: float = 0.90) -> None:
    imp_path = img_path.with_name(img_path.name + ".import")
    rel = img_path.relative_to(ROOT).as_posix()
    imp_path.write_text(
        f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
        f'[deps]\n\nsource_file="res://{rel}"\n\n'
        f'[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/lossy_quality={quality:.2f}\n'
        f'mipmaps/generate=true\nprocess/fix_alpha_border=false\n',
        encoding="utf-8",
    )


def main() -> None:
    parser = argparse.ArgumentParser(description="Build DR7-Studio official Map #19 kirin_field assets.")
    parser.add_argument("--preview", type=Path, default=None, help="Optional JPEG preview output path.")
    args = parser.parse_args()

    ensure_dirs()
    pano, pano_qa = build_panorama_3600x4096()

    ext_png = MAP_DIR / "kirin-field-extended.png"
    pano.save(ext_png, optimize=True)

    bg_jpg = MAP_DIR / "kirin-field-bg.jpg"
    pano.crop((0, UPPER_H, 2400, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(bg_jpg, quality=92)

    tileset_path = TILES_DIR / "ground_tileset.png"
    pano.crop((600, UPPER_H + 1018, 1560, UPPER_H + 1146)).save(tileset_path)

    dst_dust = FX_DIR / "ground_dust.png"
    shutil.copy2(ROCKY_DUST_SRC, dst_dust)

    clouds_cfg, clouds_qa = build_clouds_atlas_and_cfg()
    props_cfg, trees_cfg, platforms, tower_qa = build_tower_and_flora_atlas(pano, preview_out=args.preview)
    top_pil_x = float(tower_qa["tower_geometry"]["top_pillar_x"])

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "kirin_field",
        "display_name": "Cánh đồng Kirin",
        "monsters_enabled": False,
        "peaceful_zone": True,
        "personal_instance": True,
        "has_transition_header": True,
        "transitions": {
            "left": None,
            "right": None,
            "top": {
                "target_map_id": "",
                "target_display_name": "Cung điện Thiên Đàn",
                "pending_next_map": True,
                "pending_notice": "◆ Khu vực Cung điện Thiên Đàn sắp mở!",
                "world_x": top_pil_x,
                "header_world_x": top_pil_x,
                "header_world_y": float(MAP_TOP_Y + 170),
                "portal_y": float(MAP_TOP_Y),
                "portal_width_px": 260.0,
                "portal_height_px": 200.0,
                "reveal_distance_px": 20.0,
                "arrow_dir": "up",
                "subtitle": "Bay chạm đỉnh cột hoặc chạm bảng",
                "spawn_x": 0.0,
                "facing_left": False,
            },
            "entrances": [
                {
                    "id": "to_city_outskirts",
                    "target_map_id": "city_outskirts",
                    "target_display_name": "Ngoại ô thành phố",
                    "subtitle": "Chạm / bấm bảng để về Ngoại ô",
                    "world_x": ENTRY_SPAWN_X,
                    "header_world_x": ENTRY_SPAWN_X + 70.0,
                    "header_below_floor": True,
                    "header_below_offset_px": 42.0,
                    "portal_width_px": 150.0,
                    "portal_height_px": 150.0,
                    "reveal_distance_px": 20.0,
                    "click_only": True,
                    "arrow_dir": "down",
                    "spawn_x": 3480.0,
                    "spawn_y": 878.0,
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
            "background_path": "assets/maps/kirin_field/kirin-field-bg.jpg",
            "background_res_path": "res://assets/maps/kirin_field/kirin-field-bg.jpg",
            "background_web_path": "/assets/maps/kirin_field/kirin-field-bg.jpg",
            "source_size_px": [1920, 1080],
            "sha256": sha256_file(bg_jpg),
            "render_rect_px": [0, 0, 1920, 1080],
            "fit_mode": "cover_16_9",
            "extended_map": {
                "approved_by_owner": True,
                "demo_status": "approved_official",
                "art_source": "local:codex-cli",
                "background_path": "assets/maps/kirin_field/kirin-field-extended.png",
                "background_res_path": "res://assets/maps/kirin_field/kirin-field-extended.png",
                "background_web_path": "/assets/maps/kirin_field/kirin-field-extended.png",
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
                    "player_y_offset_px": -260.0,
                    "min_cam_y": float(MAP_TOP_Y + 540),  # -2416.0
                    "max_cam_y": 600.0,
                    "sky_follow_ratio": 0.80,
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
                "ambient_smoke": {"enabled": False},
                "ambient_fog_wave": {"enabled": False},
                "ambient_wind_debris": clouds_cfg,
                "foreground_props": props_cfg,
                "foreground_trees": trees_cfg,
            },
        },
        "gameplay": {
            "ground_y": GROUND_Y,
            "floor_profile": FLOOR_PROFILE,
            "walkable_bounds_x": [MAP_LEFT_X + 24, MAP_RIGHT_X - 24],
            "player_spawn_x": ENTRY_SPAWN_X,
            "player_spawn_y": GROUND_Y,
            "player_spawn_facing_left_x": ENTRY_SPAWN_X,
            "dummy_spawn_x": 960,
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
                "min_y": MIN_FLIGHT_Y,
                "max_y": 1060,
                "default_y": 380,
                "screen_middle_y": 460,
                "middle_offset_px": -260,
                "vertical_speed_px_per_s": 400,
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

    terrain_doc = {
        "schema_version": "dr7.terrain.v1",
        "map_id": "kirin_field",
        "display_name": "Cánh đồng Kirin",
        "backdrop": {
            "mode": "original_jpg",
            "path": "assets/maps/kirin_field/kirin-field-bg.jpg",
            "res_path": "res://assets/maps/kirin_field/kirin-field-bg.jpg",
            "web_path": "/assets/maps/kirin_field/kirin-field-bg.jpg",
            "sha256": sha256_file(bg_jpg),
        },
        "tileset": {
            "path": "assets/maps/kirin_field/tiles/ground_tileset.png",
            "res_path": "res://assets/maps/kirin_field/tiles/ground_tileset.png",
            "web_path": "/assets/maps/kirin_field/tiles/ground_tileset.png",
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
        "platforms": platforms,
        "dust_fx": {
            "path": "assets/maps/kirin_field/fx/ground_dust.png",
            "res_path": "res://assets/maps/kirin_field/fx/ground_dust.png",
            "web_path": "/assets/maps/kirin_field/fx/ground_dust.png",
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
            "style": "dynamic_pixel_rect",
            "ellipse_forbidden": True,
            "base_half_w_px": 56,
            "max_height_px": 320,
            "min_half_w_px": 18,
            "outer_rgba": [24, 46, 14, 110],
            "inner_rgba": [12, 28, 8, 160],
        },
    }
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    wire_city_outskirts_kirin_portal()
    write_lossy_webp_import(ext_png, quality=0.90)
    write_lossy_webp_import(bg_jpg, quality=0.90)
    enable_mipmaps_import(TILES_DIR / "kirin_tower_props_atlas.png")
    enable_mipmaps_import(FX_DIR / "kirin_clouds_atlas.png")

    report = {
        "map_id": "kirin_field",
        "demo_status": "approved_official",
        "art_source": "local:codex-cli",
        "panorama": pano_qa,
        "clouds": clouds_qa,
        "tower_and_flora": tower_qa,
        "solid_platforms_count": len(platforms),
        "extended_png_sha256": sha256_file(ext_png)[:12],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
