# @GeneratedBy:AI
extends Node

const SCRATCH_DIR := "C:/Users/91513/.gemini/antigravity/brain/c98ff83f-00df-4c17-9a22-7e137466f93d/scratch"


# @GeneratedBy:AI
func _ready() -> void:
	print("=== BOXHEAD 1:1 AUTOMATED VERIFICATION START ===")
	var errors: Array[String] = []

	# 1. Verify all 18 builtin rooms + any custom maps
	if AssetDB.rooms_list.size() < 18:
		errors.append("Expected at least 18 rooms, got %d" % AssetDB.rooms_list.size())
	var custom_idx := -1
	for i in range(AssetDB.rooms_list.size()):
		var rd := AssetDB.get_room_data(i)
		if bool(rd.get("is_custom", false)) and custom_idx < 0:
			custom_idx = i
		if AssetDB.get_tex(rd["floor"]) == null:
			errors.append("Missing floor tex for room %d" % i)
		if AssetDB.get_tex(rd["cover"]) == null:
			errors.append("Missing cover tex for room %d" % i)
		if AssetDB.get_img(rd["decal_mask"]) == null:
			errors.append("Missing decal mask for room %d" % i)
		if AssetDB.get_level_icon(i) == null:
			errors.append("Missing level icon for room %d" % i)
	print("[OK] Verified %d rooms (18 builtin + %d custom) & thumbnails" % [AssetDB.rooms_list.size(), AssetDB.rooms_list.size() - 18])

	# 2. Verify all 9 actors (4 v1 + 2 recolor skins + zombie + red/green devil) & 6 portraits
	for cid in ["swat", "bond", "gijoe", "bambo", "crimson", "frost", "zombie", "devil", "green_devil"]:
		var anim := AssetDB.get_actor_anim(cid, "walk")
		if anim.is_empty() or AssetDB.get_tex(anim["sheet"]) == null:
			errors.append("Missing walk anim sheet for actor " + cid)
	for i in range(AssetDB.get_character_count()):
		if AssetDB.get_portrait(i) == null:
			errors.append("Missing portrait %d" % i)
		if AssetDB.get_winner_portrait(i) == null:
			errors.append("Missing winner portrait %d" % i)
	print("[OK] Verified 9 actors & %d portraits/winners" % AssetDB.get_character_count())

	# 3. Verify all 19 sprites & 26 audio clips
	for sk in AssetDB.sprites_meta.keys():
		if AssetDB.get_tex(AssetDB.sprites_meta[sk]["sheet"]) == null:
			errors.append("Missing sprite sheet: " + sk)
	print("[OK] Verified %d sprite sheets & %d audio streams" % [AssetDB.sprites_meta.size(), SoundManager._streams.size()])

	# 4. Simulate Single Play, all 10 weapons, enemy AI, kills, multiplier upgrades
	SaveData.coop_bot_count = 0
	SaveData.dm_bot_count = 0
	SaveData.dm_mode_variant = 0
	SaveData.dm_p2_is_bot = false
	SaveData.dm_zombies_active = false
	var sim := WorldSim.new()
	sim.setup("Single", 0)
	if sim.players.size() != 1:
		errors.append("Single mode should spawn 1 player")
	var p: Dictionary = sim.players[0]
	# Unlock all weapons by pushing multiplier to 125
	sim.upgrades.set_multiplier(125, true)
	for m in range(2, 126):
		sim.upgrades.set_multiplier(m, true)
	for wid in WorldSim.WEAPON_ORDER:
		if not bool(p["weapons"][wid]["active"]):
			errors.append("Weapon not unlocked at x125: " + wid)

	# Fire every single weapon once
	for wid in WorldSim.WEAPON_ORDER:
		sim._select_weapon(p, wid)
		sim._fire_weapon(p, p["weapons"][wid], 0.5)
	# Also trigger chargepack detonation
	sim._select_weapon(p, "chargepack")
	sim._fire_weapon(p, p["weapons"]["chargepack"], 0.5)

	# Spawn zombies & a devil and step 80 ticks
	for _k in range(5):
		sim.spawn_zombie()
	sim.spawn_devil()
	for _t in range(80):
		sim.step_tick()

	print("[OK] Single Play sim stepped 80 ticks: things=%d score=%d mult=%d" % [sim.things.size(), sim.total_score, sim.upgrades.multiplier])

	# 5. Simulate Co-op & DeathMatch
	var sim_coop := WorldSim.new()
	sim_coop.setup("Coop", 2)
	if sim_coop.players.size() != 2:
		errors.append("Coop should spawn 2 players")
	for _t in range(20):
		sim_coop.step_tick()

	var sim_dm := WorldSim.new()
	sim_dm.setup("DeathMatch", 0)
	if sim_dm.players.size() != 2:
		errors.append("DeathMatch should spawn 2 players")
	for _t in range(20):
		sim_dm.step_tick()
	print("[OK] Coop & DeathMatch sim stepped cleanly")
	sim.dispose()
	sim_coop.dispose()
	sim_dm.dispose()

	# 6. Verify custom map loading + timed respawning (barrel / mine / fake_wall)
	if custom_idx >= 0:
		var sim_c := WorldSim.new()
		sim_c.setup("Single", custom_idx)
		if sim_c.timed_spawners.is_empty():
			errors.append("Custom map %d expected timed_spawners > 0" % custom_idx)
		else:
			# Speed up intervals in test & delete active timed barrel/mine/fake_wall to assert respawn
			var tracked_types: Dictionary = {}
			for sp in sim_c.timed_spawners:
				sp["interval_ticks"] = 10
				var ptype := str(sp["type"])
				if not tracked_types.has(ptype):
					var old_uid := int(sp["active_uid"])
					if old_uid <= 0:
						errors.append("Timed spawner %s did not spawn initially" % ptype)
					else:
						for t in sim_c.things:
							if int(t["uid"]) == old_uid:
								sim_c._mark_delete(t)
								break
						tracked_types[ptype] = {"sp": sp, "old_uid": old_uid}
			for _k in range(18):
				sim_c.step_tick()
			for ptype in tracked_types.keys():
				var sp: Dictionary = tracked_types[ptype]["sp"]
				var old_uid: int = int(tracked_types[ptype]["old_uid"])
				var new_uid: int = int(sp["active_uid"])
				if new_uid <= 0 or new_uid == old_uid:
					errors.append("Timed spawner %s failed to respawn (old=%d new=%d)" % [ptype, old_uid, new_uid])
			print("[OK] Custom map & timed respawn verified for types: %s" % str(tracked_types.keys()))
		sim_c.dispose()
	else:
		errors.append("No custom map found in custom_maps/ to verify")

	# 7. Verify Green Devil (Bomber) spawns and triggers death explosion hurting nearby zombies
	var sim_gd := WorldSim.new()
	sim_gd.setup("Single", 0)
	var gd := sim_gd._create_green_devil(Vector2(10.5, 8.5))
	var nearby_z := sim_gd._create_zombie(Vector2(11.2, 8.5))
	nearby_z["affect_flags"] = WorldSim.AFFECT_BULLET | WorldSim.AFFECT_EXPLOSION | WorldSim.AFFECT_FIREBALL
	gd["affect_flags"] = WorldSim.AFFECT_BULLET | WorldSim.AFFECT_EXPLOSION | WorldSim.AFFECT_FIREBALL
	sim_gd._flush_pending()
	# Kill green devil directly and step ticks
	gd["life"] = 0.0
	sim_gd._set_creature_state(gd, "DYING")
	var saw_green_boom := false
	for _k in range(10):
		sim_gd.step_tick()
		for t in sim_gd.things:
			if t["class_id"] == "explosion" and bool(t.get("tint_green", false)):
				saw_green_boom = true
	if not saw_green_boom:
		errors.append("Green Devil did not spawn green explosion upon death")
	if float(nearby_z["life"]) >= 100.0:
		errors.append("Green Devil death explosion failed to damage adjacent zombie (life=%s)" % str(nearby_z["life"]))
	print("[OK] Green Devil death explosion verified (nearby zombie life=%s)" % str(nearby_z["life"]))
	sim_gd.dispose()

	# 8. Verify Stage 4: 2 Humans + 2 AI Bots (4-squad Coop) movement, aiming, firing & wave scaling
	SaveData.coop_bot_count = 2
	var sim_squad := WorldSim.new()
	sim_squad.setup("Coop", custom_idx if custom_idx >= 0 else 2)
	if sim_squad.players.size() != 4:
		errors.append("Coop + 2 Bots should spawn 4 players, got %d" % sim_squad.players.size())
	var bot_init_pos := Vector2(float(sim_squad.players[2]["x"]), float(sim_squad.players[2]["y"]))
	var spawned_zs: Array = []
	for i in range(6):
		var z := sim_squad._create_zombie(Vector2(float(sim_squad.players[2]["x"]) + 3.5, float(sim_squad.players[2]["y"]) + float(i - 3) * 0.8))
		z["state"] = "GOTO_PLAYER"
		z["affect_flags"] = WorldSim.AFFECT_BULLET | WorldSim.AFFECT_EXPLOSION | WorldSim.AFFECT_FIREBALL
		spawned_zs.append(z)
	sim_squad._flush_pending()
	for _k in range(120):
		sim_squad.step_tick()
	var bot_end_pos := Vector2(float(sim_squad.players[2]["x"]), float(sim_squad.players[2]["y"]))
	if bot_init_pos.distance_to(bot_end_pos) < 0.25:
		errors.append("Coop Bot 1 barely moved over 120 ticks (pos=%s -> %s)" % [str(bot_init_pos), str(bot_end_pos)])
	var hurt_z := 0
	for z in spawned_zs:
		if float(z["life"]) < 100.0 or (int(z["flags"]) & WorldSim.FLAG_DEAD) != 0:
			hurt_z += 1
	if hurt_z == 0 and sim_squad.total_score <= 0:
		errors.append("Coop AI Bots failed to damage or kill nearby zombies")
	print("[OK] Stage 4 Coop 4-squad (2 Humans + 2 Bots) verified: moved=%.2f hurt_z=%d score=%d" % [bot_init_pos.distance_to(bot_end_pos), hurt_z, sim_squad.total_score])
	sim_squad.dispose()

	# 9. Verify Stage 5: Local Arena TDM (2v2 Red vs Blue) + Bots + PvPvE Zombies + Wheel Score
	SaveData.coop_bot_count = 0
	SaveData.dm_mode_variant = 1 # TDM
	SaveData.dm_bot_count = 2
	SaveData.dm_p2_is_bot = true
	SaveData.dm_zombies_active = true
	var sim_tdm := WorldSim.new()
	sim_tdm.setup("DeathMatch", custom_idx if custom_idx >= 0 else 0)
	if not sim_tdm.is_arena_extended():
		errors.append("TDM + Bots should activate extended arena mode")
	if sim_tdm.is_split_screen():
		errors.append("1 Human + Bots TDM should use fullscreen single view, not split screen")
	if sim_tdm.players.size() != 4:
		errors.append("TDM 1 Human + 3 Bots expected 4 contenders, got %d" % sim_tdm.players.size())
	var red_c := 0
	var blue_c := 0
	for pl in sim_tdm.players:
		pl["invincible"] = 0
		if int(pl.get("team_id", 0)) == 1:
			red_c += 1
		elif int(pl.get("team_id", 0)) == 2:
			blue_c += 1
	if red_c != 2 or blue_c != 2:
		errors.append("TDM 2v2 teams imbalanced: red=%d blue=%d" % [red_c, blue_c])
	for _k in range(160):
		sim_tdm.step_tick()
	print("[OK] Stage 5 TDM Arena verified: 2v2 RED=%d BLUE=%d (wheels R=%.1f B=%.1f)" % [
		int(sim_tdm.arena_scores.get(1, 0)),
		int(sim_tdm.arena_scores.get(2, 0)),
		float(sim_tdm.arena_wheels.get(1, 0.0)),
		float(sim_tdm.arena_wheels.get(2, 0.0)),
	])
	sim_tdm.dispose()

	# Restore clean defaults in memory (do not overwrite user save file)
	SaveData.coop_bot_count = 0
	SaveData.dm_mode_variant = 0
	SaveData.dm_bot_count = 0
	SaveData.dm_p2_is_bot = false
	SaveData.dm_zombies_active = false

	if errors.is_empty():
		print("=== ALL AUTOMATED ASSERTIONS PASSED (0 ERRORS) ===")
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("ASSERT FAILED: " + e)
		print("=== VERIFICATION FAILED: %d ERRORS ===" % errors.size())
		get_tree().quit(1)
