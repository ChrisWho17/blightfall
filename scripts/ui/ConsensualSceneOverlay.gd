extends Control
class_name ConsensualSceneOverlay

signal scene_ended(npc: LivingNpc, climaxed: bool, outcome_text: String)
signal scene_tick_time(hours_passed: float)

const POSITIONS := ["missionary", "cowgirl", "doggy", "standing"]
const POSITION_LABELS := {"missionary": "Missionary", "cowgirl": "Cowgirl", "doggy": "Doggy", "standing": "Standing"}

class SceneStageCanvas extends Control:
	var player_prof: BodyProfile
	var npc_prof: BodyProfile
	var position_id: String = "missionary"
	var phase: float = 0.0
	var arousal: float = 0.25
	var climax_t: float = 0.0
	var p_jiggle: JiggleBody
	var n_jiggle: JiggleBody

	func _draw() -> void:
		if player_prof == null or npc_prof == null:
			return
		BodyDrawer.draw_animated_scene(self, Rect2(Vector2.ZERO, size), player_prof, npc_prof, position_id, phase, arousal, climax_t, p_jiggle, n_jiggle)

var active: bool = false
var paused: bool = false
var position_idx: int = 0
var speed_level: int = 1 # 0 Slow, 1 Steady, 2 Fast, 3 Hard
var player_arousal: float = 0.22
var npc_arousal: float = 0.25
var phase: float = 0.0
var _prev_sin: float = 0.0
var climax_t: float = 0.0
var climax_done: bool = false
var last_outcome_text: String = ""
var current_npc: LivingNpc = null

var p_jiggle: JiggleBody = JiggleBody.new()
var n_jiggle: JiggleBody = JiggleBody.new()

var _stage: SceneStageCanvas
var _header: Label
var _status: Label
var _result_banner: Label
var _p_arousal_bar: ProgressBar
var _n_arousal_bar: ProgressBar
var _pause_btn: Button
var _pos_btn: Button
var _speed_btn: Button
var _climax_btn: Button
var _finish_btn: Button
var _stop_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.03, 0.05, 0.88)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 610)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	# Top row with title and ALWAYS-INSTANT red STOP button
	var top := HBoxContainer.new()
	vbox.add_child(top)

	_header = UIKit.make_label("Consensual Scene", 20, UIKit.ACCENT)
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_header)

	_stop_btn = UIKit.make_button("■ STOP", UIKit.DANGER, Vector2(130, 44), 17)
	_stop_btn.pressed.connect(stop_immediately)
	top.add_child(_stop_btn)

	# Full animated two-body procedural stage
	_stage = SceneStageCanvas.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_stage)

	# Climax conception result banner
	_result_banner = UIKit.make_label("", 22, Color(1.0, 0.82, 0.36))
	_result_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_result_banner)

	# Dual Arousal meters
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 14)
	vbox.add_child(bars)

	bars.add_child(UIKit.make_label("Your Arousal:", 13, UIKit.TEXT_MUTED))
	_p_arousal_bar = ProgressBar.new()
	_p_arousal_bar.max_value = 100.0
	_p_arousal_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_arousal_bar.custom_minimum_size = Vector2(0, 18)
	bars.add_child(_p_arousal_bar)

	bars.add_child(UIKit.make_label("Partner Arousal:", 13, UIKit.TEXT_MUTED))
	_n_arousal_bar = ProgressBar.new()
	_n_arousal_bar.max_value = 100.0
	_n_arousal_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_n_arousal_bar.custom_minimum_size = Vector2(0, 18)
	bars.add_child(_n_arousal_bar)

	_status = UIKit.make_label("", 13, UIKit.TEXT_MUTED)
	vbox.add_child(_status)

	# Controls row: Position, Speed, Pause, Climax, Finish
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	vbox.add_child(controls)

	_pos_btn = UIKit.make_button("Position: Missionary", Color(0.28, 0.32, 0.42), Vector2(195, 46), 15)
	_pos_btn.pressed.connect(cycle_position)
	controls.add_child(_pos_btn)

	_speed_btn = UIKit.make_button("Speed: 2x Steady", Color(0.36, 0.28, 0.24), Vector2(165, 46), 15)
	_speed_btn.pressed.connect(cycle_speed)
	controls.add_child(_speed_btn)

	_pause_btn = UIKit.make_button("⏸ Pause", Color(0.28, 0.28, 0.34), Vector2(120, 46), 15)
	_pause_btn.pressed.connect(_toggle_pause)
	controls.add_child(_pause_btn)

	_climax_btn = UIKit.make_button("Climax!", Color(0.78, 0.28, 0.44), Vector2(150, 46), 17)
	_climax_btn.pressed.connect(func(): trigger_climax())
	controls.add_child(_climax_btn)

	_finish_btn = UIKit.make_button("Return to Street →", UIKit.SAFE, Vector2(190, 46), 16)
	_finish_btn.visible = false
	_finish_btn.pressed.connect(finish_after_climax)
	controls.add_child(_finish_btn)

func start_scene(npc: LivingNpc) -> bool:
	# Hard invariants: living 21+ adults only
	if npc == null or not npc.profile.is_living or npc.profile.age < 21:
		return false
	current_npc = npc
	active = true
	paused = false
	position_idx = 0
	speed_level = 1
	player_arousal = 0.22
	npc_arousal = 0.25
	phase = 0.0
	_prev_sin = 0.0
	climax_t = 0.0
	climax_done = false
	last_outcome_text = ""
	p_jiggle.reset()
	n_jiggle.reset()

	_stage.player_prof = GameState.player_profile
	_stage.npc_prof = npc.profile
	_stage.p_jiggle = p_jiggle
	_stage.n_jiggle = n_jiggle
	_stage.position_id = POSITIONS[position_idx]
	_header.text = "Consensual Scene — %s (%s) & %s (%d, %s)" % [
		GameState.player_profile.display_name, GameState.player_profile.sex_anatomy.capitalize(),
		npc.profile.display_name, npc.profile.age, npc.profile.sex_anatomy.capitalize()
	]
	_pos_btn.text = "Position: %s" % POSITION_LABELS[POSITIONS[position_idx]]
	_speed_btn.text = "Speed: 2x Steady"
	_pause_btn.text = "⏸ Pause"
	_result_banner.text = ""
	_climax_btn.visible = true
	_finish_btn.visible = false
	visible = true
	_refresh_visuals()
	return true

func cycle_position() -> String:
	position_idx = (position_idx + 1) % POSITIONS.size()
	var pid: String = str(POSITIONS[position_idx])
	_stage.position_id = pid
	_pos_btn.text = "Position: %s" % POSITION_LABELS[pid]
	_refresh_visuals()
	return pid

func cycle_speed() -> int:
	speed_level = (speed_level + 1) % 4
	var labels := ["1x Slow", "2x Steady", "3x Fast", "4x Hard"]
	_speed_btn.text = "Speed: %s" % labels[speed_level]
	return speed_level

func _process(delta: float) -> void:
	if not active or paused:
		return
	var speed_rates := [3.6, 6.2, 9.4, 13.0]
	var rate: float = speed_rates[clampi(speed_level, 0, 3)]
	phase += delta * rate
	var cur_sin := sin(phase)
	# Deliver jiggle impact impulses at peak thrust contact
	if _prev_sin < 0.85 and cur_sin >= 0.85:
		var strength := 38.0 + float(speed_level) * 26.0
		p_jiggle.impulse(strength, strength * 0.45, GameState.player_profile)
		n_jiggle.impulse(strength * 1.1, -strength * 0.50, current_npc.profile)
		AudioSynth.vibrate(14 + speed_level * 6)
	_prev_sin = cur_sin

	p_jiggle.step(delta, GameState.player_profile)
	n_jiggle.step(delta, current_npc.profile)

	if climax_done:
		climax_t = maxf(0.25, climax_t - delta * 0.35)
	else:
		player_arousal = minf(1.0, player_arousal + delta * (0.04 + speed_level * 0.032))
		npc_arousal = minf(1.0, npc_arousal + delta * (0.045 + speed_level * 0.030))
		GameState.stamina = maxf(0.0, GameState.stamina - delta * (3.2 + speed_level * 1.4))
		var hours_step := delta * 0.12
		GameState.advance_time(hours_step)
		scene_tick_time.emit(hours_step)
	_refresh_visuals()

func _refresh_visuals() -> void:
	_stage.phase = phase
	_stage.arousal = maxf(player_arousal, npc_arousal)
	_stage.climax_t = climax_t
	_stage.queue_redraw()
	_p_arousal_bar.value = player_arousal * 100.0
	_n_arousal_bar.value = npc_arousal * 100.0
	_status.text = "Stamina: %d/%d · %s · Undead closing in outside..." % [
		int(GameState.stamina), int(GameState.get_effective_max_stamina()), GameState.format_clock()
	]

func _toggle_pause() -> void:
	paused = not paused
	_pause_btn.text = "▶ Resume" if paused else "⏸ Pause"

func trigger_climax(fertility_chance: float = 0.55, rng: RandomNumberGenerator = null, auto_close: bool = false) -> Dictionary:
	if not active or current_npc == null or climax_done:
		return {}
	climax_done = true
	climax_t = 1.6
	player_arousal = 1.0
	npc_arousal = 1.0
	p_jiggle.impulse(95.0, 45.0, GameState.player_profile)
	n_jiggle.impulse(105.0, -45.0, current_npc.profile)
	AudioSynth.vibrate(60)

	var res := GameState.resolve_climax_pregnancy(current_npc.profile, fertility_chance, rng)
	GameState.advance_time(0.45)
	GameState.stamina = maxf(0.0, GameState.stamina - 15.0)
	var p_preg := bool(res.get("player_pregnant", false))
	var n_preg := bool(res.get("partner_pregnant", false))
	if p_preg and n_preg:
		last_outcome_text = "BOTH KNOCKED UP! You and %s both conceived!" % current_npc.profile.display_name
	elif p_preg:
		last_outcome_text = "KNOCKED UP! You became pregnant with %s's child!" % current_npc.profile.display_name
	elif n_preg:
		last_outcome_text = "YOU KNOCKED THEM UP! %s is now pregnant!" % current_npc.profile.display_name
	else:
		last_outcome_text = "Climax with %s! (No conception this time.)" % current_npc.profile.display_name
	_result_banner.text = last_outcome_text
	_climax_btn.visible = false
	_finish_btn.visible = true
	_refresh_visuals()
	if auto_close:
		finish_after_climax()
	return res

func finish_after_climax() -> void:
	if not active:
		return
	var npc := current_npc
	var msg := last_outcome_text
	active = false
	visible = false
	current_npc = null
	scene_ended.emit(npc, true, msg)

# Always-instant Stop button handler
func stop_immediately() -> void:
	if not active:
		visible = false
		return
	var npc := current_npc
	active = false
	paused = false
	climax_done = false
	climax_t = 0.0
	visible = false
	current_npc = null
	scene_ended.emit(npc, false, "Stopped immediately.")
