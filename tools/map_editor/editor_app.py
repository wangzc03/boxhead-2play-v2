# @GeneratedBy:AI
"""Standalone Boxhead: 2Play Rooms Map Editor (Tkinter + Pillow)."""
from __future__ import annotations

import math
import sys
import tkinter as tk
from tkinter import messagebox, simpledialog, ttk
from pathlib import Path
from PIL import Image, ImageDraw, ImageTk

EDITOR_DIR = Path(__file__).resolve().parent
if str(EDITOR_DIR) not in sys.path:
    sys.path.insert(0, str(EDITOR_DIR))

from map_model import (
    CELL_SIZE,
    CUSTOM_MAPS_DIR,
    BlockCatalog,
    CustomMapStore,
    MapCompiler,
    MapProject,
    create_template_project,
    sanitize_map_id,
)

ZOOM_LEVELS = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

DARK_BG = "#1E222A"
PANEL_BG = "#262B36"
CARD_BG = "#2F3542"
ACCENT = "#D63B3B"
ACCENT_HOV = "#E85050"
TEXT_MAIN = "#ECEFF4"
TEXT_DIM = "#A5B0C2"


# @GeneratedBy:AI
class NewMapDialog(tk.Toplevel):
    """Modal dialog for creating a new custom map with template & size selection."""

    # @GeneratedBy:AI
    def __init__(self, parent: tk.Misc) -> None:
        super().__init__(parent)
        self.title("新建自定义地图")
        self.configure(bg=PANEL_BG)
        self.resizable(False, False)
        self.transient(parent)
        self.grab_set()
        self.result: dict | None = None

        pad = {"padx": 12, "pady": 6}
        tk.Label(self, text="地图显示名称：", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 10)).grid(row=0, column=0, sticky="w", **pad)
        self.name_var = tk.StringVar(value="MY ARENA")
        tk.Entry(self, textvariable=self.name_var, width=24, bg=CARD_BG, fg=TEXT_MAIN, insertbackground=TEXT_MAIN).grid(row=0, column=1, columnspan=2, sticky="ew", **pad)

        tk.Label(self, text="地图宽度 (格)：", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 10)).grid(row=1, column=0, sticky="w", **pad)
        self.w_var = tk.IntVar(value=28)
        tk.Spinbox(self, from_=18, to=64, textvariable=self.w_var, width=8, bg=CARD_BG, fg=TEXT_MAIN).grid(row=1, column=1, sticky="w", **pad)
        tk.Label(self, text="(原版 BOXY=22, BIG BOXY=41)", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8)).grid(row=1, column=2, sticky="w", padx=4)

        tk.Label(self, text="地图高度 (格)：", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 10)).grid(row=2, column=0, sticky="w", **pad)
        self.h_var = tk.IntVar(value=21)
        tk.Spinbox(self, from_=15, to=64, textvariable=self.h_var, width=8, bg=CARD_BG, fg=TEXT_MAIN).grid(row=2, column=1, sticky="w", **pad)
        tk.Label(self, text="(原版 BOXY=17, BIG BOXY=33)", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8)).grid(row=2, column=2, sticky="w", padx=4)

        tk.Label(self, text="开局模板：", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 10)).grid(row=3, column=0, sticky="nw", **pad)
        self.tpl_var = tk.StringVar(value="ring_arena")
        tpl_frame = tk.Frame(self, bg=PANEL_BG)
        tpl_frame.grid(row=3, column=1, columnspan=2, sticky="w", **pad)
        for val, lbl in [
            ("ring_arena", "循环竞技场（四门城墙 + 中央掩体 + 定时刷新道具示例）"),
            ("castle", "经典四门城堡（自动围城墙 + 4个僵尸门洞 + 基础出生点）"),
            ("empty", "纯空白沙地（自由从零搭建，含默认出生点）"),
        ]:
            tk.Radiobutton(
                tpl_frame, text=lbl, value=val, variable=self.tpl_var,
                bg=PANEL_BG, fg=TEXT_MAIN, selectcolor=CARD_BG, activebackground=PANEL_BG,
                activeforeground=TEXT_MAIN, font=("Microsoft YaHei UI", 9),
            ).pack(anchor="w", pady=2)

        btn_bar = tk.Frame(self, bg=PANEL_BG)
        btn_bar.grid(row=4, column=0, columnspan=3, pady=12)
        tk.Button(btn_bar, text="创建地图", command=self._on_ok, bg=ACCENT, fg="white", width=12, relief="flat", font=("Microsoft YaHei UI", 10, "bold")).pack(side="left", padx=8)
        tk.Button(btn_bar, text="取消", command=self.destroy, bg=CARD_BG, fg=TEXT_MAIN, width=10, relief="flat", font=("Microsoft YaHei UI", 10)).pack(side="left", padx=8)

        self.bind("<Return>", lambda _e: self._on_ok())
        self.bind("<Escape>", lambda _e: self.destroy())
        self.update_idletasks()
        px = parent.winfo_rootx() + (parent.winfo_width() - self.winfo_width()) // 2
        py = parent.winfo_rooty() + (parent.winfo_height() - self.winfo_height()) // 2
        self.geometry(f"+{max(40, px)}+{max(40, py)}")

    # @GeneratedBy:AI
    def _on_ok(self) -> None:
        name = self.name_var.get().strip() or "CUSTOM ARENA"
        self.result = {
            "name": name,
            "grid_w": max(18, min(64, int(self.w_var.get()))),
            "grid_h": max(15, min(64, int(self.h_var.get()))),
            "template": self.tpl_var.get(),
        }
        self.destroy()


# @GeneratedBy:AI
class BoxheadMapEditorApp:
    """Main desktop application window for Boxhead standalone map editor."""

    # @GeneratedBy:AI
    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        self.root.title("僵尸危机3 (Boxhead V2) — 独立地图编辑器")
        self.root.geometry("1360x840")
        self.root.minsize(1100, 680)
        self.root.configure(bg=DARK_BG)

        self.catalog = BlockCatalog()
        self.store = CustomMapStore(CUSTOM_MAPS_DIR)

        # Ensure at least one showcase custom map exists on first launch
        if not self.store.list_maps():
            demo = create_template_project("ring_arena", "custom_ring_arena", "RING ARENA", 28, 21, self.catalog)
            MapCompiler.export_project(demo, self.catalog, CUSTOM_MAPS_DIR)

        self.project: MapProject = MapProject()
        self.dirty: bool = False
        self.undo_stack: list[MapProject] = []
        self.redo_stack: list[MapProject] = []

        # Tool state:
        # mode in ("block", "prop", "spawn", "floor_patch", "floor_sand", "eraser", "select")
        self.tool_mode: str = "block"
        self.tool_param: str = "turret"
        self.brush_size_var = tk.IntVar(value=3)
        self.prop_timed_var = tk.BooleanVar(value=True)
        self.prop_interval_var = tk.DoubleVar(value=15.0)
        self.prop_initial_var = tk.BooleanVar(value=True)
        self.spawn_angle_var = tk.DoubleVar(value=0.0)
        self.selected_prop_idx: int = -1

        # View options
        self.zoom_idx: int = 2  # 1.0x
        self.show_grid_var = tk.BooleanVar(value=True)
        self.show_solid_var = tk.BooleanVar(value=False)
        self.show_cover_var = tk.BooleanVar(value=False)
        self.show_badges_var = tk.BooleanVar(value=True)

        # Cached rendered images & Tk PhotoImages
        self._tk_icons: dict[str, ImageTk.PhotoImage] = {}
        self._base_floor_img: Image.Image | None = None
        self._base_cover_img: Image.Image | None = None
        self._canvas_photo: ImageTk.PhotoImage | None = None
        self._canvas_img_id: int | None = None
        self._ghost_ids: list[int] = []
        self._last_hover_cell: tuple[int, int] | None = None
        self._is_painting: bool = False
        self._paint_pushed_undo: bool = False
        self._pan_start: tuple[int, int] | None = None
        self._tool_buttons: dict[tuple[str, str], tk.Button] = {}

        self._build_style()
        self._build_ui()
        self._bind_shortcuts()

        # Load first available custom map
        maps = self.store.list_maps()
        if maps:
            self._load_map_by_id(maps[0]["map_id"], prompt_save=False)
        self._refresh_map_listbox()
        self.root.protocol("WM_DELETE_WINDOW", self._on_close)

    # @GeneratedBy:AI
    def _build_style(self) -> None:
        style = ttk.Style()
        try:
            style.theme_use("clam")
        except Exception:
            pass
        style.configure("TNotebook", background=PANEL_BG, borderwidth=0)
        style.configure("TNotebook.Tab", background=CARD_BG, foreground=TEXT_DIM, padding=(10, 6), font=("Microsoft YaHei UI", 9, "bold"))
        style.map("TNotebook.Tab", background=[("selected", ACCENT)], foreground=[("selected", "white")])

    # @GeneratedBy:AI
    def _build_ui(self) -> None:
        # 1) Top Toolbar
        tb = tk.Frame(self.root, bg=PANEL_BG, height=48, bd=0)
        tb.pack(side="top", fill="x")
        tb.pack_propagate(False)

        def tb_btn(txt: str, cmd, bg: str = CARD_BG, fg: str = TEXT_MAIN, bold: bool = False) -> tk.Button:
            fnt = ("Microsoft YaHei UI", 9, "bold" if bold else "normal")
            b = tk.Button(tb, text=txt, command=cmd, bg=bg, fg=fg, activebackground=ACCENT_HOV, activeforeground="white", relief="flat", padx=10, pady=5, font=fnt, cursor="hand2")
            b.pack(side="left", padx=3, pady=7)
            return b

        tb_btn("＋ 新建地图", self._cmd_new_map, bg="#2E7D32", fg="white", bold=True)
        tb_btn("💾 保存 (Ctrl+S)", self._cmd_save_map, bg=ACCENT, fg="white", bold=True)
        tb_btn("📄 复制另存", self._cmd_duplicate_map)
        tb_btn("🗑 删除地图", self._cmd_delete_map, bg="#5B2C2C", fg="#FFDADA")

        tk.Frame(tb, width=2, bg="#3E4656").pack(side="left", fill="y", padx=6, pady=8)

        tb_btn("↶ 撤销", self._cmd_undo)
        tb_btn("↷ 重做", self._cmd_redo)
        tb_btn("🔍 地图体检", self._cmd_validate, bg="#2C4A6E", fg="#E6F2FF")

        tk.Frame(tb, width=2, bg="#3E4656").pack(side="left", fill="y", padx=6, pady=8)

        # Map Name & Size quick controls
        tk.Label(tb, text="地图名:", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 9)).pack(side="left", padx=(4, 2))
        self.map_name_var = tk.StringVar(value="")
        name_ent = tk.Entry(tb, textvariable=self.map_name_var, width=14, bg=CARD_BG, fg=TEXT_MAIN, insertbackground=TEXT_MAIN, relief="flat", font=("Microsoft YaHei UI", 9, "bold"))
        name_ent.pack(side="left", padx=2, pady=10)
        name_ent.bind("<FocusOut>", lambda _e: self._sync_name_from_entry())
        name_ent.bind("<Return>", lambda _e: self._sync_name_from_entry())

        tb_btn("📐 调尺寸", self._cmd_resize_map)

        # Right side view toggles & zoom
        zoom_frame = tk.Frame(tb, bg=PANEL_BG)
        zoom_frame.pack(side="right", padx=8)
        tk.Button(zoom_frame, text="－", command=lambda: self._step_zoom(-1), bg=CARD_BG, fg=TEXT_MAIN, relief="flat", width=3).pack(side="left", padx=1)
        self.zoom_lbl = tk.Label(zoom_frame, text="100%", bg=PANEL_BG, fg=TEXT_MAIN, width=5, font=("Consolas", 9, "bold"))
        self.zoom_lbl.pack(side="left")
        tk.Button(zoom_frame, text="＋", command=lambda: self._step_zoom(1), bg=CARD_BG, fg=TEXT_MAIN, relief="flat", width=3).pack(side="left", padx=1)

        vis_frame = tk.Frame(tb, bg=PANEL_BG)
        vis_frame.pack(side="right", padx=8)
        for text, var in [
            ("网格", self.show_grid_var),
            ("碰撞", self.show_solid_var),
            ("遮挡层", self.show_cover_var),
            ("刷新标", self.show_badges_var),
        ]:
            tk.Checkbutton(
                vis_frame, text=text, variable=var, command=self._redraw_canvas_overlays,
                bg=PANEL_BG, fg=TEXT_MAIN, selectcolor=CARD_BG, activebackground=PANEL_BG,
                activeforeground=TEXT_MAIN, font=("Microsoft YaHei UI", 8),
            ).pack(side="left", padx=3)

        # 2) Main body: Left Sidebar + Center Canvas
        body = tk.Frame(self.root, bg=DARK_BG)
        body.pack(side="top", fill="both", expand=True)

        sidebar = tk.Frame(body, bg=PANEL_BG, width=308)
        sidebar.pack(side="left", fill="y")
        sidebar.pack_propagate(False)

        # 2A) Saved Custom Maps Manager
        maps_hdr = tk.Frame(sidebar, bg=PANEL_BG)
        maps_hdr.pack(fill="x", padx=8, pady=(8, 4))
        tk.Label(maps_hdr, text="已保存自定义地图 (游戏自动读取)", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 9, "bold")).pack(side="left")
        tk.Button(maps_hdr, text="刷新", command=self._refresh_map_listbox, bg=CARD_BG, fg=TEXT_DIM, relief="flat", font=("Microsoft YaHei UI", 8), padx=6).pack(side="right")

        list_wrap = tk.Frame(sidebar, bg=CARD_BG)
        list_wrap.pack(fill="x", padx=8, pady=(0, 8))
        self.map_listbox = tk.Listbox(
            list_wrap, height=5, bg=CARD_BG, fg=TEXT_MAIN, selectbackground=ACCENT,
            selectforeground="white", relief="flat", highlightthickness=0, font=("Microsoft YaHei UI", 9),
        )
        self.map_listbox.pack(side="left", fill="x", expand=True)
        lb_sb = tk.Scrollbar(list_wrap, orient="vertical", command=self.map_listbox.yview)
        lb_sb.pack(side="right", fill="y")
        self.map_listbox.config(yscrollcommand=lb_sb.set)
        self.map_listbox.bind("<<ListboxSelect>>", self._on_map_list_select)

        # 2B) Element Palette Notebook
        nb = ttk.Notebook(sidebar)
        nb.pack(fill="both", expand=True, padx=6, pady=(0, 6))

        tab_blocks = tk.Frame(nb, bg=PANEL_BG)
        tab_props = tk.Frame(nb, bg=PANEL_BG)
        tab_spawns = tk.Frame(nb, bg=PANEL_BG)
        tab_tools = tk.Frame(nb, bg=PANEL_BG)
        nb.add(tab_blocks, text="原版块")
        nb.add(tab_props, text="道具&定时")
        nb.add(tab_spawns, text="出生点")
        nb.add(tab_tools, text="地面&辅助")

        self._populate_blocks_tab(tab_blocks)
        self._populate_props_tab(tab_props)
        self._populate_spawns_tab(tab_spawns)
        self._populate_tools_tab(tab_tools)

        # 2C) Center Scrollable Canvas
        canvas_wrap = tk.Frame(body, bg=DARK_BG)
        canvas_wrap.pack(side="right", fill="both", expand=True)

        self.h_scroll = tk.Scrollbar(canvas_wrap, orient="horizontal")
        self.v_scroll = tk.Scrollbar(canvas_wrap, orient="vertical")
        self.canvas = tk.Canvas(
            canvas_wrap, bg="#15181F", highlightthickness=0,
            xscrollcommand=self.h_scroll.set, yscrollcommand=self.v_scroll.set,
        )
        self.h_scroll.config(command=self.canvas.xview)
        self.v_scroll.config(command=self.canvas.yview)

        self.v_scroll.pack(side="right", fill="y")
        self.h_scroll.pack(side="bottom", fill="x")
        self.canvas.pack(side="left", fill="both", expand=True)

        self.canvas.bind("<Motion>", self._on_canvas_motion)
        self.canvas.bind("<Leave>", lambda _e: self._clear_ghost())
        self.canvas.bind("<ButtonPress-1>", self._on_canvas_lmb_down)
        self.canvas.bind("<B1-Motion>", self._on_canvas_lmb_drag)
        self.canvas.bind("<ButtonRelease-1>", self._on_canvas_lmb_up)
        self.canvas.bind("<ButtonPress-3>", self._on_canvas_rmb_down)
        self.canvas.bind("<B3-Motion>", self._on_canvas_rmb_down)
        self.canvas.bind("<ButtonPress-2>", self._on_pan_start)
        self.canvas.bind("<B2-Motion>", self._on_pan_drag)
        self.canvas.bind("<MouseWheel>", self._on_mouse_wheel)

        # 3) Bottom Status Bar
        sb = tk.Frame(self.root, bg="#181B22", height=28)
        sb.pack(side="bottom", fill="x")
        sb.pack_propagate(False)
        self.status_lbl = tk.Label(sb, text="就绪", bg="#181B22", fg=TEXT_MAIN, font=("Microsoft YaHei UI", 9), anchor="w")
        self.status_lbl.pack(side="left", padx=10)
        self.hint_lbl = tk.Label(sb, text="左键放置/涂抹 | 右键快速擦除 | 中键拖动 | 滚轮缩放 | Ctrl+Z 撤销", bg="#181B22", fg=TEXT_DIM, font=("Microsoft YaHei UI", 8), anchor="e")
        self.hint_lbl.pack(side="right", padx=10)

        self._select_tool("block", "turret")

    # @GeneratedBy:AI
    def _populate_blocks_tab(self, parent: tk.Frame) -> None:
        tk.Label(parent, text="100% 原版 18 图提取建筑块（点击选择后在右侧画布放置）", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8), wraplength=280, justify="left").pack(anchor="w", padx=8, pady=(6, 4))

        sc_canvas = tk.Canvas(parent, bg=PANEL_BG, highlightthickness=0)
        sc_bar = tk.Scrollbar(parent, orient="vertical", command=sc_canvas.yview)
        inner = tk.Frame(sc_canvas, bg=PANEL_BG)
        inner.bind("<Configure>", lambda _e: sc_canvas.configure(scrollregion=sc_canvas.bbox("all")))
        sc_canvas.create_window((0, 0), window=inner, anchor="nw")
        sc_canvas.configure(yscrollcommand=sc_bar.set)
        sc_bar.pack(side="right", fill="y")
        sc_canvas.pack(side="left", fill="both", expand=True)

        for idx, blk in enumerate(self.catalog.blocks):
            bid = blk["id"]
            icon_im = self.catalog.get_icon(bid).resize((44, 44), Image.LANCZOS)
            photo = ImageTk.PhotoImage(icon_im)
            self._tk_icons[f"block:{bid}"] = photo
            btn = tk.Button(
                inner,
                text=blk["name"],
                image=photo,
                compound="top",
                command=lambda b=bid: self._select_tool("block", b),
                bg=CARD_BG,
                fg=TEXT_MAIN,
                activebackground="#444C5E",
                activeforeground="white",
                relief="flat",
                width=126,
                height=72,
                font=("Microsoft YaHei UI", 8),
                cursor="hand2",
                wraplength=122,
            )
            r = idx // 2
            c = idx % 2
            btn.grid(row=r, column=c, padx=5, pady=4, sticky="nsew")
            self._tool_buttons[("block", bid)] = btn

        self.block_desc_lbl = tk.Label(parent, text="", bg=PANEL_BG, fg="#F4D35E", font=("Microsoft YaHei UI", 8), wraplength=270, justify="left")
        self.block_desc_lbl.pack(side="bottom", fill="x", padx=8, pady=6)

    # @GeneratedBy:AI
    def _populate_props_tab(self, parent: tk.Frame) -> None:
        tk.Label(parent, text="自由放置互动道具（支持静态放置 & 定时刷新）", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8), wraplength=275, justify="left").pack(anchor="w", padx=8, pady=(6, 4))

        grid_f = tk.Frame(parent, bg=PANEL_BG)
        grid_f.pack(fill="x", padx=6, pady=4)

        prop_defs = [
            ("barrel", "油桶 (Barrel)", "可引爆杀伤僵尸，支持定时刷新"),
            ("mine", "地雷 (Mine)", "僵尸踩踏引爆，支持定时刷新"),
            ("fake_wall", "假墙 (Fake Wall)", "可阻挡并承受攻击，支持定时刷新"),
            ("pickup", "弹药箱 (Pickup)", "原版补给箱，自动周期重生"),
        ]
        for idx, (ptype, label, _desc) in enumerate(prop_defs):
            spr = self.catalog.get_prop_sprite(ptype)
            thumb = Image.new("RGBA", (44, 44), (235, 220, 199, 255))
            sw, sh = spr.size
            scale = min(38 / max(1, sw), 38 / max(1, sh))
            rs = spr.resize((max(1, int(sw * scale)), max(1, int(sh * scale))), Image.NEAREST)
            thumb.alpha_composite(rs, ((44 - rs.width) // 2, (44 - rs.height) // 2))
            photo = ImageTk.PhotoImage(thumb)
            self._tk_icons[f"prop:{ptype}"] = photo

            btn = tk.Button(
                grid_f,
                text=label,
                image=photo,
                compound="top",
                command=lambda p=ptype: self._select_tool("prop", p),
                bg=CARD_BG,
                fg=TEXT_MAIN,
                activebackground="#444C5E",
                activeforeground="white",
                relief="flat",
                width=126,
                height=72,
                font=("Microsoft YaHei UI", 8, "bold"),
                cursor="hand2",
            )
            btn.grid(row=idx // 2, column=idx % 2, padx=5, pady=4)
            self._tool_buttons[("prop", ptype)] = btn

        # Timed Spawner Configuration Card
        cfg = tk.LabelFrame(parent, text="定时刷新参数（油桶 / 地雷 / 假墙）", bg=PANEL_BG, fg="#F4D35E", font=("Microsoft YaHei UI", 9, "bold"), padx=8, pady=8)
        cfg.pack(fill="x", padx=8, pady=8)

        tk.Checkbutton(
            cfg, text="启用定时刷新（被摧毁/引爆后自动重新刷出）",
            variable=self.prop_timed_var, command=self._apply_prop_cfg_to_selected,
            bg=PANEL_BG, fg=TEXT_MAIN, selectcolor=CARD_BG, activebackground=PANEL_BG,
            activeforeground=TEXT_MAIN, font=("Microsoft YaHei UI", 8),
        ).pack(anchor="w")

        tk.Checkbutton(
            cfg, text="开局立即生成（取消则等满一轮才首次刷出）",
            variable=self.prop_initial_var, command=self._apply_prop_cfg_to_selected,
            bg=PANEL_BG, fg=TEXT_MAIN, selectcolor=CARD_BG, activebackground=PANEL_BG,
            activeforeground=TEXT_MAIN, font=("Microsoft YaHei UI", 8),
        ).pack(anchor="w", pady=(2, 6))

        row_int = tk.Frame(cfg, bg=PANEL_BG)
        row_int.pack(fill="x", pady=2)
        tk.Label(row_int, text="刷新间隔 (秒):", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 9)).pack(side="left")
        sp = tk.Spinbox(row_int, from_=3, to=120, increment=1, textvariable=self.prop_interval_var, width=6, bg=CARD_BG, fg=TEXT_MAIN, command=self._apply_prop_cfg_to_selected)
        sp.pack(side="left", padx=6)
        sp.bind("<Return>", lambda _e: self._apply_prop_cfg_to_selected())

        presets = tk.Frame(cfg, bg=PANEL_BG)
        presets.pack(fill="x", pady=(6, 2))
        tk.Label(presets, text="快捷:", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8)).pack(side="left", padx=(0, 4))
        for sec in (8, 12, 15, 20, 30, 45):
            tk.Button(
                presets, text=f"{sec}s",
                command=lambda s=sec: self._set_interval_preset(s),
                bg=CARD_BG, fg=TEXT_MAIN, relief="flat", padx=5, pady=1, font=("Consolas", 8),
            ).pack(side="left", padx=2)

        # Select & edit existing prop button
        sel_btn = tk.Button(
            parent, text="🎯 点选修改画布上已有道具的定时参数",
            command=lambda: self._select_tool("select", "prop"),
            bg="#2C4A6E", fg="white", relief="flat", pady=7, font=("Microsoft YaHei UI", 9, "bold"), cursor="hand2",
        )
        sel_btn.pack(fill="x", padx=8, pady=6)
        self._tool_buttons[("select", "prop")] = sel_btn

        self.sel_prop_lbl = tk.Label(parent, text="提示：勾选定时刷新后放置，角标会显示 ⏱秒数。", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8), wraplength=275, justify="left")
        self.sel_prop_lbl.pack(anchor="w", padx=8, pady=4)

    # @GeneratedBy:AI
    def _populate_spawns_tab(self, parent: tk.Frame) -> None:
        tk.Label(parent, text="配置玩家与怪物刷怪点（1P/2P 请放场地空地；僵尸/魔鬼推荐放门洞边缘）", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8), wraplength=275, justify="left").pack(anchor="w", padx=8, pady=(6, 6))

        spawn_specs = [
            ("player1", "🔵 1P 玩家出生点", "#2D6CDF"),
            ("player2", "🟢 2P / AI 队友出生点（可放多个）", "#2E8B57"),
            ("zombie", "🧟 僵尸刷怪点（边缘通道口）", "#9C4A1A"),
            ("devil", "😈 魔鬼刷怪点（红/绿魔鬼）", "#A61C3C"),
        ]
        for stype, label, col in spawn_specs:
            btn = tk.Button(
                parent, text=label,
                command=lambda s=stype: self._select_tool("spawn", s),
                bg=CARD_BG, fg=TEXT_MAIN, activeforeground="white", activebackground=col,
                relief="flat", anchor="w", padx=12, pady=10, font=("Microsoft YaHei UI", 9, "bold"), cursor="hand2",
            )
            btn.pack(fill="x", padx=8, pady=4)
            self._tool_buttons[("spawn", stype)] = btn

        ang_box = tk.LabelFrame(parent, text="玩家初始朝向 (1P / 2P)", bg=PANEL_BG, fg="#F4D35E", font=("Microsoft YaHei UI", 9, "bold"), padx=8, pady=8)
        ang_box.pack(fill="x", padx=8, pady=10)
        for lbl, rad in [("→ 向右 (0°)", 0.0), ("↓ 向下 (90°)", math.pi * 0.5), ("← 向左 (180°)", math.pi), ("↑ 向上 (270°)", math.pi * 1.5)]:
            tk.Radiobutton(
                ang_box, text=lbl, value=rad, variable=self.spawn_angle_var,
                bg=PANEL_BG, fg=TEXT_MAIN, selectcolor=CARD_BG, activebackground=PANEL_BG,
                activeforeground=TEXT_MAIN, font=("Microsoft YaHei UI", 9),
            ).pack(anchor="w")

    # @GeneratedBy:AI
    def _populate_tools_tab(self, parent: tk.Frame) -> None:
        tk.Label(parent, text="地面材质笔刷 & 高效一键工具", bg=PANEL_BG, fg=TEXT_DIM, font=("Microsoft YaHei UI", 8)).pack(anchor="w", padx=8, pady=(6, 4))

        for mode, param, txt in [
            ("floor_patch", "patch", "🎨 灰紫水泥斑块画笔（涂刷原版地面污渍）"),
            ("floor_sand", "sand", "🏜 米色沙地画笔（恢复原版沙地）"),
            ("eraser", "all", "🧽 万能橡皮擦（左键擦除块/道具/出生点）"),
        ]:
            btn = tk.Button(
                parent, text=txt,
                command=lambda m=mode, p=param: self._select_tool(m, p),
                bg=CARD_BG, fg=TEXT_MAIN, relief="flat", anchor="w", padx=10, pady=9, font=("Microsoft YaHei UI", 9, "bold"), cursor="hand2",
            )
            btn.pack(fill="x", padx=8, pady=4)
            self._tool_buttons[(mode, param)] = btn

        bs_box = tk.Frame(parent, bg=PANEL_BG)
        bs_box.pack(fill="x", padx=8, pady=6)
        tk.Label(bs_box, text="地面画笔粗细：", bg=PANEL_BG, fg=TEXT_MAIN, font=("Microsoft YaHei UI", 9)).pack(side="left")
        for sz in (1, 3, 5):
            tk.Radiobutton(
                bs_box, text=f"{sz}×{sz}", value=sz, variable=self.brush_size_var,
                bg=PANEL_BG, fg=TEXT_MAIN, selectcolor=CARD_BG, activebackground=PANEL_BG,
                activeforeground=TEXT_MAIN, font=("Microsoft YaHei UI", 9),
            ).pack(side="left", padx=4)

        sep = tk.Frame(parent, height=2, bg="#3E4656")
        sep.pack(fill="x", padx=8, pady=10)

        tk.Label(parent, text="一键场景辅助：", bg=PANEL_BG, fg="#F4D35E", font=("Microsoft YaHei UI", 9, "bold")).pack(anchor="w", padx=8, pady=(0, 4))
        for txt, cmd, bg in [
            ("🎲 一键随机原版地面斑块纹理", self._cmd_random_patches, "#3B4252"),
            ("🏰 一键生成四门城墙围栏 + 刷怪点", self._cmd_auto_castle_border, "#3B4252"),
            ("🧹 清空全部建筑块", self._cmd_clear_blocks, "#523B3B"),
            ("🧹 清空全部道具", self._cmd_clear_props, "#523B3B"),
        ]:
            tk.Button(
                parent, text=txt, command=cmd, bg=bg, fg=TEXT_MAIN, relief="flat",
                anchor="w", padx=10, pady=8, font=("Microsoft YaHei UI", 9), cursor="hand2",
            ).pack(fill="x", padx=8, pady=3)

    # @GeneratedBy:AI
    def _bind_shortcuts(self) -> None:
        self.root.bind("<Control-s>", lambda _e: self._cmd_save_map())
        self.root.bind("<Control-z>", lambda _e: self._cmd_undo())
        self.root.bind("<Control-y>", lambda _e: self._cmd_redo())
        self.root.bind("<Control-n>", lambda _e: self._cmd_new_map())

    # ------------------------------------------------------------------
    # Tool Selection & Undo/Redo
    # ------------------------------------------------------------------

    # @GeneratedBy:AI
    def _select_tool(self, mode: str, param: str) -> None:
        self.tool_mode = mode
        self.tool_param = param
        if mode != "select":
            self.selected_prop_idx = -1
        for key, btn in self._tool_buttons.items():
            if key == (mode, param):
                btn.configure(bg=ACCENT, fg="white")
            else:
                default_bg = "#2C4A6E" if key == ("select", "prop") else CARD_BG
                btn.configure(bg=default_bg, fg=TEXT_MAIN)
        if mode == "block" and param in self.catalog.by_id:
            m = self.catalog.by_id[param]
            self.block_desc_lbl.configure(text=f"【{m['name']}】占格 {m['grid_w']}×{m['grid_h']} — {m['desc']}")
        self._update_status_bar()
        self._redraw_canvas_overlays()

    # @GeneratedBy:AI
    def _push_undo(self) -> None:
        self.undo_stack.append(self.project.clone())
        if len(self.undo_stack) > 50:
            self.undo_stack.pop(0)
        self.redo_stack.clear()
        self.dirty = True

    # @GeneratedBy:AI
    def _cmd_undo(self) -> None:
        if not self.undo_stack:
            return
        self.redo_stack.append(self.project.clone())
        self.project = self.undo_stack.pop()
        self.dirty = True
        self.map_name_var.set(self.project.name)
        self._rerender_all()

    # @GeneratedBy:AI
    def _cmd_redo(self) -> None:
        if not self.redo_stack:
            return
        self.undo_stack.append(self.project.clone())
        self.project = self.redo_stack.pop()
        self.dirty = True
        self.map_name_var.set(self.project.name)
        self._rerender_all()

    # ------------------------------------------------------------------
    # Map Lifecycle (New / Load / Save / Duplicate / Delete / Resize)
    # ------------------------------------------------------------------

    # @GeneratedBy:AI
    def _refresh_map_listbox(self) -> None:
        self.map_listbox.delete(0, tk.END)
        self._listed_maps = self.store.list_maps()
        sel_i = -1
        for i, info in enumerate(self._listed_maps):
            tag = f"{info['name']}  ({info['grid_w']}×{info['grid_h']}, ⏱{info['timed_count']})"
            self.map_listbox.insert(tk.END, tag)
            if info["map_id"] == self.project.map_id:
                sel_i = i
        if sel_i >= 0:
            self.map_listbox.selection_set(sel_i)

    # @GeneratedBy:AI
    def _confirm_discard_dirty(self) -> bool:
        if not self.dirty:
            return True
        ans = messagebox.askyesnocancel("未保存的修改", f"地图「{self.project.name}」有未保存的修改，是否先保存？")
        if ans is None:
            return False
        if ans:
            self._cmd_save_map()
        return True

    # @GeneratedBy:AI
    def _on_map_list_select(self, _event) -> None:
        sel = self.map_listbox.curselection()
        if not sel:
            return
        idx = int(sel[0])
        if idx < 0 or idx >= len(self._listed_maps):
            return
        target_id = self._listed_maps[idx]["map_id"]
        if target_id == self.project.map_id:
            return
        self._load_map_by_id(target_id, prompt_save=True)

    # @GeneratedBy:AI
    def _load_map_by_id(self, map_id: str, prompt_save: bool = True) -> None:
        if prompt_save and not self._confirm_discard_dirty():
            self._refresh_map_listbox()
            return
        try:
            self.project = self.store.load_map(map_id)
        except Exception as exc:
            messagebox.showerror("加载失败", f"无法加载地图 {map_id}：\n{exc}")
            return
        self.dirty = False
        self.undo_stack.clear()
        self.redo_stack.clear()
        self.selected_prop_idx = -1
        self.map_name_var.set(self.project.name)
        self._rerender_all()
        self._refresh_map_listbox()

    # @GeneratedBy:AI
    def _cmd_new_map(self) -> None:
        if not self._confirm_discard_dirty():
            return
        dlg = NewMapDialog(self.root)
        self.root.wait_window(dlg)
        if not dlg.result:
            return
        name = dlg.result["name"]
        base_id = sanitize_map_id(name)
        existing_ids = {m["map_id"] for m in self.store.list_maps()}
        map_id = base_id
        n = 2
        while map_id in existing_ids:
            map_id = f"{base_id}_{n}"
            n += 1
        self.project = create_template_project(
            dlg.result["template"], map_id, name,
            dlg.result["grid_w"], dlg.result["grid_h"], self.catalog,
        )
        self.undo_stack.clear()
        self.redo_stack.clear()
        self.selected_prop_idx = -1
        self.map_name_var.set(self.project.name)
        self.dirty = True
        MapCompiler.export_project(self.project, self.catalog, CUSTOM_MAPS_DIR)
        self.dirty = False
        self._rerender_all()
        self._refresh_map_listbox()
        self._update_status_bar(f"已创建并保存新地图「{self.project.name}」({self.project.map_id})")

    # @GeneratedBy:AI
    def _cmd_save_map(self) -> None:
        self._sync_name_from_entry()
        errs, warns = self.project.validate(self.catalog)
        if errs:
            msg = "地图存在以下问题（仍可强行保存，但游戏内可能异常）：\n\n" + "\n".join(f"• {e}" for e in errs)
            if not messagebox.askyesno("地图体检提醒", msg + "\n\n是否依然保存？"):
                return
        out_dir = MapCompiler.export_project(self.project, self.catalog, CUSTOM_MAPS_DIR)
        self.dirty = False
        self._refresh_map_listbox()
        warn_hint = f"（有 {len(warns)} 条提示）" if warns else "（体检通过！）"
        self._update_status_bar(f"已保存到 {out_dir.name} {warn_hint} — 游戏选图界面自动生效！")

    # @GeneratedBy:AI
    def _cmd_duplicate_map(self) -> None:
        self._sync_name_from_entry()
        new_name = simpledialog.askstring("复制另存地图", "请输入新地图名称：", initialvalue=f"{self.project.name} COPY", parent=self.root)
        if not new_name or not new_name.strip():
            return
        base_id = sanitize_map_id(new_name)
        existing_ids = {m["map_id"] for m in self.store.list_maps()}
        map_id = base_id
        n = 2
        while map_id in existing_ids:
            map_id = f"{base_id}_{n}"
            n += 1
        dup = self.project.clone()
        dup.map_id = map_id
        dup.name = new_name.strip()
        MapCompiler.export_project(dup, self.catalog, CUSTOM_MAPS_DIR)
        self.project = dup
        self.dirty = False
        self.undo_stack.clear()
        self.redo_stack.clear()
        self.map_name_var.set(self.project.name)
        self._rerender_all()
        self._refresh_map_listbox()
        self._update_status_bar(f"已复制为新地图「{dup.name}」")

    # @GeneratedBy:AI
    def _cmd_delete_map(self) -> None:
        mid = self.project.map_id
        mname = self.project.name
        if not messagebox.askyesno("确认删除地图", f"确定永久删除自定义地图「{mname}」({mid}) 吗？\n删除后游戏将不再显示该地图。"):
            return
        self.store.delete_map(mid)
        self.dirty = False
        maps = self.store.list_maps()
        if maps:
            self._load_map_by_id(maps[0]["map_id"], prompt_save=False)
        else:
            self.project = create_template_project("castle", "custom_new_arena", "NEW ARENA", 26, 20, self.catalog)
            self.map_name_var.set(self.project.name)
            self._rerender_all()
        self._refresh_map_listbox()
        self._update_status_bar(f"已删除地图「{mname}」")

    # @GeneratedBy:AI
    def _cmd_resize_map(self) -> None:
        val = simpledialog.askstring(
            "调整地图尺寸",
            "输入新的 宽x高（格子数，范围 16~64），例如 32x24：",
            initialvalue=f"{self.project.grid_w}x{self.project.grid_h}",
            parent=self.root,
        )
        if not val:
            return
        parts = val.lower().replace("×", "x").replace(",", "x").split("x")
        if len(parts) != 2:
            messagebox.showwarning("格式错误", "请输入如 32x24 这样的格式。")
            return
        try:
            nw = int(parts[0].strip())
            nh = int(parts[1].strip())
        except ValueError:
            messagebox.showwarning("格式错误", "宽和高必须是整数。")
            return
        self._push_undo()
        self.project.resize(nw, nh)
        self._rerender_all()
        self._update_status_bar(f"地图尺寸已调整为 {self.project.grid_w}×{self.project.grid_h}")

    # @GeneratedBy:AI
    def _cmd_validate(self) -> None:
        errs, warns = self.project.validate(self.catalog)
        if not errs and not warns:
            messagebox.showinfo("地图体检通过", "✅ 太棒了！地图完全符合游戏规则，可以直接保存进游戏畅玩！")
            return
        lines = []
        if errs:
            lines.append("❌ 必须修复的错误：")
            lines.extend(f"  • {e}" for e in errs)
            lines.append("")
        if warns:
            lines.append("⚠️ 优化建议：")
            lines.extend(f"  • {w}" for w in warns)
        messagebox.showwarning("地图体检报告", "\n".join(lines))

    # @GeneratedBy:AI
    def _sync_name_from_entry(self) -> None:
        nm = self.map_name_var.get().strip()
        if nm and nm != self.project.name:
            self.project.name = nm
            self.dirty = True
            self._update_status_bar()

    # @GeneratedBy:AI
    def _cmd_random_patches(self) -> None:
        self._push_undo()
        self.project.generate_organic_patches(seed=None)
        self._rerender_all()

    # @GeneratedBy:AI
    def _cmd_auto_castle_border(self) -> None:
        self._push_undo()
        self.project.build_castle_border(self.catalog, open_gates=True)
        self._rerender_all()
        self._update_status_bar("已自动生成四门原版城墙围栏与边缘刷怪点！")

    # @GeneratedBy:AI
    def _cmd_clear_blocks(self) -> None:
        if not self.project.blocks:
            return
        if messagebox.askyesno("确认清空", "确定清空当前地图的全部建筑块吗？（支持 Ctrl+Z 撤销）"):
            self._push_undo()
            self.project.blocks.clear()
            self._rerender_all()

    # @GeneratedBy:AI
    def _cmd_clear_props(self) -> None:
        if not self.project.props:
            return
        if messagebox.askyesno("确认清空", "确定清空当前地图的全部假墙/油桶/地雷/弹药箱吗？（支持 Ctrl+Z 撤销）"):
            self._push_undo()
            self.project.props.clear()
            self.selected_prop_idx = -1
            self._rerender_all()

    # @GeneratedBy:AI
    def _set_interval_preset(self, sec: int) -> None:
        self.prop_interval_var.set(float(sec))
        self._apply_prop_cfg_to_selected()

    # @GeneratedBy:AI
    def _apply_prop_cfg_to_selected(self) -> None:
        if 0 <= self.selected_prop_idx < len(self.project.props):
            p = self.project.props[self.selected_prop_idx]
            if p["type"] in ("barrel", "mine", "fake_wall"):
                self._push_undo()
                p["timed"] = bool(self.prop_timed_var.get())
                p["interval"] = max(1.0, float(self.prop_interval_var.get()))
                p["initial"] = bool(self.prop_initial_var.get())
                self._redraw_canvas_overlays()
                self.sel_prop_lbl.configure(text=f"已更新道具 {p['type']} ({p['gx']},{p['gy']})：{'定时 ' + str(int(p['interval'])) + 's' if p['timed'] else '静态单次'}")

    # ------------------------------------------------------------------
    # Rendering & Zoom
    # ------------------------------------------------------------------

    # @GeneratedBy:AI
    def _zoom(self) -> float:
        return ZOOM_LEVELS[self.zoom_idx]

    # @GeneratedBy:AI
    def _step_zoom(self, delta: int) -> None:
        ni = max(0, min(len(ZOOM_LEVELS) - 1, self.zoom_idx + delta))
        if ni != self.zoom_idx:
            self.zoom_idx = ni
            self.zoom_lbl.configure(text=f"{int(round(self._zoom() * 100))}%")
            self._redraw_canvas_overlays()

    # @GeneratedBy:AI
    def _on_mouse_wheel(self, event) -> None:
        if event.delta > 0:
            self._step_zoom(1)
        else:
            self._step_zoom(-1)

    # @GeneratedBy:AI
    def _rerender_all(self) -> None:
        floor, cover, _mask = MapCompiler.render_layers(self.project, self.catalog)
        self._base_floor_img = floor
        self._base_cover_img = cover
        self._redraw_canvas_overlays()
        self._update_status_bar()

    # @GeneratedBy:AI
    def _redraw_canvas_overlays(self) -> None:
        if self._base_floor_img is None:
            return
        comp = self._base_floor_img.copy()
        draw = ImageDraw.Draw(comp, "RGBA")
        w, h = comp.size

        # Optional cover highlight overlay (shows which pixels occlude characters in 2.5D)
        if self.show_cover_var.get() and self._base_cover_img is not None:
            tint = Image.new("RGBA", (w, h), (70, 170, 255, 110))
            mask_a = self._base_cover_img.split()[3]
            comp.paste(tint, (0, 0), mask_a)

        # Optional solid_grid collision overlay
        if self.show_solid_var.get():
            sg = self.project.build_solid_grid(self.catalog)
            for gy in range(self.project.grid_h):
                for gx in range(self.project.grid_w):
                    is_edge = (gx == 0 or gy == 0 or gx == self.project.grid_w - 1 or gy == self.project.grid_h - 1)
                    if sg[gy][gx] == "1":
                        x0, y0 = gx * CELL_SIZE, gy * CELL_SIZE
                        draw.rectangle([x0 + 1, y0 + 1, x0 + CELL_SIZE - 2, y0 + CELL_SIZE - 2], fill=(220, 40, 40, 85), outline=(255, 80, 80, 190))
                    elif is_edge:
                        x0, y0 = gx * CELL_SIZE, gy * CELL_SIZE
                        draw.rectangle([x0 + 1, y0 + 1, x0 + CELL_SIZE - 2, y0 + CELL_SIZE - 2], fill=(255, 200, 40, 55), outline=(255, 210, 60, 150))

        # Grid lines
        if self.show_grid_var.get():
            for gx in range(self.project.grid_w + 1):
                x = gx * CELL_SIZE
                draw.line([(x, 0), (x, h)], fill=(0, 0, 0, 38), width=1)
            for gy in range(self.project.grid_h + 1):
                y = gy * CELL_SIZE
                draw.line([(0, y), (w, y)], fill=(0, 0, 0, 38), width=1)

        # Draw authentic v1 props + timed respawn badges
        for idx, p in enumerate(self.project.props):
            gx, gy = int(p["gx"]), int(p["gy"])
            ptype = str(p["type"])
            spr = self.catalog.get_prop_sprite(ptype)
            cx = gx * CELL_SIZE + CELL_SIZE // 2
            cy = gy * CELL_SIZE + CELL_SIZE // 2
            sw, sh = spr.size
            scale = min(30 / max(1, sw), 30 / max(1, sh))
            rs = spr.resize((max(1, int(sw * scale)), max(1, int(sh * scale))), Image.NEAREST)
            comp.alpha_composite(rs, (cx - rs.width // 2, cy - rs.height // 2))

            x0, y0 = gx * CELL_SIZE, gy * CELL_SIZE
            if idx == self.selected_prop_idx:
                draw.rectangle([x0 + 1, y0 + 1, x0 + 30, y0 + 30], outline=(255, 230, 0, 255), width=2)

            if p.get("timed", False) and self.show_badges_var.get():
                sec = int(round(float(p.get("interval", 15.0))))
                init_flag = bool(p.get("initial", True))
                badge_col = (24, 130, 230, 225) if init_flag else (180, 90, 220, 225)
                draw.rectangle([x0 + 1, y0 + 1, x0 + 30, y0 + 12], fill=badge_col)
                tag = f"{sec}s" if init_flag else f"{sec}s*"
                draw.text((x0 + 3, y0 + 1), tag, fill=(255, 255, 255, 255))

        # Draw spawns with high-visibility color markers & facing arrows
        def draw_spawn(gx: int, gy: int, bg_col: tuple, label: str, angle: float | None = None) -> None:
            cx = gx * CELL_SIZE + 16
            cy = gy * CELL_SIZE + 16
            draw.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=bg_col, outline=(255, 255, 255, 240), width=2)
            draw.text((cx - 6, cy - 6), label, fill=(255, 255, 255, 255))
            if angle is not None:
                ax = cx + int(round(math.cos(angle) * 14))
                ay = cy + int(round(math.sin(angle) * 14))
                draw.line([(cx, cy), (ax, ay)], fill=(255, 255, 80, 255), width=2)

        for s in self.project.player1_spawns:
            draw_spawn(s["gx"], s["gy"], (30, 110, 235, 230), "1P", float(s.get("angle", 0.0)))
        for s in self.project.player2_spawns:
            draw_spawn(s["gx"], s["gy"], (35, 165, 85, 230), "2P", float(s.get("angle", math.pi)))
        for s in self.project.zombie_spawns:
            draw_spawn(s["gx"], s["gy"], (185, 85, 20, 220), "Z", None)
        for s in self.project.devil_spawns:
            draw_spawn(s["gx"], s["gy"], (190, 20, 50, 230), "D", None)

        z = self._zoom()
        disp_w = max(1, int(round(w * z)))
        disp_h = max(1, int(round(h * z)))
        disp = comp if z == 1.0 else comp.resize((disp_w, disp_h), Image.NEAREST if z > 1.0 else Image.BILINEAR)

        self._canvas_photo = ImageTk.PhotoImage(disp)
        self.canvas.delete("all")
        self._ghost_ids.clear()
        self._canvas_img_id = self.canvas.create_image(0, 0, anchor="nw", image=self._canvas_photo)
        self.canvas.configure(scrollregion=(0, 0, disp_w, disp_h))
        if self._last_hover_cell is not None:
            self._draw_ghost(*self._last_hover_cell)

    # ------------------------------------------------------------------
    # Mouse Interactions (Place / Erase / Paint / Select / Pan / Ghost)
    # ------------------------------------------------------------------

    # @GeneratedBy:AI
    def _event_to_cell(self, event) -> tuple[int, int] | None:
        cx = self.canvas.canvasx(event.x)
        cy = self.canvas.canvasy(event.y)
        step = CELL_SIZE * self._zoom()
        gx = int(cx // step)
        gy = int(cy // step)
        if 0 <= gx < self.project.grid_w and 0 <= gy < self.project.grid_h:
            return gx, gy
        return None

    # @GeneratedBy:AI
    def _clear_ghost(self) -> None:
        for gid in self._ghost_ids:
            self.canvas.delete(gid)
        self._ghost_ids.clear()
        self._last_hover_cell = None

    # @GeneratedBy:AI
    def _draw_ghost(self, gx: int, gy: int) -> None:
        for gid in self._ghost_ids:
            self.canvas.delete(gid)
        self._ghost_ids.clear()

        step = CELL_SIZE * self._zoom()
        if self.tool_mode == "block" and self.tool_param in self.catalog.by_id:
            m = self.catalog.by_id[self.tool_param]
            bw, bh = int(m["grid_w"]), int(m["grid_h"])
            x0, y0 = gx * step, gy * step
            x1, y1 = (gx + bw) * step, (gy + bh) * step
            self._ghost_ids.append(self.canvas.create_rectangle(x0, y0, x1, y1, outline="#00FFAA", width=2, dash=(4, 2)))
            self._ghost_ids.append(self.canvas.create_text((x0 + x1) / 2, (y0 + y1) / 2, text=f"{bw}×{bh}", fill="#00FFAA", font=("Consolas", 10, "bold")))
        elif self.tool_mode in ("floor_patch", "floor_sand"):
            sz = int(self.brush_size_var.get())
            r = sz // 2
            x0, y0 = (gx - r) * step, (gy - r) * step
            x1, y1 = (gx + r + 1) * step, (gy + r + 1) * step
            col = "#C8A2FF" if self.tool_mode == "floor_patch" else "#FFE0A3"
            self._ghost_ids.append(self.canvas.create_rectangle(x0, y0, x1, y1, outline=col, width=2))
        else:
            x0, y0 = gx * step, gy * step
            x1, y1 = (gx + 1) * step, (gy + 1) * step
            col = "#FF5555" if self.tool_mode == "eraser" else "#FFD700"
            self._ghost_ids.append(self.canvas.create_rectangle(x0, y0, x1, y1, outline=col, width=2))

    # @GeneratedBy:AI
    def _on_canvas_motion(self, event) -> None:
        cell = self._event_to_cell(event)
        if cell != self._last_hover_cell:
            self._last_hover_cell = cell
            if cell is not None:
                self._draw_ghost(*cell)
                self._update_status_bar(cell=cell)
            else:
                self._clear_ghost()

    # @GeneratedBy:AI
    def _on_canvas_lmb_down(self, event) -> None:
        cell = self._event_to_cell(event)
        if cell is None:
            return
        self._is_painting = True
        self._paint_pushed_undo = False
        self._apply_left_tool(*cell, is_drag=False)

    # @GeneratedBy:AI
    def _on_canvas_lmb_drag(self, event) -> None:
        if not self._is_painting:
            return
        cell = self._event_to_cell(event)
        if cell is None or cell == self._last_hover_cell:
            return
        self._last_hover_cell = cell
        self._apply_left_tool(*cell, is_drag=True)

    # @GeneratedBy:AI
    def _on_canvas_lmb_up(self, _event) -> None:
        self._is_painting = False
        self._paint_pushed_undo = False

    # @GeneratedBy:AI
    def _on_canvas_rmb_down(self, event) -> None:
        cell = self._event_to_cell(event)
        if cell is None:
            return
        self._erase_at(*cell)

    # @GeneratedBy:AI
    def _on_pan_start(self, event) -> None:
        self.canvas.scan_mark(event.x, event.y)

    # @GeneratedBy:AI
    def _on_pan_drag(self, event) -> None:
        self.canvas.scan_dragto(event.x, event.y, gain=1)

    # @GeneratedBy:AI
    def _ensure_stroke_undo(self) -> None:
        if not self._paint_pushed_undo:
            self._push_undo()
            self._paint_pushed_undo = True

    # @GeneratedBy:AI
    def _apply_left_tool(self, gx: int, gy: int, is_drag: bool) -> None:
        # Restrict drag-painting to continuous tools so large blocks don't spam overlapping copies
        if is_drag and self.tool_mode == "block" and self.tool_param not in ("wall_h_1", "wall_v_1"):
            return
        if is_drag and self.tool_mode in ("spawn", "select"):
            return

        if self.tool_mode == "block":
            meta = self.catalog.by_id.get(self.tool_param)
            if not meta:
                return
            # Avoid exact duplicate at same cell
            for b in self.project.blocks:
                if b["id"] == self.tool_param and b["gx"] == gx and b["gy"] == gy:
                    return
            self._ensure_stroke_undo()
            self.project.blocks.append({"id": self.tool_param, "gx": gx, "gy": gy})
            self._rerender_all()

        elif self.tool_mode == "prop":
            # Replace existing prop on same cell
            self._ensure_stroke_undo()
            self.project.props = [p for p in self.project.props if not (p["gx"] == gx and p["gy"] == gy)]
            ptype = self.tool_param
            is_timed = bool(self.prop_timed_var.get()) if ptype in ("barrel", "mine", "fake_wall") else False
            self.project.props.append({
                "type": ptype,
                "gx": gx,
                "gy": gy,
                "timed": is_timed,
                "interval": max(1.0, float(self.prop_interval_var.get())),
                "initial": bool(self.prop_initial_var.get()),
            })
            self.selected_prop_idx = len(self.project.props) - 1
            self._redraw_canvas_overlays()
            self._update_status_bar(cell=(gx, gy))

        elif self.tool_mode == "select":
            found = -1
            for i, p in enumerate(self.project.props):
                if p["gx"] == gx and p["gy"] == gy:
                    found = i
                    break
            self.selected_prop_idx = found
            if found >= 0:
                p = self.project.props[found]
                self.prop_timed_var.set(bool(p.get("timed", False)))
                self.prop_interval_var.set(float(p.get("interval", 15.0)))
                self.prop_initial_var.set(bool(p.get("initial", True)))
                self.sel_prop_lbl.configure(text=f"已选中：{p['type']} ({gx},{gy})，直接改上方定时参数即可实时生效！")
            else:
                self.sel_prop_lbl.configure(text="当前格子没有道具，请点击画布上的油桶/地雷/假墙。")
            self._redraw_canvas_overlays()

        elif self.tool_mode == "spawn":
            self._ensure_stroke_undo()
            st = self.tool_param
            ang = float(self.spawn_angle_var.get())
            if st == "player1":
                self.project.player1_spawns = [{"gx": gx, "gy": gy, "angle": ang}]
            elif st == "player2":
                self.project.player2_spawns = [s for s in self.project.player2_spawns if not (s["gx"] == gx and s["gy"] == gy)]
                self.project.player2_spawns.append({"gx": gx, "gy": gy, "angle": ang})
            elif st == "zombie":
                self.project.zombie_spawns = [s for s in self.project.zombie_spawns if not (s["gx"] == gx and s["gy"] == gy)]
                self.project.zombie_spawns.append({"gx": gx, "gy": gy})
            elif st == "devil":
                self.project.devil_spawns = [s for s in self.project.devil_spawns if not (s["gx"] == gx and s["gy"] == gy)]
                self.project.devil_spawns.append({"gx": gx, "gy": gy})
            self._redraw_canvas_overlays()
            self._update_status_bar(cell=(gx, gy))

        elif self.tool_mode in ("floor_patch", "floor_sand"):
            val = 1 if self.tool_mode == "floor_patch" else 0
            r = int(self.brush_size_var.get()) // 2
            changed = False
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    nx, ny = gx + dx, gy + dy
                    if 0 <= nx < self.project.grid_w and 0 <= ny < self.project.grid_h:
                        if self.project.floor_patches[ny][nx] != val:
                            if not changed:
                                self._ensure_stroke_undo()
                                changed = True
                            self.project.floor_patches[ny][nx] = val
            if changed:
                self._rerender_all()

        elif self.tool_mode == "eraser":
            self._erase_at(gx, gy)

    # @GeneratedBy:AI
    def _erase_at(self, gx: int, gy: int) -> None:
        """Smart erase: removes prop/spawn on that cell first, or any building block covering it."""
        # 1) Prop on cell
        for i in range(len(self.project.props) - 1, -1, -1):
            if self.project.props[i]["gx"] == gx and self.project.props[i]["gy"] == gy:
                self._ensure_stroke_undo()
                self.project.props.pop(i)
                self.selected_prop_idx = -1
                self._redraw_canvas_overlays()
                self._update_status_bar(cell=(gx, gy))
                return

        # 2) Spawn on cell
        for arr in (self.project.player1_spawns, self.project.player2_spawns, self.project.zombie_spawns, self.project.devil_spawns):
            for i in range(len(arr) - 1, -1, -1):
                if arr[i]["gx"] == gx and arr[i]["gy"] == gy:
                    self._ensure_stroke_undo()
                    arr.pop(i)
                    self._redraw_canvas_overlays()
                    self._update_status_bar(cell=(gx, gy))
                    return

        # 3) Topmost building block covering (gx, gy)
        for i in range(len(self.project.blocks) - 1, -1, -1):
            b = self.project.blocks[i]
            m = self.catalog.by_id.get(b["id"])
            if not m:
                continue
            bx, by = int(b["gx"]), int(b["gy"])
            bw, bh = int(m["grid_w"]), int(m["grid_h"])
            if bx <= gx < bx + bw and by <= gy < by + bh:
                self._ensure_stroke_undo()
                self.project.blocks.pop(i)
                self._rerender_all()
                return

    # ------------------------------------------------------------------
    # Status Bar & Window Close
    # ------------------------------------------------------------------

    # @GeneratedBy:AI
    def _update_status_bar(self, msg: str | None = None, cell: tuple[int, int] | None = None) -> None:
        dirty_star = " *" if self.dirty else ""
        self.root.title(f"僵尸危机3 — 独立地图编辑器 | {self.project.name}{dirty_star}")
        if msg:
            self.status_lbl.configure(text=msg)
            return
        timed_cnt = sum(1 for p in self.project.props if p.get("timed", False))
        coord = f"格({cell[0]}, {cell[1]})" if cell else "格(--, --)"
        txt = (
            f"{coord} | 尺寸 {self.project.grid_w}×{self.project.grid_h} | "
            f"块:{len(self.project.blocks)}  道具:{len(self.project.props)}(定时:{timed_cnt})  "
            f"1P:{len(self.project.player1_spawns)}  2P:{len(self.project.player2_spawns)}  "
            f"僵尸点:{len(self.project.zombie_spawns)}  魔鬼点:{len(self.project.devil_spawns)}"
        )
        self.status_lbl.configure(text=txt)

    # @GeneratedBy:AI
    def _on_close(self) -> None:
        if not self._confirm_discard_dirty():
            return
        self.root.destroy()


# @GeneratedBy:AI
def main() -> None:
    root = tk.Tk()
    BoxheadMapEditorApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
