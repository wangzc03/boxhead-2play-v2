# @GeneratedBy:AI
"""Copy original v1 actor sprite sheets, portraits, and winner art, and apply surgical recoloring.
Strictly preserves 100% original dimensions, frame counts, anchors, outlines, skin tones, and weapons.
"""
from __future__ import annotations

import colorsys
import copy
import json
import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[1]
ASSETS_DIR = REPO_ROOT / "game" / "assets"
ACTORS_DIR = ASSETS_DIR / "actors"
PORTRAITS_DIR = ASSETS_DIR / "ui" / "portraits"
WINNERS_DIR = ASSETS_DIR / "ui" / "winners"
META_PATH = ACTORS_DIR / "actors_meta.json"


# @GeneratedBy:AI
def _recolor_swat_uniform(img: Image.Image, target_hue: float, sat_boost: float, val_mult: float, val_lift: float) -> Image.Image:
    """Surgically recolor only SWAT's navy-blue uniform & cap pixels (H in 195..275 deg).
    Skin (H ~20..45), white collar, grey boots, black outlines & guns stay 100% untouched.
    """
    out = img.copy().convert("RGBA")
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 10:
                continue
            hue, sat, val = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            h_deg = hue * 360.0
            # Navy-blue uniform & dark-blue shading pixels have B clearly > R and B >= G
            if (195.0 <= h_deg <= 278.0) and sat >= 0.22 and val >= 0.06 and (b > r + 4):
                # Preserve shading luminance contrast while lifting dark navy into vibrant tactical hue
                nv = min(0.95, val * val_mult + val_lift * (0.35 + 0.65 * val))
                ns = min(0.95, sat * sat_boost)
                nr, ng, nb = colorsys.hsv_to_rgb(target_hue, ns, nv)
                px[x, y] = (int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)), a)
    return out


# @GeneratedBy:AI
def _recolor_devil_to_green(img: Image.Image) -> Image.Image:
    """Surgically recolor Red Devil's red body into vibrant toxic/emerald green.
    Black horns, boots, outlines and shadows stay 100% untouched.
    """
    out = img.copy().convert("RGBA")
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 10:
                continue
            hue, sat, val = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            h_deg = hue * 360.0
            is_red = (h_deg <= 28.0 or h_deg >= 332.0) and sat >= 0.35 and val >= 0.08 and (r > g + 12)
            if is_red:
                # Subtle hue ramp: bright highlights lean lively lime (112 deg), shadows lean rich emerald (132 deg)
                gh_deg = 132.0 - 20.0 * val
                ns = min(0.96, sat * 0.98)
                nv = min(0.98, val * 1.08 + 0.03)
                nr, ng, nb = colorsys.hsv_to_rgb(gh_deg / 360.0, ns, nv)
                px[x, y] = (int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)), a)
    return out


# @GeneratedBy:AI
def _recolor_portrait_with_name(src_portrait: Path, dst_portrait: Path, recolor_fn, display_name: str) -> None:
    """Recolor original portrait card & cleanly replace the bottom-right character name plate."""
    im = Image.open(src_portrait).convert("RGBA")
    w, h = im.size
    # Recolor portrait pixels except the bottom-right white nameplate text area
    recolored = recolor_fn(im)
    # Restore crisp white nameplate background & draw matching bold black label
    draw = ImageDraw.Draw(recolored)
    # Inspect original swat.png portrait: nameplate text sits around x=0.52*w..0.95*w, y=0.80*h..0.96*h
    # Preserve the thin frame lines by erasing only inside the nameplate interior
    nx0 = int(w * 0.50)
    ny0 = int(h * 0.805)
    nx1 = int(w * 0.96)
    ny1 = int(h * 0.97)
    draw.rectangle([nx0, ny0, nx1, ny1], fill=(255, 255, 255, 255))

    # Load crisp bold system font matching original Calibri/Arial Bold style
    font = None
    for fname in ("calibrib.ttf", "arialbd.ttf", "segoeuib.ttf"):
        fpath = Path(r"C:\Windows\Fonts") / fname
        if fpath.exists():
            fsize = int(h * 0.145) if len(display_name) <= 5 else int(h * 0.118)
            font = ImageFont.truetype(str(fpath), fsize)
            break
    if font is None:
        font = ImageFont.load_default()

    bbox = draw.textbbox((0, 0), display_name, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = int(w * 0.93) - tw
    ty = ny0 + max(0, (ny1 - ny0 - th) // 2) - bbox[1]
    draw.text((tx, ty), display_name, fill=(10, 10, 10, 255), font=font)
    recolored.save(dst_portrait)


# @GeneratedBy:AI
def _clone_and_recolor_actor(src_id: str, dst_id: str, recolor_fn, meta_actors: dict) -> None:
    """Duplicate every PNG from src_id into dst_id, apply recolor_fn, and register metadata."""
    src_dir = ACTORS_DIR / src_id
    dst_dir = ACTORS_DIR / dst_id
    dst_dir.mkdir(parents=True, exist_ok=True)

    png_files = sorted(src_dir.glob("*.png"))
    if not png_files:
        raise FileNotFoundError(f"No PNG sheets in {src_dir}")

    for p in png_files:
        im = Image.open(p).convert("RGBA")
        out_im = recolor_fn(im)
        out_im.save(dst_dir / p.name)

    # Exact 1:1 deep copy of original actor metadata (cell_w, cell_h, frames, bones, offsets)
    cloned_meta = copy.deepcopy(meta_actors[src_id])
    for anim_key, anim_data in cloned_meta.items():
        if isinstance(anim_data, dict) and "sheet" in anim_data:
            anim_data["sheet"] = anim_data["sheet"].replace(f"/actors/{src_id}/", f"/actors/{dst_id}/")
    meta_actors[dst_id] = cloned_meta
    print(f"[OK] Generated actor '{dst_id}' from '{src_id}' ({len(png_files)} sheets, identical frame geometry)")


# @GeneratedBy:AI
def build_all_recolors() -> None:
    meta_raw = json.loads(META_PATH.read_text(encoding="utf-8"))
    actors = meta_raw["actors"]

    # Skin 1: CRIMSON (copied from swat -> vivid crimson tactical uniform)
    crimson_fn = lambda im: _recolor_swat_uniform(im, target_hue=356.0 / 360.0, sat_boost=0.92, val_mult=2.25, val_lift=0.14)
    _clone_and_recolor_actor("swat", "crimson", crimson_fn, actors)
    _recolor_portrait_with_name(PORTRAITS_DIR / "swat.png", PORTRAITS_DIR / "crimson.png", crimson_fn, "CRIMSON")
    crimson_fn(Image.open(WINNERS_DIR / "swat.png")).save(WINNERS_DIR / "crimson.png")

    # Skin 2: FROST (copied from swat -> crisp electric cyan / ice-blue tactical uniform)
    frost_fn = lambda im: _recolor_swat_uniform(im, target_hue=196.0 / 360.0, sat_boost=0.88, val_mult=2.30, val_lift=0.15)
    _clone_and_recolor_actor("swat", "frost", frost_fn, actors)
    _recolor_portrait_with_name(PORTRAITS_DIR / "swat.png", PORTRAITS_DIR / "frost.png", frost_fn, "FROST")
    frost_fn(Image.open(WINNERS_DIR / "swat.png")).save(WINNERS_DIR / "frost.png")

    # Enemy: GREEN DEVIL (copied from devil -> vivid toxic emerald green)
    _clone_and_recolor_actor("devil", "green_devil", _recolor_devil_to_green, actors)

    # Save updated actors_meta.json (keep compact single-line or clean UTF-8 matching original)
    META_PATH.write_text(json.dumps(meta_raw, separators=(",", ":")), encoding="utf-8")
    print("[OK] Updated actors_meta.json with crimson, frost, green_devil")

    _render_verification_sheet()


# @GeneratedBy:AI
def _render_verification_sheet() -> None:
    """Create side-by-side visual verification contact sheet on original sand floor."""
    scratch = Path(r"C:\Users\91513\.gemini\antigravity\brain\aa134ed6-a439-41ae-8edd-1ce9b30ffb71\scratch")
    scratch.mkdir(parents=True, exist_ok=True)

    sheet = Image.new("RGBA", (860, 420), (235, 220, 199, 255))
    draw = ImageDraw.Draw(sheet)

    # Top row: Portraits (swat vs crimson vs frost)
    for idx, cid in enumerate(("swat", "crimson", "frost")):
        pim = Image.open(PORTRAITS_DIR / f"{cid}.png").convert("RGBA").resize((120, 120), Image.LANCZOS)
        x = 30 + idx * 160
        sheet.alpha_composite(pim, (x, 20))
        draw.text((x + 25, 146), cid.upper(), fill=(20, 20, 20, 255))

    # Right top: Red Devil vs Green Devil sprites (4 directions each, 2x zoom for crisp inspection)
    meta = json.loads(META_PATH.read_text(encoding="utf-8"))["actors"]
    for row_i, aid in enumerate(("devil", "green_devil")):
        info = meta[aid]["stand"]
        cw, ch = int(info["cell_w"]), int(info["cell_h"])
        im = Image.open(ACTORS_DIR / aid / "stand.png").convert("RGBA")
        draw.text((540, 14 + row_i * 185), f"{aid.upper()} (original size {cw}x{ch})", fill=(20, 20, 20, 255))
        for d_i, d in enumerate((2, 4, 6, 12)):
            cell = im.crop((0, d * ch, cw, (d + 1) * ch))
            z = cell.resize((cw * 2, ch * 2), Image.NEAREST)
            sheet.alpha_composite(z, (530 + d_i * 78, 34 + row_i * 185))

    # Bottom left: SWAT vs CRIMSON vs FROST pistolstand (2x zoom, 3 directions)
    for col_i, aid in enumerate(("swat", "crimson", "frost")):
        info = meta[aid]["pistolstand"]
        cw, ch = int(info["cell_w"]), int(info["cell_h"])
        im = Image.open(ACTORS_DIR / aid / "pistolstand.png").convert("RGBA")
        for d_i, d in enumerate((2, 4, 14)):
            cell = im.crop((0, d * ch, cw, (d + 1) * ch))
            z = cell.resize((cw * 2, ch * 2), Image.NEAREST)
            sheet.alpha_composite(z, (20 + col_i * 160 + d_i * 48, 220))
        draw.text((45 + col_i * 160, 370), f"{aid.upper()} pistolstand", fill=(20, 20, 20, 255))

    out_path = scratch / "verify_stage2_3_sprites.png"
    sheet.save(out_path)
    print(f"[OK] Saved verification sheet: {out_path}")


if __name__ == "__main__":
    build_all_recolors()
