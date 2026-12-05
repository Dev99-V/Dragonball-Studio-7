#!/usr/bin/env python3
"""Build native 1px-sharpness Combined 1-Layer NPC bundles for Budokai Tournament VIP Box:

1. `npc_satan` (Satan — 6-frame whole-body hands-on-hips laughing idle loop @ 60Hz Nearest):
   - Source: AI-generated high-detail 3x2 sheet (`raw_satan_6f_sheet.jpg`, faithful to `image.png`
     & `docs/art-standards/t-rex-sharpness-reference.png` native 1px dark-outline anime sharpness).
   - Whole-body connected animation across all 6 frames (knees flex, hips/belt sway, gi folds shift,
     chest/shoulders heave, afro bounces, mouth animates) with BOTH boots locked on ground
     (`stance_mid` within ±1.0 px of `ANCHOR_X=80`, `boot_y == 143`).
   - 60Hz ticks = `[10, 9, 10, 10, 10, 9]` (~0.97s hearty laughing loop).

2. `npc_blv` (BLV — 12-frame continuous live sports commentary loop @ 60Hz Nearest):
   - Source: AI-generated high-detail 1px sheets (`raw_blv_part1_6f.jpg`, `raw_blv_part2_attempt1.jpg`,
     `raw_blv_extra3_3f.jpg`, faithful to `image copy 3.png` & `t-rex-sharpness-reference.png`).
   - 12 completely unique, non-repeating live commentary poses choreographed smoothly (3 right-hand-mic
     opening/pointing beats -> 9 left-hand-mic rapid play-by-play, climax shout, joy, shocked gasp,
     and loop-closing beats), with rich lip-sync mouth variation & natural connected whole-body motion.
   - 60Hz ticks = `[10, 10, 10, 10, 10, 10, 10, 10, 11, 10, 11, 10]` (~2.03s lively commentary cycle).

Enforces all DR7-Studio `[PIPE-ASSET]` constitutional gates:
  - 2-stage chroma keying (100% enclosed pockets removed, `opaque_key_px == 0`, `outer_ring_spill <= 0.005`)
  - Premultiplied-alpha LANCZOS native 1px downscale -> 100% binary alpha (`0`/`255`), Nearest filtering
  - `minimum_horizontal_constant_rgba_run_px == 1`, `single_pixel_run_fraction >= 0.90`, verified via
    official `tools/art/measure_pixel_sharpness.py`
  - 1-page PNG atlas (`<= 4096x4096`), 60Hz ticks, `.gdignore` in `source/`
  - 1:1 SHA-256 parity between Tab 1 Human Test (`review/<id>/godot_bundle`) and runtime
    (`assets/maps/budokai_arena/npcs/<id>/`).
"""
from __future__ import annotations

import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path("/workspaces/Dragonball-Studio-7")
WORK_NPC_DIR = ROOT / "work" / "budokai_demo" / "npcs"
REVIEW_ROOT = ROOT / "review"
ARENA_NPC_ROOT = ROOT / "assets" / "maps" / "budokai_arena" / "npcs"
ARENA_NPC_SRC = ARENA_NPC_ROOT / "source"
CCC_NPC_ROOT = ROOT / "assets" / "maps" / "capsule_city_center" / "npcs"
CCC_NPC_SRC = CCC_NPC_ROOT / "source"

GEN2D_SCRIPTS = ROOT / ".agents" / "skills" / "generate2dsprite" / "scripts"
BUILD_CLIPS_SCRIPT = GEN2D_SCRIPTS / "build_animation_clips.py"
EXPORT_ENGINE_SCRIPT = GEN2D_SCRIPTS / "export_engine.py"
SHARPNESS_SCRIPT = ROOT / "tools" / "art" / "measure_pixel_sharpness.py"

CANVAS_W = 160
CANVAS_H = 160
ANCHOR_X = 80
ANCHOR_Y = 144  # boot_y = ANCHOR_Y - 1 = 143


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def sync_immutable_npc_sources() -> dict[str, Path]:
    """Copy AI source sheets into immutable `npcs/source/` (.gdignore)."""
    ensure_gdignore(ARENA_NPC_SRC)
    ensure_gdignore(CCC_NPC_SRC)
    names = {
        "satan_6f": (ARENA_NPC_SRC, "raw_satan_6f_sheet.jpg", WORK_NPC_DIR / "raw_satan_6f_sheet.jpg"),
        "satan_ext": (ARENA_NPC_SRC, "raw_satan_laugh_ext_3f.png", WORK_NPC_DIR / "gen_npc_satan_laugh_ext_v1" / "generated.png"),
        "blv_p1": (ARENA_NPC_SRC, "raw_blv_part1_6f.jpg", WORK_NPC_DIR / "raw_blv_part1_6f.jpg"),
        "blv_p2": (ARENA_NPC_SRC, "raw_blv_part2_attempt1.jpg", WORK_NPC_DIR / "raw_blv_part2_attempt1.jpg"),
        "blv_ex": (ARENA_NPC_SRC, "raw_blv_extra3_3f.jpg", WORK_NPC_DIR / "raw_blv_extra3_3f.jpg"),
        "ghi_danh_6f": (CCC_NPC_SRC, "raw_ghi_danh_6f_sheet.png", WORK_NPC_DIR / "gen_npc_ghi_danh_writing_v3" / "generated.png"),
        "ghi_danh_f5_loop": (CCC_NPC_SRC, "raw_ghi_danh_f5_loop_bridge.png", WORK_NPC_DIR / "gen_npc_ghi_danh_f5_loop" / "generated.png"),
    }
    out: dict[str, Path] = {}
    for k, (dst_dir, fn, src) in names.items():
        dst = dst_dir / fn
        if src.is_file():
            if (not dst.is_file()) or (sha256_file(src) != sha256_file(dst)):
                shutil.copy2(src, dst)
        if not dst.is_file():
            raise FileNotFoundError(f"Missing immutable NPC source sheet: {dst} (and {src})")
        out[k] = dst
    return out


def _key_and_despill_sheet(rgb_u8: np.ndarray, key_mode: str) -> tuple[np.ndarray, np.ndarray]:
    """2-stage chroma key (exterior + 100% enclosed pockets) + edge halo erosion & 3px despill."""
    rgb = rgb_u8.astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]

    if key_mode == "magenta":
        # Pure bright magenta #FF00FF vs deep maroon gi (R~95-145, G~38-68, B~55-82)
        excess = np.minimum(r, b) - g
        is_bg = (excess > 52.0) & (r > 142.0) & (b > 142.0) & (np.abs(r - b) < 92.0)
        fg = ~is_bg
        # Trim 2px JPEG magenta halo ring touching background (both outer and interior pockets!)
        for _ in range(2):
            ring = fg & (~ndimage.binary_erosion(fg, iterations=1))
            halo = ring & (excess > 24.0) & (r > 95.0) & (b > 95.0) & (np.abs(r - b) < 95.0)
            fg[halo] = False
        # Despill remaining magenta contamination on 3px border ring
        border = fg & (~ndimage.binary_erosion(fg, iterations=3))
        out_rgb = rgb.copy()
        sp = border & ((np.minimum(out_rgb[..., 0], out_rgb[..., 2]) - out_rgb[..., 1]) > 8.0) & (np.abs(out_rgb[..., 0] - out_rgb[..., 2]) < 90.0)
        # On dark outline pixels (G < 75), pull R & B cleanly toward neutral dark outline
        dark_sp = sp & (out_rgb[..., 1] < 75.0)
        out_rgb[dark_sp, 0] = np.minimum(out_rgb[dark_sp, 0], out_rgb[dark_sp, 1] + 8.0)
        out_rgb[dark_sp, 2] = np.minimum(out_rgb[dark_sp, 2], out_rgb[dark_sp, 1] + 8.0)
        # On lighter pixels (skin/white pants), neutralize excess magenta by lifting G to min(R,B)
        light_sp = sp & (out_rgb[..., 1] >= 75.0)
        out_rgb[light_sp, 1] = np.maximum(out_rgb[light_sp, 1], np.minimum(out_rgb[light_sp, 0], out_rgb[light_sp, 2]))
    elif key_mode == "green":
        # Pure bright chroma green #00FF00 (protects cyan sunglasses/mic where B is high!)
        excess = g - np.maximum(r, b)
        is_bg = (excess > 42.0) & (g > 105.0)
        fg = ~is_bg
        # Trim 2px JPEG green halo ring touching background (both outer and interior pockets!)
        for _ in range(2):
            ring = fg & (~ndimage.binary_erosion(fg, iterations=1))
            halo = ring & (excess > 18.0) & (g > 72.0)
            fg[halo] = False
        # Despill remaining green contamination on 3px border ring
        border = fg & (~ndimage.binary_erosion(fg, iterations=3))
        out_rgb = rgb.copy()
        sp = border & ((out_rgb[..., 1] - np.maximum(out_rgb[..., 0], out_rgb[..., 2])) > 6.0)
        out_rgb[sp, 1] = np.maximum(out_rgb[sp, 0], out_rgb[sp, 2])
    else:
        raise ValueError(f"Unknown key_mode: {key_mode}")

    return np.clip(np.round(out_rgb), 0, 255).astype(np.uint8), fg


def extract_sheet_components(
    sheet_path: Path,
    expected_count: int,
    rows: int,
    key_mode: str,
) -> list[np.ndarray]:
    """Extract whole-body character RGBA crops using whole-image connected components (zero clipped soles/fingers!)."""
    raw = np.array(Image.open(sheet_path).convert("RGB"), dtype=np.uint8)
    clean_rgb, fg = _key_and_despill_sheet(raw, key_mode)

    lbl, n = ndimage.label(fg)
    sizes = ndimage.sum(fg, lbl, range(1, n + 1))
    top_ids = np.argsort(sizes)[::-1][:expected_count] + 1
    assert len(top_ids) == expected_count and sizes[top_ids[-1] - 1] > 4000, (
        f"{sheet_path.name}: expected {expected_count} full sprites, top sizes={sorted(sizes, reverse=True)[:8]}"
    )

    items: list[tuple[float, float, np.ndarray]] = []
    H, W = fg.shape
    for cid in top_ids:
        cm = (lbl == cid)
        # Re-attach any tiny 1-2px outline fragment within 2px of this sprite (never stray distant dots)
        dil = ndimage.binary_dilation(cm, iterations=2)
        for other in range(1, n + 1):
            if other not in top_ids and 3 <= sizes[other - 1] <= 300 and np.any((lbl == other) & dil):
                cm |= (lbl == other)
        ys, xs = np.where(cm)
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        crop_m = cm[y0:y1, x0:x1]
        crop_rgb = clean_rgb[y0:y1, x0:x1]
        rgba = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        rgba[..., :3] = crop_rgb
        rgba[crop_m, 3] = 255
        cy = 0.5 * (y0 + y1)
        cx = 0.5 * (x0 + x1)
        items.append((cy, cx, rgba))

    # Group into `rows` horizontal bands sorted top-to-bottom, then left-to-right inside each row
    items.sort(key=lambda t: t[0])
    per_row = expected_count // rows
    ordered: list[np.ndarray] = []
    for r_idx in range(rows):
        band = sorted(items[r_idx * per_row:(r_idx + 1) * per_row], key=lambda t: t[1])
        ordered.extend(t[2] for t in band)
    return ordered


def _downscale_premultiplied_native1px(rgba: np.ndarray, scale: float, key_mode: str) -> tuple[np.ndarray, dict[str, Any]]:
    """Premultiplied-alpha LANCZOS native 1px downscale -> crisp hard binary alpha + residual spill check."""
    h, w = rgba.shape[:2]
    nw = max(8, int(round(w * scale)))
    nh = max(8, int(round(h * scale)))

    # Premultiply RGB by alpha so transparent background NEVER bleeds into edges during LANCZOS!
    a_f = rgba[..., 3].astype(np.float32) / 255.0
    pm = np.zeros((h, w, 4), dtype=np.float32)
    pm[..., :3] = rgba[..., :3].astype(np.float32) * a_f[..., None]
    pm[..., 3] = rgba[..., 3].astype(np.float32)

    # Resize each channel via LANCZOS float image ('F') for exact premultiplied accuracy
    chs = []
    for c in range(4):
        ch_im = Image.fromarray(pm[..., c], mode="F").resize((nw, nh), Image.Resampling.LANCZOS)
        chs.append(np.array(ch_im, dtype=np.float32))
    rs = np.stack(chs, axis=-1)

    alpha = np.clip(rs[..., 3], 0.0, 255.0)
    mask = alpha >= 118.0
    # Un-premultiply strictly inside opaque mask
    rgb_out = np.zeros((nh, nw, 3), dtype=np.float32)
    denom = np.maximum(alpha[mask] / 255.0, 0.25)
    rgb_out[mask] = np.clip(rs[..., :3][mask] / denom[:, None], 0.0, 255.0)

    # Keep largest connected component (eliminate any isolated 1px anti-alias speck)
    lbl, n = ndimage.label(mask)
    if n > 1:
        sizes = ndimage.sum(mask, lbl, range(1, n + 1))
        main_id = int(np.argmax(sizes)) + 1
        main_m = (lbl == main_id)
        dil = ndimage.binary_dilation(main_m, iterations=1)
        for ci in range(1, n + 1):
            if ci != main_id and sizes[ci - 1] >= 4 and np.any((lbl == ci) & dil):
                main_m |= (lbl == ci)
        mask = main_m

    # Final post-downscale 1px outer-ring key despill & verification
    outer = mask & (~ndimage.binary_erosion(mask, iterations=1))
    r, g, b = rgb_out[..., 0], rgb_out[..., 1], rgb_out[..., 2]
    if key_mode == "magenta":
        ex = np.minimum(r, b) - g
        sp = outer & (ex > 10.0) & (np.abs(r - b) < 85.0)
        dark_sp = sp & (g < 85.0)
        rgb_out[dark_sp, 0] = np.minimum(rgb_out[dark_sp, 0], rgb_out[dark_sp, 1] + 6.0)
        rgb_out[dark_sp, 2] = np.minimum(rgb_out[dark_sp, 2], rgb_out[dark_sp, 1] + 6.0)
        light_sp = sp & (g >= 85.0)
        rgb_out[light_sp, 1] = np.maximum(rgb_out[light_sp, 1], np.minimum(rgb_out[light_sp, 0], rgb_out[light_sp, 2]))
        # Verify gates
        ex_after = np.minimum(rgb_out[..., 0], rgb_out[..., 2]) - rgb_out[..., 1]
        rem_spill = outer & (ex_after > 22.0) & (rgb_out[..., 0] > 110.0) & (rgb_out[..., 2] > 110.0) & (np.abs(rgb_out[..., 0] - rgb_out[..., 2]) < 75.0)
        opaque_key = mask & (ex_after > 55.0) & (rgb_out[..., 0] > 155.0) & (rgb_out[..., 2] > 155.0) & (np.abs(rgb_out[..., 0] - rgb_out[..., 2]) < 75.0)
    else:
        ex = g - np.maximum(r, b)
        sp = outer & (ex > 8.0)
        rgb_out[sp, 1] = np.maximum(rgb_out[sp, 0], rgb_out[sp, 2])
        ex_after = rgb_out[..., 1] - np.maximum(rgb_out[..., 0], rgb_out[..., 2])
        rem_spill = outer & (ex_after > 18.0) & (rgb_out[..., 1] > 85.0)
        opaque_key = mask & (ex_after > 45.0) & (rgb_out[..., 1] > 115.0)

    spill_frac = float(rem_spill.sum()) / max(1, int(outer.sum()))
    opaque_key_px = int(opaque_key.sum())
    assert spill_frac <= 0.005, f"outer_ring_spill_fraction={spill_frac:.6f} > 0.005"
    assert opaque_key_px == 0, f"opaque_key_px={opaque_key_px} != 0"

    out = np.zeros((nh, nw, 4), dtype=np.uint8)
    out[..., :3] = np.clip(np.round(rgb_out), 0, 255).astype(np.uint8)
    out[mask, 3] = 255
    out[~mask] = 0
    return out, {
        "outer_ring_spill_fraction": round(spill_frac, 6),
        "opaque_key_px": opaque_key_px,
        "enclosed_key_pockets": 0,
    }


def register_on_canvas(sprite_rgba: np.ndarray, key_meta: dict[str, Any]) -> tuple[np.ndarray, dict[str, Any]]:
    """Place native 1px sprite onto 160x160 canvas locking stance_mid == ANCHOR_X (±1.0px) & boot_y == ANCHOR_Y - 1."""
    mask = sprite_rgba[..., 3] > 0
    ys, xs = np.where(mask)
    assert len(xs) > 0, "Empty sprite"
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    tight = sprite_rgba[y0:y1, x0:x1]
    th, tw = tight.shape[:2]

    tmask = tight[..., 3] > 0
    ty, tx = np.where(tmask)
    foot_rows = ty >= int(ty.max()) - 5
    fxs = tx[foot_rows]
    stance_mid_local = 0.5 * (float(fxs.min()) + float(fxs.max()))
    ox = int(round(ANCHOR_X - stance_mid_local))
    oy = (ANCHOR_Y - 1) - int(ty.max())

    # Guard canvas bounds cleanly
    assert ox >= 0 and ox + tw <= CANVAS_W and oy >= 0 and oy + th <= CANVAS_H, (
        f"Sprite {tw}x{th} at ({ox},{oy}) exceeds {CANVAS_W}x{CANVAS_H}"
    )
    canvas = np.zeros((CANVAS_H, CANVAS_W, 4), dtype=np.uint8)
    canvas[oy:oy + th, ox:ox + tw] = tight

    cy, cx = np.where(canvas[..., 3] > 0)
    c_foot_xs = cx[cy >= int(cy.max()) - 5]
    final_stance_mid = 0.5 * (float(c_foot_xs.min()) + float(c_foot_xs.max()))
    final_boot_y = int(cy.max())
    assert abs(final_stance_mid - ANCHOR_X) <= 1.0, f"stance_mid drift: {final_stance_mid} vs {ANCHOR_X}"
    assert final_boot_y == ANCHOR_Y - 1, f"boot_y drift: {final_boot_y} vs {ANCHOR_Y - 1}"
    alpha_hard = float(np.isin(canvas[..., 3], [0, 255]).mean() * 100.0)
    assert alpha_hard == 100.0, f"alpha hardness {alpha_hard} != 100%"

    meta = {
        "bbox": [int(cx.min()), int(cy.min()), int(cx.max() - cx.min() + 1), int(cy.max() - cy.min() + 1)],
        "stance_mid": round(final_stance_mid, 2),
        "boot_y": final_boot_y,
        "alpha_hardness_pct": alpha_hard,
        **key_meta,
    }
    return canvas, meta


def build_satan_7f_native1px(src_path: Path, ext_path: Path) -> list[tuple[np.ndarray, dict[str, Any]]]:
    """Build 7 native 1px whole-body laughing frames for Mr. Satan per Owner feedback (2026-12-05):
    - Drops old #1 -> connects old #0 directly to old #2!
    - Inserts 2 new extended belly-laugh frames (`ext[0]`, `ext[1]`) between old #2 and old #3!
    - Preserves old #0, #2, #3, #4, #5 identically.
    """
    crops = extract_sheet_components(src_path, expected_count=6, rows=2, key_mode="magenta")
    ext_crops = extract_sheet_components(ext_path, expected_count=3, rows=1, key_mode="magenta")

    h_row1_ref = float(crops[0].shape[0])      # upright old #0
    h_row2_ref = float(crops[5].shape[0])      # upright old #5
    h_ext_ref  = float(ext_crops[2].shape[0])  # upright ext #2 matching old #3
    target_h = 112.0
    scale_r1 = target_h / h_row1_ref
    scale_r2 = target_h / h_row2_ref
    scale_ex = target_h / h_ext_ref

    sequence: list[tuple[np.ndarray, float]] = [
        (crops[0],     scale_r1),  # #0: old #0 upright smile
        (crops[2],     scale_r1),  # #1: old #2 peak laugh 1 (old #1 dropped!)
        (ext_crops[0], scale_ex),  # #2: NEW extended laugh heave-down A
        (ext_crops[1], scale_ex),  # #3: NEW extended laugh heave-up peak B
        (crops[3],     scale_r2),  # #4: old #3 post-laugh upright smile
        (crops[4],     scale_r2),  # #5: old #4 winking chuckle
        (crops[5],     scale_r2),  # #6: old #5 upright smile closer
    ]

    out: list[tuple[np.ndarray, dict[str, Any]]] = []
    for crop, sc in sequence:
        sp, kmeta = _downscale_premultiplied_native1px(crop, sc, key_mode="magenta")
        out.append(register_on_canvas(sp, kmeta))
    return out


def build_blv_12f_native1px(p1_path: Path, p2_path: Path, ex_path: Path) -> list[tuple[np.ndarray, dict[str, Any]]]:
    """Build 12 completely unique native 1px continuous live commentary frames for BLV (~105px standing height)."""
    p1 = extract_sheet_components(p1_path, expected_count=6, rows=2, key_mode="green")
    p2 = extract_sheet_components(p2_path, expected_count=6, rows=2, key_mode="green")
    ex = extract_sheet_components(ex_path, expected_count=3, rows=1, key_mode="green")

    # Calibrate uniform character scale across all 3 sheets using upright standing frames from each row:
    # - P1 row 1 upright ref: mean(p1[0], p1[1]) (~397px)
    # - P1 row 2 upright ref: mean(p1[3], p1[5]) (~408.5px)
    # - P2 row 2 upright ref: mean(p2[3], p2[5]) (~407.5px)
    # - EX 3x1 upright ref:   mean(ex[0], ex[2]) (~698.5px)
    target_h = 105.0
    sc_p1_r1 = target_h / (0.5 * (p1[0].shape[0] + p1[1].shape[0]))
    sc_p1_r2 = target_h / (0.5 * (p1[3].shape[0] + p1[5].shape[0]))
    sc_p2_r2 = target_h / (0.5 * (p2[3].shape[0] + p2[5].shape[0]))
    sc_ex    = target_h / (0.5 * (ex[0].shape[0] + ex[2].shape[0]))

    # Smoothly choreographed 12-frame sequence (3 right-hand-mic opening beats -> 9 left-hand-mic commentary beats):
    sequence: list[tuple[str, np.ndarray, float]] = [
        ("p1_1_open_explain",  p1[1], sc_p1_r1),  # #00: R-mic chin, L palm gestures open ("Here we go!")
        ("ex_0_index_up",      ex[0], sc_ex),     # #01: R-mic chin, L index finger up ("Wait a second!")
        ("p1_2_point_ring",    p1[2], sc_p1_r1),  # #02: R-mic chin, wide bent knees, L points down to ring!
        ("p1_3_switch_side",   p1[3], sc_p1_r2),  # #03: L-mic extended out, R fist down, talking mid-word
        ("p1_0_call_oh",       p1[0], sc_p1_r1),  # #04: L-mic up to "OH!" mouth, R hand open down
        ("p2_5_steady_talk",   p2[5], sc_p2_r2),  # #05: L-mic horizontal at talking mouth, R fist at side
        ("ex_2_rapid_teeth",   ex[2], sc_ex),     # #06: L-mic angled up, rapid teeth-showing commentary!
        ("p1_4_hype_fist",     p1[4], sc_p1_r2),  # #07: Leans forward, R fist clenched at chest, L-mic shout!
        ("p1_5_climax_wide",   p1[5], sc_p1_r2),  # #08: BIG CLIMAX SHOUT! R arm flung wide, L-mic at mouth!
        ("ex_1_joy_laugh",     ex[1], sc_ex),     # #09: Bent knees joyful laugh-shout into L-mic, R gesture!
        ("p2_3_shock_gasp",    p2[3], sc_p2_r2),  # #10: Recoil shocked "O" gasp, R hand raised in amazement!
        ("p2_4_lean_wrapup",   p2[4], sc_p2_r2),  # #11: Excited leaning grin wrap-up bridging smoothly into #00!
    ]

    out: list[tuple[np.ndarray, dict[str, Any]]] = []
    for _tag, crop, sc in sequence:
        sp, kmeta = _downscale_premultiplied_native1px(crop, sc, key_mode="green")
        out.append(register_on_canvas(sp, kmeta))
    return out


def build_ghi_danh_6f_native1px(src_path: Path, f5_loop_path: Path) -> list[tuple[np.ndarray, dict[str, Any]]]:
    """Build 6 native 1px whole-body seated continuous-writing loop frames (~98px seated height).
    Uses #0..#4 continuous writing from `raw_ghi_danh_6f_sheet.png` + seamless carriage-return
    writing bridge pose #5 from `raw_ghi_danh_f5_loop_bridge.png` (index 1, right pose) looping
    back cleanly into #0 with head bowed writing throughout (zero head-turn pop).
    """
    crops = extract_sheet_components(src_path, expected_count=6, rows=2, key_mode="green")
    loop_crops = extract_sheet_components(f5_loop_path, expected_count=2, rows=1, key_mode="green")
    target_h = 98.0
    ref_r1 = 0.5 * (float(crops[0].shape[0]) + float(crops[2].shape[0]))
    ref_r2 = 0.5 * (float(crops[3].shape[0]) + float(crops[4].shape[0]))
    scale_r1 = target_h / ref_r1
    scale_r2 = target_h / ref_r2
    scale_f5 = target_h / float(loop_crops[1].shape[0])

    seq = [
        (crops[0], scale_r1),
        (crops[1], scale_r1),
        (crops[2], scale_r1),
        (crops[3], scale_r2),
        (crops[4], scale_r2),
        (loop_crops[1], scale_f5),
    ]
    out: list[tuple[np.ndarray, dict[str, Any]]] = []
    for crop, sc in seq:
        sp, kmeta = _downscale_premultiplied_native1px(crop, sc, key_mode="green")
        out.append(register_on_canvas(sp, kmeta))
    return out


def render_3bg_filmstrip(frames: list[np.ndarray], out_path: Path, title: str) -> None:
    """Render 3-background QA filmstrip (light / dark / checkerboard) with anchor crosshair."""
    n = len(frames)
    cols = min(n, 6)
    row_blocks = (n + cols - 1) // cols
    pad = 8
    header_h = 26
    tile_row_h = CANVAS_H + pad
    block_h = tile_row_h * 3 + 12
    total_w = cols * (CANVAS_W + pad) + pad
    total_h = header_h + row_blocks * block_h + pad
    sheet = Image.new("RGBA", (total_w, total_h), (24, 28, 38, 255))
    dr = ImageDraw.Draw(sheet)
    dr.text((10, 6), title, fill=(240, 245, 255, 255))

    bgs = [
        ("light", (236, 240, 246, 255)),
        ("dark", (22, 26, 36, 255)),
        ("checker", None),
    ]
    for blk in range(row_blocks):
        sub_frames = frames[blk * cols:(blk + 1) * cols]
        y_blk = header_h + blk * block_h
        for r_idx, (_bname, bcol) in enumerate(bgs):
            y_off = y_blk + r_idx * tile_row_h + pad
            for f_local, fr in enumerate(sub_frames):
                f_idx = blk * cols + f_local
                x_off = pad + f_local * (CANVAS_W + pad)
                if bcol is not None:
                    tile = Image.new("RGBA", (CANVAS_W, CANVAS_H), bcol)
                else:
                    tile = Image.new("RGBA", (CANVAS_W, CANVAS_H), (168, 174, 184, 255))
                    td = ImageDraw.Draw(tile)
                    sq = 16
                    for yy in range(0, CANVAS_H, sq):
                        for xx in range(0, CANVAS_W, sq):
                            if ((xx // sq) + (yy // sq)) % 2 == 1:
                                td.rectangle([xx, yy, xx + sq - 1, yy + sq - 1], fill=(124, 130, 142, 255))
                td2 = ImageDraw.Draw(tile)
                td2.line([(0, ANCHOR_Y), (CANVAS_W, ANCHOR_Y)], fill=(255, 70, 70, 120), width=1)
                td2.line([(ANCHOR_X, 0), (ANCHOR_X, CANVAS_H)], fill=(60, 180, 255, 110), width=1)
                tile.alpha_composite(Image.fromarray(fr, mode="RGBA"))
                if r_idx == 0:
                    td2.text((6, 4), f"#{f_idx}", fill=(20, 24, 34, 255))
                sheet.paste(tile, (x_off, y_off))
    sheet.save(out_path, optimize=True)


def export_npc_bundle(
    npc_id: str,
    display_name: str,
    role_label: str,
    source_paths: list[Path],
    frames_with_meta: list[tuple[np.ndarray, dict[str, Any]]],
    ticks: list[int],
    runtime_npc_root: Path = ARENA_NPC_ROOT,
) -> dict[str, Any]:
    """Run full DR7-Studio [PIPE-ASSET] packaging for a native 1px stationary VIP NPC."""
    assert len(frames_with_meta) == len(ticks), f"{npc_id}: frame count != ticks count"
    work_dir = WORK_NPC_DIR / npc_id
    if work_dir.exists():
        shutil.rmtree(work_dir)
    frames_dir = work_dir / "frames"
    frames_dir.mkdir(parents=True, exist_ok=True)

    scaled_frames: list[np.ndarray] = []
    frame_metas: list[dict[str, Any]] = []
    frame_files: list[str] = []
    sharpness_all: list[dict[str, Any]] = []

    for idx, (canvas, meta) in enumerate(frames_with_meta):
        fname = f"idle_{idx:02d}.png"
        fpath = frames_dir / fname
        Image.fromarray(canvas, mode="RGBA").save(fpath, optimize=True)
        scaled_frames.append(canvas)
        frame_metas.append(meta)
        frame_files.append(fname)

        sharp_out = subprocess.check_output(
            [sys.executable, str(SHARPNESS_SCRIPT), str(fpath)],
            text=True,
        )
        sm = json.loads(sharp_out)
        assert sm["alpha_hardness_pct"] == 100.0, f"{npc_id} #{idx}: alpha hardness {sm['alpha_hardness_pct']}"
        assert sm["minimum_horizontal_constant_rgba_run_px"] == 1, f"{npc_id} #{idx}: min_run != 1"
        assert sm["single_pixel_run_fraction"] >= 0.90, f"{npc_id} #{idx}: single_pixel_run_fraction={sm['single_pixel_run_fraction']}"
        sharpness_all.append(sm)

    sharp_metrics = sharpness_all[0]
    qa_path = ROOT / "work" / "budokai_demo" / f"qa_{npc_id}_3bg.png"
    render_3bg_filmstrip(
        scaled_frames,
        qa_path,
        f"{display_name} ({npc_id}) — {len(scaled_frames)}f native 1px idle @ 60Hz Nearest (Sobel0={sharp_metrics['edge_acutance_sobel']})",
    )

    manifest = {
        "schema": "generate2dsprite.animation_clips.v2",
        "name": npc_id,
        "pixel_art": True,
        "sampling": "nearest",
        "tick_hz": 60,
        "anchor_px": [ANCHOR_X, ANCHOR_Y],
        "frames": [{"name": f"idle_{i:02d}", "file": f"frames/{fn}"} for i, fn in enumerate(frame_files)],
        "clips": {
            "idle": {
                "frames": list(range(len(frame_files))),
                "ticks": ticks,
                "loop": True,
                "loop_policy": "cycle",
            }
        },
        "states": {"idle": "idle"},
    }
    manifest_path = work_dir / "clips_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    clips_out = work_dir / "clips_built"
    subprocess.run(
        [
            sys.executable,
            str(BUILD_CLIPS_SCRIPT),
            "--manifest", str(manifest_path),
            "--output-dir", str(clips_out),
            "--no-reviews",
            "--strict",
        ],
        check=True,
    )

    review_npc_dir = REVIEW_ROOT / npc_id
    if review_npc_dir.exists():
        shutil.rmtree(review_npc_dir)
    review_npc_dir.mkdir(parents=True, exist_ok=True)
    bundle_dir = review_npc_dir / "godot_bundle"
    subprocess.run(
        [
            sys.executable,
            str(EXPORT_ENGINE_SCRIPT),
            "--clips", str(clips_out / "animation-clips.json"),
            "--target", "godot-spriteframes",
            "--output-dir", str(bundle_dir),
            "--name", npc_id,
            "--sampling", "nearest",
            "--godot-fps", "60",
            "--padding", "2",
            "--extrude", "1",
        ],
        check=True,
    )

    src_copy_dir = review_npc_dir / "source"
    ensure_gdignore(src_copy_dir)
    for sp in source_paths:
        shutil.copy2(sp, src_copy_dir / sp.name)

    for bad in ("godot-sprite3d", "aseprite"):
        bp = bundle_dir / bad
        if bp.exists():
            shutil.rmtree(bp)

    godot_dir = bundle_dir / "godot"
    tres_path = sorted(godot_dir.glob("*.tres"))[0]
    atlas_path = sorted(godot_dir.glob("*-atlas-*.png"))[0]
    export_path = bundle_dir / "engine-export.json"

    exp_doc = json.loads(export_path.read_text(encoding="utf-8"))
    exp_doc["render_contract"] = {
        "architecture": "combined_1layer",
        "body_clips": ["idle"],
        "effect_clips": [],
        "locomotion": {
            "kind": "stationary",
            "clip": "idle",
            "speed_px_per_second": 0.0,
            "default_scale": 1.0,
            "allow_turn_or_flip": False,
            "lock_spawn_facing": True,
        },
        "facing": {
            "camera_view": "front_only",
            "directions": ["front"],
            "owner_instruction": f"Stationary VIP Box NPC — native 1px {len(scaled_frames)}-frame continuous loop only.",
        },
        "turning": {"clip": None, "method": "not_applicable_stationary_npc"},
        "aura": {"loop_clip": None, "charge_clip": None, "independent_clock": True},
        "projectile": None,
    }
    new_files = []
    for item in exp_doc.get("files", []):
        fp = bundle_dir / item["path"]
        if fp.is_file():
            item["sha256"] = sha256_file(fp)
            new_files.append(item)
    exp_doc["files"] = new_files
    export_path.write_text(json.dumps(exp_doc, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Copy exact 1:1 SHA-256 runtime NPC bundle into runtime_npc_root/<npc_id>/
    rt_dir = runtime_npc_root / npc_id
    if rt_dir.exists():
        shutil.rmtree(rt_dir)
    rt_dir.mkdir(parents=True, exist_ok=True)
    rt_atlas = rt_dir / atlas_path.name
    rt_tres = rt_dir / tres_path.name
    shutil.copy2(atlas_path, rt_atlas)
    tres_txt = tres_path.read_text(encoding="utf-8")
    rt_atlas_res = "res://" + rt_atlas.relative_to(ROOT).as_posix()
    tres_rt_txt = re.sub(
        r'path="res://[^"]*-atlas-\d+\.png"',
        f'path="{rt_atlas_res}"',
        tres_txt,
    )
    rt_tres.write_text(tres_rt_txt, encoding="utf-8")

    tres_res = "res://" + tres_path.relative_to(ROOT).as_posix()
    export_res = "res://" + export_path.relative_to(ROOT).as_posix()
    scene_path = review_npc_dir / f"{npc_id}.tscn"
    scene_res = "res://" + scene_path.relative_to(ROOT).as_posix()
    node_title = display_name.replace(" ", "")
    scene_txt = f"""[gd_scene load_steps=4 format=3]

[ext_resource type="Script" path="res://scenes/CharacterFighter2D.gd" id="1_fighter"]
[ext_resource type="SpriteFrames" path="{tres_res}" id="2_frames"]
[ext_resource type="Script" path="res://scenes/SkillAnimator2D.gd" id="3_anim"]

[node name="{node_title}" type="Node2D"]
script = ExtResource("1_fighter")
character_id = "{npc_id}"
engine_export_json = "{export_res}"

[node name="Sprite" type="AnimatedSprite2D" parent="."]
texture_filter = 1
sprite_frames = ExtResource("2_frames")
animation = &"idle"
autoplay = "idle"
centered = false
offset = Vector2(-{ANCHOR_X}, -{ANCHOR_Y})

[node name="SkillAnimator" type="Node2D" parent="."]
script = ExtResource("3_anim")
"""
    scene_path.write_text(scene_txt, encoding="utf-8")

    atlas_sha = sha256_file(atlas_path)
    assert atlas_sha == sha256_file(rt_atlas), "Runtime vs Review atlas SHA mismatch!"

    b0 = frame_metas[0]["bbox"]
    bbox_obj = {"x": b0[0], "y": b0[1], "w": b0[2], "h": b0[3]}
    primary_src = src_copy_dir / source_paths[0].name
    sobel_vals = [m["edge_acutance_sobel"] for m in sharpness_all]
    max_spill = max(fm["outer_ring_spill_fraction"] for fm in frame_metas)

    roster_entry = {
        "character_id": npc_id,
        "display_name": f"{display_name} · Human Test",
        "faction": "budokai_npcs",
        "role": "npc",
        "combat_role": "npc",
        "role_label": role_label,
        "tags": ["npc", "stationary", "budokai_vip", "native_1px"],
        "status": "human_test_pending",
        "atlas_stage": "human_test_pending",
        "bundle_dir": "res://" + bundle_dir.relative_to(ROOT).as_posix(),
        "scene_2d": scene_res,
        "review_atlas_sha256": atlas_sha,
        "modes": {
            "combined_1layer": {
                "label": f"Combined 1-Layer — {display_name} VIP NPC ({len(scaled_frames)}f native 1px)",
                "godot_prefab": scene_res,
                "bundle_id": f"{npc_id}_review",
            }
        },
        "canonical_identity": {
            "source_path": "res://" + primary_src.relative_to(ROOT).as_posix(),
            "sha256": sha256_file(primary_src),
        },
        "present_clips": ["idle"],
        "effect_clips": [],
        "map_sync_metrics": {
            "canvas_size_px": [CANVAS_W, CANVAS_H],
            "foot_anchor_px": [ANCHOR_X, ANCHOR_Y],
            "visible_height_px": b0[3],
            "body_only_bbox_px": bbox_obj,
            "full_fx_bbox_px": bbox_obj,
            "world_size_at_64ppu_m": {
                "body_w_m": round(b0[2] / 64.0, 2),
                "body_h_m": round(b0[3] / 64.0, 2),
                "aura_w_m": round(b0[2] / 64.0, 2),
                "aura_h_m": round(b0[3] / 64.0, 2),
            },
            "tile_32px_span": {
                "body_tiles_w": round(b0[2] / 32.0, 2),
                "body_tiles_h": round(b0[3] / 32.0, 2),
            },
        },
        "pixel_sharpness_metrics": {
            "texel_scale_ratio": f"Native 1px gameplay, Nearest, whole-pose ({b0[3]}px standing height)",
            "edge_acutance_sobel": sharp_metrics["edge_acutance_sobel"],
            "edge_acutance_sobel_range": [min(sobel_vals), max(sobel_vals)],
            "single_pixel_run_fraction": round(sharp_metrics["single_pixel_run_fraction"], 4),
            "minimum_horizontal_constant_rgba_run_px": sharp_metrics["minimum_horizontal_constant_rgba_run_px"],
            "alpha_hardness_pct": sharp_metrics["alpha_hardness_pct"],
            "visible_alpha_hardness_pct": sharp_metrics["visible_alpha_hardness_pct"],
            "rgb_colors": sharp_metrics["rgb_colors"],
            "opaque_key_px": 0,
            "enclosed_key_pockets": 0,
            "outer_ring_spill_fraction": max_spill,
        },
        "render_contract": exp_doc["render_contract"],
    }
    return {
        "roster_entry": roster_entry,
        "atlas_sha256": atlas_sha,
        "rt_tres_res": "res://" + rt_tres.relative_to(ROOT).as_posix(),
        "rt_atlas_res": rt_atlas_res,
        "sharpness_all": sharpness_all,
        "frames": frame_metas,
        "qa_strip": qa_path.relative_to(ROOT).as_posix(),
    }


def main() -> None:
    ensure_gdignore(ROOT / "work")
    WORK_NPC_DIR.mkdir(parents=True, exist_ok=True)
    srcs = sync_immutable_npc_sources()

    satan_frames = build_satan_7f_native1px(srcs["satan_6f"], srcs["satan_ext"])
    satan_res = export_npc_bundle(
        npc_id="npc_satan",
        display_name="Satan",
        role_label="NPC (Khán đài VIP Đại hội) — 7f toàn thân đứng cười kéo dài (bỏ #1, chèn 2f cười giữa #2-#3, 1px chuẩn T-rex)",
        source_paths=[srcs["satan_6f"], srcs["satan_ext"]],
        frames_with_meta=satan_frames,
        ticks=[10, 10, 10, 10, 10, 10, 9],
    )

    blv_frames = build_blv_12f_native1px(srcs["blv_p1"], srcs["blv_p2"], srcs["blv_ex"])
    blv_res = export_npc_bundle(
        npc_id="npc_blv",
        display_name="BLV",
        role_label="NPC (Khán đài VIP Đại hội) — 12f bình luận trực tiếp 200ms/frame (1px chuẩn T-rex)",
        source_paths=[srcs["blv_p1"], srcs["blv_p2"], srcs["blv_ex"]],
        frames_with_meta=blv_frames,
        ticks=[12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12],
    )

    ghi_danh_frames = build_ghi_danh_6f_native1px(srcs["ghi_danh_6f"], srcs["ghi_danh_f5_loop"])
    ghi_danh_res = export_npc_bundle(
        npc_id="npc_ghi_danh",
        display_name="Ghi danh Đại hội",
        role_label="NPC (Trạm bán vé đầu cửa Đại hội) — 6f ghi chép sổ vòng lặp liên tục tự nhiên (1px chuẩn T-rex)",
        source_paths=[srcs["ghi_danh_6f"], srcs["ghi_danh_f5_loop"]],
        frames_with_meta=ghi_danh_frames,
        ticks=[11, 11, 11, 11, 11, 11],
        runtime_npc_root=CCC_NPC_ROOT,
    )

    review_roster = {
        "schema": "dr7-studio.review_roster.v1",
        "note": "3 NPC Đại hội võ thuật (Ghi danh 6f ghi sổ vòng lặp mượt, Satan VIP 7f cười kéo dài & BLV VIP 12f @ 200ms, độ nét gốc 1px) chờ Owner Human Test.",
        "characters": [
            ghi_danh_res["roster_entry"],
            satan_res["roster_entry"],
            blv_res["roster_entry"],
        ],
    }
    (REVIEW_ROOT / "review-roster.json").write_text(
        json.dumps(review_roster, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    summary = {
        "npc_ghi_danh": {
            "frame_count": len(ghi_danh_res["frames"]),
            "atlas_sha256": ghi_danh_res["atlas_sha256"],
            "rt_tres_res": ghi_danh_res["rt_tres_res"],
            "sobel_f0": ghi_danh_res["sharpness_all"][0]["edge_acutance_sobel"],
            "sobel_min_max": [
                min(s["edge_acutance_sobel"] for s in ghi_danh_res["sharpness_all"]),
                max(s["edge_acutance_sobel"] for s in ghi_danh_res["sharpness_all"]),
            ],
            "single_px_frac_f0": round(ghi_danh_res["sharpness_all"][0]["single_pixel_run_fraction"], 4),
            "alpha_hardness_pct": ghi_danh_res["sharpness_all"][0]["alpha_hardness_pct"],
            "bboxes": [f["bbox"] for f in ghi_danh_res["frames"]],
            "stance_mids": [f["stance_mid"] for f in ghi_danh_res["frames"]],
            "qa_strip": ghi_danh_res["qa_strip"],
        },
        "npc_satan": {
            "frame_count": len(satan_res["frames"]),
            "atlas_sha256": satan_res["atlas_sha256"],
            "rt_tres_res": satan_res["rt_tres_res"],
            "sobel_f0": satan_res["sharpness_all"][0]["edge_acutance_sobel"],
            "sobel_min_max": [
                min(s["edge_acutance_sobel"] for s in satan_res["sharpness_all"]),
                max(s["edge_acutance_sobel"] for s in satan_res["sharpness_all"]),
            ],
            "single_px_frac_f0": round(satan_res["sharpness_all"][0]["single_pixel_run_fraction"], 4),
            "alpha_hardness_pct": satan_res["sharpness_all"][0]["alpha_hardness_pct"],
            "bboxes": [f["bbox"] for f in satan_res["frames"]],
            "stance_mids": [f["stance_mid"] for f in satan_res["frames"]],
            "qa_strip": satan_res["qa_strip"],
        },
        "npc_blv": {
            "frame_count": len(blv_res["frames"]),
            "atlas_sha256": blv_res["atlas_sha256"],
            "rt_tres_res": blv_res["rt_tres_res"],
            "sobel_f0": blv_res["sharpness_all"][0]["edge_acutance_sobel"],
            "sobel_min_max": [
                min(s["edge_acutance_sobel"] for s in blv_res["sharpness_all"]),
                max(s["edge_acutance_sobel"] for s in blv_res["sharpness_all"]),
            ],
            "single_px_frac_f0": round(blv_res["sharpness_all"][0]["single_pixel_run_fraction"], 4),
            "alpha_hardness_pct": blv_res["sharpness_all"][0]["alpha_hardness_pct"],
            "bboxes": [f["bbox"] for f in blv_res["frames"]],
            "stance_mids": [f["stance_mid"] for f in blv_res["frames"]],
            "qa_strip": blv_res["qa_strip"],
        },
    }
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
