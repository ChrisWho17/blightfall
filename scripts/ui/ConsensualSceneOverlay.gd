extends Control
class_name ConsensualSceneOverlay

# v0.4.0 Slim, unobtrusive in-world scene HUD:
# - Top strip (~56px): title/stage, thin Pleasure/Edge/Struggle bars, ALWAYS-VISIBLE instant STOP/SAFEWORD button
# - Bottom strip (~60px, ~8% height): grouped icon+short-label controls & collapsible Position picker
# - >82% of screen remains completely open to the live zoomed-in game world!
signal scene_closed(summary: String)

const STAGES: Array[String] = ["Tease", "Slow", "Build", "Intense", "Edge", "Climax", "Afterglow"]
const ALL_POSITIONS: Array[String] = ["missionary", "doggy", "cowgirl", "standing", "pinned"]
const SPEED_TIERS: Array[float] = [0.28, 0.52, 0.76, 1.0]

var is_fullscreen_modal: bool = false
var is_inworld: bool = true

var active_npc: LivingNpc = null
var active_pact: CncPact = null
var is_cnc_scene: bool = false
var world_ref: WorldLevel = null

# Scene simulation state
var position_id: String = "missionary"
var giver_role: String = "player"
var undress_stage: int = 3
var speed_tier_idx: int = 1
var speed: float = 0.52
var depth: float = 0.72
var phase: float = 0.0
var arousal: float = 0.20
var edge_meter: float = 0.0
var holding_back: bool = false
var stage_idx: int = 0
var finish_choice: String = ""
var climax_triggered: bool = false
var climax_timer: float = 0.0
var afterglow_timer: float = 0.0
var climax_count_in_scene: int = 0
var conception_banner_text: String = ""

# CNC Struggle mechanic
var struggle_meter: float = 0.0
var struggle_escaped: bool = false
var aftercare_mode: bool = false
var safeword_triggered: bool = false

# Physics & fluid (pooled, zero-allocation per frame)
var fluid: SceneFluidSystem = SceneFluidSystem.new()
var p_jiggle: JiggleBody = JiggleBody.new()
var n_jiggle: JiggleBody = JiggleBody.new()
var _last_sin: float = 0.0
var _breath_cd: float = 0.0
var _dragging: bool = false

# Slim HUD widgets
var _top_bar: PanelContainer
var _bottom_bar: PanelContainer
var _pos_popup: PanelContainer
var _aftercare_bar: PanelContainer
var _lbl_header: Label
var _lbl_conception: Label
var _lbl_warn: Label
var _btn_stop: Button
var _btn_speed: Button
var _btn_edge: Button
var _btn_inside: Button
var _btn_pullout: Button
var _btn_swap: Button
var _btn_undress: Button
var _btn_pos_toggle: Button
var _btn_struggle: Button
var _arousal_bar: ProgressBar
var _edge_bar: ProgressBar
var _struggle_bar: ProgressBar
var _struggle_lbl: Label
var _pos_buttons: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_slim_hud()

func _build_slim_hud() -> void:
	# 1. Open transparent world-drag zone (>82% of viewport!)
	var drag_zone := Control.new()
	drag_zone.name = "WorldDragZone"
	drag_zone.anchor_left = 0.0
	drag_zone.anchor_right = 1.0
	drag_zone.anchor_top = 0.09
	drag_zone.anchor_bottom = 0.90
	drag_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	drag_zone.gui_input.connect(_on_world_drag)
	add_child(drag_zone)

	# 2. Slim semi-transparent TOP strip with thin meters + ALWAYS-VISIBLE SAFEWORD/STOP
	_top_bar = PanelContainer.new()
	_top_bar.name = "SceneTopHud"
	_top_bar.anchor_left = 0.01
	_top_bar.anchor_right = 0.99
	_top_bar.anchor_top = 0.008
	_top_bar.anchor_bottom = 0.088
	UIKit.style_panel(_top_bar, Color(0.05, 0.05, 0.08, 0.72), Color(0.86, 0.44, 0.56, 0.75), 10)
	add_child(_top_bar)

	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	_top_bar.add_child(th)

	var title_v := VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 1)
	th.add_child(title_v)
	_lbl_header = UIKit.make_label("IN-WORLD SCENE", 13, Color(0.98, 0.90, 0.94))
	title_v.add_child(_lbl_header)
	_lbl_warn = UIKit.make_label("", 11, Color(1.0, 0.62, 0.40))
	title_v.add_child(_lbl_warn)

	# Thin horizontal meters right in the top bar
	var meters := HBoxContainer.new()
	meters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meters.add_theme_constant_override("separation", 8)
	meters.alignment = BoxContainer.ALIGNMENT_CENTER
	th.add_child(meters)

	meters.add_child(UIKit.make_label("Pleasure", 11, Color(0.98, 0.45, 0.66)))
	_arousal_bar = _make_thin_bar(Color(0.92, 0.28, 0.54))
	meters.add_child(_arousal_bar)

	meters.add_child(UIKit.make_label("Edge", 11, Color(0.98, 0.78, 0.30)))
	_edge_bar = _make_thin_bar(Color(0.95, 0.68, 0.16))
	meters.add_child(_edge_bar)

	_struggle_lbl = UIKit.make_label("Struggle", 11, Color(0.98, 0.56, 0.26))
	meters.add_child(_struggle_lbl)
	_struggle_bar = _make_thin_bar(Color(0.96, 0.44, 0.18))
	meters.add_child(_struggle_bar)

	_lbl_conception = UIKit.make_label("", 13, Color(1.0, 0.86, 0.36))
	th.add_child(_lbl_conception)

	_btn_stop = UIKit.make_button("■ STOP", Color(0.78, 0.12, 0.16), Vector2(158, 36), 13)
	_btn_stop.pressed.connect(trigger_safeword_or_stop)
	th.add_child(_btn_stop)

	# 3. Collapsible Position Picker popup (floats neatly above bottom strip when opened)
	_pos_popup = PanelContainer.new()
	_pos_popup.name = "PositionPopup"
	_pos_popup.anchor_left = 0.02
	_pos_popup.anchor_right = 0.46
	_pos_popup.anchor_top = 0.82
	_pos_popup.anchor_bottom = 0.895
	_pos_popup.visible = false
	UIKit.style_panel(_pos_popup, Color(0.06, 0.06, 0.10, 0.88), Color(0.68, 0.44, 0.64, 0.85), 8)
	add_child(_pos_popup)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	_pos_popup.add_child(prow)
	for pid in ALL_POSITIONS:
		var pb := UIKit.make_button(pid.capitalize(), Color(0.22, 0.22, 0.32), Vector2(86, 30), 12)
		pb.pressed.connect(func() -> void:
			select_position(pid)
			_pos_popup.visible = false
		)
		prow.add_child(pb)
		_pos_buttons[pid] = pb

	# 4. Slim single-row semi-transparent BOTTOM control strip (~8% height!)
	_bottom_bar = PanelContainer.new()
	_bottom_bar.name = "SceneBottomHud"
	_bottom_bar.anchor_left = 0.06
	_bottom_bar.anchor_right = 0.94
	_bottom_bar.anchor_top = 0.905
	_bottom_bar.anchor_bottom = 0.990
	UIKit.style_panel(_bottom_bar, Color(0.05, 0.05, 0.08, 0.74), Color(0.46, 0.38, 0.58, 0.72), 10)
	add_child(_bottom_bar)

	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 8)
	_bottom_bar.add_child(crow)

	_btn_pos_toggle = UIKit.make_button("Pos ▾", Color(0.24, 0.24, 0.36), Vector2(104, 34), 12)
	_btn_pos_toggle.pressed.connect(func() -> void:
		_pos_popup.visible = not _pos_popup.visible
		AudioSynth.play("ui_click")
	)
	crow.add_child(_btn_pos_toggle)

	_btn_speed = UIKit.make_button("2x", Color(0.32, 0.24, 0.38), Vector2(82, 34), 12)
	_btn_speed.pressed.connect(cycle_speed_tier)
	crow.add_child(_btn_speed)

	_btn_edge = UIKit.make_button("Edge", Color(0.54, 0.40, 0.14), Vector2(96, 34), 12)
	_btn_edge.pressed.connect(toggle_hold_back)
	crow.add_child(_btn_edge)

	_btn_inside = UIKit.make_button("Inside", Color(0.68, 0.18, 0.38), Vector2(102, 34), 12)
	_btn_inside.pressed.connect(func() -> void: trigger_climax("inside"))
	crow.add_child(_btn_inside)

	_btn_pullout = UIKit.make_button("Out", Color(0.22, 0.42, 0.54), Vector2(86, 34), 12)
	_btn_pullout.pressed.connect(func() -> void: trigger_climax("pullout"))
	crow.add_child(_btn_pullout)

	_btn_swap = UIKit.make_button("⇄ Swap", Color(0.30, 0.24, 0.48), Vector2(90, 34), 12)
	_btn_swap.pressed.connect(swap_giver_role)
	crow.add_child(_btn_swap)

	_btn_undress = UIKit.make_button("Nude", Color(0.26, 0.26, 0.34), Vector2(96, 34), 12)
	_btn_undress.pressed.connect(cycle_undress_stage)
	crow.add_child(_btn_undress)

	_btn_struggle = UIKit.make_button("STRUGGLE!", Color(0.74, 0.34, 0.12), Vector2(128, 34), 13)
	_btn_struggle.pressed.connect(tap_struggle)
	crow.add_child(_btn_struggle)

	# 5. Compact Aftercare check-in strip
	_aftercare_bar = PanelContainer.new()
	_aftercare_bar.name = "AftercareBar"
	_aftercare_bar.anchor_left = 0.20
	_aftercare_bar.anchor_right = 0.80
	_aftercare_bar.anchor_top = 0.80
	_aftercare_bar.anchor_bottom = 0.96
	UIKit.style_panel(_aftercare_bar, Color(0.08, 0.12, 0.10, 0.92), Color(0.40, 0.82, 0.58), 10)
	_aftercare_bar.visible = false
	add_child(_aftercare_bar)

	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	_aftercare_bar.add_child(av)
	var albl := UIKit.make_label("AFTERCARE CHECK-IN — Both safe & good? Take a breather together for +Stamina Regen & Morale.", 13, Color(0.86, 0.98, 0.90))
	albl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(albl)
	var abtn := UIKit.make_button("Accept Aftercare (+Stamina Recovery & Morale Buff)", Color(0.22, 0.52, 0.36), Vector2(180, 36), 13)
	abtn.pressed.connect(_finish_aftercare)
	av.add_child(abtn)

func _make_thin_bar(col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(72, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.14, 0.18, 0.85)
	bg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("fill", fill)
	return pb

func open_scene(npc: LivingNpc, world: WorldLevel, cnc_pact: CncPact = null) -> bool:
	if npc == null or npc.profile == null or not npc.profile.is_living or npc.profile.age < 21:
		return false
	if cnc_pact != null and not cnc_pact.is_valid_and_active():
		return false

	active_npc = npc
	world_ref = world
	active_pact = cnc_pact
	is_cnc_scene = cnc_pact != null
	aftercare_mode = false
	safeword_triggered = false
	struggle_escaped = false
	struggle_meter = 0.0
	climax_triggered = false
	climax_timer = 0.0
	afterglow_timer = 0.0
	climax_count_in_scene = 0
	conception_banner_text = ""
	if _lbl_conception != null:
		_lbl_conception.text = ""
	if _lbl_warn != null:
		_lbl_warn.text = ""
	if _btn_edge != null:
		_btn_edge.text = "Edge"
	if _pos_popup != null:
		_pos_popup.visible = false

	arousal = 0.22 if not is_cnc_scene else 0.34
	edge_meter = 0.0
	holding_back = false
	stage_idx = 0
	speed_tier_idx = 1 if not is_cnc_scene else 2
	speed = SPEED_TIERS[speed_tier_idx]
	depth = 0.72 if not is_cnc_scene else 0.84
	undress_stage = 2 if is_cnc_scene else 3
	fluid.reset()

	if is_cnc_scene and npc.profile.has_penis():
		giver_role = "partner"
	elif GameState.player_profile.has_penis():
		giver_role = "player"
	elif npc.profile.has_penis():
		giver_role = "partner"
	else:
		giver_role = "player"

	if is_cnc_scene:
		position_id = "pinned" if active_pact.is_position_allowed("pinned") else active_pact.allowed_positions[0]
	else:
		position_id = "missionary"

	GameState.consensual_partner_ids[npc.profile.id] = true
	_update_hud_visibility()
	_sync_world_render_state()
	visible = true
	return true

func _update_hud_visibility() -> void:
	_bottom_bar.visible = not aftercare_mode
	_aftercare_bar.visible = aftercare_mode
	if is_cnc_scene and active_pact != null:
		_btn_stop.text = "■ SAFEWORD: " + active_pact.safeword
	else:
		_btn_stop.text = "■ STOP"

	_btn_struggle.visible = is_cnc_scene and not aftercare_mode
	_struggle_bar.visible = is_cnc_scene and not aftercare_mode
	_struggle_lbl.visible = is_cnc_scene and not aftercare_mode

	for pid in ALL_POSITIONS:
		var pb: Button = _pos_buttons[pid]
		var allowed: bool = (not is_cnc_scene) or (active_pact != null and active_pact.is_position_allowed(pid))
		pb.visible = allowed
		pb.disabled = not allowed

	if is_cnc_scene and active_pact != null and not active_pact.allow_inside:
		_btn_inside.disabled = true
		_btn_inside.text = "Limit"
	else:
		_btn_inside.disabled = false
		_btn_inside.text = "Inside"

	_btn_pos_toggle.text = "" + position_id.capitalize() + " ▾"
	_btn_speed.text = "%dx" % (speed_tier_idx + 1)
	var undress_names := ["Clothed", "Top Off", "Undies", "Nude"]
	_btn_undress.text = "" + undress_names[clampi(undress_stage, 0, 3)]

func _sync_world_render_state() -> void:
	if world_ref == null or active_npc == null:
		return
	var anchor := Vector2((world_ref.player.pos.x + active_npc.pos.x) * 0.5, world_ref.player.pos.y)
	world_ref.inworld_scene = {
		"npc": active_npc,
		"anchor": anchor,
		"giver_role": giver_role,
		"position_id": position_id,
		"phase": phase,
		"depth": depth,
		"arousal": arousal,
		"is_climax": climax_triggered and climax_timer > 0.0,
		"undress_stage": undress_stage,
		"p_jiggle": p_jiggle,
		"n_jiggle": n_jiggle,
		"fluid": fluid,
		"is_cnc": is_cnc_scene,
		"intensity_pulse": clampf(speed * arousal, 0.0, 1.0),
	}

func select_position(pid: String) -> void:
	if is_cnc_scene and active_pact != null and not active_pact.is_position_allowed(pid):
		_lbl_warn.text = "Limit respected: %s off-limits in pact." % pid
		return
	position_id = pid
	_update_hud_visibility()
	AudioSynth.play("ui_click")

func cycle_speed_tier() -> void:
	speed_tier_idx = (speed_tier_idx + 1) % SPEED_TIERS.size()
	speed = SPEED_TIERS[speed_tier_idx]
	_update_hud_visibility()
	AudioSynth.play("ui_click")

func swap_giver_role() -> void:
	giver_role = "partner" if giver_role == "player" else "player"
	if climax_triggered and climax_timer <= 0.0:
		climax_triggered = false
		arousal = 0.45
		stage_idx = 2
	AudioSynth.play("ui_click")

func cycle_undress_stage() -> void:
	undress_stage = (undress_stage + 1) % 4
	_update_hud_visibility()
	AudioSynth.play("ui_click")

func toggle_hold_back() -> void:
	holding_back = not holding_back
	_btn_edge.text = "Holding..." if holding_back else "Edge"
	AudioSynth.play("ui_click")

func tap_struggle() -> void:
	if not is_cnc_scene or aftercare_mode:
		return
	var gain := 18.0 if (active_pact == null or active_pact.roughness != 3) else 13.0
	struggle_meter = minf(100.0, struggle_meter + gain)
	p_jiggle.impulse(28.0, 18.0, GameState.player_profile)
	AudioSynth.play("ui_click")
	if struggle_meter >= 100.0:
		_complete_struggle_escape()

func _complete_struggle_escape() -> void:
	struggle_escaped = true
	fluid.halt_immediately()
	if active_npc != null:
		active_npc.on_scene_finished()
	if world_ref != null:
		world_ref.inworld_scene = {}
	aftercare_mode = true
	_update_hud_visibility()
	_lbl_conception.text = "BROKE FREE! Playful escape."

func trigger_climax(choice: String) -> Dictionary:
	if active_npc == null:
		return {}
	if choice == "inside" and is_cnc_scene and active_pact != null and not active_pact.allow_inside:
		choice = "pullout"
	finish_choice = choice
	climax_triggered = true
	climax_timer = 1.65
	afterglow_timer = 2.0
	stage_idx = 5
	climax_count_in_scene += 1

	var giver: BodyProfile = GameState.player_profile if giver_role == "player" else active_npc.profile
	fluid.start_climax_stream(giver, choice == "inside", clampf(edge_meter / 100.0, 0.0, 0.9))
	AudioSynth.play("climax_pulse")
	p_jiggle.impulse(52.0, 26.0, GameState.player_profile)
	n_jiggle.impulse(52.0, -26.0, active_npc.profile)

	var allow_preg := (not is_cnc_scene) or (active_pact != null and active_pact.allow_pregnancy)
	var role_arg := "npc" if giver_role == "partner" else "player"
	var res := GameState.resolve_act_conception(active_npc.profile, role_arg, choice == "inside", allow_preg)
	if GameState.player_profile.pregnant and active_npc.profile.pregnant:
		conception_banner_text = "BOTH KNOCKED UP!"
	elif bool(res.get("player_pregnant", false)):
		conception_banner_text = "YOU WERE KNOCKED UP!"
	elif bool(res.get("partner_pregnant", false)):
		conception_banner_text = "%s KNOCKED UP!" % active_npc.profile.display_name.to_upper()
	elif choice == "pullout":
		conception_banner_text = "PULLED OUT!"
	else:
		conception_banner_text = "FINISHED INSIDE!"
	_lbl_conception.text = conception_banner_text
	return res

func trigger_safeword_or_stop() -> void:
	safeword_triggered = true
	fluid.halt_immediately()
	AudioSynth.play("ui_click")
	if is_cnc_scene and not aftercare_mode:
		if world_ref != null:
			world_ref.inworld_scene = {}
		aftercare_mode = true
		_update_hud_visibility()
		_lbl_conception.text = "SAFEWORD USED — Stopped immediately."
	else:
		_close_now("Scene ended.")

func trigger_cnc_autostop(reason: String) -> void:
	if not visible:
		return
	fluid.halt_immediately()
	if world_ref != null:
		world_ref.inworld_scene = {}
	visible = false
	active_npc = null
	active_pact = null
	is_cnc_scene = false
	scene_closed.emit("CNC AUTO-STOP: " + reason)

func _finish_aftercare() -> void:
	GameState.apply_aftercare_buff(active_npc.profile.display_name if active_npc != null else "Partner")
	GameState.stamina = minf(GameState.get_effective_max_stamina(), GameState.stamina + 35.0)
	_close_now("CNC scene & aftercare complete (+Stamina Recovery & Morale Buff).")

func _close_now(summary: String) -> void:
	fluid.halt_immediately()
	if active_npc != null:
		active_npc.on_scene_finished()
	if world_ref != null:
		world_ref.inworld_scene = {}
	visible = false
	active_npc = null
	active_pact = null
	is_cnc_scene = false
	aftercare_mode = false
	scene_closed.emit(summary)

func _on_world_drag(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		_dragging = ev.pressed
	elif ev is InputEventMouseMotion and _dragging:
		var vp := get_viewport_rect().size
		if vp.x > 0.0 and vp.y > 0.0:
			speed = clampf(ev.position.x / vp.x, 0.14, 1.0)
			depth = clampf(1.0 - (ev.position.y / vp.y), 0.30, 1.0)

func step_scene(dt: float) -> void:
	if not visible or active_npc == null or aftercare_mode:
		return
	if is_cnc_scene:
		GameState.stamina = maxf(0.0, GameState.stamina - dt * 2.2)
		if GameState.stamina <= 15.0:
			trigger_cnc_autostop("Low stamina (<= 15) — partner stopped immediately.")
			return
	if is_cnc_scene and struggle_meter > 0.0 and not struggle_escaped:
		struggle_meter = maxf(0.0, struggle_meter - dt * 5.0)

	var freq := 1.4 + speed * 3.8
	phase += dt * freq * TAU
	var s := sin(phase)
	if s > 0.85 and _last_sin <= 0.85:
		p_jiggle.impulse(18.0 + speed * 26.0, 8.0, GameState.player_profile)
		n_jiggle.impulse(18.0 + speed * 26.0, -8.0, active_npc.profile)
		if arousal > 0.35:
			AudioSynth.play("wet_pulse")
	_last_sin = s

	_breath_cd = maxf(0.0, _breath_cd - dt)
	if _breath_cd <= 0.0:
		_breath_cd = 1.6 - speed * 0.7
		AudioSynth.play("breath_intense" if arousal > 0.6 else "breath_soft")

	if not climax_triggered:
		var rate := (0.045 + speed * 0.085) * (0.45 + depth * 0.55)
		if holding_back:
			edge_meter = minf(100.0, edge_meter + dt * (18.0 + speed * 14.0))
			arousal = clampf(arousal + rate * dt * 0.25, 0.0, 0.96)
			if edge_meter >= 100.0:
				holding_back = false
				var auto_choice := "pullout" if (is_cnc_scene and active_pact != null and not active_pact.allow_inside) else "inside"
				trigger_climax(auto_choice)
		else:
			arousal = minf(1.0, arousal + rate * dt)
		if arousal < 0.20:
			stage_idx = 0
		elif arousal < 0.40:
			stage_idx = 1
		elif arousal < 0.62:
			stage_idx = 2
		elif arousal < 0.82:
			stage_idx = 3
		else:
			stage_idx = 4
	else:
		if climax_timer > 0.0:
			climax_timer = maxf(0.0, climax_timer - dt)
			stage_idx = 5
		else:
			stage_idx = 6
			afterglow_timer = maxf(0.0, afterglow_timer - dt)

	p_jiggle.step(dt, GameState.player_profile)
	n_jiggle.step(dt, active_npc.profile)

	var origin: Vector2 = world_ref.inworld_scene.get("contact_pt", Vector2(640, 420)) if world_ref != null else Vector2(640, 420)
	var floor_y: float = world_ref.player.pos.y if world_ref != null else origin.y + 42.0
	fluid.step(dt, origin, floor_y, arousal, speed, stage_idx == 6)

	_arousal_bar.value = arousal * 100.0
	_edge_bar.value = edge_meter
	_struggle_bar.value = struggle_meter
	var tag := "CNC PLAY" if is_cnc_scene else "IN-WORLD"
	_lbl_header.text = "%s · %s (%d, %s) · %s" % [
		tag, active_npc.profile.display_name, active_npc.profile.age,
		active_npc.profile.effective_species().capitalize(), STAGES[stage_idx]
	]
	_sync_world_render_state()

func _process(delta: float) -> void:
	step_scene(delta)
