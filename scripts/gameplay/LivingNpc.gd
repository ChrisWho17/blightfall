extends RefCounted
class_name LivingNpc

# Living 21+ survivor or raider-seducer NPC.
var profile: BodyProfile
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: float = -1.0
var hp: float = 90.0
var max_hp: float = 90.0
var half_w: float = 16.0
var height: float = 70.0

# States: IDLE, APPROACH, PROMPTED, BACKED_OFF, HOSTILE_COMBAT, DEFEATED
var state: String = "IDLE"
var anim_time: float = 0.0
var anim_state: String = "idle"
var shoot_cd: float = 0.0
var flash_timer: float = 0.0
var scene_cooldown: float = 0.0
var jiggle: JiggleBody = JiggleBody.new()

func _init(p_profile: BodyProfile, p_pos: Vector2) -> void:
	profile = p_profile
	profile.is_living = true
	if profile.age < 21:
		profile.age = 21
	pos = p_pos

func get_rect() -> Rect2:
	return Rect2(pos.x - half_w, pos.y - height, half_w * 2.0, height)

func proposition_line() -> String:
	if profile.role == "raider_seducer":
		return "Hold up, shooter. Drop the gun for a minute and share some heat with me—or we settle this the loud way."
	return "Hey—someone still alive and breathing! Duck behind this wall with me for a minute? Could use a real distraction."

func step(dt: float, player: PlayerController, solids: Array) -> Dictionary:
	var out := {"trigger_proposition": false, "shots": []}
	if state == "DEFEATED":
		return out
	anim_time += dt
	shoot_cd = maxf(0.0, shoot_cd - dt)
	flash_timer = maxf(0.0, flash_timer - dt)
	scene_cooldown = maxf(0.0, scene_cooldown - dt)
	jiggle.step(dt, profile)

	var dx := player.pos.x - pos.x
	var dy := absf(player.pos.y - pos.y)
	anim_state = "idle"

	if state == "IDLE":
		facing = 1.0 if dx >= 0.0 else -1.0
		if absf(dx) <= 290.0 and dy <= 90.0 and scene_cooldown <= 0.0 and not player.knockdown_pending:
			state = "APPROACH"
	elif state == "APPROACH":
		facing = 1.0 if dx >= 0.0 else -1.0
		if absf(dx) <= 68.0 and dy <= 70.0:
			state = "PROMPTED"
			out["trigger_proposition"] = true
		elif absf(dx) > 420.0:
			state = "IDLE"
		else:
			pos.x += facing * 135.0 * dt
			anim_state = "run"
			if int(anim_time * 10.0) % 4 == 0:
				jiggle.impulse(14.0, -facing * 6.0, profile)
	elif state == "BACKED_OFF":
		if absf(dx) < 160.0:
			facing = -1.0 if dx >= 0.0 else 1.0
			pos.x += facing * 75.0 * dt
			anim_state = "run"
	elif state == "HOSTILE_COMBAT":
		facing = 1.0 if dx >= 0.0 else -1.0
		if absf(dx) > 210.0 and absf(dx) < 520.0:
			pos.x += facing * 130.0 * dt
			anim_state = "run"
		if absf(dx) < 420.0 and dy < 110.0 and shoot_cd <= 0.0 and not player.knockdown_pending:
			shoot_cd = 1.15
			var muzzle := Vector2(pos.x + facing * 24.0, pos.y - 46.0)
			out["shots"].append({
				"pos": muzzle,
				"vel": Vector2(facing * 540.0, 0.0),
				"damage": 11.0,
				"from_player": false,
				"life": 1.1,
			})

	vel.y = minf(760.0, vel.y + 1400.0 * dt)
	pos.y += vel.y * dt
	var r := get_rect()
	for s in solids:
		var sr: Rect2 = s
		if r.intersects(sr) and vel.y >= 0.0:
			pos.y = sr.position.y
			vel.y = 0.0
			r = get_rect()
	return out

func on_declined() -> void:
	if profile.role == "raider_seducer":
		state = "HOSTILE_COMBAT"
		shoot_cd = 0.65
	else:
		state = "BACKED_OFF"
		scene_cooldown = 30.0

func on_scene_finished() -> void:
	state = "BACKED_OFF"
	scene_cooldown = 45.0

func take_damage(amount: float) -> bool:
	if state != "HOSTILE_COMBAT":
		return false
	hp -= amount
	flash_timer = 0.14
	jiggle.impulse(28.0, 20.0, profile)
	if hp <= 0.0:
		state = "DEFEATED"
		return true
	return false
