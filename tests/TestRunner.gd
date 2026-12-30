extends Node

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []

func _ready() -> void:
	print("=== BLIGHTFALL v0.2.0 TEST SUITE ===")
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
	var overlay := ConsensualSceneOverlay.new()
	add_child(overlay)

	var p_prof := BodyProfile.generate_npc(777, false, "seducer", "anim_test_npc")
	p_prof.sex_anatomy = "female"
	p_prof.ensure_anatomy_consistency()
	var npc := LivingNpc.new(p_prof, Vector2.ZERO)

	_check(overlay.start_scene(npc), "Animated consensual scene starts for living 21+ NPC")
	# Switch through all 4 positions
	var seen_pos := {overlay._stage.position_id: true}
	for _i in 3:
		seen_pos[overlay.cycle_position()] = true
	_check(seen_pos.size() == 4, "Animated scene cycles all 4 positions (missionary/cowgirl/doggy/standing)")

	# Speed control cycles 1x..4x
	var s0 := overlay.speed_level
	var s1 := overlay.cycle_speed()
	_check(s1 != s0, "Animated scene speed control changes speed level")

	# Instant Stop works immediately
	overlay.stop_immediately()
	_check(not overlay.active and not overlay.visible, "Instant Stop closes animated scene on same frame")

	# Re-open and climax -> conception banner & fluid
	overlay.start_scene(npc)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var res := overlay.trigger_climax(1.0, rng, false)
	_check(bool(res["partner_pregnant"]) and overlay.climax_t > 0.0, "Climax triggers fluid animation and conception roll")
	_check(overlay.last_outcome_text.contains("KNOCKED THEM UP"), "Climax shows clear 'YOU KNOCKED THEM UP!' result")
	overlay.finish_after_climax()
	_check(not overlay.active and not overlay.visible, "Finishing after climax closes scene cleanly")
	overlay.queue_free()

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

	# Futa player + Futa NPC -> BOTH can get pregnant!
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.ensure_anatomy_consistency()
	var fut := BodyProfile.generate_npc(103, false, "seducer", "fut_1")
	fut.sex_anatomy = "futa"; fut.ensure_anatomy_consistency()
	var r_fu := GameState.resolve_climax_pregnancy(fut, 1.0, rng)
	_check(bool(r_fu["player_pregnant"]) and bool(r_fu["partner_pregnant"]), "Futa player can both impregnate and get pregnant")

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
	_check(not overlay.start_scene(bad_npc), "Scene overlay rejects non-living profile")
	bad_npc.profile.is_living = true; bad_npc.profile.age = 19
	_check(not overlay.start_scene(bad_npc), "Scene overlay rejects under-21 NPC")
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
