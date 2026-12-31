extends Control

const OUT_DIR := "res://screenshots-v041"
var app: MainApp

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Settings.age_verified = true
	Settings.furries_enabled = false
	Settings.cnc_ambush_enabled = true
	CharacterRig.debug_draw_bones = false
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
	var prof := BodyProfile.make_default_player()
	prof.display_name = "Vex"
	prof.sex_anatomy = "futa"
	prof.ensure_anatomy_consistency()
	prof.bust = 0.72; prof.hips = 0.74; prof.butt = 0.70
	prof.top_style = "crop"; prof.bottom_style = "shorts"; prof.hair_style = "long"

	# 1-3. Creator in all 3 rotations (Front, 3/4, Side)
	app.title_screen.visible = false
	app.character_creator.open_with(prof)
	app.character_creator._portrait.view_angle_idx = 0
	await _snap("01_creator_front_v041.png")
	app.character_creator._portrait.view_angle_idx = 1
	await _snap("02_creator_34_v041.png")
	app.character_creator._portrait.view_angle_idx = 2
	await _snap("03_creator_side_v041.png")
	app.character_creator.visible = false

	# Enter world & take world regression screenshot
	GameState.reset_new_run(prof)
	GameState.time_of_day = 10.5
	app._enter_gameplay(false)
	app.world_level.player.pos.x = 420.0
	for _i in 10:
		await get_tree().process_frame
	await _snap("10_world_regression_v041.png")

	# Spawn Elena (living 21+ human female partner)
	var elena_prof := BodyProfile.generate_npc(77, false, "seducer", "elena_v041")
	elena_prof.display_name = "Elena"
	elena_prof.sex_anatomy = "female"
	elena_prof.ensure_anatomy_consistency()
	elena_prof.bust = 0.76; elena_prof.hips = 0.78; elena_prof.butt = 0.74; elena_prof.hair_style = "ponytail"
	GameState.register_living_npc(elena_prof)
	var elena_npc := LivingNpc.new(elena_prof, app.world_level.player.pos + Vector2(28, 0))
	app.world_level.living_npcs.append(elena_npc)

	# 4-8. All 5 positions in close-up in-world
	GameState.time_of_day = 18.8
	app._start_consensual_scene(elena_npc)
	app.scene_overlay.undress_stage = 3
	app.scene_overlay.arousal = 0.72
	app.scene_overlay.giver_role = "player"
	var pos_files := [
		["missionary", "04_pos_missionary_v041.png"],
		["doggy", "05_pos_doggy_v041.png"],
		["cowgirl", "06_pos_cowgirl_v041.png"],
		["standing", "07_pos_standing_v041.png"],
		["pinned", "08_pos_pinned_v041.png"],
	]
	for pair in pos_files:
		app.scene_overlay.select_position(pair[0])
		app.scene_overlay.phase = 1.15
		for _i in 24:
			app.scene_overlay.step_scene(0.016)
			await get_tree().process_frame
		await _snap(pair[1])
	app.scene_overlay.trigger_safeword_or_stop()

	# 9. In-World CNC Ambush & Struggle HUD (clear nearby undead so auto-stop does not end it before snapshot!)
	app.world_level.undead_list.clear()
	elena_prof.sex_anatomy = "futa"; elena_prof.ensure_anatomy_consistency()
	var pact := CncPact.new()
	pact.partner_id = elena_prof.id; pact.partner_name = elena_prof.display_name
	pact.allowed_positions = ["pinned", "doggy", "missionary", "cowgirl", "standing"]
	pact.roughness = 2; pact.allow_inside = true; pact.allow_pregnancy = true
	pact.safeword = "RED"; pact.remaining_days = 4.0
	pact.player_agreed = true; pact.partner_agreed = true; pact.active = true
	GameState.set_cnc_pact(pact)

	app._on_cnc_ambush_triggered(elena_npc, pact)
	app.scene_overlay.undress_stage = 3
	app.scene_overlay.arousal = 0.65
	app.scene_overlay.tap_struggle()
	app.scene_overlay.tap_struggle()
	app.scene_overlay.tap_struggle()
	for _i in 30:
		app.scene_overlay.step_scene(0.016)
		await get_tree().process_frame
	await _snap("09_cnc_struggle_v041.png")
