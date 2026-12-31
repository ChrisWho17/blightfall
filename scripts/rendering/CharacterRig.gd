extends RefCounted
class_name CharacterRig

# 2D Skeletal Rig with analytical 2-bone IK, Catmull-Rom smooth curves,
# soft multi-tone shading + rim lighting, dark inked outlines, expressive faces,
# flowing hair, layered clothing, and proper adult anatomy (human + anthro + undead).

const PRIMARY_BONES: Array[String] = [
	"pelvis", "spine", "chest", "neck", "head",
	"shoulder_l", "elbow_l", "hand_l",
	"shoulder_r", "elbow_r", "hand_r",
	"hip_l", "knee_l", "foot_l",
	"hip_r", "knee_r", "foot_r",
]

const SECONDARY_ANCHORS: Array[String] = [
	"bust_l", "bust_r", "butt", "belly", "cock_base", "cock_tip", "balls", "hair_root", "tail_root"
]

var bones: Dictionary = {}
var facing: float = 1.0
var scale: float = 1.0
var view_angle: String = "side" # "side" | "three_quarter" | "front"
var expression: String = "calm" # "calm" | "flushed" | "pleasure" | "edge" | "climax" | "strain"
var blink: float = 0.0 # 0=open, 1=closed
var breath: float = 0.0
var arousal: float = 0.0
var head_tilt: float = 0.0
var torso_angle: float = 0.0
var hip_angle: float = 0.0
static var outline_zoom_inv: float = 1.0
var is_undead: bool = false
var undead_kind: String = "shambler"

func _init() -> void:
	for b in PRIMARY_BONES:
		bones[b] = Vector2.ZERO
	for s in SECONDARY_ANCHORS:
		bones[s] = Vector2.ZERO

func bone_count() -> int:
	return PRIMARY_BONES.size()

func get_bone(name: String) -> Vector2:
	return bones.get(name, Vector2.ZERO)

# Analytical 2-bone Law-of-Cosines IK solver.
# bend_sign: +1 or -1 controls knee/elbow bend direction.
static func solve_2bone_ik(root: Vector2, target: Vector2, l1: float, l2: float, bend_sign: float = 1.0) -> Dictionary:
	var to_t := target - root
	var dist := to_t.length()
	var min_d := maxf(0.5, absf(l1 - l2) + 0.25)
	var max_d := maxf(min_d + 0.1, (l1 + l2) - 0.15)
	var clamped := false
	if dist < min_d:
		dist = min_d
		clamped = true
	elif dist > max_d:
		dist = max_d
		clamped = true
	var dir := to_t.normalized() if to_t.length_squared() > 0.0001 else Vector2(0.0, 1.0)
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / maxf(0.0001, 2.0 * l1 * dist), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a)) * (1.0 if bend_sign >= 0.0 else -1.0)
	var perp := Vector2(-dir.y, dir.x)
	var joint := root + dir * (l1 * cos_a) + perp * (l1 * sin_a)
	var end := root + dir * dist
	return {"joint": joint, "end": end, "clamped": clamped, "dist": dist}

# Smooth Catmull-Rom closed or open spline sampler.
static func sample_catmull_rom(pts: Array, steps_per_seg: int = 5, closed: bool = true) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	if n < 3:
		for p in pts:
			out.append(p)
		return out
	var segs := n if closed else (n - 1)
	for i in segs:
		var p0: Vector2 = pts[(i - 1 + n) % n] if closed else pts[maxi(0, i - 1)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n] if closed else pts[mini(n - 1, i + 1)]
		var p3: Vector2 = pts[(i + 2) % n] if closed else pts[mini(n - 1, i + 2)]
		for s in steps_per_seg:
			var t := float(s) / float(steps_per_seg)
			var t2 := t * t
			var t3 := t2 * t
			var q := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out.append(q)
	if not closed:
		out.append(pts[n - 1])
	return out

# Build a smooth organically tapered limb polygon with soft rounding at both ends.
static func build_limb_poly(a: Vector2, b: Vector2, r_a: float, r_b: float, bulge: float = 0.0) -> PackedVector2Array:
	var d := b - a
	var length := maxf(1.0, d.length())
	var dir := d / length
	var perp := Vector2(-dir.y, dir.x)
	var mid := (a + b) * 0.5
	var r_mid := (r_a + r_b) * 0.5 + bulge
	var ctrl: Array = [
		a - dir * (r_a * 0.55),
		a + perp * (r_a * 0.92),
		mid + perp * r_mid,
		b + perp * (r_b * 0.92),
		b + dir * (r_b * 0.60),
		b - perp * (r_b * 0.92),
		mid - perp * (r_mid * 0.92),
		a - perp * (r_a * 0.92),
	]
	return sample_catmull_rom(ctrl, 4, true)

# Draw a shaded polygon with 2-tone shadow crescent, subtle rim light, and crisp dark outline.
static func draw_shaded_poly(
	canvas: CanvasItem,
	poly: PackedVector2Array,
	base_col: Color,
	outline_w: float = 1.6,
	light_dir: Vector2 = Vector2(-0.55, -0.82),
	outline_col: Color = Color(0.10, 0.07, 0.08, 0.92)
) -> void:
	if poly.size() < 3:
		return
	# Compute centroid for shading gradient
	var c := Vector2.ZERO
	for p in poly:
		c += p
	c /= float(poly.size())
	var min_proj := 1e9
	var max_proj := -1e9
	for p in poly:
		var pr := (p - c).dot(light_dir)
		min_proj = minf(min_proj, pr)
		max_proj = maxf(max_proj, pr)
	var span := maxf(1.0, max_proj - min_proj)
	var cols := PackedColorArray()
	cols.resize(poly.size())
	var shadow_col := base_col.darkened(0.24)
	shadow_col.r = clampf(shadow_col.r + 0.03, 0.0, 1.0) # warm anatomical shadow
	var rim_col := base_col.lightened(0.16)
	for i in poly.size():
		var t := clampf(((poly[i] - c).dot(light_dir) - min_proj) / span, 0.0, 1.0)
		var col := shadow_col.lerp(base_col, smoothstep(0.0, 0.55, t))
		if t > 0.72:
			col = col.lerp(rim_col, (t - 0.72) / 0.28)
		cols[i] = col
	canvas.draw_polygon(poly, cols)
	var loop := PackedVector2Array(poly)
	loop.append(poly[0])
	canvas.draw_polyline(loop, outline_col, outline_w, true)

static func draw_shaded_limb(
	canvas: CanvasItem,
	a: Vector2,
	b: Vector2,
	r_a: float,
	r_b: float,
	base_col: Color,
	outline_w: float = 1.6,
	bulge: float = 0.0
) -> void:
	var poly := build_limb_poly(a, b, r_a, r_b, bulge)
	draw_shaded_poly(canvas, poly, base_col, outline_w)

static func _ellipse_poly(center: Vector2, rx: float, ry: float, rot: float = 0.0, segs: int = 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cr := cos(rot)
	var sr := sin(rot)
	for i in segs:
		var ang := TAU * float(i) / float(segs)
		var lx := cos(ang) * rx
		var ly := sin(ang) * ry
		pts.append(center + Vector2(lx * cr - ly * sr, lx * sr + ly * cr))
	return pts

# Build standing / platformer / creator / knocked-down skeletal pose.
static func build_standing_pose(
	profile: BodyProfile,
	foot_pos: Vector2,
	p_facing: float,
	anim_state: String,
	anim_time: float,
	scale_mult: float = 1.0,
	jiggle: JiggleBody = null,
	p_view: String = "side",
	collapsed: bool = false
) -> CharacterRig:
	var rig := CharacterRig.new()
	rig.facing = 1.0 if p_facing >= 0.0 else -1.0
	rig.scale = scale_mult * clampf(profile.height_scale(), 0.88, 1.16)
	rig.view_angle = p_view
	rig.breath = sin(anim_time * 2.4) * 0.5 + 0.5
	# Periodic natural eye blink
	var blink_cyc := fmod(anim_time, 3.8)
	rig.blink = 1.0 if (blink_cyc > 3.62 and blink_cyc < 3.76) else 0.0
	var s := rig.scale
	var f := rig.facing

	# Proportions (mature ~1:7.3 adult ratio)
	var leg_u := 19.5 * s
	var leg_l := 19.5 * s
	var torso_h := 24.5 * s
	var arm_u := 14.2 * s
	var arm_l := 13.5 * s

	if collapsed:
		# Natural in-world collapsed knockdown pose lying on the street
		rig.expression = "strain"
		rig.blink = 0.7
		var ground_y := foot_pos.y - 4.0 * s
		var pel := Vector2(foot_pos.x - f * 6.0 * s, ground_y - 5.0 * s)
		var sp := pel + Vector2(f * 13.0 * s, -2.5 * s)
		var ch := sp + Vector2(f * 12.0 * s, -2.0 * s)
		var nk := ch + Vector2(f * 6.0 * s, -1.5 * s)
		var hd := nk + Vector2(f * 7.5 * s, 1.0 * s)
		rig.bones["pelvis"] = pel
		rig.bones["spine"] = sp
		rig.bones["chest"] = ch
		rig.bones["neck"] = nk
		rig.bones["head"] = hd
		rig.bones["hip_l"] = pel + Vector2(-f * 2.0 * s, -2.0 * s)
		rig.bones["hip_r"] = pel + Vector2(f * 2.0 * s, 1.5 * s)
		var lk := solve_2bone_ik(rig.bones["hip_l"], Vector2(pel.x - f * 31.0 * s, ground_y), leg_u, leg_l, -f)
		var rk := solve_2bone_ik(rig.bones["hip_r"], Vector2(pel.x - f * 24.0 * s, ground_y + 1.0 * s), leg_u, leg_l, -f)
		rig.bones["knee_l"] = lk["joint"]; rig.bones["foot_l"] = lk["end"]
		rig.bones["knee_r"] = rk["joint"]; rig.bones["foot_r"] = rk["end"]
		rig.bones["shoulder_l"] = ch + Vector2(-f * 2.0 * s, -3.5 * s)
		rig.bones["shoulder_r"] = ch + Vector2(f * 2.0 * s, 3.0 * s)
		var la := solve_2bone_ik(rig.bones["shoulder_l"], ch + Vector2(f * 15.0 * s, 6.0 * s), arm_u, arm_l, f)
		var ra := solve_2bone_ik(rig.bones["shoulder_r"], ch + Vector2(f * 8.0 * s, 8.0 * s), arm_u, arm_l, f)
		rig.bones["elbow_l"] = la["joint"]; rig.bones["hand_l"] = la["end"]
		rig.bones["elbow_r"] = ra["joint"]; rig.bones["hand_r"] = ra["end"]
		rig.torso_angle = 0.0 if f > 0.0 else PI
		_compute_secondary_anchors(rig, profile, jiggle)
		return rig

	var run_cyc := anim_time * 9.5 if anim_state == "run" else anim_time * 2.2
	var stride := 16.0 * s if anim_state == "run" else 0.0
	var bob := absf(sin(run_cyc)) * 3.2 * s if anim_state == "run" else sin(anim_time * 2.4) * 1.1 * s
	var crouch_drop := 9.0 * s if anim_state == "crouch" else 0.0
	var lean := (0.14 if anim_state == "run" else 0.03) * f

	var pel_y := foot_pos.y - (leg_u + leg_l - 0.8 * s) + bob + crouch_drop
	var pel := Vector2(foot_pos.x, pel_y)
	var sp := pel + Vector2(sin(lean) * torso_h * 0.48, -cos(lean) * torso_h * 0.48)
	var ch := sp + Vector2(sin(lean) * torso_h * 0.52, -cos(lean) * torso_h * 0.52 - rig.breath * 1.0 * s)
	var nk := ch + Vector2(f * 0.8 * s, -4.8 * s)
	var hd := nk + Vector2(f * 0.6 * s, -6.8 * s)

	rig.bones["pelvis"] = pel
	rig.bones["spine"] = sp
	rig.bones["chest"] = ch
	rig.bones["neck"] = nk
	rig.bones["head"] = hd
	rig.torso_angle = lean

	# Hip and shoulder spread depends on view_angle ("front" / "three_quarter" / "side")
	var hip_spread := 6.8 * s if p_view == "front" else (4.2 * s if p_view == "three_quarter" else 1.8 * s)
	var sh_spread := 9.8 * s if p_view == "front" else (6.5 * s if p_view == "three_quarter" else 2.2 * s)
	if profile.sex_anatomy == "male":
		sh_spread *= 1.15
		hip_spread *= 0.86
	else:
		hip_spread *= 0.92 + profile.hips * 0.34

	rig.bones["hip_l"] = pel + Vector2(-hip_spread, 1.5 * s)
	rig.bones["hip_r"] = pel + Vector2(hip_spread, 1.5 * s)
	rig.bones["shoulder_l"] = ch + Vector2(-sh_spread, 1.5 * s)
	rig.bones["shoulder_r"] = ch + Vector2(sh_spread, 1.5 * s)

	# Foot targets + 2-bone IK (knees bend forward in facing direction!)
	var lf_t := Vector2(foot_pos.x - hip_spread * 0.9 + sin(run_cyc) * stride, foot_pos.y - maxf(0.0, -cos(run_cyc)) * 7.0 * s * (1.0 if anim_state == "run" else 0.0))
	var rf_t := Vector2(foot_pos.x + hip_spread * 0.9 - sin(run_cyc) * stride, foot_pos.y - maxf(0.0, cos(run_cyc)) * 7.0 * s * (1.0 if anim_state == "run" else 0.0))
	if anim_state == "jump":
		lf_t = pel + Vector2(-f * 6.0 * s, (leg_u + leg_l) * 0.72)
		rf_t = pel + Vector2(f * 8.0 * s, (leg_u + leg_l) * 0.64)
	var knee_bend := -f * 0.45 if p_view == "side" else (-0.18 if p_view == "front" else -f * 0.35)
	var ik_ll := solve_2bone_ik(rig.bones["hip_l"], lf_t, leg_u, leg_l, knee_bend)
	var ik_rl := solve_2bone_ik(rig.bones["hip_r"], rf_t, leg_u, leg_l, knee_bend if p_view != "front" else 0.35)
	rig.bones["knee_l"] = ik_ll["joint"]; rig.bones["foot_l"] = ik_ll["end"]
	rig.bones["knee_r"] = ik_rl["joint"]; rig.bones["foot_r"] = ik_rl["end"]

	# Arm targets + 2-bone IK
	var lh_t: Vector2
	var rh_t: Vector2
	if p_view == "front" or p_view == "three_quarter":
		# Relaxed natural hero stance with slight breathing sway
		var sway := sin(anim_time * 1.8) * 1.6 * s
		lh_t = rig.bones["shoulder_l"] + Vector2(-5.2 * s - sway * 0.4, (arm_u + arm_l) * 0.88)
		rh_t = rig.bones["shoulder_r"] + Vector2(5.2 * s + sway * 0.4, (arm_u + arm_l) * 0.88)
	else:
		# Platformer side-view aiming/carrying stance
		lh_t = ch + Vector2(f * 18.0 * s, 3.0 * s + sin(run_cyc) * 1.8 * s)
		rh_t = ch + Vector2(f * 11.5 * s, 6.0 * s - sin(run_cyc) * 1.4 * s)
	var ik_la := solve_2bone_ik(rig.bones["shoulder_l"], lh_t, arm_u, arm_l, 1.0 if p_view == "front" else f)
	var ik_ra := solve_2bone_ik(rig.bones["shoulder_r"], rh_t, arm_u, arm_l, -1.0 if p_view == "front" else f)
	rig.bones["elbow_l"] = ik_la["joint"]; rig.bones["hand_l"] = ik_la["end"]
	rig.bones["elbow_r"] = ik_ra["joint"]; rig.bones["hand_r"] = ik_ra["end"]

	_compute_secondary_anchors(rig, profile, jiggle)
	return rig

static func _compute_secondary_anchors(rig: CharacterRig, profile: BodyProfile, jiggle: JiggleBody = null) -> void:
	var s := rig.scale
	var f := rig.facing
	var ch: Vector2 = rig.bones["chest"]
	var pel: Vector2 = rig.bones["pelvis"]
	var sp: Vector2 = rig.bones["spine"]
	var hd: Vector2 = rig.bones["head"]
	var jb: Vector2 = Vector2(jiggle.bust_x, jiggle.bust_y) if jiggle != null else Vector2.ZERO
	var jbu: Vector2 = Vector2(0.0, jiggle.butt_y) if jiggle != null else Vector2.ZERO
	var jba: Vector2 = Vector2(jiggle.balls_x, jiggle.balls_y) if jiggle != null else Vector2.ZERO
	var jbe: Vector2 = Vector2(0.0, jiggle.belly_y) if jiggle != null else Vector2.ZERO

	var bust_spread := 5.6 * s if rig.view_angle == "front" else (3.6 * s if rig.view_angle == "three_quarter" else 0.0)
	var bust_fwd := 0.0 if rig.view_angle == "front" else (f * (4.8 + profile.bust * 4.5) * s)
	rig.bones["bust_l"] = ch + Vector2(-bust_spread + bust_fwd * 0.85, 4.8 * s) + jb * (0.28 * s)
	rig.bones["bust_r"] = ch + Vector2(bust_spread + bust_fwd, 5.2 * s) + jb * (0.30 * s)
	rig.bones["butt"] = pel + Vector2(-f * (4.8 + profile.butt * 5.2) * s, 2.2 * s) + jbu * (0.26 * s)
	rig.bones["belly"] = sp.lerp(pel, 0.55) + Vector2(f * (3.5 + profile.belly_size() * 8.0) * s, 1.5 * s) + jbe * (0.22 * s)
	rig.bones["cock_base"] = pel + Vector2(f * 3.2 * s, 4.8 * s)
	var c_len := (6.5 + profile.cock_length_in * 1.15) * s * (0.55 + rig.arousal * 0.55)
	rig.bones["cock_tip"] = rig.bones["cock_base"] + Vector2(f * c_len, -rig.arousal * 3.0 * s)
	rig.bones["balls"] = pel + Vector2(f * 1.0 * s, 7.6 * s) + jba * (0.28 * s)
	rig.bones["hair_root"] = hd + Vector2(-f * 2.0 * s, -4.5 * s)
	rig.bones["tail_root"] = pel + Vector2(-f * 6.0 * s, 0.5 * s)

# Build hunched rotting undead rig (strictly combat-only!).
static func build_undead_pose(kind: String, foot_pos: Vector2, p_facing: float, anim_state: String, anim_time: float) -> CharacterRig:
	var rig := CharacterRig.new()
	rig.is_undead = true
	rig.undead_kind = kind
	rig.facing = 1.0 if p_facing >= 0.0 else -1.0
	var s := 1.18 if kind == "brute" else (0.94 if kind == "runner" else 1.0)
	rig.scale = s
	var f := rig.facing
	var cyc := anim_time * (10.5 if kind == "runner" else 5.2)
	var stride := (16.0 if kind == "runner" else 9.0) * s
	var hunch := 0.42 if kind == "shambler" else (0.52 if kind == "runner" else 0.34)
	var pel := Vector2(foot_pos.x, foot_pos.y - 34.0 * s + absf(sin(cyc)) * 2.5 * s)
	var sp := pel + Vector2(f * sin(hunch) * 12.0 * s, -cos(hunch) * 12.0 * s)
	var ch := sp + Vector2(f * sin(hunch + 0.14) * 13.0 * s, -cos(hunch + 0.14) * 13.0 * s)
	var nk := ch + Vector2(f * 4.5 * s, -3.5 * s)
	var hd := nk + Vector2(f * 4.5 * s, -4.5 * s + sin(cyc * 0.5) * 1.4 * s)
	rig.bones["pelvis"] = pel
	rig.bones["spine"] = sp
	rig.bones["chest"] = ch
	rig.bones["neck"] = nk
	rig.bones["head"] = hd
	rig.bones["hip_l"] = pel + Vector2(-f * 1.5 * s, 1.0 * s)
	rig.bones["hip_r"] = pel + Vector2(f * 1.5 * s, 1.0 * s)
	rig.bones["shoulder_l"] = ch + Vector2(-f * 2.0 * s, 1.5 * s)
	rig.bones["shoulder_r"] = ch + Vector2(f * 2.0 * s, 1.5 * s)
	var lf := Vector2(foot_pos.x + sin(cyc) * stride, foot_pos.y)
	var rf := Vector2(foot_pos.x - sin(cyc) * stride, foot_pos.y)
	var ik_l := solve_2bone_ik(rig.bones["hip_l"], lf, 18.0 * s, 18.0 * s, -f)
	var ik_r := solve_2bone_ik(rig.bones["hip_r"], rf, 18.0 * s, 18.0 * s, -f)
	rig.bones["knee_l"] = ik_l["joint"]; rig.bones["foot_l"] = ik_l["end"]
	rig.bones["knee_r"] = ik_r["joint"]; rig.bones["foot_r"] = ik_r["end"]
	# Outstretched clawing/lunging undead arms
	var reach := 24.0 * s if anim_state == "lunge" or anim_state == "grab" else 19.0 * s
	var la := solve_2bone_ik(rig.bones["shoulder_l"], ch + Vector2(f * reach, -2.0 * s + sin(cyc) * 3.0 * s), 13.5 * s, 13.5 * s, f)
	var ra := solve_2bone_ik(rig.bones["shoulder_r"], ch + Vector2(f * (reach - 3.0 * s), 4.0 * s - sin(cyc) * 3.0 * s), 13.5 * s, 13.5 * s, f)
	rig.bones["elbow_l"] = la["joint"]; rig.bones["hand_l"] = la["end"]
	rig.bones["elbow_r"] = ra["joint"]; rig.bones["hand_r"] = ra["end"]
	return rig

# ==============================================================================
# RENDERING — High-craft 2.5D curved anatomical polygons with shading & outlines
# ==============================================================================

static func draw_rig(
	canvas: CanvasItem,
	rig: CharacterRig,
	profile: BodyProfile,
	undress_stage: int = 0, # 0 clothed, 1 top off, 2 underwear, 3 nude
	weapon_id: String = "",
	muzzle_flash: float = 0.0,
	draw_layer: String = "all" # "all" | "back" | "body" | "front_arms"
) -> void:
	if rig.is_undead:
		_draw_undead_rig(canvas, rig)
		return
	var s := rig.scale
	var f := rig.facing
	var skin := profile.effective_skin_color()
	var skin_back := skin.darkened(0.11)
	var sp_name := profile.effective_species()
	var ow := maxf(0.32, 1.35 * minf(s, 1.5) * outline_zoom_inv)

	var thigh_r := (5.2 + profile.build * 2.2 + profile.hips * 1.8) * s
	var calf_r := (3.7 + profile.build * 1.3 + profile.muscle * 0.8) * s
	var arm_r := (3.2 + profile.build * 1.2 + profile.muscle * 1.1) * s
	var fore_r := (2.5 + profile.build * 0.8 + profile.muscle * 0.7) * s

	var show_top := undress_stage == 0
	var show_bottom := undress_stage <= 1
	var show_undies := undress_stage <= 2
	var show_boots := undress_stage <= 1

	var top_col := profile.top_color
	var bot_col := profile.bottom_color
	var und_col := profile.underwear_color
	var boot_col := Color(0.18, 0.14, 0.12)

	if draw_layer == "all" or draw_layer == "back":
		# 1. Back hair & anthro tail
		_draw_hair_back(canvas, rig, profile, ow)
		if sp_name != "human":
			_draw_anthro_tail(canvas, rig, sp_name, skin, profile.hair_color, ow)

		# 2. Far arm (shoulder_l -> elbow_l -> hand_l)
		var sleeve_col := top_col if (show_top and profile.top_style in ["jacket", "hoodie", "tactical"]) else skin_back
		draw_shaded_limb(canvas, rig.bones["shoulder_l"], rig.bones["elbow_l"], arm_r, fore_r * 1.05, sleeve_col, ow)
		draw_shaded_limb(canvas, rig.bones["elbow_l"], rig.bones["hand_l"], fore_r, fore_r * 0.72, skin_back, ow)
		canvas.draw_circle(rig.bones["hand_l"], fore_r * 0.72, skin_back)

		# 3. Far leg (hip_l -> knee_l -> foot_l)
		var pant_l := bot_col if (show_bottom and profile.bottom_style != "skirt") else skin_back
		var calf_l := bot_col if (show_bottom and profile.bottom_style in ["jeans", "cargo"]) else skin_back
		draw_shaded_limb(canvas, rig.bones["hip_l"], rig.bones["knee_l"], thigh_r, calf_r * 1.05, pant_l, ow, 0.8 * s)
		draw_shaded_limb(canvas, rig.bones["knee_l"], rig.bones["foot_l"], calf_r, calf_r * 0.62, calf_l, ow, 0.5 * s)
		_draw_foot(canvas, rig.bones["foot_l"], f, s, boot_col if show_boots else skin_back, ow)

	if draw_layer == "all" or draw_layer == "body":
		# 4. Sculpted curved torso (pelvis -> waist -> chest) + butt curve
		_draw_torso_and_butt(canvas, rig, profile, skin, ow)

		# 5. Underwear / Bottoms / Top layered directly on torso bones
		if show_undies:
			_draw_underwear(canvas, rig, profile, und_col, ow)
		if show_bottom:
			_draw_bottoms_pelvis(canvas, rig, profile, bot_col, ow)
		if show_top:
			_draw_top(canvas, rig, profile, top_col, ow)

		# 6. Adult Anatomy (Breasts / Genitalia)
		if profile.bust > 0.08:
			_draw_breasts(canvas, rig, profile, skin, show_top, top_col, show_undies, und_col, ow)
		if not show_bottom and not show_undies:
			if profile.has_vagina():
				_draw_vulva(canvas, rig, skin, ow)
			if profile.has_penis():
				_draw_cock_and_balls(canvas, rig, profile, skin, ow)

		# 7. Near leg (hip_r -> knee_r -> foot_r)
		var pant_r := bot_col if (show_bottom and profile.bottom_style != "skirt") else skin
		var calf_r_col := bot_col if (show_bottom and profile.bottom_style in ["jeans", "cargo"]) else skin
		draw_shaded_limb(canvas, rig.bones["hip_r"], rig.bones["knee_r"], thigh_r, calf_r * 1.05, pant_r, ow, 0.9 * s)
		canvas.draw_circle(rig.bones["hip_r"], thigh_r * 0.85, pant_r)
		draw_shaded_limb(canvas, rig.bones["knee_r"], rig.bones["foot_r"], calf_r, calf_r * 0.62, calf_r_col, ow, 0.5 * s)
		_draw_foot(canvas, rig.bones["foot_r"], f, s, boot_col if show_boots else skin, ow)

		# 8. Neck, Head, Expressive Adult Face & Front Hair
		draw_shaded_limb(canvas, rig.bones["chest"], rig.bones["neck"], 3.8 * s, 3.3 * s, skin, ow * 0.85)
		_draw_head_and_face(canvas, rig, profile, skin, sp_name, ow)
		_draw_hair_front(canvas, rig, profile, ow)

	if draw_layer == "all" or draw_layer == "front_arms":
		# 9. Near arm (shoulder_r -> elbow_r -> hand_r)
		var sleeve_r := top_col if (show_top and profile.top_style in ["jacket", "hoodie", "tactical"]) else skin
		draw_shaded_limb(canvas, rig.bones["shoulder_r"], rig.bones["elbow_r"], arm_r, fore_r * 1.05, sleeve_r, ow)
		draw_shaded_limb(canvas, rig.bones["elbow_r"], rig.bones["hand_r"], fore_r, fore_r * 0.72, skin, ow)
		canvas.draw_circle(rig.bones["shoulder_r"], arm_r * 0.88, sleeve_r)
		canvas.draw_circle(rig.bones["hand_r"], fore_r * 0.74, skin)
		if weapon_id != "" and rig.view_angle == "side":
			_draw_weapon(canvas, rig.bones["hand_r"], f, s, weapon_id, muzzle_flash)

static func _draw_foot(canvas: CanvasItem, foot: Vector2, f: float, s: float, col: Color, ow: float) -> void:
	var poly := PackedVector2Array([
		foot + Vector2(-f * 3.0 * s, -2.5 * s),
		foot + Vector2(f * 5.8 * s, -1.0 * s),
		foot + Vector2(f * 6.4 * s, 2.2 * s),
		foot + Vector2(-f * 3.4 * s, 2.2 * s),
	])
	draw_shaded_poly(canvas, poly, col, ow * 0.9)

static func _draw_torso_and_butt(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, skin: Color, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var pel: Vector2 = rig.bones["pelvis"]
	var sp: Vector2 = rig.bones["spine"]
	var ch: Vector2 = rig.bones["chest"]
	var up := (ch - pel).normalized() if (ch - pel).length_squared() > 0.01 else Vector2(0.0, -1.0)
	var fwd := Vector2(-up.y, up.x) * (1.0 if (Vector2(-up.y, up.x).x * f >= 0.0) else -1.0)
	if rig.view_angle == "front":
		var sh_w := (10.2 + profile.muscle * 2.8 + profile.build * 2.2) * s * (1.16 if profile.sex_anatomy == "male" else 0.94)
		var waist_w := (6.4 + profile.build * 2.8 + profile.belly_size() * 4.5) * s * (1.14 if profile.sex_anatomy == "male" else 0.86)
		var hip_w := (8.4 + profile.hips * 4.2 + profile.build * 2.0) * s * (0.86 if profile.sex_anatomy == "male" else 1.06)
		var pts: Array = [
			ch + Vector2(-sh_w, -1.5 * s),
			sp + Vector2(-waist_w, 0.5 * s),
			pel + Vector2(-hip_w, 1.5 * s),
			pel + Vector2(0.0, 6.5 * s),
			pel + Vector2(hip_w, 1.5 * s),
			sp + Vector2(waist_w, 0.5 * s),
			ch + Vector2(sh_w, -1.5 * s),
			ch + Vector2(0.0, -3.5 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 5, true), skin, ow)
	else:
		# Curved side / 3/4 silhouette with pronounced lower-back arch, sculpted butt, and belly/pregnancy curve
		var chest_d := (6.2 + profile.build * 1.8 + profile.muscle * 1.2) * s
		var waist_d := (4.8 + profile.build * 1.8) * s
		var belly_bump := (1.5 + profile.belly_size() * 8.5) * s
		var butt_d := (6.2 + profile.butt * 5.2 + profile.hips * 2.0) * s
		var pts: Array = [
			ch + up * 2.5 * s + fwd * (chest_d * 0.6),
			ch + fwd * chest_d,
			sp + fwd * (waist_d + belly_bump * 0.65),
			pel + fwd * (waist_d + belly_bump),
			pel - up * 5.5 * s,
			pel - fwd * butt_d - up * 1.5 * s,
			sp - fwd * (waist_d * 0.72),
			ch - fwd * (chest_d * 0.85),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 5, true), skin, ow)

static func _draw_breasts(
	canvas: CanvasItem,
	rig: CharacterRig,
	profile: BodyProfile,
	skin: Color,
	show_top: bool,
	top_col: Color,
	show_undies: bool,
	und_col: Color,
	ow: float
) -> void:
	var s := rig.scale
	var f := rig.facing
	var r := (3.8 + profile.bust * 5.4) * s
	var col := top_col.lightened(0.04) if show_top else (und_col if show_undies else skin)
	var areola_col := skin.darkened(0.28).lerp(Color(0.76, 0.36, 0.42), 0.45 + rig.arousal * 0.25)
	var nipple_col := areola_col.darkened(0.18)

	if rig.view_angle == "front":
		for side in [-1.0, 1.0]:
			var bc: Vector2 = rig.bones["bust_l"] if side < 0.0 else rig.bones["bust_r"]
			var poly := _ellipse_poly(bc, r * 0.96, r * 1.05, side * 0.08, 16)
			draw_shaded_poly(canvas, poly, col, ow * 0.9)
			if not show_top and not show_undies:
				var nip := bc + Vector2(side * r * 0.12, r * 0.18)
				canvas.draw_circle(nip, maxf(1.2, r * 0.26), areola_col)
				canvas.draw_circle(nip, maxf(0.7, r * 0.11), nipple_col)
			elif (show_top or show_undies) and rig.arousal > 0.45:
				# Subtle aroused nipple poke-through
				var nip := bc + Vector2(side * r * 0.12, r * 0.18)
				canvas.draw_circle(nip, maxf(0.9, r * 0.13), col.lightened(0.18))
	else:
		# Sculpted teardrop breast in profile / 3/4 view
		var bc: Vector2 = rig.bones["bust_r"]
		var drop := r * (0.28 - profile.perkiness * 0.16)
		var pts: Array = [
			bc + Vector2(-f * r * 0.65, -r * 0.72),
			bc + Vector2(f * r * 0.55, -r * 0.35),
			bc + Vector2(f * r * 1.05, drop * 0.6),
			bc + Vector2(f * r * 0.65, r * 0.92 + drop),
			bc + Vector2(-f * r * 0.55, r * 0.85 + drop * 0.5),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), col, ow * 0.9)
		if not show_top and not show_undies:
			var nip := bc + Vector2(f * r * 0.98, drop * 0.65)
			canvas.draw_circle(nip, maxf(1.2, r * 0.22), areola_col)
			canvas.draw_circle(nip + Vector2(f * 0.6 * s, 0.0), maxf(0.7, r * 0.11), nipple_col)

static func _draw_vulva(canvas: CanvasItem, rig: CharacterRig, skin: Color, ow: float) -> void:
	var s := rig.scale
	var pel: Vector2 = rig.bones["pelvis"]
	var vc := pel + Vector2(0.0, 5.4 * s)
	var flush := skin.lerp(Color(0.84, 0.38, 0.48), 0.35 + rig.arousal * 0.45)
	canvas.draw_colored_polygon(_ellipse_poly(vc, 2.2 * s, 3.0 * s, 0.0, 12), flush)
	canvas.draw_line(vc + Vector2(0.0, -2.0 * s), vc + Vector2(0.0, 2.2 * s), flush.darkened(0.35), maxf(1.0, 1.2 * s))
	if rig.arousal > 0.35:
		canvas.draw_circle(vc + Vector2(0.4 * s, 0.6 * s), 0.9 * s, Color(1.0, 0.95, 0.98, 0.55 * rig.arousal))

static func _draw_cock_and_balls(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, skin: Color, ow: float) -> void:
	var s := rig.scale
	var base: Vector2 = rig.bones["cock_base"]
	var tip: Vector2 = rig.bones["cock_tip"]
	var balls: Vector2 = rig.bones["balls"]
	var girth := (2.2 + profile.cock_girth_in * 0.36) * s
	var ball_r := (2.6 + profile.ball_size * 2.4) * s
	var shaft_col := skin.lerp(Color(0.86, 0.48, 0.52), 0.18 + rig.arousal * 0.25)
	var glans_col := shaft_col.lerp(Color(0.84, 0.36, 0.46), 0.45 + rig.arousal * 0.20)

	# Swaying shaded testicles
	draw_shaded_poly(canvas, _ellipse_poly(balls + Vector2(-ball_r * 0.35, 0.0), ball_r * 0.85, ball_r, 0.12, 14), skin.darkened(0.08), ow * 0.8)
	draw_shaded_poly(canvas, _ellipse_poly(balls + Vector2(ball_r * 0.35, 0.3 * s), ball_r * 0.88, ball_r * 1.02, -0.1, 14), skin, ow * 0.8)

	# Sculpted curved shaft + corona/glans ridge + subtle dorsal vein
	var dir := (tip - base).normalized() if (tip - base).length_squared() > 0.01 else Vector2(rig.facing, 0.0)
	var neck_pt := tip - dir * (girth * 1.05)
	draw_shaded_limb(canvas, base, neck_pt, girth * 1.04, girth * 0.94, shaft_col, ow * 0.85)
	# Glans head with corona ridge
	var glans_poly := _ellipse_poly(tip - dir * (girth * 0.35), girth * 1.12, girth * 0.96, dir.angle(), 14)
	draw_shaded_poly(canvas, glans_poly, glans_col, ow * 0.85)
	if rig.arousal > 0.4:
		var mid := base.lerp(neck_pt, 0.5)
		var perp := Vector2(-dir.y, dir.x)
		canvas.draw_line(base + perp * (girth * 0.35), mid + perp * (girth * 0.5), shaft_col.darkened(0.18), maxf(0.8, 0.9 * s))
		# Pre-cum gloss at tip
		canvas.draw_circle(tip + dir * (girth * 0.45), 1.0 * s, Color(0.98, 0.98, 1.0, 0.65 * rig.arousal))

static func _draw_underwear(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, col: Color, ow: float) -> void:
	var s := rig.scale
	var pel: Vector2 = rig.bones["pelvis"]
	var w := (8.0 + profile.hips * 3.8) * s if rig.view_angle == "front" else (6.5 + profile.butt * 3.8) * s
	var pts: Array = [
		pel + Vector2(-w, -2.0 * s),
		pel + Vector2(w, -2.0 * s),
		pel + Vector2(w * 0.55, 5.2 * s),
		pel + Vector2(0.0, 6.4 * s),
		pel + Vector2(-w * 0.55, 5.2 * s),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(pts, 3, true), col, ow * 0.85)

static func _draw_bottoms_pelvis(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, col: Color, ow: float) -> void:
	var s := rig.scale
	var pel: Vector2 = rig.bones["pelvis"]
	var w := (8.8 + profile.hips * 4.0) * s if rig.view_angle == "front" else (7.2 + profile.butt * 4.4) * s
	var drop := 14.5 * s if profile.bottom_style == "skirt" else 8.0 * s
	var pts: Array = [
		pel + Vector2(-w, -2.8 * s),
		pel + Vector2(w, -2.8 * s),
		pel + Vector2(w * (1.18 if profile.bottom_style == "skirt" else 0.95), drop),
		pel + Vector2(-w * (1.18 if profile.bottom_style == "skirt" else 0.95), drop),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(pts, 3, true), col, ow * 0.9)

static func _draw_top(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, col: Color, ow: float) -> void:
	var s := rig.scale
	var ch: Vector2 = rig.bones["chest"]
	var sp: Vector2 = rig.bones["spine"]
	var pel: Vector2 = rig.bones["pelvis"]
	var hem := sp.lerp(pel, 0.25 if profile.top_style == "crop" else 0.85)
	var w_top := (10.5 + profile.muscle * 2.4) * s if rig.view_angle == "front" else (6.8 + profile.build * 2.0) * s
	var w_bot := (7.6 + profile.build * 2.6) * s if rig.view_angle == "front" else (5.8 + profile.build * 2.0) * s
	var pts: Array = [
		ch + Vector2(-w_top, -1.8 * s),
		ch + Vector2(w_top, -1.8 * s),
		hem + Vector2(w_bot, 0.0),
		hem + Vector2(-w_bot, 0.0),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(pts, 3, true), col, ow * 0.9)

static func _draw_head_and_face(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, skin: Color, sp_name: String, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var rx := 6.8 * s
	var ry := 7.8 * s
	# Sculpted adult jaw & cranium
	var head_pts: Array = [
		hd + Vector2(0.0, -ry),
		hd + Vector2(rx * 0.98, -ry * 0.28),
		hd + Vector2(rx * 0.72, ry * 0.58),
		hd + Vector2(0.0, ry * 1.02),
		hd + Vector2(-rx * 0.72, ry * 0.58),
		hd + Vector2(-rx * 0.98, -ry * 0.28),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(head_pts, 4, true), skin, ow)

	# Anthro ears / muzzle when furries_enabled is ON
	if sp_name != "human":
		_draw_anthro_head_features(canvas, rig, sp_name, skin, profile.hair_color, ow)

	# Warm cheek blush tied to arousal / scene stage
	var blush_a := clampf(0.08 + rig.arousal * 0.20, 0.0, 0.28)
	if rig.expression in ["flushed", "pleasure", "edge", "climax"]:
		blush_a = maxf(blush_a, 0.22)
	var blush_col := Color(0.90, 0.38, 0.44, blush_a)

	if rig.view_angle == "front":
		canvas.draw_circle(hd + Vector2(-3.2 * s, 1.8 * s), 2.0 * s, blush_col)
		canvas.draw_circle(hd + Vector2(3.2 * s, 1.8 * s), 2.0 * s, blush_col)
		for side in [-1.0, 1.0]:
			_draw_eye(canvas, hd + Vector2(side * 2.7 * s, -0.6 * s), s, rig.blink, rig.expression, side)
		# Nose bridge
		canvas.draw_line(hd + Vector2(0.0, -0.2 * s), hd + Vector2(0.3 * s, 1.9 * s), skin.darkened(0.28), maxf(0.9, 1.0 * s))
		_draw_mouth(canvas, hd + Vector2(0.0, 4.0 * s), s, rig.expression, 0.0)
	else:
		# Side / 3/4 expressive adult face
		canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(f * 2.2 * s, 1.4 * s), 2.2 * s, 1.1 * s, 0.0, 10), blush_col)
		_draw_eye(canvas, hd + Vector2(f * 2.9 * s, -0.9 * s), s, rig.blink, rig.expression, f)
		# Subtle refined nose bridge
		var nose := PackedVector2Array([
			hd + Vector2(f * 5.4 * s, -0.6 * s),
			hd + Vector2(f * 6.4 * s, 1.2 * s),
			hd + Vector2(f * 5.4 * s, 1.8 * s),
		])
		canvas.draw_polyline(nose, skin.darkened(0.28), maxf(0.45, 0.95 * s * outline_zoom_inv), true)
		_draw_mouth(canvas, hd + Vector2(f * 3.8 * s, 3.8 * s), s, rig.expression, f)

static func _draw_eye(canvas: CanvasItem, pos: Vector2, s: float, blink: float, expr: String, dir: float) -> void:
	var closed := blink > 0.5 or expr == "climax"
	var half_w := 1.65 * s
	var brow_y := -2.0 * s + (0.5 * s if expr in ["pleasure", "edge", "climax", "strain"] else 0.0)
	# Curved eyebrow
	canvas.draw_line(pos + Vector2(-half_w, brow_y), pos + Vector2(half_w, brow_y - 0.35 * s * dir), Color(0.16, 0.11, 0.09), maxf(0.35, 0.95 * s * outline_zoom_inv))
	if closed:
		# Soft curved closed eyelid (natural pleasure / climax / blink)
		var arc := PackedVector2Array([
			pos + Vector2(-half_w, 0.0),
			pos + Vector2(0.0, 0.75 * s),
			pos + Vector2(half_w, 0.0),
		])
		canvas.draw_polyline(arc, Color(0.12, 0.08, 0.09), maxf(1.1, 1.3 * s), true)
		return
	# Sclera + iris + pupil + crisp catchlight
	var half_h := (0.75 if expr in ["pleasure", "edge"] else 1.05) * s
	canvas.draw_colored_polygon(_ellipse_poly(pos, half_w, half_h, 0.0, 10), Color(0.96, 0.95, 0.96))
	canvas.draw_circle(pos + Vector2(dir * 0.25 * s, 0.0), half_h * 0.78, Color(0.24, 0.42, 0.54))
	canvas.draw_circle(pos + Vector2(dir * 0.28 * s, 0.0), half_h * 0.44, Color(0.08, 0.08, 0.10))
	canvas.draw_circle(pos + Vector2(dir * 0.45 * s, -half_h * 0.35), maxf(0.45, 0.36 * s), Color(1.0, 1.0, 1.0, 0.92))
	# Upper lash line
	canvas.draw_line(pos + Vector2(-half_w, -half_h * 0.5), pos + Vector2(half_w, -half_h * 0.6), Color(0.10, 0.07, 0.08), maxf(0.35, 1.05 * s * outline_zoom_inv))

static func _draw_mouth(canvas: CanvasItem, pos: Vector2, s: float, expr: String, f: float) -> void:
	var lip := Color(0.76, 0.34, 0.38)
	if expr == "climax" or expr == "edge" or expr == "pleasure":
		# Softly parted lips (tasteful adult expression, never cartoonish)
		var open_h := (1.05 if expr == "climax" else 0.78) * s
		canvas.draw_colored_polygon(_ellipse_poly(pos, 1.85 * s, open_h, 0.0, 10), Color(0.32, 0.10, 0.14))
		var rim := _ellipse_poly(pos, 1.95 * s, open_h * 1.05, 0.0, 10)
		rim.append(rim[0])
		canvas.draw_polyline(rim, lip, maxf(0.35, 0.95 * s * outline_zoom_inv), true)
	elif expr == "strain":
		canvas.draw_line(pos + Vector2(-1.8 * s, 0.2 * s), pos + Vector2(1.8 * s, -0.3 * s), lip.darkened(0.2), maxf(1.1, 1.2 * s))
	else:
		var pts := PackedVector2Array([
			pos + Vector2(-1.9 * s, -0.2 * s),
			pos + Vector2(0.0, 0.45 * s),
			pos + Vector2(1.9 * s, -0.2 * s),
		])
		canvas.draw_polyline(pts, lip, maxf(0.35, 1.05 * s * outline_zoom_inv), true)

static func _draw_hair_back(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var col := profile.hair_color.darkened(0.14)
	if profile.hair_style == "long":
		var pts: Array = [
			hd + Vector2(-f * 5.0 * s, -6.5 * s),
			hd + Vector2(-f * 10.5 * s, 4.0 * s),
			hd + Vector2(-f * 9.0 * s, 19.0 * s),
			hd + Vector2(-f * 1.5 * s, 17.0 * s),
			hd + Vector2(f * 3.0 * s, 4.0 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), col, ow * 0.85)
	elif profile.hair_style == "ponytail":
		var sway := sin(rig.breath * PI) * 2.2 * s
		var pts: Array = [
			hd + Vector2(-f * 5.5 * s, -3.5 * s),
			hd + Vector2(-f * 13.5 * s, -1.0 * s + sway),
			hd + Vector2(-f * 15.0 * s, 11.5 * s + sway),
			hd + Vector2(-f * 9.5 * s, 13.5 * s),
			hd + Vector2(-f * 6.0 * s, 2.5 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), col, ow * 0.85)

static func _draw_hair_front(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var col := profile.hair_color
	var crown: Array = [
		hd + Vector2(-7.8 * s, -1.5 * s),
		hd + Vector2(-6.2 * s, -8.5 * s),
		hd + Vector2(0.0, -10.0 * s),
		hd + Vector2(6.5 * s, -8.2 * s),
		hd + Vector2(7.6 * s, -2.0 * s),
		hd + Vector2(f * 3.2 * s, -4.8 * s),
		hd + Vector2(-f * 3.8 * s, -4.2 * s),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(crown, 4, true), col, ow * 0.85)
	# Subtle specular hair highlight
	canvas.draw_line(hd + Vector2(-3.5 * s, -7.2 * s), hd + Vector2(3.5 * s, -7.2 * s), col.lightened(0.28), maxf(1.0, 1.3 * s))

static func _draw_anthro_head_features(canvas: CanvasItem, rig: CharacterRig, sp_name: String, skin: Color, hair: Color, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var ear_h := 14.0 * s if sp_name == "bunny" else 8.5 * s
	var ear_pts: Array = [
		hd + Vector2(-f * 2.5 * s, -7.0 * s),
		hd + Vector2(-f * 5.0 * s, -7.0 * s - ear_h),
		hd + Vector2(f * 1.2 * s, -7.2 * s),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(ear_pts, 3, true), skin, ow * 0.85)
	if sp_name in ["wolf", "fox", "dragon"]:
		var muz := _ellipse_poly(hd + Vector2(f * 6.5 * s, 2.0 * s), 4.0 * s, 2.6 * s, 0.0, 12)
		draw_shaded_poly(canvas, muz, skin.lightened(0.08), ow * 0.8)

static func _draw_anthro_tail(canvas: CanvasItem, rig: CharacterRig, sp_name: String, skin: Color, hair: Color, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var tr: Vector2 = rig.bones["tail_root"]
	if sp_name == "bunny":
		draw_shaded_poly(canvas, _ellipse_poly(tr + Vector2(-f * 3.0 * s, 0.0), 4.2 * s, 4.2 * s, 0.0, 12), skin.lightened(0.18), ow * 0.8)
	else:
		var pts: Array = [
			tr,
			tr + Vector2(-f * 9.0 * s, -3.0 * s),
			tr + Vector2(-f * 17.0 * s, 4.0 * s),
			tr + Vector2(-f * 11.0 * s, 8.0 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), skin.lerp(hair, 0.35), ow * 0.85)

static func _draw_weapon(canvas: CanvasItem, hand: Vector2, f: float, s: float, wid: String, flash: float) -> void:
	var len_w := 14.0 * s if wid == "pistol" else (24.0 * s if wid == "shotgun" else 20.0 * s)
	var gun_col := Color(0.20, 0.22, 0.25)
	canvas.draw_line(hand, hand + Vector2(f * len_w, -1.2 * s), gun_col, 3.6 * s)
	canvas.draw_line(hand + Vector2(f * 3.0 * s, 0.0), hand + Vector2(f * 2.0 * s, 4.5 * s), gun_col.darkened(0.2), 2.8 * s)
	if flash > 0.0:
		var muzzle := hand + Vector2(f * (len_w + 3.0 * s), -1.2 * s)
		canvas.draw_circle(muzzle, 5.5 * s, Color(1.0, 0.86, 0.38, 0.92))
		canvas.draw_circle(muzzle, 9.0 * s, Color(1.0, 0.56, 0.16, 0.45))

# High-craft rotting undead rig renderer (combat-only!).
static func _draw_undead_rig(canvas: CanvasItem, rig: CharacterRig) -> void:
	var s := rig.scale
	var f := rig.facing
	var rot_skin := Color(0.42, 0.48, 0.37) if rig.undead_kind == "shambler" else (Color(0.48, 0.42, 0.39) if rig.undead_kind == "runner" else Color(0.36, 0.40, 0.34))
	var rag := Color(0.22, 0.20, 0.19)
	var ow := 1.45 * s

	# Back arm & leg
	draw_shaded_limb(canvas, rig.bones["shoulder_l"], rig.bones["elbow_l"], 3.4 * s, 2.8 * s, rot_skin.darkened(0.15), ow)
	draw_shaded_limb(canvas, rig.bones["elbow_l"], rig.bones["hand_l"], 2.7 * s, 2.0 * s, rot_skin.darkened(0.18), ow)
	draw_shaded_limb(canvas, rig.bones["hip_l"], rig.bones["knee_l"], 4.8 * s, 3.6 * s, rag.darkened(0.12), ow)
	draw_shaded_limb(canvas, rig.bones["knee_l"], rig.bones["foot_l"], 3.4 * s, 2.4 * s, rot_skin.darkened(0.15), ow)

	# Hunched gaunt torso with torn rags & exposed rib shading
	draw_shaded_limb(canvas, rig.bones["pelvis"], rig.bones["chest"], 6.8 * s, 7.6 * s, rag, ow, 1.0 * s)
	var sp: Vector2 = rig.bones["spine"]
	canvas.draw_line(sp + Vector2(-2.0 * s, -2.0 * s), sp + Vector2(3.5 * s, -1.0 * s), Color(0.76, 0.72, 0.62, 0.65), 1.4 * s)
	canvas.draw_line(sp + Vector2(-2.0 * s, 1.0 * s), sp + Vector2(3.0 * s, 2.0 * s), Color(0.76, 0.72, 0.62, 0.65), 1.4 * s)

	# Front leg
	draw_shaded_limb(canvas, rig.bones["hip_r"], rig.bones["knee_r"], 5.0 * s, 3.7 * s, rag, ow)
	draw_shaded_limb(canvas, rig.bones["knee_r"], rig.bones["foot_r"], 3.5 * s, 2.4 * s, rot_skin, ow)

	# Gaunt rotting head + sickly glowing eye + slack jaw
	var hd: Vector2 = rig.bones["head"]
	draw_shaded_poly(canvas, _ellipse_poly(hd, 6.2 * s, 7.0 * s, f * 0.16, 14), rot_skin, ow)
	canvas.draw_circle(hd + Vector2(f * 3.0 * s, -0.8 * s), 1.4 * s, Color(0.88, 0.96, 0.36))
	canvas.draw_circle(hd + Vector2(f * 3.0 * s, -0.8 * s), 2.8 * s, Color(0.75, 0.92, 0.24, 0.28))
	canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(f * 3.8 * s, 3.6 * s), 2.2 * s, 1.6 * s, 0.0, 10), Color(0.24, 0.08, 0.08))

	# Front reaching claw arm
	draw_shaded_limb(canvas, rig.bones["shoulder_r"], rig.bones["elbow_r"], 3.5 * s, 2.8 * s, rot_skin, ow)
	draw_shaded_limb(canvas, rig.bones["elbow_r"], rig.bones["hand_r"], 2.8 * s, 2.1 * s, rot_skin, ow)
