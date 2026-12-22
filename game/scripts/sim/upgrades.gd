# @GeneratedBy:AI
class_name UpgradesSystem
extends RefCounted

const DifficultyCfg = preload("res://scripts/core/difficulty_config.gd")
const BASE_FPS: float = 25.0
const INFINITE_AMMO: int = 999999

# Exact 59 multiplier milestones from CUpgrades.as lines 416-473
const MULTIPLIER_UNLOCKS: Array = [
	[3, "pistol", "FastFire", true, "Pistol+: Fast Fire"],
	[5, "player", "NW_uzi", "uzi", "New Weapon: UZI (Key 2)"],
	[8, "pistol", "DoubleDamage", true, "Pistol+: Double Damage"],
	[10, "player", "NW_shotgun", "shotgun", "New Weapon: Shotgun (Key 3)"],
	[13, "uzi", "RapidFire", true, "UZI+: Rapid Fire"],
	[15, "player", "NW_barrel", "barrel", "New Weapon: Barrel (Key 4)"],
	[17, "uzi", "DoubleAmmo", true, "UZI+: Double Ammo"],
	[18, "shotgun", "FastFire", true, "Shotgun+: Fast Fire"],
	[20, "player", "NW_grenade", "grenade", "New Weapon: Grenade (Key 5)"],
	[21, "shotgun", "DoubleAmmo", true, "Shotgun+: Double Ammo"],
	[23, "uzi", "LongShot", true, "UZI+: Long Shot"],
	[26, "barrel_weapon", "DoubleAmmo", true, "Barrel+: Double Ammo"],
	[30, "player", "NW_fakewall", "fakewall", "New Weapon: Fake walls (Key 6)"],
	[31, "shotgun", "WideShot", true, "Shotgun+: Wide Shot"],
	[32, "barrel_obj", "BigBang", true, "Barrel+: Big Bang"],
	[33, "grenade", "ClusterExplode", true, "Grenade+: Cluster Explode"],
	[35, "shotgun", "LongShot", true, "Shotgun+: Long Shot"],
	[36, "barrel_weapon", "QuadAmmo", true, "Barrel+: Quad Ammo"],
	[37, "fakewall", "DoubleAmmo", true, "Fake Wall+: Double Ammo"],
	[39, "uzi", "QuadAmmo", true, "UZI+: Quad Ammo"],
	[40, "player", "NW_mine", "mine", "New Weapon: Claymore (Key 7)"],
	[41, "shotgun", "QuadAmmo", true, "Shotgun+: Quad Ammo"],
	[42, "grenade", "DoubleAmmo", true, "Grenade+: Double Ammo"],
	[43, "shotgun", "RapidFire", true, "Shotgun+: Rapid Fire"],
	[44, "barrel_obj", "BiggerBang", true, "Barrel+: Bigger Bang"],
	[45, "grenade", "BigBang", true, "Grenade+: Big Bang"],
	[47, "mine_obj", "ClusterExplode", true, "Claymore+: Cluster Explode"],
	[48, "uzi", "DoubleDamage", true, "UZI+: Double Damage"],
	[50, "player", "NW_rocket", "rocket", "New Weapon: Rocket (Key 8)"],
	[51, "shotgun", "WiderShot", true, "Shotgun+: Wider Shot"],
	[52, "grenade", "QuadAmmo", true, "Grenade+: Quad Ammo"],
	[53, "fakewall", "QuadAmmo", true, "Fake Wall+: Quad Ammo"],
	[54, "mine_weapon", "DoubleAmmo", true, "Claymore+: Double Ammo"],
	[55, "player", "NW_chargepack", "chargepack", "New Weapon: Chargepack (Key 9)"],
	[56, "shotgun", "DoubleDamage", true, "Shotgun+: Double Damage"],
	[57, "grenade", "BiggerBang", true, "Grenade+: Bigger Bang"],
	[58, "mine_obj", "BigBang", true, "Claymore+: Big Bang"],
	[59, "rocket", "FastFire", true, "Rocket+: Fast Fire"],
	[61, "uzi", "InfinateRange", true, "UZI+: Infinate Range"],
	[62, "mine_obj", "BiggerBang", true, "Claymore+: Bigger Bang"],
	[63, "chargepack_obj", "ClusterExplode", true, "Charge Pack+: Cluster Explode"],
	[64, "mine_weapon", "QuadAmmo", true, "Claymore+: Quad Ammo"],
	[66, "rocket", "DoubleAmmo", true, "Rocket+: Double Ammo"],
	[68, "chargepack_weapon", "DoubleAmmo", true, "Charge Pack+: Double Ammo"],
	[70, "player", "NW_railgun", "railgun", "New Weapon: Railgun (Key 0)"],
	[72, "rocket", "BigBang", true, "Rocket+: Big Bang"],
	[74, "chargepack_obj", "BigBang", true, "Charge Pack+: Big Bang"],
	[76, "chargepack_weapon", "QuadAmmo", true, "Charge Pack+: Quad Ammo"],
	[78, "railgun", "FastFire", true, "Railgun+: Fast Fire"],
	[80, "railgun", "DoubleAmmo", true, "Railgun+: Double Ammo"],
	[85, "rocket", "QuadAmmo", true, "Rocket+: Quad Ammo"],
	[90, "uzi", "QuadDamage", true, "UZI+: Quad Damage"],
	[95, "chargepack_obj", "BiggerBang", true, "Charge Pack+: Bigger Bang"],
	[100, "railgun", "RapidFire", true, "Railgun+: Rapid Fire"],
	[105, "rocket", "BiggerBang", true, "Rocket+: Bigger Bang"],
	[110, "railgun", "QuadAmmo", true, "Railgun+: Quad Ammo"],
	[120, "rocket", "RapidFire", true, "Rocket+: Rapid Fire"],
	[125, "railgun", "LongShot", true, "Railgun+: Long Shot"],
]

var world # WorldSim reference
var level_index: int = 1
var multiplier: int = 1
var multiplier_tick: float = 0.0
var multiplier_tick_total: float = 1.0
var multiple_kill: int = 0
var multiple_kill_tick: float = 100000.0
var multiple_kill_tick_total: float = 100000.0

var zombie_active: int = 0
var devil_active: int = 0
var player_count: int = 0
var total_player_count: int = 0
var squad_size: int = 1 # 1..4 in Single/Coop; scales zombie wave pacing smoothly when > 1
var diff_preset: Dictionary = {}

var level_zombie_spawn_rate: int = 25
var level_zombie_max: int = 10
var level_zombie_remaining: int = 10
var level_devil_spawn_rate: int = 250
var level_devil_max: int = 0
var level_devil_remaining: int = 0

var spawn_timer_zombie: int = 25
var spawn_timer_devil: int = 250
var zombie_speed_mult: float = 1.0
var devil_speed_mult: float = 1.0

# Upgrade flags per target key: { target_key: { prop: val, "_ver": int } }
var flags: Dictionary = {}
var _ver_counter: int = 1
var activated_milestones: Dictionary = {} # index in MULTIPLIER_UNLOCKS -> true
var _levels_table: Array = []


# @GeneratedBy:AI
func setup(t_world) -> void:
	world = t_world
	DifficultyCfg.reload_from_disk()
	diff_preset = DifficultyCfg.get_preset(SaveData.difficulty)
	flags.clear()
	activated_milestones.clear()
	_ver_counter = 1
	zombie_active = 0
	devil_active = 0
	player_count = 0
	total_player_count = 0
	_build_levels_table()
	set_level(1, true)
	set_multiplier(1, true)
	set_multiple_kill(0)


# @GeneratedBy:AI
func _build_levels_table() -> void:
	_levels_table.clear()
	var z_rate: float = BASE_FPS
	var z_count: float = 10.0
	var z_total: float = 10.0
	var d_rate: float = 10.0 * BASE_FPS
	var d_count: float = 0.0
	var d_total: float = 0.0
	for lv in range(1, 101):
		var spd := minf(1.0 + (float(lv) / 100.0) * 10.0, 5.0)
		var entry := {
			"z_rate": int(floor(z_rate)),
			"z_max": int(floor(z_count)),
			"z_total": int(floor(z_total)),
			"z_spd": spd,
			"d_rate": int(floor(d_rate)) if SaveData.devils_active else 999999,
			"d_max": int(floor(d_count)) if SaveData.devils_active else 0,
			"d_total": int(floor(d_total)) if SaveData.devils_active else 0,
			"d_spd": spd,
		}
		_levels_table.append(entry)
		z_rate = maxf(z_rate - 1.0, 1.0)
		z_count = minf(z_count + 5.0, 60.0)
		z_total += 5.0
		if SaveData.devils_active:
			d_count = minf(1.0 if lv == 1 else d_count + 0.3, 5.0)
			d_total = 1.0 if lv == 1 else d_total + 0.25
			d_rate = maxf(d_rate - 1.0, BASE_FPS)


# @GeneratedBy:AI
func apply_difficulty(diff: int, game_mode: String) -> void:
	diff_preset = DifficultyCfg.get_preset(diff)
	var target_lv := 1
	var target_mult := 1
	if game_mode == "DeathMatch":
		# Extended multi-bot Arena uses base un-upgraded weapons (no RapidFire/Cluster spam!)
		# Classic 2P 1v1 DeathMatch keeps authentic v1.0 x200 upgrades.
		if world != null and world.has_method("is_arena_extended") and world.is_arena_extended():
			target_mult = 1
		else:
			target_mult = 200
		# Apply difficulty zombie/devil speed scaling inside Arena too!
		zombie_speed_mult = float(diff_preset.get("zombie_speed_scale", 0.8))
		devil_speed_mult = float(diff_preset.get("devil_speed_scale", 0.82))
		spawn_timer_zombie = int(diff_preset.get("arena_zombie_spawn_ticks", 36))
		spawn_timer_devil = 220
	else:
		match diff:
			0: # BEGINNER: relaxed slow horde from Level 1
				target_lv = 1
				target_mult = 1
			1: # INTERMEDIATE: brisk weapons (UZI+Shotgun) with approachable Level 5 pace
				target_lv = 5
				target_mult = 10
			2: # EXPERT: retains high-intensity challenge
				target_lv = 15
				target_mult = 30
			3: # NIGHTMARE: hardcore relentless challenge
				target_lv = 30
				target_mult = 50
		set_level(1, true)
	for lv in range(2, target_lv + 1):
		set_level(lv, true)
	for m in range(2, target_mult + 1):
		set_multiplier(m, true)


# @GeneratedBy:AI
func set_level(lv: int, silent: bool = false) -> void:
	level_index = lv
	if diff_preset.is_empty():
		diff_preset = DifficultyCfg.get_preset(SaveData.difficulty)
	var tbl: Dictionary = _levels_table[mini(lv, 100) - 1]
	var extra := maxi(0, squad_size - 1)
	var cnt_scale := float(diff_preset.get("zombie_count_scale", 1.0))
	var spd_scale := float(diff_preset.get("zombie_speed_scale", 1.0))
	var spd_cap := float(diff_preset.get("zombie_speed_cap", 5.0))
	var d_spd_scale := float(diff_preset.get("devil_speed_scale", 1.0))

	var base_z_tot: float = float(tbl["z_total"]) * cnt_scale
	var base_z_max: float = float(tbl["z_max"]) * cnt_scale
	if extra == 0:
		level_zombie_spawn_rate = int(tbl["z_rate"])
		level_zombie_max = mini(65, int(round(base_z_max)))
		level_zombie_remaining = int(round(base_z_tot))
		level_devil_max = int(tbl["d_max"])
		level_devil_remaining = int(tbl["d_total"])
	else:
		# Smooth multi-player / bot squad scaling without overwhelming narrow corridors
		level_zombie_spawn_rate = maxi(1, int(round(float(tbl["z_rate"]) / (1.0 + 0.15 * float(extra)))))
		level_zombie_max = mini(65, int(round(base_z_max * (1.0 + 0.25 * float(extra)))))
		level_zombie_remaining = int(round(base_z_tot * (1.0 + 0.35 * float(extra))))
		var base_dmax: int = int(tbl["d_max"])
		var base_dtot: int = int(tbl["d_total"])
		level_devil_max = mini(6, base_dmax + (1 if extra >= 2 and base_dmax > 0 else 0))
		level_devil_remaining = base_dtot + (1 if extra >= 2 and base_dtot > 0 else 0)
	zombie_speed_mult = minf(float(tbl["z_spd"]) * spd_scale, spd_cap)
	level_devil_spawn_rate = int(tbl["d_rate"])
	devil_speed_mult = minf(float(tbl["d_spd"]) * d_spd_scale, spd_cap)

	zombie_active = 0
	devil_active = 0
	spawn_timer_zombie = level_zombie_spawn_rate
	spawn_timer_devil = level_devil_spawn_rate
	if not silent and world != null:
		var lbl := str(lv) if lv <= 100 else "%d (FOREVER)" % lv
		world.add_hud_message("-+-+-+- LEVEL %s -+-+-+-" % lbl, Color.WHITE)
		if world.has_method("revive_fallen_bots"):
			world.revive_fallen_bots()


# @GeneratedBy:AI
func get_ticks(idx: int) -> float:
	var clamped := mini(idx, 100)
	var inv := 100.0 - float(clamped - 1)
	return pow(inv, 2.5) / 100000.0 * (BASE_FPS * 3.0 - 3.0) + 3.0


# @GeneratedBy:AI
func set_multiple_kill(val: int) -> void:
	multiple_kill = maxi(0, val)
	if multiple_kill > 0:
		multiple_kill_tick = get_ticks(multiple_kill) / 6.0
		multiple_kill_tick_total = multiple_kill_tick
	else:
		multiple_kill_tick = 100000.0
		multiple_kill_tick_total = 100000.0


# @GeneratedBy:AI
func set_multiplier(val: int, silent: bool = false) -> void:
	multiplier = clampi(val, 1, 999)
	multiplier_tick = get_ticks(multiplier)
	multiplier_tick_total = multiplier_tick
	if val > 1:
		for i in range(MULTIPLIER_UNLOCKS.size()):
			var entry: Array = MULTIPLIER_UNLOCKS[i]
			if int(entry[0]) == multiplier and not activated_milestones.has(i):
				activated_milestones[i] = true
				_apply_upgrade_entry(entry, silent)


# @GeneratedBy:AI
func _apply_upgrade_entry(entry: Array, silent: bool) -> void:
	var target: String = entry[1]
	var prop: String = entry[2]
	var val = entry[3]
	var title: String = entry[4]
	if not flags.has(target):
		flags[target] = {}
	flags[target][prop] = val
	_ver_counter += 1
	flags[target]["_ver"] = _ver_counter
	if typeof(val) == TYPE_STRING and world != null:
		world.grant_weapon_to_all_players(val)
	if not silent and world != null:
		world.add_hud_message(title, Color(0.0, 1.0, 0.0))


# @GeneratedBy:AI
func log_enemy_kill(is_devil: bool) -> void:
	if is_devil:
		devil_active = maxi(0, devil_active - 1)
		level_devil_remaining = maxi(0, level_devil_remaining - 1)
		if level_devil_remaining < level_devil_max:
			level_devil_max = level_devil_remaining
	else:
		zombie_active = maxi(0, zombie_active - 1)
		level_zombie_remaining = maxi(0, level_zombie_remaining - 1)
		if level_zombie_remaining < level_zombie_max:
			level_zombie_max = level_zombie_remaining
	set_multiple_kill(multiple_kill + 1)
	set_multiplier(multiplier + 1)


# @GeneratedBy:AI
func get_multiplier_ratio() -> float:
	if multiplier <= 1 or multiplier_tick_total <= 0.0:
		return 0.0
	return clampf(multiplier_tick / multiplier_tick_total, 0.0, 1.0)


# @GeneratedBy:AI
func process_tick(game_mode: String, active_zombies: int, active_devils: int) -> void:
	if game_mode == "DeathMatch":
		if SaveData.dm_zombies_active and world != null:
			var az_max := int(diff_preset.get("arena_zombie_max", 22))
			var az_rate := int(diff_preset.get("arena_zombie_spawn_ticks", 36))
			var ad_max := int(diff_preset.get("arena_devil_max", 2))
			if active_zombies < az_max:
				spawn_timer_zombie -= 1
				if spawn_timer_zombie <= 0:
					if world.spawn_zombie():
						spawn_timer_zombie = az_rate
			if SaveData.devils_active and active_devils < ad_max:
				spawn_timer_devil -= 1
				if spawn_timer_devil <= 0:
					if world.spawn_devil():
						spawn_timer_devil = 220
		return
	var no_enemies := (active_zombies == 0 and active_devils == 0)
	if level_zombie_max <= 0 and level_devil_max <= 0 and no_enemies:
		set_level(level_index + 1, false)
		SoundManager.play_sfx("click")
	else:
		var cap := 65 if SaveData.high_detail else 45
		if zombie_active < mini(level_zombie_max, cap):
			spawn_timer_zombie -= 1
			if spawn_timer_zombie <= 0:
				if world.spawn_zombie():
					spawn_timer_zombie = level_zombie_spawn_rate
		if devil_active < level_devil_max:
			spawn_timer_devil -= 1 if level_zombie_max != 0 else 10
			if spawn_timer_devil <= 0:
				if world.spawn_devil():
					spawn_timer_devil = level_devil_spawn_rate

	multiple_kill_tick -= 1.0
	if multiple_kill_tick < 0.0:
		set_multiple_kill(0)
	multiplier_tick -= 1.0
	if multiplier_tick < 0.0:
		set_multiplier(multiplier - 1)


# @GeneratedBy:AI
func get_weapon_upgrade_flags(weapon_id: String) -> Dictionary:
	# Barrel, Mine, ChargePack have separate weapon vs object upgrade keys in original CUpgrades
	match weapon_id:
		"barrel":
			return flags.get("barrel_weapon", {})
		"mine":
			return flags.get("mine_weapon", {})
		"chargepack":
			return flags.get("chargepack_weapon", {})
		_:
			return flags.get(weapon_id, {})


# @GeneratedBy:AI
func get_object_upgrade_flags(obj_key: String) -> Dictionary:
	return flags.get(obj_key, {})


# @GeneratedBy:AI
func apply_weapon_upgrades(w: Dictionary) -> void:
	var u: Dictionary = get_weapon_upgrade_flags(w["id"])
	var ver: int = int(u.get("_ver", 0))
	if ver == int(w.get("upg_ver", -1)):
		return
	w["upg_ver"] = ver
	var base: Dictionary = w["base"]
	if u.get("FatalDamage", false):
		w["damage"] = float(base["damage"]) * 10.0
	elif u.get("QuadDamage", false):
		w["damage"] = float(base["damage"]) * 4.0
	elif u.get("DoubleDamage", false):
		w["damage"] = float(base["damage"]) * 2.0
	else:
		w["damage"] = float(base["damage"])

	if u.get("RapidFire", false):
		w["fire_rate"] = maxi(2, int(round(float(base["fire_rate"]) / 4.0)))
		w["fire_cd"] = 0
		w["auto"] = true
	elif u.get("FastFire", false):
		w["fire_rate"] = int(base["fire_rate"])
		w["auto"] = true
	else:
		w["fire_rate"] = int(base["fire_rate"])
		w["auto"] = bool(base["auto"])

	w["bigger_bang"] = 2 if u.get("BiggerBang", false) else (1 if u.get("BigBang", false) else 0)
	w["cluster"] = 1 if u.get("ClusterExplode", false) else 0
	w["wide_shot"] = 2 if u.get("WiderShot", false) else (1 if u.get("WideShot", false) else 0)

	var base_ammo: int = int(base["total_ammo"])
	if base_ammo == INFINITE_AMMO or u.get("InfinateAmmo", false):
		w["total_ammo"] = INFINITE_AMMO
		w["ammo"] = INFINITE_AMMO
	elif u.get("QuadAmmo", false):
		w["total_ammo"] = base_ammo * 4
		w["ammo"] = base_ammo * 4
	elif u.get("DoubleAmmo", false):
		w["total_ammo"] = base_ammo * 2
		w["ammo"] = base_ammo * 2
	else:
		w["total_ammo"] = base_ammo
		if not w.has("ammo"):
			w["ammo"] = base_ammo

	if u.get("InfinateRange", false):
		w["range"] = 100.0
	elif u.get("LongShot", false):
		w["range"] = float(base["range"]) * 1.5
	else:
		w["range"] = float(base["range"])
