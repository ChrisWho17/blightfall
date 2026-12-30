extends Node

var passed: int = 0
var failed: int = 0
var failures: Array[String] = []

func _ready() -> void:
	print("=== BLIGHTFALL v0.1.0 TEST SUITE ===")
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
	_test_seducer_prompt_and_auto_accept()
	_test_stop_always_instant()
	_test_defeat_never_triggers_scene()
	_test_undead_never_sexual()
	_test_pregnancy_either_way_and_belly()
	_test_save_load_roundtrip()
	_test_levels_and_day_night()

func _test_no_hunger_or_thirst() -> void:
	var banned := ["hunger", "thirst", "starv", "dehydrat"]
	var save_d := GameState.to_save_dict()
	var json_str := JSON.stringify(save_d).to_lower()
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
	_check(heights.size() >= 8, "Wide height variety (%d distinct)" % heights.size())
	_check(builds.size() >= 6, "Wide build variety (%d distinct)" % builds.size())
	_check(busts.size() >= 5, "Wide bust variety (%d distinct)" % busts.size())
	_check(lengths.size() >= 5, "Wide cock length variety (%d distinct)" % lengths.size())
	_check(girths.size() >= 4, "Wide cock girth variety (%d distinct)" % girths.size())
	_check(balls.size() >= 4, "Wide ball size variety (%d distinct)" % balls.size())
	_check(furry_seen, "Furries toggle generates non-human anthro species")

func _test_movement_and_jump_physics() -> void:
	GameState.reset_new_run()
	var lvl := LevelData.get_level(0)
	var p := PlayerController.new()
	p.reset_at(Vector2(200.0, 580.0))
	var solids: Array = lvl["solids"]
	var one_ways: Array = lvl["one_ways"]
	var ladders: Array = lvl["ladders"]
	var w := float(lvl["width"])

	# Grounded settle
	p.step(1.0 / 60.0, {}, solids, one_ways, ladders, w)
	_check(p.on_ground, "Player lands on solid ground")

	# Horizontal run right
	var start_x := p.pos.x
	for _i in 20:
		p.step(1.0 / 60.0, {"move_x": 1.0}, solids, one_ways, ladders, w)
	_check(p.pos.x > start_x + 40.0, "Player runs right smoothly")

	# Jump & gravity
	var pre_y := p.pos.y
	var ev := p.step(1.0 / 60.0, {"jump_pressed": true, "jump_held": true}, solids, one_ways, ladders, w)
	_check(bool(ev["jumped"]), "Player jumps on jump_pressed")
	_check(p.pos.y < pre_y, "Jump moves player upward")

	# Coyote time: step off platform, still able to jump within 0.12s
	p.pos = Vector2(300.0, 445.0)
	p.on_ground = false
	p.coyote_timer = 0.08
	p.vel = Vector2.ZERO
	var cev := p.step(1.0 / 60.0, {"jump_pressed": true, "jump_held": true}, solids, one_ways, ladders, w)
	_check(bool(cev["jumped"]), "Coyote time allows jump shortly after leaving ledge")

	# Jump buffering: press jump in midair just before touching ground
	p.pos = Vector2(200.0, 576.0)
	p.vel = Vector2(0.0, 300.0)
	p.on_ground = false
	p.coyote_timer = 0.0
	p.step(1.0 / 60.0, {"jump_pressed": true, "jump_held": true}, solids, one_ways, ladders, w)
	var bev := p.step(1.0 / 60.0, {"jump_held": true}, solids, one_ways, ladders, w)
	_check(bool(bev["jumped"]), "Jump buffer triggers jump upon landing")

	# One-way platform landing
	var ow: Rect2 = one_ways[0]
	p.pos = Vector2(ow.position.x + 60.0, ow.position.y - 4.0)
	p.vel = Vector2(0.0, 260.0)
	p.on_ground = false
	p.step(1.0 / 60.0, {}, solids, one_ways, ladders, w)
	_check(p.on_ground and absf(p.pos.y - ow.position.y) < 1.0, "Player lands on one-way platform")

	# Ladder climbing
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

	# Pistol shot
	GameState.active_weapon = "pistol"
	var mag0 := int(GameState.mag_ammo["pistol"])
	var shots := p.try_shoot()
	_check(shots.size() == 1, "Pistol fires 1 projectile")
	_check(int(GameState.mag_ammo["pistol"]) == mag0 - 1, "Pistol consumes 1 round from mag")

	# Shotgun 5 pellets
	p.fire_cooldown = 0.0
	GameState.active_weapon = "shotgun"
	var sg_shots := p.try_shoot()
	_check(sg_shots.size() == 5, "Shotgun fires 5 pellets")

	# SMG rapid fire
	p.fire_cooldown = 0.0
	GameState.active_weapon = "smg"
	var smg_shots := p.try_shoot()
	_check(smg_shots.size() == 1, "SMG fires projectile")

	# Reload restores magazine from reserve
	GameState.active_weapon = "pistol"
	GameState.mag_ammo["pistol"] = 0
	var res_before := int(GameState.reserve_ammo["9mm"])
	_check(p.start_reload(), "Reload starts when mag empty and reserve > 0")
	var lvl := LevelData.get_level(0)
	for _i in 90:
		p.step(1.0 / 60.0, {}, lvl["solids"], lvl["one_ways"], lvl["ladders"], float(lvl["width"]))
	_check(not p.is_reloading and int(GameState.mag_ammo["pistol"]) == 12, "Reload refills pistol mag to 12")
	_check(int(GameState.reserve_ammo["9mm"]) == res_before - 12, "Reload deducts from 9mm reserve")

	# Weapon upgrade
	GameState.scrap = 50
	var dmg_before := float(WeaponData.get_stats("pistol", 0)["damage"])
	_check(GameState.upgrade_weapon("pistol"), "Safehouse upgrades pistol with scrap")
	var dmg_after := float(WeaponData.get_stats("pistol", int(GameState.weapon_upgrades["pistol"]))["damage"])
	_check(dmg_after > dmg_before, "Upgraded pistol deals higher damage")

func _test_undead_ai_and_grab_escape() -> void:
	GameState.reset_new_run()
	var lvl := LevelData.get_level(0)
	var p := PlayerController.new()
	p.reset_at(Vector2(500.0, 580.0))
	p.invuln_timer = 0.0

	var shambler := UndeadEnemy.new("shambler", Vector2(760.0, 580.0))
	var runner := UndeadEnemy.new("runner", Vector2(1400.0, 580.0))
	var brute := UndeadEnemy.new("brute", Vector2(1800.0, 580.0))
	_check(runner.speed > shambler.speed and brute.max_hp > shambler.max_hp, "Undead types have distinct speed/HP profiles")

	# Shambler detects and chases player
	shambler.step(0.1, p, lvl["solids"], lvl["one_ways"], false)
	_check(shambler.state == "CHASE", "Shambler switches to CHASE when player is in sight")

	# Close distance -> grabs player
	shambler.pos = Vector2(515.0, 580.0)
	var gev := shambler.step(0.05, p, lvl["solids"], lvl["one_ways"], false)
	_check(bool(gev["grabbed_player"]) and p.grabbed_by == shambler, "Shambler grabs player at close range")

	# Grab drains stamina & mashing escapes
	var stam_before := GameState.stamina
	var escaped := false
	for _i in 6:
		var pev := p.step(0.08, {"mash_pressed": true}, lvl["solids"], lvl["one_ways"], lvl["ladders"], float(lvl["width"]))
		if bool(pev["escaped_grab"]):
			escaped = true
			break
	_check(escaped and p.grabbed_by == null, "Mashing escapes undead grab")
	_check(GameState.stamina < stam_before, "Undead grab drains player stamina")
	_check(shambler.state == "STUNNED", "Escaping grab shoves undead into STUNNED state")

	# Shooting undead kills it
	var died := shambler.take_damage(999.0, 1.0)
	_check(died and shambler.state == "DEAD", "Lethal damage kills undead")

func _test_seducer_prompt_and_auto_accept() -> void:
	GameState.reset_new_run()
	Settings.auto_accept_seducers = false
	var wl := WorldLevel.new()
	add_child(wl)
	wl.load_level(0)

	var prompted_count := [0]
	var auto_count := [0]
	wl.seducer_proposition.connect(func(_n): prompted_count[0] += 1)
	wl.auto_accept_scene.connect(func(_n): auto_count[0] += 1)

	# Move player right next to first living seducer (friendly)
	var npc0: LivingNpc = wl.living_npcs[0]
	wl.player.pos = npc0.pos - Vector2(30.0, 0.0)
	for _i in 5:
		wl.step_world(0.05, {})
	_check(prompted_count[0] == 1 and auto_count[0] == 0, "Auto-accept OFF shows proposition prompt instead of auto-accepting")

	# Decline friendly seducer -> backs off
	npc0.on_declined()
	_check(npc0.state == "BACKED_OFF", "Declining friendly seducer makes them back off")

	# Decline raider seducer -> turns hostile combat enemy
	var raider: LivingNpc = wl.living_npcs[1]
	raider.on_declined()
	_check(raider.state == "HOSTILE_COMBAT", "Declining raider seducer turns them into normal combat enemy")

	# Auto-accept ON skips prompt
	Settings.auto_accept_seducers = true
	npc0.state = "IDLE"
	npc0.scene_cooldown = 0.0
	wl.player.pos = npc0.pos - Vector2(30.0, 0.0)
	for _i in 5:
		wl.step_world(0.05, {})
	_check(auto_count[0] == 1, "Auto-accept ON skips prompt and emits auto_accept_scene")
	Settings.auto_accept_seducers = false
	wl.queue_free()

func _test_stop_always_instant() -> void:
	GameState.reset_new_run()
	var overlay := ConsensualSceneOverlay.new()
	add_child(overlay)
	var npc := LivingNpc.new(BodyProfile.generate_npc(777, false, "seducer", "stop_test"), Vector2.ZERO)
	var ended := [false]
	overlay.scene_ended.connect(func(_n, climaxed, _txt):
		if not climaxed:
			ended[0] = true
	)
	_check(overlay.start_scene(npc), "Consensual scene starts for living 21+ NPC")
	_check(overlay.active and overlay.visible, "Scene is active and visible")
	overlay.stop_immediately()
	_check(not overlay.active and not overlay.visible and ended[0], "STOP immediately ends scene on same frame")
	overlay.queue_free()

func _test_defeat_never_triggers_scene() -> void:
	GameState.reset_new_run()
	var wl := WorldLevel.new()
	add_child(wl)
	wl.load_level(0)
	var scene_triggered := [false]
	wl.auto_accept_scene.connect(func(_n): scene_triggered[0] = true)
	wl.seducer_proposition.connect(func(_n): scene_triggered[0] = true)

	var scenes_before := GameState.scenes_completed
	wl.player.invuln_timer = 0.0
	var defeated := wl.player.take_damage(999.0)
	wl.step_world(0.05, {})
	_check(defeated and wl.player.defeat_count == 1, "Lethal damage defeats player and respawns")
	_check(not scene_triggered[0] and GameState.scenes_completed == scenes_before, "Defeat NEVER triggers a sexual scene")
	wl.queue_free()

func _test_undead_never_sexual() -> void:
	var u := UndeadEnemy.new("shambler", Vector2.ZERO)
	_check(u.IS_UNDEAD and not u.IS_LIVING and not u.CAN_BE_SEXUAL, "UndeadEnemy constants enforce combat-only non-sexual invariant")
	var overlay := ConsensualSceneOverlay.new()
	add_child(overlay)
	# Even if someone crafts a non-living or underage profile, start_scene refuses it
	var bad_prof := BodyProfile.new()
	bad_prof.is_living = false
	bad_prof.age = 25
	var bad_npc := LivingNpc.new(bad_prof, Vector2.ZERO)
	bad_npc.profile.is_living = false # force after init to test overlay guard
	_check(not overlay.start_scene(bad_npc), "Scene overlay rejects non-living profile")
	bad_npc.profile.is_living = true
	bad_npc.profile.age = 19
	_check(not overlay.start_scene(bad_npc), "Scene overlay rejects under-21 NPC profile")
	overlay.queue_free()

func _test_pregnancy_either_way_and_belly() -> void:
	GameState.reset_new_run()
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.ensure_anatomy_consistency()

	var partner := BodyProfile.generate_npc(4321, false, "seducer", "preg_partner")
	partner.sex_anatomy = "futa"
	partner.ensure_anatomy_consistency()

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var res := GameState.resolve_climax_pregnancy(partner, 1.0, rng)
	_check(bool(res["player_pregnant"]), "Partner can impregnate player")
	_check(bool(res["partner_pregnant"]), "Player can impregnate partner")

	var b0 := GameState.player_profile.belly_size()
	GameState.advance_time(24.0 * 7.0) # 7 days pass
	var b1 := GameState.player_profile.belly_size()
	var saved_partner := GameState.get_npc_profile("preg_partner")
	_check(b1 > b0 + 0.25, "Player pregnant belly grows over in-game days (%.2f -> %.2f)" % [b0, b1])
	_check(saved_partner != null and saved_partner.pregnant and saved_partner.preg_days >= 7.0, "NPC pregnancy advances over in-game days")

func _test_save_load_roundtrip() -> void:
	GameState.reset_new_run()
	GameState.player_profile.display_name = "TestHero"
	GameState.player_profile.height_in = 74.5
	GameState.player_profile.bust = 0.82
	GameState.player_profile.cock_length_in = 9.4
	GameState.player_profile.ball_size = 0.88
	GameState.player_profile.pregnant = true
	GameState.player_profile.preg_days = 4.5
	GameState.player_profile.preg_partner = "Mara"
	GameState.scrap = 77
	GameState.day = 5
	GameState.level_index = 1
	GameState.unlock_weapon("shotgun")
	GameState.weapon_upgrades["shotgun"] = 2

	var tmp_path := "user://blightfall_test_save.json"
	_check(GameState.save_game(tmp_path), "save_game writes JSON cleanly")
	GameState.reset_new_run()
	_check(GameState.scrap != 77, "reset_new_run clears state before load")
	_check(GameState.load_game(tmp_path), "load_game reads JSON cleanly")
	_check(GameState.player_profile.display_name == "TestHero", "Loaded player name matches")
	_check(absf(GameState.player_profile.height_in - 74.5) < 0.01, "Loaded height matches")
	_check(absf(GameState.player_profile.cock_length_in - 9.4) < 0.01, "Loaded cock length matches")
	_check(GameState.player_profile.pregnant and absf(GameState.player_profile.preg_days - 4.5) < 0.01, "Loaded pregnancy matches")
	_check(GameState.scrap == 77 and GameState.day == 5 and GameState.level_index == 1, "Loaded scrap/day/level match")
	_check(GameState.has_weapon("shotgun") and int(GameState.weapon_upgrades["shotgun"]) == 2, "Loaded weapon unlocks & upgrades match")

func _test_levels_and_day_night() -> void:
	_check(LevelData.get_level_count() >= 2, "At least 2 levels exist")
	for idx in LevelData.get_level_count():
		var d := LevelData.get_level(idx)
		_check(d["solids"].size() > 0 and d["one_ways"].size() >= 6 and d["ladders"].size() >= 3, "Level %d has solids, one-ways, and ladders" % idx)
		_check(d["undead"].size() >= 6 and d["living_npcs"].size() >= 2, "Level %d has undead and living 21+ NPCs" % idx)
		_check(float(d["safehouse_x"]) > 2500.0, "Level %d has safehouse exit" % idx)

	# Night wave spawning
	GameState.reset_new_run()
	GameState.time_of_day = 22.0
	var wl := WorldLevel.new()
	add_child(wl)
	wl.load_level(0)
	var before_u := wl.undead_list.size()
	wl.night_wave_timer = 0.01
	wl.step_world(0.05, {})
	_check(wl.undead_list.size() > before_u, "Night cycle spawns additional undead wave")
	wl.queue_free()
