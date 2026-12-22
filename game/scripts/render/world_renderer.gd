# @GeneratedBy:AI
class_name WorldRenderer
extends Node2D

const CELL_SIZE: float = 32.0
const TIMER_CELL_W: int = 72
const TIMER_CELL_H: int = 60
const TIMER_COLS: int = 11

var sim: WorldSim

var _floor_img: Image
var _floor_tex: ImageTexture
var _cover_tex: Texture2D
var _decal_mask_img: Image
var _blood_imgs: Array[Image] = []
var _scorch_img: Image
var _floor_dirty: bool = false
var _timer_sheet_tex: Texture2D

var _font: Font
var _bold_font: Font
var _hud_player_font: Font

# Hardware-clipped split-screen viewport panels for DeathMatch (eliminates cross-screen bleed!)
var _dm_left_view: SplitPlaneView
var _dm_right_view: SplitPlaneView
var _hud_overlay: HudOverlayNode


# @GeneratedBy:AI
class SplitPlaneView extends Control:
	var owner_renderer: WorldRenderer
	var side_index: int = 0 # 0 = left half, 1 = right half

	# @GeneratedBy:AI
	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# @GeneratedBy:AI
	func _draw() -> void:
		if owner_renderer == null or owner_renderer.sim == null or owner_renderer._floor_tex == null:
			return
		var s := owner_renderer.sim
		if not s.is_split_screen():
			return
		var scalar := 320.0 / 480.0
		var side0 := SaveData.dm_view_side % 2
		var p_idx := 0 if side_index == side0 else 1
		if p_idx >= s.dm_camera_rects.size():
			return
		var cam := s.dm_camera_rects[p_idx]
		owner_renderer.draw_viewport_plane_on(self, cam, Vector2.ZERO, scalar)
		# Draw all players' above-head HUDs if inside this clipped viewport!
		for p in s.players:
			owner_renderer.draw_single_player_hud_on(self, p, cam, Vector2.ZERO, scalar)


# @GeneratedBy:AI
class HudOverlayNode extends Node2D:
	var owner_renderer: WorldRenderer

	# @GeneratedBy:AI
	func _draw() -> void:
		if owner_renderer == null or owner_renderer.sim == null:
			return
		owner_renderer.draw_top_overlays_on(self)


# @GeneratedBy:AI
func _ready() -> void:
	# Match Flash BitmapData.copyPixels crisp pixel rendering for world plane
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Arial", "Helvetica", "Segoe UI", "Microsoft YaHei"])
	sf.font_weight = 700
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_bold_font = sf
	_font = sf
	var pf := SystemFont.new()
	pf.font_names = PackedStringArray(["Calibri", "Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	pf.font_weight = 700
	pf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_hud_player_font = pf
	_timer_sheet_tex = AssetDB.get_ui_tex("hud_timer_ring.png")
	_prepare_decal_stamps()

	var top_y := (480.0 - 480.0 * (320.0 / 480.0)) * 0.5 # 80.0
	_dm_left_view = SplitPlaneView.new()
	_dm_left_view.owner_renderer = self
	_dm_left_view.side_index = 0
	_dm_left_view.position = Vector2(0.0, top_y)
	_dm_left_view.size = Vector2(320.0, 320.0)
	_dm_left_view.visible = false
	add_child(_dm_left_view)

	_dm_right_view = SplitPlaneView.new()
	_dm_right_view.owner_renderer = self
	_dm_right_view.side_index = 1
	_dm_right_view.position = Vector2(320.0, top_y)
	_dm_right_view.size = Vector2(320.0, 320.0)
	_dm_right_view.visible = false
	add_child(_dm_right_view)

	_hud_overlay = HudOverlayNode.new()
	_hud_overlay.owner_renderer = self
	add_child(_hud_overlay)


# @GeneratedBy:AI
func _prepare_decal_stamps() -> void:
	_blood_imgs.clear()
	var bm := AssetDB.get_sprite_meta("blood_splat")
	if not bm.is_empty():
		var sheet := AssetDB.get_img(bm["sheet"])
		if sheet:
			var cw: int = int(bm["cell_w"])
			var ch: int = int(bm["cell_h"])
			var nf: int = int(bm["frames"])
			for i in range(nf):
				var sub := sheet.get_region(Rect2i(i * cw, 0, cw, ch))
				# Squash vertically to 0.6 matching CMap_Decal.as!
				sub.resize(cw, maxi(1, int(round(float(ch) * 0.6))), Image.INTERPOLATE_BILINEAR)
				_blood_imgs.append(sub)

	var sm := AssetDB.get_sprite_meta("scorch_mark")
	if not sm.is_empty():
		var sheet := AssetDB.get_img(sm["sheet"])
		if sheet:
			var cw: int = int(sm["cell_w"])
			var ch: int = int(sm["cell_h"])
			var sub := sheet.get_region(Rect2i(0, 0, cw, ch))
			sub.resize(cw, maxi(1, int(round(float(ch) * 0.6))), Image.INTERPOLATE_BILINEAR)
			_scorch_img = sub


# @GeneratedBy:AI
func bind_world(t_sim: WorldSim) -> void:
	sim = t_sim
	if _blood_imgs.is_empty():
		_prepare_decal_stamps()
	if _timer_sheet_tex == null:
		_timer_sheet_tex = AssetDB.get_ui_tex("hud_timer_ring.png")
	var rd := sim.room_data
	var base_floor := AssetDB.get_img(rd["floor"])
	_floor_img = base_floor.duplicate() if base_floor else Image.create(int(rd["width"]), int(rd["height"]), false, Image.FORMAT_RGBA8)
	_floor_tex = ImageTexture.create_from_image(_floor_img)
	_cover_tex = AssetDB.get_tex(rd["cover"])
	_decal_mask_img = AssetDB.get_img(rd["decal_mask"])
	_floor_dirty = false
	var is_split := sim.is_split_screen()
	if _dm_left_view != null:
		_dm_left_view.visible = is_split
		_dm_right_view.visible = is_split
	refresh_draw()


# @GeneratedBy:AI
func refresh_draw() -> void:
	queue_redraw()
	if _dm_left_view != null and _dm_left_view.visible:
		_dm_left_view.queue_redraw()
		_dm_right_view.queue_redraw()
	if _hud_overlay != null:
		_hud_overlay.queue_redraw()


# @GeneratedBy:AI
func consume_decals() -> void:
	if sim == null or sim.pending_decals.is_empty():
		return
	for d in sim.pending_decals:
		if d["type"] == "blood" and not _blood_imgs.is_empty():
			var stamp: Image = _blood_imgs[randi() % _blood_imgs.size()]
			var px := int(round((float(d["x"]) + randf_range(-0.25, 0.25)) * CELL_SIZE)) - stamp.get_width() / 2
			var py := int(round((float(d["y"]) + randf_range(-0.25, 0.25)) * CELL_SIZE)) - stamp.get_height() / 2
			_stamp_masked(stamp, px, py)
		elif d["type"] == "scorch" and _scorch_img != null:
			var px := int(round(float(d["x"]) * CELL_SIZE)) - _scorch_img.get_width() / 2
			var py := int(round(float(d["y"]) * CELL_SIZE)) - _scorch_img.get_height() / 2
			_stamp_masked(_scorch_img, px, py)
	sim.pending_decals.clear()
	if _floor_dirty:
		_floor_tex.update(_floor_img)
		_floor_dirty = false


# @GeneratedBy:AI
func _stamp_masked(stamp: Image, dst_x: int, dst_y: int) -> void:
	if _floor_img == null:
		return
	var fw := _floor_img.get_width()
	var fh := _floor_img.get_height()
	var sw := stamp.get_width()
	var sh := stamp.get_height()
	var x0 := maxi(0, dst_x)
	var y0 := maxi(0, dst_y)
	var x1 := mini(fw, dst_x + sw)
	var y1 := mini(fh, dst_y + sh)
	if x0 >= x1 or y0 >= y1:
		return
	for y in range(y0, y1):
		var sy := y - dst_y
		for x in range(x0, x1):
			if _decal_mask_img != null and _decal_mask_img.get_pixel(x, y).a < 0.5:
				continue
			var sc := stamp.get_pixel(x - dst_x, sy)
			if sc.a <= 0.02:
				continue
			var dc := _floor_img.get_pixel(x, y)
			var out_c := dc.blend(sc)
			out_c.a = 1.0
			_floor_img.set_pixel(x, y, out_c)
	_floor_dirty = true


# @GeneratedBy:AI
func _draw() -> void:
	if sim == null or _floor_tex == null:
		return
	consume_decals()

	if sim.is_split_screen():
		draw_rect(Rect2(0, 0, 640, 480), Color(0.08, 0.08, 0.08, 1.0), true)
		if _dm_left_view != null:
			_dm_left_view.visible = true
			_dm_right_view.visible = true
			_dm_left_view.queue_redraw()
			_dm_right_view.queue_redraw()
	else:
		if _dm_left_view != null:
			_dm_left_view.visible = false
			_dm_right_view.visible = false
		draw_viewport_plane_on(self, sim.camera_rect, Vector2.ZERO, 1.0)
		for p in sim.players:
			draw_single_player_hud_on(self, p, sim.camera_rect, Vector2.ZERO, 1.0)

	if _hud_overlay != null:
		_hud_overlay.queue_redraw()


# @GeneratedBy:AI
func draw_top_overlays_on(canvas: CanvasItem) -> void:
	if sim == null:
		return
	if sim.is_split_screen():
		canvas.draw_line(Vector2(320, 80), Vector2(320, 400), Color.BLACK, 2.0)

	# Explosion brightness flash (exact CWorld.Process_Brightness)
	if sim.brightness > 0.05 and SaveData.high_detail:
		canvas.draw_rect(Rect2(0, 0, 640, 480), Color(1.0, 1.0, 1.0, clampf(sim.brightness * 0.45, 0.0, 0.6)), true)

	_draw_overlay_hud_on(canvas)


# @GeneratedBy:AI
func draw_viewport_plane_on(canvas: CanvasItem, cam: Rect2, screen_off: Vector2, scalar: float) -> void:
	var shake_cam := Vector2(round(cam.position.x + sim.shake.x), round(cam.position.y + sim.shake.y))
	var src_rect := Rect2(shake_cam, cam.size)
	var dst_rect := Rect2(screen_off, cam.size * scalar)

	# 1) Floor bitmap with permanent blood & scorch decals
	canvas.draw_texture_rect_region(_floor_tex, dst_rect, src_rect)

	# 2) Y-sorted Things inside visible area (exact CMap.Draw order)
	var visible_things: Array = []
	var pad := 96.0
	for t in sim.things:
		if not bool(t.get("visible", true)):
			continue
		if t["class_id"] == "explosion" and not bool(t.get("detonated", false)):
			continue
		var wx: float = float(t["x"]) * CELL_SIZE
		var wy: float = float(t["y"]) * CELL_SIZE
		if wx < shake_cam.x - pad or wx > shake_cam.x + cam.size.x + pad:
			continue
		if wy < shake_cam.y - pad or wy > shake_cam.y + cam.size.y + pad:
			continue
		var sort_y: float = floor(float(t["y"])) if (int(t["flags"]) & WorldSim.FLAG_SORT_FLOOR) != 0 else float(t["y"])
		visible_things.append([sort_y, int(t["uid"]), t])

	visible_things.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		return a[1] < b[1]
	)

	var tracers: Array = []
	for item in visible_things:
		var t: Dictionary = item[2]
		var cid: String = t["class_id"]
		if cid == "bullet" or cid == "railgun":
			tracers.append(t)
			continue
		_draw_thing_on(canvas, t, shake_cam, screen_off, scalar)

	# 3) Bullet tracers & Railgun beams (exact mcScratch / CDrawPrimitive_Line)
	for tr in tracers:
		if not bool(tr.get("inited", false)):
			continue
		var p1 := _world_to_vp(float(tr["x"]), float(tr["y"]), float(tr["z"]), shake_cam, screen_off, scalar)
		var p2 := _world_to_vp(float(tr["dest_x"]), float(tr["dest_y"]), float(tr["dest_z"]), shake_cam, screen_off, scalar)
		if tr["class_id"] == "bullet":
			canvas.draw_line(p1, p2, Color(0.84, 0.84, 0.84, 0.34), maxf(0.5, 0.55 * scalar), true)
		else:
			canvas.draw_line(p1, p2, Color(0.6, 0.4, 1.0, 0.56), maxf(1.5, 2.0 * scalar), true)

	# 4) Wall overhang cover (bmCover) on top of actors!
	if _cover_tex != null:
		canvas.draw_texture_rect_region(_cover_tex, dst_rect, src_rect)


# @GeneratedBy:AI
func _world_to_vp(fx: float, fy: float, fz: float, shake_cam: Vector2, screen_off: Vector2, scalar: float) -> Vector2:
	var sx := fx * CELL_SIZE - shake_cam.x
	var sy := (fy + fz * AssetDB.p_factor) * CELL_SIZE - shake_cam.y
	return screen_off + Vector2(sx, sy) * scalar


# @GeneratedBy:AI
func _draw_thing_on(canvas: CanvasItem, t: Dictionary, shake_cam: Vector2, screen_off: Vector2, scalar: float) -> void:
	var cid: String = t["class_id"]
	var pos := _world_to_vp(float(t["x"]), float(t["y"]), float(t["z"]), shake_cam, screen_off, scalar)
	var col := Color(1.0, 1.0, 1.0, clampf(float(t.get("alpha", 1.0)), 0.0, 1.0))

	if cid == "player" or cid == "zombie" or cid == "devil":
		_draw_actor_on(canvas, t, pos, scalar, col)
		return

	var sp_key := ""
	var f_idx := 0
	var rot := 0.0
	match cid:
		"barrel":
			sp_key = "barrel"
		"fake_wall":
			sp_key = "fake_wall"
			f_idx = int(t.get("sprite_frame", 0))
		"mine":
			sp_key = "mine"
			f_idx = int(floor(float(t.get("sprite_frame", 0.0)))) % 2
		"chargepack":
			sp_key = "chargepack"
			f_idx = int(floor(float(t.get("sprite_frame", 0.0)))) % 2
		"pickup":
			sp_key = "pickup"
		"grenade":
			sp_key = "grenade"
		"cluster_shell":
			sp_key = "cluster_shell"
		"rocket":
			sp_key = "rocket"
			f_idx = int(floor(float(t.get("sprite_frame", 0.0)))) % 3
			rot = float(t["angle"])
		"fireball":
			sp_key = "fireball"
			f_idx = int(floor(float(t.get("sprite_frame", 0.0)))) % 16
			if bool(t.get("tint_green", false)):
				col = Color(0.45, 1.0, 0.35, col.a)
		"explosion":
			sp_key = "explosion"
			f_idx = clampi(int(floor(float(t.get("sprite_frame", 0.0)))), 0, 17)
			if bool(t.get("tint_green", false)):
				col = Color(0.55, 1.0, 0.42, col.a)
		"muzzle_flash":
			sp_key = str(t["sprite_key"])
			f_idx = int(round(WorldSim.wrap_angle(float(t["angle"])) / (TAU / 8.0))) % 8
			rot = 0.0
		"bullet_hit", "smoke_cloud", "rocket_smoke":
			sp_key = str(t["sprite_key"])
			f_idx = int(floor(float(t.get("sprite_frame", 0.0))))
		_:
			return

	var sm := AssetDB.get_sprite_meta(sp_key)
	if sm.is_empty():
		return
	var tex := AssetDB.get_tex(sm["sheet"])
	if tex == null:
		return
	var cw: int = int(sm["cell_w"])
	var ch: int = int(sm["cell_h"])
	var nf: int = maxi(1, int(sm["frames"]))
	f_idx = clampi(f_idx, 0, nf - 1)
	var src := Rect2(float(f_idx * cw), 0.0, float(cw), float(ch))
	var dx: float = float(sm["dx"])
	var dy: float = float(sm["dy"])

	if absf(rot) > 0.001:
		canvas.draw_set_transform(pos, rot, Vector2(scalar, scalar))
		canvas.draw_texture_rect_region(tex, Rect2(dx, dy, float(cw), float(ch)), src, col)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var dst := Rect2(pos + Vector2(dx, dy) * scalar, Vector2(float(cw), float(ch)) * scalar)
		canvas.draw_texture_rect_region(tex, dst, src, col)


# @GeneratedBy:AI
func _draw_actor_on(canvas: CanvasItem, t: Dictionary, pos: Vector2, scalar: float, col: Color) -> void:
	var anim := AssetDB.get_actor_anim(t["actor_id"], t["anim_key"])
	if anim.is_empty():
		return
	var tex := AssetDB.get_tex(anim["sheet"])
	if tex == null:
		return
	var n_dirs: int = int(anim["dirs"])
	var d_idx := int(round(WorldSim.wrap_angle(float(t["angle"])) / (TAU / float(n_dirs)))) % n_dirs
	var seq: Array = anim["seq"]
	var s_idx := int(floor(float(t["anim_frame"]))) % maxi(1, seq.size())
	var raw_f: int = int(seq[s_idx])
	var cw: int = int(anim["cell_w"])
	var ch: int = int(anim["cell_h"])
	var fmeta: Dictionary = anim["frames"][d_idx][raw_f]
	var fw: float = float(fmeta["w"])
	var fh: float = float(fmeta["h"])
	var dx: float = float(fmeta["dx"])
	var dy: float = float(fmeta["dy"])

	var src := Rect2(float(raw_f * cw), float(d_idx * ch), fw, fh)
	var dst := Rect2(pos + Vector2(dx, dy) * scalar, Vector2(fw, fh) * scalar)
	canvas.draw_texture_rect_region(tex, dst, src, col)


# =====================================================================
# In-Game HUD (exact 1:1 CHud.as / Hud.ScoreTotal / HUD.Player)
# =====================================================================

# @GeneratedBy:AI
func draw_single_player_hud_on(canvas: CanvasItem, p: Dictionary, cam: Rect2, screen_off: Vector2, scalar: float) -> void:
	if not bool(p.get("visible", true)) or (int(p["flags"]) & WorldSim.FLAG_DEAD) != 0:
		return
	var shake_cam := Vector2(round(cam.position.x + sim.shake.x), round(cam.position.y + sim.shake.y))
	var pos := _world_to_vp(float(p["x"]), float(p["y"]), float(p["z"]), shake_cam, screen_off, scalar)
	var w: Dictionary = p["weapons"][p["current_weapon"]]
	var ammo: int = int(w["ammo"])
	var txt: String = str(w["short"]) + ("" if ammo == UpgradesSystem.INFINITE_AMMO else ":" + str(ammo))
	var hp_ratio := clampf(float(p["life"]) / maxf(1.0, float(p["max_life"])), 0.0, 1.0)

	# Exact HUD.Player offsets: mcLife at (1, -57.4), mcAmmo at (0, -65.9)
	var bar_w := 34.0 * scalar
	var bar_h := 5.5 * scalar
	var bar_pos := Vector2(round(pos.x - bar_w * 0.5), round(pos.y - 54.0 * scalar))

	# Snap text position to integer pixels & use slimmer crisp 1px outline matching Ruffle Shotgun:39!
	var text_pos := Vector2(round(pos.x - 46.0), round(bar_pos.y - 3.5))
	var fsz := maxi(9, int(round(12.0 * scalar)))
	_draw_crisp_hud_label_on(canvas, text_pos, txt, 92.0, fsz, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	# Optional compact tag above weapon name for AI Bots and TDM teams
	var tag := str(p.get("bot_label", ""))
	if not tag.is_empty():
		var tag_col := Color(0.45, 0.95, 1.0)
		if sim.arena_mode == "TDM":
			tag_col = Color(1.0, 0.35, 0.35) if int(p.get("team_id", 1)) == 1 else Color(0.42, 0.72, 1.0)
		elif sim.arena_mode == "FFA":
			tag_col = Color(1.0, 0.92, 0.42) if not bool(p.get("is_bot", false)) else Color(0.75, 0.95, 0.65)
		var tag_fsz := maxi(8, int(round(10.0 * scalar)))
		_draw_crisp_hud_label_on(canvas, Vector2(round(pos.x - 46.0), round(text_pos.y - 11.5 * scalar)), tag, 92.0, tag_fsz, tag_col, HORIZONTAL_ALIGNMENT_CENTER)

	canvas.draw_rect(Rect2(bar_pos.x - 1.0, bar_pos.y - 1.0, bar_w + 2.0, bar_h + 2.0), Color.BLACK, true)
	canvas.draw_rect(Rect2(bar_pos.x, bar_pos.y, bar_w, bar_h), Color(0.18, 0.05, 0.05, 1.0), true)
	var fill_col := Color(0.08, 0.92, 0.08) if hp_ratio > 0.5 else (Color(0.95, 0.82, 0.08) if hp_ratio > 0.25 else Color(0.95, 0.14, 0.10))
	canvas.draw_rect(Rect2(bar_pos.x, bar_pos.y, bar_w * hp_ratio, bar_h), fill_col, true)


# @GeneratedBy:AI
func _draw_overlay_hud_on(canvas: CanvasItem) -> void:
	# Floating +score popups
	for fs in sim.floating_scores:
		var p: Vector2 = fs["pos"]
		var a := clampf((p.y - 40.0) / 100.0, 0.0, 1.0) if p.y < 140.0 else 1.0
		_draw_outlined_text_on(canvas, Vector2(p.x - 44.0, p.y), fs["text"], 88.0, 13, Color(1.0, 1.0, 1.0, a), HORIZONTAL_ALIGNMENT_CENTER, 1.3)

	# Bottom rising messages
	var now_ms := Time.get_ticks_msec()
	for m in sim.hud_messages:
		var age := now_ms - int(m["created_ms"])
		var a := 1.0 if age < 2500 else clampf(1.0 - float(age - 2500) / 500.0, 0.0, 1.0)
		var col: Color = m["color"]
		col.a = a
		var p: Vector2 = m["pos"]
		_draw_outlined_text_on(canvas, Vector2(p.x - 240.0, p.y), m["text"], 480.0, 14, col, HORIZONTAL_ALIGNMENT_CENTER, 1.4)

	if sim.game_mode == "DeathMatch":
		_draw_dm_top_bar_on(canvas)
	else:
		_draw_score_top_bar_on(canvas)


# @GeneratedBy:AI
func _draw_score_top_bar_on(canvas: CanvasItem) -> void:
	# Exact 1:1 Hud.ScoreTotal (Sprite 54 + 101-frame DefineSprite_53 mcTimer!)
	var score_str := "%012d" % sim.total_score
	_draw_outlined_text_on(canvas, Vector2(170.0, 27.0), score_str, 300.0, 27, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 2.0)

	# Exact 101-frame original Flash mcTimer U-track + sliding dot (white -> pink -> bright red!)
	var mult := sim.upgrades.multiplier
	var ratio := sim.upgrades.get_multiplier_ratio()
	var frame_idx := clampi(int(floor(ratio * 100.0)), 0, 100)
	var timer_center := Vector2(408.0, 44.0)
	if _timer_sheet_tex != null:
		var col_i := frame_idx % TIMER_COLS
		var row_i := frame_idx / TIMER_COLS
		var src := Rect2(float(col_i * TIMER_CELL_W), float(row_i * TIMER_CELL_H), float(TIMER_CELL_W), float(TIMER_CELL_H))
		var dst := Rect2(timer_center.x - float(TIMER_CELL_W) * 0.5, timer_center.y - float(TIMER_CELL_H) * 0.5, float(TIMER_CELL_W), float(TIMER_CELL_H))
		canvas.draw_texture_rect_region(_timer_sheet_tex, dst, src)

	var mult_str := "x%d" % mult
	_draw_outlined_text_on(canvas, Vector2(timer_center.x - 36.0, timer_center.y + 5.0), mult_str, 72.0, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 1.6)


# @GeneratedBy:AI
func _draw_dm_top_bar_on(canvas: CanvasItem) -> void:
	if sim.is_arena_extended():
		var target := sim.arena_target_score
		if sim.arena_mode == "TDM":
			var r_sc := int(sim.arena_scores.get(1, 0))
			var b_sc := int(sim.arena_scores.get(2, 0))
			var r_wh := int(floor(float(sim.arena_wheels.get(1, 0.0))))
			var b_wh := int(floor(float(sim.arena_wheels.get(2, 0.0))))
			_draw_outlined_text_on(canvas, Vector2(18, 30), "RED  %03d (+%d/s)" % [r_sc, r_wh], 230.0, 18, Color(1.0, 0.42, 0.42), HORIZONTAL_ALIGNMENT_LEFT, 1.8)
			_draw_outlined_text_on(canvas, Vector2(230, 30), "TARGET %d" % target, 180.0, 15, Color(1.0, 0.95, 0.65), HORIZONTAL_ALIGNMENT_CENTER, 1.6)
			_draw_outlined_text_on(canvas, Vector2(392, 30), "(+%d/s) %03d  BLUE" % [b_wh, b_sc], 230.0, 18, Color(0.45, 0.78, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 1.8)
		else:
			# FFA multi-bot leaderboard (top 3 contenders)
			var board: Array = []
			for p in sim.players:
				var k := int(p["player_index"])
				var lbl := str(p.get("bot_label", "P%d" % (k + 1)))
				board.append({"lbl": lbl, "sc": int(sim.arena_scores.get(k, 0)), "wh": int(floor(float(sim.arena_wheels.get(k, 0.0))))})
			board.sort_custom(func(a, b): return int(a["sc"]) > int(b["sc"]))
			var parts: Array[String] = []
			for i in range(mini(3, board.size())):
				var e: Dictionary = board[i]
				parts.append("%s:%d(+%d/s)" % [e["lbl"], e["sc"], e["wh"]])
			var hdr := "   |   ".join(parts)
			_draw_outlined_text_on(canvas, Vector2(10, 26), hdr, 620.0, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 1.6)
			_draw_outlined_text_on(canvas, Vector2(200, 46), "FFA ARENA  •  TARGET %d" % target, 240.0, 12, Color(1.0, 0.92, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 1.3)
		var footer := "[TAB] SWITCH SIDES  •  [P] PAUSE" if sim.is_split_screen() else "KILL: PLAYER +20 / DEVIL +5 / ZOMBIE +1  •  [P] PAUSE"
		_draw_outlined_text_on(canvas, Vector2(80, 456), footer, 480.0, 11, Color(0.88, 0.88, 0.88), HORIZONTAL_ALIGNMENT_CENTER, 1.2)
		return

	var target := WorldSim.DM_KILL_TARGETS[clampi(SaveData.game_amount, 0, 3)]
	var left_name := "PLAYER 1" if SaveData.dm_view_side == 0 else "PLAYER 2"
	var right_name := "PLAYER 2" if SaveData.dm_view_side == 0 else "PLAYER 1"
	var left_frags := sim.p2_deaths if SaveData.dm_view_side == 0 else sim.p1_deaths
	var right_frags := sim.p1_deaths if SaveData.dm_view_side == 0 else sim.p2_deaths

	_draw_outlined_text_on(canvas, Vector2(16, 44), "%s  %02d / %02d" % [left_name, left_frags, target], 280.0, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 1.8)
	_draw_outlined_text_on(canvas, Vector2(344, 44), "%s  %02d / %02d" % [right_name, right_frags, target], 280.0, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 1.8)
	_draw_outlined_text_on(canvas, Vector2(160, 448), "[TAB] SWITCH SIDES    •    [P] PAUSE", 320.0, 12, Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 1.2)


# @GeneratedBy:AI
func _draw_crisp_hud_label_on(canvas: CanvasItem, pos: Vector2, txt: String, width: float, fsize: int, col: Color, align: HorizontalAlignment) -> void:
	var shadow := Color(0.0, 0.0, 0.0, col.a * 0.92)
	var offs := [
		Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0),
	]
	for o in offs:
		canvas.draw_string(_hud_player_font, pos + o, txt, align, width, fsize, shadow)
	canvas.draw_string(_hud_player_font, pos, txt, align, width, fsize, col)


# @GeneratedBy:AI
func _draw_outlined_text_on(canvas: CanvasItem, pos: Vector2, txt: String, width: float, fsize: int, col: Color, align: HorizontalAlignment, thick: float = 1.4) -> void:
	var shadow := Color(0.0, 0.0, 0.0, col.a)
	var offs := [
		Vector2(-thick, 0), Vector2(thick, 0), Vector2(0, -thick), Vector2(0, thick),
		Vector2(-thick, -thick), Vector2(thick, -thick), Vector2(-thick, thick), Vector2(thick, thick),
	]
	for o in offs:
		canvas.draw_string(_bold_font, pos + o, txt, align, width, fsize, shadow)
	canvas.draw_string(_bold_font, pos, txt, align, width, fsize, col)
