# @GeneratedBy:AI
"""Visualize Bot Lab trajectories, stuck points, and jitter points over real map floors."""
import json
from pathlib import Path
from PIL import Image, ImageDraw

SCRATCH = Path(r"C:\Users\91513\.gemini\antigravity\brain\aa134ed6-a439-41ae-8edd-1ce9b30ffb71\scratch")
REPORT = SCRATCH / "bot_lab_report.json"

COLORS = [
    (235, 50, 50, 220),
    (40, 120, 240, 220),
    (20, 175, 80, 220),
    (185, 65, 225, 220),
]


# @GeneratedBy:AI
def render_report(tag: str = "baseline") -> None:
    data = json.loads(REPORT.read_text(encoding="utf-8"))
    panels = []
    for sc in data["scenarios"]:
        fl_path = Path(sc["floor_path"])
        if fl_path.exists():
            im = Image.open(fl_path).convert("RGBA")
        else:
            im = Image.new("RGBA", (sc["grid_w"] * 32, sc["grid_h"] * 32), (235, 220, 199, 255))
        draw = ImageDraw.Draw(im, "RGBA")
        for idx, b in enumerate(sc["bots"]):
            col = COLORS[idx % len(COLORS)]
            # Split trajectory cleanly on None (respawn breaks)
            segments = []
            cur_seg = []
            for pt in b["traj"]:
                if pt is None:
                    if len(cur_seg) >= 2:
                        segments.append(cur_seg)
                    cur_seg = []
                else:
                    cur_seg.append((pt[0] * 32.0, pt[1] * 32.0))
            if len(cur_seg) >= 2:
                segments.append(cur_seg)
            for seg in segments:
                draw.line(seg, fill=col, width=4)
            if segments:
                sx, sy = segments[0][0]
                ex, ey = segments[-1][-1]
                draw.ellipse([sx - 7, sy - 7, sx + 7, sy + 7], fill=col, outline=(255, 255, 255, 255), width=2)
                draw.rectangle([ex - 7, ey - 7, ex + 7, ey + 7], fill=col, outline=(0, 0, 0, 255), width=2)
            # Mark jitter points as yellow dots, stuck points as red X
            for jx, jy in b["jitter_pts"]:
                px, py = jx * 32.0, jy * 32.0
                draw.ellipse([px - 4, py - 4, px + 4, py + 4], fill=(255, 230, 0, 210))
            for stx, sty in b["stuck_pts"]:
                px, py = stx * 32.0, sty * 32.0
                draw.line([(px - 6, py - 6), (px + 6, py + 6)], fill=(255, 0, 0, 255), width=3)
                draw.line([(px - 6, py + 6), (px + 6, py - 6)], fill=(255, 0, 0, 255), width=3)

        # Resize cleanly to fixed panel height 360px
        scale = 360.0 / max(1, im.height)
        nw = int(round(im.width * scale))
        rs = im.resize((nw, 360), Image.LANCZOS)
        # Add top metric header bar
        panel = Image.new("RGBA", (max(nw, 360), 410), (24, 28, 36, 255))
        panel.paste(rs, ((panel.width - nw) // 2, 50))
        pd = ImageDraw.Draw(panel)
        hdr1 = f"{sc['name']} ({sc['room_name']} {sc['grid_w']}x{sc['grid_h']})"
        hdr2 = f"jitter:{sc['avg_jitter_pct']}%  stuck:{sc['avg_stuck_pct']}%  deadlock:{sc['deadlock_events']}  dist:{sc['avg_dist']}  fire:{sc['avg_fire_hz']}Hz  boom:{sc['explosions_per_sec']}/s"
        pd.text((10, 6), hdr1, fill=(255, 230, 120, 255))
        pd.text((10, 26), hdr2, fill=(230, 240, 255, 255))
        panels.append(panel)

    total_w = sum(p.width for p in panels) + 20 * (len(panels) + 1)
    sheet = Image.new("RGBA", (total_w, 440), (16, 18, 24, 255))
    x = 20
    for p in panels:
        sheet.paste(p, (x, 15))
        x += p.width + 20
    out_p = SCRATCH / f"bot_lab_{tag}.png"
    sheet.save(out_p)
    print(f"[OK] Rendered diagnostic sheet: {out_p}")


if __name__ == "__main__":
    import sys
    tag = sys.argv[1] if len(sys.argv) > 1 else "baseline"
    render_report(tag)
