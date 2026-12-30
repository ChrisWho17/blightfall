extends Control

const OUT_DIR := "/workspace/blightfall/screenshots-v01"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	Settings.age_verified = true
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var app: MainApp = main_scene.instantiate()
	add_child(app)

	# 1. Character Creator screenshot
	GameState.reset_new_run()
	app.title_screen.visible = false
	app.character_creator.open_with(GameState.player_profile)
	await _snap("01_character_creator.png")

	# 2. Gameplay (Ashen Boulevard exploring platforms/crates)
	app._on_creator_confirmed(GameState.player_profile)
	app.world_level.player.pos = Vector2(500.0, 445.0)
	app.world_level.step_world(0.05, {"move_x": 1.0})
	app.world_level.queue_redraw()
	await _snap("02_gameplay_city.png")

	# 3. Undead fight (muzzle flash, bullets, shambler + runner in view)
	GameState.unlock_weapon("shotgun")
	GameState.active_weapon = "shotgun"
	app.world_level.player.pos = Vector2(920.0, 580.0)
	app.world_level.player.facing = 1.0
	app.world_level.undead_list[0].pos = Vector2(1070.0, 580.0)
	app.world_level.undead_list[0].hp = 35.0
	app.world_level.undead_list[1].pos = Vector2(1150.0, 580.0)
	app.world_level.undead_list[2].pos = Vector2(1240.0, 580.0)
	app.world_level.step_world(0.02, {"shoot_held": true})
	app.world_level.queue_redraw()
	await _snap("03_undead_fight.png")

	# 4. Seducer proposition prompt
	var npc: LivingNpc = app.world_level.living_npcs[0]
	app.world_level.player.pos = npc.pos - Vector2(45.0, 0.0)
	app._on_seducer_proposition(npc)
	await _snap("04_seducer_prompt.png")

	print("Captured 4 screenshots to " + OUT_DIR)
	get_tree().quit(0)

func _snap(filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + "/" + filename)
	print("Saved " + filename)
