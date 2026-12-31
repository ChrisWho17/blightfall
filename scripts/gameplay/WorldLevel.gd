extends Node2D
class_name WorldLevel

signal seducer_proposition(npc: LivingNpc)
signal auto_accept_scene(npc: LivingNpc)
signal cnc_ambush_triggered(npc: LivingNpc, pact: CncPact)
signal cnc_threat_autostop(npc: LivingNpc, reason: String)
signal safehouse_reached
signal evac_reached
signal knockdown_triggered
signal zone_changed(zone_name: String, subtitle: String)
signal banner_notice(msg: String)

const ACTIVE_SIM_RADIUS := 1450.0 # Mobile-friendly streaming radius around camera

var level_data: Dictionary = {}
var player: PlayerController = PlayerController.new()
var undead_list: Array[UndeadEnemy] = []
var living_npcs: Array[LivingNpc] = []
var crates: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var particles: Array[Dictionary] = []

var camera_pos: Vector2 = Vector2.ZERO
var camera_shake: float = 0.0
var camera_zoom: float = 1.0
var inworld_scene: Dictionary = {} # Live in-world consensual/CNC scene render state (no modal panel!)
var simulation_paused: bool = false
var night_wave_timer: float = 12.0
var day_time_rate: float = 0.16
var active_undead_stepped: int = 0 # Telemetry for mobile chunking tests
var _last_zone_idx: int = -1
var _evac_triggered: bool = false

var touch_input: Dictionary = {
	"left": false, "right": false, "up": false, "down": false,
	"jump": false, "shoot": false, "reload": false, "interact": false,
}
var _prev_jump: bool = false
var _prev_reload: bool = false
var _prev_interact: bool = false
var _prev_mash: bool = false

func load_level(_idx: int = 0, use_saved_pos: bool = false) -> void:
	level_data = LevelData.get_continuous_world()
	GameState.level_index = 0
	var spawn_pt: Vector2 = GameState.player_pos if use_saved_pos else level_data["spawn"]
	player.reset_at(spawn_pt)
	undead_list.clear()
	living_npcs.clear()
	crates.clear()
	bullets.clear()
	particles.clear()
	_evac_triggered = false

	for u in level_data["undead"]:
		undead_list.append(UndeadEnemy.new(str(u["kind"]), u["pos"]))

	for n in level_data["living_npcs"]:
		var nid := str(n["id"])
		var prof := GameState.get_npc_profile(nid)
		if prof == null:
			prof = BodyProfile.generate_npc(int(n["seed"]), Settings.furries_enabled, str(n["role"]), nid)
			GameState.register_living_npc(prof)
		living_npcs.append(LivingNpc.new(prof, n["pos"]))

	for c in level_data["crates"]:
		var cd: Dictionary = c.duplicate(true)
		cd["opened"] = GameState.opened_crates.has(str(cd["id"]))
		crates.append(cd)

	var z := LevelData.get_zone_at(player.pos.x)
	_last_zone_idx = int(z["index"])
	GameState.current_zone_idx = _last_zone_idx
	camera_pos = Vector2(clampf(player.pos.x - 640.0, 0.0, maxf(0.0, float(level_data["width"]) - 1280.0)), 0.0)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if level_data.is_empty():
		return
	if not inworld_scene.is_empty():
		# Smooth camera zoom directly onto the in-world scene while keeping background live
		var target_z: float = 4.35 + float(inworld_scene.get("intensity_pulse", 0.0)) * 0.22
		camera_zoom = lerpf(camera_zoom, target_z, minf(1.0, delta * 6.5))
		var anchor: Vector2 = inworld_scene.get("anchor", player.pos)
		var vp := get_viewport_rect().size
		if vp.x <= 0.0:
			vp = Vector2(1280, 720)
		var focus := anchor + Vector2(6.0, -24.0)
		var target_cam := focus - Vector2(vp.x * 0.5 / camera_zoom, vp.y * 0.54 / camera_zoom)
		camera_pos = camera_pos.lerp(target_cam, minf(1.0, delta * 6.0))
		# Check undead/raider threat proximity for CNC auto-stop!
		if bool(inworld_scene.get("is_cnc", false)):
			var threat_dir := _nearest_threat_dir(anchor, 280.0)
			if threat_dir != 0.0:
				var npc_ref: LivingNpc = inworld_scene.get("npc", null)
				if npc_ref != null:
					npc_ref.on_cnc_threat_defend(threat_dir)
				cnc_threat_autostop.emit(npc_ref, "Undead/raider nearby — partner broke off to fight alongside you!")
		queue_redraw()
		return
	camera_zoom = lerpf(camera_zoom, 1.0, minf(1.0, delta * 7.0))
	if player.knockdown_pending:
		# Live world camera gently focuses on collapsed player (no full-screen splash!)
		queue_redraw()
		return
	if simulation_paused:
		return
	step_world(delta)
	queue_redraw()

func _active_solids() -> Array:
	var solids: Array = level_data["solids"].duplicate()
	# Add locked Raider Holding Pen gate when captured
	if GameState.captured_in_pen:
		solids.append(level_data["raider_pen_gate"])
	return solids

func step_world(dt: float, override_input: Dictionary = {}) -> void:
	GameState.advance_time(day_time_rate * dt)
	var is_night := GameState.is_night()

	# Night wave spawning near player
	if is_night:
		night_wave_timer -= dt
		if night_wave_timer <= 0.0 and active_undead_stepped < 10:
			night_wave_timer = 11.0
			var side := 1.0 if randf() < 0.65 else -1.0
			var sx := clampf(player.pos.x + side * 560.0, 100.0, float(level_data["width"]) - 120.0)
			var roll := randf()
			var kind := "runner" if roll < 0.45 else ("brute" if roll < 0.65 else "shambler")
			undead_list.append(UndeadEnemy.new(kind, Vector2(sx, float(level_data["ground_y"]) - 40.0)))
			banner_notice.emit("Night horde closing in!")

	var inp := override_input if not override_input.is_empty() else _read_input()

	if bool(inp.get("interact_pressed", false)):
		_try_interact()

	var solids := _active_solids()
	var one_ways: Array = level_data["one_ways"]
	var ladders: Array = level_data["ladders"]
	var pev := player.step(dt, inp, solids, one_ways, ladders, float(level_data["width"]))
	if bool(pev["jumped"]):
		AudioSynth.play("jump")
	for shot in pev["shots"]:
		bullets.append(shot)
		camera_shake = maxf(camera_shake, 4.5)

	# Knockdown prompt trigger (NON-SEXUAL)
	if player.knockdown_pending:
		simulation_paused = true
		knockdown_triggered.emit()
		return

	# Seamless zone detection (no loading or splash screens!)
	var z := LevelData.get_zone_at(player.pos.x)
	var z_idx := int(z["index"])
	if z_idx != _last_zone_idx:
		_last_zone_idx = z_idx
		GameState.current_zone_idx = z_idx
		zone_changed.emit(str(z["name"]), str(z["subtitle"]))

	# Automatic safehouse checkpoint unlock when walking past a safehouse
	for sh in level_data["safehouses"]:
		var sh_x := float(sh["x"])
		if absf(player.pos.x - sh_x) < 90.0 and absf(GameState.last_checkpoint_pos.x - sh_x) > 100.0:
			GameState.last_checkpoint_pos = Vector2(sh_x, float(level_data["ground_y"]))
			banner_notice.emit("Checkpoint reached: %s [USE to enter workbench]" % str(sh["name"]))

	# Evac Point check (far end of continuous map -> Endgame Cinematic)
	if not _evac_triggered and absf(player.pos.x - float(level_data["evac_x"])) < 70.0:
		_evac_triggered = true
		simulation_paused = true
		evac_reached.emit()
		return

	# Streamed/chunked undead processing: only process enemies near the camera
	var cam_center_x := camera_pos.x + 640.0
	active_undead_stepped = 0
	for u in undead_list:
		if u.state == "DEAD":
			continue
		if absf(u.pos.x - cam_center_x) > ACTIVE_SIM_RADIUS:
			continue
		active_undead_stepped += 1
		u.step(dt, player, solids, one_ways, is_night)

	# Streamed living NPC processing
	for npc in living_npcs:
		if npc.state == "DEFEATED":
			continue
		if absf(npc.pos.x - cam_center_x) > ACTIVE_SIM_RADIUS:
			continue
		var threat_near := _nearest_threat_dir(npc.pos, 300.0) != 0.0
		var nev := npc.step(dt, player, solids, threat_near)
		for shot in nev["shots"]:
			bullets.append(shot)
		if bool(nev.get("trigger_cnc_ambush", false)):
			var pact := GameState.get_cnc_pact(npc.profile.id)
			if Settings.cnc_ambush_enabled and pact != null and pact.is_valid_and_active():
				cnc_ambush_triggered.emit(npc, pact)
		elif bool(nev["trigger_proposition"]):
			if Settings.auto_accept_seducers:
				auto_accept_scene.emit(npc)
			else:
				seducer_proposition.emit(npc)

	_step_bullets(dt, solids)

	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["pos"] += p["vel"] * dt
		p["vel"].y += 180.0 * dt
		p["life"] -= dt
		if p["life"] <= 0.0:
			particles.remove_at(i)

	# Smooth camera follow across entire continuous world
	var vp := get_viewport_rect().size
	if vp.x <= 0.0:
		vp = Vector2(1280, 720)
	var target_x := clampf(player.pos.x + player.facing * 90.0 - vp.x * 0.5, 0.0, maxf(0.0, float(level_data["width"]) - vp.x))
	var target_y := clampf(player.pos.y - vp.y * 0.62, -120.0, maxf(0.0, float(level_data["ground_y"]) + 160.0 - vp.y))
	camera_pos = camera_pos.lerp(Vector2(target_x, target_y), minf(1.0, dt * 8.0))
	camera_shake = maxf(0.0, camera_shake - dt * 18.0)

func respawn_at_checkpoint() -> void:
	GameState.hp = GameState.max_hp
	GameState.stamina = GameState.get_effective_max_stamina()
	player.reset_at(GameState.last_checkpoint_pos)
	simulation_paused = false
	queue_redraw()

func wake_up_after_consequence(consequence: Dictionary) -> void:
	player.knockdown_pending = false
	player.invuln_timer = 1.6
	if str(consequence.get("kind", "")) == "captured_raiders":
		player.reset_at(LevelData.RAIDER_PEN_SPAWN)
	else:
		# Push nearby undead back slightly so player isn't immediately re-downed
		for u in undead_list:
			if u.state != "DEAD" and absf(u.pos.x - player.pos.x) < 150.0:
				u.pos.x += signf(u.pos.x - player.pos.x + 0.1) * 140.0
	simulation_paused = false
	queue_redraw()

func _step_bullets(dt: float, solids: Array) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b["pos"] += b["vel"] * dt
		b["life"] -= dt
		var hit := false
		if b["life"] <= 0.0:
			hit = true
		if not hit:
			for s in solids:
				var sr: Rect2 = s
				if sr.has_point(b["pos"]):
					_spawn_particles(b["pos"], Color(0.95, 0.80, 0.45), 4)
					hit = true
					break
		if not hit and bool(b["from_player"]):
			for u in undead_list:
				if u.state != "DEAD" and u.get_rect().has_point(b["pos"]):
					var died := u.take_damage(float(b["damage"]), signf(b["vel"].x))
					AudioSynth.play("hit")
					_spawn_particles(b["pos"], Color(0.62, 0.66, 0.60), 6)
					if died:
						GameState.undead_kills += 1
						GameState.scrap += 3 if u.kind == "brute" else 1
						_spawn_particles(u.pos - Vector2(0, 36), Color(0.55, 0.58, 0.56), 18)
						if player.grabbed_by == u:
							player.grabbed_by = null
					hit = true
					break
			if not hit:
				for npc in living_npcs:
					if npc.state == "HOSTILE_COMBAT" and npc.get_rect().has_point(b["pos"]):
						var down := npc.take_damage(float(b["damage"]))
						AudioSynth.play("hit")
						_spawn_particles(b["pos"], Color(0.90, 0.72, 0.40), 6)
						if down:
							GameState.scrap += 6
							banner_notice.emit("%s backed off and dropped 6 scrap." % npc.profile.display_name)
						hit = true
						break
		elif not hit and not bool(b["from_player"]):
			if player.get_rect().has_point(b["pos"]):
				player.take_damage(float(b["damage"]))
				hit = true
		if hit:
			bullets.remove_at(i)

func _spawn_particles(origin: Vector2, col: Color, count: int) -> void:
	for i in count:
		particles.append({
			"pos": origin + Vector2(randf_range(-10, 10), randf_range(-10, 10)),
			"vel": Vector2(randf_range(-110, 110), randf_range(-160, -20)),
			"color": col,
			"size": randf_range(2.5, 5.5),
			"life": randf_range(0.25, 0.65),
		})

func _try_interact() -> void:
	# 1. Pick lock on Raider Holding Pen gate if captured
	if GameState.captured_in_pen and absf(player.pos.x - LevelData.RAIDER_PEN_GATE_X) < 95.0:
		GameState.captured_in_pen = false
		AudioSynth.play("pickup")
		banner_notice.emit("Picked the holding pen lock! Grab your gear stash just outside.")
		return

	# 2. Reclaim Raider Gear Stash
	if not GameState.raider_stash_items.is_empty() and player.pos.distance_to(LevelData.RAIDER_STASH_POS) < 85.0:
		if GameState.retrieve_raider_stash():
			AudioSynth.play("pickup")
			banner_notice.emit("Reclaimed all stashed scrap and ammo from the raider crate!")
			return

	# 3. Safehouse workbench
	for sh in level_data["safehouses"]:
		if absf(player.pos.x - float(sh["x"])) < 90.0:
			GameState.last_checkpoint_pos = Vector2(float(sh["x"]), float(level_data["ground_y"]))
			safehouse_reached.emit()
			return

	# 4. Evac helipad
	if absf(player.pos.x - float(level_data["evac_x"])) < 95.0:
		_evac_triggered = true
		simulation_paused = true
		evac_reached.emit()
		return

	# 5. Loot crates
	for c in crates:
		if not bool(c["opened"]) and player.pos.distance_to(c["pos"]) < 72.0:
			c["opened"] = true
			GameState.opened_crates[str(c["id"])] = true
			AudioSynth.play("pickup")
			var k := str(c["kind"])
			if k == "ammo":
				GameState.reserve_ammo["9mm"] = int(GameState.reserve_ammo.get("9mm", 0)) + 24
				GameState.reserve_ammo["shells"] = int(GameState.reserve_ammo.get("shells", 0)) + 8
				GameState.reserve_ammo["smg"] = int(GameState.reserve_ammo.get("smg", 0)) + 32
				banner_notice.emit("Scavenged Ammo Crate (+24 9mm, +8 Shells, +32 SMG)")
			elif k == "medkit":
				GameState.medkits += 1
				banner_notice.emit("Scavenged Medkit (+1)")
			elif k == "scrap":
				GameState.scrap += 15
				banner_notice.emit("Scavenged Scrap Cache (+15 Scrap)")
			elif k == "weapon_shotgun":
				GameState.unlock_weapon("shotgun")
				GameState.active_weapon = "shotgun"
				GameState.reserve_ammo["shells"] = int(GameState.reserve_ammo.get("shells", 0)) + 12
				banner_notice.emit("Picked up Trench 12G Shotgun!")
			elif k == "weapon_smg":
				GameState.unlock_weapon("smg")
				GameState.active_weapon = "smg"
				GameState.reserve_ammo["smg"] = int(GameState.reserve_ammo.get("smg", 0)) + 48
				banner_notice.emit("Picked up Viper SMG!")
			GameState.state_changed.emit()
			return

func _read_input() -> Dictionary:
	var mx := 0.0
	if Input.is_action_pressed("move_left") or bool(touch_input["left"]):
		mx -= 1.0
	if Input.is_action_pressed("move_right") or bool(touch_input["right"]):
		mx += 1.0
	var my := 0.0
	if Input.is_action_pressed("move_up") or bool(touch_input["up"]):
		my -= 1.0
	if Input.is_action_pressed("move_down") or bool(touch_input["down"]):
		my += 1.0
	var j_now := Input.is_action_pressed("jump") or bool(touch_input["jump"])
	var r_now := Input.is_action_pressed("reload") or bool(touch_input["reload"])
	var i_now := Input.is_action_pressed("interact") or bool(touch_input["interact"])
	var s_now := Input.is_action_pressed("shoot") or bool(touch_input["shoot"])
	var mash_now := j_now or s_now or (absf(mx) > 0.5)

	if Input.is_action_just_pressed("weapon_next"):
		GameState.cycle_weapon()

	var out := {
		"move_x": mx,
		"move_y": my,
		"jump_held": j_now,
		"jump_pressed": j_now and not _prev_jump,
		"shoot_held": s_now,
		"reload_pressed": r_now and not _prev_reload,
		"interact_pressed": i_now and not _prev_interact,
		"mash_pressed": mash_now and not _prev_mash,
	}
	_prev_jump = j_now
	_prev_reload = r_now
	_prev_interact = i_now
	_prev_mash = mash_now
	return out

func advance_undead_during_scene(seconds: float) -> void:
	for u in undead_list:
		if u.state == "DEAD":
			continue
		var dx := player.pos.x - u.pos.x
		if absf(dx) > 120.0 and absf(dx) < 900.0:
			u.pos.x += signf(dx) * minf(absf(dx) - 120.0, u.speed * seconds * 0.45)

func _draw() -> void:
	if level_data.is_empty():
		return
	var vp := get_viewport_rect().size
	if vp.x <= 0.0:
		vp = Vector2(1280, 720)
	var shake := Vector2(randf_range(-camera_shake, camera_shake), randf_range(-camera_shake, camera_shake)) if camera_shake > 0.1 else Vector2.ZERO
	var cam := camera_pos + shake
	var view_min_x := cam.x - 160.0
	var view_max_x := cam.x + vp.x + 160.0

	# Current zone sky colors (smoothly changes across day / dusk / night)
	var zone := LevelData.get_zone_at(player.pos.x)
	var night_factor := _night_blend()
	var sky_top: Color = zone["sky_day_top"].lerp(zone["sky_night_top"], night_factor)
	var sky_bot: Color = zone["sky_day_bot"].lerp(zone["sky_night_bot"], night_factor)
	for band in 16:
		var t := float(band) / 16.0
		var col := sky_top.lerp(sky_bot, pow(t, 0.92))
		draw_rect(Rect2(0, t * vp.y, vp.x, vp.y / 16.0 + 2.0), col)

	# Radiant Sun / Moon with soft concentric atmospheric halo
	var orb := Vector2(vp.x * 0.78, vp.y * 0.19)
	if night_factor > 0.5:
		draw_circle(orb, 92.0, Color(0.55, 0.68, 0.95, 0.10))
		draw_circle(orb, 54.0, Color(0.72, 0.80, 0.96, 0.18))
		draw_circle(orb, 28.0, Color(0.92, 0.94, 0.99, 0.92))
		# Twinkling night stars
		for st_i in 28:
			var sx := fposmod(float(st_i * 97 + 41), vp.x)
			var sy := float((st_i * 53) % int(vp.y * 0.36))
			draw_circle(Vector2(sx, sy), 1.4 if st_i % 3 == 0 else 0.9, Color(0.92, 0.95, 1.0, 0.55 * night_factor))
	else:
		draw_circle(orb, 115.0, Color(1.0, 0.68, 0.34, 0.11))
		draw_circle(orb, 66.0, Color(1.0, 0.76, 0.42, 0.22))
		draw_circle(orb, 34.0, Color(1.0, 0.86, 0.58, 0.92))

	# Drifting atmospheric cloud ribbons (0.06x parallax)
	var cloud_col := Color(0.86, 0.74, 0.64, 0.14).lerp(Color(0.24, 0.28, 0.40, 0.16), night_factor)
	for ci in 7:
		var cx := fposmod(float(ci) * 260.0 - cam.x * 0.06, vp.x + 320.0) - 160.0
		var cy := 75.0 + float((ci * 47) % 130)
		draw_colored_polygon(CharacterRig._ellipse_poly(Vector2(cx, cy), 92.0 + float(ci % 3) * 28.0, 14.0, 0.0, 14), cloud_col)

	# Far Parallax Layer (0.14x): Jagged ruined skyline silhouettes + radio towers
	var far_sil := Color(0.14, 0.13, 0.17, 0.88).lerp(Color(0.05, 0.06, 0.10, 0.94), night_factor)
	for fi in 16:
		var fx := fposmod(float(fi) * 145.0 - cam.x * 0.14, vp.x + 220.0) - 110.0
		var fh := 155.0 + float((fi * 67) % 170)
		var fw := 78.0 + float((fi * 31) % 48)
		var top_y := vp.y - fh - 110.0
		# Ruined stepped/jagged roofline polygon
		var roof := PackedVector2Array([
			Vector2(fx, vp.y), Vector2(fx, top_y + 18.0),
			Vector2(fx + fw * 0.28, top_y), Vector2(fx + fw * 0.62, top_y + 12.0),
			Vector2(fx + fw * 0.82, top_y + 4.0), Vector2(fx + fw, top_y + 24.0),
			Vector2(fx + fw, vp.y),
		])
		draw_colored_polygon(roof, far_sil)
		if fi % 4 == 0:
			draw_line(Vector2(fx + fw * 0.3, top_y), Vector2(fx + fw * 0.3, top_y - 42.0), far_sil, 2.0)
			draw_circle(Vector2(fx + fw * 0.3, top_y - 42.0), 2.5, Color(0.95, 0.22, 0.20, 0.75))

	# Atmospheric horizon fog/haze band between far and mid ruins
	var haze_col := sky_bot.lerp(Color(0.45, 0.38, 0.36), 0.35)
	haze_col.a = 0.24
	draw_rect(Rect2(0, vp.y * 0.48, vp.x, vp.y * 0.28), haze_col)

	# Mid Parallax Layer (0.34x): Ruined city facades with recessed lit/dark windows & ledges
	var mid_col := Color(0.11, 0.11, 0.14, 0.94).lerp(Color(0.04, 0.05, 0.08, 0.96), night_factor)
	var mid_rim := mid_col.lightened(0.12)
	var w_lit: Color = zone["window_col"]
	w_lit.a = 0.85 if night_factor > 0.45 else 0.38
	var w_dark := mid_col.darkened(0.32)
	for mi in 12:
		var mx := fposmod(float(mi) * 215.0 - cam.x * 0.34, vp.x + 280.0) - 140.0
		var mh := 170.0 + float((mi * 83) % 150)
		var mw := 124.0 + float((mi * 29) % 44)
		var my := vp.y - mh - 95.0
		draw_rect(Rect2(mx, my, mw, mh + 110.0), mid_col)
		draw_rect(Rect2(mx, my, mw, 5.0), mid_rim)
		for row in 4:
			for col_i in 3:
				var wx := mx + 16.0 + float(col_i) * 34.0
				var wy := my + 20.0 + float(row) * 34.0
				var is_lit := ((mi + row * 3 + col_i) % 5 == 0)
				draw_rect(Rect2(wx, wy, 16.0, 22.0), w_lit if is_lit else w_dark)

	CharacterRig.outline_zoom_inv = 1.0 / maxf(1.0, camera_zoom)
	draw_set_transform(-cam * camera_zoom, 0.0, Vector2(camera_zoom, camera_zoom))

	# Zone boundary landmark arches (visual transition cues, zero loading screens!)
	for z_b in [3600.0, 7200.0, 10800.0]:
		if z_b >= view_min_x and z_b <= view_max_x:
			draw_rect(Rect2(z_b - 10, 340, 20, 240), Color(0.28, 0.30, 0.32))
			draw_rect(Rect2(z_b - 55, 340, 110, 24), Color(0.84, 0.56, 0.22))

	# Solids (culled to camera view)
	for s in _active_solids():
		var r: Rect2 = s
		if r.position.x < 0.0 and r.size.x <= 100.0:
			continue
		if r.position.x >= float(level_data["width"]):
			continue
		if r.position.x + r.size.x < view_min_x or r.position.x > view_max_x:
			continue
		if r.size.y > 150.0 and r.size.x > 500.0:
			# Layered textured asphalt road + concrete curb + weathered cracks + streetlights + rusted cars
			draw_rect(Rect2(view_min_x, r.position.y, view_max_x - view_min_x, r.size.y), Color(0.13, 0.13, 0.15))
			draw_rect(Rect2(view_min_x, r.position.y, view_max_x - view_min_x, 10.0), Color(0.28, 0.26, 0.25))
			draw_line(Vector2(view_min_x, r.position.y), Vector2(view_max_x, r.position.y), Color(0.42, 0.39, 0.36), 2.0)
			var start_dash := int(floor(maxf(0.0, view_min_x) / 120.0)) * 120
			for rx in range(start_dash, int(minf(float(level_data["width"]), view_max_x)), 120):
				var fx := float(rx)
				draw_rect(Rect2(fx, r.position.y + 28.0, 54.0, 5.0), Color(0.74, 0.58, 0.22, 0.58))
				# Asphalt cracks & gravel texture speckles
				draw_line(Vector2(fx + 18.0, r.position.y + 12.0), Vector2(fx + 38.0, r.position.y + 24.0), Color(0.07, 0.07, 0.09, 0.75), 1.4)
				draw_rect(Rect2(fx + 74.0, r.position.y + 16.0, 4.0, 3.0), Color(0.24, 0.23, 0.22, 0.65))
				draw_rect(Rect2(fx + 92.0, r.position.y + 42.0, 5.0, 3.0), Color(0.20, 0.19, 0.19, 0.60))
				# Streetlamp with warm radial light pool every 480 px
				if rx % 480 == 0:
					draw_line(Vector2(fx + 20.0, r.position.y), Vector2(fx + 20.0, r.position.y - 165.0), Color(0.20, 0.21, 0.24), 4.0)
					draw_line(Vector2(fx + 20.0, r.position.y - 165.0), Vector2(fx + 46.0, r.position.y - 160.0), Color(0.22, 0.23, 0.26), 3.0)
					var glow_a := 0.22 if night_factor > 0.35 else 0.09
					draw_circle(Vector2(fx + 46.0, r.position.y - 157.0), 6.0, Color(1.0, 0.86, 0.54, 0.92))
					draw_circle(Vector2(fx + 46.0, r.position.y - 157.0), 32.0, Color(1.0, 0.78, 0.38, glow_a))
					# Soft downward streetlamp light cone onto road
					var cone := PackedVector2Array([
						Vector2(fx + 38.0, r.position.y - 155.0),
						Vector2(fx + 54.0, r.position.y - 155.0),
						Vector2(fx + 108.0, r.position.y + 6.0),
						Vector2(fx - 16.0, r.position.y + 6.0),
					])
					draw_colored_polygon(cone, Color(1.0, 0.80, 0.42, glow_a * 0.55))
				# Abandoned rusted car silhouette every 720 px
				if rx % 720 == 240:
					var car_col := Color(0.18, 0.14, 0.13, 0.82)
					var car_body := PackedVector2Array([
						Vector2(fx, r.position.y - 10.0), Vector2(fx + 14.0, r.position.y - 26.0),
						Vector2(fx + 32.0, r.position.y - 42.0), Vector2(fx + 76.0, r.position.y - 42.0),
						Vector2(fx + 94.0, r.position.y - 24.0), Vector2(fx + 114.0, r.position.y - 18.0),
						Vector2(fx + 114.0, r.position.y - 6.0), Vector2(fx, r.position.y - 6.0),
					])
					draw_colored_polygon(car_body, car_col)
					draw_circle(Vector2(fx + 24.0, r.position.y - 6.0), 10.0, Color(0.08, 0.08, 0.09))
					draw_circle(Vector2(fx + 88.0, r.position.y - 6.0), 10.0, Color(0.08, 0.08, 0.09))
		else:
			draw_rect(r, Color(0.24, 0.22, 0.21))
			draw_rect(r, Color(0.42, 0.36, 0.32), false, 2.0)

	# Raider Holding Pen bars & Gear Stash
	var pen_r: Rect2 = level_data["raider_pen_rect"]
	if pen_r.position.x + pen_r.size.x >= view_min_x and pen_r.position.x <= view_max_x:
		draw_rect(pen_r, Color(0.14, 0.10, 0.10, 0.45))
		if GameState.captured_in_pen:
			var gx := LevelData.RAIDER_PEN_GATE_X
			draw_line(Vector2(gx, 420), Vector2(gx, 580), Color(0.86, 0.32, 0.24), 6.0)
	if not GameState.raider_stash_items.is_empty():
		var sp := LevelData.RAIDER_STASH_POS
		if sp.x >= view_min_x and sp.x <= view_max_x:
			draw_rect(Rect2(sp.x - 18, sp.y - 26, 36, 26), Color(0.92, 0.68, 0.22))
			draw_rect(Rect2(sp.x - 18, sp.y - 26, 36, 26), Color(1, 1, 1, 0.9), false, 2.0)

	# One-way platforms (culled)
	for ow in level_data["one_ways"]:
		var r: Rect2 = ow
		if r.position.x + r.size.x < view_min_x or r.position.x > view_max_x:
			continue
		draw_rect(r, Color(0.34, 0.26, 0.22))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 4.0), Color(0.76, 0.52, 0.28))

	# Ladders (culled)
	for lad in level_data["ladders"]:
		var r: Rect2 = lad
		if r.position.x + r.size.x < view_min_x or r.position.x > view_max_x:
			continue
		draw_line(Vector2(r.position.x + 6, r.position.y), Vector2(r.position.x + 6, r.position.y + r.size.y), Color(0.62, 0.56, 0.46), 4.0)
		draw_line(Vector2(r.position.x + r.size.x - 6, r.position.y), Vector2(r.position.x + r.size.x - 6, r.position.y + r.size.y), Color(0.62, 0.56, 0.46), 4.0)
		var ry := r.position.y + 12.0
		while ry < r.position.y + r.size.y - 6.0:
			draw_line(Vector2(r.position.x + 6, ry), Vector2(r.position.x + r.size.x - 6, ry), Color(0.74, 0.66, 0.52), 3.0)
			ry += 22.0

	# Safehouse Checkpoints
	var sh_y := float(level_data["ground_y"])
	for sh in level_data["safehouses"]:
		var sh_x := float(sh["x"])
		if sh_x + 80.0 < view_min_x or sh_x - 80.0 > view_max_x:
			continue
		draw_rect(Rect2(sh_x - 54, sh_y - 120, 108, 120), Color(0.18, 0.24, 0.22))
		draw_rect(Rect2(sh_x - 54, sh_y - 120, 108, 120), Color(0.32, 0.82, 0.58), false, 3.0)
		draw_rect(Rect2(sh_x - 24, sh_y - 76, 48, 76), Color(0.10, 0.14, 0.13))
		draw_circle(Vector2(sh_x, sh_y - 102), 8.0, Color(0.28, 0.92, 0.58))

	# Evac Helipad & Extraction Chopper at far end of continuous map
	var ex := float(level_data["evac_x"])
	if ex + 200.0 >= view_min_x and ex - 200.0 <= view_max_x:
		draw_rect(Rect2(ex - 95, sh_y - 10, 190, 10), Color(0.88, 0.68, 0.22))
		# Stylized extraction helicopter fuselage & spinning rotor
		draw_rect(Rect2(ex - 65, sh_y - 86, 130, 44), Color(0.22, 0.30, 0.28))
		draw_rect(Rect2(ex + 25, sh_y - 80, 34, 24), Color(0.46, 0.82, 0.92, 0.85))
		draw_line(Vector2(ex - 110, sh_y - 98), Vector2(ex + 110, sh_y - 98), Color(0.82, 0.84, 0.88), 4.0)
		draw_circle(Vector2(ex, sh_y - 112), 10.0, Color(0.28, 0.96, 0.58))

	# Loot crates (culled)
	for c in crates:
		var cp: Vector2 = c["pos"]
		if cp.x < view_min_x or cp.x > view_max_x:
			continue
		var opened := bool(c["opened"])
		var col := Color(0.26, 0.26, 0.26) if opened else Color(0.72, 0.46, 0.18)
		if str(c["kind"]) == "medkit" and not opened:
			col = Color(0.84, 0.28, 0.28)
		elif str(c["kind"]).begins_with("weapon_") and not opened:
			col = Color(0.28, 0.62, 0.82)
		draw_rect(Rect2(cp.x - 16, cp.y - 26, 32, 26), col)
		draw_rect(Rect2(cp.x - 16, cp.y - 26, 32, 26), Color(0.95, 0.92, 0.84, 0.75), false, 1.8)

	var scene_npc: LivingNpc = inworld_scene.get("npc", null) if not inworld_scene.is_empty() else null
	# Living 21+ NPCs (culled, with jiggle!)
	for npc in living_npcs:
		if npc == scene_npc:
			continue
		if npc.state == "DEFEATED" or npc.pos.x < view_min_x or npc.pos.x > view_max_x:
			continue
		var w := "pistol" if npc.state == "HOSTILE_COMBAT" else ""
		BodyDrawer.draw_platformer_body(self, npc.pos, npc.facing, npc.profile, npc.anim_state, npc.anim_time, w, 0.0, 0.0, false, 1.0, 1.0, 0.0, npc.jiggle)
		var tag_col := Color(0.92, 0.34, 0.30) if npc.state == "HOSTILE_COMBAT" else Color(0.36, 0.86, 0.72)
		draw_circle(Vector2(npc.pos.x, npc.pos.y - 92.0 * npc.profile.height_scale()), 5.5, tag_col)

	# Undead enemies (culled, with lunge/stagger)
	for u in undead_list:
		if u.state == "DEAD" or u.pos.x < view_min_x or u.pos.x > view_max_x:
			continue
		var u_anim := "lunge" if u.lunge_timer > 0.0 else "walk"
		BodyDrawer.draw_undead(self, u.pos, u.facing, u.kind, u_anim, u.anim_time, u.flash_timer)
		if u.hp < u.max_hp:
			var bw := 28.0
			draw_rect(Rect2(u.pos.x - bw * 0.5, u.pos.y - 78.0, bw, 4.0), Color(0.10, 0.08, 0.08, 0.85))
			draw_rect(Rect2(u.pos.x - bw * 0.5, u.pos.y - 78.0, bw * clampf(u.hp / u.max_hp, 0.0, 1.0), 4.0), Color(0.86, 0.24, 0.22))

	if not inworld_scene.is_empty() and scene_npc != null:
		# Render consensual / CNC animated scene RIGHT IN THE GAME WORLD at actual world position!
		var anchor: Vector2 = inworld_scene.get("anchor", player.pos)
		inworld_scene["contact_pt"] = BodyDrawer.draw_inworld_scene(
			self,
			anchor,
			GameState.player_profile,
			scene_npc.profile,
			str(inworld_scene.get("giver_role", "player")),
			str(inworld_scene.get("position_id", "missionary")),
			float(inworld_scene.get("phase", 0.0)),
			float(inworld_scene.get("depth", 0.75)),
			float(inworld_scene.get("arousal", 0.25)),
			bool(inworld_scene.get("is_climax", false)),
			int(inworld_scene.get("undress_stage", 3)),
			inworld_scene.get("p_jiggle", player.jiggle),
			inworld_scene.get("n_jiggle", scene_npc.jiggle),
			inworld_scene.get("fluid", null),
			bool(inworld_scene.get("is_cnc", false))
		)
	else:
		# Player (with squash & stretch, reload tilt, live jiggle, and in-world collapsed knockdown pose)
		BodyDrawer.draw_platformer_body(
			self,
			player.pos,
			player.facing,
			GameState.player_profile,
			player.anim_state,
			player.anim_time,
			GameState.active_weapon,
			player.recoil,
			player.muzzle_flash,
			player.grabbed_by != null,
			player.squash_x,
			player.squash_y,
			player.reload_progress(),
			player.jiggle,
			player.knockdown_pending
		)

	if player.grabbed_by != null:
		var bar_pos := Vector2(player.pos.x - 36, player.pos.y - 96)
		draw_rect(Rect2(bar_pos, Vector2(72, 10)), Color(0.10, 0.10, 0.12, 0.9))
		draw_rect(Rect2(bar_pos, Vector2(72 * clampf(player.grab_escape_progress, 0.0, 1.0), 10)), Color(0.96, 0.68, 0.20))

	for b in bullets:
		var p: Vector2 = b["pos"]
		var v: Vector2 = b["vel"].normalized() * 14.0
		var col := Color(1.0, 0.90, 0.42) if bool(b["from_player"]) else Color(1.0, 0.36, 0.32)
		draw_line(p - v, p, col, 3.2, true)

	for pt in particles:
		draw_circle(pt["pos"], float(pt["size"]), pt["color"])

	CharacterRig.outline_zoom_inv = 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Subtle atmospheric 2D lighting vignette
	var vig_a := 0.26 + night_factor * 0.14
	draw_rect(Rect2(0, 0, vp.x, 38.0), Color(0.02, 0.02, 0.04, vig_a * 0.65))
	draw_rect(Rect2(0, vp.y - 44.0, vp.x, 44.0), Color(0.02, 0.02, 0.04, vig_a * 0.80))
	draw_rect(Rect2(0, 0, 42.0, vp.y), Color(0.02, 0.02, 0.04, vig_a * 0.55))
	draw_rect(Rect2(vp.x - 42.0, 0, 42.0, vp.y), Color(0.02, 0.02, 0.04, vig_a * 0.55))
	if player.knockdown_pending:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.14, 0.02, 0.03, 0.28))

func _nearest_threat_dir(origin: Vector2, radius: float) -> float:
	for u in undead_list:
		if u.state != "DEAD" and absf(u.pos.x - origin.x) <= radius and absf(u.pos.y - origin.y) <= 130.0:
			return 1.0 if u.pos.x >= origin.x else -1.0
	for n in living_npcs:
		if n.state == "HOSTILE_COMBAT" and absf(n.pos.x - origin.x) <= radius:
			return 1.0 if n.pos.x >= origin.x else -1.0
	return 0.0

func _night_blend() -> float:
	var h := GameState.time_of_day
	if h >= 21.0 or h < 4.5:
		return 1.0
	if h >= 18.0 and h < 21.0:
		return (h - 18.0) / 3.0
	if h >= 4.5 and h < 7.5:
		return 1.0 - (h - 4.5) / 3.0
	return 0.0
