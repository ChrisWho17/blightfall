extends Control
class_name SafehouseMenu

signal closed
signal request_cnc_negotiation(partner_id: String, partner_name: String)

var _info_lbl: Label
var _upgrade_box: VBoxContainer
var _notice_lbl: Label
var _cnc_row: HBoxContainer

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

	v.add_child(UIKit.make_label("SAFEHOUSE CHECKPOINT & WORKBENCH", 22, UIKit.SAFE))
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
		GameState.injured_hours = 0.0
		GameState.stamina = GameState.max_stamina
		GameState.advance_time(6.0)
		_notice_lbl.text = "Rested 6 hours. Full HP, Stamina & injuries recovered."
		_refresh()
	)
	craft_row.add_child(rest_btn)

	var ward_row := HBoxContainer.new()
	ward_row.add_theme_constant_override("separation", 8)
	v.add_child(ward_row)
	ward_row.add_child(UIKit.make_label("Wardrobe:", 14, UIKit.ACCENT))
	var top_b := UIKit.make_button("Cycle Top", Color(0.28, 0.28, 0.36), Vector2(115, 36), 13)
	top_b.pressed.connect(func() -> void:
		var idx := BodyProfile.TOP_STYLES.find(GameState.player_profile.top_style)
		GameState.player_profile.top_style = BodyProfile.TOP_STYLES[(idx + 1) % BodyProfile.TOP_STYLES.size()]
		_notice_lbl.text = "Top changed to: " + GameState.player_profile.top_style
	)
	ward_row.add_child(top_b)
	var bot_b := UIKit.make_button("Cycle Bottoms", Color(0.28, 0.28, 0.36), Vector2(130, 36), 13)
	bot_b.pressed.connect(func() -> void:
		var idx := BodyProfile.BOTTOM_STYLES.find(GameState.player_profile.bottom_style)
		GameState.player_profile.bottom_style = BodyProfile.BOTTOM_STYLES[(idx + 1) % BodyProfile.BOTTOM_STYLES.size()]
		_notice_lbl.text = "Bottoms changed to: " + GameState.player_profile.bottom_style
	)
	ward_row.add_child(bot_b)
	var und_b := UIKit.make_button("Cycle Underwear", Color(0.32, 0.24, 0.36), Vector2(140, 36), 13)
	und_b.pressed.connect(func() -> void:
		var idx := BodyProfile.UNDERWEAR_STYLES.find(GameState.player_profile.underwear_style)
		GameState.player_profile.underwear_style = BodyProfile.UNDERWEAR_STYLES[(idx + 1) % BodyProfile.UNDERWEAR_STYLES.size()]
		_notice_lbl.text = "Underwear changed to: " + GameState.player_profile.underwear_style
	)
	ward_row.add_child(und_b)

	_cnc_row = HBoxContainer.new()
	_cnc_row.add_theme_constant_override("separation", 8)
	v.add_child(_cnc_row)

	_notice_lbl = UIKit.make_label("", 14, UIKit.ACCENT)
	v.add_child(_notice_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	v.add_child(bottom)

	var save_btn := UIKit.make_button("Save Checkpoint", Color(0.26, 0.34, 0.28), Vector2(170, 46), 15)
	save_btn.pressed.connect(func():
		if GameState.save_game():
			_notice_lbl.text = "Saved checkpoint & continuous map position!"
	)
	bottom.add_child(save_btn)

	var back_btn := UIKit.make_button("Continue East →", UIKit.SAFE, Vector2(200, 46), 16)
	back_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	bottom.add_child(back_btn)

func open() -> void:
	_notice_lbl.text = "Checkpoint updated. Keep heading east toward the Evac Point."
	_refresh()
	visible = true

func _refresh() -> void:
	_info_lbl.text = "Scrap: %d · Medkits: %d · HP: %d/%d · %s" % [GameState.scrap, GameState.medkits, int(GameState.hp), int(GameState.max_hp), GameState.format_clock()]
	for c in _cnc_row.get_children():
		c.queue_free()
	_cnc_row.add_child(UIKit.make_label("CNC Pact:", 14, Color(0.96, 0.56, 0.68)))
	if GameState.consensual_partner_ids.is_empty():
		_cnc_row.add_child(UIKit.make_label("Complete a consensual scene with a living 21+ partner first.", 13, UIKit.TEXT_MUTED))
	else:
		for pid in GameState.consensual_partner_ids:
			var pname: String = str(pid)
			if GameState.met_npcs.has(pid):
				pname = str(GameState.met_npcs[pid].get("display_name", pid))
			var b := UIKit.make_button("Negotiate CNC: " + pname, Color(0.50, 0.22, 0.36), Vector2(190, 36), 13)
			var cap_id: String = pid
			var cap_name: String = pname
			b.pressed.connect(func() -> void:
				visible = false
				request_cnc_negotiation.emit(cap_id, cap_name)
			)
			_cnc_row.add_child(b)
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
