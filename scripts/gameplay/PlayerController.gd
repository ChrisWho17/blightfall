extends RefCounted
class_name PlayerController

const GRAVITY := 1480.0
const MAX_FALL_SPEED := 780.0
const MOVE_SPEED := 290.0
const CLIMB_SPEED := 190.0
const JUMP_VELOCITY := -565.0
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const HALF_W := 16.0
const HEIGHT := 70.0

var pos: Vector2 = Vector2(140.0, 510.0) # Foot center position
var vel: Vector2 = Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var on_ladder: bool = false
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var drop_through_timer: float = 0.0

# Combat & weapons
var fire_cooldown: float = 0.0
var reload_timer: float = 0.0
var reload_duration: float = 1.0
var is_reloading: bool = false
var recoil: float = 0.0
var muzzle_flash: float = 0.0
var invuln_timer: float = 0.0

# Grab escape state (undead grabs drain stamina; mashing escapes)
var grabbed_by: Variant = null
var grab_escape_progress: float = 0.0

# Knockdown state (triggers NON-SEXUAL Knockdown Prompt; NEVER triggers a sex scene)
var knockdown_pending: bool = false
var defeat_count: int = 0

# Smooth animation, squash & stretch, and allocation-free jiggle physics
var anim_state: String = "idle"
var anim_time: float = 0.0
var squash_x: float = 1.0
var squash_y: float = 1.0
var _stride_phase: float = 0.0
var _was_on_ground: bool = false
var jiggle: JiggleBody = JiggleBody.new()

func reset_at(spawn_pos: Vector2) -> void:
	pos = spawn_pos
	vel = Vector2.ZERO
	facing = 1.0
	on_ground = false
	_was_on_ground = false
	on_ladder = false
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	drop_through_timer = 0.0
	fire_cooldown = 0.0
	reload_timer = 0.0
	is_reloading = false
	recoil = 0.0
	muzzle_flash = 0.0
	invuln_timer = 0.65
	grabbed_by = null
	grab_escape_progress = 0.0
	knockdown_pending = false
	squash_x = 1.0
	squash_y = 1.0
	jiggle.reset()

func get_rect() -> Rect2:
	return Rect2(pos.x - HALF_W, pos.y - HEIGHT, HALF_W * 2.0, HEIGHT)

func reload_progress() -> float:
	if not is_reloading or reload_duration <= 0.0:
		return 0.0
	return clampf(1.0 - (reload_timer / reload_duration), 0.0, 1.0)

func step(dt: float, input_state: Dictionary, solids: Array, one_ways: Array, ladders: Array, world_width: float) -> Dictionary:
	var events := {"jumped": false, "shots": [], "reloaded": false, "escaped_grab": false, "knockdown": false}
	anim_time += dt
	fire_cooldown = maxf(0.0, fire_cooldown - dt)
	recoil = maxf(0.0, recoil - dt * 5.5)
	muzzle_flash = maxf(0.0, muzzle_flash - dt * 14.0)
	invuln_timer = maxf(0.0, invuln_timer - dt)
	drop_through_timer = maxf(0.0, drop_through_timer - dt)

	# Smoothly relax squash & stretch back to (1, 1)
	squash_x = lerpf(squash_x, 1.0, minf(1.0, dt * 12.0))
	squash_y = lerpf(squash_y, 1.0, minf(1.0, dt * 12.0))
	jiggle.step(dt, GameState.player_profile)

	if knockdown_pending:
		return events

	# Reload progress
	if is_reloading:
		reload_timer -= dt
		if reload_timer <= 0.0:
			_finish_reload()
			events["reloaded"] = true

	# Grabbed state: stamina drains, mashing jump/shoot/left/right escapes
	if grabbed_by != null:
		GameState.stamina = maxf(0.0, GameState.stamina - 16.0 * dt)
		anim_state = "idle"
		if bool(input_state.get("mash_pressed", false)):
			grab_escape_progress += 0.36
			GameState.stamina = maxf(0.0, GameState.stamina - 3.0)
			jiggle.impulse(18.0, -facing * 12.0, GameState.player_profile)
		if grab_escape_progress >= 1.0:
			events["escaped_grab"] = true
			if is_instance_valid(grabbed_by) or typeof(grabbed_by) == TYPE_OBJECT:
				if grabbed_by.has_method("on_shoved_off"):
					grabbed_by.on_shoved_off(facing)
			grabbed_by = null
			grab_escape_progress = 0.0
			invuln_timer = 0.85
			squash_x = 1.15
			squash_y = 0.88
		return events

	# Stamina regeneration (respects Injured debuff cap; NO hunger or thirst)
	var eff_max_stam := GameState.get_effective_max_stamina()
	GameState.stamina = minf(eff_max_stam, GameState.stamina + 14.0 * dt)

	var move_x := float(input_state.get("move_x", 0.0))
	var move_y := float(input_state.get("move_y", 0.0))
	var jump_pressed := bool(input_state.get("jump_pressed", false))
	var jump_held := bool(input_state.get("jump_held", false))
	var shoot_held := bool(input_state.get("shoot_held", false))
	var reload_pressed := bool(input_state.get("reload_pressed", false))

	if absf(move_x) > 0.05:
		facing = 1.0 if move_x > 0.0 else -1.0

	# Ladder check
	var touching_ladder := _find_ladder(ladders)
	if touching_ladder != Rect2():
		if absf(move_y) > 0.15:
			on_ladder = true
			vel.y = 0.0
	else:
		on_ladder = false

	var eff_speed := MOVE_SPEED * GameState.get_move_speed_mult()
	if on_ladder:
		vel.x = move_x * (eff_speed * 0.65)
		vel.y = move_y * CLIMB_SPEED
		if jump_pressed:
			on_ladder = false
			vel.y = JUMP_VELOCITY * 0.88
			squash_x = 0.84
			squash_y = 1.20
			jiggle.impulse(-42.0, 0.0, GameState.player_profile)
			events["jumped"] = true
		anim_state = "climb"
	else:
		# Horizontal acceleration
		var target_vx := move_x * eff_speed
		var accel := 1850.0 if on_ground else 1180.0
		vel.x = move_toward(vel.x, target_vx, accel * dt)

		# Coyote time & jump buffering
		if on_ground:
			coyote_timer = COYOTE_TIME
		else:
			coyote_timer = maxf(0.0, coyote_timer - dt)

		if jump_pressed:
			if move_y > 0.5 and on_ground:
				drop_through_timer = 0.22
				on_ground = false
				pos.y += 3.0
			else:
				jump_buffer_timer = JUMP_BUFFER_TIME
		else:
			jump_buffer_timer = maxf(0.0, jump_buffer_timer - dt)

		if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
			vel.y = JUMP_VELOCITY
			on_ground = false
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			GameState.stamina = maxf(0.0, GameState.stamina - 4.0)
			squash_x = 0.82
			squash_y = 1.22
			jiggle.impulse(-58.0, -facing * 14.0, GameState.player_profile)
			events["jumped"] = true

		# Variable jump height cut when releasing jump early
		if not jump_held and vel.y < -180.0:
			vel.y *= 0.62

		# Gravity
		vel.y = minf(MAX_FALL_SPEED, vel.y + GRAVITY * dt)

		if not on_ground:
			anim_state = "jump"
		elif absf(vel.x) > 20.0:
			anim_state = "run"
			var prev_s := sin(_stride_phase)
			_stride_phase += dt * 13.0
			var cur_s := sin(_stride_phase)
			# Footstep impulse into jiggle springs on each stride contact
			if (prev_s < 0.0 and cur_s >= 0.0) or (prev_s > 0.0 and cur_s <= 0.0):
				jiggle.impulse(28.0, -facing * 10.0, GameState.player_profile)
		else:
			anim_state = "idle"

	# Move & collide X
	pos.x += vel.x * dt
	pos.x = clampf(pos.x, 20.0, world_width - 20.0)
	var r := get_rect()
	for s in solids:
		var sr: Rect2 = s
		if r.intersects(sr):
			if vel.x > 0.0:
				pos.x = sr.position.x - HALF_W
			elif vel.x < 0.0:
				pos.x = sr.position.x + sr.size.x + HALF_W
			vel.x = 0.0
			r = get_rect()

	# Move & collide Y
	var prev_bottom := pos.y
	var fall_vy := vel.y
	pos.y += vel.y * dt
	on_ground = false
	r = get_rect()
	for s in solids:
		var sr: Rect2 = s
		if r.intersects(sr):
			if vel.y >= 0.0:
				pos.y = sr.position.y
				vel.y = 0.0
				on_ground = true
			elif vel.y < 0.0:
				pos.y = sr.position.y + sr.size.y + HEIGHT
				vel.y = 0.0
			r = get_rect()

	# One-way platforms
	if not on_ladder and vel.y >= 0.0 and drop_through_timer <= 0.0:
		for ow in one_ways:
			var ow_r: Rect2 = ow
			var horiz_overlap: bool = (pos.x + HALF_W > ow_r.position.x + 2.0) and (pos.x - HALF_W < ow_r.position.x + ow_r.size.x - 2.0)
			if horiz_overlap and prev_bottom <= ow_r.position.y + 6.0 and pos.y >= ow_r.position.y:
				pos.y = ow_r.position.y
				vel.y = 0.0
				on_ground = true

	# Landing impact squash & jiggle impulse
	if on_ground and not _was_on_ground and fall_vy > 140.0:
		var impact := clampf(fall_vy / 620.0, 0.25, 1.0)
		squash_x = 1.0 + 0.22 * impact
		squash_y = 1.0 - 0.18 * impact
		jiggle.impulse(95.0 * impact, 0.0, GameState.player_profile)
	_was_on_ground = on_ground

	# Reload input
	if reload_pressed and not is_reloading:
		start_reload()

	# Shoot input
	if shoot_held and fire_cooldown <= 0.0 and not is_reloading:
		var shots := try_shoot()
		if not shots.is_empty():
			events["shots"] = shots

	GameState.player_pos = pos
	return events

func _find_ladder(ladders: Array) -> Rect2:
	var body_center := Vector2(pos.x, pos.y - HEIGHT * 0.5)
	for lad in ladders:
		var lr: Rect2 = lad
		if lr.has_point(body_center) or lr.has_point(Vector2(pos.x, pos.y - 6.0)):
			return lr
	return Rect2()

func start_reload() -> bool:
	var wid := GameState.active_weapon
	var st := WeaponData.get_stats(wid, int(GameState.weapon_upgrades.get(wid, 0)))
	var mag_max := int(st["mag_size"])
	var cur_mag := int(GameState.mag_ammo.get(wid, 0))
	var ammo_type := str(st["ammo_type"])
	var reserve := int(GameState.reserve_ammo.get(ammo_type, 0))
	if cur_mag >= mag_max or reserve <= 0:
		return false
	is_reloading = true
	reload_duration = float(st["reload_time"])
	reload_timer = reload_duration
	AudioSynth.play("reload")
	return true

func _finish_reload() -> void:
	is_reloading = false
	var wid := GameState.active_weapon
	var st := WeaponData.get_stats(wid, int(GameState.weapon_upgrades.get(wid, 0)))
	var mag_max := int(st["mag_size"])
	var cur_mag := int(GameState.mag_ammo.get(wid, 0))
	var ammo_type := str(st["ammo_type"])
	var reserve := int(GameState.reserve_ammo.get(ammo_type, 0))
	var needed := mini(mag_max - cur_mag, reserve)
	GameState.mag_ammo[wid] = cur_mag + needed
	GameState.reserve_ammo[ammo_type] = reserve - needed
	GameState.state_changed.emit()

func try_shoot() -> Array:
	var wid := GameState.active_weapon
	var st := WeaponData.get_stats(wid, int(GameState.weapon_upgrades.get(wid, 0)))
	var cur_mag := int(GameState.mag_ammo.get(wid, 0))
	if cur_mag <= 0:
		start_reload()
		return []
	GameState.mag_ammo[wid] = cur_mag - 1
	fire_cooldown = float(st["fire_rate"])
	var kick := float(st["recoil_kick"])
	recoil = minf(1.0, kick / 10.0)
	muzzle_flash = 1.0
	squash_x = 0.94
	squash_y = 1.04
	jiggle.impulse(10.0, -facing * kick * 3.8, GameState.player_profile)
	AudioSynth.play(wid)
	AudioSynth.vibrate(18 if wid != "shotgun" else 35)

	var muzzle := Vector2(pos.x + facing * 28.0, pos.y - 46.0 * GameState.player_profile.height_scale())
	var pellets := int(st["pellets"])
	var spread_rad := deg_to_rad(float(st["spread_deg"]))
	var speed := float(st["bullet_speed"])
	var dmg := float(st["damage"])
	var shots: Array = []
	for i in pellets:
		var ang := (0.0 if facing >= 0.0 else PI) + randf_range(-spread_rad, spread_rad)
		shots.append({
			"pos": muzzle,
			"vel": Vector2(cos(ang), sin(ang)) * speed,
			"damage": dmg,
			"from_player": true,
			"life": 0.9,
		})
	GameState.state_changed.emit()
	return shots

func take_damage(amount: float) -> bool:
	if invuln_timer > 0.0 or knockdown_pending:
		return false
	GameState.hp = maxf(0.0, GameState.hp - amount)
	invuln_timer = 0.45
	squash_x = 1.18
	squash_y = 0.85
	jiggle.impulse(48.0, -facing * 45.0, GameState.player_profile)
	AudioSynth.play("hit")
	AudioSynth.vibrate(40)
	GameState.state_changed.emit()
	if GameState.hp <= 0.0:
		# Freezes for NON-SEXUAL Knockdown Prompt (Restart vs Accept Consequences). NEVER triggers a sex scene.
		grabbed_by = null
		grab_escape_progress = 0.0
		knockdown_pending = true
		defeat_count += 1
		return true
	return false
