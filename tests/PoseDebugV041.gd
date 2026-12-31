extends Control

const OUT_DIR := "res://screenshots-v041/debug"
var _mode: String = "creator"
var _giver: BodyProfile
var _recv: BodyProfile

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	Settings.furries_enabled = false

	_giver = BodyProfile.make_default_player()
	_giver.display_name = "Vex"
	_giver.sex_anatomy = "futa"
	_giver.ensure_anatomy_consistency()
	_giver.bust = 0.72; _giver.hips = 0.74; _giver.butt = 0.70
	_giver.top_style = "crop"; _giver.bottom_style = "shorts"; _giver.hair_style = "long"

	_recv = BodyProfile.generate_npc(77, false, "seducer", "elena_dbg")
	_recv.display_name = "Elena"
	_recv.sex_anatomy = "female"
	_recv.ensure_anatomy_consistency()
	_recv.bust = 0.76; _recv.hips = 0.78; _recv.butt = 0.74; _recv.hair_style = "ponytail"

	CharacterRig.debug_draw_bones = true
	await _snap("debug_creator_3views.png")
	_mode = "positions"
	queue_redraw()
	await _snap("debug_all_5_positions.png")
	CharacterRig.debug_draw_bones = false
	get_tree().quit(0)

func _snap(fname: String) -> void:
	for _i in 6:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + fname))
	print("Saved debug: ", fname)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.10, 0.14))
	if _mode == "creator":
		var views := ["front", "three_quarter", "side"]
		for i in 3:
			var r := Rect2(20.0 + float(i) * 415.0, 20.0, 395.0, 680.0)
			BodyDrawer.draw_portrait(self, r, _giver, true, 0.0, 0.0, null, 0, views[i])
			draw_rect(r, Color(0.45, 0.45, 0.55), false, 2.0)
	else:
		# 5 positions in 3+2 grid with 3.4x close-up zoom!
		var positions := ScenePoseAnimator.POSITIONS
		var zoom := 3.4
		CharacterRig.outline_zoom_inv = 1.0 / zoom
		for i in positions.size():
			var col := i % 3
			var row := i / 3
			var cell := Rect2(14.0 + float(col) * 422.0, 14.0 + float(row) * 350.0, 410.0, 336.0)
			draw_rect(cell, Color(0.14, 0.14, 0.19))
			draw_rect(cell, Color(0.55, 0.45, 0.62), false, 2.0)
			var anchor := Vector2(cell.position.x + cell.size.x * 0.48, cell.position.y + cell.size.y * 0.80)
			draw_set_transform(anchor, 0.0, Vector2(zoom, zoom))
			BodyDrawer.draw_inworld_scene(
				self, Vector2.ZERO, _giver, _recv, "player", positions[i],
				1.15, 0.82, 0.65, false, 3, null, null, null, positions[i] == "pinned"
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		CharacterRig.outline_zoom_inv = 1.0
