# @GeneratedBy:AI
class_name BotAI
extends RefCounted

const DifficultyCfg = preload("res://scripts/core/difficulty_config.gd")

# V2 Humanized Tactical Bot AI:
# - True 8-way corner-safe A* pathfinding (supports large maps & tight mazes)
# - 4-state Commitment FSM (PATROL_NAV / ENGAGE_SHOOT / REPOSITION / UNSTUCK)
#   eliminates TAS-like 180-deg jitter completely!
# - Humanized trigger cadence (burst-pause, realistic semi-auto intervals, restrained explosives)
# - Asymmetric right-hand separation rule prevents Bot-Bot face-to-face deadlocks

const CELL_SIZE: float = 32.0
const CARDINALS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]
const ALL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
]


# @GeneratedBy:AI
static func init_bot_memory(p: Dictionary) -> void:
	p["bot_mem"] = {
		"state": "PATROL_NAV", # PATROL_NAV, ENGAGE_SHOOT, REPOSITION, UNSTUCK
		"state_timer": 10 + (randi() % 12),
		"path": [], # Array of Vector2i grid waypoints
		"path_replan_cd": 0,
		"goal_cell": Vector2i(-1, -1),
		"target_uid": 0,
		"want_weapon": "pistol",
		"move_vec": Vector2.ZERO,
		"aim_vec": Vector2(cos(float(p["angle"])), sin(float(p["angle"]))),
		"fire_cadence_cd": 6 + (randi() % 6),
		"pre_aim_cd": 0,
		"rest_pause_cd": 0,
		"burst_rem": 0,
		"burst_pause": 0,
		"rocket_cd": 40 + (randi() % 30),
		"pos_hist": [],
		"crowded_ticks": 0,
		"recent_crowd_uid": 0,
		"turn_lock_ticks": 0,
	}


# @GeneratedBy:AI
static func compute_input(world, bot: Dictionary) -> Dictionary:
	if not bot.has("bot_mem"):
		init_bot_memory(bot)
	var mem: Dictionary = bot["bot_mem"]
	var pos := Vector2(float(bot["x"]), float(bot["y"]))
	var is_arena: bool = (world.game_mode == "DeathMatch")
	var my_team: int = int(bot.get("team_id", 0))
	var my_uid: int = int(bot["uid"])

	# Decrement timers
	mem["state_timer"] = maxi(0, int(mem["state_timer"]) - 1)
	mem["path_replan_cd"] = maxi(0, int(mem["path_replan_cd"]) - 1)
	mem["fire_cadence_cd"] = maxi(0, int(mem["fire_cadence_cd"]) - 1)
	mem["pre_aim_cd"] = maxi(0, int(mem["pre_aim_cd"]) - 1)
	mem["rest_pause_cd"] = maxi(0, int(mem["rest_pause_cd"]) - 1)
	mem["rocket_cd"] = maxi(0, int(mem["rocket_cd"]) - 1)
	mem["turn_lock_ticks"] = maxi(0, int(mem["turn_lock_ticks"]) - 1)

	var dp: Dictionary = DifficultyCfg.get_preset(SaveData.difficulty)
	var use_relaxed: bool = is_arena # Relaxed pacing applies strongly to Arena rival bots; Coop allies stay responsive!

	# 1) Perceive environment (enemies, allies, hazards, pickups)
	var perc := _perceive(world, bot, pos, is_arena, my_team)
	var enemies: Array = perc["enemies"]
	var allies: Array = perc["allies"]
	var humans: Array = perc["humans"]
	var hazards: Array = perc["hazards"]
	var pickups: Array = perc["pickups"]
	var closest_other_bot: Dictionary = perc["closest_other_player"]
	var closest_other_d: float = float(perc["closest_other_dist"])

	# 2) Track movement progress & Bot-Bot crowding for proactive anti-deadlock
	var hist: Array = mem["pos_hist"]
	hist.append(pos)
	if hist.size() > 14:
		hist.pop_front()

	var cur_state: String = str(mem["state"])
	if closest_other_d < 1.75 and not closest_other_bot.is_empty():
		mem["crowded_ticks"] = int(mem["crowded_ticks"]) + 1
		mem["recent_crowd_uid"] = int(closest_other_bot["uid"])
	else:
		mem["crowded_ticks"] = maxi(0, int(mem["crowded_ticks"]) - 2)

	# Proactive asymmetric separation BEFORE two bots can ever deadlock!
	if cur_state != "UNSTUCK" and int(mem["crowded_ticks"]) >= 5 and not closest_other_bot.is_empty():
		_enter_unstuck_separate(world, bot, mem, pos, closest_other_bot)
		cur_state = "UNSTUCK"
	elif (cur_state == "PATROL_NAV" or cur_state == "REPOSITION") and hist.size() >= 10:
		var old_p: Vector2 = hist[hist.size() - 10]
		if pos.distance_to(old_p) < 0.30:
			_enter_unstuck_wall(world, bot, mem, pos, allies, enemies)
			cur_state = "UNSTUCK"

	# 3) Pick best combat target
	var target_info := _pick_target(world, bot, pos, enemies, humans, is_arena)
	var target: Dictionary = target_info["target"]
	var target_dist: float = float(target_info["dist"])
	var target_los: bool = bool(target_info["has_los"])

	# Check immediate survival threat (incoming fireball, nearby explosion, zombie/green devil in face)
	var urgent_danger := _has_urgent_danger(pos, enemies, hazards, is_arena)

	# 4) State transitions (Committed durations => smooth, natural human behavior!)
	if cur_state == "UNSTUCK":
		if int(mem["state_timer"]) <= 0 or (mem["path"] as Array).is_empty():
			mem["state"] = "PATROL_NAV"
			mem["state_timer"] = 12
			cur_state = "PATROL_NAV"
	elif cur_state == "REPOSITION":
		if int(mem["state_timer"]) <= 0 or (mem["path"] as Array).is_empty():
			# Arrived at safe spot -> turn and engage if we see an enemy!
			if not target.is_empty() and target_los and target_dist <= 11.5:
				_enter_engage(mem, target, dp, use_relaxed)
				cur_state = "ENGAGE_SHOOT"
			else:
				mem["state"] = "PATROL_NAV"
				mem["state_timer"] = 20
				cur_state = "PATROL_NAV"
	elif cur_state == "ENGAGE_SHOOT":
		var need_kite := urgent_danger
		if not target.is_empty():
			var is_green: bool = (target["class_id"] == "devil" and str(target.get("devil_variant", "red")) == "green")
			if is_green and target_dist < 3.4:
				need_kite = true
			elif target_dist < 2.6:
				need_kite = true
		if need_kite:
			_enter_reposition(world, bot, mem, pos, enemies, allies, humans, hazards, is_arena)
			cur_state = "REPOSITION"
		elif target.is_empty() or not target_los or target_dist > 12.0 or int(mem["state_timer"]) <= 0:
			# Burst finished -> add natural breathing pause on lower difficulties before repositioning
			if use_relaxed:
				mem["rest_pause_cd"] = int(dp.get("bot_pause_ticks", 8))
			if not target.is_empty() and target_dist < 6.5:
				_enter_reposition(world, bot, mem, pos, enemies, allies, humans, hazards, is_arena)
				cur_state = "REPOSITION"
			else:
				mem["state"] = "PATROL_NAV"
				mem["state_timer"] = 18 + (int(dp.get("bot_pause_ticks", 4)) if use_relaxed else 0)
				cur_state = "PATROL_NAV"
	else: # PATROL_NAV
		if urgent_danger:
			_enter_reposition(world, bot, mem, pos, enemies, allies, humans, hazards, is_arena)
			cur_state = "REPOSITION"
		elif not target.is_empty() and target_los and target_dist >= 2.4 and target_dist <= 10.5 and int(mem["state_timer"]) <= 8 and int(mem["rest_pause_cd"]) <= 0:
			_enter_engage(mem, target, dp, use_relaxed)
			cur_state = "ENGAGE_SHOOT"
		elif (mem["path"] as Array).is_empty() or int(mem["path_replan_cd"]) <= 0:
			_plan_patrol_path(world, bot, mem, pos, target, allies, humans, pickups, is_arena)

	# 5) Execute current state cleanly (MOVE states never fire-snap; SHOOT state stands steady to aim!)
	var move_x := 0
	var move_y := 0
	var fire_down := false
	var fire_pressed := false
	var want_weapon: String = str(mem.get("want_weapon", "pistol"))

	# Check if our immediate next path waypoint is blocked by a destructible fake_wall -> breach it!
	var breach_wall: Dictionary = {}
	if cur_state != "ENGAGE_SHOOT":
		breach_wall = _find_blocking_fake_wall(world, mem, pos)

	if not breach_wall.is_empty():
		var wp := Vector2(float(breach_wall["x"]), float(breach_wall["y"]))
		var aim_w := (wp - pos).normalized()
		mem["move_vec"] = Vector2.ZERO
		var adiff_w := absf(world.angle_diff(float(bot["angle"]), atan2(aim_w.y, aim_w.x)))
		if adiff_w > 0.44:
			var d_xy := _vec_to_digital(aim_w)
			move_x = d_xy.x
			move_y = d_xy.y
		else:
			want_weapon = "shotgun" if _bot_has_weapon(bot, "shotgun") else ("uzi" if _bot_has_weapon(bot, "uzi") else "pistol")
			mem["want_weapon"] = want_weapon
			var f_out := _humanized_trigger(bot, mem, want_weapon)
			fire_pressed = bool(f_out["pressed"])
			fire_down = bool(f_out["down"])
	elif cur_state == "ENGAGE_SHOOT" and not target.is_empty():
		want_weapon = _select_weapon(world, bot, mem, target, target_dist, enemies, allies, is_arena)
		mem["want_weapon"] = want_weapon
		var tp := Vector2(float(target["x"]), float(target["y"]))
		var aim_v := (tp - pos).normalized()
		if use_relaxed:
			var inacc := float(dp.get("bot_aim_inaccuracy_rad", 0.0))
			if inacc > 0.01:
				aim_v = aim_v.rotated(randf_range(-inacc, inacc))
		mem["aim_vec"] = aim_v
		mem["move_vec"] = Vector2.ZERO

		var cur_ang := float(bot["angle"])
		var target_ang := atan2(aim_v.y, aim_v.x)
		var adiff := absf(world.angle_diff(cur_ang, target_ang))

		if adiff > 0.44:
			# Brief single turn nudge toward target, no firing while turning
			var d_xy := _vec_to_digital(aim_v)
			move_x = d_xy.x
			move_y = d_xy.y
		elif int(mem["pre_aim_cd"]) <= 0:
			# Aligned & finished pre-aim telegraph! Stand steady (0 jitter!) and fire with difficulty cadence
			if _is_shot_safe(world, bot, pos, tp, target, target_dist, want_weapon, allies):
				var f_out := _humanized_trigger(bot, mem, want_weapon, dp, use_relaxed)
				fire_pressed = bool(f_out["pressed"])
				fire_down = bool(f_out["down"])
				if (fire_pressed or fire_down) and want_weapon == "rocket":
					mem["rocket_cd"] = 65 + (randi() % 35)
	elif int(mem["rest_pause_cd"]) > 0 and not urgent_danger:
		# Brief natural pause on Beginner/Intermediate so player can read the battlefield cleanly!
		mem["move_vec"] = Vector2.ZERO
	else:
		# Smoothly follow A* waypoint path using tight 0.14-cell center alignment so 0.45-radius never snags wall corners!
		var step_v := _follow_path_step(world, mem, pos)
		mem["move_vec"] = step_v
		if step_v.length_squared() > 0.002:
			move_x = 1 if step_v.x > 0.14 else (-1 if step_v.x < -0.14 else 0)
			move_y = 1 if step_v.y > 0.14 else (-1 if step_v.y < -0.14 else 0)
			if move_x == 0 and move_y == 0:
				var d_xy := _vec_to_digital(step_v.normalized())
				move_x = d_xy.x
				move_y = d_xy.y
			# Opportunistic hip-fire ONLY on higher difficulty or coop allies (keeps Beginner/Intermediate arena calm & readable!)
			if (not use_relaxed or SaveData.difficulty >= 2) and not target.is_empty() and target_los and target_dist >= 2.8 and target_dist <= 9.0:
				var tp := Vector2(float(target["x"]), float(target["y"]))
				var to_t := (tp - pos).normalized()
				var facing := Vector2(cos(float(bot["angle"])), sin(float(bot["angle"])))
				if facing.dot(to_t) > 0.90 and step_v.normalized().dot(to_t) > 0.70:
					want_weapon = _select_weapon(world, bot, mem, target, target_dist, enemies, allies, is_arena)
					mem["want_weapon"] = want_weapon
					if _is_shot_safe(world, bot, pos, tp, target, target_dist, want_weapon, allies):
						var f_out := _humanized_trigger(bot, mem, want_weapon, dp, use_relaxed)
						fire_pressed = bool(f_out["pressed"])
						fire_down = bool(f_out["down"])

	return {
		"move_x": move_x,
		"move_y": move_y,
		"fire_down": fire_down,
		"fire_pressed": fire_pressed,
		"fire_released": false,
		"want_weapon": want_weapon,
	}


# ---------------------------------------------------------------------
# State Entry & Tactical Planners
# ---------------------------------------------------------------------

# @GeneratedBy:AI
static func _enter_engage(mem: Dictionary, target: Dictionary, dp: Dictionary, use_relaxed: bool) -> void:
	mem["state"] = "ENGAGE_SHOOT"
	var pre_aim := int(dp.get("bot_pre_aim_ticks", 2)) if use_relaxed else 1
	mem["pre_aim_cd"] = pre_aim
	mem["state_timer"] = pre_aim + 14 + (randi() % 12)
	mem["target_uid"] = int(target["uid"])
	mem["path"] = []
	mem["burst_rem"] = (3 if (use_relaxed and SaveData.difficulty == 0) else 5) + (randi() % 3)
	mem["burst_pause"] = 0


# @GeneratedBy:AI
static func _enter_reposition(world, bot: Dictionary, mem: Dictionary, pos: Vector2, enemies: Array, allies: Array, humans: Array, hazards: Array, is_arena: bool) -> void:
	mem["state"] = "REPOSITION"
	mem["state_timer"] = 18 + (randi() % 14) # 0.72s .. 1.28s smooth kiting
	var cur_c: BoxMap.Cell = world.map.get_cell(pos.x, pos.y)
	var start_v := Vector2i(cur_c.x, cur_c.y)

	# Sample candidate tactical cells 3..7 cells away in 12 directions and pick the safest open one
	var best_cell := start_v
	var best_score := -1e9
	var anchor := pos
	var has_anchor := false
	if not is_arena and not humans.is_empty():
		anchor = Vector2(float(humans[0]["x"]), float(humans[0]["y"]))
		has_anchor = true

	var gw: int = world.map.grid_w
	var gh: int = world.map.grid_h
	for ring in [4, 6]:
		for k in range(12):
			var ang := float(k) * (TAU / 12.0) + randf() * 0.2
			var gx := clampi(int(round(pos.x + cos(ang) * float(ring))), 2, gw - 3)
			var gy := clampi(int(round(pos.y + sin(ang) * float(ring))), 2, gh - 3)
			var c: BoxMap.Cell = world.map.get_cell_i(gx, gy)
			if not _is_cell_walkable(world, c):
				continue
			var cp := Vector2(float(gx) + 0.5, float(gy) + 0.5)
			var sc := float(_count_open_neighbors(world, gx, gy)) * 2.5
			if _count_open_neighbors(world, gx, gy) <= 3:
				sc -= 14.0

			# Stay away from nearby enemies & Green Devils
			for e in enemies:
				var ep := Vector2(float(e["x"]), float(e["y"]))
				var d := cp.distance_to(ep)
				if d < 5.5:
					var is_g: bool = (e["class_id"] == "devil" and str(e.get("devil_variant", "red")) == "green")
					sc -= (5.5 - d) * (12.0 if is_g else 8.0)

			# Dodge fireball lines & explosions
			for hz in hazards:
				var hp := Vector2(float(hz["x"]), float(hz["y"]))
				var hd := cp.distance_to(hp)
				if hd < 4.0:
					sc -= (4.0 - hd) * 14.0

			# Avoid crowding teammates
			for al in allies:
				var ad := cp.distance_to(Vector2(float(al["x"]), float(al["y"])))
				if ad < 2.4:
					sc -= (2.4 - ad) * 10.0

			# Keep Coop bots near human squad leader (comfort zone 2.8..7.0)
			if has_anchor:
				var da := cp.distance_to(anchor)
				if da > 7.5:
					sc -= (da - 7.5) * 4.5
				elif da < 2.2:
					sc -= (2.2 - da) * 5.0

			sc += randf() * 1.5
			if sc > best_score:
				best_score = sc
				best_cell = Vector2i(gx, gy)

	var avoid := _build_crowded_cells(world, bot)
	var path := _find_path_astar(world, start_v, best_cell, avoid, 260)
	mem["path"] = path
	mem["goal_cell"] = best_cell
	mem["pos_hist"] = []


# @GeneratedBy:AI
static func _enter_unstuck_separate(world, bot: Dictionary, mem: Dictionary, pos: Vector2, other: Dictionary) -> void:
	mem["state"] = "UNSTUCK"
	mem["state_timer"] = 20 + (randi() % 8)
	mem["crowded_ticks"] = 0
	mem["pos_hist"] = []

	var op := Vector2(float(other["x"]), float(other["y"]))
	var away := pos - op
	if away.length_squared() < 0.001:
		away = Vector2(1.0, 0.0)
	else:
		away = away.normalized()
	# Deterministic asymmetric right-hand rule: larger UID sidesteps right, smaller UID sidesteps left!
	var side_sign := 1.0 if int(bot["uid"]) > int(other["uid"]) else -1.0
	var lateral := Vector2(-away.y, away.x) * side_sign
	var desired_dir := (away * 0.65 + lateral * 0.85).normalized()

	var cur_c: BoxMap.Cell = world.map.get_cell(pos.x, pos.y)
	var start_v := Vector2i(cur_c.x, cur_c.y)
	var gw: int = world.map.grid_w
	var gh: int = world.map.grid_h

	var best_cell := start_v
	var best_sc := -1e9
	for dist_r in [3, 5]:
		for ang_off in [0.0, 0.55 * side_sign, -0.55 * side_sign, 1.2 * side_sign, PI * 0.5 * side_sign]:
			var v := desired_dir.rotated(ang_off)
			var gx := clampi(int(round(pos.x + v.x * float(dist_r))), 2, gw - 3)
			var gy := clampi(int(round(pos.y + v.y * float(dist_r))), 2, gh - 3)
			var c: BoxMap.Cell = world.map.get_cell_i(gx, gy)
			if not _is_cell_walkable(world, c):
				continue
			var cp := Vector2(float(gx) + 0.5, float(gy) + 0.5)
			var sc := cp.distance_to(op) * 3.0 + float(_count_open_neighbors(world, gx, gy)) * 1.8
			if sc > best_sc:
				best_sc = sc
				best_cell = Vector2i(gx, gy)

	var avoid := _build_crowded_cells(world, bot)
	mem["path"] = _find_path_astar(world, start_v, best_cell, avoid, 220)
	mem["goal_cell"] = best_cell


# @GeneratedBy:AI
static func _enter_unstuck_wall(world, bot: Dictionary, mem: Dictionary, pos: Vector2, allies: Array, enemies: Array) -> void:
	mem["state"] = "UNSTUCK"
	mem["state_timer"] = 22
	mem["pos_hist"] = []
	var cur_c: BoxMap.Cell = world.map.get_cell(pos.x, pos.y)
	var start_v := Vector2i(cur_c.x, cur_c.y)
	var avoid := _build_crowded_cells(world, bot)
	for rng_pair in [[4, 9], [2, 5]]:
		var goal := _pick_random_open_cell(world, pos, int(rng_pair[0]), int(rng_pair[1]))
		var pth := _find_path_astar(world, start_v, goal, avoid, 320, false)
		if not pth.is_empty():
			mem["path"] = pth
			mem["goal_cell"] = goal
			return
	# Immediate 1-step cardinal escape fallback so bot never idles in a tight corner
	for d in CARDINALS:
		var nc: BoxMap.Cell = world.map.get_cell_i(cur_c.x + d.x, cur_c.y + d.y)
		if _is_cell_navigable(world, nc):
			mem["path"] = [Vector2i(nc.x, nc.y)]
			mem["goal_cell"] = Vector2i(nc.x, nc.y)
			return
	mem["path"] = []


# @GeneratedBy:AI
static func _plan_patrol_path(world, bot: Dictionary, mem: Dictionary, pos: Vector2, target: Dictionary, allies: Array, humans: Array, pickups: Array, is_arena: bool) -> void:
	mem["path_replan_cd"] = 22 + (randi() % 14)
	var cur_c: BoxMap.Cell = world.map.get_cell(pos.x, pos.y)
	var start_v := Vector2i(cur_c.x, cur_c.y)
	var goal := start_v

	# Priority 1: Coop bot stays within leash of human squad leader (Hysteresis: regroup only when > 8.0 cells away!)
	if not is_arena and not humans.is_empty():
		var hp := Vector2(float(humans[0]["x"]), float(humans[0]["y"]))
		if pos.distance_to(hp) > 8.0:
			goal = _find_nearest_walkable_around(world, hp, 3)
			var avoid_h := _build_crowded_cells(world, bot)
			mem["path"] = _find_path_astar(world, start_v, goal, avoid_h, 500)
			mem["goal_cell"] = goal
			return

	# Priority 2: Grab nearby ammo pickup if reachable
	var best_pk_d := 8.5 if is_arena else 6.0
	var pk_goal := Vector2i(-1, -1)
	for pk in pickups:
		var pp := Vector2(float(pk["x"]), float(pk["y"]))
		var d := pos.distance_to(pp)
		if d < best_pk_d:
			var pc: BoxMap.Cell = world.map.get_cell(pp.x, pp.y)
			if _is_cell_walkable(world, pc):
				best_pk_d = d
				pk_goal = Vector2i(pc.x, pc.y)
	if pk_goal.x >= 0:
		var avoid_p := _build_crowded_cells(world, bot)
		mem["path"] = _find_path_astar(world, start_v, pk_goal, avoid_p, 380)
		mem["goal_cell"] = pk_goal
		return

	# Priority 3: Approach an enemy to a flanking standoff point (4..5 cells away, NOT on top of their face!)
	if not target.is_empty():
		var tp := Vector2(float(target["x"]), float(target["y"]))
		var d := pos.distance_to(tp)
		if d > 5.0:
			goal = _find_nearest_walkable_around(world, tp, 4)
			var avoid_e := _build_crowded_cells(world, bot)
			var pth := _find_path_astar(world, start_v, goal, avoid_e, 850)
			if not pth.is_empty():
				mem["path"] = pth
				mem["goal_cell"] = goal
				return

	# Priority 4: Large-map active patrol / roam (try open waypoints at long & medium ranges until reachable!)
	var avoid_r := _build_crowded_cells(world, bot)
	for rng_pair in [[8, 18], [6, 14], [4, 10], [3, 6]]:
		var roam_goal := _pick_random_open_cell(world, pos, int(rng_pair[0]), int(rng_pair[1]))
		var pth := _find_path_astar(world, start_v, roam_goal, avoid_r, 850, true)
		if not pth.is_empty():
			mem["path"] = pth
			mem["goal_cell"] = roam_goal
			return
	mem["path"] = []


# ---------------------------------------------------------------------
# Perception, Targeting, Weapons & Humanized Trigger Cadence
# ---------------------------------------------------------------------

# @GeneratedBy:AI
static func _perceive(world, bot: Dictionary, pos: Vector2, is_arena: bool, my_team: int) -> Dictionary:
	var enemies: Array = []
	var allies: Array = []
	var humans: Array = []
	var hazards: Array = []
	var pickups: Array = []
	var closest_other: Dictionary = {}
	var closest_other_d := 999.0

	for t in world.things:
		if (int(t["flags"]) & world.FLAG_DEAD) != 0:
			continue
		var cid: String = t["class_id"]
		if cid == "zombie" or cid == "devil":
			enemies.append(t)
		elif cid == "player":
			if int(t["uid"]) == int(bot["uid"]):
				continue
			var d := pos.distance_to(Vector2(float(t["x"]), float(t["y"])))
			if d < closest_other_d:
				closest_other_d = d
				closest_other = t
			var other_team: int = int(t.get("team_id", 0))
			var is_enemy_p := is_arena and (my_team == 0 or other_team != my_team)
			if is_enemy_p:
				enemies.append(t)
			else:
				allies.append(t)
				if not bool(t.get("is_bot", false)):
					humans.append(t)
		elif cid == "fireball" or cid == "explosion" or cid == "grenade" or cid == "rocket" or cid == "mine":
			hazards.append(t)
		elif cid == "pickup" and str(t.get("obj_state", "")) != "RESPAWN_WAIT":
			pickups.append(t)

	return {
		"enemies": enemies,
		"allies": allies,
		"humans": humans,
		"hazards": hazards,
		"pickups": pickups,
		"closest_other_player": closest_other,
		"closest_other_dist": closest_other_d,
	}


# @GeneratedBy:AI
static func _pick_target(world, bot: Dictionary, pos: Vector2, enemies: Array, humans: Array, is_arena: bool) -> Dictionary:
	var best: Dictionary = {}
	var best_sc := -1e9
	var best_los := false
	var best_d := 999.0

	for e in enemies:
		var ep := Vector2(float(e["x"]), float(e["y"]))
		var d := pos.distance_to(ep)
		if d > 22.0:
			continue
		var has_los := d <= 13.0 and _has_clear_los(world, bot, pos, ep)
		var sc := 26.0 - d * 1.6
		if has_los:
			sc += 22.0
		var cid: String = e["class_id"]
		if cid == "player":
			sc += 15.0
		elif cid == "devil":
			var is_green: bool = (str(e.get("devil_variant", "red")) == "green")
			if is_green:
				sc += (-14.0 if d < 3.2 else 14.0)
			else:
				sc += 10.0
		if not is_arena:
			for h in humans:
				var hd := ep.distance_to(Vector2(float(h["x"]), float(h["y"])))
				if hd < 4.0:
					sc += (4.0 - hd) * 8.0
		if sc > best_sc:
			best_sc = sc
			best = e
			best_los = has_los
			best_d = d

	return {"target": best, "dist": best_d, "has_los": best_los}


# @GeneratedBy:AI
static func _has_urgent_danger(pos: Vector2, enemies: Array, hazards: Array, is_arena: bool) -> bool:
	for hz in hazards:
		var hp := Vector2(float(hz["x"]), float(hz["y"]))
		var hcid: String = hz["class_id"]
		if hcid == "explosion" or hcid == "grenade":
			if pos.distance_to(hp) < 3.2:
				return true
		elif hcid == "fireball" or hcid == "rocket":
			var hv := Vector2(float(hz["dx"]), float(hz["dy"]))
			if hv.length_squared() > 0.0001:
				var hdir := hv.normalized()
				var rel := pos - hp
				var proj := rel.dot(hdir)
				if proj > -0.2 and proj < 6.0 and (rel - hdir * proj).length() < 1.35:
					return true
	for e in enemies:
		var d := pos.distance_to(Vector2(float(e["x"]), float(e["y"])))
		if e["class_id"] == "devil" and str(e.get("devil_variant", "red")) == "green" and d < 3.3:
			return true
		if e["class_id"] == "zombie" and d < 2.2:
			return true
		if is_arena and e["class_id"] == "player" and d < 2.2:
			return true
	return false


# @GeneratedBy:AI
static func _select_weapon(world, bot: Dictionary, mem: Dictionary, target: Dictionary, dist: float, enemies: Array, allies: Array, is_arena: bool) -> String:
	var weapons: Dictionary = bot["weapons"]
	var has_w := func(wid: String) -> bool:
		if not weapons.has(wid):
			return false
		var w: Dictionary = weapons[wid]
		return bool(w.get("active", false)) and int(w.get("ammo", 0)) > 0

	var tp := Vector2(float(target["x"]), float(target["y"]))
	var ally_near_t := false
	for al in allies:
		if tp.distance_to(Vector2(float(al["x"]), float(al["y"]))) < 3.4:
			ally_near_t = true
			break

	# Restrained Rocket usage: only long safe distance & off cooldown!
	if has_w.call("rocket") and int(mem["rocket_cd"]) <= 0 and dist >= 5.5 and dist <= 11.5 and not ally_near_t:
		if target["class_id"] == "devil" or (is_arena and randf() < 0.25):
			return "rocket"

	if has_w.call("shotgun") and dist <= 5.5:
		return "shotgun"
	if has_w.call("uzi") and dist <= 8.5:
		return "uzi"
	if has_w.call("railgun") and dist <= 10.0:
		return "railgun"
	return "pistol"


# @GeneratedBy:AI
static func _is_shot_safe(world, bot: Dictionary, pos: Vector2, tp: Vector2, target: Dictionary, dist: float, wid: String, allies: Array) -> bool:
	if wid == "rocket" and dist < 4.8:
		return false
	if target["class_id"] == "devil" and str(target.get("devil_variant", "red")) == "green":
		if dist < 3.1:
			return false
		for al in allies:
			if tp.distance_to(Vector2(float(al["x"]), float(al["y"]))) < 2.8:
				return false
	if (world.damage_active or wid == "rocket") and not allies.is_empty():
		if _ally_in_line_of_fire(pos, tp, allies, 0.9):
			return false
	return true


# @GeneratedBy:AI
static func _humanized_trigger(bot: Dictionary, mem: Dictionary, wid: String, dp: Dictionary = {}, use_relaxed: bool = false) -> Dictionary:
	# Realistic human firing cadence scaled by difficulty preset!
	var w: Dictionary = bot["weapons"].get(wid, {})
	if int(w.get("fire_cd", 0)) > 0 or int(mem["fire_cadence_cd"]) > 0:
		return {"pressed": false, "down": false}

	var f_scale := float(dp.get("bot_fire_interval_scale", 1.0)) if use_relaxed else 1.0

	if bool(w.get("auto", false)):
		if int(mem["burst_pause"]) > 0:
			mem["burst_pause"] = int(mem["burst_pause"]) - 1
			return {"pressed": false, "down": false}
		if int(mem["burst_rem"]) <= 0:
			var max_b := 3 if (use_relaxed and SaveData.difficulty == 0) else 6
			mem["burst_rem"] = max_b + (randi() % 3)
			mem["burst_pause"] = maxi(3, int(round((4.0 + randf() * 3.0) * f_scale)))
			return {"pressed": false, "down": false}
		mem["burst_rem"] = int(mem["burst_rem"]) - 1
		mem["fire_cadence_cd"] = maxi(3, int(round(4.0 * f_scale)))
		return {"pressed": true, "down": true}

	# Semi-auto cadence by weapon feel (crisp human rhythm, never TAS spam)
	var gap := 8.0
	match wid:
		"pistol":
			gap = 7.0 + float(randi() % 3)
		"shotgun":
			gap = 12.0 + float(randi() % 4)
		"railgun":
			gap = 11.0 + float(randi() % 4)
		"rocket":
			gap = 28.0
	mem["fire_cadence_cd"] = maxi(4, int(round(gap * f_scale)))
	return {"pressed": true, "down": true}


# ---------------------------------------------------------------------
# Corner-Safe A* Pathfinding & Grid Helpers
# ---------------------------------------------------------------------

# @GeneratedBy:AI
static func _follow_path_step(world, mem: Dictionary, pos: Vector2) -> Vector2:
	var path: Array = mem["path"]
	while not path.is_empty():
		var wp: Vector2i = path[0]
		var target_p := Vector2(float(wp.x) + 0.5, float(wp.y) + 0.5)
		if pos.distance_to(target_p) <= 0.36:
			path.pop_front()
		else:
			# Return raw delta vector so caller aligns within 0.14 cells of cell center!
			return target_p - pos
	return Vector2.ZERO


# @GeneratedBy:AI
static func _bot_has_weapon(bot: Dictionary, wid: String) -> bool:
	var weapons: Dictionary = bot["weapons"]
	if not weapons.has(wid):
		return false
	var w: Dictionary = weapons[wid]
	return bool(w.get("active", false)) and int(w.get("ammo", 0)) > 0


# @GeneratedBy:AI
static func _find_blocking_fake_wall(world, mem: Dictionary, pos: Vector2) -> Dictionary:
	var path: Array = mem["path"]
	var check_n := mini(2, path.size())
	for i in range(check_n):
		var wp: Vector2i = path[i]
		var c: BoxMap.Cell = world.map.get_cell_i(wp.x, wp.y)
		if c != null and (c.collide & BoxMap.COLLIDE_OBJECT) != 0:
			var fw: Dictionary = c.contains_class("fake_wall")
			if not fw.is_empty():
				return fw
	return {}


# @GeneratedBy:AI
static func _is_cell_walkable(world, c: BoxMap.Cell) -> bool:
	if c == null or c == world.map.invalid_cell:
		return false
	if c.x <= 0 or c.y <= 0 or c.x >= world.map.grid_w - 1 or c.y >= world.map.grid_h - 1:
		return false
	return (c.collide & (BoxMap.COLLIDE_STATIC_IMPASSABLE | BoxMap.COLLIDE_OBJECT)) == 0


# @GeneratedBy:AI
static func _is_cell_navigable(world, c: BoxMap.Cell) -> bool:
	# Walkable cells PLUS destructible fake_walls (traversed with high cost so bots breach sealed doors when needed!)
	if c == null or c == world.map.invalid_cell:
		return false
	if c.x <= 0 or c.y <= 0 or c.x >= world.map.grid_w - 1 or c.y >= world.map.grid_h - 1:
		return false
	if (c.collide & BoxMap.COLLIDE_STATIC_IMPASSABLE) != 0:
		return false
	if (c.collide & BoxMap.COLLIDE_OBJECT) != 0:
		return not c.contains_class("fake_wall").is_empty()
	return true


# @GeneratedBy:AI
static func _build_crowded_cells(world, bot: Dictionary) -> Dictionary:
	var avoid: Dictionary = {}
	for pl in world.players:
		if int(pl["uid"]) == int(bot["uid"]) or (int(pl["flags"]) & world.FLAG_DEAD) != 0:
			continue
		var c: BoxMap.Cell = world.map.get_cell(float(pl["x"]), float(pl["y"]))
		avoid[Vector2i(c.x, c.y)] = 14.0
		for d in CARDINALS:
			var nk := Vector2i(c.x + d.x, c.y + d.y)
			if not avoid.has(nk):
				avoid[nk] = 4.0
	# Also add soft avoidance around nearby zombies/devils so pathfinding curves cleanly around mobs!
	var bpos := Vector2(float(bot["x"]), float(bot["y"]))
	for th in world.things:
		var cid: String = th["class_id"]
		if (cid == "zombie" or cid == "devil") and (int(th["flags"]) & world.FLAG_DEAD) == 0:
			var ep := Vector2(float(th["x"]), float(th["y"]))
			if bpos.distance_squared_to(ep) <= 64.0:
				var ec: BoxMap.Cell = world.map.get_cell(ep.x, ep.y)
				avoid[Vector2i(ec.x, ec.y)] = maxf(float(avoid.get(Vector2i(ec.x, ec.y), 0.0)), 12.0)
	return avoid


# @GeneratedBy:AI
static func _find_path_astar(world, start: Vector2i, goal: Vector2i, avoid_costs: Dictionary, max_expansions: int = 450, require_reach: bool = false) -> Array:
	if start == goal:
		return []
	var g_cell: BoxMap.Cell = world.map.get_cell_i(goal.x, goal.y)
	if not _is_cell_walkable(world, g_cell):
		return []

	var open: Array = [[0.0, start]]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start: 0.0}
	var closed: Dictionary = {}
	var expanded := 0
	var best_partial := start
	var best_partial_h := float(abs(goal.x - start.x) + abs(goal.y - start.y))

	while not open.is_empty() and expanded < max_expansions:
		# Pop lowest f-score node
		var best_i := 0
		var best_f: float = float(open[0][0])
		for i in range(1, open.size()):
			var fv: float = float(open[i][0])
			if fv < best_f:
				best_f = fv
				best_i = i
		var cur: Vector2i = open[best_i][1]
		open.remove_at(best_i)

		if closed.has(cur):
			continue
		closed[cur] = true
		expanded += 1

		var cur_h := float(abs(goal.x - cur.x) + abs(goal.y - cur.y))
		if cur_h < best_partial_h:
			best_partial_h = cur_h
			best_partial = cur

		if cur == goal:
			best_partial = goal
			break

		var cur_g: float = float(g_score[cur])
		for d in ALL_DIRS:
			var nx := cur.x + d.x
			var ny := cur.y + d.y
			var nk := Vector2i(nx, ny)
			if closed.has(nk):
				continue
			var nc: BoxMap.Cell = world.map.get_cell_i(nx, ny)
			if not _is_cell_navigable(world, nc):
				continue
			# Strict corner clearance: only take diagonals when completely clear of adjacent walls
			var step_cost := 1.0
			if (nc.collide & BoxMap.COLLIDE_OBJECT) != 0:
				step_cost = 18.0 # Prefer open doorways, but allow breaching fake_walls if sealed!
			if d.x != 0 and d.y != 0:
				var c1: BoxMap.Cell = world.map.get_cell_i(cur.x + d.x, cur.y)
				var c2: BoxMap.Cell = world.map.get_cell_i(cur.x, cur.y + d.y)
				if not _is_cell_walkable(world, c1) or not _is_cell_walkable(world, c2):
					continue
				if _count_open_neighbors(world, cur.x, cur.y) < 8 or _count_open_neighbors(world, nx, ny) < 8:
					continue
				step_cost += 0.414
			var penalty := float(avoid_costs.get(nk, 0.0))
			var ng := cur_g + step_cost + penalty
			if not g_score.has(nk) or ng < float(g_score[nk]):
				g_score[nk] = ng
				came_from[nk] = cur
				var h := Vector2(float(goal.x - nx), float(goal.y - ny)).length()
				open.append([ng + h, nk])

	# Reconstruct path to goal (or closest reachable partial node on giant maps)
	if require_reach and best_partial != goal and best_partial_h > 2.5:
		return []
	var out: Array = []
	var node := best_partial
	while node != start and came_from.has(node):
		out.append(node)
		node = came_from[node]
	out.reverse()
	return out


# @GeneratedBy:AI
static func _pick_random_open_cell(world, near_pos: Vector2, min_r: int, max_r: int) -> Vector2i:
	var gw: int = world.map.grid_w
	var gh: int = world.map.grid_h
	var best := Vector2i(clampi(int(near_pos.x), 2, gw - 3), clampi(int(near_pos.y), 2, gh - 3))
	var best_open := -1
	for _try in range(20):
		var ang := randf() * TAU
		var r := randf_range(float(min_r), float(max_r))
		var gx := clampi(int(round(near_pos.x + cos(ang) * r)), 2, gw - 3)
		var gy := clampi(int(round(near_pos.y + sin(ang) * r)), 2, gh - 3)
		var c: BoxMap.Cell = world.map.get_cell_i(gx, gy)
		if not _is_cell_walkable(world, c):
			continue
		var opn := _count_open_neighbors(world, gx, gy)
		if opn > best_open:
			best_open = opn
			best = Vector2i(gx, gy)
			if opn >= 7:
				return best
	return best


# @GeneratedBy:AI
static func _find_nearest_walkable_around(world, center: Vector2, pref_radius: int) -> Vector2i:
	var gw: int = world.map.grid_w
	var gh: int = world.map.grid_h
	var cx := clampi(int(floor(center.x)), 2, gw - 3)
	var cy := clampi(int(floor(center.y)), 2, gh - 3)
	var best := Vector2i(cx, cy)
	var best_sc := -1e9
	for k in range(12):
		var ang := float(k) * (TAU / 12.0)
		var gx := clampi(int(round(center.x + cos(ang) * float(pref_radius))), 2, gw - 3)
		var gy := clampi(int(round(center.y + sin(ang) * float(pref_radius))), 2, gh - 3)
		var c: BoxMap.Cell = world.map.get_cell_i(gx, gy)
		if not _is_cell_walkable(world, c):
			continue
		var sc := float(_count_open_neighbors(world, gx, gy)) + randf() * 0.5
		if sc > best_sc:
			best_sc = sc
			best = Vector2i(gx, gy)
	return best


# @GeneratedBy:AI
static func _count_open_neighbors(world, gx: int, gy: int) -> int:
	var cnt := 0
	for d in ALL_DIRS:
		var nc: BoxMap.Cell = world.map.get_cell_i(gx + d.x, gy + d.y)
		if _is_cell_walkable(world, nc):
			cnt += 1
	return cnt


# @GeneratedBy:AI
static func _has_clear_los(world, bot: Dictionary, from_p: Vector2, to_p: Vector2) -> bool:
	var hit: Dictionary = world.map.collide_line(int(bot["owner_id"]), from_p, to_p, 0.08, world.AFFECT_BULLET, true)
	if hit.is_empty():
		return true
	var poi: Vector2 = hit.get("poi", to_p)
	return from_p.distance_squared_to(poi) >= from_p.distance_squared_to(to_p) - 0.35


# @GeneratedBy:AI
static func _ally_in_line_of_fire(from_p: Vector2, to_p: Vector2, allies: Array, margin: float) -> bool:
	var seg := to_p - from_p
	var seg_len := seg.length()
	if seg_len < 0.1:
		return false
	var dir := seg / seg_len
	for al in allies:
		var ap := Vector2(float(al["x"]), float(al["y"]))
		var rel := ap - from_p
		var proj := rel.dot(dir)
		if proj > 0.2 and proj < seg_len + 0.6:
			if (rel - dir * proj).length() < margin:
				return true
	return false


# @GeneratedBy:AI
static func _vec_to_digital(v: Vector2) -> Vector2i:
	var mx := 0
	var my := 0
	if v.x > 0.34:
		mx = 1
	elif v.x < -0.34:
		mx = -1
	if v.y > 0.34:
		my = 1
	elif v.y < -0.34:
		my = -1
	return Vector2i(mx, my)
