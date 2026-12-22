# @GeneratedBy:AI
extends RefCounted

# Configurable 4-tier Difficulty Presets (0=BEGINNER, 1=INTERMEDIATE, 2=EXPERT, 3=NIGHTMARE).
# Preserves previous intense pace as EXPERT/NIGHTMARE while adding relaxed, readable
# BEGINNER & INTERMEDIATE pacing with slower, larger zombie hordes and humanized bots.

const DEFAULT_PRESETS: Dictionary = {
	0: {
		"name": "BEGINNER",
		"zombie_speed_scale": 0.62,
		"zombie_speed_cap": 1.8,
		"zombie_count_scale": 1.30,
		"devil_speed_scale": 0.65,
		"arena_zombie_max": 24,
		"arena_zombie_spawn_ticks": 32,
		"arena_devil_max": 2,
		"bot_speed_scale": 0.78,
		"bot_fire_interval_scale": 1.85,
		"bot_pre_aim_ticks": 10,
		"bot_pause_ticks": 16,
		"bot_enemy_damage_scale": 0.55,
		"bot_aim_inaccuracy_rad": 0.24,
	},
	1: {
		"name": "INTERMEDIATE",
		"zombie_speed_scale": 0.80,
		"zombie_speed_cap": 2.6,
		"zombie_count_scale": 1.35,
		"devil_speed_scale": 0.82,
		"arena_zombie_max": 22,
		"arena_zombie_spawn_ticks": 36,
		"arena_devil_max": 2,
		"bot_speed_scale": 0.88,
		"bot_fire_interval_scale": 1.35,
		"bot_pre_aim_ticks": 6,
		"bot_pause_ticks": 10,
		"bot_enemy_damage_scale": 0.75,
		"bot_aim_inaccuracy_rad": 0.14,
	},
	2: {
		"name": "EXPERT",
		"zombie_speed_scale": 1.00,
		"zombie_speed_cap": 5.0,
		"zombie_count_scale": 1.15,
		"devil_speed_scale": 1.00,
		"arena_zombie_max": 18,
		"arena_zombie_spawn_ticks": 42,
		"arena_devil_max": 2,
		"bot_speed_scale": 0.98,
		"bot_fire_interval_scale": 1.00,
		"bot_pre_aim_ticks": 2,
		"bot_pause_ticks": 4,
		"bot_enemy_damage_scale": 1.00,
		"bot_aim_inaccuracy_rad": 0.05,
	},
	3: {
		"name": "NIGHTMARE",
		"zombie_speed_scale": 1.12,
		"zombie_speed_cap": 5.0,
		"zombie_count_scale": 1.35,
		"devil_speed_scale": 1.08,
		"arena_zombie_max": 24,
		"arena_zombie_spawn_ticks": 30,
		"arena_devil_max": 3,
		"bot_speed_scale": 1.00,
		"bot_fire_interval_scale": 0.85,
		"bot_pre_aim_ticks": 1,
		"bot_pause_ticks": 2,
		"bot_enemy_damage_scale": 1.00,
		"bot_aim_inaccuracy_rad": 0.02,
	},
}

static var _loaded_presets: Dictionary = {}
static var _loaded_once: bool = false


# @GeneratedBy:AI
static func reload_from_disk() -> void:
	_loaded_presets = DEFAULT_PRESETS.duplicate(true)
	_loaded_once = true

	var candidates: Array[String] = []
	var proj_root := ProjectSettings.globalize_path("res://").simplify_path()
	candidates.append(proj_root.get_base_dir().path_join("difficulty_presets.json"))
	candidates.append(OS.get_executable_path().get_base_dir().path_join("difficulty_presets.json"))
	candidates.append(ProjectSettings.globalize_path("user://difficulty_presets.json").simplify_path())

	for path in candidates:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY and typeof(parsed.get("presets", null)) == TYPE_DICTIONARY:
			var raw_p: Dictionary = parsed["presets"]
			for idx in range(4):
				var sk := str(idx)
				if raw_p.has(sk) and typeof(raw_p[sk]) == TYPE_DICTIONARY:
					var merged: Dictionary = DEFAULT_PRESETS[idx].duplicate(true)
					for k in raw_p[sk].keys():
						merged[k] = raw_p[sk][k]
					_loaded_presets[idx] = merged
			return


# @GeneratedBy:AI
static func get_preset(diff_idx: int) -> Dictionary:
	if not _loaded_once:
		reload_from_disk()
	var idx := clampi(diff_idx, 0, 3)
	return _loaded_presets.get(idx, DEFAULT_PRESETS[idx])
