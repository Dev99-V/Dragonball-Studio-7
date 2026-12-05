#!/usr/bin/env python3
"""Build DR7-Studio Canonical Concept UI Assets (`[PIPE-UI]`):

1. Parchment & Timber Table/UI Kit (`image copy 11.png` concept) -> `assets/ui/parchment_timber/`
2. 16 System & Function Icons (`image copy 12.png` concept)      -> `assets/ui/icons/system/`
3. Character & Shared Skill Icons (`image copy 13.png` concept)  -> `assets/ui/icons/skills/`

All raw AI source sheets generated via `local:codex-cli` (`0đ` API) are archived in
`assets/ui/source/` (with `.gdignore`) for reproducible rebuilds.
"""
from __future__ import annotations

import hashlib
import json
import shutil
from collections import deque
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path("/workspaces/Dragonball-Studio-7")
WORK_UI = ROOT / "work" / "ui_overhaul"
UI_ROOT = ROOT / "assets" / "ui"
UI_SRC = UI_ROOT / "source"
PARCHMENT_DIR = UI_ROOT / "parchment_timber"
SYS_ICON_DIR = UI_ROOT / "icons" / "system"
SKILL_ICON_DIR = UI_ROOT / "icons" / "skills"


def sha256_file(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def ensure_gdignore(d: Path) -> None:
    d.mkdir(parents=True, exist_ok=True)
    gi = d / ".gdignore"
    if not gi.exists():
        gi.write_text("", encoding="utf-8")


def sync_source(work_path: Path, dst_name: str) -> Path | None:
    ensure_gdignore(UI_SRC)
    dst = UI_SRC / dst_name
    if work_path.is_file():
        if (not dst.is_file()) or (sha256_file(work_path) != sha256_file(dst)):
            shutil.copy2(work_path, dst)
    return dst if dst.is_file() else None


def _flood_bg_dark(rgb: np.ndarray, tol: float = 16.0) -> np.ndarray:
    """Exterior flood-fill from image border matching dark studio background `#16100E`."""
    h, w, _ = rgb.shape
    # Sample 4 corners to get exact studio backdrop RGB
    corners = np.array([rgb[4, 4], rgb[4, w - 5], rgb[h - 5, 4], rgb[h - 5, w - 5]], dtype=np.float32)
    bg_ref = np.median(corners, axis=0)
    dist = np.linalg.norm(rgb.astype(np.float32) - bg_ref[None, None, :], axis=2)
    cand = dist <= tol

    # Seed from border pixels
    seed = np.zeros((h, w), dtype=bool)
    seed[0, :] = cand[0, :]
    seed[-1, :] = cand[-1, :]
    seed[:, 0] = cand[:, 0]
    seed[:, -1] = cand[:, -1]

    # Connected component propagation restricted to cand
    lbl, _ = ndimage.label(cand)
    border_labels = np.unique(lbl[seed])
    border_labels = border_labels[border_labels > 0]
    bg_mask = np.isin(lbl, border_labels)
    return bg_mask, bg_ref


def build_parchment_timber_kit(src_path: Path) -> dict[str, Any]:
    """Slice & key all 12 Parchment & Timber UI components (`image copy 11.png` concept)."""
    PARCHMENT_DIR.mkdir(parents=True, exist_ok=True)
    raw = np.array(Image.open(src_path).convert("RGB"), dtype=np.uint8)
    bg_mask, bg_ref = _flood_bg_dark(raw, tol=16.0)
    fg = ~bg_mask

    lbl, n = ndimage.label(fg)
    sizes = ndimage.sum(fg, lbl, range(1, n + 1))
    top_ids = np.argsort(sizes)[::-1][:12] + 1
    assert len(top_ids) == 12 and sizes[top_ids[-1] - 1] > 5000, f"Expected 12 UI pieces, sizes={sorted(sizes, reverse=True)[:14]}"

    # Extract bounding boxes and sort into 3 rows: row1(3), row2(5), row3(4)
    comps: list[tuple[float, float, int, tuple[int, int, int, int]]] = []
    for cid in top_ids:
        ys, xs = np.where(lbl == cid)
        y0, y1 = int(ys.min()), int(ys.max()) + 1
        x0, x1 = int(xs.min()), int(xs.max()) + 1
        comps.append((0.5 * (y0 + y1), 0.5 * (x0 + x1), int(cid), (x0, y0, x1, y1)))

    # Sort by vertical center into 3 rows (3, 5, 4)
    comps.sort(key=lambda t: t[0])
    row1 = sorted(comps[0:3], key=lambda t: t[1])
    row2 = sorted(comps[3:8], key=lambda t: t[1])
    row3 = sorted(comps[8:12], key=lambda t: t[1])
    ordered = row1 + row2 + row3

    names = [
        ("panel_parchment", 640, False),
        ("panel_wood", 560, False),
        ("scroll_map", 720, False),
        ("btn_red", 360, False),
        ("btn_teal", 360, False),
        ("btn_gold", 360, False),
        ("btn_olive", 360, False),
        ("btn_close", 128, False),
        ("slot_cell", 256, False),
        ("wax_seal", 192, False),
        ("hex_badge", 224, True),  # punch interior dark hole!
        ("wood_frame", 320, False),
    ]

    manifest_items: dict[str, Any] = {}
    qa_tiles: list[tuple[str, Image.Image]] = []

    for (name, max_w, punch_center_hole), (_cy, _cx, cid, (x0, y0, x1, y1)) in zip(names, ordered):
        pad = 4
        H, W = fg.shape
        x0p, y0p = max(0, x0 - pad), max(0, y0 - pad)
        x1p, y1p = min(W, x1 + pad), min(H, y1 + pad)
        crop_rgb = raw[y0p:y1p, x0p:x1p].copy()
        crop_fg = (lbl[y0p:y1p, x0p:x1p] == cid)

        if punch_center_hole:
            # Punch central dark-backdrop interior of the hexagonal frame
            ch, cw = crop_fg.shape
            dist = np.linalg.norm(crop_rgb.astype(np.float32) - bg_ref[None, None, :], axis=2)
            # Inside hex is slightly lighter dark-brown (~38,24,18); check distance to center color
            center_col = crop_rgb[ch // 2, cw // 2].astype(np.float32)
            dist_c = np.linalg.norm(crop_rgb.astype(np.float32) - center_col[None, None, :], axis=2)
            hole_cand = dist_c < 22.0
            hlbl, _ = ndimage.label(hole_cand)
            c_id = hlbl[ch // 2, cw // 2]
            if c_id > 0:
                crop_fg[hlbl == c_id] = False

        # Smooth 1px outer edge antialias while keeping crisp interior 255 alpha
        alpha = np.where(crop_fg, 255, 0).astype(np.uint8)
        # Trim 1px very dark bg-bleed halo outside contour
        ring = crop_fg & (~ndimage.binary_erosion(crop_fg, iterations=1))
        ring_dist = np.linalg.norm(crop_rgb.astype(np.float32) - bg_ref[None, None, :], axis=2)
        alpha[ring & (ring_dist < 24.0)] = 0

        rgba = np.dstack([crop_rgb, alpha])
        # Tight crop to non-zero alpha
        ays, axs = np.where(alpha > 0)
        rgba = rgba[ays.min():ays.max() + 1, axs.min():axs.max() + 1]
        im = Image.fromarray(rgba, "RGBA")
        if im.width > max_w:
            nh = max(16, int(round(im.height * (max_w / float(im.width)))))
            im = im.resize((max_w, nh), Image.Resampling.LANCZOS)

        out_p = PARCHMENT_DIR / f"{name}.png"
        im.save(out_p, optimize=True)
        manifest_items[name] = {
            "path": "res://" + out_p.relative_to(ROOT).as_posix(),
            "size": [im.width, im.height],
            "sha256": sha256_file(out_p),
        }
        qa_tiles.append((name, im))

    manifest = {
        "schema": "dr7-studio.ui_kit.v1",
        "concept_id": "parchment_timber_adventure",
        "reference": "docs/art-standards/ui-table-parchment-reference.png",
        "palette": {
            "parchment_light": "#F2E2CC",
            "parchment_mid": "#DFC6A6",
            "parchment_shadow": "#C4A582",
            "wood_light": "#7D563C",
            "wood_mid": "#6B4A35",
            "wood_dark": "#4A3022",
            "ink_outline": "#332119",
            "slot_bg": "#4F382B",
            "coral_red": "#D6584D",
            "wax_crimson": "#C84D48",
            "teal": "#288A94",
            "honey_gold": "#F0AF2A",
            "olive_green": "#91A42B",
            "plum_purple": "#6F3787",
        },
        "assets": manifest_items,
    }
    (PARCHMENT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # QA contact sheet
    sheet = Image.new("RGBA", (1280, 780), (42, 34, 30, 255))
    dr = ImageDraw.Draw(sheet)
    dr.text((16, 10), "Parchment & Timber UI Kit (12 keyed PNGs — image copy 11.png concept)", fill=(245, 232, 210, 255))
    cols = 4
    cw, ch = 300, 220
    for idx, (nm, im) in enumerate(qa_tiles):
        r, c = divmod(idx, cols)
        x0 = 20 + c * (cw + 12)
        y0 = 44 + r * (ch + 16)
        dr.rectangle([x0, y0, x0 + cw, y0 + ch], fill=(64, 52, 46, 255), outline=(120, 96, 76, 255))
        scale = min((cw - 24) / max(1, im.width), (ch - 40) / max(1, im.height), 1.0)
        rim = im.resize((max(1, int(im.width * scale)), max(1, int(im.height * scale))), Image.Resampling.LANCZOS)
        sheet.alpha_composite(rim, (x0 + (cw - rim.width) // 2, y0 + 26 + (ch - 32 - rim.height) // 2))
        dr.text((x0 + 8, y0 + 6), f"{nm} ({im.width}x{im.height})", fill=(248, 224, 178, 255))
    qa_out = WORK_UI / "qa_parchment_timber_kit.png"
    sheet.save(qa_out, optimize=True)
    return {"count": len(manifest_items), "qa": qa_out.relative_to(ROOT).as_posix()}


def _key_magenta_icon(rgb_u8: np.ndarray) -> np.ndarray:
    """Clean 2-stage magenta chroma-key (exterior + 100% enclosed pockets) + 3px despill."""
    rgb = rgb_u8.astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    excess = np.minimum(r, b) - g
    is_bg = (excess > 45.0) & (r > 135.0) & (b > 135.0) & (np.abs(r - b) < 95.0)
    fg = ~is_bg

    # Keep only significant foreground components (kills any 1-2px magenta specks)
    # Also peel 2px magenta anti-aliased fringe ring on outer AND interior pocket boundaries
    for _ in range(2):
        ring = fg & (~ndimage.binary_erosion(fg, iterations=1))
        halo = ring & (excess > 18.0) & (r > 92.0) & (b > 92.0) & (np.abs(r - b) < 105.0)
        fg[halo] = False

    # Soft alpha on outermost 1px silhouette edge for smooth icon look (while interior stays 255)
    alpha = np.where(fg, 255.0, 0.0)
    border3 = fg & (~ndimage.binary_erosion(fg, iterations=3))
    out_rgb = rgb.copy()
    sp = border3 & ((np.minimum(out_rgb[..., 0], out_rgb[..., 2]) - out_rgb[..., 1]) > 6.0) & (np.abs(out_rgb[..., 0] - out_rgb[..., 2]) < 110.0)
    # Dark brown outline pixels: pull contaminated magenta down toward warm brown #4D3021
    dark_sp = sp & (out_rgb[..., 1] < 85.0)
    out_rgb[dark_sp, 2] = np.minimum(out_rgb[dark_sp, 2], out_rgb[dark_sp, 1] * 0.85 + 6.0)
    out_rgb[dark_sp, 0] = np.minimum(out_rgb[dark_sp, 0], out_rgb[dark_sp, 1] * 1.45 + 14.0)
    # Lighter pixels: raise G to kill purple cast
    light_sp = sp & (out_rgb[..., 1] >= 85.0)
    out_rgb[light_sp, 1] = np.maximum(out_rgb[light_sp, 1], np.minimum(out_rgb[light_sp, 0], out_rgb[light_sp, 2]))

    rgba = np.dstack([
        np.clip(np.round(out_rgb), 0, 255).astype(np.uint8),
        np.clip(np.round(alpha), 0, 255).astype(np.uint8),
    ])
    return rgba


def _extract_grid_cells(sheet_rgba: np.ndarray, cols: int, rows: int, out_size: int = 128, pad_frac: float = 0.07) -> list[Image.Image]:
    """Extract clean centered square icons from a uniform cols x rows grid."""
    H, W, _ = sheet_rgba.shape
    cw = W / float(cols)
    ch = H / float(rows)
    out_icons: list[Image.Image] = []
    for r in range(rows):
        for c in range(cols):
            x0 = int(round(c * cw))
            x1 = int(round((c + 1) * cw))
            y0 = int(round(r * ch))
            y1 = int(round((r + 1) * ch))
            cell = sheet_rgba[y0:y1, x0:x1]
            # Remove tiny stray dust specs inside cell
            a = cell[..., 3] > 12
            lbl, n = ndimage.label(a)
            if n > 0:
                szs = ndimage.sum(a, lbl, range(1, n + 1))
                keep = np.zeros_like(a)
                max_sz = float(np.max(szs))
                for idx_c, sz in enumerate(szs, start=1):
                    if sz >= max(24.0, max_sz * 0.004):
                        keep |= (lbl == idx_c)
                cell = cell.copy()
                cell[~keep, 3] = 0
            ys, xs = np.where(cell[..., 3] > 12)
            if len(ys) == 0:
                out_icons.append(Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0)))
                continue
            crop = cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            im = Image.fromarray(crop, "RGBA")
            usable = int(round(out_size * (1.0 - 2.0 * pad_frac)))
            sc = min(usable / float(im.width), usable / float(im.height))
            nw = max(1, int(round(im.width * sc)))
            nh = max(1, int(round(im.height * sc)))
            # Premultiplied Lanczos downscale avoids dark/colored border fringes!
            arr = np.array(im, dtype=np.float32)
            a_f = arr[..., 3:4] / 255.0
            pm = np.concatenate([arr[..., :3] * a_f, arr[..., 3:4]], axis=2)
            pm_im = Image.fromarray(np.clip(np.round(pm), 0, 255).astype(np.uint8), "RGBA")
            pm_rs = np.array(pm_im.resize((nw, nh), Image.Resampling.LANCZOS), dtype=np.float32)
            a_rs = pm_rs[..., 3:4] / 255.0
            rgb_rs = np.where(a_rs > 1e-4, pm_rs[..., :3] / np.maximum(a_rs, 1e-4), 0.0)
            out_rgba = np.concatenate([np.clip(np.round(rgb_rs), 0, 255), np.clip(np.round(pm_rs[..., 3:4]), 0, 255)], axis=2).astype(np.uint8)
            rim = Image.fromarray(out_rgba, "RGBA")
            sq = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
            sq.alpha_composite(rim, ((out_size - nw) // 2, (out_size - nh) // 2))
            out_icons.append(sq)
    return out_icons


def build_system_icons(src_a: Path, src_b: Path) -> dict[str, Any]:
    """Slice & key all 16 System Icons (`image copy 12.png` concept) -> 128x128 RGBA."""
    SYS_ICON_DIR.mkdir(parents=True, exist_ok=True)
    rgba_a = _key_magenta_icon(np.array(Image.open(src_a).convert("RGB"), dtype=np.uint8))
    rgba_b = _key_magenta_icon(np.array(Image.open(src_b).convert("RGB"), dtype=np.uint8))
    icons_a = _extract_grid_cells(rgba_a, cols=4, rows=2, out_size=128, pad_frac=0.06)
    icons_b = _extract_grid_cells(rgba_b, cols=4, rows=2, out_size=128, pad_frac=0.06)

    specs = [
        ("bag", "Balo"),
        ("char_info", "Thông tin nhân vật"),
        ("skills", "Kỹ năng"),
        ("events", "Sự Kiện"),
        ("checkin", "Điểm danh"),
        ("leaderboard", "BXH"),
        ("guild", "Bang hội"),
        ("settings", "Cài đặt"),
        ("shop", "Cửa hàng"),
        ("char_manage", "Quản lý nhân vật"),
        ("market", "Chợ"),
        ("auction", "Đấu giá"),
        ("collection", "Bộ sưu tập"),
        ("map", "Map"),
        ("debugging", "Debuging"),
        ("open_menu", "Open Menu"),
    ]
    all_imgs = icons_a + icons_b
    manifest_icons: dict[str, Any] = {}
    for (icon_id, label), im in zip(specs, all_imgs):
        out_p = SYS_ICON_DIR / f"{icon_id}.png"
        im.save(out_p, optimize=True)
        manifest_icons[icon_id] = {
            "label": label,
            "path": "res://" + out_p.relative_to(ROOT).as_posix(),
            "size": [128, 128],
            "sha256": sha256_file(out_p),
        }

    manifest = {
        "schema": "dr7-studio.system_icons.v1",
        "concept_id": "casual_adventure_34_painted_icon",
        "reference": "docs/art-standards/ui-system-icon-reference.png",
        "size_px": [128, 128],
        "icons": manifest_icons,
    }
    (SYS_ICON_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # QA sheet on Parchment & Dark backgrounds
    cols = 8
    sheet = Image.new("RGBA", (cols * 144 + 24, 2 * 172 * 2 + 44), (36, 28, 24, 255))
    dr = ImageDraw.Draw(sheet)
    dr.text((16, 10), "16 System Icons (128x128 RGBA — image copy 12.png concept) on Parchment & Dark", fill=(248, 232, 206, 255))
    for mode_idx, bg_col in enumerate([(238, 222, 198, 255), (42, 34, 30, 255)]):
        y_base = 38 + mode_idx * 344
        for idx, ((icon_id, _lbl), im) in enumerate(zip(specs, all_imgs)):
            r, c = divmod(idx, cols)
            x0 = 12 + c * 144
            y0 = y_base + r * 168
            dr.rectangle([x0, y0, x0 + 136, y0 + 160], fill=bg_col, outline=(105, 80, 62, 255))
            sheet.alpha_composite(im, (x0 + 4, y0 + 4))
            tcol = (51, 33, 25, 255) if mode_idx == 0 else (244, 232, 210, 255)
            dr.text((x0 + 8, y0 + 136), icon_id, fill=tcol)
    qa_out = WORK_UI / "qa_system_icons_16.png"
    sheet.save(qa_out, optimize=True)
    return {"count": len(manifest_icons), "qa": qa_out.relative_to(ROOT).as_posix()}


def _key_monochrome_skill_sheet(rgb_u8: np.ndarray) -> np.ndarray:
    """Convert pure monochrome white/gray-on-black skill sheet (`image copy 13.png`) into
    crisp transparent-background pure white/silver glyph RGBA (zero black halo!).
    """
    rgb = rgb_u8.astype(np.float32)
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    # Clean noise floor: anything below lum=16 becomes 0 alpha; lum >= 48 rapidly climbs for crisp ink edges
    alpha = np.clip((lum - 14.0) / 170.0, 0.0, 1.0)
    # Boost alpha curve slightly so crisp mid-grays stay solid & readable on dark circular discs
    alpha = np.power(alpha, 0.72)
    # Preserve gray-to-white tonal shading inside the glyph (range 168..255) so internal depth remains!
    shade = np.clip(152.0 + (lum / 255.0) * 103.0, 152.0, 255.0)
    rgba = np.zeros((rgb.shape[0], rgb.shape[1], 4), dtype=np.uint8)
    s_u8 = np.round(shade).astype(np.uint8)
    rgba[..., 0] = s_u8
    rgba[..., 1] = s_u8
    rgba[..., 2] = s_u8
    rgba[..., 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    return rgba


def build_skill_icons(src_goku: Path | None, src_tapion: Path | None, src_shared: Path | None) -> dict[str, Any]:
    """Slice & matte all character & shared monochrome skill glyphs (`image copy 13.png` concept)."""
    SKILL_ICON_DIR.mkdir(parents=True, exist_ok=True)
    jobs: list[tuple[Path, int, int, list[str]]] = []
    if src_goku is not None:
        jobs.append((src_goku, 4, 2, [
            "songoku_attack_light",
            "songoku_transform_ssj",
            "songoku_flurry_kick",
            "songoku_atomic_blast",
            "songoku_kamehameha",
            "songoku_genki",
            "songoku_barrier",
            "songoku_energy_recover",
        ]))
    if src_tapion is not None:
        jobs.append((src_tapion, 4, 2, [
            "tapion_attack_light",
            "tapion_kentaima",
            "tapion_mahasenko",
            "tapion_antamina",
            "tapion_bukadai",
            "tapion_barrier",
            "tapion_energy_recover",
            "tapion_teleport",
        ]))
    if src_shared is not None:
        jobs.append((src_shared, 5, 2, [
            "attack_light",
            "attack_heavy",
            "jump",
            "fly_toggle",
            "teleport",
            "power_up",
            "pickup_items",
            "talk",
            "cycle_target",
            "auto_battle",
        ]))

    manifest_skills: dict[str, Any] = {}
    qa_entries: list[tuple[str, Image.Image]] = []
    for spath, cols, rows, ids in jobs:
        rgba = _key_monochrome_skill_sheet(np.array(Image.open(spath).convert("RGB"), dtype=np.uint8))
        imgs = _extract_grid_cells(rgba, cols=cols, rows=rows, out_size=128, pad_frac=0.07)
        for sid, im in zip(ids, imgs):
            out_p = SKILL_ICON_DIR / f"{sid}.png"
            im.save(out_p, optimize=True)
            manifest_skills[sid] = {
                "path": "res://" + out_p.relative_to(ROOT).as_posix(),
                "size": [128, 128],
                "sha256": sha256_file(out_p),
            }
            qa_entries.append((sid, im))

    manifest = {
        "schema": "dr7-studio.skill_icons.v1",
        "concept_id": "monochrome_action_silhouette_glyph",
        "reference": "docs/art-standards/ui-skill-icon-reference.png",
        "size_px": [128, 128],
        "icons": manifest_skills,
    }
    (SKILL_ICON_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    qa_out = WORK_UI / "qa_skill_icons_all.png"
    if qa_entries:
        cols = 8
        rows = (len(qa_entries) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * 144 + 24, rows * 168 + 44), (14, 18, 26, 255))
        dr = ImageDraw.Draw(sheet)
        dr.text((16, 10), f"{len(qa_entries)} Monochrome Action Skill Icons (128x128 RGBA — image copy 13.png concept)", fill=(242, 246, 255, 255))
        for idx, (sid, im) in enumerate(qa_entries):
            r, c = divmod(idx, cols)
            x0 = 12 + c * 144
            y0 = 40 + r * 168
            # Dark frosted disc preview
            dr.ellipse([x0 + 6, y0 + 6, x0 + 130, y0 + 130], fill=(22, 28, 40, 215), outline=(228, 238, 248, 185), width=2)
            rim = im.resize((92, 92), Image.Resampling.LANCZOS)
            sheet.alpha_composite(rim, (x0 + 22, y0 + 22))
            dr.text((x0 + 4, y0 + 138), sid[:18], fill=(225, 235, 248, 255))
        sheet.save(qa_out, optimize=True)
    return {"count": len(manifest_skills), "qa": qa_out.relative_to(ROOT).as_posix()}


def main() -> None:
    WORK_UI.mkdir(parents=True, exist_ok=True)
    s_kit = sync_source(WORK_UI / "gen_parchment_timber_kit" / "generated.png", "raw_parchment_timber_kit.png")
    s_sys_a = sync_source(WORK_UI / "gen_system_icons_a" / "generated.png", "raw_system_icons_a.png")
    s_sys_b = sync_source(WORK_UI / "gen_system_icons_b" / "generated.png", "raw_system_icons_b.png")
    s_sk_goku = sync_source(WORK_UI / "gen_skill_icons_songoku" / "generated.png", "raw_skill_icons_songoku.png")
    s_sk_tap = sync_source(WORK_UI / "gen_skill_icons_tapion" / "generated.png", "raw_skill_icons_tapion.png")
    s_sk_shr = sync_source(WORK_UI / "gen_skill_icons_shared" / "generated.png", "raw_skill_icons_shared.png")

    summary: dict[str, Any] = {}
    if s_kit is not None:
        summary["parchment_timber"] = build_parchment_timber_kit(s_kit)
    if s_sys_a is not None and s_sys_b is not None:
        summary["system_icons"] = build_system_icons(s_sys_a, s_sys_b)
    if any(x is not None for x in [s_sk_goku, s_sk_tap, s_sk_shr]):
        summary["skill_icons"] = build_skill_icons(s_sk_goku, s_sk_tap, s_sk_shr)
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
