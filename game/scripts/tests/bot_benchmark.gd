# @GeneratedBy:AI
extends Node

# Completely silent, headless AI benchmark & diagnostic harness.
# Runs multi-map real simulations (BIG BOXY, CASTLE, MAZEY, custom arena) and outputs
# quantitative telemetry (jitter, deadlocks, stuck %, fire Hz, explosion spam, kills, trajectories).

const OUT_JSON := "C:/Users/91513/.gemini/antigravity/brain/aa134ed6-a439-41ae-8edd-1ce9b30ffb71/scratch/bot_lab_report.json"


# @GeneratedBy:AI
func _ready() -> void:
	# Strictly mute everything so automated benchmarking never plays a single sound!
	SaveData.sound_active = false
	SaveData.music_active = false
	SoundManager.stop_all()

	print("=== SILENT BOT AI LAB BENCHMARK START ===")
	var scenarios := [
		{
			"name": "tdm_big_boxy",
			"mode": "DeathMatch",
			"room_idx": 8, # BIG BOXY (41x33)
			"ticks": 600,
			"dm_variant": 1, # TDM 2v2
			"dm_bots": 2,
			"dm_p2_bot": true,
			"dm_zombies": true,
			"coop_bots": 0,
			"all_bots": true,
		},
		{
			"name": "ffa_mazey",
			"mode": "DeathMatch",
			"room_idx": 2, # MAZEY (34x38) tight corridors!
			"ticks": 600,
			"dm_variant": 0, # FFA 4 bots
			"dm_bots": 2,
			"dm_p2_bot": true,
			"dm_zombies": false,
			"coop_bots": 0,
			"all_bots": true,
		},
		{
			"name": "coop_castle_4squad",
			"mode": "Coop",
			"room_idx": 7, # CASTLE (30x25)
			"ticks": 600,
			"dm_variant": 0,
			"dm_bots": 0,
			"dm_p2_bot": false,
			"dm_zombies": false,
			"coop_bots": 2, # 2 humans + 2 bots
			"all_bots": false,
		},
		{
			"name": "tdm_4castles_large",
			"mode": "DeathMatch",
			"room_idx": 15, # 4 CASTLES (58x50 giant tactical map!)
			"ticks": 600,
			"dm_variant": 1, # TDM 2v2
			"dm_bots": 2,
			"dm_p2_bot": true,
			"dm_zombies": true,
			"coop_bots": 0,
			"all_bots": true,
		},
	]

	var results: Array = []
	for sc in scenarios:
		results.append(_run_scenario(sc))

	# Dedicated Face-to-Face Anti-Deadlock Stress Test (2 enemy bots spawned 1.0 cell apart!)
	var stress_deadlocks := _run_face_to_face_stress_test()
	print("[stress_face_to_face] deadlocks=%d" % stress_deadlocks)

	# Difficulty Tier Comparison (BEGINNER vs INTERMEDIATE vs EXPERT on BIG BOXY TDM+Zombies)
	for d_tier in [0, 1, 2]:
		_run_difficulty_tier_probe(d_tier)

	var f := FileAccess.open(OUT_JSON, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"scenarios": results, "stress_deadlocks": stress_deadlocks}, "  "))
		f.close()
	print("=== SILENT BOT AI LAB REPORT WRITTEN ===")
	get_tree().quit(0)


# @GeneratedBy:AI
func _run_difficulty_tier_probe(d_tier: int) -> void:
	SaveData.difficulty = d_tier
	SaveData.dm_mode_variant = 1
	SaveData.dm_bot_count = 2
	SaveData.dm_p2_is_bot = true
	SaveData.dm_zombies_active = true
	var sim := WorldSim.new()
	sim.setup("DeathMatch", 8) # BIG BOXY
	for pl in sim.players:
		pl["is_bot"] = true
		pl["invincible"] = 0
		WorldSim.BotAIScript.init_bot_memory(pl)
	var peak_z := 0
	var shots := 0
	var seen_p: Dictionary = {}
	for _t in range(400):
		sim.step_tick()
		var zc := 0
		for th in sim.things:
			if th["class_id"] == "zombie":
				zc += 1
			elif (th["class_id"] == "bullet" or th["class_id"] == "railgun") and not seen_p.has(int(th["uid"])):
				seen_p[int(th["uid"])] = true
				shots += 1
		if zc > peak_z:
			peak_z = zc
	var b_spd: float = float(sim.players[1]["speed"])
	var z_spd_m: float = float(sim.upgrades.zombie_speed_mult)
	print("[diff_tier=%d %s] zombie_spd=%.2fx peak_zombies=%d bot_spd=%.3f total_shots=%d scores=%s" % [
		d_tier, str(sim.upgrades.diff_preset.get("name", "")), z_spd_m, peak_z, b_spd, shots, str(sim.arena_scores)
	])
	sim.dispose()


# @GeneratedBy:AI
func _run_face_to_face_stress_test() -> int:
	SaveData.dm_mode_variant = 0
	SaveData.dm_bot_count = 0
	SaveData.dm_p2_is_bot = true
	SaveData.dm_zombies_active = false
	var sim := WorldSim.new()
	sim.setup("DeathMatch", 0) # BOXY
	for pl in sim.players:
		pl["is_bot"] = true
		pl["invincible"] = 0
		WorldSim.BotAIScript.init_bot_memory(pl)
	# Force two enemy bots face-to-face only 1.0 cell apart!
	sim.players[0]["x"] = 10.5; sim.players[0]["y"] = 8.5
	sim.players[1]["x"] = 11.5; sim.players[1]["y"] = 8.5
	var close_ticks := 0
	var deadlocks := 0
	for _t in range(250):
		sim.step_tick()
		var p0: Dictionary = sim.players[0]
		var p1: Dictionary = sim.players[1]
		if (int(p0["flags"]) & WorldSim.FLAG_DEAD) == 0 and (int(p1["flags"]) & WorldSim.FLAG_DEAD) == 0:
			var d := Vector2(float(p0["x"]), float(p0["y"])).distance_to(Vector2(float(p1["x"]), float(p1["y"])))
			if d < 1.35:
				close_ticks += 1
				if close_ticks == 20:
					deadlocks += 1
			else:
				close_ticks = 0
	sim.dispose()
	return deadlocks


# @GeneratedBy:AI
func _run_scenario(sc: Dictionary) -> Dictionary:
	SaveData.coop_bot_count = int(sc["coop_bots"])
	SaveData.dm_mode_variant = int(sc["dm_variant"])
	SaveData.dm_bot_count = int(sc["dm_bots"])
	SaveData.dm_p2_is_bot = bool(sc["dm_p2_bot"])
	SaveData.dm_zombies_active = bool(sc["dm_zombies"])
	SaveData.difficulty = 1 # Intermediate (level 10, several weapons unlocked for coop)
	SaveData.game_amount = 3 # High target so match doesn't end prematurely

	var sim := WorldSim.new()
	sim.setup(str(sc["mode"]), int(sc["room_idx"]))

	# In arena benchmark scenarios, optionally let P1 also be AI-driven so all 4 fighters are measured!
	if bool(sc["all_bots"]):
		for pl in sim.players:
			if not bool(pl.get("is_bot", false)):
				pl["is_bot"] = true
				pl["bot_label"] = "BOT0"
				WorldSim.BotAIScript.init_bot_memory(pl)

	for pl in sim.players:
		pl["invincible"] = 0

	var total_ticks: int = int(sc["ticks"])
	var bot_stats: Dictionary = {}
	var pair_close_ticks: Dictionary = {}
	var deadlock_events: int = 0
	var total_explosions: int = 0
	var seen_explosions: Dictionary = {}
	var seen_projectiles: Dictionary = {}
	var fire_events_by_bot: Dictionary = {}

	for pl in sim.players:
		if not bool(pl.get("is_bot", false)):
			continue
		var uid: int = int(pl["uid"])
		bot_stats[uid] = {
			"uid": uid,
			"label": str(pl.get("bot_label", "BOT")),
			"team": int(pl.get("team_id", 0)),
			"active_ticks": 0,
			"jitter_ticks": 0,
			"stuck_ticks": 0,
			"total_dist": 0.0,
			"last_pos": Vector2(float(pl["x"]), float(pl["y"])),
			"last_dir": Vector2.ZERO,
			"pos_hist": [],
			"traj": [],
			"stuck_pts": [],
			"jitter_pts": [],
			"deaths": 0,
			"was_dead": false,
		}
		fire_events_by_bot[uid] = 0

	for t_i in range(total_ticks):
		sim.step_tick()

		# Count newly spawned explosions & trigger pulls per bot (max 1 trigger pull per tick per bot)
		var fired_this_tick: Dictionary = {}
		for th in sim.things:
			var tid: int = int(th["uid"])
			var cid: String = th["class_id"]
			if cid == "explosion" and not seen_explosions.has(tid):
				seen_explosions[tid] = true
				total_explosions += 1
			elif (cid == "bullet" or cid == "railgun" or cid == "rocket" or cid == "grenade") and not seen_projectiles.has(tid):
				seen_projectiles[tid] = true
				var oid: int = int(th.get("owner_id", 0))
				if fire_events_by_bot.has(oid) and not fired_this_tick.has(oid):
					fired_this_tick[oid] = true
					fire_events_by_bot[oid] = int(fire_events_by_bot[oid]) + 1

		# Track per-bot movement quality
		var alive_bots: Array = []
		for pl in sim.players:
			if not bool(pl.get("is_bot", false)):
				continue
			var uid: int = int(pl["uid"])
			var st: Dictionary = bot_stats[uid]
			var dead := (int(pl["flags"]) & WorldSim.FLAG_DEAD) != 0 or str(pl["state"]) == "RESPAWN"
			if dead:
				if not bool(st["was_dead"]):
					st["deaths"] = int(st["deaths"]) + 1
					st["was_dead"] = true
					st["traj"].append(null) # Break trajectory line cleanly on respawn
				continue
			if bool(st["was_dead"]):
				st["last_pos"] = Vector2(float(pl["x"]), float(pl["y"]))
			st["was_dead"] = false
			alive_bots.append(pl)
			st["active_ticks"] = int(st["active_ticks"]) + 1

			var pos := Vector2(float(pl["x"]), float(pl["y"]))
			var prev: Vector2 = st["last_pos"]
			var delta := pos - prev
			var step_d := delta.length()
			st["total_dist"] = float(st["total_dist"]) + step_d
			st["last_pos"] = pos

			# Sample trajectory every 4 ticks for clean visual plotting
			if (t_i % 4) == 0:
				st["traj"].append([snappedf(pos.x, 0.01), snappedf(pos.y, 0.01)])

			# Jitter metric: sharp >110 deg direction reversal between consecutive moving ticks
			if step_d > 0.05:
				var cur_dir := delta / step_d
				var prev_dir: Vector2 = st["last_dir"]
				if prev_dir.length_squared() > 0.5 and cur_dir.dot(prev_dir) < -0.35:
					st["jitter_ticks"] = int(st["jitter_ticks"]) + 1
					st["jitter_pts"].append([snappedf(pos.x, 0.01), snappedf(pos.y, 0.01)])
				st["last_dir"] = cur_dir

			# Stuck metric: displacement over last 15 ticks < 0.25 cells while wanting to move
			var hist: Array = st["pos_hist"]
			hist.append(pos)
			if hist.size() > 15:
				var old_p: Vector2 = hist.pop_front()
				var mem: Dictionary = pl.get("bot_mem", {})
				var wants_move := Vector2(mem.get("move_vec", Vector2.ZERO)).length_squared() > 0.1
				if wants_move and pos.distance_to(old_p) < 0.25:
					st["stuck_ticks"] = int(st["stuck_ticks"]) + 1
					if (t_i % 5) == 0:
						st["stuck_pts"].append([snappedf(pos.x, 0.01), snappedf(pos.y, 0.01)])

		# Pairwise Bot-Bot deadlock detection (< 1.35 cells apart for > 20 consecutive ticks)
		for i in range(alive_bots.size()):
			for j in range(i + 1, alive_bots.size()):
				var a: Dictionary = alive_bots[i]
				var b: Dictionary = alive_bots[j]
				var pk := "%d_%d" % [int(a["uid"]), int(b["uid"])]
				var dist := Vector2(float(a["x"]), float(a["y"])).distance_to(Vector2(float(b["x"]), float(b["y"])))
				if dist < 1.35:
					var cnt := int(pair_close_ticks.get(pk, 0)) + 1
					pair_close_ticks[pk] = cnt
					if cnt == 20:
						deadlock_events += 1
				else:
					pair_close_ticks[pk] = 0

	# Aggregate metrics
	var sum_active := 0
	var sum_jitter := 0
	var sum_stuck := 0
	var sum_dist := 0.0
	var sum_shots := 0
	var bot_summaries: Array = []
	for uid in bot_stats.keys():
		var st: Dictionary = bot_stats[uid]
		var act := maxi(1, int(st["active_ticks"]))
		var shots := int(fire_events_by_bot.get(uid, 0))
		sum_active += act
		sum_jitter += int(st["jitter_ticks"])
		sum_stuck += int(st["stuck_ticks"])
		sum_dist += float(st["total_dist"])
		sum_shots += shots
		bot_summaries.append({
			"label": st["label"],
			"team": st["team"],
			"active_ticks": act,
			"dist": snappedf(float(st["total_dist"]), 0.1),
			"jitter_pct": snappedf(100.0 * float(st["jitter_ticks"]) / float(act), 0.01),
			"stuck_pct": snappedf(100.0 * float(st["stuck_ticks"]) / float(act), 0.01),
			"fire_hz": snappedf(float(shots) / (float(act) / 25.0), 0.01),
			"deaths": st["deaths"],
			"traj": st["traj"],
			"stuck_pts": st["stuck_pts"],
			"jitter_pts": st["jitter_pts"],
		})

	var n_bots := maxi(1, bot_summaries.size())
	var duration_s := float(total_ticks) / 25.0
	var summary := {
		"name": sc["name"],
		"room_name": str(sim.room_data.get("name", "")),
		"grid_w": sim.map.grid_w,
		"grid_h": sim.map.grid_h,
		"floor_path": ProjectSettings.globalize_path(str(sim.room_data.get("floor", ""))),
		"avg_jitter_pct": snappedf(100.0 * float(sum_jitter) / float(maxi(1, sum_active)), 0.01),
		"avg_stuck_pct": snappedf(100.0 * float(sum_stuck) / float(maxi(1, sum_active)), 0.01),
		"deadlock_events": deadlock_events,
		"avg_dist": snappedf(sum_dist / float(n_bots), 0.1),
		"avg_fire_hz": snappedf(float(sum_shots) / (float(maxi(1, sum_active)) / 25.0), 0.01),
		"explosions_per_sec": snappedf(float(total_explosions) / duration_s, 0.01),
		"total_explosions": total_explosions,
		"coop_score": sim.total_score,
		"arena_scores": sim.arena_scores.duplicate(true),
		"bots": bot_summaries,
	}
	print("[%s | %s %dx%d] jitter=%.2f%% stuck=%.2f%% deadlocks=%d dist=%.1f fire=%.2fHz boom=%.2f/s score=%s" % [
		summary["name"], summary["room_name"], summary["grid_w"], summary["grid_h"],
		summary["avg_jitter_pct"], summary["avg_stuck_pct"], summary["deadlock_events"],
		summary["avg_dist"], summary["avg_fire_hz"], summary["explosions_per_sec"],
		str(summary["arena_scores"] if str(sc["mode"]) == "DeathMatch" else summary["coop_score"]),
	])
	sim.dispose()
	return summary
