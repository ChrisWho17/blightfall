extends Control
class_name ConsensualSceneOverlay

# Compact in-world consensual & negotiated CNC scene HUD!
# NO full-screen modal box and NO opaque backdrop: the live zoomed game world renders
# the characters in place behind these compact edge/bottom HUD strips.
signal scene_closed(summary: String)

const STAGES: Array[String] = ["Tease", "Slow", "Build", "Intense", "Edge", "Climax", "Afterglow"]
const ALL_POSITIONS: Array[String] = ["missionary", "doggy", "cowgirl", "standing", "pinned"]

var is_fullscreen_modal: bool = false
var is_inworld: bool = true

var active_npc: LivingNpc = null
var active_pact: CncPact = null
var is_cnc_scene: bool = false
var world_ref: WorldLevel = null

# Scene simulation state
var position_id: String = "missionary"
var giver_role: String = "player" # "player" or "partner"
var undress_stage: int = 3 # 0 clothed -> 3 nude
var speed: float = 0.35
var depth: float = 0.65
var phase: float = 0.0
var arousal: float = 0.15
var edge_meter: float = 0.0
var holding_back: bool = false
var stage_idx: int = 0
var finish_choice: String = "" # "" | "inside" | "pullout"
var climax_triggered: bool = false
var climax_timer: float = 0.0
var afterglow_timer: float = 0.0
var climax_count_in_scene: int = 0
var conception_banner_text: String = ""

# CNC Struggle mechanic (in-character escape in addition to instant SAFEWORD!)
var struggle_meter: float = 0.0 # 0..100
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

# Compact HUD nodes
var _top_bar: PanelContainer
var _bottom_bar: PanelContainer
var _aftercare_bar: PanelContainer
var _lbl_header: Label
var _lbl_stage: Label
var _lbl_conception: Label
var _lbl_warn: Label
var _btn_stop: Button
var _btn_edge: Button
var _btn_inside: Button
var _btn_pullout: Button
var _btn_swap: Button
var _btn_undress: Button
var _btn_struggle: Button
var _arousal_bar: ProgressBar
var _edge_bar: ProgressBar
var _struggle_bar: ProgressBar
var _pos_row: HBoxContainer
var _pos_buttons: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_compact_hud()

func _build_compact_hud() -> void:
	# 1. Transparent world-drag zone (center area) so dragging directly controls Speed (X) & Depth (Y)
	var drag_zone := Control.new()
	drag_zone.name = "WorldDragZone"
	drag_zone.anchor_left = 0.0
	drag_zone.anchor_right = 1.0
	drag_zone.anchor_top = 0.11
	drag_zone.anchor_bottom = 0.72
	drag_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	drag_zone.gui_input.connect(_on_world_drag)
	add_child(drag_zone)

	# 2. Compact top HUD strip (status + ALWAYS-VISIBLE big red STOP / SAFEWORD button)
	_top_bar = PanelContainer.new()
	_top_bar.name = "SceneTopHud"
	_top_bar.anchor_left = 0.01
	_top_bar.anchor_right = 0.99
	_top_bar.anchor_top = 0.01
	_top_bar.anchor_bottom = 0.11
	UIKit.style_panel(_top_bar, Color(0.06, 0.06, 0.08, 0.78), Color(0.86, 0.44, 0.56))
	add_child(_top_bar)

	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	_top_bar.add_child(th)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(left_v)

	_lbl_header = UIKit.make_label("IN-WORLD SCENE", 15, Color(0.98, 0.88, 0.92))
	left_v.add_child(_lbl_header)

	_lbl_stage = UIKit.make_label("Stage: Tease  |  Drag world: X=Speed, Y=Depth", 12, Color(0.84, 0.86, 0.92))
	left_v.add_child(_lbl_stage)

	_lbl_conception = UIKit.make_label("", 15, Color(1.0, 0.82, 0.36))
	_lbl_conception.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	th.add_child(_lbl_conception)

	_lbl_warn = UIKit.make_label("", 12, Color(1.0, 0.48, 0.36))
	th.add_child(_lbl_warn)

	_btn_stop = UIKit.make_button("■ STOP", Color(0.76, 0.12, 0.16), Vector2(110, 44), 14)
	_btn_stop.custom_minimum_size = Vector2(180, 44)
	_btn_stop.pressed.connect(trigger_safeword_or_stop)
	th.add_child(_btn_stop)

	# 3. Compact bottom HUD strip (meters, buildup/edging, positions, swap, undress, finish choice, CNC struggle)
	_bottom_bar = PanelContainer.new()
	_bottom_bar.name = "SceneBottomHud"
	_bottom_bar.anchor_left = 0.01
	_bottom_bar.anchor_right = 0.99
	_bottom_bar.anchor_top = 0.72
	_bottom_bar.anchor_bottom = 0.99
	UIKit.style_panel(_bottom_bar, Color(0.06, 0.06, 0.09, 0.82), Color(0.46, 0.38, 0.56))
	add_child(_bottom_bar)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	_bottom_bar.add_child(bv)

	# Row 1: Arousal + Edging + CNC Struggle meters
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 10)
	bv.add_child(mrow)

	mrow.add_child(UIKit.make_label("Pleasure", 12, Color(0.96, 0.66, 0.78)))
	_arousal_bar = _make_bar(Color(0.90, 0.30, 0.54))
	mrow.add_child(_arousal_bar)

	mrow.add_child(UIKit.make_label("Edge", 12, Color(0.98, 0.80, 0.36)))
	_edge_bar = _make_bar(Color(0.94, 0.68, 0.18))
	mrow.add_child(_edge_bar)

	_btn_struggle = UIKit.make_button("STRUGGLE! (Tap)", Color(0.68, 0.34, 0.14), Vector2(110, 32), 14)
	_btn_struggle.pressed.connect(tap_struggle)
	mrow.add_child(_btn_struggle)

	_struggle_bar = _make_bar(Color(0.94, 0.46, 0.18))
	mrow.add_child(_struggle_bar)

	# Row 2: Positions + Swap Role + Undress
	_pos_row = HBoxContainer.new()
	_pos_row.add_theme_constant_override("separation", 6)
	bv.add_child(_pos_row)

	for pid in ALL_POSITIONS:
		var pb := UIKit.make_button(pid.capitalize(), Color(0.22, 0.22, 0.32), Vector2(110, 32), 14)
		pb.pressed.connect(func() -> void: select_position(pid))
		_pos_row.add_child(pb)
		_pos_buttons[pid] = pb

	_btn_swap = UIKit.make_button("Swap Role", Color(0.32, 0.24, 0.48), Vector2(110, 32), 14)
	_btn_swap.pressed.connect(swap_giver_role)
	_pos_row.add_child(_btn_swap)

	_btn_undress = UIKit.make_button("Undress: Nude", Color(0.28, 0.26, 0.34), Vector2(110, 32), 14)
	_btn_undress.pressed.connect(cycle_undress_stage)
	_pos_row.add_child(_btn_undress)

	# Row 3: Pace controls + Edge Hold Back + Finish Inside / Pull Out
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	bv.add_child(crow)

	var btn_slower := UIKit.make_button("Slower", Color(0.22, 0.26, 0.34), Vector2(110, 34), 14)
	btn_slower.pressed.connect(func() -> void: speed = clampf(speed - 0.18, 0.10, 1.0))
	crow.add_child(btn_slower)

	var btn_faster := UIKit.make_button("Faster", Color(0.46, 0.22, 0.36), Vector2(110, 34), 14)
	btn_faster.pressed.connect(func() -> void: speed = clampf(speed + 0.18, 0.10, 1.0))
	crow.add_child(btn_faster)

	_btn_edge = UIKit.make_button("Hold Back (Edge)", Color(0.56, 0.42, 0.14), Vector2(110, 34), 14)
	_btn_edge.pressed.connect(toggle_hold_back)
	crow.add_child(_btn_edge)

	_btn_inside = UIKit.make_button("Finish Inside", Color(0.68, 0.18, 0.38), Vector2(110, 34), 14)
	_btn_inside.pressed.connect(func() -> void: trigger_climax("inside"))
	crow.add_child(_btn_inside)

	_btn_pullout = UIKit.make_button("Pull Out", Color(0.24, 0.44, 0.56), Vector2(110, 34), 14)
	_btn_pullout.pressed.connect(func() -> void: trigger_climax("pullout"))
	crow.add_child(_btn_pullout)

	# 4. Compact CNC Aftercare check-in strip (shown after CNC scene ends)
	_aftercare_bar = PanelContainer.new()
	_aftercare_bar.name = "AftercareBar"
	_aftercare_bar.anchor_left = 0.20
	_aftercare_bar.anchor_right = 0.80
	_aftercare_bar.anchor_top = 0.76
	_aftercare_bar.anchor_bottom = 0.96
	UIKit.style_panel(_aftercare_bar, Color(0.08, 0.12, 0.10, 0.92), Color(0.40, 0.82, 0.58))
	_aftercare_bar.visible = false
	add_child(_aftercare_bar)

	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	_aftercare_bar.add_child(av)
	var albl := UIKit.make_label("AFTERCARE CHECK-IN — Both safe & good? Take a breather together for +Stamina Regen & Morale.", 14, Color(0.86, 0.98, 0.90))
	albl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	albl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(albl)
	var abtn := UIKit.make_button("Accept Aftercare (+Stamina Recovery & Morale Buff)", Color(0.22, 0.52, 0.36), Vector2(110, 38), 14)
	abtn.pressed.connect(_finish_aftercare)
	av.add_child(abtn)

func _make_bar(col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(90, 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("fill", sb)
	return pb

func open_scene(npc: LivingNpc, world: WorldLevel, cnc_pact: CncPact = null) -> bool:
	# Hard rule: undead are NEVER allowed in any scene!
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
		_btn_edge.text = "Hold Back (Edge)"
	arousal = 0.20 if not is_cnc_scene else 0.32
	edge_meter = 0.0
	holding_back = false
	stage_idx = 0
	speed = 0.35 if not is_cnc_scene else 0.62
	depth = 0.65 if not is_cnc_scene else 0.80
	undress_stage = 2 if is_cnc_scene else 3
	fluid.reset()

	# Default giver role: whoever has a cock; if both do, player leads first (can swap!)
	if is_cnc_scene and npc.profile.has_penis():
		giver_role = "partner"
	elif GameState.player_profile.has_penis():
		giver_role = "player"
	elif npc.profile.has_penis():
		giver_role = "partner"
	else:
		giver_role = "player"

	# Initial position respecting CNC pact limits
	if is_cnc_scene:
		position_id = "pinned" if active_pact.is_position_allowed("pinned") else active_pact.allowed_positions[0]
	else:
		position_id = "missionary"

	# Record living 21+ consensual partner (enables future safehouse CNC negotiation)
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
		_lbl_header.text = "CNC PLAY (Pact Active) — %s (%d, %s)  |  Safeword instant anytime" % [
			active_npc.profile.display_name, active_npc.profile.age, active_npc.profile.effective_species().capitalize()
		]
	elif active_npc != null:
		_btn_stop.text = "■ STOP"
		_lbl_header.text = "IN-WORLD SCENE — %s (%d, %s)" % [
			active_npc.profile.display_name, active_npc.profile.age, active_npc.profile.effective_species().capitalize()
		]

	# CNC Struggle UI only visible during CNC takedown/scene
	_btn_struggle.visible = is_cnc_scene and not aftercare_mode
	_struggle_bar.visible = is_cnc_scene and not aftercare_mode

	# Position buttons honor CNC pact allowed_positions
	for pid in ALL_POSITIONS:
		var pb: Button = _pos_buttons[pid]
		var allowed: bool = (not is_cnc_scene) or (active_pact != null and active_pact.is_position_allowed(pid))
		pb.visible = allowed
		pb.disabled = not allowed

	# Finish Inside honors CNC pact allow_inside limit
	if is_cnc_scene and active_pact != null and not active_pact.allow_inside:
		_btn_inside.disabled = true
		_btn_inside.text = "Inside (Off Limit)"
	else:
		_btn_inside.disabled = false
		_btn_inside.text = "Finish Inside"

	# Swap Role enabled when both can give or for variety
	_btn_swap.visible = true
	var undress_names := ["Clothed", "Top Off", "Underwear", "Nude"]
	_btn_undress.text = "Undress: " + undress_names[clampi(undress_stage, 0, 3)]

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
		_lbl_warn.text = "Limit respected: %s is not in your CNC pact." % pid
		return
	position_id = pid
	AudioSynth.play("ui_click")

func swap_giver_role() -> void:
	giver_role = "partner" if giver_role == "player" else "player"
	# Reset climax lock so Futa x Futa can do a second separate act after swapping roles!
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
	_btn_edge.text = "HOLDING BACK..." if holding_back else "Hold Back (Edge)"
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
	_lbl_conception.text = "BROKE FREE! Playful escape — partner grins and yields."

func trigger_climax(choice: String) -> Dictionary:
	if active_npc == null:
		return {}
	if choice == "inside" and is_cnc_scene and active_pact != null and not active_pact.allow_inside:
		choice = "pullout"
	finish_choice = choice
	climax_triggered = true
	climax_timer = 1.65
	afterglow_timer = 2.0
	stage_idx = 5 # Climax
	climax_count_in_scene += 1

	var giver: BodyProfile = GameState.player_profile if giver_role == "player" else active_npc.profile
	var receiver: BodyProfile = active_npc.profile if giver_role == "player" else GameState.player_profile
	var load_mult := 1.0 + clampf(edge_meter / 100.0, 0.0, 0.9)

	fluid.start_climax_stream(giver, choice == "inside", clampf(edge_meter / 100.0, 0.0, 0.9))
	AudioSynth.play("climax_pulse")
	p_jiggle.impulse(52.0, 26.0, GameState.player_profile)
	n_jiggle.impulse(52.0, -26.0, active_npc.profile)

	# Single-act conception resolution (Bug #1 fix: ONLY receiving partner can conceive per act!)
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
		conception_banner_text = "PULLED OUT — Messy finish!"
	else:
		conception_banner_text = "FINISHED INSIDE!"
	_lbl_conception.text = conception_banner_text
	return res

func trigger_safeword_or_stop() -> void:
	# Instant, unconditional exit — halts audio/fluid immediately!
	safeword_triggered = true
	fluid.halt_immediately()
	AudioSynth.play("ui_click")
	if is_cnc_scene and not aftercare_mode:
		if world_ref != null:
			world_ref.inworld_scene = {}
		aftercare_mode = true
		_update_hud_visibility()
		_lbl_conception.text = "SAFEWORD USED — Scene stopped immediately."
	else:
		_close_now("Scene ended.")

func trigger_cnc_autostop(reason: String) -> void:
	if not visible:
		return
	fluid.halt_immediately()
	if world_ref != null:
		world_ref.inworld_scene = {}
	visible = false
	var npc := active_npc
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
			speed = clampf(ev.position.x / vp.x, 0.12, 1.0)
			depth = clampf(1.0 - (ev.position.y / vp.y), 0.25, 1.0)

func step_scene(dt: float) -> void:
	if not visible or active_npc == null or aftercare_mode:
		return

	# CNC auto-stop on low stamina
	if is_cnc_scene:
		GameState.stamina = maxf(0.0, GameState.stamina - dt * 2.2)
		if GameState.stamina <= 15.0:
			trigger_cnc_autostop("Low stamina (<= 15) — partner stopped immediately to check on you.")
			return

	# Struggle meter decays slightly if you stop mashing
	if is_cnc_scene and struggle_meter > 0.0 and not struggle_escaped:
		struggle_meter = maxf(0.0, struggle_meter - dt * 5.0)

	# Rhythm & fluid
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

	# Arousal & Edging progression across 7 stages
	if not climax_triggered:
		var rate := (0.045 + speed * 0.085) * (0.45 + depth * 0.55)
		if holding_back:
			edge_meter = minf(100.0, edge_meter + dt * (18.0 + speed * 14.0))
			arousal = clampf(arousal + rate * dt * 0.25, 0.0, 0.96)
			if edge_meter >= 100.0:
				# Risk of early climax when edging too long!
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
			stage_idx = 4 # Edge!
	else:
		if climax_timer > 0.0:
			climax_timer = maxf(0.0, climax_timer - dt)
			stage_idx = 5
		else:
			stage_idx = 6 # Afterglow
			afterglow_timer = maxf(0.0, afterglow_timer - dt)

	p_jiggle.step(dt, GameState.player_profile)
	n_jiggle.step(dt, active_npc.profile)

	var origin: Vector2 = world_ref.inworld_scene.get("contact_pt", Vector2(640, 420)) if world_ref != null else Vector2(640, 420)
	var floor_y: float = world_ref.player.pos.y if world_ref != null else origin.y + 42.0
	fluid.step(dt, origin, floor_y, arousal, speed, stage_idx == 6)

	# Update HUD labels & bars
	_arousal_bar.value = arousal * 100.0
	_edge_bar.value = edge_meter
	_struggle_bar.value = struggle_meter
	var giver_name := GameState.player_profile.display_name if giver_role == "player" else active_npc.profile.display_name
	_lbl_stage.text = "Stage: %s  |  Lead: %s  |  Pos: %s  |  Speed: %d%%  Depth: %d%%" % [
		STAGES[stage_idx], giver_name, position_id.capitalize(), int(speed * 100), int(depth * 100)
	]
	_sync_world_render_state()

func _process(delta: float) -> void:
	step_scene(delta)
