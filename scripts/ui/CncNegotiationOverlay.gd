extends Control
class_name CncNegotiationOverlay

# Safehouse CNC Pact Negotiation UI — strictly for living 21+ consensual partners.
# Both player and partner must agree; enforces limits, safeword, and duration.
signal pact_saved(pact: CncPact)
signal closed()

var _partner_id: String = ""
var _partner_name: String = ""
var _pos_checks: Dictionary = {}
var _roughness: int = 2
var _chk_inside: CheckButton
var _chk_preg: CheckButton
var _edit_safeword: LineEdit
var _spin_days: SpinBox
var _lbl_header: Label
var _lbl_status: Label
var _btn_rough_light: Button
var _btn_rough_mod: Button
var _btn_rough_rough: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.80)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.14
	panel.anchor_right = 0.86
	panel.anchor_top = 0.07
	panel.anchor_bottom = 0.93
	UIKit.style_panel(panel, Color(0.09, 0.08, 0.12, 0.97), Color(0.90, 0.44, 0.56))
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	_lbl_header = UIKit.make_label("SAFEHOUSE CNC PACT NEGOTIATION (21+ Consensual Kink)", 22, Color(0.98, 0.82, 0.88))
	v.add_child(_lbl_header)

	var intro := UIKit.make_label(
		"Negotiate an explicit, revocable Consensual Non-Consent (CNC) roleplay pact with a living 21+ partner you have already been with. Undead are never included. Instant SAFEWORD and Auto-Stop (low stamina / nearby threat / limits) are always enforced.",
		13, Color(0.84, 0.86, 0.90)
	)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro)

	# Allowed positions
	v.add_child(UIKit.make_label("Allowed Positions:", 15, Color(0.96, 0.88, 0.72)))
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	v.add_child(prow)
	for pid in ["pinned", "missionary", "doggy", "cowgirl", "standing"]:
		var cb := CheckButton.new()
		cb.text = pid.capitalize()
		cb.button_pressed = true
		prow.add_child(cb)
		_pos_checks[pid] = cb

	# Roughness level
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 10)
	v.add_child(rrow)
	rrow.add_child(UIKit.make_label("Roughness:", 15, Color(0.96, 0.88, 0.72)))
	_btn_rough_light = UIKit.make_button("Light", Color(0.24, 0.34, 0.44), Vector2(110, 34), 14)
	_btn_rough_light.pressed.connect(func() -> void: _set_roughness(1))
	rrow.add_child(_btn_rough_light)
	_btn_rough_mod = UIKit.make_button("Moderate *", Color(0.48, 0.28, 0.42), Vector2(110, 34), 14)
	_btn_rough_mod.pressed.connect(func() -> void: _set_roughness(2))
	rrow.add_child(_btn_rough_mod)
	_btn_rough_rough = UIKit.make_button("Rough", Color(0.56, 0.20, 0.26), Vector2(110, 34), 14)
	_btn_rough_rough.pressed.connect(func() -> void: _set_roughness(3))
	rrow.add_child(_btn_rough_rough)

	# Limits toggles
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 18)
	v.add_child(lrow)
	_chk_inside = CheckButton.new()
	_chk_inside.text = "Finish Inside OK"
	_chk_inside.button_pressed = true
	lrow.add_child(_chk_inside)
	_chk_preg = CheckButton.new()
	_chk_preg.text = "Pregnancy Risk OK"
	_chk_preg.button_pressed = true
	lrow.add_child(_chk_preg)

	# Safeword & Duration
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 14)
	v.add_child(srow)
	srow.add_child(UIKit.make_label("Safeword:", 15, Color(0.98, 0.56, 0.56)))
	_edit_safeword = LineEdit.new()
	_edit_safeword.text = "RED"
	_edit_safeword.custom_minimum_size = Vector2(140, 34)
	srow.add_child(_edit_safeword)
	srow.add_child(UIKit.make_label("Duration (in-game days):", 15, Color(0.86, 0.90, 0.96)))
	_spin_days = SpinBox.new()
	_spin_days.min_value = 1
	_spin_days.max_value = 14
	_spin_days.value = 3
	srow.add_child(_spin_days)

	_lbl_status = UIKit.make_label("Partner agrees to these terms & limits. Revoke anytime in Journal.", 13, Color(0.64, 0.96, 0.76))
	v.add_child(_lbl_status)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 14)
	v.add_child(brow)
	var btn_agree := UIKit.make_button("Both Agree & Activate CNC Pact", Color(0.22, 0.56, 0.36), Vector2(110, 44), 14)
	btn_agree.pressed.connect(_on_confirm)
	brow.add_child(btn_agree)
	var btn_cancel := UIKit.make_button("Cancel", Color(0.32, 0.24, 0.28), Vector2(110, 44), 14)
	btn_cancel.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	brow.add_child(btn_cancel)

func _set_roughness(r: int) -> void:
	_roughness = r
	_btn_rough_light.text = "Playful *" if r == 1 else "Playful"
	_btn_rough_mod.text = "Firm *" if r == 2 else "Firm"
	_btn_rough_rough.text = "Rough *" if r == 3 else "Rough"

func open_for_partner(partner_id: String, partner_name: String) -> void:
	_partner_id = partner_id
	_partner_name = partner_name
	_lbl_header.text = "NEGOTIATE CNC PACT WITH %s (21+)" % partner_name.to_upper()
	var existing := GameState.get_cnc_pact(partner_id)
	if existing != null:
		_set_roughness(existing.roughness)
		_chk_inside.button_pressed = existing.allow_inside
		_chk_preg.button_pressed = existing.allow_pregnancy
		_edit_safeword.text = existing.safeword
		_spin_days.value = maxf(1.0, existing.remaining_days)
		for pid in _pos_checks:
			_pos_checks[pid].button_pressed = existing.is_position_allowed(pid)
	visible = true

func _on_confirm() -> void:
	var pact := CncPact.new()
	pact.partner_id = _partner_id
	pact.partner_name = _partner_name
	var chosen: Array[String] = []
	for pid in _pos_checks:
		if _pos_checks[pid].button_pressed:
			chosen.append(pid)
	if chosen.is_empty():
		chosen.append("pinned")
	pact.allowed_positions = chosen
	pact.roughness = _roughness
	pact.allow_inside = _chk_inside.button_pressed
	pact.allow_pregnancy = _chk_preg.button_pressed
	var sw := _edit_safeword.text.strip_edges().to_upper()
	pact.safeword = sw if sw != "" else "RED"
	pact.remaining_days = float(_spin_days.value)
	pact.player_agreed = true
	pact.partner_agreed = true
	pact.active = true
	GameState.set_cnc_pact(pact)
	AudioSynth.play("ui_click")
	visible = false
	pact_saved.emit(pact)
