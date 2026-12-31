extends Control

const OUT_DIR := "res://screenshots-v03"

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
	# 1. Character Creator (2.5D mature adult look + multi-layer survivor wardrobe)
	var prof := BodyProfile.make_default_player()
	prof.display_name = "Vex"
	prof.sex_anatomy = "futa"
	prof.ensure_anatomy_consistency()
	prof.bust = 0.72
	prof.hips = 0.74
	prof.top_style = "crop"
	prof.bottom_style = "shorts"
	prof.underwear_style = "lace"
	prof.hair_style = "long"
	app.title_screen.visible = false
	app.character_creator.open_with(prof)
	await _snap("01_character_creator_v03.png")
	app.character_creator.visible = false

	# Enter live gameplay world
	GameState.reset_new_run(prof)
	app._enter_gameplay(false)
	for _i in 12:
		await get_tree().process_frame

	# 2. In-world Knockdown (player collapsed on map, live camera, compact bottom bar — NO full-screen modal!)
	GameState.last_knockdown_source = "undead"
	app.world_level.player.knockdown_pending = true
	app.knockdown_overlay.show_knockdown("undead")
	await _snap("02_inworld_knockdown_v03.png")
	app.knockdown_overlay.visible = false
	app.world_level.player.knockdown_pending = false

	# Spawn Elena (living 21+ human futa partner — tests Bug #2 human consistency & Bug #1 Futa x Futa single-act!)
	var elena_prof := BodyProfile.generate_npc(77, false, "seducer", "elena_v03")
	elena_prof.display_name = "Elena"
	elena_prof.sex_anatomy = "futa"
	elena_prof.ensure_anatomy_consistency()
	elena_prof.bust = 0.78
	elena_prof.hips = 0.76
	elena_prof.hair_style = "ponytail"
	GameState.register_living_npc(elena_prof)
	var elena_npc := LivingNpc.new(elena_prof, app.world_level.player.pos + Vector2(36, 0))
	app.world_level.living_npcs.append(elena_npc)

	# 3. In-world Buildup & Edging HUD (zoomed live camera, compact HUD strips, no modal box!)
	app._start_consensual_scene(elena_npc)
	app.scene_overlay.undress_stage = 2
	app.scene_overlay.arousal = 0.76
	app.scene_overlay.edge_meter = 68.0
	app.scene_overlay.holding_back = true
	app.scene_overlay._btn_edge.text = "HOLDING BACK..."
	app.scene_overlay.select_position("doggy")
	for _i in 24:
		app.scene_overlay.step_scene(0.033)
		await get_tree().process_frame
	await _snap("03_inworld_buildup_edging_v03.png")

	# 4. In-world Fluid Climax + Corrected Single-Act Futa x Futa Conception ("ELENA KNOCKED UP!")
	app.scene_overlay.undress_stage = 3
	app.scene_overlay.select_position("missionary")
	app.scene_overlay.giver_role = "player"
	app.scene_overlay.trigger_climax("inside")
	for _i in 18:
		app.scene_overlay.step_scene(0.033)
		await get_tree().process_frame
	await _snap("04_inworld_fluid_futa_conception_v03.png")
	app.scene_overlay.trigger_safeword_or_stop()

	# 5. Safehouse CNC Pact Negotiation UI
	app.cnc_negotiation_overlay.open_for_partner(elena_prof.id, elena_prof.display_name)
	await _snap("05_cnc_negotiation_v03.png")
	app.cnc_negotiation_overlay._on_confirm()
	app.safehouse_menu.visible = false

	# 6. In-world CNC Ambush Takedown (pinned pose on live map + big SAFEWORD: RED + Struggle meter!)
	var pact := GameState.get_cnc_pact(elena_prof.id)
	app._on_cnc_ambush_triggered(elena_npc, pact)
	app.scene_overlay.tap_struggle()
	app.scene_overlay.tap_struggle()
	app.scene_overlay.tap_struggle()
	for _i in 20:
		app.scene_overlay.step_scene(0.033)
		await get_tree().process_frame
	await _snap("06_inworld_cnc_ambush_struggle_v03.png")
