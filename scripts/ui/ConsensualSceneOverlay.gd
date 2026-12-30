extends Control
class_name ConsensualSceneOverlay

signal scene_ended(npc: LivingNpc, climaxed: bool, outcome_text: String)
signal scene_tick_time(hours_passed: float)

var active: bool = false
var paused: bool = false
var pace: int = 1 # 0 slow, 1 steady, 2 fast
var arousal: float = 0.25
var phase: float = 0.0
var elapsed_real: float = 0.0
var current_npc: LivingNpc = null

var _player_canvas: PortraitCanvas
var _npc_canvas: PortraitCanvas
var _header: Label
var _status: Label
var _arousal_bar: ProgressBar
var _pause_btn: Button
var _pace_btn: Button
var _climax_btn: Button
var _stop_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.03, 0.05, 0.84)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(920, 560)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	# Top row with title and ALWAYS-INSTANT red STOP button
	var top := HBoxContainer.new()
	vbox.add_child(top)

	_header = UIKit.make_label("Consensual Encounter", 20, UIKit.ACCENT)
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_header)

	_stop_btn = UIKit.make_button("■ STOP", UIKit.DANGER, Vector2(130, 44), 17)
	_stop_btn.pressed.connect(stop_immediately)
	top.add_child(_stop_btn)

	# Dual procedural body close-up view
	var bodies := HBoxContainer.new()
	bodies.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bodies.add_theme_constant_override("separation", 16)
	vbox.add_child(bodies)

	_player_canvas = PortraitCanvas.new()
	_player_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bodies.add_child(_player_canvas)

	_npc_canvas = PortraitCanvas.new()
	_npc_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_npc_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bodies.add_child(_npc_canvas)

	# Status + Arousal bar
	_status = UIKit.make_label("", 14, UIKit.TEXT_MUTED)
	vbox.add_child(_status)

	_arousal_bar = ProgressBar.new()
	_arousal_bar.max_value = 100.0
	_arousal_bar.custom_minimum_size = Vector2(0, 20)
	vbox.add_child(_arousal_bar)

	# Bottom controls
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	vbox.add_child(controls)

	_pause_btn = UIKit.make_button("⏸ Pause", Color(0.28, 0.28, 0.34), Vector2(130, 46), 16)
	_pause_btn.pressed.connect(_toggle_pause)
	controls.add_child(_pause_btn)

	_pace_btn = UIKit.make_button("Pace: Steady", Color(0.32, 0.28, 0.24), Vector2(160, 46), 16)
	_pace_btn.pressed.connect(_cycle_pace)
	controls.add_child(_pace_btn)

	_climax_btn = UIKit.make_button("Climax", Color(0.76, 0.34, 0.44), Vector2(160, 46), 17)
	_climax_btn.pressed.connect(trigger_climax)
	controls.add_child(_climax_btn)

func start_scene(npc: LivingNpc) -> bool:
	# Hard invariants: living 21+ adults only
	if npc == null or not npc.profile.is_living or npc.profile.age < 21:
		return false
	current_npc = npc
	active = true
	paused = false
	pace = 1
	arousal = 0.25
	phase = 0.0
	elapsed_real = 0.0
	_player_canvas.profile = GameState.player_profile
	_player_canvas.clothed = false
	_npc_canvas.profile = npc.profile
	_npc_canvas.clothed = false
	_header.text = "Consensual Scene — %s & %s (%d)" % [GameState.player_profile.display_name, npc.profile.display_name, npc.profile.age]
	_pause_btn.text = "⏸ Pause"
	_pace_btn.text = "Pace: Steady"
	visible = true
	_refresh_visuals()
	return true

func _process(delta: float) -> void:
	if not active or paused:
		return
	var speed := 3.5 if pace == 0 else (6.5 if pace == 1 else 10.5)
	phase += delta * speed
	elapsed_real += delta
	arousal = minf(1.0, arousal + delta * (0.045 + pace * 0.035))
	# Trade-off: stamina spent & time passes while undead close in
	GameState.stamina = maxf(0.0, GameState.stamina - delta * (3.5 + pace * 1.5))
	var hours_step := delta * 0.12
	GameState.advance_time(hours_step)
	scene_tick_time.emit(hours_step)
	_refresh_visuals()

func _refresh_visuals() -> void:
	_player_canvas.arousal = arousal
	_player_canvas.motion_phase = phase
	_player_canvas.queue_redraw()
	_npc_canvas.arousal = arousal
	_npc_canvas.motion_phase = phase + 0.6
	_npc_canvas.queue_redraw()
	_arousal_bar.value = arousal * 100.0
	_status.text = "Stamina: %d/%d · %s · Undead closing in outside..." % [int(GameState.stamina), int(GameState.max_stamina), GameState.format_clock()]

func _toggle_pause() -> void:
	paused = not paused
	_pause_btn.text = "▶ Resume" if paused else "⏸ Pause"

func _cycle_pace() -> void:
	pace = (pace + 1) % 3
	var names := ["Slow", "Steady", "Fast"]
	_pace_btn.text = "Pace: %s" % names[pace]

func trigger_climax(fertility_chance: float = 0.45, rng: RandomNumberGenerator = null) -> Dictionary:
	if not active or current_npc == null:
		return {}
	var npc := current_npc
	var res := GameState.resolve_climax_pregnancy(npc.profile, fertility_chance, rng)
	GameState.advance_time(0.45)
	GameState.stamina = maxf(0.0, GameState.stamina - 15.0)
	var msg := "Scene finished with %s." % npc.profile.display_name
	if bool(res.get("player_pregnant", false)) and bool(res.get("partner_pregnant", false)):
		msg = "Climax! Both you and %s conceived." % npc.profile.display_name
	elif bool(res.get("player_pregnant", false)):
		msg = "Climax! You became pregnant with %s's child." % npc.profile.display_name
	elif bool(res.get("partner_pregnant", false)):
		msg = "Climax! %s became pregnant." % npc.profile.display_name
	active = false
	visible = false
	current_npc = null
	scene_ended.emit(npc, true, msg)
	return res

# Always-instant Stop button handler
func stop_immediately() -> void:
	if not active:
		visible = false
		return
	var npc := current_npc
	active = false
	paused = false
	visible = false
	current_npc = null
	scene_ended.emit(npc, false, "Stopped immediately.")
