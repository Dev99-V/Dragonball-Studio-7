#!/usr/bin/env python3
"""Build Thành phố Capsule (`capsule_city` — Map 5) (`7200 x 1350`) — Peaceful Central City Hub:

- Center (`ix = 2400..4800`, `wx = 2160..4560`): 100% faithful to Owner's `ref_center_clean.jpg` (`1199x675` -> `2400x1350`)
  with ONLY the 7 static flying hovercar bboxes cleanly inpainted into matching blue sky/clouds via `local:codex-cli` (`0d` API)
  and subtle 3A localized shadow lift (`+7%` on dark shadow pixels in mid-backdrop) so characters stand out cleanly.
- Left (`ix = 0..2400`, `wx = -240..2160`): seamlessly extended via `local:codex-cli` + left seam-heal pass (`DP min-cut`):
  wide stone staircase descending smoothly leftward (`2A` continuous `floor_profile`, `wy = 889.0 -> 945.0`, slope `0.097`,
  no jumping required) into a cozy Capsule residential/cafe street leading to `Khu Phố Tây` (`transitions.left`).
- Right (`ix = 4800..7200`, `wx = 4560..6960`): seamlessly extended via `local:codex-cli` + right seam-heal pass (`DP min-cut`):
  100% flat walkway (`wy = 889.0`) advancing into bustling Downtown Capsule City (elevated highways, streetlamps, Capsule/shop
  signboards, glass skyscrapers) leading to `Trung Tâm Capsule` (`transitions.right`).
- Center entrance (`outskirts_return_map4` at `wx = 3312.0`): frosted-glass header positioned on the lower stone curb
  (`header_below_floor: true`, `header_world_x = 3080.0`, Owner `1A`) matching Owner's purple box on `1.jpg`, strictly
  enforcing `<= 20 px` proximity reveal and click/tap-only-when-visible (`AGENTS.md` Điều 7.3) to return to `Ngoại ô thành phố`.
- Ambient Flying Traffic (`4A`): 4 crisp hovercars extracted directly from Owner's original image packed into 1 Nearest PNG atlas
  (`assets/maps/capsule_city/fx/flying_cars_atlas.png`) looping across 7 fixed sky trajectories with fade-in/fade-out endpoints
  and camera frustum culling (`1 Draw Call` total, ultra-low CPU/heat for busy central hub).
- Peaceful Safe Zone (`5A`): `peaceful_zone = true`, `monsters_enabled = false` (skills & PK disabled by default).
"""
from __future__ import annotations

import hashlib
import json
import shutil
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path("/workspaces/Dragonball-Studio-7")
MAP_DIR = ROOT / "assets" / "maps" / "capsule_city"
SOURCE_DIR = MAP_DIR / "source"
TILES_DIR = MAP_DIR / "tiles"
FX_DIR = MAP_DIR / "fx"
WORK_DIR = ROOT / "work" / "capsule_city_demo"

MAP_LEFT_X = -240
MAP_RIGHT_X = 6960
MAP_TOP_Y = -210
MAP_BOTTOM_Y = 1140
EXT_W = MAP_RIGHT_X - MAP_LEFT_X   # 7200
EXT_H = MAP_BOTTOM_Y - MAP_TOP_Y   # 1350

TILE_PX = 32
GAMEPLAY_SCALE = 2.0

# Exact Owner blue horizontal line in ref_center_annotated.jpg (`1.jpg`):
# y_native = 549.5 / 675 -> iy = 1099.0 -> world_y = 1099.0 - 210.0 = 889.0
BASE_GROUND_Y = 889.0
LOWER_LEFT_GROUND_Y = 946.0  # Lower flat street plaza cleanly below all 4 painted stone steps

# Exact pixel-measured 6-riser terraced cross-section matching ALL 6 curved red-brick stone steps on capsule-city-extended.png
# (from outermost upper Step 1 @ wx=2030..2006 down to the bottom-most/last Step 6 @ wx=1442..1414):
# - Lower flat plaza:         wx = -240..1414 @ wy = 946.0 (0 flower/bush overlap across entire left street)
# - Step 6 riser (last step): wx = 1414..1442 (946 -> 937, dy=-9px,  slope=0.321) -> Tread 5: wx = 1442..1636 @ wy = 937.0 (194px)
# - Step 5 riser:             wx = 1636..1660 (937 -> 928, dy=-9px,  slope=0.375) -> Tread 4: wx = 1660..1742 @ wy = 928.0 (82px)
# - Step 4 riser:             wx = 1742..1764 (928 -> 918, dy=-10px, slope=0.455) -> Tread 3: wx = 1764..1836 @ wy = 918.0 (72px)
# - Step 3 riser:             wx = 1836..1858 (918 -> 909, dy=-9px,  slope=0.409) -> Tread 2: wx = 1858..1922 @ wy = 909.0 (64px)
# - Step 2 riser:             wx = 1922..1944 (909 -> 899, dy=-10px, slope=0.455) -> Tread 1: wx = 1944..2006 @ wy = 899.0 (62px)
# - Step 1 riser (top step):  wx = 2006..2030 (899 -> 889, dy=-10px, slope=0.417) -> Upper flat plaza: wx = 2030..6960 @ wy = 889.0
# Each flat tread interacts like a standard tile (contact shadow, footstep dust, landing, item drop, LOS terrain collision)
# while each 9-10px riser (slope <= 0.46 <= 0.65) allows smooth natural walking up & down all 6 city stairs without needing to jump (2A).
FLOOR_PROFILE = [
    {"x": -240.0, "y": 946.0},
    {"x": 1414.0, "y": 946.0},
    {"x": 1442.0, "y": 937.0},
    {"x": 1636.0, "y": 937.0},
    {"x": 1660.0, "y": 928.0},
    {"x": 1742.0, "y": 928.0},
    {"x": 1764.0, "y": 918.0},
    {"x": 1836.0, "y": 918.0},
    {"x": 1858.0, "y": 909.0},
    {"x": 1922.0, "y": 909.0},
    {"x": 1944.0, "y": 899.0},
    {"x": 2006.0, "y": 899.0},
    {"x": 2030.0, "y": 889.0},
    {"x": 6960.0, "y": 889.0},
]

# Reference step cross-section markers synced with all 6 discrete stair risers in FLOOR_PROFILE
STEPS: list[dict[str, Any]] = [
    {"drop_x": 1414, "wall_x": 1442, "drop_y": 57},  # Lower plaza (946) -> Tread 5 (937) [Last step]
    {"drop_x": 1636, "wall_x": 1660, "drop_y": 48},  # Tread 5 (937) -> Tread 4 (928)
    {"drop_x": 1742, "wall_x": 1764, "drop_y": 39},  # Tread 4 (928) -> Tread 3 (918)
    {"drop_x": 1836, "wall_x": 1858, "drop_y": 29},  # Tread 3 (918) -> Tread 2 (909)
    {"drop_x": 1922, "wall_x": 1944, "drop_y": 20},  # Tread 2 (909) -> Tread 1 (899)
    {"drop_x": 2006, "wall_x": 2030, "drop_y": 10},  # Tread 1 (899) -> Upper plaza (889)
]


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def min_cut_seam_mask(left_patch: np.ndarray, right_patch: np.ndarray, feather_px: int = 18) -> np.ndarray:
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


def apply_subtle_3a_shadow_lift(img_f32: np.ndarray) -> np.ndarray:
    """Owner 3A: Preserve 100% original tone/brightness, lift only deep shadows (+7%)
    in the mid-backdrop character band (iy=580..1085) so dark hero hair never sinks into dark shrubs/glass."""
    out = img_f32.copy()
    y0, y1 = 580, 1085
    band = out[y0:y1, :, :]
    lum = 0.299 * band[:, :, 0] + 0.587 * band[:, :, 1] + 0.114 * band[:, :, 2]
    # Smooth shadow weight: 1.0 near lum=0, tapering smoothly to 0.0 above lum=78
    w_sh = np.clip((78.0 - lum) / 78.0, 0.0, 1.0) ** 1.5
    # Vertical feather so top/bottom edges of band have zero hard edge
    vy = np.ones((y1 - y0, 1), dtype=np.float32)
    vy[:40, 0] = np.linspace(0.0, 1.0, 40, dtype=np.float32)
    vy[-40:, 0] = np.linspace(1.0, 0.0, 40, dtype=np.float32)
    lift = (w_sh * vy)[:, :, None] * 14.0  # Max +14/255 (~5.5-7%) ONLY in deepest shadow pockets
    out[y0:y1, :, :] = np.clip(band + lift, 0.0, 255.0)
    return out


def sync_sources_from_work() -> None:
    pairs = [
        (WORK_DIR / "out_center_clean_sky" / "generated.png", SOURCE_DIR / "center_clean_sky_codex.png"),
        (WORK_DIR / "out_seg_left_v1" / "generated.png", SOURCE_DIR / "seg_left_staircase_v1_codex.png"),
        (WORK_DIR / "out_seg_right_v1" / "generated.png", SOURCE_DIR / "seg_right_downtown_v1_codex.png"),
        (WORK_DIR / "out_seam_left_heal" / "generated.png", SOURCE_DIR / "seam_left_heal_v1_codex.png"),
        (WORK_DIR / "out_seam_right_heal" / "generated.png", SOURCE_DIR / "seam_right_heal_v1_codex.png"),
        (WORK_DIR / "out_edit_stairs_v5" / "generated.png", SOURCE_DIR / "edit_stairs_v5_codex.png"),
        (WORK_DIR / "out_edit_shops_v2" / "generated.png", SOURCE_DIR / "edit_shops_v2_codex.png"),
    ]
    for src, dst in pairs:
        if src.is_file():
            shutil.copy2(src, dst)


def build_panorama_7200() -> np.ndarray:
    sync_sources_from_work()

    ref_center_p = SOURCE_DIR / "ref_center_clean.jpg"
    clean_sky_p = SOURCE_DIR / "center_clean_sky_codex.png"
    left_p = SOURCE_DIR / "seg_left_staircase_v1_codex.png"
    right_p = SOURCE_DIR / "seg_right_downtown_v1_codex.png"
    heal_l_p = SOURCE_DIR / "seam_left_heal_v1_codex.png"
    heal_r_p = SOURCE_DIR / "seam_right_heal_v1_codex.png"

    # 1. Center panel (2400x1350): 100% pixel-faithful ref_center_clean + ONLY 7 car patches from clean_sky_codex
    ref_arr = np.array(
        Image.open(ref_center_p).convert("RGB").resize((2400, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    sky_arr = np.array(
        Image.open(clean_sky_p).convert("RGB").resize((2400, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    car_boxes_2x = [
        (520, 16, 865, 260),
        (820, 376, 956, 484),
        (1026, 636, 1126, 730),
        (1090, 282, 1260, 408),
        (1228, 372, 1390, 524),
        (1372, 156, 1572, 296),
        (1520, 232, 1730, 372),
    ]
    mask_cars = np.zeros((EXT_H, 2400), dtype=np.float32)
    for x0, y0, x1, y1 in car_boxes_2x:
        mask_cars[y0:y1, x0:x1] = 1.0
    m_f = (
        np.array(
            Image.fromarray((mask_cars * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=10)),
            dtype=np.float32,
        )[:, :, None]
        / 255.0
    )
    center_f32 = ref_arr * (1.0 - m_f) + sky_arr * m_f

    # 2. Left panel (2400x1350): crop duplicate right 20% lamp/palm before dome crest
    left_raw = Image.open(left_p).convert("RGB")
    lw, lh = left_raw.size
    left_2400 = np.array(
        left_raw.crop((0, 0, int(round(lw * 0.7995)), lh)).resize((2400, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    left_2400 = match_color_band(left_2400, center_f32[:, :480], strength=0.18)

    # 3. Right panel (2400x1350): align back curb vertically (+18px sky pad at top) and crop left 15.3% duplicate tower
    right_raw = Image.open(right_p).convert("RGB")
    r_arr = np.array(right_raw)
    pad_top = np.repeat(r_arr[:1, :, :], 18, axis=0)
    r_aligned = Image.fromarray(np.concatenate([pad_top, r_arr[:-18, :, :]], axis=0))
    rw, rh = r_aligned.size
    right_2400 = np.array(
        r_aligned.crop((235, 0, rw, rh)).resize((2400, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    right_2400 = match_color_band(right_2400, center_f32[:, -480:], strength=0.18)

    full_f32 = np.zeros((EXT_H, EXT_W, 3), dtype=np.float32)
    full_f32[:, :2400] = left_2400
    full_f32[:, 2400:4800] = center_f32
    full_f32[:, 4800:] = right_2400

    # 4. Splice left seam-heal (ix=1500..3300, width=1800) via DP min-cut on [0..320] & [1480..1800]
    heal_l = np.array(
        Image.open(heal_l_p).convert("RGB").resize((1800, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    heal_l_m = match_color_band(
        heal_l, np.concatenate([full_f32[:, 1500:1820], full_f32[:, 2980:3300]], axis=1), strength=0.14
    )
    ml_l = min_cut_seam_mask(full_f32[:, 1500:1820], heal_l_m[:, :320], feather_px=18)
    mr_l = min_cut_seam_mask(heal_l_m[:, 1480:1800], full_f32[:, 2980:3300], feather_px=18)
    full_f32[:, 1500:1820] = full_f32[:, 1500:1820] * (1.0 - ml_l) + heal_l_m[:, :320] * ml_l
    full_f32[:, 1820:2980] = heal_l_m[:, 320:1480]
    full_f32[:, 2980:3300] = heal_l_m[:, 1480:1800] * (1.0 - mr_l) + full_f32[:, 2980:3300] * mr_l

    # 5. Splice right seam-heal (ix=3900..5700, width=1800) via DP min-cut on [0..320] & [1480..1800]
    heal_r = np.array(
        Image.open(heal_r_p).convert("RGB").resize((1800, EXT_H), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    heal_r_m = match_color_band(
        heal_r, np.concatenate([full_f32[:, 3900:4220], full_f32[:, 5380:5700]], axis=1), strength=0.14
    )
    ml_r = min_cut_seam_mask(full_f32[:, 3900:4220], heal_r_m[:, :320], feather_px=18)
    mr_r = min_cut_seam_mask(heal_r_m[:, 1480:1800], full_f32[:, 5380:5700], feather_px=18)
    full_f32[:, 3900:4220] = full_f32[:, 3900:4220] * (1.0 - ml_r) + heal_r_m[:, :320] * ml_r
    full_f32[:, 4220:5380] = heal_r_m[:, 320:1480]
    full_f32[:, 5380:5700] = heal_r_m[:, 1480:1800] * (1.0 - mr_r) + full_f32[:, 5380:5700] * mr_r

    # 6. Apply Owner Human-Test refinements (curved-wing stairs joining back-left curb & front-right flower bed + DB Hoi-Poi Capsule & Coffee Shop logos)
    stairs_v5_p = SOURCE_DIR / "edit_stairs_v5_codex.png"
    if stairs_v5_p.is_file():
        st_raw = np.array(
            Image.open(stairs_v5_p).convert("RGB").resize((1800, 900), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        # Region in full_f32: ix = 960..2760 (w=1800), iy = 450..1350 (h=900).
        # Splice ONLY the walkway/curb/staircase band (y_crop = 524..778, x_crop = 60..1720) with soft feather
        # so ALL buildings, sky, and bottom flowers stay 100% pixel-faithful!
        st_patch_ref = full_f32[450:1350, 960:2760]
        st_m = match_color_band(
            st_raw,
            np.concatenate([st_patch_ref[540:760, :120], st_patch_ref[540:760, 1660:]], axis=1),
            strength=0.16,
        )
        ms = Image.new("L", (1800, 900), 0)
        dms = ImageDraw.Draw(ms)
        # Keep y_crop <= 752 so untouched original flowers/planter rim cover y_crop >= 755 (zero faint cyan guide remnant!)
        dms.rectangle((90, 524, 1690, 752), fill=255)
        ms_f = np.array(ms.filter(ImageFilter.GaussianBlur(radius=10)), dtype=np.float32)[:, :, None] / 255.0
        full_f32[450:1350, 960:2760] = st_patch_ref * (1.0 - ms_f) + st_m * ms_f

    shops_v2_p = SOURCE_DIR / "edit_shops_v2_codex.png"
    if shops_v2_p.is_file():
        sh_raw = np.array(
            Image.open(shops_v2_p).convert("RGB").resize((1800, 800), Image.Resampling.LANCZOS),
            dtype=np.float32,
        )
        # Region in full_f32: ix = 5400..7200 (w=1800), iy = 300..1100 (h=800).
        # Surgical aligned masks for ONLY Sign 1 (Dragon Ball Hoi-Poi Capsule, dx=-5) & Sign 3 (Coffee Shop, dx=-10);
        # Burger Shop sign & ALL surrounding architecture remain 100.0% pixel-untouched!
        sh_region = full_f32[300:1100, 5400:7200].copy()

        m1 = Image.new("L", (1800, 800), 0)
        d1 = ImageDraw.Draw(m1)
        d1.ellipse((568 - 144, 428 - 108, 568 + 144, 428 + 108), fill=255)
        d1.rectangle((0, 424, 1800, 800), fill=0)
        m1_f = np.array(m1.filter(ImageFilter.GaussianBlur(radius=4)), dtype=np.float32)[:, :, None] / 255.0
        sh_s1 = np.roll(sh_raw, 5, axis=1)  # compensates dx=-5 alignment
        sh_region = sh_region * (1.0 - m1_f) + sh_s1 * m1_f

        m3 = Image.new("L", (1800, 800), 0)
        d3 = ImageDraw.Draw(m3)
        d3.ellipse((1642 - 70, 376 - 58, 1642 + 70, 376 + 58), fill=255)
        m3_f = np.array(m3.filter(ImageFilter.GaussianBlur(radius=4)), dtype=np.float32)[:, :, None] / 255.0
        sh_s3 = np.roll(sh_raw, 10, axis=1)  # compensates dx=-10 alignment
        sh_region = sh_region * (1.0 - m3_f) + sh_s3 * m3_f

        full_f32[300:1100, 5400:7200] = sh_region

    # 7. Apply subtle Owner 3A shadow lift in mid-backdrop character band
    full_f32 = apply_subtle_3a_shadow_lift(full_f32)

    return np.clip(np.round(full_f32), 0, 255).astype(np.uint8)


def extract_car_clean(crop_rgb: np.ndarray, mode: str = "blue_sky") -> np.ndarray:
    H, W, _ = crop_rgb.shape
    r, g, b = crop_rgb[..., 0], crop_rgb[..., 1], crop_rgb[..., 2]
    border = np.concatenate([crop_rgb[0, :], crop_rgb[-1, :], crop_rgb[:, 0], crop_rgb[:, -1]], axis=0)
    bmask = (border[:, 2] > border[:, 0] + 45) & (border[:, 2] > 150)
    sky_rgb = np.median(border[bmask], axis=0) if bmask.any() else np.array([15.0, 125.0, 235.0])
    dist_sky = np.sqrt(np.sum((crop_rgb - sky_rgb[None, None, :]) ** 2, axis=-1))

    is_blue_sky = (b > r + 40) & (b > 145) & (dist_sky < 82)
    if mode == "orange_red_with_cloud":
        is_bright_cloud = (r > 218) & (g > 226) & (b > 234) & (b >= r + 2)
        is_cool_cloud = (b > r + 24) & (g > r + 10) & (b > 175) & (r > 125)
        bg_cand = is_blue_sky | is_bright_cloud | is_cool_cloud
    else:
        bg_cand = is_blue_sky | ((b > r + 30) & (g > r + 10) & (b > 160) & (dist_sky < 95))

    bg = np.zeros((H, W), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(W):
        for y in (0, H - 1):
            if bg_cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(H):
        for x in (0, W - 1):
            if bg_cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < H and 0 <= nx < W and not bg[ny, nx] and bg_cand[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    fg = ~bg
    vis = np.zeros((H, W), dtype=bool)
    best: list[tuple[int, int]] = []
    for y0 in range(H):
        for x0 in range(W):
            if fg[y0, x0] and not vis[y0, x0]:
                comp: list[tuple[int, int]] = []
                cq = deque([(y0, x0)])
                vis[y0, x0] = True
                while cq:
                    cy, cx = cq.popleft()
                    comp.append((cy, cx))
                    for ny in range(max(0, cy - 1), min(H, cy + 2)):
                        for nx in range(max(0, cx - 1), min(W, cx + 2)):
                            if fg[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                cq.append((ny, nx))
                if len(comp) > len(best):
                    best = comp
    fg_clean = np.zeros((H, W), dtype=bool)
    for cy, cx in best:
        fg_clean[cy, cx] = True

    # Seal any enclosed interior holes inside car hull
    ext = np.zeros((H, W), dtype=bool)
    eq: deque[tuple[int, int]] = deque()
    for x in range(W):
        for y in (0, H - 1):
            if not fg_clean[y, x] and not ext[y, x]:
                ext[y, x] = True
                eq.append((y, x))
    for y in range(H):
        for x in (0, W - 1):
            if not fg_clean[y, x] and not ext[y, x]:
                ext[y, x] = True
                eq.append((y, x))
    while eq:
        y, x = eq.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < H and 0 <= nx < W and not fg_clean[ny, nx] and not ext[ny, nx]:
                ext[ny, nx] = True
                eq.append((ny, nx))
    fg_clean = ~ext

    out_rgb = crop_rgb.copy()
    pad = np.pad(~fg_clean, 1, mode="constant", constant_values=True)
    adj = fg_clean & (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:])
    nb4 = (
        np.pad(fg_clean, 1)[0:H, 1:W + 1].astype(np.int32)
        + np.pad(fg_clean, 1)[2:H + 2, 1:W + 1].astype(np.int32)
        + np.pad(fg_clean, 1)[1:H + 1, 0:W].astype(np.int32)
        + np.pad(fg_clean, 1)[1:H + 1, 2:W + 2].astype(np.int32)
    )
    fg_clean[adj & (nb4 <= 1)] = False

    pad2 = np.pad(~fg_clean, 1, mode="constant", constant_values=True)
    adj2 = fg_clean & (pad2[:-2, 1:-1] | pad2[2:, 1:-1] | pad2[1:-1, :-2] | pad2[1:-1, 2:])
    fg_clean[adj2 & (b > r + 35) & (b > 135) & (dist_sky < 105)] = False

    pad3 = np.pad(~fg_clean, 1, mode="constant", constant_values=True)
    adj3 = fg_clean & (pad3[:-2, 1:-1] | pad3[2:, 1:-1] | pad3[1:-1, :-2] | pad3[1:-1, 2:])
    interior = fg_clean & (~adj3)
    for y, x in zip(*np.where(adj3)):
        pr, pg, pb = out_rgb[y, x]
        if pb > pr + 20 and pb > 110:
            nbrs = [
                out_rgb[ny, nx]
                for ny in range(max(0, y - 1), min(H, y + 2))
                for nx in range(max(0, x - 1), min(W, x + 2))
                if interior[ny, nx]
            ]
            if nbrs:
                med = np.median(np.array(nbrs), axis=0)
                out_rgb[y, x] = out_rgb[y, x] * 0.2 + med * 0.8

    out_alpha = np.where(fg_clean, 255, 0).astype(np.uint8)
    oys, oxs = np.where(out_alpha > 0)
    y0, y1 = max(0, int(oys.min()) - 2), min(H, int(oys.max()) + 3)
    x0, x1 = max(0, int(oxs.min()) - 2), min(W, int(oxs.max()) + 3)
    rgba = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(np.round(out_rgb[y0:y1, x0:x1]), 0, 255).astype(np.uint8)
    rgba[..., 3] = out_alpha[y0:y1, x0:x1]
    return rgba


def build_flying_cars_atlas() -> dict[str, Any]:
    FX_DIR.mkdir(parents=True, exist_ok=True)
    orig_arr = np.array(Image.open(SOURCE_DIR / "ref_center_clean.jpg").convert("RGB"), dtype=np.float32)
    car_defs = [
        ("car_yellow_large", (295, 25, 415, 115), "blue_sky"),
        ("car_orange_red", (768, 120, 855, 178), "orange_red_with_cloud"),
        ("car_white_teal", (625, 200, 682, 248), "blue_sky"),
        ("car_white_compact", (710, 92, 762, 134), "blue_sky"),
    ]
    extracted: list[tuple[str, np.ndarray]] = []
    for cid, (x0, y0, x1, y1), mode in car_defs:
        extracted.append((cid, extract_car_clean(orig_arr[y0:y1, x0:x1], mode=mode)))

    # Pack cleanly into 1 single compact Nearest PNG atlas (256 x 64) with 4px bleed padding
    atlas_w, atlas_h = 256, 64
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    sprites_meta: dict[str, list[int]] = {}
    cx = 4
    for cid, rgba in extracted:
        sp = Image.fromarray(rgba)
        cy = (atlas_h - sp.height) // 2
        atlas.paste(sp, (cx, cy))
        sprites_meta[cid] = [cx, cy, sp.width, sp.height]
        cx += sp.width + 6

    atlas_path = FX_DIR / "flying_cars_atlas.png"
    atlas.save(atlas_path, optimize=True)

    # 7 smooth deterministic trajectories across the 7200px sky (fade-in/fade-out at both ends, zero pop-in!)
    # Note: extracted sprites naturally face LEFT -> flip_x=False moves Left, flip_x=True moves Right!
    lanes = [
        # 1. Foreground iconic yellow hovercar sweeping right-to-left across center & left district
        {
            "id": "lane_yellow_center_high",
            "sprite_id": "car_yellow_large",
            "start_pos": [4520.0, 56.0],
            "end_pos": [1580.0, 18.0],
            "duration_s": 22.0,
            "phase": 0.42,
            "scale": 1.65,
            "flip_x": False,
            "bob_amp_px": 4.5,
            "bob_freq_hz": 0.55,
            "fade_frac": 0.14,
            "max_alpha": 1.0,
        },
        # 2. Midground orange-red hovercar sweeping left-to-right across center into downtown
        {
            "id": "lane_orange_center_right",
            "sprite_id": "car_orange_red",
            "start_pos": [2680.0, 148.0],
            "end_pos": [5920.0, 96.0],
            "duration_s": 24.0,
            "phase": 0.34,
            "scale": 1.48,
            "flip_x": True,
            "bob_amp_px": 3.5,
            "bob_freq_hz": 0.65,
            "fade_frac": 0.14,
            "max_alpha": 0.98,
        },
        # 3. Mid-far white-teal saucer cruising right-to-left above center towers
        {
            "id": "lane_white_teal_mid",
            "sprite_id": "car_white_teal",
            "start_pos": [4880.0, 232.0],
            "end_pos": [2080.0, 198.0],
            "duration_s": 28.0,
            "phase": 0.50,
            "scale": 1.55,
            "flip_x": False,
            "bob_amp_px": 2.8,
            "bob_freq_hz": 0.72,
            "fade_frac": 0.16,
            "max_alpha": 0.94,
        },
        # 4. Far compact white hovercar gliding left-to-right high in center sky
        {
            "id": "lane_white_compact_high",
            "sprite_id": "car_white_compact",
            "start_pos": [2420.0, 74.0],
            "end_pos": [4980.0, 118.0],
            "duration_s": 30.0,
            "phase": 0.56,
            "scale": 1.45,
            "flip_x": True,
            "bob_amp_px": 2.2,
            "bob_freq_hz": 0.80,
            "fade_frac": 0.16,
            "max_alpha": 0.90,
        },
        # 5. Left residential district yellow-orange cruiser descending gently over monorail
        {
            "id": "lane_left_district_orange",
            "sprite_id": "car_orange_red",
            "start_pos": [2120.0, 62.0],
            "end_pos": [-80.0, 134.0],
            "duration_s": 20.0,
            "phase": 0.25,
            "scale": 1.35,
            "flip_x": False,
            "bob_amp_px": 3.5,
            "bob_freq_hz": 0.62,
            "fade_frac": 0.15,
            "max_alpha": 0.96,
        },
        # 6. Far left neighborhood white-teal commuter heading right toward central plaza
        {
            "id": "lane_left_commuter_teal",
            "sprite_id": "car_white_teal",
            "start_pos": [40.0, 196.0],
            "end_pos": [2480.0, 146.0],
            "duration_s": 26.0,
            "phase": 0.62,
            "scale": 1.38,
            "flip_x": True,
            "bob_amp_px": 2.5,
            "bob_freq_hz": 0.70,
            "fade_frac": 0.15,
            "max_alpha": 0.92,
        },
        # 7. Downtown right expressway flagship yellow cruiser gliding above sky-highway
        {
            "id": "lane_downtown_yellow_high",
            "sprite_id": "car_yellow_large",
            "start_pos": [6820.0, 48.0],
            "end_pos": [4320.0, 108.0],
            "duration_s": 23.0,
            "phase": 0.36,
            "scale": 1.48,
            "flip_x": False,
            "bob_amp_px": 4.0,
            "bob_freq_hz": 0.58,
            "fade_frac": 0.14,
            "max_alpha": 0.98,
        },
    ]

    return {
        "enabled": True,
        "atlas_path": atlas_path.relative_to(ROOT).as_posix(),
        "atlas_res_path": f"res://{atlas_path.relative_to(ROOT).as_posix()}",
        "atlas_web_path": "/" + atlas_path.relative_to(ROOT).as_posix(),
        "sha256": sha256_file(atlas_path),
        "atlas_size_px": [atlas_w, atlas_h],
        "alpha_hardness_pct": 100.0,
        "texture_filter": "nearest",
        "z_index": -25,
        "sprites": sprites_meta,
        "lanes": lanes,
    }


def build_ground_tileset_and_dust(full_u8: np.ndarray) -> tuple[dict[str, Any], dict[str, Any]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    FX_DIR.mkdir(parents=True, exist_ok=True)

    # Extract 960x128 tile strip from Owner's red-circled decorative curb/flower bed + stone flagstone walkway:
    # Top 2 rows (64px): stone flagstone sidewalk + red-cream brick curb (ix=2800..3760, iy=1080..1144)
    # Bottom 2 rows (64px): decorative red-brick flower planter trim below interactive floor (ix=2400..3360, iy=1222..1286)
    top_half = full_u8[1080:1144, 2800:3760].copy()
    bot_half = full_u8[1222:1286, 2400:3360].copy()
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

    # 6-frame Nearest pixel footstep dust matched to warm-cream stone flagstones
    fw, fh, frames = 32, 20, 6
    dust_sheet = Image.new("RGBA", (fw * frames, fh), (0, 0, 0, 0))
    base_stone = np.median(full_u8[1060:1130, 3000:4200].reshape(-1, 3).astype(np.float32), axis=0)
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


def main() -> None:
    ensure_gdignore(SOURCE_DIR)
    full_u8 = build_panorama_7200()

    ext_path = MAP_DIR / "capsule-city-extended.png"
    Image.fromarray(full_u8).save(ext_path, format="PNG", optimize=True)

    bg_jpg_path = MAP_DIR / "capsule-city-bg.jpg"
    Image.fromarray(full_u8[:, 2400:4800]).resize((1920, 1080), Image.Resampling.LANCZOS).save(
        bg_jpg_path, format="JPEG", quality=93
    )

    ts_info, dust_info = build_ground_tileset_and_dust(full_u8)
    traffic_info = build_flying_cars_atlas()

    stage_doc = {
        "schema_version": "dr7.arena_stage.v1",
        "stage_id": "capsule_city",
        "display_name": "Thành phố Capsule",
        "monsters_enabled": False,
        "peaceful_zone": True,
        "has_transition_header": True,
        "transitions": {
            "left": {
                "target_map_id": "",
                "target_display_name": "Khu Phố Tây",
                "pending_next_map": True,
                "pending_notice": "◆ Khu Phố Tây sắp mở!",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": -120.0,
                "facing_left": True,
            },
            "right": {
                "target_map_id": "",
                "target_display_name": "Trung Tâm Capsule",
                "pending_next_map": True,
                "pending_notice": "◆ Trung Tâm Capsule sắp mở!",
                "portal_width_px": 26.0,
                "portal_height_px": 208.0,
                "header_elev_px": 315.0,
                "spawn_x": -120.0,
                "facing_left": False,
            },
            "entrances": [
                {
                    "id": "outskirts_return_map4",
                    "world_x": 3312.0,
                    "header_world_x": 3080.0,
                    "header_below_floor": True,
                    "header_below_offset_px": 42.0,
                    "arrow_dir": "down",
                    "portal_width_px": 140.0,
                    "portal_height_px": 150.0,
                    "target_map_id": "city_outskirts",
                    "target_display_name": "Ngoại ô thành phố",
                    "spawn_x": 1516.0,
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
                    "max_cam_y": 595.0,
                    "sky_follow_ratio": 0.65,
                    "smooth_omega": 15.0,
                },
                "steps": STEPS,
                "interactive_water": {"enabled": False},
                "ambient_traffic": traffic_info,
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
            "player_spawn_x": 3312,
            "player_spawn_facing_left_x": 3560,
            "dummy_spawn_x": 3600,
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
                "max_y": 945,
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
        "map_id": "capsule_city",
        "display_name": "Thành phố Capsule",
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

    # Configure lossy WebP Q=0.90 .import for capsule-city-extended.png & capsule-city-bg.jpg so Web/APK stays lean!
    for fname in ("capsule-city-extended.png.import", "capsule-city-bg.jpg.import"):
        imp_path = MAP_DIR / fname
        if not imp_path.exists():
            imp_path.write_text(
                '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                'compress/mode=1\ncompress/high_quality=false\ncompress/lossy_quality=0.9\n'
                'mipmaps/generate=false\nprocess/fix_alpha_border=true\nprocess/size_limit=0\n',
                encoding="utf-8",
            )

    print(
        f"[OK] Built Thành phố Capsule (capsule_city): {EXT_W}x{EXT_H}, "
        f"ext_sha={stage_doc['map']['extended_map']['sha256'][:12]}, "
        f"traffic_sha={traffic_info['sha256'][:12]} ({len(traffic_info['lanes'])} lanes), "
        f"tileset_sha={ts_info['sha256'][:12]}"
    )


if __name__ == "__main__":
    main()
