extends Control
class_name CharacterCreator

signal confirmed(profile: BodyProfile)
signal cancelled

var working_profile: BodyProfile = BodyProfile.make_default_player()
var _portrait: PortraitCanvas
var _summary: Label
var _name_edit: LineEdit
var _male_btn: Button
var _female_btn: Button
var _futa_btn: Button
var _species_btn: Button
var _clothed_btn: Button
var _sliders: Dictionary = {}
var _skin_idx: int = 1
var _hair_idx: int = 1
var _outfit_idx: int = 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_sync_from_profile()

func open_with(profile: BodyProfile) -> void:
	working_profile = BodyProfile.from_dict(profile.to_dict())
	visible = true
	_sync_from_profile()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.08, 0.10, 0.98)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 22)
	margin.add_child(root)

	# Left preview column
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(360, 0)
	UIKit.style_panel(left_panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	root.add_child(left_panel)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_v)

	left_v.add_child(UIKit.make_label("SURVIVOR CREATOR (18+)", 20, UIKit.ACCENT))

	_portrait = PortraitCanvas.new()
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_v.add_child(_portrait)

	_summary = UIKit.make_label("", 13, UIKit.TEXT_MUTED)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_v.add_child(_summary)

	var preview_btns := HBoxContainer.new()
	preview_btns.add_theme_constant_override("separation", 8)
	left_v.add_child(preview_btns)

	_clothed_btn = UIKit.make_button("Preview: Clothed", Color(0.26, 0.28, 0.34), Vector2(150, 40), 14)
	_clothed_btn.pressed.connect(func():
		_portrait.clothed = not _portrait.clothed
		_clothed_btn.text = "Preview: Clothed" if _portrait.clothed else "Preview: Unclothed"
		_portrait.queue_redraw()
	)
	preview_btns.add_child(_clothed_btn)

	var rand_btn := UIKit.make_button("Randomize", Color(0.38, 0.28, 0.22), Vector2(130, 40), 14)
	rand_btn.pressed.connect(_randomize_body)
	preview_btns.add_child(rand_btn)
	var rot_btn := UIKit.make_button("Rotate: 3/4", Color(0.24, 0.34, 0.40), Vector2(105, 40), 13)
	rot_btn.pressed.connect(func() -> void:
		var v := _portrait.cycle_view_angle()
		rot_btn.text = "Rotate: " + ("3/4" if v == "three_quarter" else v.capitalize())
	)
	preview_btns.add_child(rot_btn)

	var ward_row := HBoxContainer.new()
	ward_row.add_theme_constant_override("separation", 6)
	left_v.add_child(ward_row)

	var top_btn := UIKit.make_button("Top", Color(0.24, 0.26, 0.34), Vector2(72, 34), 13)
	top_btn.pressed.connect(func() -> void:
		var idx := BodyProfile.TOP_STYLES.find(working_profile.top_style)
		working_profile.top_style = BodyProfile.TOP_STYLES[(idx + 1) % BodyProfile.TOP_STYLES.size()]
		_sync_from_profile()
	)
	ward_row.add_child(top_btn)

	var bot_btn := UIKit.make_button("Bottom", Color(0.24, 0.26, 0.34), Vector2(82, 34), 13)
	bot_btn.pressed.connect(func() -> void:
		var idx := BodyProfile.BOTTOM_STYLES.find(working_profile.bottom_style)
		working_profile.bottom_style = BodyProfile.BOTTOM_STYLES[(idx + 1) % BodyProfile.BOTTOM_STYLES.size()]
		_sync_from_profile()
	)
	ward_row.add_child(bot_btn)

	var und_btn := UIKit.make_button("Undies", Color(0.32, 0.22, 0.34), Vector2(78, 34), 13)
	und_btn.pressed.connect(func() -> void:
		var idx := BodyProfile.UNDERWEAR_STYLES.find(working_profile.underwear_style)
		working_profile.underwear_style = BodyProfile.UNDERWEAR_STYLES[(idx + 1) % BodyProfile.UNDERWEAR_STYLES.size()]
		_sync_from_profile()
	)
	ward_row.add_child(und_btn)

	var hair_style_btn := UIKit.make_button("Hair", Color(0.30, 0.26, 0.22), Vector2(68, 34), 13)
	hair_style_btn.pressed.connect(func() -> void:
		var idx := BodyProfile.HAIR_STYLES.find(working_profile.hair_style)
		working_profile.hair_style = BodyProfile.HAIR_STYLES[(idx + 1) % BodyProfile.HAIR_STYLES.size()]
		_sync_from_profile()
	)
	ward_row.add_child(hair_style_btn)

	# Right sliders column
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.style_panel(right_panel, UIKit.PANEL_BG, UIKit.BORDER, 12)
	root.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_v)

	# Top row: Name + Explicit M / F / Futa Identity Picker
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	right_v.add_child(top_row)

	top_row.add_child(UIKit.make_label("Name:", 15))
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(140, 38)
	_name_edit.text_changed.connect(func(t: String):
		working_profile.display_name = t.strip_edges() if t.strip_edges() != "" else "Survivor"
		_update_preview()
	)
	top_row.add_child(_name_edit)

	_male_btn = UIKit.make_button("Male", Color(0.24, 0.30, 0.42), Vector2(88, 38), 14)
	_male_btn.pressed.connect(func(): _set_anatomy("male"))
	top_row.add_child(_male_btn)

	_female_btn = UIKit.make_button("Female", Color(0.38, 0.24, 0.36), Vector2(96, 38), 14)
	_female_btn.pressed.connect(func(): _set_anatomy("female"))
	top_row.add_child(_female_btn)

	_futa_btn = UIKit.make_button("Futa", Color(0.42, 0.26, 0.46), Vector2(88, 38), 14)
	_futa_btn.pressed.connect(func(): _set_anatomy("futa"))
	top_row.add_child(_futa_btn)

	_species_btn = UIKit.make_button("Species: Human", Color(0.26, 0.32, 0.30), Vector2(145, 38), 14)
	_species_btn.pressed.connect(_cycle_species)
	top_row.add_child(_species_btn)

	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 10)
	right_v.add_child(color_row)

	var skin_btn := UIKit.make_button("Skin / Fur Tone", Color(0.36, 0.28, 0.24), Vector2(150, 36), 14)
	skin_btn.pressed.connect(func():
		var pal := BodyProfile.FUR_PALETTE if working_profile.species != BodyProfile.SPECIES_HUMAN else BodyProfile.SKIN_PALETTE
		_skin_idx = (_skin_idx + 1) % pal.size()
		working_profile.skin_color = pal[_skin_idx]
		_update_preview()
	)
	color_row.add_child(skin_btn)

	var hair_btn := UIKit.make_button("Hair Color", Color(0.28, 0.26, 0.28), Vector2(130, 36), 14)
	hair_btn.pressed.connect(func():
		_hair_idx = (_hair_idx + 1) % BodyProfile.HAIR_PALETTE.size()
		working_profile.hair_color = BodyProfile.HAIR_PALETTE[_hair_idx]
		_update_preview()
	)
	color_row.add_child(hair_btn)

	var out_btn := UIKit.make_button("Outfit Color", Color(0.24, 0.30, 0.28), Vector2(130, 36), 14)
	out_btn.pressed.connect(func():
		_outfit_idx = (_outfit_idx + 1) % BodyProfile.OUTFIT_PALETTE.size()
		working_profile.outfit_color = BodyProfile.OUTFIT_PALETTE[_outfit_idx]
		_update_preview()
	)
	color_row.add_child(out_btn)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_child(grid)

	_add_slider(grid, "height_in", "Height (in)", 58.0, 82.0, 0.5)
	_add_slider(grid, "build", "Build / Weight", 0.0, 1.0, 0.02)
	_add_slider(grid, "muscle", "Muscle", 0.0, 1.0, 0.02)
	_add_slider(grid, "bust", "Bust", 0.0, 1.0, 0.02)
	_add_slider(grid, "hips", "Hips", 0.0, 1.0, 0.02)
	_add_slider(grid, "butt", "Butt", 0.0, 1.0, 0.02)
	_add_slider(grid, "cock_length_in", "Length (in)", 4.5, 13.0, 0.1)
	_add_slider(grid, "cock_girth_in", "Girth (in)", 4.0, 8.5, 0.1)
	_add_slider(grid, "ball_size", "Ball Size", 0.2, 1.0, 0.02)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	right_v.add_child(bottom)

	var back_btn := UIKit.make_button("Back", Color(0.26, 0.24, 0.26), Vector2(140, 48), 16)
	back_btn.pressed.connect(func():
		visible = false
		cancelled.emit()
	)
	bottom.add_child(back_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp)

	var start_btn := UIKit.make_button("Start Survival →", UIKit.SAFE, Vector2(220, 48), 18)
	start_btn.pressed.connect(func():
		working_profile.ensure_anatomy_consistency()
		visible = false
		confirmed.emit(working_profile)
	)
	bottom.add_child(start_btn)

func _add_slider(parent: Control, key: String, title: String, min_v: float, max_v: float, step_v: float) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)

	var lbl := UIKit.make_label(title, 14, UIKit.TEXT_MAIN)
	box.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.custom_minimum_size = Vector2(220, 26)
	sl.value_changed.connect(func(v: float):
		working_profile.set(key, v)
		lbl.text = "%s: %.1f" % [title, v] if max_v > 2.0 else "%s: %d%%" % [title, int(round(v * 100.0))]
		_update_preview()
	)
	box.add_child(sl)
	_sliders[key] = {"slider": sl, "label": lbl, "title": title, "max_v": max_v, "box": box}

func _set_anatomy(anat: String) -> void:
	working_profile.sex_anatomy = anat
	if anat == "male" and working_profile.bust > 0.25:
		working_profile.bust = 0.08
	elif anat != "male" and working_profile.bust < 0.2:
		working_profile.bust = 0.56
	working_profile.ensure_anatomy_consistency()
	_sync_from_profile()

func _cycle_species() -> void:
	if not Settings.furries_enabled:
		working_profile.species = BodyProfile.SPECIES_HUMAN
		_sync_from_profile()
		return
	var all_sp: Array[String] = [BodyProfile.SPECIES_HUMAN]
	for s in BodyProfile.FURRY_SPECIES:
		all_sp.append(s)
	var idx := all_sp.find(working_profile.species)
	working_profile.species = all_sp[(idx + 1) % all_sp.size()]
	var pal := BodyProfile.FUR_PALETTE if working_profile.species != BodyProfile.SPECIES_HUMAN else BodyProfile.SKIN_PALETTE
	working_profile.skin_color = pal[0]
	_sync_from_profile()

func _randomize_body() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var np := BodyProfile.generate_npc(rng.randi(), Settings.furries_enabled, "player", "player")
	np.display_name = working_profile.display_name
	np.age = 24
	working_profile = np
	_sync_from_profile()

func _sync_from_profile() -> void:
	_name_edit.text = working_profile.display_name
	_male_btn.text = "● Male" if working_profile.sex_anatomy == "male" else "Male"
	_female_btn.text = "● Female" if working_profile.sex_anatomy == "female" else "Female"
	_futa_btn.text = "● Futa" if working_profile.sex_anatomy == "futa" else "Futa"
	_species_btn.text = "Species: %s" % working_profile.species.capitalize()
	_species_btn.disabled = not Settings.furries_enabled
	var show_cock := working_profile.has_penis()
	for k in _sliders.keys():
		var entry: Dictionary = _sliders[k]
		var sl: HSlider = entry["slider"]
		var lbl: Label = entry["label"]
		var title: String = entry["title"]
		var max_v: float = entry["max_v"]
		var box: Control = entry["box"]
		if k in ["cock_length_in", "cock_girth_in", "ball_size"]:
			box.visible = show_cock
		var val := float(working_profile.get(k))
		sl.set_value_no_signal(clampf(val, sl.min_value, sl.max_value))
		lbl.text = "%s: %.1f" % [title, val] if max_v > 2.0 else "%s: %d%%" % [title, int(round(val * 100.0))]
	_update_preview()

func _update_preview() -> void:
	_portrait.profile = working_profile
	_portrait.queue_redraw()
	_summary.text = "%s · Identity: %s (unique endgame)" % [working_profile.summary_line(), working_profile.sex_anatomy.capitalize()]
