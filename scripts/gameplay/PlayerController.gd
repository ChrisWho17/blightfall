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
var is_reloading: bool = false
var recoil: float = 0.0
var muzzle_flash: float = 0.0
var invuln_timer: float = 0.0

# Grab escape state (undead grabs drain stamina; mashing escapes)
var grabbed_by: Variant = null
var grab_escape_progress: float = 0.0

# Defeat / knockdown state (NEVER triggers a sexual scene)
var defeated_knockdown_timer: float = 0.0
var defeat_count: int = 0

var anim_state: String = "idle"
var anim_time: float = 0.0

func reset_at(spawn_pos: Vector2) -> void:
	pos = spawn_pos
	vel = Vector2.ZERO
	facing = 1.0
	on_ground = false
	on_ladder = false
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	drop_through_timer = 0.0
	fire_cooldown = 0.0
	reload_timer = 0.0
	is_reloading = false
	recoil = 0.0
	muzzle_flash = 0.0
	invuln_timer = 0.6
	grabbed_by = null
	grab_escape_progress = 0.0
	defeated_knockdown_timer = 0.0

func get_rect() -> Rect2:
	return Rect2(pos.x - HALF_W, pos.y - HEIGHT, HALF_W * 2.0, HEIGHT)

func step(dt: float, input_state: Dictionary, solids: Array, one_ways: Array, ladders: Array, world_width: float) -> Dictionary:
	var events := {"jumped": false, "shots": [], "reloaded": false, "escaped_grab": false, "defeated": false}
	anim_time += dt
	fire_cooldown = maxf(0.0, fire_cooldown - dt)
	recoil = maxf(0.0, recoil - dt * 5.0)
	muzzle_flash = maxf(0.0, muzzle_flash - dt * 14.0)
	invuln_timer = maxf(0.0, invuln_timer - dt)
	drop_through_timer = maxf(0.0, drop_through_timer - dt)

	if defeated_knockdown_timer > 0.0:
		defeated_knockdown_timer = maxf(0.0, defeated_knockdown_timer - dt)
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
		if grab_escape_progress >= 1.0:
			events["escaped_grab"] = true
			if is_instance_valid(grabbed_by) or typeof(grabbed_by) == TYPE_OBJECT:
				if grabbed_by.has_method("on_shoved_off"):
					grabbed_by.on_shoved_off(facing)
			grabbed_by = null
			grab_escape_progress = 0.0
			invuln_timer = 0.85
		return events

	# Stamina regeneration (no hunger or thirst)
	GameState.stamina = minf(GameState.max_stamina, GameState.stamina + 14.0 * dt)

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

	if on_ladder:
		vel.x = move_x * (MOVE_SPEED * 0.65)
		vel.y = move_y * CLIMB_SPEED
		if jump_pressed:
			on_ladder = false
			vel.y = JUMP_VELOCITY * 0.88
			events["jumped"] = true
		anim_state = "climb"
	else:
		# Horizontal acceleration
		var target_vx := move_x * MOVE_SPEED
		var accel := 1800.0 if on_ground else 1150.0
		vel.x = move_toward(vel.x, target_vx, accel * dt)

		# Coyote time & jump buffering
		if on_ground:
			coyote_timer = COYOTE_TIME
		else:
			coyote_timer = maxf(0.0, coyote_timer - dt)

		if jump_pressed:
			if move_y > 0.5 and on_ground:
				# Drop through one-way platform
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
		else:
			anim_state = "idle"

	# Move & collide X
	pos.x += vel.x * dt
	pos.x = clampf(pos.x, 20.0, world_width - 20.0)
	var r := get_rect()
	for s in solids:
		if r.intersects(s):
			if vel.x > 0.0:
				pos.x = s.position.x - HALF_W
			elif vel.x < 0.0:
				pos.x = s.position.x + s.size.x + HALF_W
			vel.x = 0.0
			r = get_rect()

	# Move & collide Y
	var prev_bottom := pos.y
	pos.y += vel.y * dt
	on_ground = false
	r = get_rect()
	for s in solids:
		if r.intersects(s):
			if vel.y >= 0.0:
				pos.y = s.position.y
				vel.y = 0.0
				on_ground = true
			elif vel.y < 0.0:
				pos.y = s.position.y + s.size.y + HEIGHT
				vel.y = 0.0
			r = get_rect()

	# One-way platforms (collide only when falling from above and not dropping through)
	if not on_ladder and vel.y >= 0.0 and drop_through_timer <= 0.0:
		for ow in one_ways:
			var ow_r: Rect2 = ow
			var horiz_overlap: bool = (pos.x + HALF_W > ow_r.position.x + 2.0) and (pos.x - HALF_W < ow_r.position.x + ow_r.size.x - 2.0)
			if horiz_overlap and prev_bottom <= ow_r.position.y + 6.0 and pos.y >= ow_r.position.y:
				pos.y = ow_r.position.y
				vel.y = 0.0
				on_ground = true

	# Reload input
	if reload_pressed and not is_reloading:
		start_reload()

	# Shoot input
	if shoot_held and fire_cooldown <= 0.0 and not is_reloading:
		var shots := try_shoot()
		if not shots.is_empty():
			events["shots"] = shots

	return events

func _find_ladder(ladders: Array) -> Rect2:
	var body_center := Vector2(pos.x, pos.y - HEIGHT * 0.5)
	for lad in ladders:
		if lad.has_point(body_center) or lad.has_point(Vector2(pos.x, pos.y - 6.0)):
			return lad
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
	reload_timer = float(st["reload_time"])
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
	recoil = minf(1.0, float(st["recoil_kick"]) / 10.0)
	muzzle_flash = 1.0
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
	if invuln_timer > 0.0 or defeated_knockdown_timer > 0.0:
		return false
	GameState.hp = maxf(0.0, GameState.hp - amount)
	invuln_timer = 0.45
	AudioSynth.play("hit")
	AudioSynth.vibrate(40)
	GameState.state_changed.emit()
	if GameState.hp <= 0.0:
		# Defeat: knockdown, small scrap loss, checkpoint respawn. NEVER triggers any sexual scene.
		grabbed_by = null
		grab_escape_progress = 0.0
		defeated_knockdown_timer = 0.9
		defeat_count += 1
		GameState.scrap = maxi(0, GameState.scrap - 5)
		return true
	return false
