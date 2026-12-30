extends Node2D
class_name WorldLevel

signal seducer_proposition(npc: LivingNpc)
signal auto_accept_scene(npc: LivingNpc)
signal safehouse_reached
signal player_defeated_notice(msg: String)
signal banner_notice(msg: String)

var level_data: Dictionary = {}
var player: PlayerController = PlayerController.new()
var undead_list: Array[UndeadEnemy] = []
var living_npcs: Array[LivingNpc] = []
var crates: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var particles: Array[Dictionary] = [] # Ash dissolve & sparks

var camera_pos: Vector2 = Vector2.ZERO
var camera_shake: float = 0.0
var simulation_paused: bool = false
var night_wave_timer: float = 12.0
var day_time_rate: float = 0.16 # in-game hours per real second (~2.5 min per day)

# Merged input state from TouchControls + Keyboard
var touch_input: Dictionary = {
	"left": false, "right": false, "up": false, "down": false,
	"jump": false, "shoot": false, "reload": false, "interact": false,
}
var _prev_jump: bool = false
var _prev_reload: bool = false
var _prev_interact: bool = false
var _prev_mash: bool = false

func load_level(idx: int) -> void:
	level_data = LevelData.get_level(idx)
	GameState.level_index = idx
	player.reset_at(level_data["spawn"])
	undead_list.clear()
	living_npcs.clear()
	crates.clear()
	bullets.clear()
	particles.clear()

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

	camera_pos = player.pos - Vector2(640, 360)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if simulation_paused or level_data.is_empty():
		return
	step_world(delta)
	queue_redraw()

func step_world(dt: float, override_input: Dictionary = {}) -> void:
	# Day/night progression
	GameState.advance_time(day_time_rate * dt)
	var is_night := GameState.is_night()

	# Night wave spawning
	if is_night:
		night_wave_timer -= dt
		if night_wave_timer <= 0.0 and undead_list.size() < 16:
			night_wave_timer = 11.0
			var side := 1.0 if randf() < 0.65 else -1.0
			var sx := clampf(player.pos.x + side * 580.0, 100.0, float(level_data["width"]) - 120.0)
			var roll := randf()
			var kind := "runner" if roll < 0.45 else ("brute" if roll < 0.65 else "shambler")
			undead_list.append(UndeadEnemy.new(kind, Vector2(sx, float(level_data["ground_y"]) - 40.0)))
			banner_notice.emit("Night horde closing in!")

	# Gather input
	var inp := override_input if not override_input.is_empty() else _read_input()

	# Interact with loot crates or safehouse
	if bool(inp.get("interact_pressed", false)):
		_try_interact()

	# Step player
	var solids: Array = level_data["solids"]
	var one_ways: Array = level_data["one_ways"]
	var ladders: Array = level_data["ladders"]
	var pev := player.step(dt, inp, solids, one_ways, ladders, float(level_data["width"]))
	if bool(pev["jumped"]):
		AudioSynth.play("jump")
	for shot in pev["shots"]:
		bullets.append(shot)
		camera_shake = maxf(camera_shake, 4.5)

	# Check player defeat respawn
	if player.defeated_knockdown_timer > 0.0 and GameState.hp <= 0.0:
		# Respawn at level start with 75% HP after knockdown finishes
		GameState.hp = GameState.max_hp * 0.75
		GameState.stamina = GameState.max_stamina
		player.reset_at(level_data["spawn"])
		player_defeated_notice.emit("Knocked down! Lost 5 scrap and fell back to the sector entrance.")

	# Step undead
	for u in undead_list:
		if u.state == "DEAD":
			continue
		u.step(dt, player, solids, one_ways, is_night)

	# Step living NPCs
	for npc in living_npcs:
		if npc.state == "DEFEATED":
			continue
		var nev := npc.step(dt, player, solids)
		for shot in nev["shots"]:
			bullets.append(shot)
		if bool(nev["trigger_proposition"]):
			if Settings.auto_accept_seducers:
				auto_accept_scene.emit(npc)
			else:
				seducer_proposition.emit(npc)

	# Step bullets
	_step_bullets(dt, solids)

	# Step ash/spark particles
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["pos"] += p["vel"] * dt
		p["vel"].y += 180.0 * dt
		p["life"] -= dt
		if p["life"] <= 0.0:
			particles.remove_at(i)

	# Safehouse proximity auto-prompt check
	if absf(player.pos.x - float(level_data["safehouse_x"])) < 55.0 and bool(inp.get("interact_pressed", false)):
		safehouse_reached.emit()

	# Smooth camera follow
	var vp := get_viewport_rect().size
	if vp.x <= 0.0:
		vp = Vector2(1280, 720)
	var target_x := clampf(player.pos.x + player.facing * 90.0 - vp.x * 0.5, 0.0, maxf(0.0, float(level_data["width"]) - vp.x))
	var target_y := clampf(player.pos.y - vp.y * 0.62, -120.0, maxf(0.0, float(level_data["ground_y"]) + 160.0 - vp.y))
	camera_pos = camera_pos.lerp(Vector2(target_x, target_y), minf(1.0, dt * 8.0))
	camera_shake = maxf(0.0, camera_shake - dt * 18.0)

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
				if s.has_point(b["pos"]):
					_spawn_particles(b["pos"], Color(0.95, 0.80, 0.45), 4)
					hit = true
					break
		if not hit and bool(b["from_player"]):
			# Check undead hits
			for u in undead_list:
				if u.state != "DEAD" and u.get_rect().has_point(b["pos"]):
					var died := u.take_damage(float(b["damage"]), signf(b["vel"].x))
					AudioSynth.play("hit")
					_spawn_particles(b["pos"], Color(0.62, 0.66, 0.60), 6)
					if died:
						GameState.undead_kills += 1
						GameState.scrap += 3 if u.kind == "brute" else 1
						_spawn_particles(u.pos - Vector2(0, 36), Color(0.55, 0.58, 0.56), 18) # Stylized ash dissolve
						if player.grabbed_by == u:
							player.grabbed_by = null
					hit = true
					break
			# Check hostile living raider hits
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
	if absf(player.pos.x - float(level_data["safehouse_x"])) < 85.0:
		safehouse_reached.emit()
		return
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

# Advance nearby undead closer during a consensual scene so the trade-off is real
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

	# Sky gradient based on time of day
	var night_factor := _night_blend()
	var sky_top: Color = level_data["sky_day_top"].lerp(level_data["sky_night_top"], night_factor)
	var sky_bot: Color = level_data["sky_day_bot"].lerp(level_data["sky_night_bot"], night_factor)
	for band in 8:
		var t := float(band) / 8.0
		var col := sky_top.lerp(sky_bot, t)
		draw_rect(Rect2(0, t * vp.y, vp.x, vp.y / 8.0 + 2.0), col)

	# Sun or Moon
	var orb_x := vp.x * 0.78
	var orb_y := vp.y * 0.18
	if night_factor > 0.5:
		draw_circle(Vector2(orb_x, orb_y), 30.0, Color(0.88, 0.90, 0.96, 0.85))
	else:
		draw_circle(Vector2(orb_x, orb_y), 36.0, Color(0.98, 0.72, 0.36, 0.82))

	# Parallax ruined skyline silhouettes
	var is_hosp := str(level_data.get("theme", "city")) == "hospital"
	var far_col := Color(0.10, 0.11, 0.14, 0.85).lerp(Color(0.05, 0.06, 0.09, 0.92), night_factor)
	for i in 18:
		var bx := fposmod(float(i) * 190.0 - cam.x * 0.25, vp.x + 260.0) - 130.0
		var bh := 140.0 + float((i * 73) % 150)
		draw_rect(Rect2(bx, vp.y - bh - 120.0, 110.0, bh + 120.0), far_col)
		# Lit amber/teal windows
		var w_col := Color(0.40, 0.82, 0.76, 0.35) if is_hosp else Color(0.95, 0.68, 0.28, 0.35)
		if i % 3 == 0:
			draw_rect(Rect2(bx + 22.0, vp.y - bh - 90.0, 14.0, 18.0), w_col)
			draw_rect(Rect2(bx + 54.0, vp.y - bh - 62.0, 14.0, 18.0), w_col)

	# World-space transform
	draw_set_transform(-cam, 0.0, Vector2.ONE)

	# Solid ground & cover blocks
	for s in level_data["solids"]:
		var r: Rect2 = s
		if r.position.x < 0.0 and r.size.x <= 100.0:
			continue
		if r.position.x >= float(level_data["width"]):
			continue
		if r.size.y > 150.0 and r.size.x > 500.0:
			# Road / asphalt
			draw_rect(r, Color(0.16, 0.16, 0.18))
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 12.0), Color(0.28, 0.26, 0.24))
			# Road dashes
			for rx in range(0, int(level_data["width"]), 110):
				draw_rect(Rect2(float(rx), r.position.y + 28.0, 52.0, 6.0), Color(0.68, 0.56, 0.24, 0.55))
		else:
			draw_rect(r, Color(0.24, 0.22, 0.21))
			draw_rect(r, Color(0.42, 0.36, 0.32), false, 2.0)

	# One-way platforms
	for ow in level_data["one_ways"]:
		var r: Rect2 = ow
		draw_rect(r, Color(0.34, 0.26, 0.22))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 4.0), Color(0.76, 0.52, 0.28))

	# Ladders
	for lad in level_data["ladders"]:
		var r: Rect2 = lad
		draw_line(Vector2(r.position.x + 6, r.position.y), Vector2(r.position.x + 6, r.position.y + r.size.y), Color(0.62, 0.56, 0.46), 4.0)
		draw_line(Vector2(r.position.x + r.size.x - 6, r.position.y), Vector2(r.position.x + r.size.x - 6, r.position.y + r.size.y), Color(0.62, 0.56, 0.46), 4.0)
		var ry := r.position.y + 12.0
		while ry < r.position.y + r.size.y - 6.0:
			draw_line(Vector2(r.position.x + 6, ry), Vector2(r.position.x + r.size.x - 6, ry), Color(0.74, 0.66, 0.52), 3.0)
			ry += 22.0

	# Safehouse Exit Bunker
	var sh_x := float(level_data["safehouse_x"])
	var sh_y := float(level_data["ground_y"])
	draw_rect(Rect2(sh_x - 54, sh_y - 120, 108, 120), Color(0.18, 0.24, 0.22))
	draw_rect(Rect2(sh_x - 54, sh_y - 120, 108, 120), Color(0.32, 0.82, 0.58), false, 3.0)
	draw_rect(Rect2(sh_x - 24, sh_y - 76, 48, 76), Color(0.10, 0.14, 0.13))
	draw_circle(Vector2(sh_x, sh_y - 102), 8.0, Color(0.28, 0.92, 0.58))

	# Loot crates
	for c in crates:
		var cp: Vector2 = c["pos"]
		var opened := bool(c["opened"])
		var col := Color(0.26, 0.26, 0.26) if opened else Color(0.72, 0.46, 0.18)
		if str(c["kind"]) == "medkit" and not opened:
			col = Color(0.84, 0.28, 0.28)
		elif str(c["kind"]).begins_with("weapon_") and not opened:
			col = Color(0.28, 0.62, 0.82)
		draw_rect(Rect2(cp.x - 16, cp.y - 26, 32, 26), col)
		draw_rect(Rect2(cp.x - 16, cp.y - 26, 32, 26), Color(0.95, 0.92, 0.84, 0.75), false, 1.8)

	# Living 21+ NPCs
	for npc in living_npcs:
		if npc.state == "DEFEATED":
			continue
		var w := "pistol" if npc.state == "HOSTILE_COMBAT" else ""
		BodyDrawer.draw_platformer_body(self, npc.pos, npc.facing, npc.profile, "idle", npc.anim_time, w)
		# Floating living indicator
		var tag_col := Color(0.92, 0.34, 0.30) if npc.state == "HOSTILE_COMBAT" else Color(0.36, 0.86, 0.72)
		draw_circle(Vector2(npc.pos.x, npc.pos.y - 92.0 * npc.profile.height_scale()), 5.5, tag_col)

	# Undead enemies
	for u in undead_list:
		if u.state == "DEAD":
			continue
		BodyDrawer.draw_undead(self, u.pos, u.facing, u.kind, u.anim_time, u.hp / u.max_hp, u.flash_timer)

	# Player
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
		player.grabbed_by != null
	)

	# Grab escape bar above player
	if player.grabbed_by != null:
		var bar_pos := Vector2(player.pos.x - 36, player.pos.y - 96)
		draw_rect(Rect2(bar_pos, Vector2(72, 10)), Color(0.10, 0.10, 0.12, 0.9))
		draw_rect(Rect2(bar_pos, Vector2(72 * clampf(player.grab_escape_progress, 0.0, 1.0), 10)), Color(0.96, 0.68, 0.20))

	# Bullets
	for b in bullets:
		var p: Vector2 = b["pos"]
		var v: Vector2 = b["vel"].normalized() * 14.0
		var col := Color(1.0, 0.90, 0.42) if bool(b["from_player"]) else Color(1.0, 0.36, 0.32)
		draw_line(p - v, p, col, 3.2, true)

	# Ash & spark particles
	for pt in particles:
		draw_circle(pt["pos"], float(pt["size"]), pt["color"])

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _night_blend() -> float:
	var h := GameState.time_of_day
	if h >= 21.0 or h < 4.5:
		return 1.0
	if h >= 18.0 and h < 21.0:
		return (h - 18.0) / 3.0
	if h >= 4.5 and h < 7.5:
		return 1.0 - (h - 4.5) / 3.0
	return 0.0
