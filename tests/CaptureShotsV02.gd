extends Control

const OUT_DIR := "/workspace/blightfall/screenshots-v02"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	Settings.age_verified = true
	Settings.jiggle_enabled = true
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var app: MainApp = main_scene.instantiate()
	add_child(app)

	# 1. Seamless Map Transition Area (Ashen Boulevard -> St. Jude Triage arch + HUD zone toast)
	GameState.reset_new_run()
	GameState.unlock_weapon("shotgun")
	GameState.active_weapon = "shotgun"
	app._enter_gameplay(false)
	app.world_level.player.pos = Vector2(3630.0, 580.0)
	app.world_level.camera_pos = Vector2(3050.0, 0.0)
	app.world_level.step_world(0.05, {"move_x": 1.0})
	app.world_level.queue_redraw()
	await _snap("01_map_transition.png")

	# 2. Knockdown Prompt (Restart vs Accept Consequences, non-sexual)
	app._on_knockdown_triggered()
	await _snap("02_knockdown_prompt.png")
	app.knockdown_overlay.visible = false

	# 3. Full Animated Consensual Scene (Cowgirl / Doggy with arousal, jiggle, climax fluid & Knocked Up banner)
	var npc: LivingNpc = app.world_level.living_npcs[0]
	app._start_consensual_scene(npc)
	app.scene_overlay.cycle_position() # Cowgirl
	app.scene_overlay.cycle_speed()    # 3x Fast
	app.scene_overlay.phase = 1.2
	app.scene_overlay.player_arousal = 0.88
	app.scene_overlay.npc_arousal = 0.94
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	app.scene_overlay.trigger_climax(1.0, rng, false)
	await _snap("03_animated_scene.png")
	app.scene_overlay.stop_immediately()

	# 4. Endgame Cinematic (Futa Dual Dynasty variant)
	GameState.player_profile.sex_anatomy = "futa"
	GameState.player_profile.pregnant = true
	GameState.player_profile.preg_days = 8.0
	GameState.player_profile.preg_partner = "Elena"
	GameState.partners_impregnated = 2
	GameState.survivors_rescued = 4
	GameState.undead_kills = 19
	GameState.day = 9
	app.endgame_overlay.open_endgame()
	await _snap("04_endgame_cinematic.png")

	print("Captured 4 v0.2 screenshots to " + OUT_DIR)
	get_tree().quit(0)

func _snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	print("Saved " + filename)
