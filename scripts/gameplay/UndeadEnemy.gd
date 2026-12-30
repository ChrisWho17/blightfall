extends RefCounted
class_name UndeadEnemy

# HARD INVARIANT: Undead are combat-only enemies. Never sexual, never part of any scene.
const IS_UNDEAD := true
const IS_LIVING := false
const CAN_BE_SEXUAL := false

const STATS := {
	"shambler": {"hp": 60.0, "speed": 76.0, "damage": 12.0, "sight": 380.0, "grab_range": 34.0, "half_w": 16.0, "height": 68.0},
	"runner": {"hp": 42.0, "speed": 178.0, "damage": 10.0, "sight": 460.0, "grab_range": 32.0, "half_w": 15.0, "height": 62.0},
	"brute": {"hp": 155.0, "speed": 62.0, "damage": 22.0, "sight": 420.0, "grab_range": 42.0, "half_w": 24.0, "height": 88.0},
}

var kind: String = "shambler"
var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var facing: float = -1.0
var hp: float = 60.0
var max_hp: float = 60.0
var speed: float = 76.0
var damage: float = 12.0
var sight_range: float = 380.0
var grab_range: float = 34.0
var half_w: float = 16.0
var height: float = 68.0

var state: String = "PATROL" # PATROL, CHASE, LUNGE, ATTACK, GRAB, STUNNED, DEAD
var patrol_origin_x: float = 0.0
var patrol_dir: float = -1.0
var attack_cd: float = 0.0
var stun_timer: float = 0.0
var stagger_timer: float = 0.0
var lunge_timer: float = 0.0
var flash_timer: float = 0.0
var anim_time: float = 0.0

func _init(p_kind: String = "shambler", p_pos: Vector2 = Vector2.ZERO) -> void:
	kind = p_kind if STATS.has(p_kind) else "shambler"
	pos = p_pos
	patrol_origin_x = p_pos.x
	var st: Dictionary = STATS[kind]
	max_hp = float(st["hp"])
	hp = max_hp
	speed = float(st["speed"])
	damage = float(st["damage"])
	sight_range = float(st["sight"])
	grab_range = float(st["grab_range"])
	half_w = float(st["half_w"])
	height = float(st["height"])

func get_rect() -> Rect2:
	return Rect2(pos.x - half_w, pos.y - height, half_w * 2.0, height)

func step(dt: float, player: PlayerController, solids: Array, one_ways: Array, is_night: bool) -> Dictionary:
	var out := {"died": false, "hit_player": false, "grabbed_player": false}
	if state == "DEAD":
		return out
	anim_time += dt
	attack_cd = maxf(0.0, attack_cd - dt)
	flash_timer = maxf(0.0, flash_timer - dt)
	stagger_timer = maxf(0.0, stagger_timer - dt)
	lunge_timer = maxf(0.0, lunge_timer - dt)

	if state == "STUNNED":
		stun_timer -= dt
		if stun_timer <= 0.0:
			state = "CHASE"
		_apply_gravity(dt, solids, one_ways)
		return out

	if stagger_timer > 0.0:
		_apply_gravity(dt, solids, one_ways)
		return out

	if state == "GRAB":
		if player.grabbed_by != self or player.knockdown_pending:
			state = "CHASE"
		else:
			pos.x = lerpf(pos.x, player.pos.x - facing * 18.0, minf(1.0, dt * 10.0))
			if attack_cd <= 0.0:
				attack_cd = 1.05
				player.take_damage(damage * 0.55)
				out["hit_player"] = true
		return out

	var dx := player.pos.x - pos.x
	var dy := absf(player.pos.y - pos.y)
	var eff_sight := sight_range * (1.45 if is_night else 1.0)

	if absf(dx) <= eff_sight and dy <= 140.0 and not player.knockdown_pending:
		state = "CHASE"
	elif state == "CHASE" and (absf(dx) > eff_sight * 1.4 or dy > 220.0):
		state = "PATROL"

	if state == "PATROL":
		vel.x = patrol_dir * (speed * 0.55)
		facing = patrol_dir
		if absf(pos.x - patrol_origin_x) > 130.0:
			patrol_dir = -patrol_dir
	elif state == "CHASE":
		facing = 1.0 if dx >= 0.0 else -1.0
		if absf(dx) <= grab_range and dy <= 42.0:
			lunge_timer = 0.28
			if player.grabbed_by == null and player.invuln_timer <= 0.0 and kind != "brute":
				state = "GRAB"
				player.grabbed_by = self
				player.grab_escape_progress = 0.0
				attack_cd = 0.75
				out["grabbed_player"] = true
				vel.x = 0.0
			elif attack_cd <= 0.0:
				attack_cd = 0.95 if kind == "runner" else 1.25
				player.take_damage(damage)
				out["hit_player"] = true
				vel.x = 0.0
		else:
			var lunge_boost := 1.35 if (absf(dx) < grab_range * 2.4 and kind == "runner") else 1.0
			if lunge_boost > 1.0:
				lunge_timer = 0.2
			vel.x = facing * speed * (1.18 if is_night else 1.0) * lunge_boost

	pos.x += vel.x * dt
	_apply_gravity(dt, solids, one_ways)
	return out

func _apply_gravity(dt: float, solids: Array, one_ways: Array) -> void:
	var prev_bottom := pos.y
	vel.y = minf(760.0, vel.y + 1400.0 * dt)
	pos.y += vel.y * dt
	var r := get_rect()
	for s in solids:
		var sr: Rect2 = s
		if r.intersects(sr):
			if vel.y >= 0.0:
				pos.y = sr.position.y
				vel.y = 0.0
			r = get_rect()
	if vel.y >= 0.0:
		for ow in one_ways:
			var ow_r: Rect2 = ow
			var horiz: bool = (pos.x + half_w > ow_r.position.x) and (pos.x - half_w < ow_r.position.x + ow_r.size.x)
			if horiz and prev_bottom <= ow_r.position.y + 6.0 and pos.y >= ow_r.position.y:
				pos.y = ow_r.position.y
				vel.y = 0.0

func take_damage(amount: float, knock_dir: float) -> bool:
	if state == "DEAD":
		return false
	hp -= amount
	flash_timer = 0.14
	stagger_timer = 0.08 if kind == "brute" else 0.16
	pos.x += knock_dir * (4.0 if kind == "brute" else 11.0)
	if hp <= 0.0:
		state = "DEAD"
		return true
	return false

func on_shoved_off(push_dir: float) -> void:
	state = "STUNNED"
	stun_timer = 0.95
	pos.x += push_dir * 46.0
