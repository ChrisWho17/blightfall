extends Control
class_name JournalOverlay

signal closed

var _player_lbl: Label
var _npc_list: VBoxContainer
var _pact_list: VBoxContainer
var _log_lbl: Label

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
	panel.custom_minimum_size = Vector2(760, 500)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	v.add_child(UIKit.make_label("SURVIVOR STATUS & PREGNANCY JOURNAL", 20, UIKit.ACCENT))
	_player_lbl = UIKit.make_label("", 15, UIKit.TEXT_MAIN)
	_player_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_player_lbl)

	v.add_child(UIKit.make_label("Active CNC Pacts (Revoke Anytime):", 16, Color(0.96, 0.56, 0.68)))
	_pact_list = VBoxContainer.new()
	_pact_list.add_theme_constant_override("separation", 4)
	v.add_child(_pact_list)

	v.add_child(UIKit.make_label("Living Adults Met (21+):", 16, UIKit.SAFE))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)

	_npc_list = VBoxContainer.new()
	_npc_list.add_theme_constant_override("separation", 6)
	sc.add_child(_npc_list)

	_log_lbl = UIKit.make_label("", 13, UIKit.TEXT_MUTED)
	_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_log_lbl)

	var close_btn := UIKit.make_button("Close Journal", Color(0.28, 0.28, 0.32), Vector2(160, 44), 16)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	v.add_child(close_btn)

func open() -> void:
	var p := GameState.player_profile
	var preg_txt := "Not pregnant"
	if p.pregnant:
		preg_txt = "PREGNANT (Day %.1f with %s · Belly %.0f%%)" % [p.preg_days, p.preg_partner, p.belly_size() * 100.0]
	_player_lbl.text = "%s\n%s · Undead Kills: %d · Consensual Scenes: %d\nStatus: %s" % [
		p.summary_line(), GameState.format_clock(), GameState.undead_kills, GameState.scenes_completed, preg_txt
	]
	for c in _pact_list.get_children():
		c.queue_free()
	var active_pacts := GameState.get_active_cnc_pacts()
	if active_pacts.is_empty():
		_pact_list.add_child(UIKit.make_label("No active CNC pacts. Negotiate one at a safehouse with a living 21+ consensual partner.", 13, UIKit.TEXT_MUTED))
	else:
		for pact in active_pacts:
			var prow := HBoxContainer.new()
			prow.add_theme_constant_override("separation", 8)
			var plbl := UIKit.make_label(pact.summary_line(), 13, Color(0.98, 0.82, 0.88))
			plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prow.add_child(plbl)
			var pid: String = pact.partner_id
			var rbtn := UIKit.make_button("Revoke Pact", UIKit.DANGER, Vector2(120, 30), 13)
			rbtn.pressed.connect(func() -> void:
				GameState.revoke_cnc_pact(pid)
				open()
			)
			prow.add_child(rbtn)
			_pact_list.add_child(prow)
	for c in _npc_list.get_children():
		c.queue_free()
	if GameState.met_npcs.is_empty():
		_npc_list.add_child(UIKit.make_label("No living survivors met yet.", 14, UIKit.TEXT_MUTED))
	else:
		for nid in GameState.met_npcs.keys():
			var np := BodyProfile.from_dict(GameState.met_npcs[nid])
			var line := np.summary_line()
			if np.pregnant:
				line += " [PREGNANT Day %.1f by %s · Belly %.0f%%]" % [np.preg_days, np.preg_partner, np.belly_size() * 100.0]
			_npc_list.add_child(UIKit.make_label(line, 14, UIKit.TEXT_MAIN))
	var recent := GameState.journal_log.slice(maxi(0, GameState.journal_log.size() - 4))
	_log_lbl.text = "Recent Log: " + " | ".join(recent)
	visible = true
