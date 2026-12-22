# @GeneratedBy:AI
"""Core data model, 2.5D room compiler, validator and storage manager for Boxhead Map Editor."""
from __future__ import annotations

import copy
import json
import math
import random
import re
import shutil
import time
from pathlib import Path
from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
BLOCKS_DIR = Path(__file__).resolve().parent / "blocks"
SPRITES_DIR = REPO_ROOT / "game" / "assets" / "sprites"
CUSTOM_MAPS_DIR = REPO_ROOT / "custom_maps"

CELL_SIZE = 32
C_SAND = (235, 220, 199)
C_PATCH = (216, 204, 204)

PROP_TYPES = ("barrel", "mine", "fake_wall", "pickup")
SPAWN_TYPES = ("player1", "player2", "zombie", "devil")


# @GeneratedBy:AI
class BlockCatalog:
    """Loads authentic v1 extracted blocks and sprite icons."""

    # @GeneratedBy:AI
    def __init__(self) -> None:
        meta_path = BLOCKS_DIR / "blocks_meta.json"
        if not meta_path.exists():
            raise FileNotFoundError(f"Missing blocks_meta.json: {meta_path}")
        raw = json.loads(meta_path.read_text(encoding="utf-8"))
        self.blocks: list[dict] = raw["blocks"]
        self.by_id: dict[str, dict] = {b["id"]: b for b in self.blocks}
        self._body_cache: dict[str, Image.Image] = {}
        self._cover_cache: dict[str, Image.Image] = {}
        self._mask_cache: dict[str, Image.Image] = {}
        self._icon_cache: dict[str, Image.Image] = {}
        self._prop_cache: dict[str, Image.Image] = {}

    # @GeneratedBy:AI
    def get_body(self, bid: str) -> Image.Image:
        if bid not in self._body_cache:
            self._body_cache[bid] = Image.open(BLOCKS_DIR / f"{bid}_body.png").convert("RGBA")
        return self._body_cache[bid]

    # @GeneratedBy:AI
    def get_cover(self, bid: str) -> Image.Image:
        if bid not in self._cover_cache:
            self._cover_cache[bid] = Image.open(BLOCKS_DIR / f"{bid}_cover.png").convert("RGBA")
        return self._cover_cache[bid]

    # @GeneratedBy:AI
    def get_mask(self, bid: str) -> Image.Image:
        if bid not in self._mask_cache:
            self._mask_cache[bid] = Image.open(BLOCKS_DIR / f"{bid}_mask.png").convert("L")
        return self._mask_cache[bid]

    # @GeneratedBy:AI
    def get_icon(self, bid: str) -> Image.Image:
        if bid not in self._icon_cache:
            self._icon_cache[bid] = Image.open(BLOCKS_DIR / f"{bid}_icon.png").convert("RGBA")
        return self._icon_cache[bid]

    # @GeneratedBy:AI
    def get_prop_sprite(self, prop_type: str) -> Image.Image:
        """Load first frame of original v1 sprite for barrel/mine/fake_wall/pickup."""
        if prop_type in self._prop_cache:
            return self._prop_cache[prop_type]
        meta_path = SPRITES_DIR / "sprites_meta.json"
        sprite_key = prop_type
        img = None
        if meta_path.exists():
            smeta = json.loads(meta_path.read_text(encoding="utf-8"))
            if sprite_key in smeta:
                info = smeta[sprite_key]
                sheet_name = Path(info["sheet"]).name
                sheet_path = SPRITES_DIR / sheet_name
                if sheet_path.exists():
                    sheet = Image.open(sheet_path).convert("RGBA")
                    cw = int(info["cell_w"])
                    ch = int(info["cell_h"])
                    img = sheet.crop((0, 0, cw, ch))
        if img is None:
            img = Image.new("RGBA", (32, 32), (200, 60, 60, 255))
        self._prop_cache[prop_type] = img
        return img


# @GeneratedBy:AI
def sanitize_map_id(name: str) -> str:
    """Turn arbitrary Chinese/English map name into a clean folder-safe id."""
    cleaned = re.sub(r"[^a-zA-Z0-9_-]+", "_", name.strip().lower()).strip("_")
    if not cleaned:
        cleaned = f"map_{int(time.time())}"
    if not cleaned.startswith("custom_"):
        cleaned = f"custom_{cleaned}"
    return cleaned[:48]


# @GeneratedBy:AI
class MapProject:
    """Editable in-memory representation of a custom Boxhead room."""

    # @GeneratedBy:AI
    def __init__(
        self,
        map_id: str = "custom_arena_1",
        name: str = "NEW ARENA",
        grid_w: int = 28,
        grid_h: int = 21,
    ) -> None:
        self.map_id: str = map_id
        self.name: str = name
        self.grid_w: int = max(16, min(80, int(grid_w)))
        self.grid_h: int = max(14, min(80, int(grid_h)))
        # Patch floor grid: 0 = sand, 1 = gray-purple concrete patch
        self.floor_patches: list[list[int]] = [
            [0 for _ in range(self.grid_w)] for _ in range(self.grid_h)
        ]
        # Placed original building blocks: [{"id": str, "gx": int, "gy": int}]
        self.blocks: list[dict] = []
        # Placed interactive props (static or timed respawn):
        # [{"type": "barrel"|"mine"|"fake_wall"|"pickup", "gx": int, "gy": int,
        #   "timed": bool, "interval": float, "initial": bool}]
        self.props: list[dict] = []
        # Spawns:
        # player1_spawns / player2_spawns: [{"gx": int, "gy": int, "angle": float}]
        # zombie_spawns / devil_spawns: [{"gx": int, "gy": int}]
        self.player1_spawns: list[dict] = []
        self.player2_spawns: list[dict] = []
        self.zombie_spawns: list[dict] = []
        self.devil_spawns: list[dict] = []

    # @GeneratedBy:AI
    def clone(self) -> "MapProject":
        return copy.deepcopy(self)

    # @GeneratedBy:AI
    def resize(self, new_w: int, new_h: int) -> None:
        new_w = max(16, min(80, int(new_w)))
        new_h = max(14, min(80, int(new_h)))
        new_patches = [[0 for _ in range(new_w)] for _ in range(new_h)]
        for y in range(min(self.grid_h, new_h)):
            for x in range(min(self.grid_w, new_w)):
                new_patches[y][x] = self.floor_patches[y][x]
        self.grid_w = new_w
        self.grid_h = new_h
        self.floor_patches = new_patches
        self.blocks = [b for b in self.blocks if 0 <= b["gx"] < new_w and 0 <= b["gy"] < new_h]
        self.props = [p for p in self.props if 0 <= p["gx"] < new_w and 0 <= p["gy"] < new_h]
        self.player1_spawns = [s for s in self.player1_spawns if 0 <= s["gx"] < new_w and 0 <= s["gy"] < new_h]
        self.player2_spawns = [s for s in self.player2_spawns if 0 <= s["gx"] < new_w and 0 <= s["gy"] < new_h]
        self.zombie_spawns = [s for s in self.zombie_spawns if 0 <= s["gx"] < new_w and 0 <= s["gy"] < new_h]
        self.devil_spawns = [s for s in self.devil_spawns if 0 <= s["gx"] < new_w and 0 <= s["gy"] < new_h]

    # @GeneratedBy:AI
    def generate_organic_patches(self, seed: int | None = None) -> None:
        """Generate authentic Boxhead-style organic gray-purple floor blotches."""
        rng = random.Random(seed)
        self.floor_patches = [[0 for _ in range(self.grid_w)] for _ in range(self.grid_h)]
        # Seed 3-5 organic blobs using cellular automata smoothing
        num_blobs = max(2, (self.grid_w * self.grid_h) // 180)
        for _ in range(num_blobs):
            cx = rng.uniform(2, self.grid_w - 3)
            cy = rng.uniform(2, self.grid_h - 3)
            rx = rng.uniform(2.5, max(3.5, self.grid_w * 0.24))
            ry = rng.uniform(2.5, max(3.5, self.grid_h * 0.24))
            for y in range(self.grid_h):
                for x in range(self.grid_w):
                    dx = (x - cx) / rx
                    dy = (y - cy) / ry
                    jitter = rng.uniform(-0.28, 0.28)
                    if dx * dx + dy * dy + jitter < 1.0:
                        self.floor_patches[y][x] = 1
        # Smooth twice for natural ragged-yet-cohesive blotches
        for _ in range(2):
            nxt = [row[:] for row in self.floor_patches]
            for y in range(self.grid_h):
                for x in range(self.grid_w):
                    cnt = 0
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            nx, ny = x + dx, y + dy
                            if 0 <= nx < self.grid_w and 0 <= ny < self.grid_h:
                                cnt += self.floor_patches[ny][nx]
                    nxt[y][x] = 1 if cnt >= 5 else 0
            self.floor_patches = nxt

    # @GeneratedBy:AI
    def build_castle_border(self, catalog: BlockCatalog, open_gates: bool = True) -> None:
        """Auto-frame the map perimeter with authentic castle turrets & walls + 4 gates."""
        # Remove existing perimeter blocks first
        w, h = self.grid_w, self.grid_h
        self.blocks = [
            b for b in self.blocks
            if not (b["gx"] <= 1 or b["gy"] <= 1 or b["gx"] >= w - 3 or b["gy"] >= h - 3)
        ]

        mid_x = w // 2
        mid_y = h // 2
        gate_x = range(mid_x - 2, mid_x + 2) if open_gates else range(-1, -1)
        gate_y = range(mid_y - 2, mid_y + 2) if open_gates else range(-1, -1)

        # Helper to place horizontal span from x0..x1 at row gy
        def place_h_span(x0: int, x1: int, gy: int) -> None:
            if x1 - x0 < 2:
                return
            self.blocks.append({"id": "turret", "gx": x0, "gy": gy})
            if x1 - x0 >= 4:
                self.blocks.append({"id": "turret", "gx": x1 - 2, "gy": gy})
                cx = x0 + 2
                while cx < x1 - 2:
                    if cx + 4 <= x1 - 2 and (cx - x0) % 6 != 0:
                        self.blocks.append({"id": "wall_h_4", "gx": cx, "gy": gy})
                        cx += 4
                    else:
                        self.blocks.append({"id": "wall_h_1", "gx": cx, "gy": gy})
                        cx += 1
                    # Add decorative turret pillar every ~6 cells if space permits
                    if cx + 2 < x1 - 3 and (cx - x0) % 6 == 0:
                        self.blocks.append({"id": "turret", "gx": cx, "gy": gy})
                        cx += 2

        # Helper to place vertical span from y0..y1 at col gx (between top & bottom corner turrets)
        def place_v_span(gx: int, y0: int, y1: int) -> None:
            if y1 - y0 < 1:
                return
            cy = y0
            while cy < y1:
                if cy + 4 <= y1:
                    self.blocks.append({"id": "wall_v_4", "gx": gx, "gy": cy})
                    cy += 4
                else:
                    self.blocks.append({"id": "wall_v_1", "gx": gx, "gy": cy})
                    cy += 1
                if cy + 2 < y1 - 1 and (cy - y0) % 6 == 0:
                    self.blocks.append({"id": "turret", "gx": gx, "gy": cy})
                    cy += 2

        if open_gates:
            gx_l = mid_x - 2
            gx_r = mid_x + 2
            gy_t = mid_y - 2
            gy_b = mid_y + 2
            # Top & Bottom horizontal walls with central gate
            place_h_span(0, gx_l, 0)
            place_h_span(gx_r, w, 0)
            place_h_span(0, gx_l, h - 2)
            place_h_span(gx_r, w, h - 2)
            # Left & Right vertical walls with central gate + gatepost turrets
            if gy_t >= 4:
                self.blocks.append({"id": "turret", "gx": 0, "gy": gy_t - 2})
                place_v_span(0, 2, gy_t - 2)
                self.blocks.append({"id": "turret", "gx": w - 2, "gy": gy_t - 2})
                place_v_span(w - 2, 2, gy_t - 2)
            if h - 2 - gy_b >= 2:
                self.blocks.append({"id": "turret", "gx": 0, "gy": gy_b})
                place_v_span(0, gy_b + 2, h - 2)
                self.blocks.append({"id": "turret", "gx": w - 2, "gy": gy_b})
                place_v_span(w - 2, gy_b + 2, h - 2)

            # Auto-populate clean border zombie & devil spawn points at the 4 gates
            self.zombie_spawns = [
                {"gx": mid_x - 1, "gy": 0},
                {"gx": mid_x, "gy": 0},
                {"gx": mid_x - 1, "gy": h - 1},
                {"gx": mid_x, "gy": h - 1},
                {"gx": 0, "gy": mid_y - 1},
                {"gx": w - 1, "gy": mid_y - 1},
            ]
            self.devil_spawns = [
                {"gx": 0, "gy": mid_y},
                {"gx": w - 1, "gy": mid_y},
                {"gx": mid_x, "gy": 0},
                {"gx": mid_x - 1, "gy": h - 1},
            ]
        else:
            place_h_span(0, w, 0)
            place_h_span(0, w, h - 2)
            place_v_span(0, 2, h - 2)
            place_v_span(w - 2, 2, h - 2)

    # @GeneratedBy:AI
    def build_solid_grid(self, catalog: BlockCatalog) -> list[str]:
        """Compute exact BoxMap solid_grid ('1' = solid wall, '0' = walkable)."""
        grid = [["0" for _ in range(self.grid_w)] for _ in range(self.grid_h)]
        # Mark placed blocks
        for b in self.blocks:
            meta = catalog.by_id.get(b["id"])
            if not meta:
                continue
            gx, gy = int(b["gx"]), int(b["gy"])
            bw, bh = int(meta["grid_w"]), int(meta["grid_h"])
            for dy in range(bh):
                for dx in range(bw):
                    nx, ny = gx + dx, gy + dy
                    if 0 <= nx < self.grid_w and 0 <= ny < self.grid_h:
                        grid[ny][nx] = "1"
        # Note: In BoxMap.setup, outer 1-cell border (x==0, y==0, x==w-1, y==h-1) is always COLLIDE_SOLID|COLLIDE_EDGE,
        # while zombie/devil spawns on edge cells enter the map via valid_move_cell() into adjacent '0' cell!
        # So we leave non-blocked perimeter gate cells as '0' in solid_grid just like original rooms.json!
        return ["".join(row) for row in grid]

    # @GeneratedBy:AI
    def validate(self, catalog: BlockCatalog) -> tuple[list[str], list[str]]:
        """Return (errors, warnings) checking playability in Boxhead v1 engine."""
        errors: list[str] = []
        warnings: list[str] = []
        sg = self.build_solid_grid(catalog)

        def is_solid(gx: int, gy: int) -> bool:
            if gx <= 0 or gy <= 0 or gx >= self.grid_w - 1 or gy >= self.grid_h - 1:
                return True
            return sg[gy][gx] == "1"

        if not self.player1_spawns:
            errors.append("缺少 1P 出生点：请至少放置 1 个 1P 出生点。")
        else:
            for s in self.player1_spawns:
                if is_solid(s["gx"], s["gy"]):
                    errors.append(f"1P 出生点 ({s['gx']}, {s['gy']}) 位于墙体或最外圈边界上，会卡住玩家！")

        if not self.player2_spawns:
            warnings.append("未放置 2P / 队友出生点：双人或 AI 队友模式将借用 1P 附近位置。")
        else:
            for s in self.player2_spawns:
                if is_solid(s["gx"], s["gy"]):
                    errors.append(f"2P 出生点 ({s['gx']}, {s['gy']}) 位于墙体或边界上！")

        if not self.zombie_spawns:
            errors.append("缺少僵尸刷怪点：请至少放置 1 个僵尸刷怪点（推荐放在通道口边缘）。")
        else:
            valid_z = 0
            for s in self.zombie_spawns:
                gx, gy = s["gx"], s["gy"]
                # Check if at least one adjacent cell is open interior
                adj_open = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = gx + dx, gy + dy
                    if 1 <= nx < self.grid_w - 1 and 1 <= ny < self.grid_h - 1 and sg[ny][nx] == "0":
                        adj_open = True
                        break
                if adj_open:
                    valid_z += 1
                else:
                    warnings.append(f"僵尸刷怪点 ({gx}, {gy}) 四周全被墙体封死，僵尸无法进入场地！")
            if valid_z == 0:
                errors.append("所有僵尸刷怪点都被墙体封死了，请留出通道口！")

        if not self.devil_spawns:
            warnings.append("未放置魔鬼刷怪点：开启魔鬼时将复用僵尸刷怪点。")

        for p in self.props:
            if is_solid(p["gx"], p["gy"]):
                warnings.append(f"道具 {p['type']} ({p['gx']}, {p['gy']}) 放置在墙体或边界上，可能被遮挡。")

        return errors, warnings

    # @GeneratedBy:AI
    def to_editor_dict(self) -> dict:
        return {
            "version": 1,
            "map_id": self.map_id,
            "name": self.name,
            "grid_w": self.grid_w,
            "grid_h": self.grid_h,
            "floor_patches": ["".join("1" if v else "0" for v in row) for row in self.floor_patches],
            "blocks": self.blocks,
            "props": self.props,
            "player1_spawns": self.player1_spawns,
            "player2_spawns": self.player2_spawns,
            "zombie_spawns": self.zombie_spawns,
            "devil_spawns": self.devil_spawns,
        }

    # @GeneratedBy:AI
    @classmethod
    def from_editor_dict(cls, data: dict) -> "MapProject":
        proj = cls(
            map_id=str(data.get("map_id", "custom_map")),
            name=str(data.get("name", "CUSTOM MAP")),
            grid_w=int(data.get("grid_w", 28)),
            grid_h=int(data.get("grid_h", 21)),
        )
        raw_patches = data.get("floor_patches", [])
        for y in range(min(proj.grid_h, len(raw_patches))):
            row_s = str(raw_patches[y])
            for x in range(min(proj.grid_w, len(row_s))):
                proj.floor_patches[y][x] = 1 if row_s[x] == "1" else 0
        proj.blocks = [dict(b) for b in data.get("blocks", [])]
        proj.props = [dict(p) for p in data.get("props", [])]
        proj.player1_spawns = [dict(s) for s in data.get("player1_spawns", [])]
        proj.player2_spawns = [dict(s) for s in data.get("player2_spawns", [])]
        proj.zombie_spawns = [dict(s) for s in data.get("zombie_spawns", [])]
        proj.devil_spawns = [dict(s) for s in data.get("devil_spawns", [])]
        return proj


# @GeneratedBy:AI
class MapCompiler:
    """Renders MapProject into authentic Boxhead floor/cover/decal_mask/icon PNGs + room.json."""

    # @GeneratedBy:AI
    @staticmethod
    def render_layers(proj: MapProject, catalog: BlockCatalog) -> tuple[Image.Image, Image.Image, Image.Image]:
        w = proj.grid_w * CELL_SIZE
        h = proj.grid_h * CELL_SIZE

        floor = Image.new("RGBA", (w, h), (*C_SAND, 255))
        draw = ImageDraw.Draw(floor)
        # Render organic-edged gray-purple floor patches
        for y in range(proj.grid_h):
            for x in range(proj.grid_w):
                if proj.floor_patches[y][x]:
                    x0, y0 = x * CELL_SIZE, y * CELL_SIZE
                    draw.rectangle([x0, y0, x0 + CELL_SIZE - 1, y0 + CELL_SIZE - 1], fill=(*C_PATCH, 255))
                    # Smooth diagonal corners where two orthogonal neighbors are also patched
                    has_l = x > 0 and proj.floor_patches[y][x - 1]
                    has_r = x < proj.grid_w - 1 and proj.floor_patches[y][x + 1]
                    has_u = y > 0 and proj.floor_patches[y - 1][x]
                    has_d = y < proj.grid_h - 1 and proj.floor_patches[y + 1][x]
                    if not has_l and not has_u:
                        draw.polygon([(x0, y0), (x0 + 10, y0), (x0, y0 + 10)], fill=(*C_SAND, 255))
                    if not has_r and not has_u:
                        draw.polygon([(x0 + 31, y0), (x0 + 21, y0), (x0 + 31, y0 + 10)], fill=(*C_SAND, 255))
                    if not has_l and not has_d:
                        draw.polygon([(x0, y0 + 31), (x0 + 10, y0 + 31), (x0, y0 + 21)], fill=(*C_SAND, 255))
                    if not has_r and not has_d:
                        draw.polygon([(x0 + 31, y0 + 31), (x0 + 21, y0 + 31), (x0 + 31, y0 + 21)], fill=(*C_SAND, 255))

        cover = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        decal_mask = Image.new("RGBA", (w, h), (255, 255, 255, 255))

        # Sort blocks by 2.5D depth: bottom row first, then z_bias (turrets over walls), then x
        ordered = []
        for b in proj.blocks:
            meta = catalog.by_id.get(b["id"])
            if not meta:
                continue
            ordered.append((b, meta))
        ordered.sort(key=lambda pair: (pair[0]["gy"] + pair[1]["grid_h"], pair[1]["z_bias"], pair[0]["gx"]))

        for b, meta in ordered:
            bid = b["id"]
            b_im = catalog.get_body(bid)
            c_im = catalog.get_cover(bid)
            m_im = catalog.get_mask(bid)
            px = int(b["gx"]) * CELL_SIZE + int(meta["off_x"])
            py = int(b["gy"]) * CELL_SIZE + int(meta["off_y"])
            _alpha_composite_clipped(floor, b_im, px, py)
            _alpha_composite_clipped(cover, c_im, px, py)
            _cut_mask_clipped(decal_mask, m_im, px, py)

        return floor, cover, decal_mask

    # @GeneratedBy:AI
    @staticmethod
    def render_thumbnail(floor: Image.Image, target_w: int = 340, target_h: int = 196) -> Image.Image:
        """Create crisp 340x196 level-select thumbnail matching original icon aspect ratio."""
        fw, fh = floor.size
        src_aspect = fw / max(1, fh)
        dst_aspect = target_w / target_h
        # Center-crop slightly if aspect differs hugely, or fit cleanly on sand canvas
        if abs(src_aspect - dst_aspect) <= 0.65:
            if src_aspect > dst_aspect:
                crop_w = int(round(fh * dst_aspect))
                x0 = (fw - crop_w) // 2
                cropped = floor.crop((x0, 0, x0 + crop_w, fh))
            else:
                crop_h = int(round(fw / dst_aspect))
                y0 = (fh - crop_h) // 2
                cropped = floor.crop((0, y0, fw, y0 + crop_h))
            return cropped.resize((target_w, target_h), Image.LANCZOS)
        # Very wide/tall maps: fit inside sand frame so whole layout is visible
        bg = Image.new("RGBA", (target_w, target_h), (*C_SAND, 255))
        scale = min(target_w / fw, target_h / fh)
        nw = max(1, int(round(fw * scale)))
        nh = max(1, int(round(fh * scale)))
        rs = floor.resize((nw, nh), Image.LANCZOS)
        bg.paste(rs, ((target_w - nw) // 2, (target_h - nh) // 2))
        return bg

    # @GeneratedBy:AI
    @staticmethod
    def export_project(proj: MapProject, catalog: BlockCatalog, root_dir: Path = CUSTOM_MAPS_DIR) -> Path:
        """Compile and save a custom map directory ready for Godot auto-loading."""
        root_dir.mkdir(parents=True, exist_ok=True)
        map_dir = root_dir / proj.map_id
        map_dir.mkdir(parents=True, exist_ok=True)

        floor, cover, decal_mask = MapCompiler.render_layers(proj, catalog)
        thumb = MapCompiler.render_thumbnail(floor)

        floor.save(map_dir / "floor.png")
        cover.save(map_dir / "cover.png")
        decal_mask.save(map_dir / "decal_mask.png")
        thumb.save(map_dir / "icon.png")

        # Separate static props vs timed spawners
        barrels = []
        walls = []
        mines = []
        pickups = []
        timed_spawns = []

        for p in proj.props:
            cx = float(p["gx"]) + 0.5
            cy = float(p["gy"]) + 0.5
            ptype = str(p["type"])
            is_timed = bool(p.get("timed", False))
            interval = max(1.0, float(p.get("interval", 15.0)))
            initial = bool(p.get("initial", True))
            if is_timed and ptype in ("barrel", "mine", "fake_wall"):
                timed_spawns.append({
                    "type": ptype,
                    "x": cx,
                    "y": cy,
                    "interval": interval,
                    "initial": initial,
                })
            else:
                if ptype == "barrel":
                    barrels.append([cx, cy])
                elif ptype == "fake_wall":
                    walls.append([cx, cy])
                elif ptype == "mine":
                    mines.append([cx, cy])
                elif ptype == "pickup":
                    pickups.append([cx, cy])

        p1_list = [
            {"x": float(s["gx"]) + 0.5, "y": float(s["gy"]) + 0.5, "angle": float(s.get("angle", 0.0))}
            for s in proj.player1_spawns
        ]
        p2_list = [
            {"x": float(s["gx"]) + 0.5, "y": float(s["gy"]) + 0.5, "angle": float(s.get("angle", math.pi))}
            for s in proj.player2_spawns
        ]
        z_list = [[float(s["gx"]) + 0.5, float(s["gy"]) + 0.5] for s in proj.zombie_spawns]
        d_list = [[float(s["gx"]) + 0.5, float(s["gy"]) + 0.5] for s in proj.devil_spawns]
        if not d_list and z_list:
            d_list = [list(pt) for pt in z_list]

        room_json = {
            "id": proj.map_id,
            "is_custom": True,
            "name": proj.name.strip() or proj.map_id,
            "width": proj.grid_w * CELL_SIZE,
            "height": proj.grid_h * CELL_SIZE,
            "grid_w": proj.grid_w,
            "grid_h": proj.grid_h,
            "floor": "floor.png",
            "cover": "cover.png",
            "decal_mask": "decal_mask.png",
            "icon": "icon.png",
            "solid_grid": proj.build_solid_grid(catalog),
            "player1_spawns": p1_list,
            "player2_spawns": p2_list,
            "zombie_spawns": z_list,
            "devil_spawns": d_list,
            "barrels": barrels,
            "walls": walls,
            "mines": mines,
            "pickups": pickups,
            "timed_spawns": timed_spawns,
            "editor_data": proj.to_editor_dict(),
        }

        (map_dir / "room.json").write_text(
            json.dumps(room_json, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        return map_dir


# @GeneratedBy:AI
def _alpha_composite_clipped(dst: Image.Image, src: Image.Image, x: int, y: int) -> None:
    """Alpha composite src onto dst even when x or y is negative / extends past edge."""
    dw, dh = dst.size
    sw, sh = src.size
    sx0 = max(0, -x)
    sy0 = max(0, -y)
    dx0 = max(0, x)
    dy0 = max(0, y)
    cw = min(sw - sx0, dw - dx0)
    ch = min(sh - sy0, dh - dy0)
    if cw <= 0 or ch <= 0:
        return
    sub = src.crop((sx0, sy0, sx0 + cw, sy0 + ch))
    dst.alpha_composite(sub, (dx0, dy0))


# @GeneratedBy:AI
def _cut_mask_clipped(dst_mask: Image.Image, src_l: Image.Image, x: int, y: int) -> None:
    """Cut transparent holes into decal_mask where src_l > 0, safely handling negative coords."""
    dw, dh = dst_mask.size
    sw, sh = src_l.size
    sx0 = max(0, -x)
    sy0 = max(0, -y)
    dx0 = max(0, x)
    dy0 = max(0, y)
    cw = min(sw - sx0, dw - dx0)
    ch = min(sh - sy0, dh - dy0)
    if cw <= 0 or ch <= 0:
        return
    sub = src_l.crop((sx0, sy0, sx0 + cw, sy0 + ch))
    zero = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    dst_mask.paste(zero, (dx0, dy0), sub)


# @GeneratedBy:AI
class CustomMapStore:
    """Manages listing, loading, saving and deleting maps in custom_maps/."""

    # @GeneratedBy:AI
    def __init__(self, root_dir: Path = CUSTOM_MAPS_DIR) -> None:
        self.root_dir = root_dir
        self.root_dir.mkdir(parents=True, exist_ok=True)

    # @GeneratedBy:AI
    def list_maps(self) -> list[dict]:
        items = []
        if not self.root_dir.exists():
            return items
        for sub in sorted(self.root_dir.iterdir()):
            if not sub.is_dir():
                continue
            rj = sub / "room.json"
            if not rj.exists():
                continue
            try:
                data = json.loads(rj.read_text(encoding="utf-8"))
                items.append({
                    "map_id": sub.name,
                    "name": str(data.get("name", sub.name)),
                    "grid_w": int(data.get("grid_w", 0)),
                    "grid_h": int(data.get("grid_h", 0)),
                    "timed_count": len(data.get("timed_spawns", [])),
                    "path": sub,
                })
            except Exception:
                continue
        return items

    # @GeneratedBy:AI
    def load_map(self, map_id: str) -> MapProject:
        rj = self.root_dir / map_id / "room.json"
        data = json.loads(rj.read_text(encoding="utf-8"))
        if "editor_data" in data and isinstance(data["editor_data"], dict):
            proj = MapProject.from_editor_dict(data["editor_data"])
            proj.map_id = map_id
            return proj
        # Fallback import from plain room.json without editor_data
        proj = MapProject(
            map_id=map_id,
            name=str(data.get("name", map_id)),
            grid_w=int(data.get("grid_w", 28)),
            grid_h=int(data.get("grid_h", 21)),
        )
        for s in data.get("player1_spawns", []):
            proj.player1_spawns.append({"gx": int(s["x"]), "gy": int(s["y"]), "angle": float(s.get("angle", 0.0))})
        for s in data.get("player2_spawns", []):
            proj.player2_spawns.append({"gx": int(s["x"]), "gy": int(s["y"]), "angle": float(s.get("angle", math.pi))})
        for pt in data.get("zombie_spawns", []):
            proj.zombie_spawns.append({"gx": int(pt[0]), "gy": int(pt[1])})
        for pt in data.get("devil_spawns", []):
            proj.devil_spawns.append({"gx": int(pt[0]), "gy": int(pt[1])})
        for pt in data.get("barrels", []):
            proj.props.append({"type": "barrel", "gx": int(pt[0]), "gy": int(pt[1]), "timed": False, "interval": 15.0, "initial": True})
        for pt in data.get("walls", []):
            proj.props.append({"type": "fake_wall", "gx": int(pt[0]), "gy": int(pt[1]), "timed": False, "interval": 20.0, "initial": True})
        for pt in data.get("mines", []):
            proj.props.append({"type": "mine", "gx": int(pt[0]), "gy": int(pt[1]), "timed": False, "interval": 15.0, "initial": True})
        for pt in data.get("pickups", []):
            proj.props.append({"type": "pickup", "gx": int(pt[0]), "gy": int(pt[1]), "timed": False, "interval": 15.0, "initial": True})
        for ts in data.get("timed_spawns", []):
            proj.props.append({
                "type": str(ts["type"]),
                "gx": int(ts["x"]),
                "gy": int(ts["y"]),
                "timed": True,
                "interval": float(ts.get("interval", 15.0)),
                "initial": bool(ts.get("initial", True)),
            })
        return proj

    # @GeneratedBy:AI
    def delete_map(self, map_id: str) -> bool:
        target = self.root_dir / map_id
        if target.exists() and target.is_dir():
            shutil.rmtree(target)
            return True
        return False


# @GeneratedBy:AI
def create_template_project(
    template: str,
    map_id: str,
    name: str,
    grid_w: int,
    grid_h: int,
    catalog: BlockCatalog,
) -> MapProject:
    """Create starter maps: 'empty', 'castle', or 'ring_arena'."""
    proj = MapProject(map_id=map_id, name=name, grid_w=grid_w, grid_h=grid_h)
    proj.generate_organic_patches(seed=abs(hash(map_id)) % 100000)

    cx = grid_w // 2
    cy = grid_h // 2

    if template == "empty":
        proj.player1_spawns.append({"gx": max(3, cx - 3), "gy": cy, "angle": 0.0})
        proj.player2_spawns.append({"gx": min(grid_w - 4, cx + 3), "gy": cy, "angle": math.pi})
        proj.zombie_spawns = [
            {"gx": cx, "gy": 0},
            {"gx": cx, "gy": grid_h - 1},
            {"gx": 0, "gy": cy},
            {"gx": grid_w - 1, "gy": cy},
        ]
        proj.devil_spawns = [{"gx": 0, "gy": cy}, {"gx": grid_w - 1, "gy": cy}]
        return proj

    # Castle perimeter with 4 gates
    proj.build_castle_border(catalog, open_gates=True)

    if template == "ring_arena":
        # Classic loopable arena with center monument + 4 corner pillars + timed barrels/mines/fake walls!
        if grid_w >= 26 and grid_h >= 20:
            proj.blocks.append({"id": "block_4x3", "gx": cx - 2, "gy": cy - 1})
            proj.blocks.append({"id": "pillar_2x2", "gx": cx - 7, "gy": cy - 5})
            proj.blocks.append({"id": "pillar_2x2", "gx": cx + 5, "gy": cy - 5})
            proj.blocks.append({"id": "pillar_2x2", "gx": cx - 7, "gy": cy + 3})
            proj.blocks.append({"id": "pillar_2x2", "gx": cx + 5, "gy": cy + 3})
        proj.player1_spawns.append({"gx": cx - 5, "gy": cy, "angle": 0.0})
        proj.player2_spawns.extend([
            {"gx": cx + 5, "gy": cy, "angle": math.pi},
            {"gx": cx, "gy": max(4, cy - 5), "angle": math.pi * 0.5},
            {"gx": cx, "gy": min(grid_h - 5, cy + 5), "angle": math.pi * 1.5},
        ])
        # Timed refreshing barrels, mines & fake walls to showcase custom map power!
        proj.props.extend([
            {"type": "barrel", "gx": cx - 4, "gy": cy - 3, "timed": True, "interval": 15.0, "initial": True},
            {"type": "barrel", "gx": cx + 4, "gy": cy - 3, "timed": True, "interval": 15.0, "initial": True},
            {"type": "barrel", "gx": cx - 4, "gy": cy + 3, "timed": True, "interval": 15.0, "initial": True},
            {"type": "barrel", "gx": cx + 4, "gy": cy + 3, "timed": True, "interval": 15.0, "initial": True},
            {"type": "mine", "gx": cx, "gy": 3, "timed": True, "interval": 18.0, "initial": True},
            {"type": "mine", "gx": cx, "gy": grid_h - 4, "timed": True, "interval": 18.0, "initial": True},
            {"type": "fake_wall", "gx": 3, "gy": cy - 1, "timed": True, "interval": 25.0, "initial": True},
            {"type": "fake_wall", "gx": 3, "gy": cy, "timed": True, "interval": 25.0, "initial": True},
            {"type": "fake_wall", "gx": grid_w - 4, "gy": cy - 1, "timed": True, "interval": 25.0, "initial": True},
            {"type": "fake_wall", "gx": grid_w - 4, "gy": cy, "timed": True, "interval": 25.0, "initial": True},
            {"type": "pickup", "gx": cx - 4, "gy": cy, "timed": False, "interval": 15.0, "initial": True},
            {"type": "pickup", "gx": cx + 4, "gy": cy, "timed": False, "interval": 15.0, "initial": True},
        ])
    else:
        # Standard castle starter
        proj.player1_spawns.append({"gx": max(4, cx - 3), "gy": cy, "angle": 0.0})
        proj.player2_spawns.append({"gx": min(grid_w - 5, cx + 3), "gy": cy, "angle": math.pi})
        proj.props.extend([
            {"type": "barrel", "gx": cx - 3, "gy": max(4, cy - 3), "timed": True, "interval": 15.0, "initial": True},
            {"type": "barrel", "gx": cx + 3, "gy": max(4, cy - 3), "timed": True, "interval": 15.0, "initial": True},
            {"type": "pickup", "gx": cx, "gy": cy, "timed": False, "interval": 15.0, "initial": True},
        ])

    return proj
