extends Control
class_name KnockdownOverlay

# Compact in-world knockdown HUD bar — NO full-screen splash or opaque modal!
# The live game world stays visible behind this bar with the player collapsed on the map.
signal restart_chosen()
signal accept_consequences_chosen()

var is_fullscreen_modal: bool = false
var _title: Label
var _desc: Label
var _btn_restart: Button
var _btn_accept: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	# Compact floating bottom-center HUD bar (not a full-screen panel!)
	var bar := PanelContainer.new()
	bar.name = "InWorldKnockdownBar"
	bar.anchor_left = 0.24
	bar.anchor_right = 0.76
	bar.anchor_top = 0.74
	bar.anchor_bottom = 0.96
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	UIKit.style_panel(bar, Color(0.08, 0.06, 0.07, 0.88), Color(0.88, 0.30, 0.30))
	add_child(bar)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	bar.add_child(vbox)

	_title = UIKit.make_label("KNOCKED DOWN", 20, Color(0.98, 0.42, 0.40))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title)

	_desc = UIKit.make_label("", 13, Color(0.90, 0.88, 0.86))
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_desc)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vbox.add_child(row)

	_btn_restart = UIKit.make_button("Restart at Checkpoint", Color(0.18, 0.46, 0.30), Vector2(110, 40), 14)
	_btn_restart.pressed.connect(func() -> void:
		AudioSynth.play("ui_click")
		visible = false
		restart_chosen.emit()
	)
	row.add_child(_btn_restart)

	_btn_accept = UIKit.make_button("Accept Consequences (Non-Sexual)", Color(0.56, 0.26, 0.20), Vector2(110, 40), 14)
	_btn_accept.pressed.connect(func() -> void:
		AudioSynth.play("ui_click")
		visible = false
		accept_consequences_chosen.emit()
	)
	row.add_child(_btn_accept)

func show_knockdown(source: String) -> void:
	if source == "raider":
		_title.text = "DOWNED BY RAIDERS"
		_desc.text = "Restart at your last checkpoint, or accept non-sexual capture in the Oakridge raider holding pen (escape to recover gear)."
		_btn_accept.text = "Accept Capture (Non-Sexual)"
	else:
		_title.text = "OVERWHELMED BY UNDEAD"
		_desc.text = "Restart at your last checkpoint, or wake up injured at the nearest safehouse with minor ammo/loot loss (strictly non-sexual)."
		_btn_accept.text = "Accept Injury (Non-Sexual)"
	visible = true
