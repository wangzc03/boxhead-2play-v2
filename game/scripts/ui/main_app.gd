# @GeneratedBy:AI
extends Node

const GITHUB_REPO_URL: String = "https://github.com/wangzc03/boxhead-2play-godot"
const BUILD_VERSION_TEXT: String = "Boxhead: 2Play Rooms (Godot 4.7.2): Remake.V1.0 (15/12/2026 - Vibecoding)"

const END_TAUNTS: Array[String] = [
	"YOU WERE EATEN!",
	"DEATH!",
	"WIMPISH!",
	"YOUR HEAD WAS RIPPED OFF!",
	"GAME OVER!",
	"LOSER!",
	"BLED TO DEATH",
	"DRAINED OF BLOOD",
]

var renderer: WorldRenderer
var sim: WorldSim = null
var ui_layer: CanvasLayer
var ui_root: Control

var app_state: String = "PRELOADER" # PRELOADER, INTRO, MAIN, SELECT, GAME, DEBRIEF, DEBRIEF_WINNER
var current_mode: String = "Single"
var _sim_accum: float = 0.0
var _rebind_player: int = 0
var _rebind_action: String = ""
var _rebind_label: Label = null
var _pause_overlay: Control = null
var _intro_view: IntroPlayerView = null
var _preloader_elapsed: float = 0.0
var _preloader_fill: ColorRect = null
var _preloader_lbl: Label = null
var _preloader_done: bool = false
var _trans_layer: CanvasLayer = null
var _trans_rect: TextureRect = null
var _trans_alpha: float = 0.0
var _is_transitioning: bool = false

var _font_reg: Font
var _font_bold: Font
var _font_xbold: Font
var _font_italic: Font
var _font_pause_reg: Font
var _font_pause_bold: Font
var _font_calibri_reg: Font
var _font_calibri_bold: Font
var _font_calibri_italic: Font
var _font_calibri_bold_italic: Font
var _font_rounded: Font


# @GeneratedBy:AI
class IntroPlayerView extends Control:
	signal finished
	const LOGO_FX_SHADER := """
shader_type canvas_item;
uniform float alpha_val = 1.0;
uniform float blur_px = 0.0;
uniform float glow_px = 0.0;
uniform float glow_str = 0.0;

void fragment() {
	if (alpha_val <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 col = vec4(0.0);
		if (blur_px <= 0.08) {
			col = texture(TEXTURE, UV);
		} else {
			// Smooth 7x7 Gaussian blur matching Flash BlurFilter
			float rad = blur_px * 1.35;
			float wsum = 0.0;
			for (int x = -3; x <= 3; x++) {
				for (int y = -3; y <= 3; y++) {
					float d2 = float(x * x + y * y);
					float w = exp(-0.18 * d2);
					vec2 off = vec2(float(x), float(y)) * px * rad;
					vec2 suv = UV + off;
					vec4 s = (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0) ? texture(TEXTURE, suv) : vec4(0.0);
					col += s * w;
					wsum += w;
				}
			}
			col /= wsum;
		}

		if (glow_px > 0.1 && glow_str > 0.02) {
			float grad = glow_px * 1.6;
			float ga = 0.0;
			float gw = 0.0;
			for (int x = -2; x <= 2; x++) {
				for (int y = -2; y <= 2; y++) {
					float w = exp(-0.28 * float(x * x + y * y));
					vec2 suv = UV + vec2(float(x), float(y)) * px * grad;
					float a = (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0) ? texture(TEXTURE, suv).a : 0.0;
					ga += a * w;
					gw += w;
				}
			}
			float glow_a = clamp((ga / gw) * min(1.8, glow_str), 0.0, 1.0);
			float out_a = col.a + glow_a * (1.0 - col.a);
			vec3 out_rgb = out_a > 0.001 ? (col.rgb * col.a + vec3(1.0) * glow_a * (1.0 - col.a)) / out_a : vec3(0.0);
			col = vec4(out_rgb, out_a);
		}
		COLOR = vec4(col.rgb, col.a * alpha_val);
	}
}
"""
	static var _logo_shader: Shader = null
	var _seqs: Array = []
	var _seq_idx: int = 0
	var _elapsed: float = 0.0
	var _last_frame: int = 0
	var _sheet_cache: Dictionary = {}
	var _logo_rect: TextureRect = null
	var _logo_mat: ShaderMaterial = null

	# @GeneratedBy:AI
	func setup(meta: Dictionary) -> void:
		_seqs = meta.get("sequences", [])
		_seq_idx = 0
		_elapsed = 0.0
		_last_frame = 0
		_sheet_cache.clear()
		for seq in _seqs:
			if str(seq.get("mode", "")) == "shader_logo":
				var lp: String = str(seq.get("logo_path", ""))
				if not lp.is_empty():
					_sheet_cache[lp] = AssetDB.get_tex(lp)
			for sh in seq.get("sheets", []):
				var p: String = str(sh["path"])
				_sheet_cache[p] = AssetDB.get_tex(p)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

		if _logo_shader == null:
			_logo_shader = Shader.new()
			_logo_shader.code = LOGO_FX_SHADER
		_logo_mat = ShaderMaterial.new()
		_logo_mat.shader = _logo_shader
		_logo_rect = TextureRect.new()
		_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_logo_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_logo_rect.material = _logo_mat
		_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_logo_rect.visible = false
		add_child(_logo_rect)

		_sync_visuals()
		queue_redraw()

	# @GeneratedBy:AI
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			SoundManager.stop_all()
			finished.emit()

	# @GeneratedBy:AI
	func _process(delta: float) -> void:
		if _seq_idx >= _seqs.size():
			finished.emit()
			return
		var seq: Dictionary = _seqs[_seq_idx]
		var fps: float = maxf(1.0, float(seq.get("fps", 25.0)))
		var total_f: int = int(seq.get("total_frames", 1))
		_elapsed += delta
		var cur_f := mini(total_f, int(floor(_elapsed * fps)) + 1)
		if cur_f > _last_frame:
			var snds: Array = seq.get("sounds", [])
			for f in range(_last_frame + 1, cur_f + 1):
				for s in snds:
					if int(s["frame"]) == f:
						SoundManager.play_sfx(str(s["sfx"]))
			_last_frame = cur_f
			_sync_visuals()
			queue_redraw()
		if cur_f >= total_f:
			_seq_idx += 1
			_elapsed = 0.0
			_last_frame = 0
			if _seq_idx >= _seqs.size():
				finished.emit()
			else:
				_sync_visuals()
				queue_redraw()

	# @GeneratedBy:AI
	func _sync_visuals() -> void:
		if _logo_rect == null:
			return
		if _seq_idx >= _seqs.size():
			_logo_rect.visible = false
			return
		var seq: Dictionary = _seqs[_seq_idx]
		if str(seq.get("mode", "")) == "shader_logo":
			var lp: String = str(seq.get("logo_path", ""))
			var tex: Texture2D = _sheet_cache.get(lp, null)
			var sframes: Array = seq.get("shader_frames", [])
			if tex == null or sframes.is_empty():
				_logo_rect.visible = false
				return
			var f_idx := clampi(_last_frame - 1, 0, sframes.size() - 1)
			var st: Array = sframes[f_idx]
			var dw: float = float(seq.get("display_w", 300.0))
			var dh: float = float(seq.get("display_h", 100.0))
			var cx: float = float(seq.get("center_x", 320.0))
			var cy: float = float(seq.get("center_y", 240.0))
			_logo_rect.texture = tex
			_logo_rect.position = Vector2(cx - dw * 0.5, cy - dh * 0.5)
			_logo_rect.size = Vector2(dw, dh)
			_logo_mat.set_shader_parameter("alpha_val", float(st[0]))
			_logo_mat.set_shader_parameter("blur_px", float(st[1]))
			_logo_mat.set_shader_parameter("glow_px", float(st[2]))
			_logo_mat.set_shader_parameter("glow_str", float(st[3]))
			_logo_rect.visible = float(st[0]) > 0.002
		else:
			_logo_rect.visible = false

	# @GeneratedBy:AI
	func _draw() -> void:
		# Exact Shape 161 black intro background
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK, true)
		if _seq_idx >= _seqs.size():
			return
		var seq: Dictionary = _seqs[_seq_idx]
		if str(seq.get("mode", "")) == "shader_logo":
			return
		var fmap: Array = seq.get("frame_map", [])
		if fmap.is_empty():
			return
		var f_idx := clampi(_last_frame - 1, 0, fmap.size() - 1)
		var uniq_idx: int = int(fmap[f_idx])
		var per_sheet: int = int(seq.get("per_sheet", 16))
		var s_idx := uniq_idx / per_sheet
		var local_i := uniq_idx % per_sheet
		var sheets: Array = seq.get("sheets", [])
		if s_idx >= sheets.size():
			return
		var sh: Dictionary = sheets[s_idx]
		var tex: Texture2D = _sheet_cache.get(str(sh["path"]), null)
		if tex == null:
			return
		var max_cols: int = int(seq.get("max_cols", 4))
		var cw: float = float(seq.get("cell_w", 64))
		var ch: float = float(seq.get("cell_h", 64))
		var c := local_i % max_cols
		var r := local_i / max_cols
		var src := Rect2(float(c) * cw, float(r) * ch, cw, ch)
		var cx: float = float(seq.get("center_x", 320.0))
		var cy: float = float(seq.get("center_y", 240.0))
		var dst := Rect2(cx - cw * 0.5, cy - ch * 0.5, cw, ch)
		draw_texture_rect_region(tex, dst, src)


# @GeneratedBy:AI
class MainMenuJitterBtn extends TextureRect:
	signal pressed
	const JITTER_SHADER_CODE := """
shader_type canvas_item;
uniform float hovered = 0.0;
uniform vec2 shadow_off = vec2(0.0);
uniform vec2 blur_rad = vec2(0.0);

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (hovered < 0.5) {
		vec4 c = texture(TEXTURE, UV);
		COLOR = vec4(c.rgb, c.a * 0.50);
	} else {
		// 1) Soft 5x5 Gaussian-weighted DropShadowFilter(blur=4, dist=rand*3, angle=rand*360)
		float sh_a = 0.0;
		float sh_w = 0.0;
		for (int x = -2; x <= 2; x++) {
			for (int y = -2; y <= 2; y++) {
				float w = exp(-0.35 * float(x * x + y * y));
				vec2 suv = UV - shadow_off * px + vec2(float(x), float(y)) * px * 2.2;
				float a = (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0) ? texture(TEXTURE, suv).a : 0.0;
				sh_a += a * w;
				sh_w += w;
			}
		}
		sh_a = clamp((sh_a / sh_w) * 0.72, 0.0, 1.0);
		vec4 sh_col = vec4(0.0, 0.0, 0.0, sh_a);

		// 2) Soft 3x3 BlurFilter(rand*2, rand*2) on stationary foreground text!
		vec4 fg = vec4(0.0);
		float fg_w = 0.0;
		for (int x = -1; x <= 1; x++) {
			for (int y = -1; y <= 1; y++) {
				float w = (x == 0 && y == 0) ? 2.0 : 1.0;
				vec2 fuv = UV + vec2(float(x) * blur_rad.x, float(y) * blur_rad.y) * px;
				vec4 s = (fuv.x >= 0.0 && fuv.x <= 1.0 && fuv.y >= 0.0 && fuv.y <= 1.0) ? texture(TEXTURE, fuv) : vec4(0.0);
				fg += s * w;
				fg_w += w;
			}
		}
		fg /= fg_w;

		// Alpha composite foreground over soft shadow
		float out_a = fg.a + sh_col.a * (1.0 - fg.a);
		vec3 out_rgb = out_a > 0.001 ? (fg.rgb * fg.a + sh_col.rgb * sh_col.a * (1.0 - fg.a)) / out_a : vec3(0.0);
		COLOR = vec4(out_rgb, out_a);
	}
}
"""
	static var _shared_shader: Shader = null
	var _hovered: bool = false
	var _accum: float = 0.0
	var _mat: ShaderMaterial

	# @GeneratedBy:AI
	func _init(p_tex: Texture2D) -> void:
		texture = p_tex
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_SCALE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if _shared_shader == null:
			_shared_shader = Shader.new()
			_shared_shader.code = JITTER_SHADER_CODE
		_mat = ShaderMaterial.new()
		_mat.shader = _shared_shader
		_mat.set_shader_parameter("hovered", 0.0)
		material = _mat

		mouse_entered.connect(func():
			set_hovered(true)
		)
		mouse_exited.connect(func():
			set_hovered(false)
		)

	# @GeneratedBy:AI
	func set_hovered(state: bool) -> void:
		_hovered = state
		_mat.set_shader_parameter("hovered", 1.0 if _hovered else 0.0)
		if _hovered:
			_randomize_fx()
		else:
			_mat.set_shader_parameter("shadow_off", Vector2.ZERO)
			_mat.set_shader_parameter("blur_rad", Vector2.ZERO)

	# @GeneratedBy:AI
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pressed.emit()

	# @GeneratedBy:AI
	func _process(delta: float) -> void:
		if not _hovered:
			return
		_accum += delta
		if _accum >= 0.04: # Exact 25Hz Flash onEnterFrame!
			_accum = 0.0
			_randomize_fx()

	# @GeneratedBy:AI
	func _randomize_fx() -> void:
		# Exact CScreen_Main.as L53: DropShadowFilter(random*3, random(360)) + BlurFilter(random*2, random*2)
		# Note: texture is 2x resolution, so 1px stage = 2px texels
		var ang := randf() * TAU
		var dist := randf() * 6.0
		_mat.set_shader_parameter("shadow_off", Vector2(cos(ang) * dist, sin(ang) * dist))
		_mat.set_shader_parameter("blur_rad", Vector2(randf() * 2.8, randf() * 2.8))


# @GeneratedBy:AI
class TriangleArrowBtn extends Button:
	var pointing_right: bool = true
	var _hovered: bool = false

	# @GeneratedBy:AI
	func _init(is_right: bool = true) -> void:
		pointing_right = is_right
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)
		mouse_entered.connect(func(): _hovered = true; queue_redraw())
		mouse_exited.connect(func(): _hovered = false; queue_redraw())

	# @GeneratedBy:AI
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pad := 3.0
		var pts: PackedVector2Array
		if pointing_right:
			pts = PackedVector2Array([
				Vector2(pad, pad),
				Vector2(w - pad, h * 0.5),
				Vector2(pad, h - pad),
			])
		else:
			pts = PackedVector2Array([
				Vector2(w - pad, pad),
				Vector2(pad, h * 0.5),
				Vector2(w - pad, h - pad),
			])
		var sh_pts := PackedVector2Array()
		for p in pts:
			sh_pts.append(p + Vector2(2.0, 2.5))
		draw_colored_polygon(sh_pts, Color(0.0, 0.0, 0.0, 0.25))
		var fill := Color(0.96, 0.72, 0.72, 1.0) if _hovered else Color.WHITE
		draw_colored_polygon(pts, fill)
		var outline := PackedVector2Array([pts[0], pts[1], pts[2], pts[0]])
		draw_polyline(outline, Color.BLACK, 1.4, true)


# @GeneratedBy:AI
class TrapezoidBanner extends Control:
	var text: String = ""
	var banner_font: Font = null

	# @GeneratedBy:AI
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var slant := 12.0
		var pts := PackedVector2Array([
			Vector2(slant, 0.0),
			Vector2(w - slant, 0.0),
			Vector2(w, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(pts, Color.WHITE)
		var top_edge := PackedVector2Array([pts[3], pts[0], pts[1], pts[2]])
		draw_polyline(top_edge, Color(0.65, 0.65, 0.65, 0.9), 1.0, true)
		if banner_font != null:
			draw_string(banner_font, Vector2(0.0, h - 5.0), text, HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(0.08, 0.08, 0.08))


# @GeneratedBy:AI
class MapCornerTab extends Control:
	var text: String = "1/18"
	var tab_font: Font = null

	# @GeneratedBy:AI
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var slant := 8.0
		var pts := PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(w, 0.0),
			Vector2(w - slant, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(pts, Color.WHITE)
		var edge := PackedVector2Array([pts[3], pts[2], pts[1]])
		draw_polyline(edge, Color(0.62, 0.62, 0.62, 0.95), 1.0, true)
		if tab_font != null:
			draw_string(tab_font, Vector2(3.0, h - 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, w - 6.0, 11, Color(0.24, 0.24, 0.24))


# @GeneratedBy:AI
func _ready() -> void:
	_apply_comfortable_43_window()
	_init_fonts()

	renderer = WorldRenderer.new()
	renderer.visible = false
	add_child(renderer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(ui_root)

	# Exact CScreen_Transition 0.40s cross-fade overlay layer
	_trans_layer = CanvasLayer.new()
	_trans_layer.layer = 100
	add_child(_trans_layer)

	_trans_rect = TextureRect.new()
	_trans_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trans_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_trans_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_trans_rect.visible = false
	_trans_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trans_layer.add_child(_trans_rect)

	_show_preloader()


# @GeneratedBy:AI
func _init_fonts() -> void:
	var f_reg := SystemFont.new()
	f_reg.font_names = PackedStringArray(["Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	f_reg.font_weight = 400
	_font_reg = f_reg

	var f_bold := SystemFont.new()
	f_bold.font_names = PackedStringArray(["Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	f_bold.font_weight = 700
	_font_bold = f_bold

	var f_xb := SystemFont.new()
	f_xb.font_names = PackedStringArray(["Arial", "Trebuchet MS", "Segoe UI", "Microsoft YaHei"])
	f_xb.font_weight = 800
	_font_xbold = f_xb

	var f_it := SystemFont.new()
	f_it.font_names = PackedStringArray(["Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	f_it.font_weight = 400
	f_it.font_italic = true
	_font_italic = f_it

	var fp_reg := SystemFont.new()
	fp_reg.font_names = PackedStringArray(["Arial", "Segoe UI", "Microsoft YaHei"])
	fp_reg.font_weight = 400
	_font_pause_reg = fp_reg

	var fp_bold := SystemFont.new()
	fp_bold.font_names = PackedStringArray(["Arial", "Segoe UI", "Microsoft YaHei"])
	fp_bold.font_weight = 700
	_font_pause_bold = fp_bold

	var fc_reg := SystemFont.new()
	fc_reg.font_names = PackedStringArray(["Calibri", "Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	fc_reg.font_weight = 400
	_font_calibri_reg = fc_reg

	var fc_bold := SystemFont.new()
	fc_bold.font_names = PackedStringArray(["Calibri", "Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	fc_bold.font_weight = 700
	_font_calibri_bold = fc_bold

	var fc_it := SystemFont.new()
	fc_it.font_names = PackedStringArray(["Calibri", "Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	fc_it.font_weight = 400
	fc_it.font_italic = true
	_font_calibri_italic = fc_it

	var fc_bi := SystemFont.new()
	fc_bi.font_names = PackedStringArray(["Calibri", "Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	fc_bi.font_weight = 700
	fc_bi.font_italic = true
	_font_calibri_bold_italic = fc_bi

	var f_rnd := SystemFont.new()
	f_rnd.font_names = PackedStringArray(["Arial Rounded MT Bold", "Trebuchet MS", "Arial", "Segoe UI", "Microsoft YaHei"])
	f_rnd.font_weight = 700
	_font_rounded = f_rnd


# @GeneratedBy:AI
func _apply_comfortable_43_window() -> void:
	# Only adjust the OS window during normal gameplay (never headless tests or capture scenes)
	if DisplayServer.get_name() == "headless":
		return
	if get_parent() != get_tree().root:
		return
	var win := get_window()
	if win == null:
		return
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	# Pick largest crisp 4:3 size up to 1024x768 (matching Ruffle desktop size!) leaving titlebar & taskbar room
	var max_h := mini(768, maxi(480, usable.size.y - 72))
	var max_w := mini(1024, maxi(640, usable.size.x - 48))
	var target_h := mini(max_h, int(floor(float(max_w) * 3.0 / 4.0)))
	var target_w := int(round(float(target_h) * 4.0 / 3.0))
	win.size = Vector2i(target_w, target_h)
	win.position = usable.position + (usable.size - win.size) / 2


# @GeneratedBy:AI
func _exit_tree() -> void:
	if sim != null:
		sim.dispose()
		sim = null


# @GeneratedBy:AI
func _transition_to(switch_cb: Callable) -> void:
	# Exact 1:1 CScreen_Transition.as: snapshot current screen -> switch underneath -> cross-fade over 0.40s (10 ticks @ 25Hz)!
	var vp := get_viewport()
	if vp != null and _trans_rect != null:
		var vp_tex := vp.get_texture()
		if vp_tex != null:
			var img := vp_tex.get_image()
			if img != null and not img.is_empty():
				_trans_rect.texture = ImageTexture.create_from_image(img)
				_trans_alpha = 1.0
				_trans_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)
				_trans_rect.visible = true
				_trans_rect.mouse_filter = Control.MOUSE_FILTER_STOP
				_is_transitioning = true
	switch_cb.call()


# @GeneratedBy:AI
func _process(delta: float) -> void:
	if _is_transitioning and _trans_rect != null:
		# Exact 10 ticks @ 25 FPS = 0.40s linear cross-fade!
		_trans_alpha = maxf(0.0, _trans_alpha - delta / 0.40)
		_trans_rect.modulate = Color(1.0, 1.0, 1.0, _trans_alpha)
		if _trans_alpha <= 0.001:
			_is_transitioning = false
			_trans_rect.visible = false
			_trans_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_trans_rect.texture = null

	if app_state == "PRELOADER":
		_update_preloader(delta)
		return

	if app_state != "GAME" or sim == null:
		return

	if sim.game_mode == "DeathMatch" and Input.is_key_pressed(KEY_TAB):
		if not get_meta("_tab_held", false):
			set_meta("_tab_held", true)
			SaveData.dm_view_side = (SaveData.dm_view_side + 1) % 2
			SaveData.save_data()
	else:
		set_meta("_tab_held", false)

	var speed_mult := 0.5 if SaveData.game_speed == 0 else float(SaveData.game_speed)
	var step_dt := 1.0 / (WorldSim.BASE_FPS * speed_mult)
	_sim_accum = minf(_sim_accum + delta, step_dt * 3.0)
	var was_paused := sim.paused
	var stepped := false
	while _sim_accum >= step_dt:
		_sim_accum -= step_dt
		sim.step_tick()
		stepped = true
		if sim.paused != was_paused:
			_sync_pause_overlay()
			was_paused = sim.paused
		if not sim.complete_state.is_empty():
			_handle_world_complete(sim.complete_state)
			return
	if stepped:
		renderer.refresh_draw()


# @GeneratedBy:AI
func _unhandled_input(event: InputEvent) -> void:
	if app_state == "PRELOADER" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_transition_to(_show_intro)
			get_viewport().set_input_as_handled()
			return
	if app_state == "INTRO" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			SoundManager.stop_all()
			_transition_to(_show_main_menu)
			get_viewport().set_input_as_handled()
			return
	if _rebind_player != 0 and event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_ESCAPE:
			_rebind_player = 0
			_rebind_action = ""
			if _rebind_label:
				_rebind_label.text = "SELECT A KEY TO CHANGE!"
			get_viewport().set_input_as_handled()
			return
		if _rebind_player == 1:
			SaveData.p1_keys[_rebind_action] = kc
		else:
			SaveData.p2_keys[_rebind_action] = kc
		SaveData.save_data()
		_rebind_player = 0
		_rebind_action = ""
		SoundManager.play_sfx("click2")
		_open_controls_modal()
		get_viewport().set_input_as_handled()


# =====================================================================
# White Boxhead 1:1 UI Helpers
# =====================================================================

# @GeneratedBy:AI
func _clear_ui() -> void:
	for c in ui_root.get_children():
		c.queue_free()
	_pause_overlay = null
	_intro_view = null
	_preloader_fill = null
	_preloader_lbl = null
	_rebind_player = 0
	_rebind_action = ""
	_rebind_label = null


# @GeneratedBy:AI
func _add_watermark_bg() -> void:
	var white := ColorRect.new()
	white.color = Color.WHITE
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(white)

	var bg_tex := AssetDB.get_ui_tex("bg_watermark.png")
	if bg_tex != null:
		var tr := TextureRect.new()
		tr.texture = bg_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui_root.add_child(tr)


# @GeneratedBy:AI
func _add_stc_credit(parent: Node) -> void:
	# Authentic 1:1 4399-era non-clickable bottom footer: More Games + Sean Cooper credit + 4 Boxhead series badges!
	# 1) Exact SWF DefineButton2_227 "More Games" (includes white star outline, white pill & drop shadow!)
	var mg_tex := AssetDB.get_ui_tex("promo_moregames.png")
	if mg_tex != null:
		var mg := TextureRect.new()
		mg.texture = mg_tex
		mg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mg.stretch_mode = TextureRect.STRETCH_SCALE
		mg.position = Vector2(-4, 312)
		mg.size = Vector2(215, 105)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(mg)

	# 2) Exact SWF DefineButton2_230 "A SEAN COOPER GAME / www.games.seantcooper.com" (dark vector + soft glow)
	var stc_tex := AssetDB.get_ui_tex("promo_stc_dark.png")
	if stc_tex != null:
		var stc := TextureRect.new()
		stc.texture = stc_tex
		stc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stc.stretch_mode = TextureRect.STRETCH_SCALE
		stc.position = Vector2(451, 368)
		stc.size = Vector2(185, 40)
		stc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(stc)

	# 3) 4 iconic Boxhead series rounded white shadowed cards along the bottom (non-clickable 4399 style!)
	var cards := [
		["promo_halloween.png", Vector2(10, 417), Vector2(148, 52), Vector2(4, -2), Vector2(140, 56)],
		["promo_rooms.png",     Vector2(167, 417), Vector2(148, 52), Vector2(4, 0),  Vector2(140, 52)],
		["promo_morerooms.png", Vector2(324, 417), Vector2(148, 52), Vector2(2, -4), Vector2(144, 58)],
		["promo_series.png",    Vector2(481, 417), Vector2(148, 52), Vector2(4, -14), Vector2(140, 66)],
	]
	for item in cards:
		var c_pos: Vector2 = item[1]
		var c_sz: Vector2 = item[2]
		var pnl := Panel.new()
		pnl.position = c_pos
		pnl.size = c_sz
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		sb.set_corner_radius_all(12)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(1, 3)
		pnl.add_theme_stylebox_override("panel", sb)
		parent.add_child(pnl)

		var tex := AssetDB.get_ui_tex(str(item[0]))
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = c_pos + item[3]
			tr.size = item[4]
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent.add_child(tr)


# =====================================================================
# -1) Preloader Screen (1:1 SWF Frame 1 Loading Screen — Godot 4 + Vibecoding)
# =====================================================================

# @GeneratedBy:AI
func _show_preloader() -> void:
	app_state = "PRELOADER"
	renderer.visible = false
	SoundManager.stop_all()
	_clear_ui()
	_preloader_elapsed = 0.0
	_preloader_done = false

	# Pure crisp white background matching SWF Frame 1
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(bg)

	# Iconic BOXHEAD 2PLAY 3D Logo centered cleanly
	var logo_tex := AssetDB.get_ui_tex("logo_boxhead_2play.png")
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.position = Vector2(104, 102)
		logo.size = Vector2(432, 180)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(logo)

	# Classic Boxhead Loading Bar (white framed box + soft drop shadow + blush-pink fill)
	var bar_box := Panel.new()
	bar_box.position = Vector2(204, 294)
	bar_box.size = Vector2(232, 23)
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color.WHITE
	bsb.border_color = Color(0.42, 0.42, 0.42, 1.0)
	bsb.set_border_width_all(1)
	bsb.shadow_color = Color(0.0, 0.0, 0.0, 0.26)
	bsb.shadow_size = 3
	bsb.shadow_offset = Vector2(1, 2)
	bar_box.add_theme_stylebox_override("panel", bsb)
	ui_root.add_child(bar_box)

	_preloader_fill = ColorRect.new()
	_preloader_fill.color = Color(0.99, 0.88, 0.90, 1.0)
	_preloader_fill.position = Vector2(1, 1)
	_preloader_fill.size = Vector2(0, 21)
	_preloader_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_box.add_child(_preloader_fill)

	_preloader_lbl = _make_label(bar_box, "LOADING", Rect2(0, 0, 232, 23), 12, Color(0.80, 0.08, 0.12), HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_bold)
	_preloader_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Bottom-center Godot Engine Icon (replaces Macromedia Flash 8 orb!)
	var godot_tex := AssetDB.get_ui_tex("icon_godot.svg")
	if godot_tex != null:
		var gi := TextureRect.new()
		gi.texture = godot_tex
		gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gi.position = Vector2(299, 372)
		gi.size = Vector2(42, 42)
		gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(gi)

	_make_label(ui_root, "THIS GAME IS DRIVEN BY GODOT 4 (VIBECODING)!", Rect2(0, 415, 640, 15), 11, Color(0.08, 0.08, 0.08), HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_bold).mouse_filter = Control.MOUSE_FILTER_IGNORE

	var gh_link := _make_text_menu_button(
		ui_root, "CLICK HERE FOR GITHUB", Rect2(200, 428, 240, 16), 11,
		func():
			SoundManager.play_sfx("click2")
			OS.shell_open(GITHUB_REPO_URL),
		Color(0.82, 0.08, 0.08), Color(1.0, 0.18, 0.18), _font_calibri_bold
	)
	gh_link.tooltip_text = GITHUB_REPO_URL

	# Exact SWF tbVersion grey footer line at bottom
	_make_label(ui_root, BUILD_VERSION_TEXT, Rect2(0, 456, 640, 18), 11, Color(0.44, 0.44, 0.44), HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_reg).mouse_filter = Control.MOUSE_FILTER_IGNORE


# @GeneratedBy:AI
func _set_preloader_progress(pct: float) -> void:
	var p := clampf(pct, 0.0, 1.0)
	if _preloader_fill != null:
		_preloader_fill.size.x = round(230.0 * p)
	if _preloader_lbl != null:
		_preloader_lbl.text = "LOADED!" if p >= 1.0 else "LOADING"


# @GeneratedBy:AI
func _update_preloader(delta: float) -> void:
	_preloader_elapsed += delta
	var load_dur := 1.15
	var hold_dur := 0.55
	var pct := clampf(_preloader_elapsed / load_dur, 0.0, 1.0)
	_set_preloader_progress(pct)
	if _preloader_elapsed >= load_dur + hold_dur and not _preloader_done:
		_preloader_done = true
		_transition_to(_show_intro)


# =====================================================================
# 0) Opening Intro Animation (1:1 Screen_Intro: Sean Cooper -> CrazyMonkeyGames)
# =====================================================================

# @GeneratedBy:AI
func _show_intro() -> void:
	app_state = "INTRO"
	renderer.visible = false
	SoundManager.stop_all()
	_clear_ui()

	var meta := AssetDB.get_intro_meta()
	if meta.is_empty() or meta.get("sequences", []).is_empty():
		_show_main_menu()
		return

	_intro_view = IntroPlayerView.new()
	_intro_view.setup(meta)
	_intro_view.finished.connect(func():
		if app_state == "INTRO":
			_transition_to(_show_main_menu)
	)
	ui_root.add_child(_intro_view)


# @GeneratedBy:AI
func _add_white_glow_stack(parent: Node, text: String, rect: Rect2, fsize: int, fnt: Font, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, radii: Array = [20, 15, 10, 6, 3], alphas: Array = [0.14, 0.24, 0.38, 0.60, 0.92]) -> void:
	# Reproduces Flash GlowFilter(white, blur=10..16, strength=3.5) with concentric soft-feathered halos!
	for i in range(mini(radii.size(), alphas.size())):
		var rad: int = int(radii[i])
		var a: float = float(alphas[i])
		var gl := _make_label(parent, text, rect, fsize, Color(1.0, 1.0, 1.0, a), align, fnt, rad, Color(1.0, 1.0, 1.0, a))
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE


# @GeneratedBy:AI
func _add_back_to_menu_tab(parent: Node, cb: Callable) -> void:
	# Exact 1:1 SWF Sprite 257/260: compact top-left grey tab (visible 104x27) + wide soft white glow behind black text!
	var pnl := Panel.new()
	pnl.position = Vector2(-10, -10)
	pnl.size = Vector2(114, 37)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.69, 0.69, 0.69, 0.96)
	sb.corner_radius_bottom_right = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(1, 2)
	var sb_h := sb.duplicate()
	sb_h.bg_color = Color(0.58, 0.58, 0.58, 0.98)
	pnl.add_theme_stylebox_override("panel", sb)
	parent.add_child(pnl)

	var txt_rect := Rect2(12, 10, 96, 25)
	_add_white_glow_stack(pnl, "Back to menu", txt_rect, 14, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [15, 11, 7, 3], [0.16, 0.28, 0.48, 0.88])
	var fg := _make_label(pnl, "Back to menu", txt_rect, 14, Color(0.04, 0.04, 0.04), HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_reg)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty := StyleBoxEmpty.new()
	hit.add_theme_stylebox_override("normal", empty)
	hit.add_theme_stylebox_override("hover", empty)
	hit.add_theme_stylebox_override("pressed", empty)
	hit.add_theme_stylebox_override("focus", empty)
	hit.mouse_entered.connect(func(): pnl.add_theme_stylebox_override("panel", sb_h))
	hit.mouse_exited.connect(func(): pnl.add_theme_stylebox_override("panel", sb))
	hit.pressed.connect(cb)
	pnl.add_child(hit)


# @GeneratedBy:AI
func _make_white_card(parent: Node, rect: Rect2, radius: int = 10, border_w: int = 2) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.border_color = Color(0.80, 0.80, 0.80, 1.0)
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(2, 4)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


# @GeneratedBy:AI
func _make_label(parent: Node, text: String, rect: Rect2, fsize: int, col: Color = Color(0.1, 0.1, 0.1), align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, fnt: Font = null, outline_px: int = 0, outline_col: Color = Color.BLACK) -> Label:
	var lbl := Label.new()
	# Set font & size BEFORE text and rect so Godot never clamps size.x to the larger default 16px font width!
	lbl.add_theme_font_override("font", fnt if fnt != null else _font_reg)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	if outline_px > 0:
		lbl.add_theme_constant_override("outline_size", outline_px)
		lbl.add_theme_color_override("font_outline_color", outline_col)
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = text
	lbl.position = rect.position
	lbl.size = rect.size
	parent.add_child(lbl)
	return lbl


# @GeneratedBy:AI
func _make_pill_button(parent: Node, text: String, rect: Rect2, fsize: int, cb: Callable, selected: bool = false, enabled: bool = true) -> Control:
	# Exact 1:1 SWF soft borderless floating white / blush-pink pill with narrower Calibri Bold outlined text!
	var bg_col := Color(0.96, 0.66, 0.67, 1.0) if selected else Color(1.0, 1.0, 1.0, 0.98)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(int(rect.size.y * 0.48))
	sb.set_content_margin_all(0)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.13)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 1)

	var sb_h := sb.duplicate()
	sb_h.bg_color = Color(0.97, 0.57, 0.59, 1.0) if selected else Color(0.97, 0.84, 0.85, 1.0)

	var pnl := Panel.new()
	pnl.position = rect.position
	pnl.size = rect.size
	pnl.add_theme_stylebox_override("panel", sb)
	parent.add_child(pnl)

	var pill_lbl := _make_label(
		pnl, text, Rect2(Vector2.ZERO, rect.size), fsize,
		Color.WHITE if enabled else Color(0.82, 0.82, 0.82),
		HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_bold, 3,
		Color(0.06, 0.06, 0.06, 1.0 if enabled else 0.4)
	)
	pill_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pill_lbl.offset_top = 1.5
	pill_lbl.offset_bottom = 1.5

	var hit := Button.new()
	hit.flat = true
	hit.disabled = not enabled
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var empty := StyleBoxEmpty.new()
	hit.add_theme_stylebox_override("normal", empty)
	hit.add_theme_stylebox_override("hover", empty)
	hit.add_theme_stylebox_override("pressed", empty)
	hit.add_theme_stylebox_override("focus", empty)
	hit.add_theme_stylebox_override("disabled", empty)
	hit.mouse_entered.connect(func():
		if enabled:
			pnl.add_theme_stylebox_override("panel", sb_h)
	)
	hit.mouse_exited.connect(func():
		pnl.add_theme_stylebox_override("panel", sb)
	)
	hit.pressed.connect(cb)
	pnl.add_child(hit)
	return pnl


# @GeneratedBy:AI
func _make_text_menu_button(parent: Node, text: String, rect: Rect2, fsize: int, cb: Callable, norm_col: Color = Color(0.55, 0.55, 0.55), hov_col: Color = Color(0.15, 0.15, 0.15), fnt: Font = null) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = rect.position
	btn.size = rect.size
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", fnt if fnt != null else _font_xbold)
	btn.add_theme_font_size_override("font_size", fsize)
	btn.add_theme_color_override("font_color", norm_col)
	btn.add_theme_color_override("font_hover_color", hov_col)
	btn.add_theme_color_override("font_pressed_color", Color(0.85, 0.10, 0.10))
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.pressed.connect(cb)
	parent.add_child(btn)
	return btn


# =====================================================================
# 1) Main Menu (1:1 Screen_Main)
# =====================================================================

# @GeneratedBy:AI
func _show_main_menu() -> void:
	app_state = "MAIN"
	renderer.visible = false
	if sim != null:
		sim.dispose()
		sim = null
	SoundManager.stop_ambience()
	_clear_ui()

	_add_watermark_bg()

	# Iconic 3D BOXHEAD 2PLAY Logo (Sprite 10)
	var logo_tex := AssetDB.get_ui_tex("logo_boxhead_2play.png")
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.position = Vector2(92, 12)
		logo.size = Vector2(456, 192)
		ui_root.add_child(logo)

	# Exact 1:1 original SWF menu text sprites (208/211/214/217) with Flash Gaussian Blur + DropShadow hover FX!
	# Includes 6px transparent pad on each side so soft DropShadow never clips at edges
	var btn_x := 198.0
	var btn_w := 246.0
	var btn_h := 37.0
	var btn_step := 33.0
	var b_specs := [
		["menu_single.png", 212.0, "Single"],
		["menu_coop.png", 212.0 + btn_step, "Coop"],
		["menu_death.png", 212.0 + btn_step * 2.0, "DeathMatch"],
		["menu_instructions.png", 212.0 + btn_step * 3.0, "Instructions"],
	]
	for spec in b_specs:
		var t_img := AssetDB.get_ui_tex(str(spec[0]))
		var jb := MainMenuJitterBtn.new(t_img)
		jb.position = Vector2(btn_x, float(spec[1]))
		jb.size = Vector2(btn_w, btn_h)
		var mode_tag: String = str(spec[2])
		jb.pressed.connect(func():
			if mode_tag == "Instructions":
				SoundManager.play_sfx("click2")
				_open_instructions_modal()
			else:
				SoundManager.play_sfx("click")
				current_mode = mode_tag
				_transition_to(_show_select_world)
		)
		ui_root.add_child(jb)

	# Tilted non-clickable "YouTube VIEW THE TRAILER" graphic on left (exact Screen_Main 203!)
	var yt_tex := AssetDB.get_ui_tex("promo_youtube.png")
	if yt_tex != null:
		var yt := TextureRect.new()
		yt.texture = yt_tex
		yt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		yt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		yt.position = Vector2(26, 228)
		yt.size = Vector2(130, 76)
		yt.pivot_offset = Vector2(65, 38)
		yt.rotation_degrees = -7.5
		yt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(yt)

	_add_stc_credit(ui_root)


# =====================================================================
# 2) Instructions Modal (CrazyMonkeyGames Guide + Vibecoding Credit + GitHub Icon)
# =====================================================================

# @GeneratedBy:AI
func _open_instructions_modal() -> void:
	for c in ui_root.get_children():
		if c.name == "InstructionsModal":
			c.queue_free()
	var dim := ColorRect.new()
	dim.name = "InstructionsModal"
	dim.color = Color(0.0, 0.0, 0.0, 0.22)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(dim)

	var card := _make_white_card(dim, Rect2(44, 132, 552, 216), 10, 2)
	_make_label(card, "BOXHEAD: 2PLAY ROOMS — INSTRUCTIONS", Rect2(0, 14, 552, 28), 18, Color(0.88, 0.08, 0.08), HORIZONTAL_ALIGNMENT_CENTER, _font_xbold)

	# Concise open-source Vibecoding credit + clickable official guide URL only!
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.position = Vector2(14, 56)
	rtl.size = Vector2(524, 92)
	rtl.add_theme_font_override("normal_font", _font_pause_reg)
	rtl.add_theme_font_override("bold_font", _font_pause_bold)
	rtl.add_theme_font_size_override("normal_font_size", 11)
	rtl.add_theme_font_size_override("bold_font_size", 11)
	rtl.meta_clicked.connect(func(meta):
		SoundManager.play_sfx("click2")
		OS.shell_open(str(meta))
	)
	rtl.text = (
		"[center][color=#B81212][b]本项目是一个开源Vibe Coding产物, 使用Antigravity和Godot4引擎1:1复刻经典Flash游戏《僵尸危机3》[/b][/color]\n"
		+ "[color=#444444]An open-source Vibe Coding 1:1 remake of the classic Flash game Boxhead: 2Play Rooms, built with Antigravity & Godot 4.[/color]\n\n"
		+ "[color=#1458C8][u][url=https://www.crazymonkeygames.com/guide/Boxhead-2Play-Rooms/]https://www.crazymonkeygames.com/guide/Boxhead-2Play-Rooms/[/url][/u][/color][/center]"
	)
	card.add_child(rtl)

	# Bottom bar: clickable GitHub Octocat icon only (no text label) + CLOSE button
	var gh_tex := AssetDB.get_ui_tex("icon_github.png")
	if gh_tex != null:
		var gh_btn := TextureButton.new()
		gh_btn.texture_normal = gh_tex
		gh_btn.ignore_texture_size = true
		gh_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		gh_btn.position = Vector2(24, 170)
		gh_btn.size = Vector2(28, 28)
		gh_btn.focus_mode = Control.FOCUS_NONE
		gh_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		gh_btn.tooltip_text = GITHUB_REPO_URL
		gh_btn.pressed.connect(func():
			SoundManager.play_sfx("click2")
			OS.shell_open(GITHUB_REPO_URL)
		)
		card.add_child(gh_btn)

	_make_pill_button(card, "CLOSE", Rect2(232, 171, 88, 26), 11, func():
		SoundManager.play_sfx("click2")
		dim.queue_free()
	, false)


# =====================================================================
# 3) Select World Screen (1:1 Screen_SelectWorld)
# =====================================================================

# @GeneratedBy:AI
func _show_select_world() -> void:
	app_state = "SELECT"
	renderer.visible = false
	sim = null
	AssetDB.reload_custom_maps()
	_clear_ui()

	_add_watermark_bg()
	_add_back_to_menu_tab(ui_root, func():
		SoundManager.play_sfx("click")
		_transition_to(_show_main_menu)
	)

	# Exact 1:1 SWF DefineText 503/502 (Single & Coop) & 527/526 (DeathMatch):
	# 4x Ultra-HD baked Calibri header with true Flash Gaussian DropShadowFilter(blur=5, dist=1, strength=0.44)!
	var is_dm := (current_mode == "DeathMatch")
	var hdr_tex := AssetDB.get_ui_tex("header_dm.png" if is_dm else "header_zombies.png")
	if hdr_tex != null:
		var hdr := TextureRect.new()
		hdr.texture = hdr_tex
		hdr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hdr.stretch_mode = TextureRect.STRETCH_SCALE
		hdr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		hdr.position = Vector2(0, 32)
		hdr.size = Vector2(640, 96)
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(hdr)

	# Left Column: Character Selector Card(s)
	if current_mode == "Single":
		_build_char_card(ui_root, Vector2(66, 198), 88.0, 1)
	else:
		_build_char_card(ui_root, Vector2(70, 148), 80.0, 1)
		_build_char_card(ui_root, Vector2(70, 248), 80.0, 2)

	# Right Column: Map Preview Card (exact SWF SubScreen_Single & DefineSprite_496 framing!)
	var r_idx := SaveData.get_level_index(current_mode)
	var rd := AssetDB.get_room_data(r_idx)
	var r_name := str(rd.get("name", "BIG BOXY")).to_upper()

	# Map Preview Card with crisp white border & drop shadow (exact y=135..341!)
	var map_card := Panel.new()
	map_card.position = Vector2(216, 135)
	map_card.size = Vector2(350, 206)
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color.WHITE
	msb.set_border_width_all(0)
	msb.set_corner_radius_all(0)
	msb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	msb.shadow_size = 5
	msb.shadow_offset = Vector2(2, 3)
	map_card.add_theme_stylebox_override("panel", msb)
	ui_root.add_child(map_card)
	var thumb_btn := Button.new()
	thumb_btn.flat = true
	thumb_btn.position = Vector2(5, 5)
	thumb_btn.size = Vector2(340, 196)
	thumb_btn.focus_mode = Control.FOCUS_NONE
	thumb_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_sb := StyleBoxEmpty.new()
	thumb_btn.add_theme_stylebox_override("normal", empty_sb)
	thumb_btn.add_theme_stylebox_override("hover", empty_sb)
	thumb_btn.add_theme_stylebox_override("pressed", empty_sb)
	thumb_btn.pressed.connect(func():
		SoundManager.play_sfx("click")
		_transition_to(func(): _start_game(current_mode, r_idx))
	)
	map_card.add_child(thumb_btn)

	var thumb := TextureRect.new()
	thumb.texture = AssetDB.get_level_icon(r_idx)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_SCALE
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	thumb.position = Vector2.ZERO
	thumb.size = Vector2(340, 196)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_btn.add_child(thumb)

	# Thin dark inner frame around map thumbnail
	var inner_frame := ReferenceRect.new()
	inner_frame.border_color = Color(0.55, 0.55, 0.55, 0.9)
	inner_frame.border_width = 1.0
	inner_frame.editor_only = false
	inner_frame.position = Vector2(5, 5)
	inner_frame.size = Vector2(340, 196)
	inner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card.add_child(inner_frame)

	# Top-left N/Total white slanted trapezoid tab (drawn ON TOP of inner_frame, Calibri Regular!)
	var total_rooms := AssetDB.get_room_count()
	var corner_tab := MapCornerTab.new()
	corner_tab.text = "%d/%d" % [r_idx + 1, total_rooms]
	corner_tab.tab_font = _font_calibri_reg
	corner_tab.position = Vector2(5, 5)
	corner_tab.size = Vector2(50 if total_rooms >= 100 else 46, 15)
	corner_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card.add_child(corner_tab)

	if bool(rd.get("is_custom", false)):
		var c_badge := Panel.new()
		c_badge.position = Vector2(283, 7)
		c_badge.size = Vector2(60, 17)
		var cb_sb := StyleBoxFlat.new()
		cb_sb.bg_color = Color(0.84, 0.14, 0.14, 0.92)
		cb_sb.set_corner_radius_all(3)
		c_badge.add_theme_stylebox_override("panel", cb_sb)
		c_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_card.add_child(c_badge)
		var c_lbl := _make_label(c_badge, "CUSTOM", Rect2(0, -1, 60, 17), 10, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_bold)
		c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Iconic bottom white trapezoid map-name plaque ("BIG BOXY")
	var plaque := TrapezoidBanner.new()
	plaque.text = r_name
	plaque.banner_font = _font_xbold
	plaque.position = Vector2(100, 174)
	plaque.size = Vector2(150, 27)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card.add_child(plaque)

	# Exact SWF DefineSprite_496 _ViewHighScore: sits cleanly above dark inner map border, grazing top white rim!
	if not is_dm:
		var vh_rect := Rect2(316, 114, 150, 20)
		_add_white_glow_stack(ui_root, "View Highscores", vh_rect, 14, _font_calibri_bold, HORIZONTAL_ALIGNMENT_CENTER, [8, 5, 2], [0.24, 0.50, 0.92])
		_make_text_menu_button(
			ui_root, "View Highscores", vh_rect, 14,
			func():
				SoundManager.play_sfx("click2")
				_open_highscores_modal(current_mode, r_idx),
			Color(0.03, 0.03, 0.03), Color(0.85, 0.08, 0.08), _font_calibri_bold
		)
	else:
		# Local Arena / TDM quick pills neatly aligned across the exact width of map_card (x=216..566)!
		var mode_txt := "MODE: TDM" if SaveData.dm_mode_variant == 1 else "MODE: FFA"
		_make_pill_button(ui_root, mode_txt, Rect2(216, 110, 74, 21), 9, func():
			SoundManager.play_sfx("click2")
			SaveData.dm_mode_variant = (SaveData.dm_mode_variant + 1) % 2
			SaveData.save_data()
			_show_select_world()
		, SaveData.dm_mode_variant == 1)

		var dm_bot_txt := "BOTS: %d" % SaveData.dm_bot_count
		_make_pill_button(ui_root, dm_bot_txt, Rect2(296, 110, 70, 21), 9, func():
			SoundManager.play_sfx("click2")
			SaveData.dm_bot_count = (SaveData.dm_bot_count + 1) % 5
			SaveData.save_data()
			_show_select_world()
		, SaveData.dm_bot_count > 0)

		var p2_txt := "P2: BOT" if SaveData.dm_p2_is_bot else "P2: 2P"
		_make_pill_button(ui_root, p2_txt, Rect2(372, 110, 72, 21), 9, func():
			SoundManager.play_sfx("click2")
			SaveData.dm_p2_is_bot = not SaveData.dm_p2_is_bot
			SaveData.save_data()
			_show_select_world()
		, SaveData.dm_p2_is_bot)

		var z_txt := "ZOMBIES: ON" if SaveData.dm_zombies_active else "ZOMBIES: OFF"
		_make_pill_button(ui_root, z_txt, Rect2(450, 110, 116, 21), 9, func():
			SoundManager.play_sfx("click2")
			SaveData.dm_zombies_active = not SaveData.dm_zombies_active
			SaveData.save_data()
			_show_select_world()
		, SaveData.dm_zombies_active)

	# Left & Right large triangular map arrows
	var arr_l := TriangleArrowBtn.new(false)
	arr_l.position = Vector2(188, 220)
	arr_l.size = Vector2(22, 42)
	arr_l.pressed.connect(func():
		SoundManager.play_sfx("click2")
		SaveData.set_level_index(current_mode, r_idx - 1)
		_show_select_world()
	)
	ui_root.add_child(arr_l)

	var arr_r := TriangleArrowBtn.new(true)
	arr_r.position = Vector2(572, 220)
	arr_r.size = Vector2(22, 42)
	arr_r.pressed.connect(func():
		SoundManager.play_sfx("click2")
		SaveData.set_level_index(current_mode, r_idx + 1)
		_show_select_world()
	)
	ui_root.add_child(arr_r)

	# "CLICK TO PLAY LEVEL" directly beneath map preview
	_make_text_menu_button(
		ui_root, "CLICK TO PLAY LEVEL", Rect2(266, 344, 250, 22), 14,
		func():
			SoundManager.play_sfx("click")
			_transition_to(func(): _start_game(current_mode, r_idx)),
		Color(0.14, 0.14, 0.14), Color(0.88, 0.08, 0.08), _font_bold
	)

	# Bottom white pill buttons: OPTIONS & CONTROLS (+ AI BOTS selector in Single/Coop!)
	if not is_dm:
		var max_bots := 3 if current_mode == "Single" else 2
		var cur_bots := clampi(SaveData.coop_bot_count, 0, max_bots)
		_make_pill_button(ui_root, "OPTIONS", Rect2(184, 374, 76, 26), 10, func():
			SoundManager.play_sfx("click2")
			_open_options_modal()
		, false)

		_make_pill_button(ui_root, "CONTROLS", Rect2(265, 374, 84, 26), 10, func():
			SoundManager.play_sfx("click2")
			_open_controls_modal()
		, false)

		_make_pill_button(ui_root, "AI BOTS: %d" % cur_bots, Rect2(354, 374, 80, 26), 10, func():
			SoundManager.play_sfx("click2")
			SaveData.coop_bot_count = (cur_bots + 1) % (max_bots + 1)
			SaveData.save_data()
			_show_select_world()
		, cur_bots > 0)
	else:
		_make_pill_button(ui_root, "OPTIONS", Rect2(230, 374, 94, 26), 11, func():
			SoundManager.play_sfx("click2")
			_open_options_modal()
		, false)

		_make_pill_button(ui_root, "CONTROLS", Rect2(334, 374, 100, 26), 11, func():
			SoundManager.play_sfx("click2")
			_open_controls_modal()
		, false)

	_add_stc_credit(ui_root)


# @GeneratedBy:AI
func _build_char_card(parent: Node, pos: Vector2, card_sz: float, p_num: int) -> void:
	# Exact 1:1 SWF DefineSprite_521 portrait card: sharp square white card + thin bottom-right bevel + drop shadow!
	var c_idx := SaveData.p1_character_index if p_num == 1 else SaveData.p2_character_index
	var card := Panel.new()
	card.position = pos
	card.size = Vector2(card_sz, card_sz)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color.WHITE
	csb.border_width_left = 0
	csb.border_width_top = 0
	csb.border_width_right = 2
	csb.border_width_bottom = 2
	csb.border_color = Color(0.76, 0.76, 0.76, 1.0)
	csb.set_corner_radius_all(0)
	csb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	csb.shadow_size = 5
	csb.shadow_offset = Vector2(3, 3)
	card.add_theme_stylebox_override("panel", csb)
	parent.add_child(card)

	var tr := TextureRect.new()
	tr.texture = AssetDB.get_portrait(c_idx)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = Vector2(1, 1)
	tr.size = Vector2(card_sz - 3.0, card_sz - 3.0)
	card.add_child(tr)

	# Bold player number '1' or '2' inside the top-left circular cutout of the portrait!
	_make_label(card, str(p_num), Rect2(3, 1, 14, 15), 12, Color(0.05, 0.05, 0.05), HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_bold)

	var arr_y := pos.y + (card_sz - 26.0) * 0.5
	var al := TriangleArrowBtn.new(false)
	al.position = Vector2(pos.x - 20.0, arr_y)
	al.size = Vector2(16, 26)
	al.pressed.connect(func():
		SoundManager.play_sfx("click2")
		var n_chars := AssetDB.get_character_count()
		if p_num == 1:
			SaveData.p1_character_index = posmod(SaveData.p1_character_index - 1, n_chars)
		else:
			SaveData.p2_character_index = posmod(SaveData.p2_character_index - 1, n_chars)
		SaveData.save_data()
		_show_select_world()
	)
	parent.add_child(al)

	var ar := TriangleArrowBtn.new(true)
	ar.position = Vector2(pos.x + card_sz + 4.0, arr_y)
	ar.size = Vector2(16, 26)
	ar.pressed.connect(func():
		SoundManager.play_sfx("click2")
		var n_chars := AssetDB.get_character_count()
		if p_num == 1:
			SaveData.p1_character_index = posmod(SaveData.p1_character_index + 1, n_chars)
		else:
			SaveData.p2_character_index = posmod(SaveData.p2_character_index + 1, n_chars)
		SaveData.save_data()
		_show_select_world()
	)
	parent.add_child(ar)


# =====================================================================
# 4) Options Modal (1:1 Ruffle Image 5 — White Card + Pink Selected Pills)
# =====================================================================

# @GeneratedBy:AI
func _open_options_modal() -> void:
	for c in ui_root.get_children():
		if c.name == "OptionsModal":
			c.queue_free()

	var dim := ColorRect.new()
	dim.name = "OptionsModal"
	dim.color = Color(0.0, 0.0, 0.0, 0.18)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(dim)

	var card := _make_white_card(dim, Rect2(46, 30, 548, 420), 10, 2)

	var y := 16.0
	_add_boxhead_option_row(card, y, "Difficulty:", [
		["BEGINNER", 74], ["INTERMEDIATE", 98], ["EXPERT", 68], ["NIGHTMARE", 82]
	], SaveData.difficulty, "Sets the difficulty of the level: escalates the level and the upgrades accordingly", false, func(v):
		SaveData.difficulty = v; SaveData.save_data(); _open_options_modal()
	)
	y += 48.0
	_add_boxhead_option_row(card, y, "Object collision:", [
		["OFF", 70], ["ON", 70]
	], 1 if SaveData.collisions_active else 0, "Turns the Collisions with Zombies, Fake walls & barrels on/off.", true, func(v):
		SaveData.collisions_active = (v == 1); SaveData.save_data(); _open_options_modal()
	)
	y += 48.0
	_add_boxhead_option_row(card, y, "Devils:", [
		["OFF", 70], ["ON", 70]
	], 1 if SaveData.devils_active else 0, "Turns the Devils on/off, when off the Devils do not spawn.", true, func(v):
		SaveData.devils_active = (v == 1); SaveData.save_data(); _open_options_modal()
	)
	y += 48.0
	_add_boxhead_option_row(card, y, "Green Devils:", [
		["OFF", 64], ["BOMBER", 82], ["BOMBER+RANGED", 128]
	], SaveData.green_devil_mode, "Green Devil explodes on death! Compare pure Bomber vs Ranged prototype.", false, func(v):
		SaveData.green_devil_mode = v; SaveData.save_data(); _open_options_modal()
	)
	y += 48.0
	_add_boxhead_option_row(card, y, "Friendly Fire:", [
		["OFF", 70], ["ON", 70]
	], 1 if SaveData.damage_active else 0, "Turns the Friendly damage on/off, however damage from barrels is still applicable.", true, func(v):
		SaveData.damage_active = (v == 1); SaveData.save_data(); _open_options_modal()
	)
	y += 48.0
	_add_boxhead_option_row(card, y, "Game speed:", [
		["SLOW", 70], ["NORMAL", 74], ["FAST", 70]
	], SaveData.game_speed, "Sets the speed of the game, slow = speed / 2, normal = normal speed, and Fast = speed x 2", false, func(v):
		SaveData.game_speed = v; SaveData.save_data(); _open_options_modal()
	)
	y += 48.0
	_add_boxhead_option_row(card, y, "Number of games:", [
		["FIRST TO 5", 76], ["FIRST TO 10", 82], ["FIRST TO 20", 82], ["FIRST TO 50", 82]
	], SaveData.game_amount, "Number of games to play in Death Match mode! First one to reach 5, 10, 20 or 50 Frags.", false, func(v):
		SaveData.game_amount = v; SaveData.save_data(); _open_options_modal()
	)

	_make_pill_button(card, "RESET", Rect2(194, 380, 74, 24), 10, func():
		SoundManager.play_sfx("click2")
		SaveData.reset_options()
		_open_options_modal()
	, false)

	_make_pill_button(card, "CLOSE", Rect2(280, 380, 74, 24), 10, func():
		SoundManager.play_sfx("click2")
		_show_select_world()
	, false)


# @GeneratedBy:AI
func _add_boxhead_option_row(parent: Node, y: float, label_txt: String, items: Array, selected: int, help_txt: String, forfeits: bool, on_pick: Callable) -> void:
	_make_label(parent, label_txt, Rect2(26, y, 120, 23), 14, Color(0.08, 0.08, 0.08), HORIZONTAL_ALIGNMENT_LEFT, _font_calibri_bold)
	var x := 148.0
	for i in range(items.size()):
		var txt: String = str(items[i][0])
		var bw: float = float(items[i][1])
		var is_sel := (i == selected)
		var idx := i
		_make_pill_button(parent, txt, Rect2(x, y, bw, 22), 10, func():
			SoundManager.play_sfx("click2")
			on_pick.call(idx)
		, is_sel)
		x += bw + 10.0

	if forfeits:
		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = false
		rtl.scroll_active = false
		rtl.position = Vector2(26, y + 25)
		rtl.size = Vector2(506, 20)
		rtl.add_theme_font_override("normal_font", _font_calibri_italic)
		rtl.add_theme_font_override("bold_font", _font_calibri_bold_italic)
		rtl.add_theme_font_size_override("normal_font_size", 11)
		rtl.add_theme_font_size_override("bold_font_size", 11)
		rtl.text = "[color=#555555]%s[/color] [b][color=#CC1414]Forfeits hiscore![/color][/b]" % help_txt
		parent.add_child(rtl)
	else:
		_make_label(parent, help_txt, Rect2(26, y + 24, 506, 18), 11, Color(0.36, 0.36, 0.36), HORIZONTAL_ALIGNMENT_LEFT, _font_calibri_italic)


# =====================================================================
# 5) Controls Modal (1:1 Ruffle Image 4 — White Card + 2-Col Bordered Table)
# =====================================================================

# @GeneratedBy:AI
func _open_controls_modal() -> void:
	for c in ui_root.get_children():
		if c.name == "ControlsModal":
			c.queue_free()

	var dim := ColorRect.new()
	dim.name = "ControlsModal"
	dim.color = Color(0.0, 0.0, 0.0, 0.18)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(dim)

	var card := _make_white_card(dim, Rect2(74, 86, 492, 308), 10, 2)
	_rebind_label = _make_label(card, "SELECT A KEY TO CHANGE!", Rect2(0, 18, 492, 28), 17, Color(0.05, 0.05, 0.05), HORIZONTAL_ALIGNMENT_CENTER, _font_xbold)

	var p2_active := (current_mode != "Single")
	var actions := [
		["up", "MOVE UP:"],
		["down", "MOVE DOWN:"],
		["left", "MOVE LEFT:"],
		["right", "MOVE RIGHT:"],
		["fire", "SHOOT/USE:"],
		["next_weapon", "NEXT WEAPON:"],
		["prev_weapon", "PREV WEAPON:"],
	]

	_build_control_column(card, Vector2(36, 54), "PLAYER 1 CONTROLS:", 1, actions, SaveData.p1_keys, true)
	_build_control_column(card, Vector2(256, 54), "PLAYER 2 CONTROLS:", 2, actions, SaveData.p2_keys, p2_active)

	var note_rtl := RichTextLabel.new()
	note_rtl.bbcode_enabled = true
	note_rtl.scroll_active = false
	note_rtl.position = Vector2(36, 236)
	note_rtl.size = Vector2(420, 20)
	note_rtl.add_theme_font_override("normal_font", _font_reg)
	note_rtl.add_theme_font_override("bold_font", _font_bold)
	note_rtl.add_theme_font_size_override("normal_font_size", 11)
	note_rtl.add_theme_font_size_override("bold_font_size", 11)
	note_rtl.text = "[center][color=#111111][b]Additional Controls:[/b] 0-9 selects weapons (Single player only), P - Pause game[/color][/center]"
	card.add_child(note_rtl)

	_make_pill_button(card, "RESET", Rect2(162, 266, 76, 26), 11, func():
		SoundManager.play_sfx("click2")
		SaveData.reset_controls()
		_open_controls_modal()
	, false)

	_make_pill_button(card, "CLOSE", Rect2(252, 266, 76, 26), 11, func():
		SoundManager.play_sfx("click2")
		_show_select_world()
	, false)


# @GeneratedBy:AI
func _build_control_column(parent: Node, origin: Vector2, header: String, p_num: int, actions: Array, keys_dict: Dictionary, enabled: bool) -> void:
	var alpha := 1.0 if enabled else 0.36
	var col_holder := Control.new()
	col_holder.position = origin
	col_holder.size = Vector2(202, 178)
	col_holder.modulate = Color(1.0, 1.0, 1.0, alpha)
	parent.add_child(col_holder)

	_make_label(col_holder, header, Rect2(0, 0, 202, 20), 12, Color(0.05, 0.05, 0.05), HORIZONTAL_ALIGNMENT_LEFT, _font_xbold)

	for i in range(actions.size()):
		var act_id: String = actions[i][0]
		var act_lbl: String = actions[i][1]
		var ry := 22.0 + float(i) * 22.0

		# Left label cell (white bordered box)
		var lbox := Panel.new()
		lbox.position = Vector2(0, ry)
		lbox.size = Vector2(94, 19)
		var lsb := StyleBoxFlat.new()
		lsb.bg_color = Color.WHITE
		lsb.border_color = Color(0.28, 0.28, 0.28)
		lsb.set_border_width_all(1)
		lbox.add_theme_stylebox_override("panel", lsb)
		col_holder.add_child(lbox)
		_make_label(lbox, " " + act_lbl, Rect2(2, -1.5, 90, 19), 11, Color(0.22, 0.22, 0.22), HORIZONTAL_ALIGNMENT_LEFT, _font_calibri_reg)

		# Right key value button cell (exact fixed-size Panel + Label + transparent Button — zero overlap!)
		var ksb := StyleBoxFlat.new()
		ksb.bg_color = Color(0.94, 0.94, 0.94)
		ksb.border_color = Color(0.28, 0.28, 0.28)
		ksb.set_border_width_all(1)
		var ksb_h := ksb.duplicate()
		ksb_h.bg_color = Color(0.96, 0.72, 0.72)

		var kbox := Panel.new()
		kbox.position = Vector2(93, ry)
		kbox.size = Vector2(106, 19)
		kbox.add_theme_stylebox_override("panel", ksb)
		col_holder.add_child(kbox)
		_make_label(kbox, SaveData.key_to_label(int(keys_dict[act_id])), Rect2(0, -1.5, 106, 19), 11, Color(0.15, 0.15, 0.15), HORIZONTAL_ALIGNMENT_CENTER, _font_calibri_reg)

		var khit := Button.new()
		khit.flat = true
		khit.disabled = not enabled
		khit.focus_mode = Control.FOCUS_NONE
		khit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
		khit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var kempty := StyleBoxEmpty.new()
		khit.add_theme_stylebox_override("normal", kempty)
		khit.add_theme_stylebox_override("hover", kempty)
		khit.add_theme_stylebox_override("pressed", kempty)
		khit.add_theme_stylebox_override("focus", kempty)
		khit.add_theme_stylebox_override("disabled", kempty)
		khit.mouse_entered.connect(func():
			if enabled:
				kbox.add_theme_stylebox_override("panel", ksb_h)
		)
		khit.mouse_exited.connect(func():
			kbox.add_theme_stylebox_override("panel", ksb)
		)
		khit.pressed.connect(func():
			_start_rebind(p_num, act_id, act_lbl)
		)
		kbox.add_child(khit)


# @GeneratedBy:AI
func _start_rebind(p_num: int, act_id: String, act_lbl: String) -> void:
	SoundManager.play_sfx("click2")
	_rebind_player = p_num
	_rebind_action = act_id
	if _rebind_label:
		_rebind_label.text = "PRESS A KEY FOR P%d %s (ESC TO CANCEL)" % [p_num, act_lbl]


# @GeneratedBy:AI
func _make_bb_header_with_halo(parent: Node, bb_text: String, rect: Rect2, fsize: int, col: Color, radii: Array = [9, 6, 3], alphas: Array = [0.06, 0.10, 0.16]) -> RichTextLabel:
	# Reproduces Flash DropShadowFilter(blur=5, dist=1, passes=3) soft shadow ALL AROUND the red letters!
	for i in range(mini(radii.size(), alphas.size())):
		var rad: int = int(radii[i])
		var a: float = float(alphas[i])
		var sh := RichTextLabel.new()
		sh.bbcode_enabled = true
		sh.scroll_active = false
		sh.fit_content = false
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.position = rect.position + Vector2(1.5, 2.0)
		sh.size = rect.size
		sh.add_theme_font_override("normal_font", _font_calibri_reg)
		sh.add_theme_font_override("bold_font", _font_calibri_bold)
		sh.add_theme_font_size_override("normal_font_size", fsize)
		sh.add_theme_font_size_override("bold_font_size", fsize)
		sh.add_theme_color_override("default_color", Color(0.0, 0.0, 0.0, a))
		sh.add_theme_constant_override("outline_size", rad)
		sh.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, a))
		sh.text = bb_text
		parent.add_child(sh)
	return _make_bb_header(parent, bb_text, rect, fsize, col)


# @GeneratedBy:AI
func _make_bb_header(parent: Node, bb_text: String, rect: Rect2, fsize: int, col: Color) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.scroll_active = false
	rtl.fit_content = false
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.position = rect.position
	rtl.size = rect.size
	rtl.add_theme_font_override("normal_font", _font_calibri_reg)
	rtl.add_theme_font_override("bold_font", _font_calibri_bold)
	rtl.add_theme_font_size_override("normal_font_size", fsize)
	rtl.add_theme_font_size_override("bold_font_size", fsize)
	rtl.add_theme_color_override("default_color", col)
	rtl.text = bb_text
	parent.add_child(rtl)
	return rtl


# =====================================================================
# 6) Highscores Modal (Local Offline Top-10 Boxhead Card)
# =====================================================================

# @GeneratedBy:AI
func _open_highscores_modal(mode: String, r_idx: int) -> void:
	for c in ui_root.get_children():
		if c.name == "HighscoresModal":
			c.queue_free()
	var dim := ColorRect.new()
	dim.name = "HighscoresModal"
	dim.color = Color(0.0, 0.0, 0.0, 0.20)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(dim)

	var card := _make_white_card(dim, Rect2(106, 62, 428, 356), 10, 2)
	var rd := AssetDB.get_room_data(r_idx)
	_make_label(card, "HIGHSCORES — %s (%s)" % [str(rd.get("name", "")).to_upper(), mode.to_upper()], Rect2(14, 12, 400, 26), 16, Color(0.88, 0.08, 0.08), HORIZONTAL_ALIGNMENT_CENTER, _font_xbold)
	_make_label(card, "Local Offline Leaderboard (Top 10)", Rect2(14, 36, 400, 18), 11, Color(0.42, 0.42, 0.44), HORIZONTAL_ALIGNMENT_CENTER, _font_reg)

	var div := ColorRect.new()
	div.color = Color(0.86, 0.86, 0.88, 1.0)
	div.position = Vector2(24, 58)
	div.size = Vector2(380, 1)
	card.add_child(div)

	var key := "%s_%d" % [mode, r_idx]
	var arr: Array = SaveData.highscores.get(key, [])
	if arr.is_empty():
		_make_label(card, "No local scores saved for this room yet.", Rect2(14, 134, 400, 28), 14, Color(0.32, 0.32, 0.35), HORIZONTAL_ALIGNMENT_CENTER, _font_bold)
		_make_label(card, "Finish a run and click SEND SCORE to record your best!", Rect2(14, 164, 400, 24), 11, Color(0.50, 0.50, 0.54), HORIZONTAL_ALIGNMENT_CENTER, _font_reg)
	else:
		for i in range(mini(10, arr.size())):
			var row: Dictionary = arr[i]
			var ry := 68.0 + float(i) * 23.0
			if i % 2 == 0:
				var stripe := ColorRect.new()
				stripe.color = Color(0.95, 0.95, 0.96, 1.0)
				stripe.position = Vector2(24, ry - 1.0)
				stripe.size = Vector2(380, 21.0)
				card.add_child(stripe)
			var rank_col := Color(0.82, 0.54, 0.04) if i == 0 else (Color(0.45, 0.48, 0.52) if i == 1 else (Color(0.68, 0.36, 0.14) if i == 2 else Color(0.22, 0.22, 0.24)))
			_make_label(card, "%2d." % (i + 1), Rect2(30, ry, 28, 20), 12, rank_col, HORIZONTAL_ALIGNMENT_RIGHT, _font_xbold)
			_make_label(card, str(row["name"]), Rect2(66, ry, 174, 20), 12, Color(0.14, 0.14, 0.16), HORIZONTAL_ALIGNMENT_LEFT, _font_bold)
			_make_label(card, "%012d" % int(row["score"]), Rect2(244, ry, 152, 20), 12, Color(0.08, 0.08, 0.10), HORIZONTAL_ALIGNMENT_RIGHT, _font_bold)

	if not arr.is_empty():
		_make_pill_button(card, "CLEAR", Rect2(116, 314, 88, 26), 11, func():
			SoundManager.play_sfx("click2")
			SaveData.highscores.erase(key)
			SaveData.save_data()
			_open_highscores_modal(mode, r_idx)
		, false)
		_make_pill_button(card, "CLOSE", Rect2(224, 314, 88, 26), 11, func():
			SoundManager.play_sfx("click2")
			dim.queue_free()
		, false)
	else:
		_make_pill_button(card, "CLOSE", Rect2(170, 314, 88, 26), 11, func():
			SoundManager.play_sfx("click2")
			dim.queue_free()
		, false)


# =====================================================================
# 7) Running World + 1:1 Pause Upgrade Table (DefineSprite_34 HUD.Paused)
# =====================================================================

# @GeneratedBy:AI
func _start_game(mode: String, r_idx: int) -> void:
	_clear_ui()
	app_state = "GAME"
	_sim_accum = 0.0
	sim = WorldSim.new()
	sim.setup(mode, r_idx)
	renderer.bind_world(sim)
	renderer.visible = true
	renderer.refresh_draw()


# @GeneratedBy:AI
func _sync_pause_overlay() -> void:
	if _pause_overlay != null:
		_pause_overlay.queue_free()
		_pause_overlay = null
	if sim == null or not sim.paused:
		return

	# Exact 1:1 HUD.Paused (Sprite 34): Terracotta header + dark charcoal 3-col Upgrade List
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(_pause_overlay)

	# Top terracotta-brown banner (y=0..68)
	var header_bg := ColorRect.new()
	header_bg.color = Color(0.65, 0.33, 0.16, 0.96)
	header_bg.position = Vector2(0, 0)
	header_bg.size = Vector2(640, 68)
	_pause_overlay.add_child(header_bg)

	_make_label(header_bg, "PAUSED!", Rect2(2, 8, 640, 34), 28, Color(0.0, 0.0, 0.0, 0.55), HORIZONTAL_ALIGNMENT_CENTER, _font_xbold)
	_make_label(header_bg, "PAUSED!", Rect2(0, 6, 640, 34), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, _font_xbold)

	_make_text_menu_button(
		header_bg, "QUIT?", Rect2(260, 40, 120, 24), 16,
		func():
			SoundManager.play_sfx("click")
			sim.paused = false
			sim.complete_state = "quit"
			_handle_world_complete("quit"),
		Color(0.95, 0.05, 0.05), Color(1.0, 0.85, 0.2), _font_xbold
	)

	_make_text_menu_button(
		header_bg, "[P] RESUME", Rect2(520, 42, 110, 22), 11,
		func():
			SoundManager.play_sfx("click2")
			sim.paused = false
			_sync_pause_overlay(),
		Color(0.95, 0.92, 0.88), Color.WHITE, _font_bold
	)

	# Dark charcoal body (y=68..480)
	var body_bg := ColorRect.new()
	body_bg.color = Color(0.12, 0.12, 0.12, 0.92)
	body_bg.position = Vector2(0, 68)
	body_bg.size = Vector2(640, 412)
	_pause_overlay.add_child(body_bg)

	_make_label(body_bg, "UPGRADE LIST", Rect2(0, 4, 640, 22), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, _font_xbold, 2, Color.BLACK)

	var list := UpgradesSystem.MULTIPLIER_UNLOCKS
	var per_col := int(ceil(float(list.size()) / 3.0)) # 20 rows per column
	for i in range(list.size()):
		var entry: Array = list[i]
		var col_i := i / per_col
		var row_i := i % per_col
		var rx := 22.0 + float(col_i) * 202.0
		var ry := 28.0 + float(row_i) * 18.5
		var unlocked := sim.upgrades.activated_milestones.has(i)
		var is_new := str(entry[4]).begins_with("New")
		var fg := Color(0.35, 1.0, 0.35) if is_new else Color.WHITE
		var row_alpha := 1.0 if unlocked else 0.32

		var row_box := Panel.new()
		row_box.position = Vector2(rx, ry)
		row_box.size = Vector2(194, 17.0)
		row_box.modulate = Color(1.0, 1.0, 1.0, row_alpha)
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.08, 0.08, 0.08, 0.75)
		rsb.border_color = Color(0.85, 0.85, 0.85, 0.85)
		rsb.set_border_width_all(1)
		row_box.add_theme_stylebox_override("panel", rsb)
		body_bg.add_child(row_box)

		# Place text cleanly centered vertically inside the 17px row box
		var lx := _make_label(row_box, "x%d" % int(entry[0]), Rect2(2, 1, 34, 15), 9, fg, HORIZONTAL_ALIGNMENT_RIGHT, _font_pause_bold)
		lx.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		lx.clip_text = true
		var sep := ColorRect.new()
		sep.color = Color(0.75, 0.75, 0.75, 0.8)
		sep.position = Vector2(39, 1)
		sep.size = Vector2(1, 15)
		row_box.add_child(sep)
		var lt := _make_label(row_box, str(entry[4]), Rect2(43, 1, 149, 15), 9, fg, HORIZONTAL_ALIGNMENT_LEFT, _font_pause_reg)
		lt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		lt.clip_text = true


# =====================================================================
# 8) Debrief & Deathmatch Winner Screens (1:1 Sprite 376 & Sprite 537)
# =====================================================================

# @GeneratedBy:AI
func _handle_world_complete(state: String) -> void:
	SoundManager.stop_ambience()
	var final_score := sim.total_score if sim else 0
	var r_idx := sim.room_index if sim else SaveData.get_level_index(current_mode)
	var mode := sim.game_mode if sim else current_mode
	renderer.visible = false

	var custom_win_txt := sim.arena_winner_text if sim else ""
	var custom_win_char := sim.arena_winner_char_idx if sim else -1

	if state == "player1 wins":
		_transition_to(func(): _show_dm_winner(0, r_idx, custom_win_txt, custom_win_char))
	elif state == "player2 wins":
		_transition_to(func(): _show_dm_winner(1, r_idx, custom_win_txt, custom_win_char))
	elif state == "quit" and mode == "DeathMatch":
		_transition_to(_show_select_world)
	else:
		_transition_to(func(): _show_debrief(mode, r_idx, final_score))


# @GeneratedBy:AI
func _show_debrief(mode: String, r_idx: int, final_score: int) -> void:
	app_state = "DEBRIEF"
	_clear_ui()
	SoundManager.play_sfx("world_end")

	_add_watermark_bg()

	# Iconic softly-blurred grey Skull & Crossbones watermark (exact Sprite 363 + GlowFilter(24))
	var skull_tex := AssetDB.get_ui_tex("debrief_skull_blur.png")
	if skull_tex == null:
		skull_tex = AssetDB.get_ui_tex("debrief_skull.png")
	if skull_tex != null:
		var sk := TextureRect.new()
		sk.texture = skull_tex
		sk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sk.position = Vector2(-12, -24)
		sk.size = Vector2(664, 528)
		sk.modulate = Color(1.0, 1.0, 1.0, 0.36)
		ui_root.add_child(sk)

	_add_back_to_menu_tab(ui_root, func():
		SoundManager.play_sfx("click")
		_transition_to(_show_main_menu)
	)

	# Giant crisp black 12-digit score with wide milky-white Flash GlowFilter(white, blur=14, strength=3.5)!
	var score_str := "%012d" % final_score
	var score_rect := Rect2(0, 114, 640, 56)
	_add_white_glow_stack(ui_root, score_str, score_rect, 44, _font_rounded, HORIZONTAL_ALIGNMENT_CENTER, [32, 25, 18, 12, 6], [0.14, 0.24, 0.38, 0.58, 0.94])
	_make_label(ui_root, score_str, score_rect, 44, Color(0.02, 0.02, 0.02), HORIZONTAL_ALIGNMENT_CENTER, _font_rounded)

	# Grey <Enter name> input box matching DefineSprite_376_Screen_Debrief!
	var name_in := LineEdit.new()
	name_in.text = "" if SaveData.last_username in ["", "PLAYER"] else SaveData.last_username
	name_in.placeholder_text = "<Enter name>"
	name_in.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_in.position = Vector2(204, 186)
	name_in.size = Vector2(232, 28)
	name_in.add_theme_font_override("font", _font_rounded)
	name_in.add_theme_font_size_override("font_size", 16)
	name_in.add_theme_color_override("font_color", Color.WHITE)
	name_in.add_theme_color_override("font_placeholder_color", Color(0.95, 0.95, 0.95, 0.92))
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.58, 0.58, 0.58, 0.88)
	nsb.set_corner_radius_all(2)
	name_in.add_theme_stylebox_override("normal", nsb)
	name_in.add_theme_stylebox_override("focus", nsb)
	ui_root.add_child(name_in)

	var can_submit := SaveData.devils_active and SaveData.collisions_active and SaveData.damage_active
	var send_txt := "SEND SCORE" if can_submit else "HISCORE FORFEITED (CUSTOM OPTIONS)"
	var send_rect := Rect2(140, 218, 360, 26)
	var send_sz := 17 if can_submit else 12
	_add_white_glow_stack(ui_root, send_txt, send_rect, send_sz, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [20, 15, 10, 6, 3], [0.15, 0.26, 0.42, 0.65, 0.94])
	var send_btn := _make_text_menu_button(
		ui_root, send_txt, send_rect, send_sz,
		func():
			SoundManager.play_sfx("click")
			var nm := name_in.text.strip_edges()
			SaveData.add_highscore(mode, r_idx, nm if not nm.is_empty() else "PLAYER", final_score)
			_open_highscores_modal(mode, r_idx),
		Color(0.03, 0.03, 0.03) if can_submit else Color(0.75, 0.15, 0.15),
		Color(0.85, 0.08, 0.08),
		_font_calibri_reg
	)
	send_btn.disabled = not can_submit

	var hs_rect := Rect2(190, 272, 260, 28)
	_add_white_glow_stack(ui_root, "View Highscores", hs_rect, 20, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [22, 16, 11, 6, 3], [0.15, 0.26, 0.42, 0.65, 0.94])
	_make_text_menu_button(ui_root, "View Highscores", hs_rect, 20, func():
		SoundManager.play_sfx("click")
		_open_highscores_modal(mode, r_idx)
	, Color(0.03, 0.03, 0.03), Color(0.88, 0.08, 0.08), _font_calibri_reg)

	var sel_rect := Rect2(190, 302, 260, 28)
	_add_white_glow_stack(ui_root, "Select new level", sel_rect, 20, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [22, 16, 11, 6, 3], [0.15, 0.26, 0.42, 0.65, 0.94])
	_make_text_menu_button(ui_root, "Select new level", sel_rect, 20, func():
		SoundManager.play_sfx("click")
		_transition_to(_show_select_world)
	, Color(0.03, 0.03, 0.03), Color(0.88, 0.08, 0.08), _font_calibri_reg)

	var ret_rect := Rect2(190, 332, 260, 28)
	_add_white_glow_stack(ui_root, "Retry", ret_rect, 20, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [22, 16, 11, 6, 3], [0.15, 0.26, 0.42, 0.65, 0.94])
	_make_text_menu_button(ui_root, "Retry", ret_rect, 20, func():
		SoundManager.play_sfx("click")
		_transition_to(func(): _start_game(mode, r_idx))
	, Color(0.03, 0.03, 0.03), Color(0.88, 0.08, 0.08), _font_calibri_reg)

	_add_stc_credit(ui_root)


# @GeneratedBy:AI
func _show_dm_winner(winner_idx: int, r_idx: int, custom_win_txt: String = "", custom_char_idx: int = -1) -> void:
	app_state = "DEBRIEF_WINNER"
	_clear_ui()
	SoundManager.play_sfx("world_end")

	_add_watermark_bg()

	var skull_tex := AssetDB.get_ui_tex("debrief_skull_blur.png")
	if skull_tex == null:
		skull_tex = AssetDB.get_ui_tex("debrief_skull.png")
	if skull_tex != null:
		var sk := TextureRect.new()
		sk.texture = skull_tex
		sk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sk.position = Vector2(-12, -24)
		sk.size = Vector2(664, 528)
		sk.modulate = Color(1.0, 1.0, 1.0, 0.36)
		ui_root.add_child(sk)

	# Full-body winning character (DefineSprite_532)
	var char_idx := custom_char_idx if custom_char_idx >= 0 else (SaveData.p1_character_index if winner_idx == 0 else SaveData.p2_character_index)
	var wtex := AssetDB.get_winner_portrait(char_idx)
	if wtex != null:
		var wr := TextureRect.new()
		wr.texture = wtex
		wr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wr.position = Vector2(180, 62)
		wr.size = Vector2(280, 280)
		ui_root.add_child(wr)

	_add_back_to_menu_tab(ui_root, func():
		SoundManager.play_sfx("click")
		_transition_to(_show_main_menu)
	)

	# Horizontal translucent grey banner with winner title (exact Sprite 537!)
	var band := ColorRect.new()
	band.color = Color(0.35, 0.35, 0.35, 0.65)
	band.position = Vector2(0, 250)
	band.size = Vector2(640, 44)
	ui_root.add_child(band)

	var win_str := custom_win_txt if not custom_win_txt.is_empty() else ("PLAYER %d WINS" % (winner_idx + 1))
	_add_white_glow_stack(band, win_str, Rect2(0, 0, 640, 44), 34, _font_rounded, HORIZONTAL_ALIGNMENT_CENTER, [24, 18, 12, 7, 3], [0.14, 0.24, 0.38, 0.60, 0.92])
	_make_label(band, win_str, Rect2(0, 0, 640, 44), 34, Color.BLACK, HORIZONTAL_ALIGNMENT_CENTER, _font_rounded)

	var wsel_rect := Rect2(190, 314, 260, 28)
	_add_white_glow_stack(ui_root, "Select new level", wsel_rect, 20, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [22, 16, 11, 6, 3], [0.15, 0.26, 0.42, 0.65, 0.94])
	_make_text_menu_button(ui_root, "Select new level", wsel_rect, 20, func():
		SoundManager.play_sfx("click")
		_transition_to(_show_select_world)
	, Color(0.03, 0.03, 0.03), Color(0.88, 0.08, 0.08), _font_calibri_reg)

	var wrep_rect := Rect2(190, 344, 260, 28)
	_add_white_glow_stack(ui_root, "Replay", wrep_rect, 20, _font_calibri_reg, HORIZONTAL_ALIGNMENT_CENTER, [22, 16, 11, 6, 3], [0.15, 0.26, 0.42, 0.65, 0.94])
	_make_text_menu_button(ui_root, "Replay", wrep_rect, 20, func():
		SoundManager.play_sfx("click")
		_transition_to(func(): _start_game("DeathMatch", r_idx))
	, Color(0.03, 0.03, 0.03), Color(0.88, 0.08, 0.08), _font_calibri_reg)

	_add_stc_credit(ui_root)
