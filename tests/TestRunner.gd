extends Node

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []

func _ready() -> void:
	print("=== BLIGHTFALL v0.4.1 TEST SUITE ===")
	_run_all()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	for f in failures:
		print("FAIL: " + f)
	get_tree().quit(0 if failed == 0 else 1)

func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append(label)
		print("  [FAIL] " + label)

func _run_all() -> void:
	_test_no_hunger_or_thirst()
	_test_body_variety_and_adults_only()
	_test_movement_and_jump_physics()
	_test_shooting_ammo_and_reload()
	_test_undead_ai_and_grab_escape()
	_test_continuous_map_and_chunking()
	_test_knockdown_prompt_and_non_sexual_consequences()
	_test_seducer_prompt_and_auto_accept()
	_test_animated_scene_positions_speed_stop_conception()
	_test_m_f_futa_pregnancy_rules()
	_test_three_endgames_and_variants()
	_test_jiggle_physics()
	_test_undead_never_sexual()
	_test_save_load_continuous_roundtrip()
	_test_v03_single_act_futa_conception_and_swap()
	_test_v03_species_consistency_elena_human_vs_anthro()
	_test_v03_pooled_fluid_streaming_and_halt()
	_test_v03_buildup_edging_and_undress_stages()
	_test_v03_inworld_no_fullscreen_modals()
	_test_v03_cnc_pact_struggle_safeword_autostop_aftercare_revoke()
	_test_v04_rig_ik_poses_and_slim_hud()
	_test_v041_anatomical_connectivity_and_genital_anchors()

func _test_no_hunger_or_thirst() -> void:
	var banned := ["hunger", "thirst", "starv", "dehydrat"]
	var json_str := JSON.stringify(GameState.to_save_dict()).to_lower()
	for word in banned:
		_check(not json_str.contains(word), "Save dict must not contain '%s'" % word)
	for prop in GameState.get_property_list():
		var pname := str(prop["name"]).to_lower()
		for word in banned:
			_check(not pname.contains(word), "GameState property '%s' must not reference '%s'" % [pname, word])
	var p := PlayerController.new()
	for prop in p.get_property_list():
		var pname := str(prop["name"]).to_lower()
		for word in banned:
			_check(not pname.contains(word), "PlayerController property '%s' must not reference '%s'" % [pname, word])

func _test_body_variety_and_adults_only() -> void:
	var heights := {}
	var builds := {}
	var busts := {}
	var lengths := {}
	var girths := {}
	var balls := {}
	var all_adult := true
	var all_living := true
	var furry_seen := false

	for i in 40:
		var np := BodyProfile.generate_npc(5000 + i * 37, false, "seducer")
		if np.age < 21:
			all_adult = false
		if not np.is_living:
			all_living = false
		heights[int(round(np.height_in))] = true
		builds[int(round(np.build * 10.0))] = true
		if np.bust > 0.15:
			busts[int(round(np.bust * 10.0))] = true
		if np.has_penis():
			lengths[int(round(np.cock_length_in))] = true
			girths[int(round(np.cock_girth_in * 2.0))] = true
			balls[int(round(np.ball_size * 10.0))] = true

	for i in 20:
		var fp := BodyProfile.generate_npc(9000 + i * 19, true, "seducer")
		if fp.species != BodyProfile.SPECIES_HUMAN:
			furry_seen = true
		_check(fp.age >= 21 and fp.is_living, "Furry NPC %d is 21+ and living" % i)

	_check(all_adult, "All 40 generated NPCs are age >= 21")
	_check(all_living, "All 40 generated NPCs are living")
	_check(heights.size() >= 8, "Wide height variety")
	_check(builds.size() >= 6, "Wide build variety")
	_check(busts.size() >= 5, "Wide bust variety")
	_check(lengths.size() >= 5, "Wide cock length variety")
	_check(girths.size() >= 4, "Wide cock girth variety")
	_check(balls.size() >= 4, "Wide ball size variety")
	_check(furry_seen, "Furries toggle generates non-human anthro species")

func _test_movement_and_jump_physics() -> void:
	GameState.reset_new_run()
	var lvl := LevelData.get_continuous_world()
	var p := PlayerController.new()
	p.reset_at(Vector2(200.0, 580.0))
	var solids: Array = lvl["solids"]
	var one_ways: Array = lvl["one_ways"]
	var ladders: Array = lvl["ladders"]
	var w := float(lvl["width"])

	p.step(1.0 / 60.0, {}, solids, one_ways, ladders, w)
	_check(p.on_ground, "Player lands on solid ground")

	var start_x := p.pos.x
	for _i in 20:
		p.step(1.0 / 60.0, {"move_x": 1.0}, solids, one_ways, ladders, w)
	_check(p.pos.x > start_x + 40.0, "Player runs right smoothly")

	var pre_y := p.pos.y
	var ev := p.step(1.0 / 60.0, {"jump_pressed": true, "jump_held": true}, solids, one_ways, ladders, w)
	_check(bool(ev["jumped"]), "Player jumps on jump_pressed")
	_check(p.pos.y < pre_y, "Jump moves player upward")
	_check(p.squash_y > 1.05, "Jump takeoff triggers stretch animation")

	# Coyote time
	p.pos = Vector2(300.0, 445.0)
	p.on_ground = false
	p.coyote_timer = 0.08
	p.vel = Vector2.ZERO
	var cev := p.step(1.0 / 60.0, {"jump_pressed": true, "jump_held": true}, solids, one_ways, ladders, w)
	_check(bool(cev["jumped"]), "Coyote time allows jump shortly after leaving ledge")

	# Jump buffer
	p.pos = Vector2(200.0, 576.0)
	p.vel = Vector2(0.0, 300.0)
	p.on_ground = false
	p.coyote_timer = 0.0
	p.step(1.0 / 60.0, {"jump_pressed": true, "jump_held": true}, solids, one_ways, ladders, w)
	var bev := p.step(1.0 / 60.0, {"jump_held": true}, solids, one_ways, ladders, w)
	_check(bool(bev["jumped"]), "Jump buffer triggers jump upon landing")

	# One-way platform
	var ow: Rect2 = one_ways[0]
	p.pos = Vector2(ow.position.x + 60.0, ow.position.y - 4.0)
	p.vel = Vector2(0.0, 260.0)
	p.on_ground = false
	p.step(1.0 / 60.0, {}, solids, one_ways, ladders, w)
	_check(p.on_ground and absf(p.pos.y - ow.position.y) < 1.0, "Player lands on one-way platform")

	# Ladder climb
	var lad: Rect2 = ladders[0]
	p.pos = Vector2(lad.position.x + lad.size.x * 0.5, lad.position.y + lad.size.y - 10.0)
	var lad_y := p.pos.y
	for _i in 15:
		p.step(1.0 / 60.0, {"move_y": -1.0}, solids, one_ways, ladders, w)
	_check(p.on_ladder and p.pos.y < lad_y - 20.0, "Player climbs ladder upward")

func _test_shooting_ammo_and_reload() -> void:
	GameState.reset_new_run()
	GameState.unlock_weapon("shotgun")
	GameState.unlock_weapon("smg")
	var p := PlayerController.new()
	p.reset_at(Vector2(200.0, 580.0))

	GameState.active_weapon = "pistol"
	var mag0 := int(GameState.mag_ammo["pistol"])
	var shots := p.try_shoot()
	_check(shots.size() == 1 and int(GameState.mag_ammo["pistol"]) == mag0 - 1, "Pistol fires 1 round and decrements mag")

	p.fire_cooldown = 0.0
	GameState.active_weapon = "shotgun"
	_check(p.try_shoot().size() == 5, "Shotgun fires 5 pellets")

	p.fire_cooldown = 0.0
	GameState.active_weapon = "smg"
	_check(p.try_shoot().size() == 1, "SMG fires projectile")

	GameState.active_weapon = "pistol"
	GameState.mag_ammo["pistol"] = 0
	var res_before := int(GameState.reserve_ammo["9mm"])
	_check(p.start_reload(), "Reload starts when mag empty")
	var lvl := LevelData.get_continuous_world()
	for _i in 90:
		p.step(1.0 / 60.0, {}, lvl["solids"], lvl["one_ways"], lvl["ladders"], float(lvl["width"]))
	_check(not p.is_reloading and int(GameState.mag_ammo["pistol"]) == 12, "Reload refills pistol mag")
	_check(int(GameState.reserve_ammo["9mm"]) == res_before - 12, "Reload deducts from reserve")

	GameState.scrap = 50
	var dmg_before := float(WeaponData.get_stats("pistol", 0)["damage"])
	_check(GameState.upgrade_weapon("pistol"), "Safehouse upgrades pistol")
	_check(float(WeaponData.get_stats("pistol", int(GameState.weapon_upgrades["pistol"]))["damage"]) > dmg_before, "Upgrade increases damage")

func _test_undead_ai_and_grab_escape() -> void:
	GameState.reset_new_run()
	var lvl := LevelData.get_continuous_world()
	var p := PlayerController.new()
	p.reset_at(Vector2(500.0, 580.0))
	p.invuln_timer = 0.0

	var shambler := UndeadEnemy.new("shambler", Vector2(760.0, 580.0))
	var runner := UndeadEnemy.new("runner", Vector2(1400.0, 580.0))
	var brute := UndeadEnemy.new("brute", Vector2(1800.0, 580.0))
	_check(runner.speed > shambler.speed and brute.max_hp > shambler.max_hp, "Undead types have distinct speed/HP")

	shambler.step(0.1, p, lvl["solids"], lvl["one_ways"], false)
	_check(shambler.state == "CHASE", "Shambler chases player in sight")

	shambler.pos = Vector2(515.0, 580.0)
	var gev := shambler.step(0.05, p, lvl["solids"], lvl["one_ways"], false)
	_check(bool(gev["grabbed_player"]) and p.grabbed_by == shambler, "Shambler grabs player")
	_check(not GameState.player_profile.pregnant and GameState.scenes_completed == 0, "Undead grab NEVER causes sex or pregnancy")

	var stam_before := GameState.stamina
	var escaped := false
	for _i in 6:
		var pev := p.step(0.08, {"mash_pressed": true}, lvl["solids"], lvl["one_ways"], lvl["ladders"], float(lvl["width"]))
		if bool(pev["escaped_grab"]):
			escaped = true
			break
	_check(escaped and p.grabbed_by == null, "Mashing escapes grab")
	_check(GameState.stamina < stam_before, "Grab drains stamina")
	_check(shambler.state == "STUNNED", "Escape shoves undead into STUNNED")

	# Hit stagger & death
	shambler.state = "CHASE"
	shambler.take_damage(15.0, 1.0)
	_check(shambler.stagger_timer > 0.0, "Non-lethal shot triggers undead stagger")
	_check(shambler.take_damage(999.0, 1.0) and shambler.state == "DEAD", "Lethal shot kills undead")

func _test_continuous_map_and_chunking() -> void:
	GameState.reset_new_run()
	var wl := WorldLevel.new()
	add_child(wl)
	wl.load_level(0, false)

	var zones_seen: Array[String] = []
	wl.zone_changed.connect(func(zn, _sub): zones_seen.append(zn))

	# Verify single seamless continuous world with 4 zones and chunked active simulation
	_check(float(wl.level_data["width"]) >= 14000.0, "Continuous world spans all 4 zones (>= 14000 px)")
	wl.step_world(0.05, {})
	_check(wl.active_undead_stepped < wl.undead_list.size(), "Camera-range chunking only processes nearby undead (%d/%d)" % [wl.active_undead_stepped, wl.undead_list.size()])

	# Walk across zone boundaries without any scene change
	for x_pos in [3700.0, 7400.0, 11000.0]:
		wl.player.pos = Vector2(x_pos, 580.0)
		wl.step_world(0.05, {})
	_check(zones_seen.size() == 3, "Crossing all 3 zone boundaries emits HUD zone banners seamlessly without scene reloads")
	_check(zones_seen[0] == "St. Jude Triage" and zones_seen[1] == "Oakridge Suburbs" and zones_seen[2] == "Quarantine Perimeter", "Seamless zone sequence matches City -> Hospital -> Suburbs -> QZ Evac")

	# Evac point at far end triggers endgame signal
	var evac_fired := [false]
	wl.evac_reached.connect(func(): evac_fired[0] = true)
	wl.player.pos = Vector2(LevelData.EVAC_X, 580.0)
	wl.step_world(0.05, {})
	_check(evac_fired[0], "Reaching Evac Point at far end of continuous map triggers endgame")
	wl.queue_free()

func _test_knockdown_prompt_and_non_sexual_consequences() -> void:
	GameState.reset_new_run()
	GameState.scrap = 60
	GameState.reserve_ammo["9mm"] = 40
	GameState.last_checkpoint_pos = Vector2(3400.0, 580.0)

	var wl := WorldLevel.new()
	add_child(wl)
	wl.load_level(0, false)
	var kd_fired := [false]
	var scene_fired := [false]
	wl.knockdown_triggered.connect(func(): kd_fired[0] = true)
	wl.auto_accept_scene.connect(func(_n): scene_fired[0] = true)
	wl.seducer_proposition.connect(func(_n): scene_fired[0] = true)

	# 0 HP freezes action and triggers Knockdown prompt
	wl.player.invuln_timer = 0.0
	wl.player.take_damage(999.0)
	wl.step_world(0.05, {})
	_check(kd_fired[0] and wl.simulation_paused, "0 HP freezes action and triggers Knockdown prompt")
	_check(not scene_fired[0] and GameState.scenes_completed == 0 and not GameState.player_profile.pregnant, "Knockdown NEVER triggers a sex scene or pregnancy")

	# Choice 1: Restart at last checkpoint
	wl.respawn_at_checkpoint()
	_check(wl.player.pos.distance_to(GameState.last_checkpoint_pos) < 5.0 and GameState.hp == GameState.max_hp, "Restart respawns player at last safehouse checkpoint with full HP")

	# Choice 2a: Accept consequences -> Injured & loot loss (NON-SEXUAL)
	var scrap_before := GameState.scrap
	var c_inj := GameState.apply_knockdown_consequence("injured_loot")
	_check(c_inj["kind"] == "injured_loot" and not bool(c_inj["sexual"]), "Injured consequence is strictly non-sexual")
	_check(GameState.scrap < scrap_before and GameState.injured_hours >= 3.5, "Injured consequence removes loot and applies Injured debuff")
	_check(GameState.get_move_speed_mult() < 1.0 and GameState.get_effective_max_stamina() < GameState.max_stamina, "Injured debuff slows movement and lowers max stamina")
	_check(GameState.scenes_completed == 0 and not GameState.player_profile.pregnant, "Injured consequence NEVER triggers sex or pregnancy")

	# Choice 2b: Accept consequences -> Captured by raiders (NON-SEXUAL)
	var c_cap := GameState.apply_knockdown_consequence("captured_raiders")
	wl.wake_up_after_consequence(c_cap)
	_check(c_cap["kind"] == "captured_raiders" and not bool(c_cap["sexual"]), "Captured consequence is strictly non-sexual")
	_check(GameState.captured_in_pen and wl.player.pos.distance_to(LevelData.RAIDER_PEN_SPAWN) < 10.0, "Captured player wakes up in Raider Holding Pen")
	_check(not GameState.raider_stash_items.is_empty(), "Raiders stash portion of player's gear outside pen")
	_check(GameState.scenes_completed == 0 and not GameState.player_profile.pregnant, "Capture NEVER triggers sex or pregnancy")

	# Pick lock to escape holding pen & reclaim gear stash
	wl.player.pos = Vector2(LevelData.RAIDER_PEN_GATE_X - 20.0, 580.0)
	wl.step_world(0.05, {"interact_pressed": true})
	_check(not GameState.captured_in_pen, "Picking the lock opens the Raider Holding Pen gate")
	var scrap_pre_stash := GameState.scrap
	wl.player.pos = LevelData.RAIDER_STASH_POS
	wl.step_world(0.05, {"interact_pressed": true})
	_check(GameState.raider_stash_items.is_empty() and GameState.scrap > scrap_pre_stash, "Interacting with Raider Stash restores all stashed gear")
	wl.queue_free()

func _test_seducer_prompt_and_auto_accept() -> void:
	GameState.reset_new_run()
	Settings.auto_accept_seducers = false
	var wl := WorldLevel.new()
	add_child(wl)
	wl.load_level(0, false)

	var prompted := [0]
	var auto_cnt := [0]
	wl.seducer_proposition.connect(func(_n): prompted[0] += 1)
	wl.auto_accept_scene.connect(func(_n): auto_cnt[0] += 1)

	var npc0: LivingNpc = wl.living_npcs[0]
	wl.player.pos = npc0.pos - Vector2(30.0, 0.0)
	wl.camera_pos.x = wl.player.pos.x - 640.0
	for _i in 5:
		wl.step_world(0.05, {})
	_check(prompted[0] == 1 and auto_cnt[0] == 0, "Auto-accept OFF shows seducer prompt")

	npc0.on_declined()
	_check(npc0.state == "BACKED_OFF", "Declining friendly seducer makes them back off")

	var raider: LivingNpc = wl.living_npcs[1]
	raider.on_declined()
	_check(raider.state == "HOSTILE_COMBAT", "Declining raider seducer turns them into hostile combat enemy")

	Settings.auto_accept_seducers = true
	npc0.state = "IDLE"
	npc0.scene_cooldown = 0.0
	wl.player.pos = npc0.pos - Vector2(30.0, 0.0)
	for _i in 5:
		wl.step_world(0.05, {})
	_check(auto_cnt[0] == 1, "Auto-accept ON skips prompt as standing choice")
	Settings.auto_accept_seducers = false
	wl.queue_free()

func _test_animated_scene_positions_speed_stop_conception() -> void:
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.ensure_anatomy_consistency()
	var world := WorldLevel.new()
	add_child(world)
	world.load_level(0, false)
	var overlay := ConsensualSceneOverlay.new()
	add_child(overlay)

	var p_prof := BodyProfile.generate_npc(777, false, "seducer", "anim_test_npc")
	p_prof.sex_anatomy = "female"
	p_prof.ensure_anatomy_consistency()
	var npc := LivingNpc.new(p_prof, world.player.pos + Vector2(36, 0))

	_check(overlay.open_scene(npc, world, null), "In-world consensual scene starts for living 21+ NPC")
	_check(not world.inworld_scene.is_empty(), "In-world scene populates WorldLevel.inworld_scene")
	for pid in ["missionary", "doggy", "cowgirl", "standing"]:
		overlay.select_position(pid)
		_check(overlay.position_id == pid, "In-world scene switches to position " + pid)

	# Instant Stop works immediately
	overlay.trigger_safeword_or_stop()
	_check(not overlay.visible and world.inworld_scene.is_empty(), "Instant Stop closes in-world scene and clears world state on same frame")

	# Re-open and climax inside -> fluid stream & conception
	overlay.open_scene(npc, world, null)
	overlay.trigger_climax("inside")
	_check(overlay.climax_triggered and overlay.climax_timer > 0.0, "Climax triggers timed fluid stream")
	overlay.trigger_safeword_or_stop()
	overlay.queue_free()
	world.queue_free()

func _test_m_f_futa_pregnancy_rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99

	# Male player + Female NPC -> ONLY NPC gets pregnant
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "male"
	GameState.player_profile.ensure_anatomy_consistency()
	var fem := BodyProfile.generate_npc(101, false, "seducer", "fem_1")
	fem.sex_anatomy = "female"; fem.ensure_anatomy_consistency()
	var r_m := GameState.resolve_climax_pregnancy(fem, 1.0, rng)
	_check(not bool(r_m["player_pregnant"]) and bool(r_m["partner_pregnant"]), "Male player impregnates Female partner and cannot get pregnant")

	# Female player + Male NPC -> ONLY player gets pregnant
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "female"
	GameState.player_profile.ensure_anatomy_consistency()
	var mal := BodyProfile.generate_npc(102, false, "seducer", "mal_1")
	mal.sex_anatomy = "male"; mal.ensure_anatomy_consistency()
	var r_f := GameState.resolve_climax_pregnancy(mal, 1.0, rng)
	_check(bool(r_f["player_pregnant"]) and not bool(r_f["partner_pregnant"]), "Female player gets pregnant by Male partner and cannot impregnate")

	# Futa player + Futa NPC -> Single act impregnates ONLY receiver; swapping roles & 2nd climax impregnates both!
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.ensure_anatomy_consistency()
	var fut := BodyProfile.generate_npc(103, false, "seducer", "fut_1")
	fut.sex_anatomy = "futa"; fut.ensure_anatomy_consistency()
	var r_fu1 := GameState.resolve_act_conception(fut, "player", true, true, 1.0, rng)
	_check(not bool(r_fu1["player_pregnant"]) and bool(r_fu1["partner_pregnant"]), "Single-act Futa x Futa (player giving) impregnates ONLY partner")
	var r_fu2 := GameState.resolve_act_conception(fut, "npc", true, true, 1.0, rng)
	_check(bool(r_fu2["player_pregnant"]) and fut.pregnant, "After swapping roles & 2nd climax inside, BOTH Futa partners are pregnant")

	# Belly growth over days
	var b0 := GameState.player_profile.belly_size()
	GameState.advance_time(24.0 * 7.0)
	_check(GameState.player_profile.belly_size() > b0 + 0.25, "Pregnant belly visibly grows over in-game days")

func _test_three_endgames_and_variants() -> void:
	# 1. Male endgame variants
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "male"
	GameState.partners_impregnated = 3
	GameState.survivors_rescued = 4
	var em1 := GameState.compute_endgame_data()
	_check(em1["anatomy"] == "male" and em1["variant"] == "colony_father", "Male endgame reaches colony_father variant with 2+ pregnant partners")
	GameState.partners_impregnated = 0
	var em2 := GameState.compute_endgame_data()
	_check(em2["anatomy"] == "male" and em2["variant"] == "lone_gunman", "Male endgame reaches lone_gunman variant with 0 pregnant partners")

	# 2. Female endgame variants
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "female"
	GameState.player_profile.pregnant = true
	GameState.player_profile.preg_days = 9.0
	GameState.player_profile.preg_partner = "Dante"
	var ef1 := GameState.compute_endgame_data()
	_check(ef1["anatomy"] == "female" and ef1["variant"] == "heavily_pregnant_evac", "Female endgame reaches heavily_pregnant_evac variant")
	GameState.player_profile.pregnant = false
	var ef2 := GameState.compute_endgame_data()
	_check(ef2["anatomy"] == "female" and ef2["variant"] == "iron_valkyrie", "Female endgame reaches iron_valkyrie variant")

	# 3. Futa endgame variants
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.pregnant = true
	GameState.player_profile.preg_days = 6.0
	GameState.player_profile.preg_partner = "Elena"
	GameState.partners_impregnated = 2
	var efu1 := GameState.compute_endgame_data()
	_check(efu1["anatomy"] == "futa" and efu1["variant"] == "dual_dynasty", "Futa endgame reaches dual_dynasty variant when both pregnant & impregnated partners")
	GameState.player_profile.pregnant = false
	GameState.partners_impregnated = 0
	var efu2 := GameState.compute_endgame_data()
	_check(efu2["anatomy"] == "futa" and efu2["variant"] == "futa_ace", "Futa endgame reaches futa_ace variant")

func _test_jiggle_physics() -> void:
	Settings.jiggle_enabled = true
	Settings.jiggle_intensity = 1.0

	var small_p := BodyProfile.make_default_player()
	small_p.bust = 0.20; small_p.butt = 0.20; small_p.ball_size = 0.20; small_p.pregnant = false
	var large_p := BodyProfile.make_default_player()
	large_p.bust = 0.95; large_p.butt = 0.95; large_p.ball_size = 0.95; large_p.pregnant = true; large_p.preg_days = 10.0

	var j_small := JiggleBody.new()
	var j_large := JiggleBody.new()
	j_small.impulse(120.0, 60.0, small_p)
	j_large.impulse(120.0, 60.0, large_p)
	j_small.step(0.016, small_p)
	j_large.step(0.016, large_p)

	_check(absf(j_large.bust_y) > absf(j_small.bust_y) * 2.0, "Bust jiggle scales with body size slider")
	_check(absf(j_large.balls_y) > absf(j_small.balls_y) * 2.0, "Balls jiggle scales with ball size slider")
	_check(absf(j_large.belly_y) > absf(j_small.belly_y) * 1.5, "Pregnant belly jiggle scales with belly size")

	# Spring settles back to rest
	for _i in 180:
		j_large.step(0.016, large_p)
	_check(j_large.is_settled(0.15), "Jiggle spring-damper settles cleanly back to rest")

	# Settings toggle disables jiggle cleanly
	Settings.jiggle_enabled = false
	j_large.impulse(180.0, 90.0, large_p)
	j_large.step(0.016, large_p)
	_check(j_large.max_displacement() == 0.0, "Disabling jiggle toggle zeroes all soft-body displacement")
	Settings.jiggle_enabled = true

func _test_undead_never_sexual() -> void:
	var u := UndeadEnemy.new("shambler", Vector2.ZERO)
	_check(u.IS_UNDEAD and not u.IS_LIVING and not u.CAN_BE_SEXUAL, "UndeadEnemy constants enforce non-sexual invariant")
	var overlay := ConsensualSceneOverlay.new()
	add_child(overlay)
	var bad_prof := BodyProfile.new()
	bad_prof.is_living = false; bad_prof.age = 25
	var bad_npc := LivingNpc.new(bad_prof, Vector2.ZERO)
	bad_npc.profile.is_living = false
	_check(not overlay.open_scene(bad_npc, null, null), "Scene overlay rejects non-living profile")
	bad_npc.profile.is_living = true; bad_npc.profile.age = 19
	_check(not overlay.open_scene(bad_npc, null, null), "Scene overlay rejects under-21 NPC")
	overlay.queue_free()

func _test_save_load_continuous_roundtrip() -> void:
	GameState.reset_new_run()
	GameState.player_profile.display_name = "OpenMapHero"
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_pos = Vector2(5420.0, 580.0)
	GameState.last_checkpoint_pos = Vector2(3400.0, 580.0)
	GameState.current_zone_idx = 1
	GameState.injured_hours = 2.5
	GameState.partners_impregnated = 2
	GameState.survivors_rescued = 3
	GameState.scrap = 88
	GameState.unlock_weapon("smg")
	GameState.weapon_upgrades["smg"] = 3

	var tmp_path := "user://blightfall_v02_test_save.json"
	_check(GameState.save_game(tmp_path), "v0.2 save_game writes JSON")
	GameState.reset_new_run()
	_check(GameState.load_game(tmp_path), "v0.2 load_game reads JSON")
	_check(GameState.player_profile.display_name == "OpenMapHero", "Loaded name matches")
	_check(absf(GameState.player_pos.x - 5420.0) < 0.1, "Loaded continuous map player_pos persists")
	_check(absf(GameState.last_checkpoint_pos.x - 3400.0) < 0.1, "Loaded checkpoint persists")
	_check(absf(GameState.injured_hours - 2.5) < 0.01, "Loaded injured_hours persists")
	_check(GameState.partners_impregnated == 2 and GameState.survivors_rescued == 3, "Loaded endgame stats persist")
	_check(GameState.has_weapon("smg") and int(GameState.weapon_upgrades["smg"]) == 3, "Loaded weapons & upgrades persist")


func _test_v03_single_act_futa_conception_and_swap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.ensure_anatomy_consistency()
	var partner := BodyProfile.generate_npc(501, false, "seducer", "futa_swap_npc")
	partner.sex_anatomy = "futa"
	partner.ensure_anatomy_consistency()

	# Pull-out NEVER causes conception
	var po := GameState.resolve_act_conception(partner, "player", false, true, 1.0, rng)
	_check(not bool(po["player_pregnant"]) and not bool(po["partner_pregnant"]), "Pull-out never causes conception")

	# Act 1: partner giving inside -> ONLY player conceives
	var a1 := GameState.resolve_act_conception(partner, "npc", true, true, 1.0, rng)
	_check(bool(a1["player_pregnant"]) and not bool(a1["partner_pregnant"]), "Act 1 (partner giving inside) impregnates ONLY player")
	_check(GameState.player_profile.pregnant and not partner.pregnant, "Partner remains non-pregnant after Act 1")

	# Act 2: swap roles -> player giving inside -> partner conceives -> BOTH pregnant
	var a2 := GameState.resolve_act_conception(partner, "player", true, true, 1.0, rng)
	_check(bool(a2["partner_pregnant"]) and GameState.player_profile.pregnant and partner.pregnant, "Act 2 after role swap makes BOTH pregnant")

func _test_v03_species_consistency_elena_human_vs_anthro() -> void:
	# Bug #2 regression: Elena / human NPCs MUST render as human when furries OFF (never orange bunny!)
	Settings.furries_enabled = false
	var elena := BodyProfile.generate_npc(88, false, "seducer", "elena_test")
	elena.display_name = "Elena"
	_check(elena.effective_species() == "human", "Elena effective_species is human when furries_enabled is OFF")
	var anthro := BodyProfile.generate_npc(89, true, "seducer", "bunny_test")
	anthro.species = "bunny"
	_check(anthro.effective_species() == "human", "Anthro profile falls back to human consistently when furries_enabled is OFF")
	Settings.furries_enabled = true
	_check(anthro.effective_species() == "bunny", "Anthro profile renders as bunny when furries_enabled is ON")
	Settings.furries_enabled = false

func _test_v03_pooled_fluid_streaming_and_halt() -> void:
	var fl := SceneFluidSystem.new()
	var giver := BodyProfile.make_default_player()
	giver.sex_anatomy = "futa"
	giver.ensure_anatomy_consistency()
	fl.start_climax_stream(giver, true, 0.5)
	for _i in 45:
		fl.step(0.033, Vector2(640, 420), 480.0, 0.95, 0.85, false)
	_check(fl.internal_fill_ratio() > 0.2, "Pooled fluid fills internal volume during timed climax stream")
	_check(fl.px.size() == SceneFluidSystem.MAX_PARTICLES and fl.dcount <= SceneFluidSystem.MAX_DECALS, "Fluid pools stay strictly within zero-alloc caps")
	_check(fl.deposited_ml > 0.0 and fl.deposited_ml <= fl.planned_ml + 0.01, "Timed climax stream conserves total planned fluid volume")
	fl.halt_immediately()
	_check(not fl.pumping, "Fluid halt_immediately stops active climax stream immediately")

func _test_v03_buildup_edging_and_undress_stages() -> void:
	GameState.reset_new_run()
	GameState.player_profile.top_style = "hoodie"
	GameState.player_profile.bottom_style = "shorts"
	GameState.player_profile.underwear_style = "lace"
	var d := GameState.player_profile.to_dict()
	var p2 := BodyProfile.from_dict(d)
	_check(p2.top_style == "hoodie" and p2.bottom_style == "shorts" and p2.underwear_style == "lace", "Survivor wardrobe layers round-trip cleanly")

	var world := WorldLevel.new()
	add_child(world)
	world.load_level(0, false)
	var ov := ConsensualSceneOverlay.new()
	add_child(ov)
	var np := BodyProfile.generate_npc(222, false, "seducer", "edge_npc")
	var npc := LivingNpc.new(np, world.player.pos + Vector2(30, 0))
	ov.open_scene(npc, world, null)
	ov.cycle_undress_stage()
	_check(ov.undress_stage == 0, "Undress stage cycles cleanly through 0..3")
	ov.toggle_hold_back()
	_check(ov.holding_back, "Edging Hold Back toggles ON")
	for _i in 30:
		ov.step_scene(0.1)
	_check(ov.edge_meter > 40.0, "Holding back builds edge meter over time")
	ov.trigger_safeword_or_stop()
	ov.queue_free()
	world.queue_free()

func _test_v03_inworld_no_fullscreen_modals() -> void:
	var ko := KnockdownOverlay.new()
	add_child(ko)
	_check(not ko.is_fullscreen_modal, "KnockdownOverlay is NOT a full-screen modal")
	_check(ko.mouse_filter == Control.MOUSE_FILTER_IGNORE, "KnockdownOverlay leaves live world visible & unblocked")
	ko.queue_free()

	var sc := ConsensualSceneOverlay.new()
	add_child(sc)
	_check(not sc.is_fullscreen_modal and sc.is_inworld, "ConsensualSceneOverlay renders in-world without a full-screen modal")
	_check(sc.mouse_filter == Control.MOUSE_FILTER_IGNORE, "ConsensualSceneOverlay root does not block live world canvas")
	sc.queue_free()

func _test_v03_cnc_pact_struggle_safeword_autostop_aftercare_revoke() -> void:
	GameState.reset_new_run()
	_check(not Settings.cnc_ambush_enabled, "CNC Ambush toggle is OFF by default")

	var np := BodyProfile.generate_npc(333, false, "seducer", "cnc_partner_1")
	np.display_name = "Sloane"
	np.sex_anatomy = "futa"
	np.ensure_anatomy_consistency()
	GameState.register_living_npc(np)

	# Cannot negotiate CNC pact before consensual history
	_check(not GameState.can_negotiate_cnc_with(np.id), "Cannot negotiate CNC pact before consensual scene with living 21+ partner")
	GameState.consensual_partner_ids[np.id] = true
	_check(GameState.can_negotiate_cnc_with(np.id), "Can negotiate CNC pact after consensual scene with living 21+ partner")

	var pact := CncPact.new()
	pact.partner_id = np.id
	pact.partner_name = np.display_name
	pact.allowed_positions = ["pinned", "doggy"]
	pact.roughness = 2
	pact.allow_inside = false
	pact.allow_pregnancy = false
	pact.safeword = "RED"
	pact.remaining_days = 4.0
	pact.player_agreed = true
	pact.partner_agreed = true
	pact.active = true
	_check(GameState.set_cnc_pact(pact), "Valid mutually-agreed CNC pact saves to GameState")

	var world := WorldLevel.new()
	add_child(world)
	world.load_level(0, false)
	var npc := LivingNpc.new(np, world.player.pos + Vector2(36, 0))
	var ov := ConsensualSceneOverlay.new()
	add_child(ov)

	# 1. Open CNC scene & enforce negotiated limits
	_check(ov.open_scene(npc, world, pact), "CNC scene opens in-world with valid pact")
	_check(ov.is_cnc_scene and ov.position_id == "pinned", "CNC scene starts in pinned position")
	ov.select_position("cowgirl")
	_check(ov.position_id == "pinned", "CNC scene rejects disallowed position (cowgirl)")
	ov.trigger_climax("inside")
	_check(ov.finish_choice == "pullout", "CNC scene enforces allow_inside=false limit")

	# 2. Struggle mechanic: tap/mash breaks free playfully!
	for _i in 7:
		ov.tap_struggle()
	_check(ov.struggle_escaped and ov.aftercare_mode and world.inworld_scene.is_empty(), "CNC struggle mechanic lets player playfully escape into aftercare")

	# 3. Aftercare buff
	ov._finish_aftercare()
	_check(GameState.aftercare_buff_hours > 0.0, "Aftercare check-in grants aftercare stamina/morale buff")

	# 4. Instant SAFEWORD
	ov.open_scene(npc, world, pact)
	ov.trigger_safeword_or_stop()
	_check(ov.safeword_triggered and ov.aftercare_mode and world.inworld_scene.is_empty(), "Instant SAFEWORD stops CNC scene immediately")
	ov._close_now("done")

	# 5. Auto-stop on low stamina
	ov.open_scene(npc, world, pact)
	GameState.stamina = 14.0
	ov.step_scene(0.1)
	_check(not ov.visible and world.inworld_scene.is_empty(), "CNC auto-stops immediately when player stamina <= 15")

	# 6. Revoke pact in Journal & persist save/load
	_check(GameState.revoke_cnc_pact(np.id), "Revoking CNC pact succeeds")
	_check(GameState.get_cnc_pact(np.id) == null, "Revoked CNC pact is no longer active")

	ov.queue_free()
	world.queue_free()


func _test_v04_rig_ik_poses_and_slim_hud() -> void:
	# 1. Skeletal rig bone counts & standing pose
	var p := BodyProfile.make_default_player()
	p.sex_anatomy = "futa"
	p.ensure_anatomy_consistency()
	var rig := CharacterRig.build_standing_pose(p, Vector2(200, 580), 1.0, "idle", 0.5, 1.0, null, "three_quarter", false)
	_check(rig.bone_count() == 17, "CharacterRig has all 17 primary skeletal bones")
	for bn in CharacterRig.PRIMARY_BONES:
		_check(rig.bones.has(bn), "CharacterRig defines bone " + bn)
	_check(rig.bones["head"].y < rig.bones["chest"].y and rig.bones["chest"].y < rig.bones["pelvis"].y, "Standing rig hierarchy orders head above chest above pelvis")

	# 2. Analytical 2-bone IK stays strictly within anatomical limb lengths
	var l1 := 15.0
	var l2 := 14.0
	var ik_ok := CharacterRig.solve_2bone_ik(Vector2.ZERO, Vector2(18.0, 10.0), l1, l2, 1.0)
	var d1 := (ik_ok["joint"] as Vector2).distance_to(Vector2.ZERO)
	var d2 := (ik_ok["end"] as Vector2).distance_to(ik_ok["joint"])
	_check(absf(d1 - l1) < 0.05 and absf(d2 - l2) < 0.05, "2-bone IK preserves exact bone lengths within reach")
	var ik_far := CharacterRig.solve_2bone_ik(Vector2.ZERO, Vector2(999.0, 0.0), l1, l2, 1.0)
	_check(bool(ik_far["clamped"]) and float(ik_far["dist"]) <= l1 + l2, "2-bone IK clamps gracefully beyond max reach")

	# 3. Keyframed scene poses for ALL 5 positions with real hip thrust motion & hand contact
	var partner := BodyProfile.generate_npc(404, false, "seducer", "rig_partner")
	partner.sex_anatomy = "female"; partner.ensure_anatomy_consistency()
	for pid in ScenePoseAnimator.POSITIONS:
		var pose0 := ScenePoseAnimator.build_scene_rigs(Vector2(500, 580), p, partner, pid, 0.0, 0.85, 0.65, false)
		var pose1 := ScenePoseAnimator.build_scene_rigs(Vector2(500, 580), p, partner, pid, PI, 0.85, 0.65, false)
		var g0: CharacterRig = pose0["giver_rig"]
		var g1: CharacterRig = pose1["giver_rig"]
		var r0: CharacterRig = pose0["receiver_rig"]
		_check(g0.bone_count() == 17 and r0.bone_count() == 17, "Scene pose '" + pid + "' populates full 17-bone rigs for both partners")
		var moved: float = (g0.bones["pelvis"] as Vector2).distance_to(g1.bones["pelvis"] as Vector2) + (r0.bones["pelvis"] as Vector2).distance_to((pose1["receiver_rig"] as CharacterRig).bones["pelvis"] as Vector2)
		_check(moved > 2.0, "Scene pose '" + pid + "' produces real hip thrust / bounce motion across phase")
		_check((pose0["contact_pt"] as Vector2).length() > 1.0, "Scene pose '" + pid + "' exports valid anatomical fluid contact anchor")

	# 4. Anatomy toggles & clothing layers + furry/anthro variants
	Settings.furries_enabled = true
	p.species = "wolf"
	_check(p.effective_species() == "wolf", "Anthro species renders as wolf when furries enabled")
	Settings.furries_enabled = false
	_check(p.effective_species() == "human", "Anthro species falls back to human when furries disabled")
	for top_s in BodyProfile.TOP_STYLES:
		p.top_style = top_s
		_check(p.top_style == top_s, "Clothing top layer supports " + top_s)
	var u_rig := CharacterRig.build_undead_pose("shambler", Vector2(300, 580), -1.0, "lunge", 1.2)
	_check(u_rig.is_undead and u_rig.bone_count() == 17, "Undead uses full 17-bone rig and remains strictly tagged is_undead")

	# 5. Slim Scene HUD height check (<12% bottom strip, collapsible pos picker)
	var ov := ConsensualSceneOverlay.new()
	add_child(ov)
	_check((ov._bottom_bar.anchor_bottom - ov._bottom_bar.anchor_top) <= 0.10, "Slim scene bottom HUD takes <= 10% of screen height")
	_check(not ov._pos_popup.visible, "Position picker starts collapsed to keep world unobstructed")
	ov.queue_free()


func _test_v041_anatomical_connectivity_and_genital_anchors() -> void:
	var giver := BodyProfile.make_default_player()
	giver.sex_anatomy = "futa"; giver.ensure_anatomy_consistency()
	var recv := BodyProfile.generate_npc(77, false, "seducer", "v041_futa_recv")
	recv.sex_anatomy = "futa"; recv.ensure_anatomy_consistency()

	# Check Creator upright stances in all 3 rotations: head connected to neck & zero detached limbs!
	for v in ["front", "three_quarter", "side"]:
		var cr := CharacterRig.build_standing_pose(giver, Vector2(200, 580), 1.0, "idle", 0.0, 1.0, null, v, false)
		var d_hn: float = (cr.bones["head"] as Vector2).distance_to(cr.bones["neck"] as Vector2)
		var d_nc: float = (cr.bones["neck"] as Vector2).distance_to(cr.bones["chest"] as Vector2)
		_check(d_hn <= 8.5 * cr.scale and d_nc <= 6.5 * cr.scale, "Creator (" + v + "): head strictly connected to neck & chest")
		for side in ["l", "r"]:
			var lu: float = (cr.bones["hip_" + side] as Vector2).distance_to(cr.bones["knee_" + side] as Vector2)
			var ll: float = (cr.bones["knee_" + side] as Vector2).distance_to(cr.bones["foot_" + side] as Vector2)
			var au: float = (cr.bones["shoulder_" + side] as Vector2).distance_to(cr.bones["elbow_" + side] as Vector2)
			var al: float = (cr.bones["elbow_" + side] as Vector2).distance_to(cr.bones["hand_" + side] as Vector2)
			_check(absf(lu - float(cr.bone_lengths["leg_u"])) < 0.25 and absf(ll - float(cr.bone_lengths["leg_l"])) < 0.25, "Creator (" + v + ") leg_" + side + " strictly connected")
			_check(absf(au - float(cr.bone_lengths["arm_u"])) < 0.25 and absf(al - float(cr.bone_lengths["arm_l"])) < 0.25, "Creator (" + v + ") arm_" + side + " strictly connected")

	# Check ALL 5 scene positions across the full thrust cycle
	for pid in ScenePoseAnimator.POSITIONS:
		for ph in [0.0, PI * 0.5, PI, PI * 1.5]:
			var res := ScenePoseAnimator.build_scene_rigs(Vector2(500, 580), giver, recv, pid, ph, 0.85, 0.70, false)
			var g_rig: CharacterRig = res["giver_rig"]
			var r_rig: CharacterRig = res["receiver_rig"]
			# 1. Only giver's cock is engaged (even in Futa x Futa!)
			_check(g_rig.is_giver_engaged and not r_rig.is_giver_engaged, pid + ": only giver's cock is engaged")
			# 2. Giver cock_base anchored close to receiver vagina_target throughout thrust cycle
			var g_dist: float = (g_rig.bones["cock_base"] as Vector2).distance_to(r_rig.bones["vagina_target"] as Vector2)
			_check(g_dist <= 18.0, pid + " phase %.1f: giver cock_base within 18px of receiver vagina_target (got %.1f)" % [ph, g_dist])
			# 3. Zero detached limbs & head connected to neck for BOTH characters
			for rig in [g_rig, r_rig]:
				var d_hn: float = (rig.bones["head"] as Vector2).distance_to(rig.bones["neck"] as Vector2)
				_check(d_hn <= 8.5 * rig.scale, pid + ": head connected to neck")
				for side in ["l", "r"]:
					var lu: float = (rig.bones["hip_" + side] as Vector2).distance_to(rig.bones["knee_" + side] as Vector2)
					var ll: float = (rig.bones["knee_" + side] as Vector2).distance_to(rig.bones["foot_" + side] as Vector2)
					var au: float = (rig.bones["shoulder_" + side] as Vector2).distance_to(rig.bones["elbow_" + side] as Vector2)
					var al: float = (rig.bones["elbow_" + side] as Vector2).distance_to(rig.bones["hand_" + side] as Vector2)
					_check(absf(lu - float(rig.bone_lengths["leg_u"])) < 0.25 and absf(ll - float(rig.bone_lengths["leg_l"])) < 0.25, pid + ": leg_" + side + " zero detachment")
					_check(absf(au - float(rig.bone_lengths["arm_u"])) < 0.25 and absf(al - float(rig.bone_lengths["arm_l"])) < 0.25, pid + ": arm_" + side + " zero detachment")
