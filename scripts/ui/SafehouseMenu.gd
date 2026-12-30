extends Control
class_name SafehouseMenu

signal closed
signal next_sector_requested

var _info_lbl: Label
var _upgrade_box: VBoxContainer
var _notice_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 480)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.SAFE, 12)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	v.add_child(UIKit.make_label("SAFEHOUSE WORKBENCH", 22, UIKit.SAFE))
	_info_lbl = UIKit.make_label("", 15, UIKit.TEXT_MAIN)
	v.add_child(_info_lbl)

	_upgrade_box = VBoxContainer.new()
	_upgrade_box.add_theme_constant_override("separation", 8)
	v.add_child(_upgrade_box)

	var craft_row := HBoxContainer.new()
	craft_row.add_theme_constant_override("separation", 10)
	v.add_child(craft_row)

	var ammo_btn := UIKit.make_button("Craft Ammo Pack (8 Scrap)", Color(0.32, 0.28, 0.22), Vector2(215, 44), 14)
	ammo_btn.pressed.connect(func():
		if GameState.craft_ammo():
			_notice_lbl.text = "Crafted ammo (+24 9mm, +8 Shells, +30 SMG)."
			AudioSynth.play("pickup")
			_refresh()
		else:
			_notice_lbl.text = "Need 8 scrap."
	)
	craft_row.add_child(ammo_btn)

	var med_btn := UIKit.make_button("Craft Medkit (12 Scrap)", Color(0.48, 0.22, 0.24), Vector2(205, 44), 14)
	med_btn.pressed.connect(func():
		if GameState.craft_medkit():
			_notice_lbl.text = "Crafted +1 Medkit."
			AudioSynth.play("pickup")
			_refresh()
		else:
			_notice_lbl.text = "Need 12 scrap."
	)
	craft_row.add_child(med_btn)

	var rest_btn := UIKit.make_button("Rest 6h (Heal & Recover)", Color(0.24, 0.36, 0.44), Vector2(210, 44), 14)
	rest_btn.pressed.connect(func():
		GameState.hp = GameState.max_hp
		GameState.stamina = GameState.max_stamina
		GameState.advance_time(6.0)
		_notice_lbl.text = "Rested 6 hours. Full HP & Stamina restored."
		_refresh()
	)
	craft_row.add_child(rest_btn)

	_notice_lbl = UIKit.make_label("", 14, UIKit.ACCENT)
	v.add_child(_notice_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	v.add_child(bottom)

	var save_btn := UIKit.make_button("Save Game", Color(0.26, 0.34, 0.28), Vector2(140, 46), 15)
	save_btn.pressed.connect(func():
		if GameState.save_game():
			_notice_lbl.text = "Game saved!"
	)
	bottom.add_child(save_btn)

	var next_btn := UIKit.make_button("Deploy Next Sector →", UIKit.ACCENT, Vector2(210, 46), 16)
	next_btn.pressed.connect(func():
		visible = false
		next_sector_requested.emit()
	)
	bottom.add_child(next_btn)

	var back_btn := UIKit.make_button("Return to Street", Color(0.24, 0.24, 0.28), Vector2(165, 46), 15)
	back_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	bottom.add_child(back_btn)

func open() -> void:
	_notice_lbl.text = ""
	_refresh()
	visible = true

func _refresh() -> void:
	_info_lbl.text = "Scrap: %d · Medkits: %d · HP: %d/%d · %s" % [GameState.scrap, GameState.medkits, int(GameState.hp), int(GameState.max_hp), GameState.format_clock()]
	for c in _upgrade_box.get_children():
		c.queue_free()
	for wid in WeaponData.ORDER:
		var unlocked := GameState.has_weapon(wid)
		var lvl := int(GameState.weapon_upgrades.get(wid, 0))
		var st := WeaponData.get_stats(wid, lvl)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lbl := UIKit.make_label("%s (Lv %d) — DMG %.0f · MAG %d · RLD %.2fs" % [st["name"], lvl, float(st["damage"]), int(st["mag_size"]), float(st["reload_time"])], 14)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var cost := WeaponData.upgrade_cost(lvl)
		var b := UIKit.make_button("Upgrade (%d Scrap)" % cost if unlocked else "Not Found Yet", Color(0.28, 0.32, 0.40), Vector2(180, 38), 14)
		b.disabled = (not unlocked) or (lvl >= 5) or (GameState.scrap < cost)
		b.pressed.connect(func():
			if GameState.upgrade_weapon(wid):
				_notice_lbl.text = "Upgraded %s to Lv %d!" % [st["name"], lvl + 1]
				AudioSynth.play("pickup")
				_refresh()
		)
		row.add_child(b)
		_upgrade_box.add_child(row)
