# @GeneratedBy:AI
"""Extract 100% authentic original building blocks from Boxhead v1 rooms."""
import json
from pathlib import Path
from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
ROOMS_DIR = REPO_ROOT / "game" / "assets" / "rooms"
SPRITES_DIR = REPO_ROOT / "game" / "assets" / "sprites"
OUT_DIR = Path(__file__).resolve().parent / "blocks"

C_SAND = (235, 220, 199)
C_PATCH = (216, 204, 204)


# @GeneratedBy:AI
def _color_dist(c1: tuple[int, int, int], c2: tuple[int, int, int]) -> float:
    return ((c1[0] - c2[0]) ** 2 + (c1[1] - c2[1]) ** 2 + (c1[2] - c2[2]) ** 2) ** 0.5


# @GeneratedBy:AI
def _shadow_alpha_from_bg(rgb: tuple[int, int, int], bg: tuple[int, int, int]) -> int:
    """Recover true shadow alpha when pure black (0,0,0,a) is blended over flat bg."""
    r, g, b = rgb
    br, bgc, bb = bg
    # Check if pixel is basically bg * k (darken toward black)
    ratios = [r / br, g / bgc, b / bb]
    k = sum(ratios) / 3.0
    if k > 0.985:
        return 0
    # Verify hue matches bg * k closely
    pred = (br * k, bgc * k, bb * k)
    err = ((r - pred[0]) ** 2 + (g - pred[1]) ** 2 + (b - pred[2]) ** 2) ** 0.5
    if err > 8.0 or k < 0.55:
        return -1  # Not a shadow pixel (likely body/outline)
    alpha = int(round((1.0 - k) * 255.0))
    return max(0, min(255, alpha))


# @GeneratedBy:AI
def _extract_region(
    rid: str,
    gx0: int,
    gy0: int,
    gw: int,
    gh: int,
    pad_l: int,
    pad_t: int,
    pad_r: int,
    pad_b: int,
    keep_shadow: bool = True,
    clip_body_x: tuple[int, int] | None = None,
    clip_body_y: tuple[int, int] | None = None,
) -> dict:
    """Extract body (with true alpha shadow), cover, and decal_block mask for a block."""
    fl = Image.open(ROOMS_DIR / f"{rid}_floor.png").convert("RGBA")
    cv = Image.open(ROOMS_DIR / f"{rid}_cover.png").convert("RGBA")
    dm = Image.open(ROOMS_DIR / f"{rid}_decal_mask.png").convert("RGBA")

    ox = gx0 * 32
    oy = gy0 * 32
    x0 = ox - pad_l
    y0 = oy - pad_t
    x1 = ox + gw * 32 + pad_r
    y1 = oy + gh * 32 + pad_b

    w = x1 - x0
    h = y1 - y0
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cover = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mask = Image.new("L", (w, h), 0)  # 255 where decal is blocked (solid body)

    b_px = body.load()
    c_px = cover.load()
    m_px = mask.load()

    for py in range(h):
        sy = y0 + py
        if sy < 0 or sy >= fl.height:
            continue
        for px in range(w):
            sx = x0 + px
            if sx < 0 or sx >= fl.width:
                continue

            rel_x = sx - ox
            rel_y = sy - oy
            if clip_body_x is not None and not (clip_body_x[0] <= rel_x < clip_body_x[1]):
                continue
            if clip_body_y is not None and not (clip_body_y[0] <= rel_y < clip_body_y[1]):
                continue

            fc = fl.getpixel((sx, sy))
            cc = cv.getpixel((sx, sy))
            da = dm.getpixel((sx, sy))[3]

            # Cover layer
            if cc[3] > 0:
                c_px[px, py] = cc

            # Body vs Floor/Shadow separation using decal_mask!
            # In v1 rooms, decal_mask alpha < 128 marks the architectural body,
            # with a tiny 1-2px margin on slanted rooftops where flat floor leaks in.
            is_flat_bg = (
                _color_dist(fc[:3], C_SAND) <= 10.0
                or _color_dist(fc[:3], C_PATCH) <= 10.0
            )
            if da < 128 and not is_flat_bg:
                # Also check if a slanted rooftop pixel is actually sand/patch shadow
                if rel_y < -42:
                    a_s = _shadow_alpha_from_bg(fc[:3], C_SAND)
                    a_p = _shadow_alpha_from_bg(fc[:3], C_PATCH)
                    if a_s >= 0 or a_p >= 0:
                        continue
                b_px[px, py] = (fc[0], fc[1], fc[2], 255)
                m_px[px, py] = 255
            else:
                # Floor or cast shadow
                if is_flat_bg:
                    continue
                if not keep_shadow:
                    continue
                # Try recovering shadow alpha against sand or patch
                a_s = _shadow_alpha_from_bg(fc[:3], C_SAND)
                a_p = _shadow_alpha_from_bg(fc[:3], C_PATCH)
                a_best = -1
                if a_s >= 0 and a_p >= 0:
                    a_best = a_s if a_s <= a_p else a_p
                elif a_s >= 0:
                    a_best = a_s
                elif a_p >= 0:
                    a_best = a_p
                if a_best > 4:
                    b_px[px, py] = (0, 0, 0, a_best)
                else:
                    # Edge anti-aliased dark outline pixel right outside decal_mask
                    lum = 0.299 * fc[0] + 0.587 * fc[1] + 0.114 * fc[2]
                    if lum < 110:
                        b_px[px, py] = (fc[0], fc[1], fc[2], 255)

    # Tightly trim transparent border while recording exact anchor (offset from cell (0,0))
    bbox = body.getbbox()
    cbbox = cover.getbbox()
    if bbox is None and cbbox is None:
        raise RuntimeError(f"Empty extraction for {rid} ({gx0},{gy0})")
    ux0 = min(v for v in [bbox[0] if bbox else w, cbbox[0] if cbbox else w])
    uy0 = min(v for v in [bbox[1] if bbox else h, cbbox[1] if cbbox else h])
    ux1 = max(v for v in [bbox[2] if bbox else 0, cbbox[2] if cbbox else 0])
    uy1 = max(v for v in [bbox[3] if bbox else 0, cbbox[3] if cbbox else 0])

    body_t = body.crop((ux0, uy0, ux1, uy1))
    cover_t = cover.crop((ux0, uy0, ux1, uy1))
    mask_t = mask.crop((ux0, uy0, ux1, uy1))

    # Offset of top-left of trimmed image relative to cell (gx0, gy0) pixel origin (0, 0)
    off_x = (x0 + ux0) - ox
    off_y = (y0 + uy0) - oy

    return {
        "body": body_t,
        "cover": cover_t,
        "mask": mask_t,
        "off_x": off_x,
        "off_y": off_y,
        "grid_w": gw,
        "grid_h": gh,
    }


# @GeneratedBy:AI
def _make_icon(body: Image.Image, size: int = 48) -> Image.Image:
    """Render a crisp thumbnail icon over sand background."""
    bg = Image.new("RGBA", (size, size), (*C_SAND, 255))
    bw, bh = body.size
    pad = 4
    scale = min((size - pad * 2) / max(1, bw), (size - pad * 2) / max(1, bh))
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    resized = body.resize((nw, nh), Image.LANCZOS)
    dx = (size - nw) // 2
    dy = (size - nh) // 2
    bg.alpha_composite(resized, (dx, dy))
    return bg


# @GeneratedBy:AI
def _tile_wall_segment(unit: dict, repeat_x: int, repeat_y: int) -> dict:
    """Create a clean multi-cell wall segment from a 1-cell repeatable original unit."""
    uw, uh = unit["body"].size
    gw = unit["grid_w"] * repeat_x
    gh = unit["grid_h"] * repeat_y
    step_x = unit["grid_w"] * 32
    step_y = unit["grid_h"] * 32
    total_w = uw + (repeat_x - 1) * step_x
    total_h = uh + (repeat_y - 1) * step_y

    body = Image.new("RGBA", (total_w, total_h), (0, 0, 0, 0))
    cover = Image.new("RGBA", (total_w, total_h), (0, 0, 0, 0))
    mask = Image.new("L", (total_w, total_h), 0)

    for ry in range(repeat_y):
        for rx in range(repeat_x):
            dx = rx * step_x
            dy = ry * step_y
            body.alpha_composite(unit["body"], (dx, dy))
            cover.alpha_composite(unit["cover"], (dx, dy))
            mask.paste(unit["mask"], (dx, dy), unit["mask"])

    return {
        "body": body,
        "cover": cover,
        "mask": mask,
        "off_x": unit["off_x"],
        "off_y": unit["off_y"],
        "grid_w": gw,
        "grid_h": gh,
    }


# @GeneratedBy:AI
def extract_all() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # Carefully verified clean instances in v1 original rooms:
    # - turret: room_single_0008 at (16, 4) 2x2 has completely clean left shadow & full pyramid cap;
    #   clip x to [-18, 64] so it doesn't grab the horizontal wall starting at x=64!
    #   And room_single_0008 at (12, 4) has clean right edge. At (16, 4), x=0..63 is pure turret!
    specs = [
        {
            "id": "turret",
            "name": "尖顶城墙柱 (2×2)",
            "category": "castle",
            "z_bias": 10,  # Turrets always render cleanly on top of adjacent wall joins!
            "desc": "原版经典金字塔尖顶碉堡柱，用作城墙转角、门柱或独立掩体",
            "extract": lambda: _extract_region(
                "room_single_0008", 16, 4, 2, 2,
                pad_l=14, pad_t=52, pad_r=0, pad_b=2,
                clip_body_x=(-14, 64),
                clip_body_y=(-52, 65),
            ),
        },
        {
            "id": "wall_h_1",
            "name": "横向城墙·单格 (1×2)",
            "category": "castle",
            "z_bias": 0,
            "desc": "原版横向城墙单位块，可无缝水平拼接任意长度，两端配尖顶柱",
            "extract": lambda: _extract_region(
                "room_single_0008", 8, 4, 1, 2,
                pad_l=0, pad_t=40, pad_r=0, pad_b=2,
                keep_shadow=False,
                clip_body_x=(0, 32),
                clip_body_y=(-40, 64),
            ),
        },
        {
            "id": "wall_v_1",
            "name": "纵向城墙·单格 (2×1)",
            "category": "castle",
            "z_bias": 0,
            "desc": "原版纵向城墙单位块，可无缝垂直拼接任意长度，上下配尖顶柱",
            "extract": lambda: _extract_region(
                "room_single_0008", 4, 7, 2, 1,
                pad_l=16, pad_t=0, pad_r=0, pad_b=0,
                keep_shadow=True,
                clip_body_x=(-16, 64),
                clip_body_y=(0, 32),
            ),
        },
        {
            "id": "box_2x2",
            "name": "方柱块 (2×2)",
            "category": "blocks",
            "z_bias": 2,
            "desc": "原版 FOREST BOX 经典 2×2 方形矮墙柱",
            "extract": lambda: _extract_region(
                "room_single_0012", 5, 3, 2, 2,
                pad_l=20, pad_t=36, pad_r=4, pad_b=4,
            ),
        },
        {
            "id": "pillar_2x2",
            "name": "直立八角柱 (2×2)",
            "category": "blocks",
            "z_bias": 2,
            "desc": "原版 GLADIATOR / COLUMNS 经典直立八角石柱",
            "extract": lambda: _extract_region(
                "room_single_0004", 9, 9, 2, 2,
                pad_l=26, pad_t=50, pad_r=4, pad_b=4,
            ),
        },
        {
            "id": "fallen_pillar_2x3",
            "name": "倒地八角柱 (2×3)",
            "category": "blocks",
            "z_bias": 2,
            "desc": "原版 COLUMNS / STRIP 经典倒地横卧石柱",
            "extract": lambda: _extract_region(
                "room_single_0007", 12, 6, 2, 3,
                pad_l=16, pad_t=36, pad_r=4, pad_b=4,
            ),
        },
        {
            "id": "block_4x3",
            "name": "中号圆角大块 (4×3)",
            "category": "blocks",
            "z_bias": 2,
            "desc": "原版 BUTTONS / CASTLE 经典 4×3 圆角立体障碍块",
            "extract": lambda: _extract_region(
                "room_single_0002", 7, 6, 4, 3,
                pad_l=20, pad_t=48, pad_r=4, pad_b=4,
            ),
        },
        {
            "id": "block_8x6",
            "name": "巨型圆角大块 (8×6)",
            "category": "blocks",
            "z_bias": 2,
            "desc": "原版 PATCHY 经典 8×6 超大圆角掩体建筑",
            "extract": lambda: _extract_region(
                "room_single_0011", 11, 5, 8, 6,
                pad_l=24, pad_t=48, pad_r=4, pad_b=8,
            ),
        },
    ]

    extracted = {}
    meta_list = []

    for sp in specs:
        bid = sp["id"]
        res = sp["extract"]()
        extracted[bid] = res
        _save_block(bid, sp, res, meta_list)

    # Add convenient 4-cell castle wall segments tiled seamlessly from the authentic 1-cell units
    wh4 = _tile_wall_segment(extracted["wall_h_1"], 4, 1)
    _save_block(
        "wall_h_4",
        {
            "id": "wall_h_4",
            "name": "横向城墙·4格段 (4×2)",
            "category": "castle",
            "z_bias": 0,
            "desc": "4 格长原版横向城墙段，快速搭建长城墙",
        },
        wh4,
        meta_list,
    )

    wv4 = _tile_wall_segment(extracted["wall_v_1"], 1, 4)
    _save_block(
        "wall_v_4",
        {
            "id": "wall_v_4",
            "name": "纵向城墙·4格段 (2×4)",
            "category": "castle",
            "z_bias": 0,
            "desc": "4 格高原版纵向城墙段，快速搭建竖城墙",
        },
        wv4,
        meta_list,
    )

    # Save metadata json
    (OUT_DIR / "blocks_meta.json").write_text(
        json.dumps({"blocks": meta_list}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"Extracted {len(meta_list)} authentic v1 blocks into {OUT_DIR}")

    # Generate verification contact sheet
    _render_verification_sheet(meta_list)


# @GeneratedBy:AI
def _save_block(bid: str, sp: dict, res: dict, meta_list: list) -> None:
    res["body"].save(OUT_DIR / f"{bid}_body.png")
    res["cover"].save(OUT_DIR / f"{bid}_cover.png")
    res["mask"].save(OUT_DIR / f"{bid}_mask.png")
    icon = _make_icon(res["body"], 48)
    icon.save(OUT_DIR / f"{bid}_icon.png")

    # Build default full solid footprint (all 1s in grid_w x grid_h)
    meta_list.append({
        "id": bid,
        "name": sp["name"],
        "category": sp["category"],
        "z_bias": sp["z_bias"],
        "desc": sp["desc"],
        "grid_w": res["grid_w"],
        "grid_h": res["grid_h"],
        "off_x": res["off_x"],
        "off_y": res["off_y"],
        "img_w": res["body"].width,
        "img_h": res["body"].height,
    })
    print(f"  {bid:18s} grid={res['grid_w']}x{res['grid_h']} img={res['body'].width}x{res['body'].height} off=({res['off_x']},{res['off_y']})")


# @GeneratedBy:AI
def _render_verification_sheet(meta_list: list) -> None:
    """Render all extracted blocks & a castle wall join test on sand+patch floor."""
    gw, gh = 26, 18
    w, h = gw * 32, gh * 32
    floor = Image.new("RGBA", (w, h), (*C_SAND, 255))
    draw = ImageDraw.Draw(floor)
    # Draw an organic gray-purple patch strip down the middle to verify transparent shadows!
    draw.polygon([(260, 0), (540, 0), (600, 260), (480, h), (220, h), (300, 280)], fill=(*C_PATCH, 255))

    cover = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mask = Image.new("RGBA", (w, h), (255, 255, 255, 255))

    by_id = {m["id"]: m for m in meta_list}
    # Place a mini castle enclosure + every standalone block
    placements = [
        # Top castle wall with doorway
        ("turret", 2, 2), ("wall_h_4", 4, 2), ("turret", 8, 2),
        ("turret", 12, 2), ("wall_h_4", 14, 2), ("turret", 18, 2),
        # Left & right vertical walls
        ("wall_v_4", 2, 4), ("turret", 2, 8),
        ("wall_v_4", 18, 4), ("turret", 18, 8),
        # Standalone original blocks
        ("box_2x2", 6, 6),
        ("pillar_2x2", 10, 6),
        ("fallen_pillar_2x3", 14, 6),
        ("block_4x3", 4, 12),
        ("block_8x6", 11, 11),
        ("turret", 22, 4),
    ]
    # Sort by (gy + grid_h, z_bias, gx)
    placements.sort(key=lambda item: (item[2] + by_id[item[0]]["grid_h"], by_id[item[0]]["z_bias"], item[1]))

    for bid, gx, gy in placements:
        m = by_id[bid]
        b_im = Image.open(OUT_DIR / f"{bid}_body.png").convert("RGBA")
        c_im = Image.open(OUT_DIR / f"{bid}_cover.png").convert("RGBA")
        m_im = Image.open(OUT_DIR / f"{bid}_mask.png").convert("L")
        px = gx * 32 + m["off_x"]
        py = gy * 32 + m["off_y"]
        floor.alpha_composite(b_im, (px, py))
        cover.alpha_composite(c_im, (px, py))
        # Cut hole in decal_mask where m_im is white
        zero = Image.new("RGBA", m_im.size, (0, 0, 0, 0))
        mask.paste(zero, (px, py), m_im)

    scratch = Path(r"C:\Users\91513\.gemini\antigravity\brain\aa134ed6-a439-41ae-8edd-1ce9b30ffb71\scratch")
    scratch.mkdir(parents=True, exist_ok=True)
    floor.save(scratch / "verify_blocks_floor.png")
    cover.save(scratch / "verify_blocks_cover.png")
    print("Saved verification images to", scratch)


if __name__ == "__main__":
    extract_all()
