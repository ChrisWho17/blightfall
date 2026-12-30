extends Control
class_name EndgameOverlay

signal continue_exploring
signal return_to_title

class EndgameCanvas extends Control:
	var anim_t: float = 0.0
	var anatomy: String = "futa"
	var player_prof: BodyProfile
	var jiggle: JiggleBody = JiggleBody.new()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Dawn sunrise gradient over the Quarantine Wall
		for band in 8:
			var t := float(band) / 8.0
			var c_top := Color(0.14, 0.16, 0.28)
			var c_bot := Color(0.92, 0.56, 0.28)
			draw_rect(Rect2(0, t * r.size.y, r.size.x, r.size.y / 8.0 + 2.0), c_top.lerp(c_bot, t))
		# Rising sun
		var sun_y := r.size.y * 0.62 - sin(minf(1.0, anim_t * 0.35) * PI * 0.5) * 90.0
		draw_circle(Vector2(r.size.x * 0.72, sun_y), 58.0, Color(1.0, 0.86, 0.48, 0.92))
		# Silhouette skyline
		draw_rect(Rect2(0, r.size.y * 0.74, r.size.x, r.size.y * 0.26), Color(0.09, 0.08, 0.11))
		# Animated evac helicopter hovering & climbing
		var hx := r.size.x * 0.62 + sin(anim_t * 1.4) * 24.0
		var hy := r.size.y * 0.34 + cos(anim_t * 2.2) * 8.0
		draw_rect(Rect2(hx - 60, hy - 18, 120, 38), Color(0.18, 0.24, 0.24))
		draw_rect(Rect2(hx + 22, hy - 12, 30, 18), Color(0.55, 0.88, 0.95, 0.85))
		var rotor_w := 95.0 * absf(cos(anim_t * 22.0)) + 20.0
		draw_line(Vector2(hx - rotor_w, hy - 28), Vector2(hx + rotor_w, hy - 28), Color(0.92, 0.94, 0.98), 4.0)
		# Survivor portrait on left side
		if player_prof != null:
			BodyDrawer.draw_portrait(self, Rect2(26, 20, 200, r.size.y - 40), player_prof, true, 0.2, anim_t * 2.0, jiggle)

var active: bool = false
var current_endgame: Dictionary = {}
var _canvas: EndgameCanvas
var _title_lbl: Label
var _body_lbl: Label
var _stats_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.05, 0.07, 0.98)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	_title_lbl = UIKit.make_label("EVACUATION COMPLETE", 28, UIKit.ACCENT)
	v.add_child(_title_lbl)

	_canvas = EndgameCanvas.new()
	_canvas.custom_minimum_size = Vector2(0, 290)
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_canvas)

	var panel := PanelContainer.new()
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	v.add_child(panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	panel.add_child(pv)

	_body_lbl = UIKit.make_label("", 17, UIKit.TEXT_MAIN)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(_body_lbl)

	_stats_lbl = UIKit.make_label("", 14, UIKit.SAFE)
	pv.add_child(_stats_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)

	var cont_btn := UIKit.make_button("Continue Exploring Map", UIKit.SAFE, Vector2(240, 48), 16)
	cont_btn.pressed.connect(func():
		active = false
		visible = false
		continue_exploring.emit()
	)
	btns.add_child(cont_btn)

	var title_btn := UIKit.make_button("Return to Title", Color(0.32, 0.28, 0.34), Vector2(200, 48), 16)
	title_btn.pressed.connect(func():
		active = false
		visible = false
		return_to_title.emit()
	)
	btns.add_child(title_btn)

func open_endgame() -> Dictionary:
	current_endgame = GameState.compute_endgame_data()
	active = true
	_canvas.anim_t = 0.0
	_canvas.anatomy = str(current_endgame["anatomy"])
	_canvas.player_prof = GameState.player_profile
	_title_lbl.text = str(current_endgame["title"])
	_body_lbl.text = str(current_endgame["body"])
	var preg_str := "Pregnant (Day %d)" % int(ceil(GameState.player_profile.preg_days)) if GameState.player_profile.pregnant else "Not pregnant"
	_stats_lbl.text = "Identity: %s · Days Survived: %d · Undead Cleared: %d · Survivors Rescued: %d · Partners Knocked Up: %d · Player: %s" % [
		GameState.player_profile.sex_anatomy.capitalize(), GameState.day, GameState.undead_kills,
		GameState.survivors_rescued, GameState.partners_impregnated, preg_str
	]
	visible = true
	_canvas.queue_redraw()
	return current_endgame

func _process(delta: float) -> void:
	if not active:
		return
	_canvas.anim_t += delta
	_canvas.jiggle.step(delta, GameState.player_profile)
	_canvas.queue_redraw()
