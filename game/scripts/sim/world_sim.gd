# @GeneratedBy:AI
class_name WorldSim
extends RefCounted

const BotAIScript = preload("res://scripts/sim/bot_ai.gd")
const DifficultyCfg = preload("res://scripts/core/difficulty_config.gd")
const CELL_SIZE: float = 32.0
const BASE_FPS: float = 25.0

const FLAG_COLLIDABLE: int = 1
const FLAG_SORT_FLOOR: int = 16
const FLAG_DEAD: int = 32

const AFFECT_BULLET: int = 1
const AFFECT_EXPLOSION: int = 4
const AFFECT_ZOMBIE_ATTACK: int = 64
const AFFECT_PLAYER_LOS: int = 128
const AFFECT_DEVIL_ATTACK: int = 256
const AFFECT_FIREBALL: int = 512

const WEAPON_ORDER: Array[String] = [
	"pistol", "uzi", "shotgun", "barrel", "grenade",
	"fakewall", "mine", "rocket", "chargepack", "railgun",
]

const WEAPON_SPECS: Dictionary = {
	"pistol":     {"name": "Pistol",          "short": "Pistol",   "fire_rate": 8,  "ammo": 999999, "damage": 26.0,  "auto": false, "on_release": false, "range": 8.0,  "key": 1, "muzzle": "muzzle_pistol",  "sfx": "pistol_fire"},
	"uzi":        {"name": "UZI",             "short": "UZI",      "fire_rate": 4,  "ammo": 100,    "damage": 35.0,  "auto": true,  "on_release": false, "range": 8.0,  "key": 2, "muzzle": "muzzle_uzi",     "sfx": "uzi_fire"},
	"shotgun":    {"name": "Shotgun",         "short": "Shotgun",  "fire_rate": 12, "ammo": 20,     "damage": 51.0,  "auto": false, "on_release": false, "range": 7.0,  "key": 3, "muzzle": "muzzle_shotgun", "sfx": "shotgun_fire"},
	"barrel":     {"name": "Barrels",         "short": "Barrels",  "fire_rate": 1,  "ammo": 10,     "damage": 150.0, "auto": false, "on_release": false, "range": 1.0,  "key": 4, "muzzle": "",               "sfx": "barrel_place"},
	"grenade":    {"name": "Grenades",        "short": "Grenades", "fire_rate": 12, "ammo": 20,     "damage": 150.0, "auto": false, "on_release": true,  "range": 6.0,  "key": 5, "muzzle": "",               "sfx": ""},
	"fakewall":   {"name": "Fake Walls",      "short": "Walls",    "fire_rate": 1,  "ammo": 5,      "damage": 100.0, "auto": false, "on_release": false, "range": 1.0,  "key": 6, "muzzle": "",               "sfx": "barrel_place"},
	"mine":       {"name": "Claymore",        "short": "Mines",    "fire_rate": 1,  "ammo": 10,     "damage": 100.0, "auto": false, "on_release": false, "range": 1.0,  "key": 7, "muzzle": "",               "sfx": "mine_place"},
	"rocket":     {"name": "Rocket Launcher", "short": "Rockets",  "fire_rate": 12, "ammo": 20,     "damage": 250.0, "auto": false, "on_release": false, "range": 20.0, "key": 8, "muzzle": "",               "sfx": "rocket_fire"},
	"chargepack": {"name": "Charge Packs",    "short": "Charges",  "fire_rate": 1,  "ammo": 10,     "damage": 150.0, "auto": false, "on_release": false, "range": 1.0,  "key": 9, "muzzle": "",               "sfx": "mine_place"},
	"railgun":    {"name": "Railgun",         "short": "Railgun",  "fire_rate": 5,  "ammo": 15,     "damage": 100.0, "auto": false, "on_release": false, "range": 10.0, "key": 0, "muzzle": "muzzle_railgun", "sfx": "railgun_fire"},
}

const DM_KILL_TARGETS: Array[int] = [5, 10, 20, 50]

var game_mode: String = "Single" # "Single", "Coop", "DeathMatch"
var room_index: int = 0
var room_data: Dictionary = {}
var map: BoxMap
var upgrades: UpgradesSystem
var input_ctrl: InputController
var damage_active: bool = true

var paused: bool = false
var tick: int = 0
var complete_state: String = "" # "", "quit", "player dead", "player1 wins", "player2 wins"

var _next_uid: int = 0
var things: Array = []
var players: Array = [] # Ordered list of player dicts
var _pending_add: Array = []
var _pending_delete: Dictionary = {}

# Spawn points from room_data
var sp_zombie: Array = []
var sp_devil: Array = []
var sp_player: Array = []
var sp_player_start: Dictionary = {}
var timed_spawners: Array = [] # Custom-map timed respawners for barrels/mines/fake_walls

# Camera & visual FX state
var screen_size: Vector2 = Vector2(640.0, 480.0)
var track_pos: Vector2 = Vector2.ZERO
var last_track_pos: Vector2 = Vector2.ZERO
var has_last_track: bool = false
var camera_rect: Rect2 = Rect2(0, 0, 640, 480)
var dm_camera_rects: Array[Rect2] = [Rect2(0, 0, 480, 480), Rect2(0, 0, 480, 480)]
var shake: Vector2 = Vector2.ZERO
var brightness: float = 0.0

# HUD & Decals queues consumed by renderer
var total_score: int = 0
var p1_deaths: int = 0
var p2_deaths: int = 0
var floating_scores: Array = []
var hud_messages: Array = []
var pending_decals: Array = [] # { "type": "blood"|"scorch", "x": float, "y": float }

# Stage 4 & 5: Arena / TDM scoreboard, wheel multiplier & winner metadata
var arena_mode: String = "CLASSIC" # "CLASSIC", "FFA", "TDM"
var arena_target_score: int = 200
var arena_scores: Dictionary = {} # key: team_id (TDM: 1/2) or player_index (FFA) -> int
var arena_wheels: Dictionary = {} # key -> float (0.0..10.0), adds floor(wheel) pts/sec!
var arena_wheel_timers: Dictionary = {} # key -> int ticks before wheel starts decaying
var arena_winner_text: String = ""
var arena_winner_char_idx: int = 0

# Ambience state
var _ambience_ticker: int = 0
var _ambience_sample_idx: int = 0
var _devil_spawn_seq: int = 0


# @GeneratedBy:AI
func setup(mode: String, r_idx: int) -> void:
	game_mode = mode
	room_index = r_idx
	room_data = AssetDB.get_room_data(r_idx)
	damage_active = true if mode == "DeathMatch" else SaveData.damage_active

	map = BoxMap.new()
	map.setup(room_data)

	upgrades = UpgradesSystem.new()
	upgrades.setup(self)

	input_ctrl = InputController.new()
	input_ctrl.setup(mode == "Single")

	paused = false
	tick = 0
	complete_state = ""
	_next_uid = 0
	things.clear()
	players.clear()
	_pending_add.clear()
	_pending_delete.clear()
	floating_scores.clear()
	hud_messages.clear()
	pending_decals.clear()
	total_score = 0
	p1_deaths = 0
	p2_deaths = 0
	shake = Vector2.ZERO
	brightness = 0.0
	has_last_track = false
	_devil_spawn_seq = 0
	arena_scores.clear()
	arena_wheels.clear()
	arena_wheel_timers.clear()
	arena_winner_text = ""
	arena_winner_char_idx = SaveData.p1_character_index

	_init_room_objects()
	_validate_spawns()

	# Determine Arena variant & spawn players / AI bots
	if game_mode == "DeathMatch":
		var use_ext := (SaveData.dm_bot_count > 0 or SaveData.dm_p2_is_bot or SaveData.dm_mode_variant == 1 or SaveData.dm_zombies_active)
		if not use_ext:
			arena_mode = "CLASSIC"
		else:
			arena_mode = "TDM" if SaveData.dm_mode_variant == 1 else "FFA"
		arena_target_score = DM_KILL_TARGETS[clampi(SaveData.game_amount, 0, 3)] * 20
		_spawn_arena_roster()
	else:
		arena_mode = "CLASSIC"
		_spawn_coop_roster()

	upgrades.apply_difficulty(SaveData.difficulty, game_mode)
	if game_mode == "DeathMatch":
		for p in players:
			_reset_player_weapons(p)
			# Extended Arena starts with un-upgraded base firearms so gunfights are tactical & fair!
			if arena_mode != "CLASSIC":
				for wid in ["uzi", "shotgun", "railgun", "rocket"]:
					if p["weapons"].has(wid):
						p["weapons"][wid]["active"] = true
						var base_a: int = int(p["weapons"][wid]["base"]["total_ammo"])
						# Keep rocket ammo modest in Arena to prevent explosion spam
						p["weapons"][wid]["ammo"] = mini(base_a, 4) if wid == "rocket" else base_a

	# Initialize camera immediately
	_flush_pending()
	_update_cameras()


# @GeneratedBy:AI
func is_arena_extended() -> bool:
	return game_mode == "DeathMatch" and arena_mode != "CLASSIC"


# @GeneratedBy:AI
func is_split_screen() -> bool:
	if game_mode != "DeathMatch":
		return false
	var human_cnt := 0
	for p in players:
		if not bool(p.get("is_bot", false)):
			human_cnt += 1
	return human_cnt >= 2


# @GeneratedBy:AI
func _pick_distinct_bot_char(used_chars: Array[int]) -> int:
	var total := AssetDB.get_character_count()
	for ci in range(total):
		if not used_chars.has(ci):
			used_chars.append(ci)
			return ci
	return randi() % maxi(1, total)


# @GeneratedBy:AI
func _spawn_coop_roster() -> void:
	var used_chars: Array[int] = [SaveData.p1_character_index]
	var p1 := _spawn_player_0()
	p1["team_id"] = 1
	p1["is_bot"] = false
	p1["bot_label"] = ""

	var max_bots := 3
	if game_mode == "Coop":
		used_chars.append(SaveData.p2_character_index)
		var p2 := _spawn_player_other(1, false, SaveData.p2_character_index, 1, "")
		max_bots = 2
		p2["team_id"] = 1

	var num_bots := clampi(SaveData.coop_bot_count, 0, max_bots)
	for b_i in range(num_bots):
		var c_idx := _pick_distinct_bot_char(used_chars)
		var p_idx := players.size()
		_spawn_player_other(p_idx, true, c_idx, 1, "BOT %d" % (b_i + 1))

	upgrades.squad_size = players.size()
	upgrades.set_level(1, true)


# @GeneratedBy:AI
func _spawn_arena_roster() -> void:
	var used_chars: Array[int] = [SaveData.p1_character_index]
	var p1 := _spawn_player_0()
	p1["is_bot"] = false
	p1["team_id"] = 1 if arena_mode == "TDM" else 0
	p1["bot_label"] = "1P·RED" if arena_mode == "TDM" else "1P"

	var p2_is_bot := SaveData.dm_p2_is_bot
	var p2_char := _pick_distinct_bot_char(used_chars) if p2_is_bot else SaveData.p2_character_index
	if not used_chars.has(p2_char):
		used_chars.append(p2_char)

	var extra_bots := clampi(SaveData.dm_bot_count, 0, 4)
	# In TDM: if 2 humans & >=2 extra bots, put both humans on RED vs BLUE bots!
	# Otherwise put P1 on RED and P2 on BLUE so teams stay balanced.
	var p2_team := 0
	if arena_mode == "TDM":
		p2_team = 1 if (not p2_is_bot and extra_bots >= 2) else 2
	var p2_lbl := ""
	if arena_mode == "TDM":
		p2_lbl = ("BOT 1·" if p2_is_bot else "2P·") + ("RED" if p2_team == 1 else "BLUE")
	elif p2_is_bot:
		p2_lbl = "BOT 1"
	else:
		p2_lbl = "2P"
	_spawn_player_other(1, p2_is_bot, p2_char, p2_team, p2_lbl)

	var bot_num := 2 if p2_is_bot else 1
	for _i in range(extra_bots):
		var c_idx := _pick_distinct_bot_char(used_chars)
		var p_idx := players.size()
		var t_id := 0
		if arena_mode == "TDM":
			# Balance Red vs Blue team headcount
			var red_c := 0
			var blue_c := 0
			for ex in players:
				if int(ex.get("team_id", 0)) == 1:
					red_c += 1
				elif int(ex.get("team_id", 0)) == 2:
					blue_c += 1
			t_id = 1 if red_c < blue_c else 2
		var lbl := "BOT %d" % bot_num
		if arena_mode == "TDM":
			lbl += "·RED" if t_id == 1 else "·BLUE"
		_spawn_player_other(p_idx, true, c_idx, t_id, lbl)
		bot_num += 1

	# Initialize Arena scoreboard keys
	if arena_mode == "TDM":
		for tid in [1, 2]:
			arena_scores[tid] = 0
			arena_wheels[tid] = 0.0
			arena_wheel_timers[tid] = 0
	elif arena_mode == "FFA":
		for p in players:
			var k := int(p["player_index"])
			arena_scores[k] = 0
			arena_wheels[k] = 0.0
			arena_wheel_timers[k] = 0


# @GeneratedBy:AI
func dispose() -> void:
	if upgrades != null:
		upgrades.world = null
	for t in things:
		t["col_cell"] = null
		t["obj_cell"] = null
		t["dir_cell"] = null
	things.clear()
	players.clear()
	sp_zombie.clear()
	sp_devil.clear()
	sp_player.clear()
	sp_player_start.clear()
	timed_spawners.clear()
	if map != null:
		for row in map.cells:
			for c in row:
				c.objects.clear()
		map.cells.clear()


# @GeneratedBy:AI
func _init_room_objects() -> void:
	sp_zombie.clear()
	sp_devil.clear()
	sp_player.clear()
	sp_player_start = {}

	for sp in room_data.get("zombie_spawns", []):
		var p := Vector2(float(sp[0]), float(sp[1]))
		sp_zombie.append({"pos": p, "cell": map.get_cell(p.x, p.y), "next_cell": null})
	for sp in room_data.get("devil_spawns", []):
		var p := Vector2(float(sp[0]), float(sp[1]))
		sp_devil.append({"pos": p, "cell": map.get_cell(p.x, p.y), "next_cell": null})
	for sp in room_data.get("player1_spawns", []):
		var entry := {"pos": Vector2(float(sp["x"]), float(sp["y"])), "angle": float(sp["angle"]), "cell": map.get_cell(float(sp["x"]), float(sp["y"]))}
		sp_player_start = entry
		sp_player.append(entry)
	for sp in room_data.get("player2_spawns", []):
		var entry := {"pos": Vector2(float(sp["x"]), float(sp["y"])), "angle": float(sp["angle"]), "cell": map.get_cell(float(sp["x"]), float(sp["y"]))}
		sp_player.append(entry)

	for b in room_data.get("barrels", []):
		_spawn_barrel(Vector2(float(b[0]), float(b[1])), 0, 100.0)
	for w in room_data.get("walls", []):
		_spawn_fake_wall(Vector2(float(w[0]), float(w[1])), 0)
	for mn in room_data.get("mines", []):
		_spawn_mine(Vector2(float(mn[0]), float(mn[1])), 0, 100.0)
	for pk in room_data.get("pickups", []):
		_spawn_pickup(Vector2(float(pk[0]), float(pk[1])), false, 0)

	timed_spawners.clear()
	for ts in room_data.get("timed_spawns", []):
		if typeof(ts) != TYPE_DICTIONARY:
			continue
		var ptype := str(ts.get("type", "barrel"))
		if ptype != "barrel" and ptype != "mine" and ptype != "fake_wall":
			continue
		var pos := Vector2(float(ts.get("x", 1.5)), float(ts.get("y", 1.5)))
		var interval_sec := maxf(1.0, float(ts.get("interval", 15.0)))
		var interval_ticks := maxi(25, int(round(interval_sec * BASE_FPS)))
		var initial_spawn := bool(ts.get("initial", true))
		var entry := {
			"type": ptype,
			"pos": pos,
			"cell": map.get_cell(pos.x, pos.y),
			"interval_ticks": interval_ticks,
			"timer": 0 if initial_spawn else interval_ticks,
			"active_uid": 0,
		}
		if initial_spawn:
			var spawned := _spawn_timed_prop(entry)
			if not spawned.is_empty():
				entry["active_uid"] = int(spawned["uid"])
		timed_spawners.append(entry)


# @GeneratedBy:AI
func _spawn_timed_prop(entry: Dictionary) -> Dictionary:
	var pos: Vector2 = entry["pos"]
	match str(entry["type"]):
		"barrel":
			return _spawn_barrel(pos, 0, 100.0)
		"mine":
			return _spawn_mine(pos, 0, 100.0)
		"fake_wall":
			return _spawn_fake_wall(pos, 0)
	return {}


# @GeneratedBy:AI
func _is_thing_alive(uid: int) -> bool:
	if uid <= 0 or _pending_delete.has(uid):
		return false
	for t in things:
		if int(t["uid"]) == uid:
			return true
	for t in _pending_add:
		if int(t["uid"]) == uid:
			return true
	return false


# @GeneratedBy:AI
func _update_timed_spawns() -> void:
	if timed_spawners.is_empty():
		return
	for entry in timed_spawners:
		var uid := int(entry["active_uid"])
		if uid > 0:
			if _is_thing_alive(uid):
				continue
			# Prop was destroyed / detonated — start respawn countdown
			entry["active_uid"] = 0
			entry["timer"] = int(entry["interval_ticks"])
			continue
		var rem := int(entry["timer"])
		if rem > 0:
			entry["timer"] = rem - 1
			continue
		# Ready to respawn — verify cell is free of blocking walls/objects/actors
		var cell: BoxMap.Cell = entry["cell"]
		if cell == null:
			continue
		var ptype := str(entry["type"])
		var block_mask := BoxMap.COLLIDE_STATIC_IMPASSABLE | BoxMap.COLLIDE_OBJECT
		if ptype != "mine":
			block_mask |= BoxMap.COLLIDE_CREATURE | BoxMap.COLLIDE_PLAYER
		else:
			block_mask |= BoxMap.COLLIDE_CREATURE
		if (cell.collide & block_mask) != 0:
			continue
		if ptype == "mine" and not cell.contains_class("mine").is_empty():
			continue
		var spawned := _spawn_timed_prop(entry)
		if not spawned.is_empty():
			entry["active_uid"] = int(spawned["uid"])


# @GeneratedBy:AI
func _validate_spawns() -> void:
	for arr in [sp_zombie, sp_devil]:
		for i in range(arr.size() - 1, -1, -1):
			var nc := map.valid_move_cell(arr[i]["cell"])
			if nc == null:
				arr.remove_at(i)
			else:
				arr[i]["next_cell"] = nc


# @GeneratedBy:AI
func _alloc_uid() -> int:
	_next_uid += 1
	return _next_uid


# @GeneratedBy:AI
func _add_thing(t: Dictionary) -> Dictionary:
	_pending_add.append(t)
	return t


# @GeneratedBy:AI
func _mark_delete(t: Dictionary) -> void:
	_pending_delete[int(t["uid"])] = true


# @GeneratedBy:AI
func _flush_pending() -> void:
	if not _pending_delete.is_empty():
		var kept: Array = []
		for t in things:
			var uid: int = int(t["uid"])
			if _pending_delete.has(uid):
				_dispose_thing(t)
			else:
				kept.append(t)
		things = kept
		_pending_delete.clear()
	if not _pending_add.is_empty():
		for t in _pending_add:
			things.append(t)
		_pending_add.clear()


# @GeneratedBy:AI
func _dispose_thing(t: Dictionary) -> void:
	map.mapwho_remove(t)
	_clear_collide_cell(t)
	if t["class_id"] == "barrel" or t["class_id"] == "fake_wall":
		var c: BoxMap.Cell = t.get("obj_cell")
		if c != null:
			c.collide &= ~BoxMap.COLLIDE_OBJECT


# =====================================================================
# Spawn Helpers (exact CWorld.Spawn_*)
# =====================================================================

# @GeneratedBy:AI
func _find_spawn_valid(sp_list: Array, strict: bool) -> Dictionary:
	if sp_list.is_empty():
		return {}
	var mask := BoxMap.COLLIDE_NO_SPAWN if strict else BoxMap.COLLIDE_CREATURE
	var n := sp_list.size()
	var idx := randi() % n
	for _i in range(n):
		var s: Dictionary = sp_list[idx]
		var c1: BoxMap.Cell = s["cell"]
		var c2: BoxMap.Cell = s["next_cell"]
		var comb := c1.collide | (c2.collide if c2 != null else 0)
		if (comb & mask) == 0:
			return s
		idx = (idx + 1) % n
	return {}


# @GeneratedBy:AI
func _find_player_spawn_relative(other_pos: Vector2, want_close: bool) -> Dictionary:
	if sp_player.is_empty():
		return sp_player_start
	var n := sp_player.size()
	var idx := randi() % n
	var best: Dictionary = {}
	var best_d := 1e18 if want_close else -1.0
	var mask := BoxMap.COLLIDE_NO_SPAWN | BoxMap.COLLIDE_PLAYER
	for _i in range(n):
		var s: Dictionary = sp_player[idx]
		var c: BoxMap.Cell = s["cell"]
		if (c.collide & mask) == 0:
			var sp_p: Vector2 = s["pos"]
			var within := not (absf(other_pos.x - sp_p.x) > 19.0 or absf(other_pos.y - sp_p.y) > 13.0)
			if within:
				var d2 := sp_p.distance_squared_to(other_pos)
				if want_close:
					if d2 < best_d and d2 >= 4.0:
						best_d = d2
						best = s
				else:
					if d2 >= best_d:
						best_d = d2
						best = s
		idx = (idx + 1) % n
	return best if not best.is_empty() else sp_player[randi() % n]


# @GeneratedBy:AI
func _spawn_player_0() -> Dictionary:
	var s := sp_player_start if not sp_player_start.is_empty() else _find_spawn_valid(sp_player, true)
	if s.is_empty():
		s = {"pos": Vector2(float(map.grid_w) * 0.5, float(map.grid_h) * 0.5), "angle": 0.0}
	return _create_player(0, s["pos"], float(s.get("angle", 0.0)), false, SaveData.p1_character_index, 0, "")


# @GeneratedBy:AI
func _spawn_player_other(p_idx: int, is_bot: bool = false, char_override: int = -1, team_id: int = 0, bot_label: String = "") -> Dictionary:
	var other_pos := Vector2(float(map.grid_w) * 0.5, float(map.grid_h) * 0.5)
	if not players.is_empty():
		other_pos = Vector2(float(players[0]["x"]), float(players[0]["y"]))
	var s := _find_player_spawn_relative(other_pos, game_mode != "DeathMatch")
	var c_idx := char_override if char_override >= 0 else SaveData.p2_character_index
	return _create_player(p_idx, s["pos"], float(s.get("angle", 0.0)), is_bot, c_idx, team_id, bot_label)


# @GeneratedBy:AI
func spawn_zombie() -> bool:
	var s := _find_spawn_valid(sp_zombie, true)
	if s.is_empty():
		return false
	upgrades.zombie_active += 1
	_create_zombie(s["pos"])
	return true


# @GeneratedBy:AI
func spawn_devil() -> bool:
	var s := _find_spawn_valid(sp_devil, false)
	if s.is_empty():
		return false
	upgrades.devil_active += 1
	_devil_spawn_seq += 1
	var gd_mode := SaveData.green_devil_mode
	var spawn_green := false
	if gd_mode > 0:
		# Guarantee a Green Devil on the 2nd devil spawn for vivid red+green contrast, then ~38% thereafter
		if _devil_spawn_seq == 2 or randf() < 0.38:
			spawn_green = true
	if spawn_green:
		_create_green_devil(s["pos"])
	else:
		_create_devil(s["pos"])
	return true


# @GeneratedBy:AI
func spawn_green_devil() -> bool:
	var s := _find_spawn_valid(sp_devil, false)
	if s.is_empty():
		return false
	upgrades.devil_active += 1
	_devil_spawn_seq += 1
	_create_green_devil(s["pos"])
	return true


# =====================================================================
# Thing Constructors
# =====================================================================

# @GeneratedBy:AI
func _make_base_thing(cid: String, pos: Vector2, angle: float, owner_id: int) -> Dictionary:
	var uid := _alloc_uid()
	return {
		"uid": uid,
		"owner_id": owner_id if owner_id != 0 else uid,
		"class_id": cid,
		"x": pos.x,
		"y": pos.y,
		"z": 0.0,
		"dx": 0.0,
		"dy": 0.0,
		"dz": 0.0,
		"angle": wrap_angle(angle),
		"radius": 0.45,
		"height": 1.5,
		"flags": 0,
		"affect_flags": 0,
		"affectors": [],
		"alpha": 1.0,
		"visible": true,
		"cell_x": -999,
		"cell_y": -999,
		"col_cell": null,
		"col_cell_flags": 0,
	}


# @GeneratedBy:AI
func _create_player(p_idx: int, pos: Vector2, angle: float, is_bot: bool = false, char_override: int = -1, team_id: int = 0, bot_label: String = "") -> Dictionary:
	var t := _make_base_thing("player", Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5), angle, 0)
	var char_idx: int = char_override if char_override >= 0 else (SaveData.p1_character_index if p_idx == 0 else SaveData.p2_character_index)
	char_idx = clampi(char_idx, 0, AssetDB.CHARACTER_IDS.size() - 1)
	t["player_index"] = p_idx
	t["char_index"] = char_idx
	t["is_bot"] = is_bot
	t["team_id"] = team_id
	t["bot_label"] = bot_label
	t["last_attacker_id"] = 0
	t["actor_id"] = AssetDB.CHARACTER_IDS[char_idx]
	t["flags"] = FLAG_COLLIDABLE
	t["affect_flags"] = AFFECT_BULLET | AFFECT_EXPLOSION | AFFECT_ZOMBIE_ATTACK | AFFECT_PLAYER_LOS | AFFECT_FIREBALL
	var base_spd := 0.16
	if is_bot:
		var dp: Dictionary = DifficultyCfg.get_preset(SaveData.difficulty)
		var bscale := float(dp.get("bot_speed_scale", 0.88))
		# Keep friendly Coop bots brisk enough to follow humans; scale Arena rival bots by difficulty!
		base_spd *= (bscale if game_mode == "DeathMatch" else maxf(0.90, bscale))
	t["speed"] = base_spd
	t["mass"] = 2.0
	t["max_life"] = 200.0
	t["life"] = 200.0
	t["invincible"] = 200 if game_mode != "DeathMatch" else 50
	t["state"] = "PLAYER_CONTROL"
	t["base_state"] = "PLAYER_CONTROL"
	t["return_state"] = "PLAYER_CONTROL"
	t["state_count"] = 0.0
	t["return_angle"] = angle
	t["anim_key"] = "pistolstand"
	t["anim_frame"] = 0.0
	t["weapons"] = {}
	for wid in WEAPON_ORDER:
		t["weapons"][wid] = _make_weapon(wid, wid == "pistol")
	t["current_weapon"] = "pistol"
	if is_bot:
		BotAIScript.init_bot_memory(t)
	map.mapwho_move(t)
	_set_collide_cell(t, float(t["x"]), float(t["y"]), BoxMap.COLLIDE_PLAYER)
	upgrades.total_player_count += 1
	upgrades.player_count += 1
	players.append(t)
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _make_weapon(wid: String, active: bool) -> Dictionary:
	var sp: Dictionary = WEAPON_SPECS[wid]
	var w := {
		"id": wid,
		"name": sp["name"],
		"short": sp["short"],
		"active": active,
		"base": {
			"fire_rate": sp["fire_rate"],
			"total_ammo": sp["ammo"],
			"damage": sp["damage"],
			"auto": sp["auto"],
			"range": sp["range"],
		},
		"fire_rate": int(sp["fire_rate"]),
		"fire_cd": 0,
		"total_ammo": int(sp["ammo"]),
		"ammo": int(sp["ammo"]),
		"damage": float(sp["damage"]),
		"auto": bool(sp["auto"]),
		"on_release": bool(sp["on_release"]),
		"range": float(sp["range"]),
		"bigger_bang": 0,
		"cluster": 0,
		"wide_shot": 0,
		"detonate_next": false,
		"upg_ver": -1,
	}
	upgrades.apply_weapon_upgrades(w)
	return w


# @GeneratedBy:AI
func _create_zombie(pos: Vector2) -> Dictionary:
	var t := _make_base_thing("zombie", Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5), 0.0, 0)
	t["actor_id"] = "zombie"
	t["flags"] = 0
	t["radius"] = 0.45
	t["height"] = 1.5
	t["base_speed"] = 0.02
	t["speed"] = 0.02 * upgrades.zombie_speed_mult
	t["mass"] = 1.0
	t["max_life"] = 100.0
	t["life"] = 100.0
	t["damage"] = 50.0
	t["score"] = 100
	t["anim_key"] = "stand"
	t["anim_frame"] = 0.0
	t["state"] = ""
	t["base_state"] = "ENTER_MAP"
	t["return_state"] = "ENTER_MAP"
	t["state_count"] = 0.0
	t["target_angle"] = 0.0
	t["angle_delta"] = 0.0
	t["return_angle"] = 0.0
	map.mapwho_move(t)
	_creature_enter_map_init(t)
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _create_devil(pos: Vector2) -> Dictionary:
	var t := _make_base_thing("devil", Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5), 0.0, 0)
	t["actor_id"] = "devil"
	t["devil_variant"] = "red"
	t["flags"] = 0
	t["radius"] = 0.42
	t["height"] = 1.8
	t["base_speed"] = 0.04
	t["speed"] = 0.04 * upgrades.devil_speed_mult
	t["mass"] = 5.0
	t["max_life"] = 1000.0
	t["life"] = 1000.0
	t["attack_range"] = 5.0
	t["attack_damage"] = 50.0
	t["fire_rate"] = 0
	t["fire_cd"] = 5
	t["can_attack"] = true
	t["attack_angle"] = 0.0
	t["dmg_multiply"] = false
	t["score"] = 1000
	t["anim_key"] = "stand"
	t["anim_frame"] = 0.0
	t["state"] = ""
	t["base_state"] = "ENTER_MAP"
	t["return_state"] = "ENTER_MAP"
	t["state_count"] = 0.0
	t["target_angle"] = 0.0
	t["angle_delta"] = 0.0
	t["return_angle"] = 0.0
	map.mapwho_move(t)
	_creature_enter_map_init(t)
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _create_green_devil(pos: Vector2) -> Dictionary:
	# Green Devil (Bomber): exact same body scale as Red Devil, explodes on death when killed!
	var t := _create_devil(pos)
	t["actor_id"] = "green_devil"
	t["devil_variant"] = "green"
	t["base_speed"] = 0.038
	t["speed"] = 0.038 * upgrades.devil_speed_mult
	t["max_life"] = 550.0
	t["life"] = 550.0
	t["attack_range"] = 4.5
	t["attack_damage"] = 35.0
	t["fire_rate"] = 38
	t["fire_cd"] = 15
	t["melee_damage"] = 45.0
	t["death_explosion_damage"] = 170.0
	t["death_exploded"] = false
	t["score"] = 800
	return t


# @GeneratedBy:AI
func _spawn_barrel(pos: Vector2, owner_id: int, damage: float) -> Dictionary:
	var cpos := Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5)
	var t := _make_base_thing("barrel", cpos, 0.0, 0) # MakeIDUnique!
	t["placer_id"] = owner_id
	t["damage"] = damage
	t["height"] = 1.0
	t["radius"] = 0.0
	t["affect_flags"] = AFFECT_BULLET | AFFECT_EXPLOSION | AFFECT_DEVIL_ATTACK | AFFECT_FIREBALL
	map.mapwho_move(t)
	var cell := map.get_cell(cpos.x, cpos.y)
	cell.collide |= BoxMap.COLLIDE_OBJECT
	t["obj_cell"] = cell
	if (cell.collide & BoxMap.COLLIDE_PLAYER) != 0:
		t["obj_state"] = "WAIT_PLAYER"
	else:
		t["radius"] = 0.42
		t["flags"] |= FLAG_COLLIDABLE
		t["obj_state"] = "NORMAL"
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _spawn_fake_wall(pos: Vector2, owner_id: int) -> Dictionary:
	var cpos := Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5)
	var t := _make_base_thing("fake_wall", cpos, 0.0, 0) # MakeIDUnique!
	t["placer_id"] = owner_id
	t["max_life"] = 1000.0
	t["life"] = 1000.0
	t["height"] = 1.0
	t["radius"] = 0.0
	t["sprite_frame"] = 0
	t["affect_flags"] = AFFECT_BULLET | AFFECT_EXPLOSION | AFFECT_ZOMBIE_ATTACK | AFFECT_DEVIL_ATTACK | AFFECT_FIREBALL
	map.mapwho_move(t)
	var cell := map.get_cell(cpos.x, cpos.y)
	cell.collide |= BoxMap.COLLIDE_OBJECT
	t["obj_cell"] = cell
	if (cell.collide & BoxMap.COLLIDE_PLAYER) != 0:
		t["obj_state"] = "WAIT_PLAYER"
	else:
		t["radius"] = 0.42
		t["flags"] |= FLAG_COLLIDABLE
		t["obj_state"] = "NORMAL"
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _spawn_mine(pos: Vector2, owner_id: int, damage: float) -> Dictionary:
	var cpos := Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5)
	var t := _make_base_thing("mine", cpos, 0.0, owner_id)
	t["damage"] = damage
	t["flags"] = FLAG_SORT_FLOOR
	t["sprite_frame"] = 0.0
	t["test_flags"] = BoxMap.COLLIDE_CREATURE | (BoxMap.COLLIDE_PLAYER if game_mode == "DeathMatch" else 0)
	t["obj_cell"] = map.get_cell(cpos.x, cpos.y)
	t["obj_state"] = "WAIT_CLEAR" if game_mode == "DeathMatch" else "ARMED"
	t["detonate_cd"] = 0
	map.mapwho_move(t)
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _spawn_chargepack(pos: Vector2, owner_id: int, damage: float) -> Dictionary:
	var cpos := Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5)
	var t := _make_base_thing("chargepack", cpos, 0.0, owner_id)
	t["damage"] = damage
	t["flags"] = FLAG_SORT_FLOOR
	t["sprite_frame"] = 0.0
	t["detonate"] = false
	t["detonate_cd"] = 0
	t["obj_state"] = "ARMED"
	map.mapwho_move(t)
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _spawn_pickup(pos: Vector2, delete_on_pickup: bool, delete_ticks: int) -> Dictionary:
	var cpos := Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5)
	var t := _make_base_thing("pickup", cpos, 0.0, 0)
	t["delete_on_pickup"] = delete_on_pickup
	t["delete_cd"] = delete_ticks
	t["reappear_cd"] = 0
	t["obj_cell"] = map.get_cell(cpos.x, cpos.y)
	t["obj_state"] = "TIMED" if delete_on_pickup else "ACTIVE"
	map.mapwho_move(t)
	_add_thing(t)
	return t


# @GeneratedBy:AI
func _spawn_bullet(pos: Vector2, z: float, angle: float, owner_id: int, damage: float, rng: float, delay: bool = false) -> void:
	var t := _make_base_thing("bullet", pos, angle, owner_id)
	t["z"] = z
	var dir_v := Vector2(cos(angle), sin(angle))
	t["dest_x"] = pos.x + dir_v.x * rng
	t["dest_y"] = pos.y + dir_v.y * rng
	t["dest_z"] = z
	t["damage"] = damage
	t["life"] = 2
	t["delay"] = delay
	t["inited"] = false
	t["visible"] = false
	var jitter_y := float((randi() % 4) + 2) / CELL_SIZE
	var jitter_z := float((randi() % 4) + 2) / CELL_SIZE
	t["dx"] = -sin(angle) * jitter_y
	t["dy"] = cos(angle) * jitter_y
	t["dz"] = jitter_z
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_railgun(pos: Vector2, z: float, angle: float, owner_id: int, damage: float, rng: float) -> void:
	var t := _make_base_thing("railgun", pos, angle, owner_id)
	t["z"] = z
	var dir_v := Vector2(cos(angle), sin(angle))
	t["dest_x"] = pos.x + dir_v.x * rng
	t["dest_y"] = pos.y + dir_v.y * rng
	t["dest_z"] = z
	t["damage"] = damage
	t["life"] = 2
	t["inited"] = false
	t["visible"] = false
	var jitter_y := float((randi() % 4) + 2) / CELL_SIZE
	var jitter_z := float((randi() % 4) + 2) / CELL_SIZE
	t["dx"] = -sin(angle) * jitter_y
	t["dy"] = cos(angle) * jitter_y
	t["dz"] = jitter_z
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_rocket(pos: Vector2, z: float, angle: float, owner_id: int, damage: float, bigger_bang: int, cluster: int) -> void:
	var t := _make_base_thing("rocket", pos, angle, owner_id)
	t["z"] = z
	t["damage"] = damage
	t["bigger_bang"] = bigger_bang
	t["cluster"] = cluster
	t["radius"] = 0.25
	t["dx"] = cos(angle) * 0.5
	t["dy"] = sin(angle) * 0.5
	t["sprite_frame"] = 0.0
	map.mapwho_move(t)
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_grenade(pos: Vector2, angle: float, owner_id: int, damage: float, power: float, bigger_bang: int, cluster: int) -> void:
	var t := _make_base_thing("grenade", pos, angle, owner_id)
	t["z"] = 40.0 / CELL_SIZE
	t["dx"] = cos(angle) * power
	t["dy"] = sin(angle) * power
	t["dz"] = 0.5 * power
	t["damage"] = damage
	t["bigger_bang"] = bigger_bang
	t["cluster"] = cluster
	t["radius"] = 0.1
	t["life"] = 60
	map.mapwho_move(t)
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_cluster_shell(pos: Vector2, angle: float, owner_id: int, damage: float) -> void:
	var t := _make_base_thing("cluster_shell", pos, angle, owner_id)
	t["z"] = 0.1
	var spd := 0.05 + randf() * 0.05
	t["dx"] = cos(angle) * spd
	t["dy"] = sin(angle) * spd
	t["dz"] = 0.5
	t["damage"] = damage
	t["radius"] = 0.1
	t["life"] = 16 + (randi() % 8)
	map.mapwho_move(t)
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_fireball(pos: Vector2, z: float, angle: float, owner_id: int, damage: float, dmg_multiply: bool, tint_green: bool = false) -> void:
	var t := _make_base_thing("fireball", pos, angle, owner_id)
	t["z"] = z
	t["damage"] = damage
	t["dmg_multiply"] = dmg_multiply
	t["tint_green"] = tint_green
	t["radius"] = 1.0 if dmg_multiply else 0.25
	t["dx"] = cos(angle) * 0.15
	t["dy"] = sin(angle) * 0.15
	t["sprite_frame"] = 0.0
	map.mapwho_move(t)
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_explosion(pos: Vector2, owner_id: int, damage: float, bigger_bang: int = 0, cluster: int = 0, delay: int = 0, from_enemy: bool = false, tint_green: bool = false) -> void:
	var t := _make_base_thing("explosion", pos, 0.0, 0) # MakeIDUnique!
	t["placer_id"] = owner_id
	t["damage"] = damage
	t["range"] = 2.0 + maxf(damage - 100.0, 0.0) * 0.005
	t["bigger_bang"] = bigger_bang
	t["cluster"] = cluster
	t["delay"] = delay
	t["from_enemy"] = from_enemy
	t["tint_green"] = tint_green
	t["detonated"] = false
	t["sprite_frame"] = 0.0
	t["inited"] = false
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_muzzle_flash(pos: Vector2, z: float, angle: float, sprite_key: String) -> void:
	if sprite_key.is_empty():
		return
	var t := _make_base_thing("muzzle_flash", pos, angle, 0)
	t["z"] = z
	t["sprite_key"] = sprite_key
	t["life"] = 0
	map.mapwho_move(t)
	_add_thing(t)


# @GeneratedBy:AI
func _spawn_simple_effect(cid: String, pos: Vector2, z: float, angle: float, sprite_key: String, speed: float) -> void:
	var t := _make_base_thing(cid, pos, angle, 0)
	t["z"] = z
	t["sprite_key"] = sprite_key
	t["sprite_frame"] = 0.0
	t["anim_speed"] = speed
	if cid == "rocket_smoke":
		t["dx"] = -cos(angle) * 0.5
		t["dy"] = -sin(angle) * 0.5
	map.mapwho_move(t)
	_add_thing(t)


# =====================================================================
# Main Simulation Step (25Hz exact CWorld.Process)
# =====================================================================

# @GeneratedBy:AI
func step_tick() -> void:
	input_ctrl.poll()

	if input_ctrl.get_key("pause").consume_pressed():
		paused = not paused
		if paused:
			SoundManager.stop_ambience()
		return
	if paused or not complete_state.is_empty():
		return

	_flush_pending()

	var z_count := 0
	var d_count := 0
	for t in things:
		if _pending_delete.has(int(t["uid"])):
			continue
		match t["class_id"]:
			"player":
				_process_player(t)
			"zombie":
				z_count += 1
				_process_zombie(t)
			"devil":
				d_count += 1
				_process_devil(t)
			"barrel":
				_process_barrel(t)
			"fake_wall":
				_process_fake_wall(t)
			"mine":
				_process_mine(t)
			"chargepack":
				_process_chargepack(t)
			"pickup":
				_process_pickup(t)
			"bullet":
				_process_bullet(t)
			"railgun":
				_process_railgun(t)
			"rocket":
				_process_rocket(t)
			"grenade":
				_process_grenade(t)
			"cluster_shell":
				_process_cluster_shell(t)
			"fireball":
				_process_fireball(t)
			"explosion":
				_process_explosion(t)
			"muzzle_flash":
				t["life"] -= 1
				if int(t["life"]) < 0:
					t["visible"] = false
					_mark_delete(t)
			"bullet_hit", "smoke_cloud", "rocket_smoke":
				_process_simple_effect(t)

	_flush_pending()
	_update_timed_spawns()
	_flush_pending()

	# Update BFS flowfield from all alive player cells
	var p_cells: Array = []
	for p in players:
		if (int(p["flags"]) & FLAG_DEAD) == 0:
			p_cells.append(map.get_cell(float(p["x"]), float(p["y"])))
	if p_cells.is_empty():
		for p in players:
			p_cells.append(map.get_cell(float(p["x"]), float(p["y"])))
	map.update_navigation(p_cells)

	upgrades.process_tick(game_mode, z_count, d_count)
	if is_arena_extended():
		_process_arena_wheel_tick()
	_process_hud_effects()
	_process_ambience(z_count)
	_update_cameras()
	tick += 1


# =====================================================================
# Player Logic (exact CThing_Creature_Player)
# =====================================================================

# @GeneratedBy:AI
func _process_player(t: Dictionary) -> void:
	if not t["affectors"].is_empty():
		_process_creature_affects(t)
	match t["state"]:
		"PLAYER_CONTROL":
			_state_player_control(t)
		"BULLET_HIT", "EXPLOSION_HIT", "ZOMBIE_HIT":
			_state_creature_hit(t)
		"SLEEP":
			t["state_count"] -= 1.0
			if float(t["state_count"]) <= 0.0:
				_set_creature_state(t, t["return_state"])
		"DYING":
			_state_creature_dying(t)
		"DEAD":
			_state_player_dead(t)
		"RESPAWN":
			_state_player_respawn(t)

	if t["state"] != "RESPAWN" and (int(t["flags"]) & FLAG_DEAD) == 0:
		_set_collide_cell(t, float(t["x"]), float(t["y"]), BoxMap.COLLIDE_PLAYER)
	if int(t["invincible"]) > 0:
		t["invincible"] -= 1
	t["visible"] = not (int(t["invincible"]) > 0 and (int(t["invincible"]) % 2) == 1) and t["state"] != "RESPAWN"


# @GeneratedBy:AI
func _state_player_control(t: Dictionary) -> void:
	# Passive health regen over 30 seconds
	if float(t["life"]) > 0.0 and float(t["life"]) < float(t["max_life"]):
		t["life"] = minf(float(t["life"]) + float(t["max_life"]) / (BASE_FPS * 30.0), float(t["max_life"]))

	var is_bot := bool(t.get("is_bot", false))
	var spd: float = float(t["speed"])
	var ix := 0.0
	var iy := 0.0
	var bot_in: Dictionary = {}

	if is_bot:
		bot_in = BotAIScript.compute_input(self, t)
		ix = float(bot_in["move_x"])
		iy = float(bot_in["move_y"])
	else:
		var pfx := "p1_" if int(t["player_index"]) == 0 else "p2_"
		ix = (-1.0 if input_ctrl.get_key(pfx + "left").is_down() else (1.0 if input_ctrl.get_key(pfx + "right").is_down() else 0.0))
		iy = (-1.0 if input_ctrl.get_key(pfx + "up").is_down() else (1.0 if input_ctrl.get_key(pfx + "down").is_down() else 0.0))

	# Exact Boxhead non-normalized 8-direction delta!
	t["dx"] = ix * spd
	t["dy"] = iy * spd
	if ix != 0.0 or iy != 0.0:
		t["angle"] = wrap_angle(atan2(iy, ix))

	# Co-op tether between the two human players (KeepDistance: max 19 X, 13 Y)
	if game_mode == "Coop" and not is_bot:
		var other := _get_other_human_player(t)
		if not other.is_empty() and (int(other["flags"]) & FLAG_DEAD) == 0:
			var ox: float = float(other["x"])
			var oy: float = float(other["y"])
			var cur_dx := absf(ox - float(t["x"]))
			var next_dx := absf(ox - (float(t["x"]) + float(t["dx"])))
			if next_dx > cur_dx and next_dx > 19.0:
				t["dx"] = 0.0
			var cur_dy := absf(oy - float(t["y"]))
			var next_dy := absf(oy - (float(t["y"]) + float(t["dy"])))
			if next_dy > cur_dy and next_dy > 13.0:
				t["dy"] = 0.0

	var old_x: float = float(t["x"])
	var old_y: float = float(t["y"])
	var np := map.player_collide(t, SaveData.collisions_active)
	var moved := absf(np.x - old_x) > 0.0001 or absf(np.y - old_y) > 0.0001
	t["x"] = np.x
	t["y"] = np.y
	map.mapwho_move(t)

	if is_bot:
		var want_w := str(bot_in.get("want_weapon", "pistol"))
		if not want_w.is_empty() and want_w != str(t["current_weapon"]):
			_select_weapon(t, want_w)
		_update_bot_weapon(t, bot_in)
	else:
		var pfx := "p1_" if int(t["player_index"]) == 0 else "p2_"
		var want_w := ""
		if game_mode == "Single":
			for wid in WEAPON_ORDER:
				var knum: int = int(WEAPON_SPECS[wid]["key"])
				if input_ctrl.get_key("select_%d" % knum).consume_released():
					want_w = wid
		if input_ctrl.get_key(pfx + "next").consume_released():
			want_w = _cycle_weapon(t, 1)
		if input_ctrl.get_key(pfx + "prev").consume_released():
			want_w = _cycle_weapon(t, -1)
		if not want_w.is_empty():
			input_ctrl.get_key(pfx + "fire").renew()
			_select_weapon(t, want_w)

		var fire_key := input_ctrl.get_key(pfx + "fire")
		_update_player_weapon(t, fire_key)

	# Animation update
	var cur_wid: String = t["current_weapon"]
	var desired_anim := cur_wid + ("walk" if moved else "stand")
	if desired_anim != t["anim_key"]:
		t["anim_key"] = desired_anim
		t["anim_frame"] = 0.0
	else:
		_animate_actor(t, spd * 2.0)


# @GeneratedBy:AI
func _update_bot_weapon(p: Dictionary, bot_in: Dictionary) -> void:
	var w: Dictionary = p["weapons"][p["current_weapon"]]
	upgrades.apply_weapon_upgrades(w)
	if _is_weapon_empty(p, w):
		_select_weapon(p, "pistol")
		return
	w["fire_cd"] = maxi(0, int(w["fire_cd"]) - 1)
	if int(w["fire_cd"]) > 0:
		return
	var should_fire := bool(bot_in.get("fire_down", false)) if bool(w["auto"]) else bool(bot_in.get("fire_pressed", false))
	if should_fire:
		_fire_weapon(p, w, 0.25)


# @GeneratedBy:AI
func _state_player_dead(t: Dictionary) -> void:
	if float(t["state_count"]) < BASE_FPS:
		t["alpha"] = clampf(float(t["state_count"]) / BASE_FPS, 0.0, 1.0)
		_check_player_dead_end_condition()
	t["state_count"] -= 1.0
	if float(t["state_count"]) < 0.0:
		# In Single/Coop: dead Bots wait cleanly until next wave (revive_fallen_bots) instead of infinite instant respawn
		if game_mode != "DeathMatch" and bool(t.get("is_bot", false)):
			t["state"] = "BOT_WAIT_WAVE"
			t["visible"] = false
			return
		t["state"] = "RESPAWN"
		t["state_count"] = 25.0


# @GeneratedBy:AI
func _state_player_respawn(t: Dictionary) -> void:
	t["state_count"] -= 1.0
	if float(t["state_count"]) < 0.0:
		var other := _get_other_player(t)
		var other_pos := Vector2(float(other["x"]), float(other["y"])) if not other.is_empty() else Vector2(float(map.grid_w) * 0.5, float(map.grid_h) * 0.5)
		var sp := _find_player_spawn_relative(other_pos, game_mode != "DeathMatch")
		if not sp.is_empty():
			t["alpha"] = 1.0
			t["flags"] = FLAG_COLLIDABLE
			t["affect_flags"] = AFFECT_BULLET | AFFECT_EXPLOSION | AFFECT_ZOMBIE_ATTACK | AFFECT_PLAYER_LOS | AFFECT_FIREBALL
			t["x"] = sp["pos"].x
			t["y"] = sp["pos"].y
			t["z"] = 0.0
			t["angle"] = float(sp.get("angle", 0.0))
			t["last_attacker_id"] = 0
			map.mapwho_move(t)
			t["invincible"] = 35 if game_mode == "DeathMatch" else 125
			t["life"] = float(t["max_life"])
			_reset_player_weapons(t)
			if is_arena_extended():
				for wid in ["uzi", "shotgun", "railgun", "rocket"]:
					if t["weapons"].has(wid):
						t["weapons"][wid]["active"] = true
						var base_a: int = int(t["weapons"][wid]["base"]["total_ammo"])
						t["weapons"][wid]["ammo"] = mini(base_a, 4) if wid == "rocket" else base_a
			if not bool(t.get("is_bot", false)):
				var pfx := "p1_" if int(t["player_index"]) == 0 else "p2_"
				input_ctrl.get_key(pfx + "fire").renew()
			upgrades.player_count += 1
			_set_creature_state(t, "PLAYER_CONTROL")


# @GeneratedBy:AI
func revive_fallen_bots() -> void:
	if game_mode == "DeathMatch":
		return
	var revived := 0
	for p in players:
		if bool(p.get("is_bot", false)) and (int(p["flags"]) & FLAG_DEAD) != 0:
			p["state"] = "RESPAWN"
			p["state_count"] = 1.0
			revived += 1
	if revived > 0:
		add_hud_message("AI Teammates Reinforced!", Color(0.35, 0.95, 1.0))


# @GeneratedBy:AI
func _check_player_dead_end_condition() -> void:
	if not complete_state.is_empty():
		return
	if game_mode == "DeathMatch":
		if is_arena_extended():
			_check_arena_win()
		else:
			var target := DM_KILL_TARGETS[clampi(SaveData.game_amount, 0, 3)]
			if p1_deaths >= target:
				complete_state = "player2 wins"
			elif p2_deaths >= target:
				complete_state = "player1 wins"
	else:
		# Coop / Single+Bots ends only when all HUMAN players are dead!
		var alive_humans := 0
		for p in players:
			if not bool(p.get("is_bot", false)) and (int(p["flags"]) & FLAG_DEAD) == 0:
				alive_humans += 1
		if alive_humans <= 0:
			complete_state = "player dead"


# @GeneratedBy:AI
func grant_weapon_to_all_players(wid: String) -> void:
	for p in players:
		if p["weapons"].has(wid):
			p["weapons"][wid] = _make_weapon(wid, true)


# @GeneratedBy:AI
func _reset_player_weapons(p: Dictionary) -> void:
	for wid in WEAPON_ORDER:
		var w: Dictionary = p["weapons"][wid]
		if wid != "pistol":
			w["ammo"] = 0
			w["detonate_next"] = false
	_select_weapon(p, "pistol")


# @GeneratedBy:AI
func _is_weapon_empty(p: Dictionary, w: Dictionary) -> bool:
	if w["id"] == "chargepack":
		var placed := _get_player_chargepacks(int(p["owner_id"]))
		return placed.is_empty() and int(w["ammo"]) <= 0
	return int(w["ammo"]) <= 0


# @GeneratedBy:AI
func _select_weapon(p: Dictionary, wid: String) -> void:
	if not p["weapons"].has(wid):
		return
	var w: Dictionary = p["weapons"][wid]
	if not bool(w["active"]) or _is_weapon_empty(p, w):
		return
	var prev: String = p["current_weapon"]
	p["current_weapon"] = wid
	w["fire_cd"] = 0
	if wid == "chargepack":
		var placed := _get_player_chargepacks(int(p["owner_id"]))
		w["detonate_next"] = (not placed.is_empty() and int(w["ammo"]) <= 0)
	if prev != wid and game_mode == "Single" and not bool(p.get("is_bot", false)):
		add_hud_message(str(w["name"]) + " selected!", Color.WHITE)


# @GeneratedBy:AI
func _cycle_weapon(p: Dictionary, step: int) -> String:
	var cur_idx := WEAPON_ORDER.find(p["current_weapon"])
	var n := WEAPON_ORDER.size()
	for i in range(1, n):
		var idx := posmod(cur_idx + i * step, n)
		var wid := WEAPON_ORDER[idx]
		var w: Dictionary = p["weapons"][wid]
		if bool(w["active"]) and not _is_weapon_empty(p, w):
			return wid
	return ""


# @GeneratedBy:AI
func _update_player_weapon(p: Dictionary, fire_key: InputController.KeyState) -> void:
	var w: Dictionary = p["weapons"][p["current_weapon"]]
	upgrades.apply_weapon_upgrades(w)
	if _is_weapon_empty(p, w):
		add_hud_message(str(w["name"]) + " is out of ammo!", Color(1.0, 0.15, 0.15))
		_select_weapon(p, "pistol")
		return
	w["fire_cd"] = maxi(0, int(w["fire_cd"]) - 1)
	if int(w["fire_cd"]) > 0:
		return

	var should_fire := false
	var hold_sec := 0.25
	if bool(w["auto"]):
		should_fire = fire_key.is_down()
	elif bool(w["on_release"]):
		if fire_key.consume_released():
			should_fire = true
			hold_sec = float(Time.get_ticks_msec() - fire_key.time_pressed_ms) / 1000.0
	else:
		should_fire = fire_key.consume_pressed()

	if should_fire:
		_fire_weapon(p, w, hold_sec)


# @GeneratedBy:AI
func _get_player_gun_pos(p: Dictionary) -> Vector3:
	var anim := AssetDB.get_actor_anim(p["actor_id"], p["anim_key"])
	var f_data := _get_actor_frame_data(anim, float(p["angle"]), float(p["anim_frame"]))
	var bones: Dictionary = f_data.get("bones", {})
	if bones.has("GunPosition_Right"):
		var b: Array = bones["GunPosition_Right"]
		return Vector3(float(p["x"]) + float(b[0]), float(p["y"]) + float(b[1]), float(p["z"]) + float(b[2]))
	return Vector3(float(p["x"]), float(p["y"]), float(p["z"]) + 0.65)


# @GeneratedBy:AI
func _fire_weapon(p: Dictionary, w: Dictionary, hold_sec: float) -> void:
	var wid: String = w["id"]
	var gpos := _get_player_gun_pos(p)
	var g2 := Vector2(gpos.x, gpos.y)
	var ang: float = float(p["angle"])
	var oid: int = int(p["owner_id"])

	match wid:
		"pistol":
			_decrement_ammo(w)
			_spawn_muzzle_flash(g2, gpos.z, ang, "muzzle_pistol")
			_spawn_bullet(g2, gpos.z, ang, oid, float(w["damage"]), 8.0)
			SoundManager.play_sfx("pistol_fire")
		"uzi":
			_decrement_ammo(w)
			_spawn_muzzle_flash(g2, gpos.z, ang, "muzzle_uzi")
			_spawn_bullet(g2, gpos.z, ang, oid, float(w["damage"]), float(w["range"]))
			SoundManager.play_sfx("uzi_fire")
		"shotgun":
			_decrement_ammo(w)
			_spawn_muzzle_flash(g2, gpos.z, ang, "muzzle_shotgun")
			SoundManager.play_sfx("shotgun_fire")
			var dmg: float = float(w["damage"])
			var rng: float = float(w["range"])
			var wide: int = int(w["wide_shot"])
			_spawn_bullet(g2, gpos.z, ang, oid, dmg, rng, false)
			var step_deg := 1.25 * float(wide + 1)
			var pairs := 1 if wide == 0 else 2
			for k in range(pairs):
				var off_rad := deg_to_rad(step_deg * float(k + 1))
				var del := k >= 1
				_spawn_bullet(g2, gpos.z, wrap_angle(ang - off_rad), oid, dmg, rng, del)
				_spawn_bullet(g2, gpos.z, wrap_angle(ang + off_rad), oid, dmg, rng, del)
		"barrel":
			var c := map.get_cell(g2.x, g2.y)
			if c.objects.size() <= 1 and (c.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) == 0:
				_spawn_barrel(g2, oid, float(w["damage"]))
				_decrement_ammo(w)
				SoundManager.play_sfx("barrel_place")
		"fakewall":
			var c := map.get_cell(g2.x, g2.y)
			if c.objects.size() <= 1 and (c.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) == 0:
				_spawn_fake_wall(g2, oid)
				_decrement_ammo(w)
				SoundManager.play_sfx("barrel_place")
		"mine":
			var c := map.get_cell(g2.x, g2.y)
			if c.objects.size() <= 1 and (c.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) == 0:
				_spawn_mine(g2, oid, float(w["damage"]))
				_decrement_ammo(w)
				SoundManager.play_sfx("mine_place")
		"chargepack":
			if bool(w["detonate_next"]):
				for cp in _get_player_chargepacks(oid):
					cp["detonate"] = true
				w["detonate_next"] = false
			else:
				var c := map.get_cell(g2.x, g2.y)
				if c.objects.size() <= 1 and (c.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) == 0:
					SoundManager.play_sfx("mine_place")
					_spawn_chargepack(g2, oid, float(w["damage"]))
					w["detonate_next"] = true
					_decrement_ammo(w)
		"grenade":
			var pwr := clampf(hold_sec, 0.25, 0.75)
			_spawn_grenade(g2, ang, oid, float(w["damage"]), pwr, int(w["bigger_bang"]), int(w["cluster"]))
			_decrement_ammo(w)
		"rocket":
			_decrement_ammo(w)
			_spawn_rocket(g2, gpos.z, ang, oid, float(w["damage"]), int(w["bigger_bang"]), int(w["cluster"]))
			SoundManager.play_sfx("rocket_fire")
		"railgun":
			_decrement_ammo(w)
			_spawn_muzzle_flash(g2, gpos.z, ang, "muzzle_railgun")
			_spawn_railgun(g2, gpos.z, ang, oid, float(w["damage"]), float(w["range"]))
			SoundManager.play_sfx("railgun_fire")


# @GeneratedBy:AI
func _decrement_ammo(w: Dictionary) -> void:
	if int(w["total_ammo"]) != UpgradesSystem.INFINITE_AMMO:
		w["ammo"] = maxi(0, int(w["ammo"]) - 1)
	w["fire_cd"] = int(w["fire_rate"])


# @GeneratedBy:AI
func _get_player_chargepacks(owner_id: int) -> Array:
	var out: Array = []
	for t in things:
		if t["class_id"] == "chargepack" and int(t["owner_id"]) == owner_id and not _pending_delete.has(int(t["uid"])):
			out.append(t)
	return out


# Exact CThing_Creature_Player.RandomPickup
# @GeneratedBy:AI
func _player_random_pickup(p: Dictionary) -> void:
	var choices: Array = []
	var total_w := 0.0
	for wid in WEAPON_ORDER:
		if wid == "pistol":
			continue
		var w: Dictionary = p["weapons"][wid]
		if bool(w["active"]):
			var ratio := float(w["ammo"]) / maxf(1.0, float(w["total_ammo"]))
			var weight := (1.0 - ratio) * 0.75 + 0.25
			total_w += weight
			choices.append({"id": wid, "cum": total_w})
	if float(p["life"]) < float(p["max_life"]):
		var lw := (1.0 - float(p["life"]) / float(p["max_life"])) * maxf(total_w, 1.0)
		total_w += lw
		choices.append({"id": "life", "cum": total_w})
	if choices.is_empty():
		return
	var r := randf() * total_w
	for ch in choices:
		if r < float(ch["cum"]):
			if ch["id"] == "life":
				p["life"] = float(p["max_life"])
				add_hud_message("Life up!", Color.WHITE)
			else:
				var wid: String = ch["id"]
				var nw := _make_weapon(wid, true)
				p["weapons"][wid] = nw
				add_hud_message("Picked up " + str(nw["name"]), Color.WHITE)
			return


# =====================================================================
# Creature Shared State Machine (Zombie + Devil + Hit/Death)
# =====================================================================

# @GeneratedBy:AI
func _set_collide_cell(t: Dictionary, fx: float, fy: float, cflags: int) -> void:
	var old_c: BoxMap.Cell = t.get("col_cell")
	if old_c != null:
		old_c.collide &= ~int(t.get("col_cell_flags", 0))
	var nc := map.get_cell(fx, fy)
	nc.collide |= cflags
	t["col_cell"] = nc
	t["col_cell_flags"] = cflags


# @GeneratedBy:AI
func _clear_collide_cell(t: Dictionary) -> void:
	var old_c: BoxMap.Cell = t.get("col_cell")
	if old_c != null:
		old_c.collide &= ~int(t.get("col_cell_flags", 0))
	t["col_cell"] = null
	t["col_cell_flags"] = 0


# @GeneratedBy:AI
func _creature_enter_map_init(t: Dictionary) -> void:
	_set_collide_cell(t, float(t["x"]), float(t["y"]), BoxMap.COLLIDE_CREATURE)
	t["flags"] &= ~FLAG_COLLIDABLE
	t["state"] = "ENTER_MAP"
	t["base_state"] = "ENTER_MAP"
	var c := map.get_cell(float(t["x"]), float(t["y"]))
	t["dir_cell"] = null
	for d in [0, 2, 4, 6]:
		var dd := BoxMap.DIR_DELTAS[d]
		var nc := map.get_cell_i(c.x + dd.x, c.y + dd.y)
		if nc != map.invalid_cell and (nc.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) == 0:
			t["angle"] = BoxMap.DIR_ANGLES[d]
			t["dir_cell"] = nc
			break


# @GeneratedBy:AI
func _set_creature_state(t: Dictionary, nstate: String) -> void:
	t["return_state"] = t["state"]
	t["state"] = nstate
	t["state_count"] = 0.0
	match nstate:
		"GOTO_PLAYER":
			t["base_state"] = "GOTO_PLAYER"
			t["anim_key"] = "walk"
		"CELL_TO_CELL":
			var d := angle_to_dir(float(t["angle"]))
			var dd := BoxMap.DIR_DELTAS[d]
			var cx: float = float(t["x"])
			var cy: float = float(t["y"])
			_set_collide_cell(t, cx + float(dd.x), cy + float(dd.y), BoxMap.COLLIDE_CREATURE)
			var spd: float = maxf(0.005, float(t["speed"]))
			var steps := (1.41421356 / spd) if (dd.x != 0 and dd.y != 0) else (1.0 / spd)
			t["state_count"] = steps
			var target_x: float = floorf(cx) + 0.5 + float(dd.x)
			var target_y: float = floorf(cy) + 0.5 + float(dd.y)
			t["dx"] = (target_x - cx) / steps
			t["dy"] = (target_y - cy) / steps
			t["anim_key"] = "walk"
		"TURN":
			var ta: float = float(t["target_angle"])
			var diff := angle_diff(float(t["angle"]), ta)
			var turn_sgn := 1.0 if diff >= 0.0 else -1.0
			var spd: float = maxf(0.005, float(t["speed"]))
			var ad := spd * 10.0 * turn_sgn
			t["angle_delta"] = ad
			t["state_count"] = absf(diff / ad) if absf(ad) > 0.0001 else 0.0
			t["anim_key"] = "stand"
			t["anim_frame"] = 0.0
		"WAIT":
			t["state_count"] = BASE_FPS
			t["anim_key"] = "stand"
			t["anim_frame"] = 0.0
		"SLEEP":
			t["anim_key"] = "stand"
			t["anim_frame"] = 0.0
		"ATTACK":
			t["anim_key"] = "attack"
			t["anim_frame"] = 0.0
		"REMOVE_OBJECT":
			t["anim_key"] = "stand"
			t["anim_frame"] = 0.0
		"BULLET_HIT", "EXPLOSION_HIT", "ZOMBIE_HIT":
			var sc := 0.0
			var l := Vector2(float(t["dx"]), float(t["dy"])).length()
			while l >= 0.01:
				sc += 1.0
				l *= 0.65
			t["state_count"] = sc
			_emit_decal("blood", float(t["x"]), float(t["y"]))
			_clear_collide_cell(t)
			t["anim_key"] = "shothit_%d" % ((randi() % 2) + 1)
			t["anim_frame"] = 0.0
			if t["class_id"] != "player":
				SoundManager.play_sfx("zombie_amb_%d" % ((randi() % 4) + 1))
			if (map.get_cell(float(t["x"]), float(t["y"])).collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) != 0:
				t["dx"] = 0.0
				t["dy"] = 0.0
		"DYING":
			if t["class_id"] == "player":
				SoundManager.play_sfx("player_scream_1")
			else:
				SoundManager.play_sfx("zombie_amb_%d" % ((randi() % 4) + 1))
			_clear_collide_cell(t)
			t["flags"] &= ~FLAG_COLLIDABLE
			t["flags"] |= FLAG_DEAD
			t["affect_flags"] = 0
			t["anim_key"] = "dying"
			t["anim_frame"] = 0.0
			_log_kill(t)
			# Green Devil (Bomber): explodes upon death!
			if t["class_id"] == "devil" and str(t.get("devil_variant", "red")) == "green" and not bool(t.get("death_exploded", false)):
				t["death_exploded"] = true
				var boom_dmg := float(t.get("death_explosion_damage", 170.0))
				_spawn_explosion(Vector2(float(t["x"]), float(t["y"])), 0, boom_dmg, 1, 0, 0, true, true)
		"DEAD":
			t["state_count"] = (BASE_FPS * 4.0) if t["class_id"] == "player" else (BASE_FPS * 2.0)
			t["flags"] |= FLAG_SORT_FLOOR | FLAG_DEAD
			_clear_collide_cell(t)
			t["anim_key"] = "dead"
			t["anim_frame"] = 0.0
			_emit_decal("blood", float(t["x"]), float(t["y"]))
		"PLAYER_CONTROL":
			t["base_state"] = "PLAYER_CONTROL"


# @GeneratedBy:AI
func _set_state_with_dir(t: Dictionary, nstate: String, cdir: int, tdir: int, wait_on_turn: bool) -> void:
	if tdir == cdir:
		_set_creature_state(t, nstate)
		return
	if wait_on_turn and t["return_state"] == "TURN":
		_set_creature_state(t, "SLEEP")
		t["state_count"] = BASE_FPS / 3.0
		return
	t["target_angle"] = BoxMap.DIR_ANGLES[tdir & 7]
	_set_creature_state(t, "TURN")


# @GeneratedBy:AI
func _process_creature_affects(t: Dictionary) -> void:
	t["return_angle"] = float(t["angle"])
	var affs: Array = t["affectors"]
	t["affectors"] = []
	if int(t.get("invincible", 0)) > 0:
		return
	for a in affs:
		var atype: int = int(a["type"])
		var ax: float = float(a["src_x"])
		var ay: float = float(a["src_y"])
		var dmg: float = float(a["damage"])
		var att_id: int = int(a.get("attacker_id", 0))
		# Prevent friendly fire between teammates in TDM mode (and never hurt self in TDM)
		if t["class_id"] == "player" and arena_mode == "TDM" and att_id > 0:
			var att_p := _find_player_by_uid(att_id)
			if not att_p.is_empty() and int(att_p.get("team_id", 0)) == int(t.get("team_id", 0)) and int(att_p["uid"]) != int(t["uid"]):
				continue
		# Scale incoming damage from Arena enemy bots by difficulty so low/normal difficulty feels fair & forgiving!
		if t["class_id"] == "player" and not bool(t.get("is_bot", false)) and game_mode == "DeathMatch" and att_id > 0:
			var att_b := _find_player_by_uid(att_id)
			if not att_b.is_empty() and bool(att_b.get("is_bot", false)):
				var dp_dmg: Dictionary = DifficultyCfg.get_preset(SaveData.difficulty)
				dmg *= float(dp_dmg.get("bot_enemy_damage_scale", 1.0))
		if att_id > 0:
			t["last_attacker_id"] = att_id
		if atype == AFFECT_BULLET:
			if t["class_id"] == "player" and not damage_active:
				continue
			t["life"] = float(t["life"]) - dmg
			var push := Vector2(float(t["x"]) - ax, float(t["y"]) - ay)
			var mag := maxf(dmg / 5.0 * 2.0 / CELL_SIZE, 0.3) / float(t["mass"])
			push = (push.normalized() if push.length_squared() > 0.0001 else Vector2.RIGHT) * mag
			t["dx"] = push.x
			t["dy"] = push.y
			t["angle"] = wrap_angle(atan2(push.y, push.x) + PI)
			_set_creature_state(t, "BULLET_HIT")
		elif atype == AFFECT_FIREBALL:
			t["life"] = float(t["life"]) - dmg
			var push := Vector2(float(t["x"]) - ax, float(t["y"]) - ay)
			var mag := maxf(dmg / 5.0 * 2.0 / CELL_SIZE, 0.3) / float(t["mass"])
			push = (push.normalized() if push.length_squared() > 0.0001 else Vector2.RIGHT) * mag
			t["dx"] = push.x
			t["dy"] = push.y
			t["angle"] = wrap_angle(atan2(push.y, push.x) + PI)
			_set_creature_state(t, "BULLET_HIT")
		elif atype == AFFECT_EXPLOSION:
			if t["class_id"] == "player" and not damage_active and not bool(a.get("from_enemy", false)):
				continue
			var rng: float = float(a["range"])
			var d := Vector2(float(t["x"]), float(t["y"])).distance_to(Vector2(ax, ay))
			if d <= rng:
				var ratio := d / maxf(0.01, rng)
				var eff_dmg := dmg if ratio <= 0.5 else (dmg * 0.75 if ratio <= 0.75 else dmg * 0.5)
				t["life"] = float(t["life"]) - eff_dmg
				var push := Vector2(float(t["x"]) - ax, float(t["y"]) - ay)
				var mag := minf(eff_dmg / 5.0 * 2.0 / CELL_SIZE / float(t["mass"]), 0.3)
				push = (push.normalized() if push.length_squared() > 0.0001 else Vector2.RIGHT) * mag
				t["dx"] = push.x
				t["dy"] = push.y
				t["angle"] = wrap_angle(atan2(push.y, push.x) + PI)
				_set_creature_state(t, "EXPLOSION_HIT")
		elif atype == AFFECT_ZOMBIE_ATTACK:
			t["life"] = float(t["life"]) - dmg
			var push := Vector2(float(t["x"]) - ax, float(t["y"]) - ay)
			var mag := maxf(dmg / 5.0 / CELL_SIZE / float(t["mass"]), 0.3)
			push = (push.normalized() if push.length_squared() > 0.0001 else Vector2.RIGHT) * mag
			t["dx"] = push.x
			t["dy"] = push.y
			t["angle"] = wrap_angle(atan2(push.y, push.x) + PI)
			_set_creature_state(t, "ZOMBIE_HIT")


# @GeneratedBy:AI
func _state_creature_hit(t: Dictionary) -> void:
	var np := map.creature_collide(t)
	t["x"] = np.x
	t["y"] = np.y
	map.mapwho_move(t)
	t["dx"] = float(t["dx"]) * 0.65
	t["dy"] = float(t["dy"]) * 0.65
	if t["state"] != "EXPLOSION_HIT":
		_emit_decal("blood", float(t["x"]), float(t["y"]))
	if float(t["life"]) <= 0.0:
		t["affect_flags"] = 0
		t["flags"] |= FLAG_DEAD
	t["state_count"] -= 1.0
	if float(t["state_count"]) < 0.0:
		if float(t["life"]) <= 0.0 or (int(t["flags"]) & FLAG_DEAD) != 0:
			_set_creature_state(t, "DYING")
			return
		t["angle"] = float(t["return_angle"])
		_set_creature_state(t, "SLEEP")
		t["state_count"] = 3.0
		t["return_state"] = t["base_state"]


# @GeneratedBy:AI
func _state_creature_dying(t: Dictionary) -> void:
	_emit_decal("blood", float(t["x"]), float(t["y"]))
	if _animate_actor(t, 0.34):
		SoundManager.play_sfx("hit_floor")
		_set_creature_state(t, "DEAD")


# @GeneratedBy:AI
func _state_creature_dead(t: Dictionary) -> void:
	if float(t["state_count"]) < BASE_FPS and SaveData.high_detail:
		t["alpha"] = clampf(float(t["state_count"]) / BASE_FPS, 0.0, 1.0)
	else:
		t["alpha"] = 1.0
	t["state_count"] -= 1.0
	if float(t["state_count"]) < 0.0:
		_mark_delete(t)


# @GeneratedBy:AI
func _state_cell_to_cell(t: Dictionary) -> void:
	t["state_count"] -= 1.0
	if float(t["state_count"]) <= 0.0:
		t["x"] = floor(float(t["x"])) + 0.5
		t["y"] = floor(float(t["y"])) + 0.5
		map.mapwho_move(t)
		_set_creature_state(t, t["base_state"])
		return
	_animate_actor(t, 0.34)
	t["x"] = float(t["x"]) + float(t["dx"])
	t["y"] = float(t["y"]) + float(t["dy"])
	map.mapwho_move(t)


# @GeneratedBy:AI
func _state_turn(t: Dictionary) -> void:
	t["state_count"] -= 1.0
	if float(t["state_count"]) <= 0.0:
		t["angle"] = float(t["target_angle"])
		_set_creature_state(t, t["base_state"])
		return
	t["angle"] = wrap_angle(float(t["angle"]) + float(t["angle_delta"]))


# =====================================================================
# Zombie & Devil AI (exact CThing_Creature_Zombie & Devil)
# =====================================================================

# @GeneratedBy:AI
func _process_zombie(t: Dictionary) -> void:
	t["speed"] = float(t["base_speed"]) * upgrades.zombie_speed_mult
	if not t["affectors"].is_empty():
		_process_creature_affects(t)
	match t["state"]:
		"ENTER_MAP":
			var dc: BoxMap.Cell = t.get("dir_cell")
			if dc != null and (dc.collide & BoxMap.COLLIDE_CREATURE) != 0:
				_set_creature_state(t, "WAIT")
				return
			t["affect_flags"] = AFFECT_BULLET | AFFECT_EXPLOSION | AFFECT_FIREBALL
			t["flags"] |= FLAG_COLLIDABLE
			t["base_state"] = "GOTO_PLAYER"
			_set_creature_state(t, "CELL_TO_CELL")
		"GOTO_PLAYER":
			var target := _get_closest_player(Vector2(float(t["x"]), float(t["y"])))
			if target.is_empty():
				_set_creature_state(t, "WAIT")
				return
			var cdir := angle_to_dir(float(t["angle"]))
			var cur_c := map.get_cell(float(t["x"]), float(t["y"]))
			var ang := atan2(floor(float(target["y"])) + 0.5 - float(t["y"]), floor(float(target["x"])) + 0.5 - float(t["x"]))
			var tdir := angle_to_dir(ang)
			var cf := map.collide_flags_in_dir(cur_c, tdir)
			if (cf & BoxMap.COLLIDE_PLAYER) != 0:
				_set_state_with_dir(t, "ATTACK", cdir, tdir, false)
				return
			var ndir := map.nav_direction(cur_c, cdir, tdir, BoxMap.COLLIDE_NON_MOVABLE)
			if ndir == -1:
				_set_creature_state(t, "WAIT")
				return
			_set_state_with_dir(t, "CELL_TO_CELL", cdir, ndir, true)
		"CELL_TO_CELL":
			_state_cell_to_cell(t)
		"TURN":
			_state_turn(t)
		"WAIT":
			t["state_count"] -= 1.0
			if float(t["state_count"]) <= 0.0:
				_set_creature_state(t, t["base_state"])
		"SLEEP":
			t["state_count"] -= 1.0
			if float(t["state_count"]) <= 0.0:
				_set_creature_state(t, t["return_state"])
		"ATTACK":
			var aspd := minf(0.3 * (float(t["speed"]) * 25.0 * 1.5), 1.0)
			if _animate_actor(t, aspd):
				var cur_c := map.get_cell(float(t["x"]), float(t["y"]))
				var dd := BoxMap.DIR_DELTAS[angle_to_dir(float(t["angle"]))]
				var adj := map.get_cell_i(cur_c.x + dd.x, cur_c.y + dd.y)
				for obj in adj.objects:
					if (int(obj["affect_flags"]) & AFFECT_ZOMBIE_ATTACK) != 0 and int(obj["owner_id"]) != int(t["owner_id"]):
						obj["affectors"].append({"type": AFFECT_ZOMBIE_ATTACK, "src_x": float(t["x"]), "src_y": float(t["y"]), "damage": float(t["damage"])})
				var ret: String = t["return_state"]
				_set_creature_state(t, "SLEEP")
				t["state_count"] = 10.0
				t["return_state"] = ret
		"BULLET_HIT", "EXPLOSION_HIT", "ZOMBIE_HIT":
			_state_creature_hit(t)
		"DYING":
			_state_creature_dying(t)
		"DEAD":
			_state_creature_dead(t)


# @GeneratedBy:AI
func _process_devil(t: Dictionary) -> void:
	t["speed"] = float(t["base_speed"]) * upgrades.devil_speed_mult
	t["fire_cd"] = int(t["fire_cd"]) - 1
	if not t["affectors"].is_empty():
		_process_creature_affects(t)
	match t["state"]:
		"ENTER_MAP":
			var dc: BoxMap.Cell = t.get("dir_cell")
			if dc != null and (dc.collide & BoxMap.COLLIDE_CREATURE) != 0:
				_set_creature_state(t, "WAIT")
				return
			t["affect_flags"] = AFFECT_BULLET | AFFECT_EXPLOSION | AFFECT_FIREBALL | AFFECT_PLAYER_LOS
			t["flags"] |= FLAG_COLLIDABLE
			t["base_state"] = "GOTO_PLAYER"
			_set_creature_state(t, "REMOVE_OBJECT")
		"REMOVE_OBJECT":
			var cur_c := map.get_cell(float(t["x"]), float(t["y"]))
			var dd := BoxMap.DIR_DELTAS[angle_to_dir(float(t["angle"]))]
			var adj := map.get_cell_i(cur_c.x + dd.x, cur_c.y + dd.y)
			if (adj.collide & BoxMap.COLLIDE_OBJECT) != 0:
				for obj in adj.objects:
					if (int(obj["affect_flags"]) & AFFECT_DEVIL_ATTACK) != 0:
						obj["affectors"].append({"type": AFFECT_DEVIL_ATTACK, "src_x": float(t["x"]), "src_y": float(t["y"]), "damage": 100000.0})
			else:
				_set_creature_state(t, "GOTO_PLAYER")
		"GOTO_PLAYER":
			var target := _get_closest_player(Vector2(float(t["x"]), float(t["y"])))
			if target.is_empty():
				_set_creature_state(t, "WAIT")
				return
			var is_green := (str(t.get("devil_variant", "red")) == "green")
			var ranged_enabled := (not is_green) or (SaveData.green_devil_mode == 2)
			# Attack decision (LOS check within range in facing direction)
			if ranged_enabled and _devil_can_shoot(t, target):
				t["dmg_multiply"] = false
				t["melee_strike"] = false
				t["attack_angle"] = wrap_angle(atan2(float(target["y"]) - float(t["y"]), float(target["x"]) - float(t["x"])))
				_set_creature_state(t, "ATTACK")
				return
			t["can_attack"] = true
			var cdir := angle_to_dir(float(t["angle"]))
			var cur_c := map.get_cell(float(t["x"]), float(t["y"]))
			var ang := atan2(floor(float(target["y"])) + 0.5 - float(t["y"]), floor(float(target["x"])) + 0.5 - float(t["x"]))
			var tdir := angle_to_dir(ang)
			var cf := map.collide_flags_in_dir(cur_c, tdir)
			if is_green and not ranged_enabled and (cf & BoxMap.COLLIDE_PLAYER) != 0:
				t["melee_strike"] = true
				_set_state_with_dir(t, "ATTACK", cdir, tdir, false)
				return
			if (cf & BoxMap.COLLIDE_OBJECT) != 0:
				t["attack_angle"] = BoxMap.DIR_ANGLES[cdir]
				t["dmg_multiply"] = true
				t["melee_strike"] = false
				_set_state_with_dir(t, "ATTACK", cdir, tdir, false)
				return
			var ndir := map.nav_direction(cur_c, cdir, tdir, BoxMap.COLLIDE_NON_MOVABLE)
			if ndir == -1:
				_set_creature_state(t, "WAIT")
				return
			_set_state_with_dir(t, "CELL_TO_CELL", cdir, ndir, true)
		"CELL_TO_CELL":
			_state_cell_to_cell(t)
		"TURN":
			_state_turn(t)
		"WAIT":
			t["state_count"] -= 1.0
			if float(t["state_count"]) <= 0.0:
				_set_creature_state(t, t["base_state"])
		"SLEEP":
			t["state_count"] -= 1.0
			if float(t["state_count"]) <= 0.0:
				_set_creature_state(t, t["return_state"])
		"ATTACK":
			var old_fi := int(floor(float(t["anim_frame"])))
			var aspd := minf(0.2 * (float(t["speed"]) * 25.0 * 1.5), 1.0)
			var ended := _animate_actor(t, aspd)
			var new_fi := int(floor(float(t["anim_frame"])))
			if bool(t.get("melee_strike", false)):
				if new_fi != old_fi and new_fi == 3:
					var cur_c := map.get_cell(float(t["x"]), float(t["y"]))
					var dd := BoxMap.DIR_DELTAS[angle_to_dir(float(t["angle"]))]
					var adj := map.get_cell_i(cur_c.x + dd.x, cur_c.y + dd.y)
					for obj in adj.objects:
						if (int(obj["affect_flags"]) & AFFECT_ZOMBIE_ATTACK) != 0 and int(obj["owner_id"]) != int(t["owner_id"]):
							obj["affectors"].append({"type": AFFECT_ZOMBIE_ATTACK, "src_x": float(t["x"]), "src_y": float(t["y"]), "damage": float(t.get("melee_damage", 45.0))})
			elif new_fi != old_fi and new_fi == 3:
				var fpos := _get_devil_hand_pos(t)
				var tint_g := (str(t.get("devil_variant", "red")) == "green")
				_spawn_fireball(Vector2(fpos.x, fpos.y), fpos.z, float(t["attack_angle"]), int(t["owner_id"]), float(t["attack_damage"]), bool(t["dmg_multiply"]), tint_g)
				t["fire_cd"] = int(t["fire_rate"])
			if ended:
				t["melee_strike"] = false
				_set_creature_state(t, t["return_state"])
		"BULLET_HIT", "EXPLOSION_HIT", "ZOMBIE_HIT":
			_state_creature_hit(t)
		"DYING":
			_state_creature_dying(t)
		"DEAD":
			_state_creature_dead(t)


# @GeneratedBy:AI
func _devil_can_shoot(t: Dictionary, target: Dictionary) -> bool:
	if not bool(t["can_attack"]) or int(t["fire_cd"]) > 0 or float(target["life"]) <= 0.0:
		return false
	var p1 := Vector2(float(t["x"]), float(t["y"]))
	var p2 := Vector2(float(target["x"]), float(target["y"]))
	if angle_to_dir(atan2(p2.y - p1.y, p2.x - p1.x)) != angle_to_dir(float(t["angle"])):
		return false
	var ar: float = float(t["attack_range"])
	if p1.distance_squared_to(p2) > ar * ar:
		return false
	var hit := map.collide_line(int(t["owner_id"]), p1, p2, 0.1, AFFECT_PLAYER_LOS, false)
	return hit.get("type") == "thing" and hit["thing"]["class_id"] == "player"


# @GeneratedBy:AI
func _get_devil_hand_pos(t: Dictionary) -> Vector3:
	var anim := AssetDB.get_actor_anim("devil", "attack")
	var fd := _get_actor_frame_data(anim, float(t["angle"]), float(t["anim_frame"]))
	var bones: Dictionary = fd.get("bones", {})
	if bones.has("Hand_Right") and bones.has("Hand_Left"):
		var hr: Array = bones["Hand_Right"]
		var hl: Array = bones["Hand_Left"]
		return Vector3(
			float(t["x"]) + (float(hr[0]) + float(hl[0])) * 0.5,
			float(t["y"]) + (float(hr[1]) + float(hl[1])) * 0.5,
			float(t["z"]) + (float(hr[2]) + float(hl[2])) * 0.5
		)
	var a: float = float(t["attack_angle"])
	return Vector3(float(t["x"]) + cos(a) * 0.63, float(t["y"]) + sin(a) * 0.63, 0.84)


# =====================================================================
# Objects, Shots, and Effects Processing
# =====================================================================

# @GeneratedBy:AI
func _process_barrel(t: Dictionary) -> void:
	var cell: BoxMap.Cell = t["obj_cell"]
	if t["obj_state"] == "WAIT_PLAYER":
		if (cell.collide & BoxMap.COLLIDE_PLAYER) == 0:
			t["flags"] |= FLAG_COLLIDABLE
			t["obj_state"] = "GROW"
	elif t["obj_state"] == "GROW":
		t["radius"] = minf(0.42, float(t["radius"]) + 0.05)
		if float(t["radius"]) >= 0.42:
			t["obj_state"] = "NORMAL"

	if not t["affectors"].is_empty():
		var affs: Array = t["affectors"]
		t["affectors"] = []
		for a in affs:
			var at: int = int(a["type"])
			if at == AFFECT_BULLET or at == AFFECT_EXPLOSION or at == AFFECT_FIREBALL or at == AFFECT_DEVIL_ATTACK:
				var u := upgrades.get_object_upgrade_flags("barrel_obj")
				var bb := 2 if u.get("BiggerBang", false) else (1 if u.get("BigBang", false) else 0)
				var cl := 1 if u.get("ClusterExplode", false) else 0
				_mark_delete(t)
				_spawn_explosion(Vector2(float(t["x"]), float(t["y"])), int(t["placer_id"]), float(t["damage"]), bb, cl, 0)
				return


# @GeneratedBy:AI
func _process_fake_wall(t: Dictionary) -> void:
	var cell: BoxMap.Cell = t["obj_cell"]
	if t["obj_state"] == "WAIT_PLAYER":
		if (cell.collide & BoxMap.COLLIDE_PLAYER) == 0:
			t["flags"] |= FLAG_COLLIDABLE
			t["obj_state"] = "GROW"
	elif t["obj_state"] == "GROW":
		t["radius"] = minf(0.48, float(t["radius"]) + 0.05)
		if float(t["radius"]) >= 0.48:
			t["obj_state"] = "NORMAL"
	elif t["obj_state"] == "FADE":
		t["alpha"] = float(t["alpha"]) - 0.2
		if float(t["alpha"]) < 0.1:
			_mark_delete(t)
		return

	if not t["affectors"].is_empty():
		var affs: Array = t["affectors"]
		t["affectors"] = []
		for a in affs:
			var dmg: float = float(a["damage"])
			if int(a["type"]) == AFFECT_EXPLOSION:
				var rng: float = float(a["range"])
				var d := Vector2(float(t["x"]), float(t["y"])).distance_to(Vector2(float(a["src_x"]), float(a["src_y"])))
				if d > rng:
					continue
				var ratio := d / maxf(0.01, rng)
				dmg = dmg if ratio <= 0.5 else (dmg * 0.75 if ratio <= 0.75 else dmg * 0.5)
			t["life"] = float(t["life"]) - dmg
			if float(t["life"]) <= 0.0:
				t["affect_flags"] = 0
				t["obj_state"] = "FADE"
				_spawn_simple_effect("smoke_cloud", Vector2(float(t["x"]), float(t["y"])), 0.0, 0.0, "smoke_cloud", 1.0)
				_emit_decal("scorch", float(t["x"]), float(t["y"]))
				return
			t["sprite_frame"] = clampi(int(floor((1.0 - float(t["life"]) / float(t["max_life"])) * 10.0)), 0, 9)


# @GeneratedBy:AI
func _process_mine(t: Dictionary) -> void:
	var cell: BoxMap.Cell = t["obj_cell"]
	if t["obj_state"] == "WAIT_CLEAR":
		if (cell.collide & int(t["test_flags"])) == 0:
			t["obj_state"] = "ARMED"
	elif t["obj_state"] == "ARMED":
		t["sprite_frame"] = fmod(float(t["sprite_frame"]) + 1.0 / BASE_FPS, 2.0)
		if (cell.collide & int(t["test_flags"])) != 0:
			t["detonate_cd"] = int(BASE_FPS * 2.0)
			t["obj_state"] = "DETONATE"
			SoundManager.play_sfx("mine_detonate")
	elif t["obj_state"] == "DETONATE":
		t["sprite_frame"] = fmod(float(t["sprite_frame"]) + 1.0, 2.0)
		t["detonate_cd"] -= 1
		if int(t["detonate_cd"]) < 0:
			var u := upgrades.get_object_upgrade_flags("mine_obj")
			var bb := 2 if u.get("BiggerBang", false) else (1 if u.get("BigBang", false) else 0)
			var cl := 1 if u.get("ClusterExplode", false) else 0
			_spawn_explosion(Vector2(float(t["x"]), float(t["y"])), int(t["owner_id"]), float(t["damage"]), bb, cl, 0)
			_mark_delete(t)


# @GeneratedBy:AI
func _process_chargepack(t: Dictionary) -> void:
	if t["obj_state"] == "ARMED":
		t["sprite_frame"] = fmod(float(t["sprite_frame"]) + 1.0 / BASE_FPS, 2.0)
		if bool(t["detonate"]):
			t["detonate_cd"] = int(BASE_FPS / 10.0)
			t["obj_state"] = "DETONATE"
			SoundManager.play_sfx("mine_detonate")
	elif t["obj_state"] == "DETONATE":
		t["sprite_frame"] = fmod(float(t["sprite_frame"]) + 1.0, 2.0)
		t["detonate_cd"] -= 1
		if int(t["detonate_cd"]) < 0:
			var u := upgrades.get_object_upgrade_flags("chargepack_obj")
			var bb := 2 if u.get("BiggerBang", false) else (1 if u.get("BigBang", false) else 0)
			var cl := 1 if u.get("ClusterExplode", false) else 0
			_spawn_explosion(Vector2(float(t["x"]), float(t["y"])), int(t["owner_id"]), float(t["damage"]), bb, cl, 0)
			_mark_delete(t)


# @GeneratedBy:AI
func _process_pickup(t: Dictionary) -> void:
	var cell: BoxMap.Cell = t["obj_cell"]
	if t["obj_state"] == "RESPAWN_WAIT":
		t["reappear_cd"] -= 1
		if int(t["reappear_cd"]) < 0:
			t["obj_state"] = "ACTIVE"
			t["visible"] = true
			t["alpha"] = 1.0
			map.mapwho_move(t)
		return

	if t["obj_state"] == "TIMED":
		t["delete_cd"] -= 1
		if int(t["delete_cd"]) < 0:
			_mark_delete(t)
			return
		if int(t["delete_cd"]) < int(BASE_FPS):
			t["alpha"] = float(t["delete_cd"]) / BASE_FPS

	if (cell.collide & BoxMap.COLLIDE_PLAYER) != 0:
		var pl := cell.contains_class("player")
		if not pl.is_empty() and (int(pl["flags"]) & FLAG_DEAD) == 0:
			_player_random_pickup(pl)
			SoundManager.play_sfx("pickup")
			if bool(t["delete_on_pickup"]):
				_mark_delete(t)
			else:
				map.mapwho_remove(t)
				t["visible"] = false
				t["reappear_cd"] = int(BASE_FPS * (10.0 if game_mode == "DeathMatch" else 30.0))
				t["obj_state"] = "RESPAWN_WAIT"


# @GeneratedBy:AI
func _process_bullet(t: Dictionary) -> void:
	if bool(t["delay"]):
		t["delay"] = false
		return
	if not bool(t["inited"]):
		t["inited"] = true
		t["visible"] = true
		map.mapwho_move(t)
		var p1 := Vector2(float(t["x"]), float(t["y"]))
		var p2 := Vector2(float(t["dest_x"]), float(t["dest_y"]))
		var hit := map.collide_line(int(t["owner_id"]), p1, p2, 0.04, AFFECT_BULLET, false)
		if not hit.is_empty():
			var poi: Vector2 = hit["poi"]
			t["dest_x"] = poi.x
			t["dest_y"] = poi.y
			if hit["type"] == "thing":
				hit["thing"]["affectors"].append({"type": AFFECT_BULLET, "src_x": p1.x, "src_y": p1.y, "damage": float(t["damage"]), "attacker_id": int(t["owner_id"])})
			if (randi() % 3) == 0 and SaveData.high_detail:
				_spawn_simple_effect("bullet_hit", poi, float(t["dest_z"]), 0.0, "bullet_hit", 1.0)
			SoundManager.play_sfx("hit_wall_%d" % ((randi() % 3) + 1))

	t["dx"] = float(t["dx"]) * 0.75
	t["dy"] = float(t["dy"]) * 0.75
	t["dz"] = float(t["dz"]) * 0.75
	t["dest_x"] = float(t["dest_x"]) + float(t["dx"]) * 0.5
	t["dest_y"] = float(t["dest_y"]) + float(t["dy"]) * 0.5
	t["dest_z"] = float(t["dest_z"]) + float(t["dz"]) * 0.5
	t["x"] = float(t["x"]) + float(t["dx"])
	t["y"] = float(t["y"]) + float(t["dy"])
	t["z"] = float(t["z"]) + float(t["dz"])
	t["life"] -= 1
	if int(t["life"]) <= 0:
		t["visible"] = false
		_mark_delete(t)


# @GeneratedBy:AI
func _process_railgun(t: Dictionary) -> void:
	if not bool(t["inited"]):
		t["inited"] = true
		t["visible"] = true
		map.mapwho_move(t)
		var p1 := Vector2(float(t["x"]), float(t["y"]))
		var p2 := Vector2(float(t["dest_x"]), float(t["dest_y"]))
		var wall_hit := map.collide_line(int(t["owner_id"]), p1, p2, 0.04, AFFECT_BULLET, true)
		if not wall_hit.is_empty():
			var poi: Vector2 = wall_hit["poi"]
			t["dest_x"] = poi.x
			t["dest_y"] = poi.y
			p2 = poi
		var victims := map.query_line_things(int(t["owner_id"]), p1, p2, 0.04, AFFECT_BULLET)
		for v in victims:
			v["affectors"].append({"type": AFFECT_BULLET, "src_x": p1.x, "src_y": p1.y, "damage": float(t["damage"]), "attacker_id": int(t["owner_id"])})

	t["dx"] = float(t["dx"]) * 0.75
	t["dy"] = float(t["dy"]) * 0.75
	t["dz"] = float(t["dz"]) * 0.75
	t["dest_x"] = float(t["dest_x"]) + float(t["dx"]) * 0.5
	t["dest_y"] = float(t["dest_y"]) + float(t["dy"]) * 0.5
	t["dest_z"] = float(t["dest_z"]) + float(t["dz"]) * 0.5
	t["x"] = float(t["x"]) + float(t["dx"])
	t["y"] = float(t["y"]) + float(t["dy"])
	t["z"] = float(t["z"]) + float(t["dz"])
	t["life"] -= 1
	if int(t["life"]) <= 0:
		t["visible"] = false
		_mark_delete(t)


# @GeneratedBy:AI
func _process_rocket(t: Dictionary) -> void:
	if (randi() % 2) == 1:
		_spawn_simple_effect("rocket_smoke", Vector2(float(t["x"]), float(t["y"])), float(t["z"]), float(t["angle"]), "rocket_smoke", 1.0)
	t["dx"] = float(t["dx"]) * 1.1
	t["dy"] = float(t["dy"]) * 1.1
	var p1 := Vector2(float(t["x"]), float(t["y"]))
	var p2 := p1 + Vector2(float(t["dx"]), float(t["dy"]))
	var hit := map.collide_line(int(t["owner_id"]), p1, p2, 0.04, AFFECT_BULLET, false)
	if not hit.is_empty():
		_spawn_explosion(p1, int(t["owner_id"]), float(t["damage"]), int(t["bigger_bang"]), int(t["cluster"]), 0)
		_mark_delete(t)
		return
	t["x"] = p2.x
	t["y"] = p2.y
	map.mapwho_move(t)
	t["sprite_frame"] = fmod(float(t["sprite_frame"]) + 1.0, 3.0)


# @GeneratedBy:AI
func _process_grenade(t: Dictionary) -> void:
	var bounced := false
	t["dz"] = float(t["dz"]) - 0.06
	if float(t["z"]) + float(t["dz"]) < 0.0:
		var az := absf(float(t["dz"]))
		t["dz"] = 0.0 if az <= 0.06 else az
		t["dx"] = float(t["dx"]) * 0.5
		t["dy"] = float(t["dy"]) * 0.5
		t["dz"] = float(t["dz"]) * 0.5
		t["z"] = 0.0
		bounced = true
	if map.bounce_collide(t):
		bounced = true
		t["dx"] = float(t["dx"]) * 0.25
		t["dy"] = float(t["dy"]) * 0.25
	if bounced and Vector3(float(t["dx"]), float(t["dy"]), float(t["dz"])).length() > 0.06:
		SoundManager.play_sfx("grenade_bounce")
	t["x"] = float(t["x"]) + float(t["dx"])
	t["y"] = float(t["y"]) + float(t["dy"])
	t["z"] = maxf(0.0, float(t["z"]) + float(t["dz"]))
	map.mapwho_move(t)
	t["life"] -= 1
	if int(t["life"]) <= 0:
		_spawn_explosion(Vector2(float(t["x"]), float(t["y"])), int(t["owner_id"]), float(t["damage"]), int(t["bigger_bang"]), int(t["cluster"]), 0)
		_mark_delete(t)


# @GeneratedBy:AI
func _process_cluster_shell(t: Dictionary) -> void:
	var bounced := false
	t["dz"] = float(t["dz"]) - 0.06
	if float(t["z"]) + float(t["dz"]) < 0.0:
		var az := absf(float(t["dz"]))
		t["dz"] = 0.0 if az <= 0.06 else az
		t["dx"] = float(t["dx"]) * 0.5
		t["dy"] = float(t["dy"]) * 0.5
		t["dz"] = float(t["dz"]) * 0.5
		t["z"] = 0.0
		bounced = true
	if map.bounce_collide(t):
		bounced = true
		t["dx"] = float(t["dx"]) * 0.25
		t["dy"] = float(t["dy"]) * 0.25
	if bounced and Vector3(float(t["dx"]), float(t["dy"]), float(t["dz"])).length() > 0.06:
		SoundManager.play_sfx("grenade_bounce")
	t["x"] = float(t["x"]) + float(t["dx"])
	t["y"] = float(t["y"]) + float(t["dy"])
	t["z"] = maxf(0.0, float(t["z"]) + float(t["dz"]))
	map.mapwho_move(t)
	t["life"] -= 1
	if int(t["life"]) <= 0:
		_spawn_explosion(Vector2(float(t["x"]), float(t["y"])), int(t["owner_id"]), float(t["damage"]), 0, 0, 0)
		_mark_delete(t)


# @GeneratedBy:AI
func _process_fireball(t: Dictionary) -> void:
	t["dx"] = float(t["dx"]) * 1.02
	t["dy"] = float(t["dy"]) * 1.02
	if map.generic_collide(t):
		var dm: bool = bool(t["dmg_multiply"])
		var atype := AFFECT_DEVIL_ATTACK if dm else AFFECT_FIREBALL
		var dmg := 10000.0 if dm else float(t["damage"])
		var victims := map.query_area_things(float(t["x"]), float(t["y"]), float(t["radius"]), int(t["owner_id"]), atype)
		for v in victims:
			v["affectors"].append({"type": atype, "src_x": float(t["x"]), "src_y": float(t["y"]), "damage": dmg})
		_mark_delete(t)
		return
	t["x"] = float(t["x"]) + float(t["dx"])
	t["y"] = float(t["y"]) + float(t["dy"])
	map.mapwho_move(t)
	t["sprite_frame"] = fmod(float(t["sprite_frame"]) + 1.0, 16.0)


# @GeneratedBy:AI
func _process_explosion(t: Dictionary) -> void:
	if not bool(t["inited"]):
		t["inited"] = true
		if int(t["cluster"]) > 0:
			var step := TAU / 4.0
			for i in range(4):
				var ang := float(i) * step + randf() * (step * 0.5) - step * 0.25
				_spawn_cluster_shell(Vector2(float(t["x"]), float(t["y"])), ang, int(t["placer_id"]), float(t["damage"]))
		if int(t["bigger_bang"]) > 0:
			var step := TAU / (float(t["bigger_bang"]) * 1.5)
			var a := 0.0
			while a < TAU - 0.001:
				var ang := a + randf() * (step * 0.25) - step * 0.125
				var pos := Vector2(float(t["x"]) + cos(ang), float(t["y"]) + sin(ang))
				_spawn_explosion(pos, int(t["placer_id"]), float(t["damage"]), 0, 0, 2 + (randi() % 4), bool(t.get("from_enemy", false)), bool(t.get("tint_green", false)))
				a += step

	if not bool(t["detonated"]):
		t["delay"] = int(t["delay"]) - 1
		if int(t["delay"]) >= 0:
			return
		t["detonated"] = true
		add_shake(Vector2(0.0, 30.0))
		brightness = 1.0
		var rng: float = float(t["range"])
		var victims := map.query_area_things(float(t["x"]), float(t["y"]), rng, int(t["uid"]), AFFECT_EXPLOSION)
		for v in victims:
			v["affectors"].append({"type": AFFECT_EXPLOSION, "src_x": float(t["x"]), "src_y": float(t["y"]), "damage": float(t["damage"]), "range": rng, "from_enemy": bool(t.get("from_enemy", false)), "attacker_id": int(t.get("placer_id", 0))})
		_emit_decal("scorch", float(t["x"]), float(t["y"]))
		SoundManager.play_sfx("explosion")
		map.mapwho_move(t)

	t["sprite_frame"] = float(t["sprite_frame"]) + 2.5
	if float(t["sprite_frame"]) >= 18.0:
		_mark_delete(t)


# @GeneratedBy:AI
func _process_simple_effect(t: Dictionary) -> void:
	if t["class_id"] == "rocket_smoke":
		t["dx"] = float(t["dx"]) * 1.2
		t["dy"] = float(t["dy"]) * 1.2
		t["x"] = float(t["x"]) + float(t["dx"])
		t["y"] = float(t["y"]) + float(t["dy"])
		map.mapwho_move(t)
	var sm := AssetDB.get_sprite_meta(t["sprite_key"])
	var max_f := maxi(1, int(sm.get("frames", 1)))
	t["sprite_frame"] = float(t["sprite_frame"]) + float(t["anim_speed"])
	if float(t["sprite_frame"]) >= float(max_f):
		_mark_delete(t)


# =====================================================================
# Scoring, Kills, Decals, Camera, Ambience
# =====================================================================

# @GeneratedBy:AI
func _log_kill(t: Dictionary) -> void:
	if is_arena_extended():
		_log_arena_kill(t)
		return
	match t["class_id"]:
		"zombie":
			upgrades.log_enemy_kill(false)
			if upgrades.multiple_kill > 0 and (upgrades.multiple_kill % 5) == 0:
				_try_drop_pickup(Vector2(float(t["x"]), float(t["y"])))
		"devil":
			upgrades.log_enemy_kill(true)
			_try_drop_pickup(Vector2(float(t["x"]), float(t["y"])))
		"player":
			upgrades.player_count = maxi(0, upgrades.player_count - 1)
			if int(t["player_index"]) == 0:
				p1_deaths += 1
			else:
				p2_deaths += 1
			if game_mode == "DeathMatch":
				_try_drop_pickup(Vector2(float(t["x"]), float(t["y"])))
			return
	var gained := int(t.get("score", 100)) * upgrades.multiplier
	total_score += gained
	var sp := cell_to_screen(Vector3(float(t["x"]), float(t["y"]), 0.0), camera_rect)
	var vel := (Vector2(screen_size.x * 0.5, 0.0) - sp).normalized() * 5.0
	if SaveData.high_detail:
		floating_scores.append({"pos": sp, "vel": vel, "text": "+%d" % gained})


# @GeneratedBy:AI
func _log_arena_kill(t: Dictionary) -> void:
	var cid: String = t["class_id"]
	if cid == "player":
		upgrades.player_count = maxi(0, upgrades.player_count - 1)
		_try_drop_pickup(Vector2(float(t["x"]), float(t["y"])))
	elif cid == "devil":
		upgrades.devil_active = maxi(0, upgrades.devil_active - 1)
		_try_drop_pickup(Vector2(float(t["x"]), float(t["y"])))
	elif cid == "zombie":
		upgrades.zombie_active = maxi(0, upgrades.zombie_active - 1)

	var att_id := int(t.get("last_attacker_id", 0))
	var killer := _find_player_by_uid(att_id)
	# Ignore self-kills for awarding points
	if killer.is_empty() or int(killer["uid"]) == int(t["uid"]):
		return
	if cid == "player" and arena_mode == "TDM" and int(killer.get("team_id", 0)) == int(t.get("team_id", 0)):
		return

	var key := int(killer.get("team_id", 1)) if arena_mode == "TDM" else int(killer["player_index"])
	var pts := 1
	var wheel_add := 0.35
	if cid == "player":
		pts = 20
		wheel_add = 2.0
	elif cid == "devil":
		pts = 5
		wheel_add = 1.0

	arena_scores[key] = int(arena_scores.get(key, 0)) + pts
	arena_wheels[key] = minf(10.0, float(arena_wheels.get(key, 0.0)) + wheel_add)
	arena_wheel_timers[key] = int(BASE_FPS * 6.0)

	if SaveData.high_detail and not is_split_screen():
		var sp := cell_to_screen(Vector3(float(t["x"]), float(t["y"]), 0.0), camera_rect)
		floating_scores.append({"pos": sp, "vel": Vector2(0.0, -2.5), "text": "+%d" % pts})
	_check_arena_win()


# @GeneratedBy:AI
func _process_arena_wheel_tick() -> void:
	for k in arena_wheels.keys():
		var wv := float(arena_wheels[k])
		var tm := int(arena_wheel_timers.get(k, 0))
		if tm > 0:
			arena_wheel_timers[k] = tm - 1
		elif wv > 0.0:
			arena_wheels[k] = maxf(0.0, wv - 0.02)
	# Every 1.0 second (25 ticks), award floor(wheel) bonus points to each team/player!
	if tick > 0 and (tick % int(BASE_FPS)) == 0:
		for k in arena_wheels.keys():
			var bonus := int(floor(float(arena_wheels[k])))
			if bonus > 0:
				arena_scores[k] = int(arena_scores.get(k, 0)) + bonus
		_check_arena_win()


# @GeneratedBy:AI
func _check_arena_win() -> void:
	if not complete_state.is_empty():
		return
	for k in arena_scores.keys():
		if int(arena_scores[k]) >= arena_target_score:
			if arena_mode == "TDM":
				var tid := int(k)
				arena_winner_text = "RED TEAM WINS!" if tid == 1 else "BLUE TEAM WINS!"
				arena_winner_char_idx = SaveData.p1_character_index if tid == 1 else SaveData.p2_character_index
				for p in players:
					if int(p.get("team_id", 0)) == tid:
						arena_winner_char_idx = int(p.get("char_index", arena_winner_char_idx))
						break
				complete_state = "player1 wins" if tid == 1 else "player2 wins"
			else:
				var pidx := int(k)
				var wp: Dictionary = players[pidx] if pidx < players.size() else players[0]
				var lbl := str(wp.get("bot_label", ""))
				arena_winner_text = (lbl if not lbl.is_empty() else ("PLAYER %d" % (pidx + 1))) + " WINS!"
				arena_winner_char_idx = int(wp.get("char_index", SaveData.p1_character_index))
				complete_state = "player1 wins" if pidx == 0 else "player2 wins"
			return


# @GeneratedBy:AI
func _find_player_by_uid(uid: int) -> Dictionary:
	if uid <= 0:
		return {}
	for p in players:
		if int(p["uid"]) == uid or int(p["owner_id"]) == uid:
			return p
	return {}


# @GeneratedBy:AI
func _get_other_human_player(p: Dictionary) -> Dictionary:
	for o in players:
		if int(o["uid"]) != int(p["uid"]) and not bool(o.get("is_bot", false)):
			return o
	return {}


# @GeneratedBy:AI
func _try_drop_pickup(pos: Vector2) -> void:
	var c := map.get_cell(pos.x, pos.y)
	if (c.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) == 0:
		_spawn_pickup(pos, true, int(BASE_FPS * 10.0))


# @GeneratedBy:AI
func _emit_decal(dtype: String, fx: float, fy: float) -> void:
	pending_decals.append({"type": dtype, "x": fx, "y": fy})


# @GeneratedBy:AI
func add_hud_message(txt: String, col: Color) -> void:
	for m in hud_messages:
		m["move_rem"] = float(m["move_rem"]) + 20.0
	hud_messages.append({
		"text": txt,
		"color": col,
		"pos": Vector2(screen_size.x * 0.5, screen_size.y),
		"move_rem": 100.0,
		"created_ms": Time.get_ticks_msec(),
	})


# @GeneratedBy:AI
func add_shake(v: Vector2) -> void:
	if shake.length() < 32.0:
		shake += v


# @GeneratedBy:AI
func _process_hud_effects() -> void:
	# Shake decay (exact CWorld.Process_Shake)
	shake = -shake * 0.5
	if shake.length() < 0.1:
		shake = Vector2.ZERO
	# Brightness decay (exact CWorld.Process_Brightness)
	if brightness != 0.0:
		brightness -= 0.2 * signf(brightness)
		if absf(brightness) < 0.2:
			brightness = 0.0

	# Floating scores
	for i in range(floating_scores.size() - 1, -1, -1):
		var fs: Dictionary = floating_scores[i]
		fs["pos"] = fs["pos"] + fs["vel"]
		fs["vel"] = fs["vel"] * 1.05
		if fs["pos"].y <= 0.0:
			floating_scores.remove_at(i)

	# Rising messages (3000ms lifetime)
	var now_ms := Time.get_ticks_msec()
	for i in range(hud_messages.size() - 1, -1, -1):
		var m: Dictionary = hud_messages[i]
		if now_ms - int(m["created_ms"]) >= 3000:
			hud_messages.remove_at(i)
			continue
		if float(m["move_rem"]) > 0.0:
			var step := float(m["move_rem"]) * 0.25
			m["pos"].y -= step
			m["move_rem"] = float(m["move_rem"]) - step


# @GeneratedBy:AI
func _process_ambience(z_count: int) -> void:
	_ambience_ticker += 1
	if z_count == 0:
		SoundManager.stop_ambience()
		return
	var channels := 1
	var freq := 150
	var vol := 0.3
	if z_count == 1:
		channels = 1; freq = 150; vol = 0.3
	elif z_count <= 2:
		channels = 1; freq = 150; vol = 0.4
	elif z_count <= 4:
		channels = 2; freq = 150; vol = 0.6
	elif z_count <= 8:
		channels = 3; freq = 60; vol = 0.8
	else:
		channels = 3; freq = 25; vol = 1.0
	if (_ambience_ticker % freq) == 0:
		SoundManager.play_zombie_ambience(_ambience_sample_idx, channels, vol)
		_ambience_sample_idx = (_ambience_sample_idx + 1) % 4


# @GeneratedBy:AI
func _update_cameras() -> void:
	if is_split_screen():
		for i in range(mini(2, players.size())):
			var p: Dictionary = players[i]
			var sp := Vector2(float(p["x"]) * CELL_SIZE, float(p["y"]) * CELL_SIZE)
			var rx := clampf(round(sp.x - 240.0), CELL_SIZE, maxf(CELL_SIZE, map.world_w - 480.0 - CELL_SIZE))
			var ry := clampf(round(sp.y - 240.0), CELL_SIZE, maxf(CELL_SIZE, map.world_h - 480.0 - CELL_SIZE))
			dm_camera_rects[i] = Rect2(rx, ry, 480.0, 480.0)
	else:
		# Prioritize alive HUMAN players so AI bots never pull the camera away from real players!
		var alive_pts: Array[Vector2] = []
		for p in players:
			if not bool(p.get("is_bot", false)) and (int(p["flags"]) & FLAG_DEAD) == 0:
				alive_pts.append(Vector2(float(p["x"]), float(p["y"])))
		if alive_pts.is_empty():
			for p in players:
				if (int(p["flags"]) & FLAG_DEAD) == 0:
					alive_pts.append(Vector2(float(p["x"]), float(p["y"])))
		var desired := last_track_pos
		if not alive_pts.is_empty():
			desired = Vector2.ZERO
			for pt in alive_pts:
				desired += pt
			desired /= float(alive_pts.size())
		if has_last_track:
			var d := last_track_pos.distance_to(desired)
			if d > 0.16:
				var mult := (d - 0.16) / 5.0 + 1.0
				desired = last_track_pos + (desired - last_track_pos).normalized() * (0.16 * mult)
		last_track_pos = desired
		has_last_track = true
		var sp := Vector2(desired.x * CELL_SIZE, desired.y * CELL_SIZE)
		var max_x := maxf(CELL_SIZE, map.world_w - screen_size.x - CELL_SIZE)
		var max_y := maxf(CELL_SIZE, map.world_h - screen_size.y - CELL_SIZE)
		var rx := clampf(round(sp.x - screen_size.x * 0.5), CELL_SIZE, max_x)
		var ry := clampf(round(sp.y - screen_size.y * 0.5), CELL_SIZE, max_y)
		camera_rect = Rect2(rx, ry, screen_size.x, screen_size.y)


# =====================================================================
# Utility Helpers
# =====================================================================

# @GeneratedBy:AI
func cell_to_screen(p3: Vector3, cam: Rect2) -> Vector2:
	var px := p3.x * CELL_SIZE - (cam.position.x + shake.x)
	var py := (p3.y + p3.z * AssetDB.p_factor) * CELL_SIZE - (cam.position.y + shake.y)
	return Vector2(px, py)


# @GeneratedBy:AI
func _get_closest_player(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e18
	for p in players:
		if (int(p["flags"]) & FLAG_DEAD) == 0:
			var d := pos.distance_squared_to(Vector2(float(p["x"]), float(p["y"])))
			if d < best_d:
				best_d = d
				best = p
	if best.is_empty() and not players.is_empty():
		return players[0]
	return best


# @GeneratedBy:AI
func _get_other_player(p: Dictionary) -> Dictionary:
	for o in players:
		if int(o["uid"]) != int(p["uid"]):
			return o
	return {}


# @GeneratedBy:AI
func _animate_actor(t: Dictionary, spd: float) -> bool:
	var anim := AssetDB.get_actor_anim(t["actor_id"], t["anim_key"])
	var seq: Array = anim.get("seq", [0])
	var fcount := maxi(1, seq.size())
	var old_f: float = float(t["anim_frame"])
	var new_f := old_f + spd
	t["anim_frame"] = fmod(new_f, float(fcount))
	return new_f >= float(fcount) and new_f > old_f


# @GeneratedBy:AI
static func _get_actor_frame_data(anim: Dictionary, rad: float, frame_f: float) -> Dictionary:
	if anim.is_empty():
		return {}
	var n_dirs: int = int(anim.get("dirs", 8))
	var d_idx := int(round(wrap_angle(rad) / (TAU / float(n_dirs)))) % n_dirs
	var seq: Array = anim.get("seq", [0])
	var s_idx := int(floor(frame_f)) % maxi(1, seq.size())
	var raw_f: int = int(seq[s_idx])
	var frames: Array = anim["frames"]
	return frames[clampi(d_idx, 0, frames.size() - 1)][clampi(raw_f, 0, frames[0].size() - 1)]


# @GeneratedBy:AI
static func wrap_angle(a: float) -> float:
	var r := fmod(a, TAU)
	return r + TAU if r < 0.0 else r


# @GeneratedBy:AI
static func angle_to_dir(a: float) -> int:
	return int(round(wrap_angle(a) / (TAU / 8.0))) & 7


# @GeneratedBy:AI
static func angle_diff(a_from: float, a_to: float) -> float:
	var d := wrap_angle(a_to) - wrap_angle(a_from)
	if d > PI:
		d -= TAU
	elif d < -PI:
		d += TAU
	return d
