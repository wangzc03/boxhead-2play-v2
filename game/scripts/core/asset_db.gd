# @GeneratedBy:AI
extends Node

const CHARACTER_IDS: Array[String] = ["swat", "bond", "gijoe", "bambo", "crimson", "frost"]
const CHARACTER_NAMES: Array[String] = ["BON", "BIND", "BERT", "BAMBO", "CRIMSON", "FROST"]

var actors_meta: Dictionary = {}
var sprites_meta: Dictionary = {}
var _builtin_rooms: Array = []
var rooms_list: Array = []
var p_factor: float = -0.70710678

var _tex_cache: Dictionary = {}
var _img_cache: Dictionary = {}


# @GeneratedBy:AI
func _ready() -> void:
	_load_metadata()


# @GeneratedBy:AI
func _load_metadata() -> void:
	var am = _read_json("res://assets/actors/actors_meta.json")
	if typeof(am) == TYPE_DICTIONARY:
		p_factor = float(am.get("p_factor", -0.70710678))
		actors_meta = am.get("actors", {})

	var sm = _read_json("res://assets/sprites/sprites_meta.json")
	if typeof(sm) == TYPE_DICTIONARY:
		sprites_meta = sm

	var rm = _read_json("res://assets/rooms/rooms.json")
	if typeof(rm) == TYPE_DICTIONARY:
		_builtin_rooms = rm.get("rooms", [])
	reload_custom_maps()


# @GeneratedBy:AI
func get_custom_maps_dirs() -> Array[String]:
	var dirs: Array[String] = []
	# 1) Repo-level custom_maps folder next to game/ (used by standalone map editor)
	var proj_root := ProjectSettings.globalize_path("res://").simplify_path()
	var repo_custom := proj_root.get_base_dir().path_join("custom_maps")
	if not dirs.has(repo_custom):
		dirs.append(repo_custom)
	# 2) Folder next to exported executable
	var exe_custom := OS.get_executable_path().get_base_dir().path_join("custom_maps")
	if not dirs.has(exe_custom):
		dirs.append(exe_custom)
	# 3) User data fallback
	var user_custom := ProjectSettings.globalize_path("user://custom_maps").simplify_path()
	if not dirs.has(user_custom):
		dirs.append(user_custom)
	return dirs


# @GeneratedBy:AI
func reload_custom_maps() -> void:
	# Drop cached external images/textures so live edits in the standalone map editor take effect immediately
	var stale_keys: Array = []
	for k in _tex_cache.keys():
		if not str(k).begins_with("res://"):
			stale_keys.append(k)
	for k in stale_keys:
		_tex_cache.erase(k)
	stale_keys.clear()
	for k in _img_cache.keys():
		if not str(k).begins_with("res://"):
			stale_keys.append(k)
	for k in stale_keys:
		_img_cache.erase(k)

	rooms_list = []
	for r in _builtin_rooms:
		rooms_list.append(r)

	var seen_ids: Dictionary = {}
	for base_dir in get_custom_maps_dirs():
		if not DirAccess.dir_exists_absolute(base_dir):
			continue
		var da := DirAccess.open(base_dir)
		if da == null:
			continue
		var subdirs: Array[String] = []
		da.list_dir_begin()
		while true:
			var entry := da.get_next()
			if entry.is_empty():
				break
			if entry.begins_with("."):
				continue
			if da.current_is_dir():
				subdirs.append(entry)
		da.list_dir_end()
		subdirs.sort()

		for sub in subdirs:
			var map_dir := base_dir.path_join(sub)
			var rj_path := map_dir.path_join("room.json")
			if not FileAccess.file_exists(rj_path):
				continue
			var parsed = _read_json(rj_path)
			if typeof(parsed) != TYPE_DICTIONARY:
				continue
			var rid := str(parsed.get("id", sub))
			if seen_ids.has(rid):
				continue
			seen_ids[rid] = true

			var rd: Dictionary = parsed.duplicate(true)
			rd["id"] = rid
			rd["is_custom"] = true
			rd["index"] = rooms_list.size()
			for key in ["floor", "cover", "decal_mask", "icon"]:
				var rel := str(rd.get(key, ""))
				if not rel.is_empty() and not rel.begins_with("res://") and not rel.is_absolute_path():
					rd[key] = map_dir.path_join(rel)
			rooms_list.append(rd)


# @GeneratedBy:AI
func get_room_count() -> int:
	return maxi(1, rooms_list.size())


# @GeneratedBy:AI
func _read_json(path: String):
	if not FileAccess.file_exists(path):
		push_error("AssetDB missing json: " + path)
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	return JSON.parse_string(text)


# @GeneratedBy:AI
func get_tex(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	var tex: Texture2D = null
	if res_path.begins_with("res://") and ResourceLoader.exists(res_path):
		tex = load(res_path)
	if tex == null:
		var img := get_img(res_path)
		if img:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tex
	return tex


# @GeneratedBy:AI
func get_img(res_path: String) -> Image:
	if _img_cache.has(res_path):
		return _img_cache[res_path]
	var img: Image = null
	if res_path.begins_with("res://") and ResourceLoader.exists(res_path):
		var res = load(res_path)
		if res is Texture2D:
			img = res.get_image()
		elif res is Image:
			img = res
	if img == null:
		var abs_p := ProjectSettings.globalize_path(res_path) if res_path.begins_with("res://") or res_path.begins_with("user://") else res_path
		if FileAccess.file_exists(abs_p):
			img = Image.load_from_file(abs_p)
	if img != null and img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	_img_cache[res_path] = img
	return img


# @GeneratedBy:AI
func get_actor_anim(actor_id: String, anim_key: String) -> Dictionary:
	var a_dict: Dictionary = actors_meta.get(actor_id, {})
	if a_dict.has(anim_key):
		return a_dict[anim_key]
	# Mimic rules from CThing_Creature_Player.GetCollection
	if anim_key.ends_with("walk") and a_dict.has("walk"):
		return a_dict["walk"]
	if anim_key.ends_with("stand") and a_dict.has("stand"):
		return a_dict["stand"]
	return a_dict.get("stand", {})


# @GeneratedBy:AI
func get_sprite_meta(sprite_key: String) -> Dictionary:
	return sprites_meta.get(sprite_key, {})


# @GeneratedBy:AI
func get_room_data(room_index: int) -> Dictionary:
	if rooms_list.is_empty():
		return {}
	return rooms_list[clampi(room_index, 0, rooms_list.size() - 1)]


# @GeneratedBy:AI
func get_level_icon(room_index: int) -> Texture2D:
	var rd := get_room_data(room_index)
	if bool(rd.get("is_custom", false)):
		var custom_icon := str(rd.get("icon", ""))
		if not custom_icon.is_empty():
			var tex := get_tex(custom_icon)
			if tex != null:
				return tex
		var fl := str(rd.get("floor", ""))
		if not fl.is_empty():
			return get_tex(fl)
	var path := "res://assets/ui/level_icons/room_%04d.png" % (clampi(room_index, 0, 17) + 1)
	return get_tex(path)


# @GeneratedBy:AI
func get_character_count() -> int:
	return CHARACTER_IDS.size()


# @GeneratedBy:AI
func get_portrait(char_index: int) -> Texture2D:
	var cid := CHARACTER_IDS[clampi(char_index, 0, CHARACTER_IDS.size() - 1)]
	return get_tex("res://assets/ui/portraits/%s.png" % cid)


# @GeneratedBy:AI
func get_winner_portrait(char_index: int) -> Texture2D:
	var cid := CHARACTER_IDS[clampi(char_index, 0, CHARACTER_IDS.size() - 1)]
	return get_tex("res://assets/ui/winners/%s.png" % cid)


# @GeneratedBy:AI
func get_ui_tex(filename: String) -> Texture2D:
	return get_tex("res://assets/ui/" + filename)


# @GeneratedBy:AI
func get_intro_meta() -> Dictionary:
	var m = _read_json("res://assets/ui/intro/intro_meta.json")
	return m if typeof(m) == TYPE_DICTIONARY else {}
