extends Control
class_name MainApp

var world_level: WorldLevel
var hud_layer: Control
var touch_controls: TouchControls
var age_gate: Control
var title_screen: Control
var pause_menu: Control
var character_creator: CharacterCreator
var settings_overlay: SettingsOverlay
var seducer_prompt: SeducerPromptOverlay
var scene_overlay: ConsensualSceneOverlay
var knockdown_overlay: KnockdownOverlay
var endgame_overlay: EndgameOverlay
var safehouse_menu: SafehouseMenu
var journal_overlay: JournalOverlay
var cnc_negotiation_overlay: CncNegotiationOverlay

var _hp_bar: ProgressBar
var _stamina_bar: ProgressBar
var _hud_top_lbl: Label
var _weapon_lbl: Label
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _continue_btn: Button
var _in_gameplay: bool = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_tree()
	GameState.state_changed.connect(_refresh_hud)
	if Settings.age_verified:
		show_title()
	else:
		show_age_gate()

func _build_tree() -> void:
	world_level = WorldLevel.new()
	world_level.visible = false
	world_level.seducer_proposition.connect(_on_seducer_proposition)
	world_level.auto_accept_scene.connect(_on_auto_accept_scene)
	world_level.cnc_ambush_triggered.connect(_on_cnc_ambush_triggered)
	world_level.cnc_threat_autostop.connect(_on_cnc_threat_autostop)
	world_level.safehouse_reached.connect(_on_safehouse_reached)
	world_level.knockdown_triggered.connect(_on_knockdown_triggered)
	world_level.evac_reached.connect(_on_evac_reached)
	world_level.zone_changed.connect(_on_zone_changed)
	world_level.banner_notice.connect(_show_banner)
	add_child(world_level)

	hud_layer = Control.new()
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.visible = false
	add_child(hud_layer)
	UIKit.fill_parent(hud_layer)
	_build_hud()

	touch_controls = TouchControls.new()
	touch_controls.weapon_cycle_pressed.connect(func():
		GameState.cycle_weapon()
		_refresh_hud()
	)
	touch_controls.medkit_pressed.connect(func():
		if GameState.use_medkit():
			AudioSynth.play("pickup")
			_show_banner("Used Medkit (+45 HP)")
	)
	hud_layer.add_child(touch_controls)
	UIKit.fill_parent(touch_controls)

	_build_title_screen()
	_build_age_gate()
	_build_pause_menu()

	character_creator = CharacterCreator.new()
	character_creator.visible = false
	character_creator.confirmed.connect(_on_creator_confirmed)
	character_creator.cancelled.connect(func():
		if _in_gameplay:
			_resume_world()
		else:
			show_title()
	)
	add_child(character_creator)
	UIKit.fill_parent(character_creator)

	settings_overlay = SettingsOverlay.new()
	settings_overlay.closed.connect(func():
		if _in_gameplay and not pause_menu.visible:
			_resume_world()
	)
	add_child(settings_overlay)
	UIKit.fill_parent(settings_overlay)

	seducer_prompt = SeducerPromptOverlay.new()
	seducer_prompt.accepted.connect(_start_consensual_scene)
	seducer_prompt.declined.connect(_on_seducer_declined)
	add_child(seducer_prompt)
	UIKit.fill_parent(seducer_prompt)

	scene_overlay = ConsensualSceneOverlay.new()
	scene_overlay.scene_closed.connect(_on_scene_ended)
	add_child(scene_overlay)
	UIKit.fill_parent(scene_overlay)

	knockdown_overlay = KnockdownOverlay.new()
	knockdown_overlay.restart_chosen.connect(_on_knockdown_restart)
	knockdown_overlay.accept_consequences_chosen.connect(_on_knockdown_consequences)
	add_child(knockdown_overlay)
	UIKit.fill_parent(knockdown_overlay)

	endgame_overlay = EndgameOverlay.new()
	endgame_overlay.continue_exploring.connect(_resume_world)
	endgame_overlay.return_to_title.connect(show_title)
	add_child(endgame_overlay)
	UIKit.fill_parent(endgame_overlay)

	safehouse_menu = SafehouseMenu.new()
	safehouse_menu.closed.connect(_resume_world)
	safehouse_menu.request_cnc_negotiation.connect(func(pid: String, pname: String) -> void:
		cnc_negotiation_overlay.open_for_partner(pid, pname)
	)
	add_child(safehouse_menu)
	UIKit.fill_parent(safehouse_menu)

	cnc_negotiation_overlay = CncNegotiationOverlay.new()
	cnc_negotiation_overlay.pact_saved.connect(func(pact: CncPact) -> void:
		_show_banner("CNC pact negotiated with %s (Safeword: %s)." % [pact.partner_name, pact.safeword])
		safehouse_menu.open()
	)
	cnc_negotiation_overlay.closed.connect(func() -> void: safehouse_menu.open())
	add_child(cnc_negotiation_overlay)
	UIKit.fill_parent(cnc_negotiation_overlay)

	journal_overlay = JournalOverlay.new()
	journal_overlay.closed.connect(func():
		if _in_gameplay and not pause_menu.visible:
			_resume_world()
	)
	add_child(journal_overlay)
	UIKit.fill_parent(journal_overlay)

func _build_hud() -> void:
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12
	top_bar.offset_right = -12
	top_bar.offset_top = 10
	top_bar.offset_bottom = 86
	UIKit.style_panel(top_bar, Color(0.08, 0.08, 0.11, 0.86), UIKit.BORDER, 10)
	hud_layer.add_child(top_bar)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	top_bar.add_child(h)

	var bars := VBoxContainer.new()
	bars.custom_minimum_size = Vector2(230, 0)
	bars.add_theme_constant_override("separation", 6)
	h.add_child(bars)

	_hp_bar = _make_stat_bar(Color(0.84, 0.24, 0.22), "HP")
	bars.add_child(_hp_bar)
	_stamina_bar = _make_stat_bar(Color(0.88, 0.62, 0.20), "STAMINA")
	bars.add_child(_stamina_bar)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)

	_hud_top_lbl = UIKit.make_label("Ashen Boulevard · Day 1 · 10:30", 15, UIKit.TEXT_MAIN)
	mid.add_child(_hud_top_lbl)

	_weapon_lbl = UIKit.make_label("PISTOL 12/48 · Scrap 20 · Medkits 2", 15, UIKit.ACCENT)
	mid.add_child(_weapon_lbl)

	var journal_btn := UIKit.make_button("Journal", Color(0.24, 0.30, 0.36), Vector2(100, 42), 14)
	journal_btn.pressed.connect(func():
		world_level.simulation_paused = true
		journal_overlay.open()
	)
	h.add_child(journal_btn)

	var pause_btn := UIKit.make_button("Pause", Color(0.32, 0.26, 0.24), Vector2(96, 42), 14)
	pause_btn.pressed.connect(open_pause)
	h.add_child(pause_btn)

	# Small HUD toast for area names & notices (no full-screen splash between areas)
	_banner_lbl = UIKit.make_label("", 17, Color(1.0, 0.90, 0.62))
	_banner_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner_lbl.offset_top = 96
	_banner_lbl.offset_bottom = 128
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_layer.add_child(_banner_lbl)

func _make_stat_bar(fill_col: Color, _label: String) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.max_value = 100.0
	pb.value = 100.0
	pb.custom_minimum_size = Vector2(220, 22)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.16, 0.20)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	return pb

func _build_age_gate() -> void:
	age_gate = Control.new()
	age_gate.visible = false
	add_child(age_gate)
	UIKit.fill_parent(age_gate)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.07, 1.0)
	age_gate.add_child(bg)

	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	age_gate.add_child(c)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 320)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 14)
	c.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	v.add_child(UIKit.make_label("BLIGHTFALL — 18+ ADULT CONTENT NOTICE", 22, UIKit.ACCENT))
	var desc := UIKit.make_label("This post-apocalyptic survival platformer contains adult consensual sexual themes between fictional adult characters (21+). Undead are combat-only enemies, defeat never triggers scenes, and every scene has an instant Stop button.\n\nBy continuing, you confirm you are 18 years of age or older.", 15, UIKit.TEXT_MAIN)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)

	var ok_btn := UIKit.make_button("I am 18+ — Enter Blightfall", UIKit.SAFE, Vector2(260, 50), 17)
	ok_btn.pressed.connect(func():
		Settings.age_verified = true
		Settings.save_settings()
		show_title()
	)
	row.add_child(ok_btn)

	var exit_btn := UIKit.make_button("Exit", Color(0.42, 0.20, 0.20), Vector2(120, 50), 16)
	exit_btn.pressed.connect(func(): get_tree().quit())
	row.add_child(exit_btn)

func _build_title_screen() -> void:
	title_screen = Control.new()
	title_screen.visible = false
	add_child(title_screen)
	UIKit.fill_parent(title_screen)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.09, 0.07, 0.09, 1.0)
	title_screen.add_child(bg)

	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_screen.add_child(c)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 420)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 14)
	c.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	v.add_child(UIKit.make_label("BLIGHTFALL", 36, UIKit.ACCENT))
	v.add_child(UIKit.make_label("v0.3.0 · Seamless Open-Map Survival Platformer Shooter", 15, UIKit.TEXT_MUTED))

	_continue_btn = UIKit.make_button("Continue Saved Run", UIKit.SAFE, Vector2(0, 48), 17)
	_continue_btn.pressed.connect(func():
		if GameState.load_game():
			_enter_gameplay(true)
	)
	v.add_child(_continue_btn)

	var new_btn := UIKit.make_button("New Survival Run (Character Creator)", Color(0.68, 0.36, 0.18), Vector2(0, 48), 17)
	new_btn.pressed.connect(func():
		title_screen.visible = false
		character_creator.open_with(BodyProfile.make_default_player())
	)
	v.add_child(new_btn)

	var quick_btn := UIKit.make_button("Quick Deploy (Default Survivor)", Color(0.28, 0.32, 0.40), Vector2(0, 46), 16)
	quick_btn.pressed.connect(func():
		GameState.reset_new_run()
		_enter_gameplay(false)
	)
	v.add_child(quick_btn)

	var set_btn := UIKit.make_button("Settings", Color(0.24, 0.24, 0.28), Vector2(0, 44), 16)
	set_btn.pressed.connect(func(): settings_overlay.open())
	v.add_child(set_btn)

func _build_pause_menu() -> void:
	pause_menu = Control.new()
	pause_menu.visible = false
	add_child(pause_menu)
	UIKit.fill_parent(pause_menu)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.68)
	pause_menu.add_child(dim)

	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(c)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(400, 390)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	c.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	v.add_child(UIKit.make_label("PAUSED", 24, UIKit.ACCENT))

	var res_btn := UIKit.make_button("Resume", UIKit.SAFE, Vector2(0, 44), 16)
	res_btn.pressed.connect(_resume_world)
	v.add_child(res_btn)

	var save_btn := UIKit.make_button("Save Run", Color(0.26, 0.34, 0.28), Vector2(0, 42), 15)
	save_btn.pressed.connect(func():
		if GameState.save_game():
			_show_banner("Saved continuous-map position & run state.")
			_resume_world()
	)
	v.add_child(save_btn)

	var load_btn := UIKit.make_button("Load Run", Color(0.26, 0.30, 0.36), Vector2(0, 42), 15)
	load_btn.pressed.connect(func():
		if GameState.load_game():
			_enter_gameplay(true)
	)
	v.add_child(load_btn)

	var set_btn := UIKit.make_button("Settings", Color(0.26, 0.26, 0.30), Vector2(0, 42), 15)
	set_btn.pressed.connect(func(): settings_overlay.open())
	v.add_child(set_btn)

	var title_btn := UIKit.make_button("Quit to Title", Color(0.46, 0.22, 0.22), Vector2(0, 42), 15)
	title_btn.pressed.connect(show_title)
	v.add_child(title_btn)

func _process(delta: float) -> void:
	if _in_gameplay and world_level.visible:
		world_level.touch_input = touch_controls.input_state
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		if _banner_timer <= 0.0:
			_banner_lbl.text = ""
	if _in_gameplay and Input.is_action_just_pressed("ui_cancel"):
		if scene_overlay.visible:
			scene_overlay.trigger_safeword_or_stop()
		elif pause_menu.visible:
			_resume_world()
		elif not seducer_prompt.visible and not safehouse_menu.visible and not journal_overlay.visible and not knockdown_overlay.visible and not endgame_overlay.visible:
			open_pause()

func show_age_gate() -> void:
	_in_gameplay = false
	world_level.visible = false
	hud_layer.visible = false
	title_screen.visible = false
	pause_menu.visible = false
	age_gate.visible = true

func show_title() -> void:
	_in_gameplay = false
	world_level.visible = false
	world_level.simulation_paused = true
	hud_layer.visible = false
	age_gate.visible = false
	pause_menu.visible = false
	character_creator.visible = false
	knockdown_overlay.visible = false
	endgame_overlay.visible = false
	_continue_btn.disabled = not GameState.has_save()
	title_screen.visible = true

func _on_creator_confirmed(profile: BodyProfile) -> void:
	GameState.reset_new_run(profile)
	_enter_gameplay(false)

func _enter_gameplay(use_saved_pos: bool = false) -> void:
	_in_gameplay = true
	age_gate.visible = false
	title_screen.visible = false
	pause_menu.visible = false
	character_creator.visible = false
	knockdown_overlay.visible = false
	endgame_overlay.visible = false
	world_level.visible = true
	world_level.simulation_paused = false
	world_level.load_level(0, use_saved_pos)
	hud_layer.visible = true
	_refresh_hud()

func open_pause() -> void:
	world_level.simulation_paused = true
	pause_menu.visible = true

func _resume_world() -> void:
	pause_menu.visible = false
	safehouse_menu.visible = false
	journal_overlay.visible = false
	world_level.simulation_paused = false
	_refresh_hud()

func _on_zone_changed(zone_name: String, subtitle: String) -> void:
	_show_banner("Entering %s — %s" % [zone_name, subtitle])
	_refresh_hud()

func _on_knockdown_triggered() -> void:
	# Live in-world knockdown — world camera stays live, no full-screen splash!
	knockdown_overlay.show_knockdown(GameState.last_knockdown_source)

func _on_knockdown_restart() -> void:
	world_level.respawn_at_checkpoint()
	_show_banner("Respawned at last safehouse checkpoint.")
	_refresh_hud()

func _on_knockdown_consequences() -> void:
	var cons := GameState.apply_knockdown_consequence()
	world_level.wake_up_after_consequence(cons)
	_show_banner(str(cons["message"]))
	_refresh_hud()

func _on_evac_reached() -> void:
	endgame_overlay.open_endgame()

func _on_seducer_proposition(npc: LivingNpc) -> void:
	world_level.simulation_paused = true
	seducer_prompt.open_for(npc)

func _on_auto_accept_scene(npc: LivingNpc) -> void:
	_start_consensual_scene(npc)

func _start_consensual_scene(npc: LivingNpc) -> void:
	hud_layer.visible = false
	world_level.simulation_paused = false
	scene_overlay.open_scene(npc, world_level, null)

func _on_cnc_ambush_triggered(npc: LivingNpc, pact: CncPact) -> void:
	hud_layer.visible = false
	world_level.simulation_paused = false
	scene_overlay.open_scene(npc, world_level, pact)

func _on_cnc_threat_autostop(_npc: LivingNpc, reason: String) -> void:
	if scene_overlay.visible:
		scene_overlay.trigger_cnc_autostop(reason)

func _on_seducer_declined(npc: LivingNpc) -> void:
	npc.on_declined()
	if npc.state == "HOSTILE_COMBAT":
		_show_banner("%s turned hostile — watch for gunfire!" % npc.profile.display_name)
	else:
		_show_banner("%s backed off." % npc.profile.display_name)
	_resume_world()

func _on_scene_ended(outcome_text: String) -> void:
	hud_layer.visible = true
	_show_banner(outcome_text)
	_resume_world()

func _on_safehouse_reached() -> void:
	world_level.simulation_paused = true
	safehouse_menu.open()

func _show_banner(msg: String) -> void:
	_banner_lbl.text = msg
	_banner_timer = 4.5

func _refresh_hud() -> void:
	if not is_instance_valid(_hp_bar):
		return
	_hp_bar.max_value = GameState.max_hp
	_hp_bar.value = GameState.hp
	_stamina_bar.max_value = GameState.get_effective_max_stamina()
	_stamina_bar.value = GameState.stamina
	var z := LevelData.get_zone_at(GameState.player_pos.x)
	var inj_tag := " · [INJURED %.1fh]" % GameState.injured_hours if GameState.injured_hours > 0.0 else ""
	_hud_top_lbl.text = "%s · %s%s" % [str(z["name"]), GameState.format_clock(), inj_tag]
	var wid := GameState.active_weapon
	var st := WeaponData.get_stats(wid, int(GameState.weapon_upgrades.get(wid, 0)))
	var mag := int(GameState.mag_ammo.get(wid, 0))
	var res := int(GameState.reserve_ammo.get(str(st["ammo_type"]), 0))
	var preg_tag := " · PREGNANT (D%d)" % int(ceil(GameState.player_profile.preg_days)) if GameState.player_profile.pregnant else ""
	_weapon_lbl.text = "%s %d/%d · Scrap %d · Medkits %d · Kills %d%s" % [
		str(st["short"]), mag, res, GameState.scrap, GameState.medkits, GameState.undead_kills, preg_tag
	]
