#!/usr/bin/env python3
"""Build Sau lưng thành phố (`city_back_alley` — Demo Concept v2) (`3600 x 1350`):

- Extended LEFT bright-to-dark transition (+1200 px on left -> exact `3600 x 1350 px`,
  `left_x = -240`, `right_x = 3360`, `top_y = -210`, `bottom_y = 1140`):
  - Far-Left (`ix = 0..750`, `wx = -240..510`): Sunny daytime Capsule-City avenue matching the right
    edge of `Trung tâm phía tây` (bright blue sky, fluffy clouds, elevated monorail, sunlit beige
    flagstone sidewalk, red-white curb & brick flowerbed edge).
  - Left-Mid (`ix = 750..1350`, `wx = 510..1110`): Gradual natural shadow transition cast by towering
    futuristic high-rise towers, shifting smoothly from sunny daytime sidewalk into damp shadowed
    cracked asphalt back-alley.
  - Center/Right Dark Alley (`ix = 1350..3600`, `wx = 1110..3360`): Gritty back-alley behind high-rise
    skyscrapers with blue service door, rusty fire-escape stairs, exposed pipes, AC condensers, warm
    amber alley lights, overflowing dumpsters & metal trash cans (`thùng rác`), stacked trash bags,
    cardboard/wooden crates/litter (`rác thải`), and 3 bare iron sewer openings (2 round manhole covers
    + 1 rectangular storm-drain grate, `nắp cống`) emitting LIVE animated rising toxic sewer smoke FX.
  - Open Chain-Link Gate (`wx = 3112.0`, mid-map entrance portal `arrow_dir = "up"`, click-only
    `<= 20px` proximity reveal -> `Bãi rác phía tây`, NO right-wall transition!): Looking straight
    through the open chain-link gate reveals a **polluted junkyard perched along a filthy murky river**
    (`bãi rác nằm trên con sông bẩn thỉu`) with sludge outflow pipes, floating drums/trash, wrecked
    Capsule domes, scrap crane & smoky industrial bridge foreshadowing the next polluted river map!
- Animated Smelly Sewer Smoke FX (`AmbientSmokeLayer`, `z_index = -10`, `1 Draw Call`, Nearest):
  - 6 crisp cel-shaded toxic olive-green sewer smoke & wavy stink-fume sprites keyed cleanly from
    `local:codex-cli` source (`0` magenta spill, `0` enclosed pockets, `100%` binary alpha) packed into
    1 Nearest PNG atlas (`assets/maps/city_back_alley/fx/sewer_smoke_atlas.png`), driving 12 staggered
    rising plumes across all 3 sewer openings (left manhole, center storm grate, right manhole).
- Combat map (`peaceful_zone = false`, skills & PK enabled), currently `monsters_enabled = false`
  (0 monsters for concept demo), zoned `20` zones x `20` players/zone + `idle_zone_hibernation = true`.
"""
from __future__ import annotations

import hashlib
import json
import re
import shutil
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "city_back_alley"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_V2 = ROOT / "work" / "city_back_alley_v2"

SRC_V1_BASE = SOURCE_DIR / "city_back_alley_v1_codex.png"
SRC_LEFT_BRIDGE = SOURCE_DIR / "city_back_alley_v2_left_bridge_codex.png"
SRC_RIGHT_RIVER = SOURCE_DIR / "city_back_alley_v2_right_river_gate_codex.png"
SRC_SMOKE_FX = SOURCE_DIR / "city_back_alley_v2_sewer_smoke_codex.png"
SRC_CURB_FIX = SOURCE_DIR / "city_back_alley_v2_curb_fix_codex.png"

MAP_LEFT_X = -240
MAP_RIGHT_X = 3360
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
EXT_W = MAP_RIGHT_X - MAP_LEFT_X   # 3600 (1200 left bright->dark transition + 2400 dark back-alley)
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y   # 1350

TILE_PX = 32
GAMEPLAY_SCALE = 2.0
BASE_GROUND_Y = 889.0

# Exact open chain-link gate center measured on v2 3600x1350:
# Left open gate frame right-edge ix ≈ 3238, right open gate frame left-edge ix ≈ 3472 -> center ix = 3355 -> wx = 3355 - 240 = 3115.0
JUNKYARD_GATE_WX = 3115.0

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


def sync_sources() -> None:
    ensure_gdignore(SOURCE_DIR)
    mapping = [
        (WORK_V2 / "gen_left_bridge" / "generated.png", SRC_LEFT_BRIDGE),
        (WORK_V2 / "gen_right_river_gate" / "generated.png", SRC_RIGHT_RIVER),
        (WORK_V2 / "gen_sewer_smoke_fx" / "generated.png", SRC_SMOKE_FX),
        (WORK_V2 / "gen_curb_fix" / "generated.png", SRC_CURB_FIX),
    ]
    for src, dst in mapping:
        if not dst.is_file() and src.is_file():
            shutil.copy2(src, dst)
    for req in (SRC_V1_BASE, SRC_LEFT_BRIDGE, SRC_RIGHT_RIVER, SRC_SMOKE_FX, SRC_CURB_FIX):
        if not req.is_file():
            raise FileNotFoundError(f"Missing canonical source: {req}")


def dp_min_cut_blend(left_u8: np.ndarray, right_u8: np.ndarray, feather_px: int = 12) -> tuple[np.ndarray, np.ndarray]:
    """Compute minimum-energy vertical seam across overlapping [H, W, 3] bands & smoothly feather."""
    H, W, _ = left_u8.shape
    cost = np.mean(np.abs(left_u8.astype(np.float32) - right_u8.astype(np.float32)), axis=2)
    # Mild center preference so seam stays away from the extreme 8px boundaries
    xs = np.linspace(-1.0, 1.0, W, dtype=np.float32)
    cost += (xs[None, :] ** 2) * 3.0

    dp = np.zeros((H, W), dtype=np.float32)
    ptr = np.zeros((H, W), dtype=np.int16)
    dp[0] = cost[0]
    for y in range(1, H):
        prev = dp[y - 1]
        best = prev.copy()
        p_col = np.arange(W, dtype=np.int16)
        # Check left neighbor (x-1)
        left_cand = prev[:-1] + 1.5
        better_l = left_cand < best[1:]
        best[1:][better_l] = left_cand[better_l]
        p_col[1:][better_l] = np.arange(W - 1, dtype=np.int16)[better_l]
        # Check right neighbor (x+1)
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

    # Build smooth horizontal alpha mask across seam (0 = left, 1 = right)
    grid_x = np.arange(W, dtype=np.float32)[None, :]
    s_x = seam[:, None].astype(np.float32)
    half_f = max(1.0, float(feather_px) * 0.5)
    t = np.clip((grid_x - (s_x - half_f)) / (2.0 * half_f), 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    blended = left_u8.astype(np.float32) * (1.0 - t[..., None]) + right_u8.astype(np.float32) * t[..., None]
    return np.clip(np.round(blended), 0, 255).astype(np.uint8), seam


def build_panorama_3600() -> tuple[Image.Image, dict[str, Any]]:
    sync_sources()
    v1_img = Image.open(SRC_V1_BASE).convert("RGB").resize((2400, EXT_H), Image.Resampling.LANCZOS)
    lg_img = Image.open(SRC_LEFT_BRIDGE).convert("RGB").resize((2400, EXT_H), Image.Resampling.LANCZOS)
    rg_img = Image.open(SRC_RIGHT_RIVER).convert("RGB").resize((1200, EXT_H), Image.Resampling.LANCZOS)

    v1_u8 = np.array(v1_img, dtype=np.uint8)
    lg_u8 = np.array(lg_img, dtype=np.uint8)
    rg_u8 = np.array(rg_img, dtype=np.uint8)

    # Assemble 3600x1350:
    # 1) Left panel lg_u8[:, 480:2400] covers ix = 0..1920 (0..1200 is new sunny->dark bridge; 1200..1920 overlaps v1[:, 0..720] WITH bare manhole!)
    # 2) Middle v1_u8 covers ix = 1200..3600
    # 3) Right river-junkyard panel rg_u8 covers ix = 2400..3600
    canvas = np.zeros((EXT_H, EXT_W, 3), dtype=np.uint8)
    canvas[:, 0:1920] = lg_u8[:, 480:2400]
    canvas[:, 1920:3600] = v1_u8[:, 720:2400]

    # Seam 1 (Left Bridge -> v1 Middle): DP min-cut across ix = 1760..1915 (right of bare left manhole & blue back-door!)
    s1_a, s1_b = 1760, 1915
    bl1, seam1 = dp_min_cut_blend(lg_u8[:, 480 + s1_a:480 + s1_b], v1_u8[:, s1_a - 1200:s1_b - 1200], feather_px=12)
    canvas[:, s1_a:s1_b] = bl1

    # Seam 2 (v1 Middle -> Right Polluted-River Gate): DP min-cut across ix = 2660..2860 (x_rg = 260..460, cleanly left of right dumpster & gate!)
    s2_a, s2_b = 2660, 2860
    bl2, seam2 = dp_min_cut_blend(canvas[:, s2_a:s2_b], rg_u8[:, s2_a - 2400:s2_b - 2400], feather_px=14)
    canvas[:, s2_a:s2_b] = bl2
    canvas[:, s2_b:EXT_W] = rg_u8[:, s2_b - 2400:1200]

    # Surgical curb fix (Owner yellow-box feedback on image.png):
    # Replace ONLY the raised red-white curb bleed right of the curved red corner divider (ix=1148..1485, iy=936..1026)
    # with weathered dark-gray back-alley concrete curbstone from SRC_CURB_FIX (aligned 1:1 to crop (880, 740, 1840, 1220)).
    curb_img = Image.open(SRC_CURB_FIX).convert("RGB").resize((960, 480), Image.Resampling.LANCZOS)
    curb_u8 = np.array(curb_img, dtype=np.float32)
    # Tight feathered mask inside (880..1840, 740..1220) -> local coords (x-880, y-740):
    # ix=1138..1485 -> lx=258..605; iy=934..1024 -> ly=194..284 (covers upper curb blocks + reddish gutter reflection below)
    mask = np.zeros((480, 960), dtype=np.float32)
    mask[194:284, 258:605] = 1.0
    # Keep ONLY the lower curved red corner block untouched (strictly below the diagonal step line)
    yy, xx = np.indices((480, 960))
    keep_red_corner = (xx < 292) & (yy > (226.0 + (278.0 - xx) * 0.35))
    mask[keep_red_corner] = 0.0
    mask = ndimage.gaussian_filter(mask, sigma=2.0)
    mask = np.clip(mask, 0.0, 1.0)
    roi = canvas[740:1220, 880:1840].astype(np.float32)
    patched = roi * (1.0 - mask[..., None]) + curb_u8 * mask[..., None]
    canvas[740:1220, 880:1840] = np.clip(np.round(patched), 0, 255).astype(np.uint8)

    # Measure seam gradient continuity
    seam1_mae = float(np.mean(np.abs(lg_u8[:, 480 + s1_a:480 + s1_b].astype(np.float32) - v1_u8[:, s1_a - 1200:s1_b - 1200].astype(np.float32))))
    seam2_mae = float(np.mean(np.abs(v1_u8[:, s2_a - 1200:s2_b - 1200].astype(np.float32) - rg_u8[:, s2_a - 2400:s2_b - 2400].astype(np.float32))))

    final_img = Image.fromarray(canvas, mode="RGB")
    hsv = np.array(final_img.convert("HSV"), dtype=np.float32)
    metrics = {
        "output_size_px": [EXT_W, EXT_H],
        "left_transition_px": 1200,
        "seam1_range_ix": [s1_a, s1_b],
        "seam1_overlap_mae": round(seam1_mae, 2),
        "seam2_range_ix": [s2_a, s2_b],
        "seam2_overlap_mae": round(seam2_mae, 2),
        "hsv_s_mean": round(float(hsv[..., 1].mean()), 2),
        "hsv_v_mean": round(float(hsv[..., 2].mean()), 2),
        "floor_iy": int(BASE_GROUND_Y - MAP_TOP_Y),
        "junkyard_gate_wx": JUNKYARD_GATE_WX,
    }
    return final_img, metrics


def build_sewer_smoke_atlas() -> tuple[dict[str, Any], dict[str, Any]]:
    """2-stage chroma-key all 6 toxic sewer smoke sprites (`0` magenta spill, `0` enclosed pockets, `100%` binary alpha)
    and pack into 1 compact Nearest PNG atlas (`512x128`) driving 12 animated plumes across all 3 sewer openings."""
    FX_DIR.mkdir(parents=True, exist_ok=True)
    src = Image.open(SRC_SMOKE_FX).convert("RGB")
    arr = np.array(src, dtype=np.float32)
    H, W, _ = arr.shape
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]

    # Stage 1: Identify ALL chroma-key magenta pixels (exterior AND enclosed pockets inside tendrils!)
    # Toxic smoke is strictly olive-green/chartreuse/dark-moss (G >= R*0.75 and G > B), whereas magenta has R,B >> G!
    mag_score = np.minimum(r, b) - g
    is_bg = (mag_score > 36.0) & (r > g + 22.0) & (b > g + 22.0)

    # Also strip 1px pinkish anti-aliased fringe where (R+B)/2 > G + 18 and B > G + 8
    fringe = (~is_bg) & (ndimage.binary_dilation(is_bg, iterations=2)) & (((r + b) * 0.5 - g) > 16.0) & (b > g + 6.0)
    bg_mask = is_bg | fringe
    fg_mask = ~bg_mask

    # Clean isolated 1-3px speckles
    lbl_all, n_all = ndimage.label(fg_mask)
    if n_all > 0:
        counts = np.bincount(lbl_all.ravel())
        tiny = counts < 16
        tiny[0] = False
        fg_mask[tiny[lbl_all]] = False

    # Stage 2: Despill any remaining 1px outer ring pixels so B never exceeds G on green smoke contours
    rgb_clean = np.array(src, dtype=np.uint8)
    outer_ring = fg_mask & ndimage.binary_dilation(~fg_mask, iterations=2)
    ox, oy = np.where(outer_ring)  # note: oy is x, ox is y
    for py, px in zip(ox, oy):
        pr, pg, pb = float(rgb_clean[py, px, 0]), float(rgb_clean[py, px, 1]), float(rgb_clean[py, px, 2])
        if pb > pg + 2.0 or (pr > pg + 25.0 and pb > pg):
            # Clamp magenta bleed into dark olive contour
            new_b = min(pb, pg * 0.72)
            new_r = min(pr, pg * 0.92)
            rgb_clean[py, px, 0] = int(np.clip(round(new_r), 0, 255))
            rgb_clean[py, px, 2] = int(np.clip(round(new_b), 0, 255))

    rgba_full = np.zeros((H, W, 4), dtype=np.uint8)
    rgba_full[..., :3] = rgb_clean
    rgba_full[..., 3] = np.where(fg_mask, 255, 0).astype(np.uint8)
    rgba_full[~fg_mask] = 0

    # Extract each of the 6 cells, downscale cleanly to crisp game pixel art (max_dim = 88px -> Nearest 1px), pack into 1 row atlas!
    cell_names = [
        "smoke_small_curl",
        "smoke_billow_mid",
        "smoke_stink_wavy",
        "smoke_broad_plume",
        "smoke_disperse_top",
        "smoke_ribbon_wisp",
    ]
    target_heights = [64, 92, 96, 94, 86, 94]
    crops: list[tuple[str, Image.Image]] = []
    idx = 0
    for row in range(2):
        for col in range(3):
            y0, y1 = row * (H // 2), (row + 1) * (H // 2)
            x0, x1 = col * (W // 3), (col + 1) * (W // 3)
            sub = rgba_full[y0:y1, x0:x1]
            ys, xs = np.where(sub[..., 3] > 0)
            if len(xs) == 0:
                raise RuntimeError(f"Empty smoke cell ({row},{col})")
            crop_u8 = sub[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            ch, cw = crop_u8.shape[:2]
            th = target_heights[idx]
            tw = max(16, int(round(cw * (th / float(ch)))))
            # Crisp downscale then enforce 100% binary alpha + 0 magenta bleed
            im_c = Image.fromarray(crop_u8, mode="RGBA").resize((tw, th), Image.Resampling.LANCZOS)
            ca = np.array(im_c, dtype=np.uint8)
            a_bin = ca[..., 3] >= 120
            ca[..., 3] = np.where(a_bin, 255, 0).astype(np.uint8)
            ca[~a_bin] = 0
            # Reclean any interpolated magenta edge after resize
            cr, cg, cb = ca[..., 0].astype(np.float32), ca[..., 1].astype(np.float32), ca[..., 2].astype(np.float32)
            bad_edge = a_bin & (cb > cg + 4.0)
            if np.any(bad_edge):
                ca[bad_edge, 2] = np.clip(np.round(cg[bad_edge] * 0.72), 0, 255).astype(np.uint8)
                ca[bad_edge, 0] = np.clip(np.round(np.minimum(cr[bad_edge], cg[bad_edge] * 0.92)), 0, 255).astype(np.uint8)
            crops.append((cell_names[idx], Image.fromarray(ca, mode="RGBA")))
            idx += 1

    # Pack into single Nearest PNG atlas (pad 6px between sprites)
    pad = 6
    atlas_w = pad + sum(im.width + pad for _, im in crops)
    atlas_w = ((atlas_w + 15) // 16) * 16
    atlas_h = 112
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    sprites_meta: dict[str, list[int]] = {}
    cx = pad
    for name, im in crops:
        cy = (atlas_h - im.height) // 2
        atlas.paste(im, (cx, cy))
        sprites_meta[name] = [cx, cy, im.width, im.height]
        cx += im.width + pad

    atlas_path = FX_DIR / "sewer_smoke_atlas.png"
    atlas.save(atlas_path, optimize=True)

    # Audit keyed alpha hardness & magenta spill = 0
    aa = np.array(atlas, dtype=np.uint8)
    opaque = aa[..., 3] > 0
    hard_pct = float(np.mean((aa[..., 3] == 0) | (aa[..., 3] == 255)) * 100.0)
    ar, ag, ab = aa[..., 0].astype(np.float32), aa[..., 1].astype(np.float32), aa[..., 2].astype(np.float32)
    spill_px = int(np.sum(opaque & ((np.minimum(ar, ab) - ag) > 25.0)))
    assert hard_pct == 100.0, f"Smoke atlas alpha hardness must be 100%, got {hard_pct}"
    assert spill_px == 0, f"Smoke atlas has {spill_px} magenta spill pixels"

    # Save 3-background QA sheet (dark, light, checkerboard) in work/city_back_alley_v2/
    if WORK_V2.exists():
        qa_h = atlas_h * 3 + 24
        qa = Image.new("RGB", (atlas_w, qa_h), (24, 28, 38))
        # Dark strip
        qa.paste(atlas, (0, 0), atlas)
        # Light strip
        light_bg = Image.new("RGB", (atlas_w, atlas_h), (236, 240, 245))
        light_bg.paste(atlas, (0, 0), atlas)
        qa.paste(light_bg, (0, atlas_h + 12))
        # Checkerboard strip
        chk = np.zeros((atlas_h, atlas_w, 3), dtype=np.uint8)
        yy, xx = np.indices((atlas_h, atlas_w))
        pat = ((xx // 12) + (yy // 12)) % 2 == 0
        chk[pat] = (176, 182, 190)
        chk[~pat] = (118, 124, 134)
        chk_im = Image.fromarray(chk, mode="RGB")
        chk_im.paste(atlas, (0, 0), atlas)
        qa.paste(chk_im, (0, (atlas_h + 12) * 2))
        qa.save(WORK_V2 / "qa_sewer_smoke_3bg.png", optimize=True)

    # Exact world coordinates of all 3 sewer openings on the 3600x1350 panorama:
    # 1. Left round iron manhole cover (bare, in front of blue door): ix ≈ 1630, iy ≈ 1098 -> wx = 1390, wy = 888
    # 2. Center rectangular iron storm-drain grate:                   ix ≈ 2630, iy ≈ 1168 -> wx = 2390, wy = 958
    # 3. Right round iron manhole cover (before junkyard gate):       ix ≈ 3112, iy ≈ 1085 -> wx = 2872, wy = 875
    plumes = [
        # --- Emitter 1: Left round manhole cover (wx=1390, wy=888) ---
        {
            "id": "manhole_left_puff_0",
            "sprite_id": "smoke_small_curl",
            "origin_pos": [1386.0, 892.0],
            "rise_height_px": 152.0,
            "drift_x_px": 14.0,
            "duration_s": 3.4,
            "phase": 0.05,
            "scale_start": 0.55,
            "scale_end": 1.15,
            "sway_amp_px": 9.0,
            "sway_freq_hz": 0.55,
            "fade_in_frac": 0.16,
            "fade_out_frac": 0.34,
            "max_alpha": 0.78,
            "flip_x": False,
        },
        {
            "id": "manhole_left_wavy_1",
            "sprite_id": "smoke_stink_wavy",
            "origin_pos": [1406.0, 888.0],
            "rise_height_px": 176.0,
            "drift_x_px": -10.0,
            "duration_s": 4.1,
            "phase": 0.32,
            "scale_start": 0.62,
            "scale_end": 1.24,
            "sway_amp_px": 11.0,
            "sway_freq_hz": 0.48,
            "fade_in_frac": 0.15,
            "fade_out_frac": 0.35,
            "max_alpha": 0.80,
            "flip_x": False,
        },
        {
            "id": "manhole_left_billow_2",
            "sprite_id": "smoke_billow_mid",
            "origin_pos": [1372.0, 886.0],
            "rise_height_px": 165.0,
            "drift_x_px": 22.0,
            "duration_s": 4.6,
            "phase": 0.58,
            "scale_start": 0.52,
            "scale_end": 1.22,
            "sway_amp_px": 13.0,
            "sway_freq_hz": 0.42,
            "fade_in_frac": 0.18,
            "fade_out_frac": 0.36,
            "max_alpha": 0.72,
            "flip_x": True,
        },
        {
            "id": "manhole_left_ribbon_3",
            "sprite_id": "smoke_ribbon_wisp",
            "origin_pos": [1394.0, 884.0],
            "rise_height_px": 188.0,
            "drift_x_px": 8.0,
            "duration_s": 3.8,
            "phase": 0.81,
            "scale_start": 0.58,
            "scale_end": 1.18,
            "sway_amp_px": 10.0,
            "sway_freq_hz": 0.60,
            "fade_in_frac": 0.14,
            "fade_out_frac": 0.36,
            "max_alpha": 0.76,
            "flip_x": False,
        },
        # --- Emitter 2: Center iron storm-drain grate (wx=2390, wy=958) ---
        {
            "id": "grate_mid_curl_0",
            "sprite_id": "smoke_broad_plume",
            "origin_pos": [2382.0, 960.0],
            "rise_height_px": 168.0,
            "drift_x_px": -16.0,
            "duration_s": 4.4,
            "phase": 0.12,
            "scale_start": 0.50,
            "scale_end": 1.18,
            "sway_amp_px": 12.0,
            "sway_freq_hz": 0.46,
            "fade_in_frac": 0.18,
            "fade_out_frac": 0.36,
            "max_alpha": 0.74,
            "flip_x": False,
        },
        {
            "id": "grate_mid_wavy_1",
            "sprite_id": "smoke_stink_wavy",
            "origin_pos": [2404.0, 956.0],
            "rise_height_px": 184.0,
            "drift_x_px": 12.0,
            "duration_s": 3.7,
            "phase": 0.41,
            "scale_start": 0.58,
            "scale_end": 1.20,
            "sway_amp_px": 10.0,
            "sway_freq_hz": 0.56,
            "fade_in_frac": 0.15,
            "fade_out_frac": 0.35,
            "max_alpha": 0.80,
            "flip_x": True,
        },
        {
            "id": "grate_mid_disperse_2",
            "sprite_id": "smoke_disperse_top",
            "origin_pos": [2390.0, 954.0],
            "rise_height_px": 172.0,
            "drift_x_px": 20.0,
            "duration_s": 4.8,
            "phase": 0.67,
            "scale_start": 0.54,
            "scale_end": 1.25,
            "sway_amp_px": 14.0,
            "sway_freq_hz": 0.40,
            "fade_in_frac": 0.18,
            "fade_out_frac": 0.36,
            "max_alpha": 0.70,
            "flip_x": False,
        },
        {
            "id": "grate_mid_ribbon_3",
            "sprite_id": "smoke_ribbon_wisp",
            "origin_pos": [2374.0, 958.0],
            "rise_height_px": 162.0,
            "drift_x_px": -8.0,
            "duration_s": 3.5,
            "phase": 0.89,
            "scale_start": 0.54,
            "scale_end": 1.12,
            "sway_amp_px": 9.0,
            "sway_freq_hz": 0.62,
            "fade_in_frac": 0.14,
            "fade_out_frac": 0.34,
            "max_alpha": 0.76,
            "flip_x": True,
        },
        # --- Emitter 3: Right round manhole cover before polluted river gate (wx=2872, wy=875) ---
        {
            "id": "manhole_right_puff_0",
            "sprite_id": "smoke_small_curl",
            "origin_pos": [2868.0, 880.0],
            "rise_height_px": 148.0,
            "drift_x_px": 16.0,
            "duration_s": 3.3,
            "phase": 0.18,
            "scale_start": 0.56,
            "scale_end": 1.16,
            "sway_amp_px": 9.0,
            "sway_freq_hz": 0.58,
            "fade_in_frac": 0.16,
            "fade_out_frac": 0.34,
            "max_alpha": 0.78,
            "flip_x": True,
        },
        {
            "id": "manhole_right_billow_1",
            "sprite_id": "smoke_billow_mid",
            "origin_pos": [2884.0, 876.0],
            "rise_height_px": 174.0,
            "drift_x_px": -12.0,
            "duration_s": 4.3,
            "phase": 0.46,
            "scale_start": 0.54,
            "scale_end": 1.24,
            "sway_amp_px": 12.0,
            "sway_freq_hz": 0.45,
            "fade_in_frac": 0.18,
            "fade_out_frac": 0.36,
            "max_alpha": 0.74,
            "flip_x": False,
        },
        {
            "id": "manhole_right_wavy_2",
            "sprite_id": "smoke_stink_wavy",
            "origin_pos": [2860.0, 874.0],
            "rise_height_px": 182.0,
            "drift_x_px": 10.0,
            "duration_s": 3.9,
            "phase": 0.72,
            "scale_start": 0.60,
            "scale_end": 1.22,
            "sway_amp_px": 11.0,
            "sway_freq_hz": 0.52,
            "fade_in_frac": 0.15,
            "fade_out_frac": 0.35,
            "max_alpha": 0.80,
            "flip_x": False,
        },
        {
            "id": "manhole_right_disperse_3",
            "sprite_id": "smoke_disperse_top",
            "origin_pos": [2876.0, 872.0],
            "rise_height_px": 168.0,
            "drift_x_px": 18.0,
            "duration_s": 4.7,
            "phase": 0.94,
            "scale_start": 0.50,
            "scale_end": 1.20,
            "sway_amp_px": 13.0,
            "sway_freq_hz": 0.44,
            "fade_in_frac": 0.18,
            "fade_out_frac": 0.36,
            "max_alpha": 0.72,
            "flip_x": True,
        },
        # --- Distant River Outflow Sewer Pipes behind the open gate (subtle depth fumes) ---
        {
            "id": "river_pipe_wisp_0",
            "sprite_id": "smoke_stink_wavy",
            "origin_pos": [3158.0, 628.0],
            "rise_height_px": 105.0,
            "drift_x_px": -12.0,
            "duration_s": 4.5,
            "phase": 0.25,
            "scale_start": 0.34,
            "scale_end": 0.68,
            "sway_amp_px": 8.0,
            "sway_freq_hz": 0.40,
            "fade_in_frac": 0.20,
            "fade_out_frac": 0.38,
            "max_alpha": 0.54,
            "flip_x": False,
        },
        {
            "id": "river_pipe_wisp_1",
            "sprite_id": "smoke_ribbon_wisp",
            "origin_pos": [3188.0, 634.0],
            "rise_height_px": 112.0,
            "drift_x_px": 8.0,
            "duration_s": 5.1,
            "phase": 0.74,
            "scale_start": 0.32,
            "scale_end": 0.64,
            "sway_amp_px": 9.0,
            "sway_freq_hz": 0.38,
            "fade_in_frac": 0.20,
            "fade_out_frac": 0.38,
            "max_alpha": 0.50,
            "flip_x": True,
        },
    ]

    smoke_cfg = {
        "enabled": True,
        "atlas_path": atlas_path.relative_to(ROOT).as_posix(),
        "atlas_res_path": f"res://{atlas_path.relative_to(ROOT).as_posix()}",
        "atlas_web_path": "/" + atlas_path.relative_to(ROOT).as_posix(),
        "sha256": sha256_file(atlas_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "alpha_hardness_pct": hard_pct,
        "texture_filter": "nearest",
        "z_index": -10,
        "sprites": sprites_meta,
        "plumes": plumes,
    }
    smoke_qa = {
        "atlas_size_px": [atlas_w, atlas_h],
        "sprite_count": len(sprites_meta),
        "plume_count": len(plumes),
        "alpha_hardness_pct": hard_pct,
        "magenta_spill_px": spill_px,
    }
    return smoke_cfg, smoke_qa


def build_ground_tileset_and_dust(full_u8: np.ndarray) -> tuple[dict[str, Any], dict[str, Any]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)

    # Sample clean 960x64 asphalt roadway strip + 960x64 front curb/gutter strip from the dark alley section
    top_half = full_u8[1050:1114, 1760:2720].copy()
    bot_half = full_u8[1218:1282, 1760:2720].copy()
    slab = np.concatenate([top_half, bot_half], axis=0)
    rgba = np.zeros((128, 960, 4), dtype=np.uint8)
    rgba[:, :, :3] = slab
    rgba[:, :, 3] = 255
    ts_path = TILES_DIR / "ground_tileset.png"
    Image.fromarray(rgba, mode="RGBA").save(ts_path, optimize=True)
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
    base_asphalt = np.median(full_u8[1040:1150, 1800:3000].reshape(-1, 3).astype(np.float32), axis=0)
    c_dark = tuple(int(v) for v in np.clip(base_asphalt * 0.55, 16, 255)) + (255,)
    c_mid = tuple(int(v) for v in np.clip(base_asphalt * 1.15, 48, 255)) + (255,)
    c_lit = tuple(int(v) for v in np.clip(base_asphalt * 1.55, 84, 255)) + (255,)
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


def ensure_lossy_webp_import(img_path: Path) -> None:
    imp_p = img_path.with_name(img_path.name + ".import")
    if imp_p.is_file():
        txt = imp_p.read_text(encoding="utf-8")
        txt = txt.replace("compress/mode=0", "compress/mode=1")
        if "compress/lossy_quality=" in txt:
            txt = re.sub(r"compress/lossy_quality=[0-9.]+", "compress/lossy_quality=0.9", txt)
        else:
            txt = txt.replace("compress/mode=1", "compress/mode=1\ncompress/lossy_quality=0.9")
        imp_p.write_text(txt, encoding="utf-8")


def main() -> None:
    MAP_DIR.mkdir(parents=True, exist_ok=True)
    full_img, metrics = build_panorama_3600()
    assert full_img.size == (EXT_W, EXT_H), f"Expected {(EXT_W, EXT_H)}, got {full_img.size}"
    full_u8 = np.array(full_img, dtype=np.uint8)

    ext_path = MAP_DIR / "city-back-alley-extended.png"
    full_img.save(ext_path, format="PNG", optimize=True)

    if WORK_V2.exists():
        full_img.resize((2400, 900), Image.Resampling.LANCZOS).save(WORK_V2 / "qa_v2_panorama_full.jpg", quality=92)

    bg_jpg_path = MAP_DIR / "city-back-alley-bg.jpg"
    full_img.crop((0, 0, 2400, EXT_H)).resize((1920, 1080), Image.Resampling.LANCZOS).save(
        bg_jpg_path, format="JPEG", quality=92
    )

    ts_info, dust_info = build_ground_tileset_and_dust(full_u8)
    smoke_info, smoke_qa = build_sewer_smoke_atlas()

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "city_back_alley",
        "display_name": "Sau lưng thành phố",
        "monsters_enabled": False,
        "peaceful_zone": False,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "capsule_city_center",
                "target_display_name": "Trung tâm phía tây",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": 4440.0,
                "facing_left": True,
            },
            "right": None,
            "entrances": [
                {
                    "id": "west_junkyard_gate",
                    "world_x": JUNKYARD_GATE_WX,
                    "header_world_x": JUNKYARD_GATE_WX,
                    "header_elev_px": 330.0,
                    "arrow_dir": "up",
                    "portal_width_px": 220.0,
                    "portal_height_px": 150.0,
                    "target_map_id": "",
                    "target_display_name": "Bãi rác phía tây",
                    "pending_next_map": True,
                    "pending_notice": "◆ Khu vực Bãi rác phía tây (bãi rác sông bẩn) sắp mở!",
                    "click_only": True,
                    "reveal_distance_px": 20.0,
                    "spawn_x": -120.0,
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
                "art_source": "local:codex-cli",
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
                "ambient_traffic": {"enabled": False},
                "ambient_smoke": smoke_info,
                "foreground_props": {"enabled": False, "placements": []},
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
            "player_spawn_facing_left_x": int(JUNKYARD_GATE_WX),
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
        "map_id": "city_back_alley",
        "display_name": "Sau lưng thành phố",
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
            "outer_rgba": [10, 12, 20, 82],
            "inner_rgba": [6, 8, 14, 118],
        },
    }

    (MAP_DIR / "arena-stage.json").write_text(json.dumps(stage_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (MAP_DIR / "terrain.json").write_text(json.dumps(terrain_doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    ensure_lossy_webp_import(ext_path)
    ensure_lossy_webp_import(bg_jpg_path)

    print(
        json.dumps(
            {
                "status": "ok",
                "map_id": "city_back_alley",
                "version": "demo_v2",
                "size_px": [EXT_W, EXT_H],
                "bg_sha256": stage_doc["map"]["extended_map"]["sha256"],
                "metrics": metrics,
                "smoke_qa": smoke_qa,
            },
            ensure_ascii=False,
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
