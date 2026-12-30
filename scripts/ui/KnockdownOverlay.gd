extends Control
class_name KnockdownOverlay

signal restart_chosen
signal consequences_chosen

var _info_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.02, 0.03, 0.78)
	add_child(dim)

	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 340)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.DANGER, 14)
	c.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	v.add_child(UIKit.make_label("KNOCKED DOWN!", 28, UIKit.DANGER))

	_info_lbl = UIKit.make_label("Your health hit zero. Choose how to continue:\n\n• Restart: Respawn at your last safehouse checkpoint with full HP.\n• Accept Consequences: Wake up with a non-sexual survival setback (lose loot/ammo with an Injured debuff, or wake up in the Oakridge raider holding pen and escape to reclaim your gear stash).\n\nDefeat never triggers a sexual scene or pregnancy.", 15, UIKit.TEXT_MAIN)
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)

	var restart_btn := UIKit.make_button("Restart at Checkpoint", UIKit.SAFE, Vector2(260, 52), 16)
	restart_btn.pressed.connect(func():
		visible = false
		restart_chosen.emit()
	)
	btns.add_child(restart_btn)

	var cons_btn := UIKit.make_button("Accept Consequences", Color(0.68, 0.36, 0.18), Vector2(260, 52), 16)
	cons_btn.pressed.connect(func():
		visible = false
		consequences_chosen.emit()
	)
	btns.add_child(cons_btn)

func open() -> void:
	visible = true
