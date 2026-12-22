# @GeneratedBy:AI
extends Node

const SAVE_PATH := "user://boxhead_2play_save.json"

# Exact defaults from CSaveData.as
var sound_active: bool = true
var music_active: bool = true
var high_detail: bool = true

# 0=Beginner, 1=Intermediate, 2=Expert, 3=Nightmare
var difficulty: int = 0
# 0=Slow (0.5x), 1=Normal (1.0x), 2=Fast (2.0x)
var game_speed: int = 1
var devils_active: bool = true
# 0=Off, 1=Bomber Only (explodes on death), 2=Bomber + Ranged Prototype
var green_devil_mode: int = 2
var collisions_active: bool = true
var damage_active: bool = true
# 0=5, 1=10, 2=20, 3=50 frags in Deathmatch
var game_amount: int = 1

# Stage 4 & 5: Coop AI Bots (max 4 total on screen) & Local Arena/TDM Framework
var coop_bot_count: int = 0 # 0..3 in Single, clamped to 0..2 in Coop
var dm_mode_variant: int = 0 # 0=FFA, 1=TDM (Red vs Blue)
var dm_bot_count: int = 0 # 0..4 extra bots in Arena
var dm_p2_is_bot: bool = false # Allow 1 human to play Arena vs/with bots in fullscreen
var dm_zombies_active: bool = false # Optional PvPvE zombies/devils inside Arena

var level_index_single: int = 8
var level_index_coop: int = 0
var level_index_deathmatch: int = 0

# 0=SWAT, 1=Bond, 2=GI Joe, 3=Bambo
var p1_character_index: int = 3
var p2_character_index: int = 0

# 0=P1 Left/P2 Right, 1=P2 Left/P1 Right (exact CSaveData default = 1)
var dm_view_side: int = 1

# Exact default keys from CSaveData.as (Godot Key enum ints)
var p1_keys: Dictionary = {
	"up": KEY_UP,
	"down": KEY_DOWN,
	"left": KEY_LEFT,
	"right": KEY_RIGHT,
	"fire": KEY_SLASH,
	"next_weapon": KEY_PERIOD,
	"prev_weapon": KEY_COMMA,
}

var p2_keys: Dictionary = {
	"up": KEY_W,
	"down": KEY_S,
	"left": KEY_A,
	"right": KEY_D,
	"fire": KEY_SPACE,
	"next_weapon": KEY_E,
	"prev_weapon": KEY_Q,
}

# Local highscores: { "Single_0": [ { "name": "...", "score": 12345 } ] }
var highscores: Dictionary = {}
var last_username: String = "PLAYER"


# @GeneratedBy:AI
func _ready() -> void:
	load_data()


# @GeneratedBy:AI
func get_level_index(mode: String) -> int:
	var total := AssetDB.get_room_count()
	var idx := level_index_single
	match mode:
		"Coop":
			idx = level_index_coop
		"DeathMatch":
			idx = level_index_deathmatch
	return posmod(idx, total)


# @GeneratedBy:AI
func set_level_index(mode: String, idx: int) -> void:
	idx = posmod(idx, AssetDB.get_room_count())
	match mode:
		"Coop":
			level_index_coop = idx
		"DeathMatch":
			level_index_deathmatch = idx
		_:
			level_index_single = idx
	save_data()


# @GeneratedBy:AI
func reset_options() -> void:
	difficulty = 0
	game_speed = 1
	devils_active = true
	green_devil_mode = 2
	collisions_active = true
	damage_active = true
	game_amount = 1
	coop_bot_count = 0
	dm_mode_variant = 0
	dm_bot_count = 0
	dm_p2_is_bot = false
	dm_zombies_active = false
	save_data()


# @GeneratedBy:AI
func reset_controls() -> void:
	p1_keys = {
		"up": KEY_UP,
		"down": KEY_DOWN,
		"left": KEY_LEFT,
		"right": KEY_RIGHT,
		"fire": KEY_SLASH,
		"next_weapon": KEY_PERIOD,
		"prev_weapon": KEY_COMMA,
	}
	p2_keys = {
		"up": KEY_W,
		"down": KEY_S,
		"left": KEY_A,
		"right": KEY_D,
		"fire": KEY_SPACE,
		"next_weapon": KEY_E,
		"prev_weapon": KEY_Q,
	}
	save_data()


# @GeneratedBy:AI
func add_highscore(mode: String, room_idx: int, player_name: String, score: int) -> void:
	var key := "%s_%d" % [mode, room_idx]
	var arr: Array = highscores.get(key, [])
	arr.append({"name": player_name.strip_edges().substr(0, 16), "score": score})
	arr.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	if arr.size() > 10:
		arr.resize(10)
	highscores[key] = arr
	last_username = player_name.strip_edges().substr(0, 16)
	save_data()


# @GeneratedBy:AI
func save_data() -> void:
	var payload := {
		"sound_active": sound_active,
		"music_active": music_active,
		"high_detail": high_detail,
		"difficulty": difficulty,
		"game_speed": game_speed,
		"devils_active": devils_active,
		"green_devil_mode": green_devil_mode,
		"collisions_active": collisions_active,
		"damage_active": damage_active,
		"game_amount": game_amount,
		"coop_bot_count": coop_bot_count,
		"dm_mode_variant": dm_mode_variant,
		"dm_bot_count": dm_bot_count,
		"dm_p2_is_bot": dm_p2_is_bot,
		"dm_zombies_active": dm_zombies_active,
		"level_index_single": level_index_single,
		"level_index_coop": level_index_coop,
		"level_index_deathmatch": level_index_deathmatch,
		"p1_character_index": p1_character_index,
		"p2_character_index": p2_character_index,
		"dm_view_side": dm_view_side,
		"p1_keys": p1_keys,
		"p2_keys": p2_keys,
		"highscores": highscores,
		"last_username": last_username,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


# @GeneratedBy:AI
func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	sound_active = bool(parsed.get("sound_active", sound_active))
	music_active = bool(parsed.get("music_active", music_active))
	high_detail = bool(parsed.get("high_detail", high_detail))
	difficulty = int(parsed.get("difficulty", difficulty))
	game_speed = int(parsed.get("game_speed", game_speed))
	devils_active = bool(parsed.get("devils_active", devils_active))
	green_devil_mode = clampi(int(parsed.get("green_devil_mode", green_devil_mode)), 0, 2)
	collisions_active = bool(parsed.get("collisions_active", collisions_active))
	damage_active = bool(parsed.get("damage_active", damage_active))
	game_amount = int(parsed.get("game_amount", game_amount))
	coop_bot_count = clampi(int(parsed.get("coop_bot_count", coop_bot_count)), 0, 3)
	dm_mode_variant = clampi(int(parsed.get("dm_mode_variant", dm_mode_variant)), 0, 1)
	dm_bot_count = clampi(int(parsed.get("dm_bot_count", dm_bot_count)), 0, 4)
	dm_p2_is_bot = bool(parsed.get("dm_p2_is_bot", dm_p2_is_bot))
	dm_zombies_active = bool(parsed.get("dm_zombies_active", dm_zombies_active))
	level_index_single = int(parsed.get("level_index_single", level_index_single))
	level_index_coop = int(parsed.get("level_index_coop", level_index_coop))
	level_index_deathmatch = int(parsed.get("level_index_deathmatch", level_index_deathmatch))
	var max_char := maxi(0, AssetDB.CHARACTER_IDS.size() - 1)
	p1_character_index = clampi(int(parsed.get("p1_character_index", p1_character_index)), 0, max_char)
	p2_character_index = clampi(int(parsed.get("p2_character_index", p2_character_index)), 0, max_char)
	dm_view_side = int(parsed.get("dm_view_side", dm_view_side)) % 2
	last_username = str(parsed.get("last_username", last_username))
	if parsed.has("p1_keys") and typeof(parsed["p1_keys"]) == TYPE_DICTIONARY:
		for k in p1_keys.keys():
			if parsed["p1_keys"].has(k):
				p1_keys[k] = int(parsed["p1_keys"][k])
	if parsed.has("p2_keys") and typeof(parsed["p2_keys"]) == TYPE_DICTIONARY:
		for k in p2_keys.keys():
			if parsed["p2_keys"].has(k):
				p2_keys[k] = int(parsed["p2_keys"][k])
	if parsed.has("highscores") and typeof(parsed["highscores"]) == TYPE_DICTIONARY:
		highscores = parsed["highscores"]


# @GeneratedBy:AI
func key_to_label(keycode: int) -> String:
	match keycode:
		KEY_UP: return "ARROW UP"
		KEY_DOWN: return "ARROW DOWN"
		KEY_LEFT: return "ARROW LEFT"
		KEY_RIGHT: return "ARROW RIGHT"
		KEY_SPACE: return "' '"
		KEY_SLASH: return "'/'"
		KEY_PERIOD: return "'.'"
		KEY_COMMA: return "','"
		_:
			var s := OS.get_keycode_string(keycode)
			if s.length() == 1:
				return "'%s'" % s
			return s
