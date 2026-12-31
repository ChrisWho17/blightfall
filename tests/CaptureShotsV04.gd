extends Control

const OUT_DIR := "res://screenshots-v04"
var app: MainApp

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Settings.age_verified = true
	Settings.furries_enabled = false
	Settings.cnc_ambush_enabled = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	app = MainApp.new()
	add_child(app)
	UIKit.fill_parent(app)
	await _run_captures()
	get_tree().quit(0)

func _snap(filename: String) -> void:
	for _i in 6:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var full := ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(full)
	print("Saved: ", full)

func _run_captures() -> void:
	# 1. Character Creator (large 3/4 rig preview + live breathing)
	var prof := BodyProfile.make_default_player()
	prof.display_name = "Vex"
	prof.sex_anatomy = "futa"
	prof.ensure_anatomy_consistency()
	prof.bust = 0.74
	prof.hips = 0.76
	prof.butt = 0.72
	prof.top_style = "crop"
	prof.bottom_style = "shorts"
	prof.underwear_style = "lace"
	prof.hair_style = "long"
	app.title_screen.visible = false
	app.character_creator.open_with(prof)
	await _snap("01_creator_v04.png")
	app.character_creator.visible = false

	# Enter live gameplay world (DAY)
	GameState.reset_new_run(prof)
	GameState.time_of_day = 10.5
	app._enter_gameplay(false)
	app.world_level.player.pos.x = 420.0
	for _i in 12:
		await get_tree().process_frame
	await _snap("02_world_day_v04.png")

	# 3. World Exploration (NIGHT — stars, lit windows, warm streetlamp cones!)
	GameState.time_of_day = 22.5
	for _i in 8:
		await get_tree().process_frame
	await _snap("03_world_night_v04.png")

	# 4. Undead Combat (rotting 17-bone undead rigs + gunfire muzzle flash)
	GameState.time_of_day = 17.5 # atmospheric dusk lighting
	var ppos := app.world_level.player.pos
	app.world_level.undead_list.clear()
	var u1 := UndeadEnemy.new("shambler", Vector2(ppos.x + 150.0, ppos.y))
	u1.facing = -1.0; u1.hp = 42.0
	var u2 := UndeadEnemy.new("runner", Vector2(ppos.x + 250.0, ppos.y))
	u2.facing = -1.0; u2.lunge_timer = 0.3
	var u3 := UndeadEnemy.new("brute", Vector2(ppos.x + 360.0, ppos.y))
	u3.facing = -1.0
	app.world_level.undead_list.append_array([u1, u2, u3])
	app.world_level.player.facing = 1.0
	app.world_level.player.muzzle_flash = 0.12
	app.world_level.bullets.append({"pos": ppos + Vector2(105.0, -44.0), "vel": Vector2(720.0, 0.0), "from_player": true, "damage": 20.0, "life": 0.5})
	for _i in 4:
		await get_tree().process_frame
	await _snap("04_undead_combat_v04.png")
	app.world_level.player.muzzle_flash = 0.0
	app.world_level.bullets.clear()

	# 5. In-World Knockdown (collapsed skeletal pose on textured road + compact bottom bar)
	GameState.last_knockdown_source = "undead"
	app.world_level.player.knockdown_pending = true
	app.knockdown_overlay.show_knockdown("undead")
	await _snap("05_inworld_knockdown_v04.png")
	app.knockdown_overlay.visible = false
	app.world_level.player.knockdown_pending = false
	app.world_level.undead_list.clear()

	# Spawn Elena (living 21+ human futa partner)
	var elena_prof := BodyProfile.generate_npc(77, false, "seducer", "elena_v04")
	elena_prof.display_name = "Elena"
	elena_prof.sex_anatomy = "futa"
	elena_prof.ensure_anatomy_consistency()
	elena_prof.bust = 0.78
	elena_prof.hips = 0.78
	elena_prof.butt = 0.76
	elena_prof.hair_style = "ponytail"
	GameState.register_living_npc(elena_prof)
	var elena_npc := LivingNpc.new(elena_prof, app.world_level.player.pos + Vector2(30, 0))
	app.world_level.living_npcs.append(elena_npc)

	# 6. In-World Consensual Scene Close-Up (4.4x zoomed camera, curved shaded anatomy, gripping IK hands, climax fluid, slim HUD!)
	GameState.time_of_day = 18.8 # warm dusk glow
	app._start_consensual_scene(elena_npc)
	app.scene_overlay.undress_stage = 3
	app.scene_overlay.select_position("doggy")
	app.scene_overlay.arousal = 0.88
	app.scene_overlay.edge_meter = 74.0
	app.scene_overlay.giver_role = "player"
	app.scene_overlay.trigger_climax("inside")
	# Let camera smoothly zoom all the way to 4.4x!
	for _i in 35:
		app.scene_overlay.step_scene(0.033)
		await get_tree().process_frame
	await _snap("06_inworld_scene_closeup_v04.png")
	app.scene_overlay.trigger_safeword_or_stop()

	# 7. In-World CNC Ambush Pinned Scene Close-Up (replaces Chris's v0.3 screenshot!)
	var pact := CncPact.new()
	pact.partner_id = elena_prof.id
	pact.partner_name = elena_prof.display_name
	pact.allowed_positions = ["pinned", "doggy", "missionary", "cowgirl", "standing"]
	pact.roughness = 2
	pact.allow_inside = true
	pact.allow_pregnancy = true
	pact.safeword = "RED"
	pact.remaining_days = 4.0
	pact.player_agreed = true
	pact.partner_agreed = true
	pact.active = true
	GameState.set_cnc_pact(pact)

	app._on_cnc_ambush_triggered(elena_npc, pact)
	app.scene_overlay.undress_stage = 3
	app.scene_overlay.arousal = 0.62
	app.scene_overlay.tap_struggle()
	app.scene_overlay.tap_struggle()
	app.scene_overlay.tap_struggle()
	for _i in 35:
		app.scene_overlay.step_scene(0.033)
		await get_tree().process_frame
	await _snap("07_inworld_cnc_struggle_v04.png")
