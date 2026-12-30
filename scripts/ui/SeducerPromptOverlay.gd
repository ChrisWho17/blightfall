extends Control
class_name SeducerPromptOverlay

signal accepted(npc: LivingNpc)
signal declined(npc: LivingNpc)

var current_npc: LivingNpc = null
var _portrait: PortraitCanvas
var _title: Label
var _stats: Label
var _line: Label
var _warn: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.68)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 390)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	center.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	panel.add_child(hbox)

	_portrait = PortraitCanvas.new()
	_portrait.custom_minimum_size = Vector2(210, 350)
	hbox.add_child(_portrait)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	hbox.add_child(vbox)

	_title = UIKit.make_label("Living Survivor Proposition", 22, UIKit.ACCENT)
	vbox.add_child(_title)

	_stats = UIKit.make_label("", 14, UIKit.TEXT_MUTED)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_stats)

	_line = UIKit.make_label("", 17, UIKit.TEXT_MAIN)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_line)

	_warn = UIKit.make_label("Trade-off: Time passes, stamina is spent, and nearby undead keep closing in. Stop is always instant.", 13, Color(0.94, 0.72, 0.42))
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_warn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	vbox.add_child(btns)

	var yes_btn := UIKit.make_button("YES — Accept", UIKit.SAFE, Vector2(180, 50), 17)
	yes_btn.pressed.connect(_on_yes)
	btns.add_child(yes_btn)

	var no_btn := UIKit.make_button("NO — Decline", Color(0.46, 0.24, 0.24), Vector2(180, 50), 17)
	no_btn.pressed.connect(_on_no)
	btns.add_child(no_btn)

func open_for(npc: LivingNpc) -> void:
	if npc == null or not npc.profile.is_living or npc.profile.age < 21:
		return
	current_npc = npc
	_portrait.profile = npc.profile
	_portrait.clothed = true
	_portrait.arousal = 0.35
	_portrait.queue_redraw()
	var role_tag := "Living Raider" if npc.profile.role == "raider_seducer" else "Living Survivor"
	_title.text = "%s (%d · %s)" % [npc.profile.display_name, npc.profile.age, role_tag]
	_stats.text = npc.profile.summary_line()
	_line.text = "\"%s\"" % npc.proposition_line()
	visible = true

func _on_yes() -> void:
	var n := current_npc
	visible = false
	current_npc = null
	if n != null:
		accepted.emit(n)

func _on_no() -> void:
	var n := current_npc
	visible = false
	current_npc = null
	if n != null:
		declined.emit(n)
