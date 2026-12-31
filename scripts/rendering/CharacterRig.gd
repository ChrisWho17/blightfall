extends RefCounted
class_name CharacterRig

# v0.4.1 High-Craft 2D Skeletal Rig:
# - 17 primary bones + 10 secondary anatomical anchors (including vagina_target)
# - Analytical 2-bone IK with exact bone-length preservation (zero detached limbs!)
# - Tapered anatomical limb shapes (thigh -> knee -> calf bulge -> ankle; deltoid -> elbow -> wrist)
# - Seamless overlapping joint caps (no hard black divider lines across shoulders/elbows/hips/knees!)
# - Upright natural Creator stance in Front / 3/4 / Side views with proper chest->waist->hip taper
# - Readable adult faces (sclera, iris, pupil, catchlight, lashes, nose hint, shaded lips)
# - Pelvis-anchored genitals with occlusion-based penetration depth & single-engaged-cock rule

const PRIMARY_BONES: Array[String] = [
	"pelvis", "spine", "chest", "neck", "head",
	"shoulder_l", "elbow_l", "hand_l",
	"shoulder_r", "elbow_r", "hand_r",
	"hip_l", "knee_l", "foot_l",
	"hip_r", "knee_r", "foot_r",
]

const SECONDARY_ANCHORS: Array[String] = [
	"bust_l", "bust_r", "butt", "belly", "cock_base", "cock_tip", "balls", "vagina_target", "hair_root", "tail_root"
]

static var outline_zoom_inv: float = 1.0
static var debug_draw_bones: bool = false

var bones: Dictionary = {}
var bone_lengths: Dictionary = {} # exact expected segment lengths for automated verification
var facing: float = 1.0
var scale: float = 1.0
var view_angle: String = "side" # "side" | "three_quarter" | "front"
var expression: String = "calm"
var blink: float = 0.0
var breath: float = 0.0
var arousal: float = 0.0
var is_undead: bool = false
var undead_kind: String = "shambler"
var is_giver_engaged: bool = false
var penetration_entry: Vector2 = Vector2.ZERO
var custom_front_dir: Vector2 = Vector2.ZERO

func _init() -> void:
	for b in PRIMARY_BONES:
		bones[b] = Vector2.ZERO
	for s in SECONDARY_ANCHORS:
		bones[s] = Vector2.ZERO

func bone_count() -> int:
	return PRIMARY_BONES.size()

func get_bone(bname: String) -> Vector2:
	return bones.get(bname, Vector2.ZERO)

# Analytical 2-bone Law-of-Cosines IK solver — strictly preserves l1 and l2!
static func solve_2bone_ik(root: Vector2, target: Vector2, l1: float, l2: float, bend_sign: float = 1.0) -> Dictionary:
	var to_t := target - root
	var dist := to_t.length()
	var min_d := maxf(0.5, absf(l1 - l2) + 0.3)
	var max_d := maxf(min_d + 0.1, (l1 + l2) - 0.12)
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

# Anatomically sculpted tapered limb polygon (e.g. wide thigh -> narrow knee, or gastrocnemius calf bulge -> slender ankle).
static func build_anatomical_limb(
	a: Vector2,
	b: Vector2,
	r_a: float,
	r_b: float,
	mid_pos: float = 0.45,
	bulge_front: float = 0.15,
	bulge_back: float = 0.25
) -> PackedVector2Array:
	var d := b - a
	var length := maxf(1.0, d.length())
	var dir := d / length
	var perp := Vector2(-dir.y, dir.x)
	var m1 := a.lerp(b, mid_pos)
	var m2 := a.lerp(b, minf(0.82, mid_pos + 0.28))
	var r_m1 := lerpf(r_a, r_b, mid_pos)
	var r_m2 := lerpf(r_a, r_b, minf(0.82, mid_pos + 0.28))
	var ctrl: Array = [
		a - dir * (r_a * 0.45),
		a + perp * (r_a * 0.94),
		m1 + perp * (r_m1 * (1.0 + bulge_front)),
		m2 + perp * (r_m2 * 0.92),
		b + perp * (r_b * 0.92),
		b + dir * (r_b * 0.48),
		b - perp * (r_b * 0.92),
		m2 - perp * (r_m2 * (0.94 + bulge_back * 0.4)),
		m1 - perp * (r_m1 * (1.0 + bulge_back)),
		a - perp * (r_a * 0.94),
	]
	return sample_catmull_rom(ctrl, 4, true)

# Draw a smooth 2-tone + rim-lit polygon with crisp outline.
static func draw_shaded_poly(
	canvas: CanvasItem,
	poly: PackedVector2Array,
	base_col: Color,
	outline_w: float = 1.4,
	light_dir: Vector2 = Vector2(-0.50, -0.86),
	outline_col: Color = Color(0.11, 0.07, 0.08, 0.90)
) -> void:
	if poly.size() < 3:
		return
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
	var shadow_col := base_col.darkened(0.22)
	shadow_col.r = clampf(shadow_col.r + 0.025, 0.0, 1.0)
	var rim_col := base_col.lightened(0.15)
	for i in poly.size():
		var t := clampf(((poly[i] - c).dot(light_dir) - min_proj) / span, 0.0, 1.0)
		var col := shadow_col.lerp(base_col, smoothstep(0.0, 0.55, t))
		if t > 0.74:
			col = col.lerp(rim_col, (t - 0.74) / 0.26)
		cols[i] = col
	canvas.draw_polygon(poly, cols)
	if outline_w > 0.05:
		var loop := PackedVector2Array(poly)
		loop.append(poly[0])
		canvas.draw_polyline(loop, outline_col, outline_w, true)

# Draw a connected 2-segment limb (e.g. thigh+calf or upper_arm+forearm) with seamless joint blending!
static func draw_connected_limb(
	canvas: CanvasItem,
	root: Vector2,
	joint: Vector2,
	end_pt: Vector2,
	r_root: float,
	r_joint: float,
	r_end: float,
	col_upper: Color,
	col_lower: Color,
	ow: float,
	is_leg: bool = false
) -> void:
	var p_up := build_anatomical_limb(root, joint, r_root, r_joint, 0.42, 0.16 if is_leg else 0.10, 0.22 if is_leg else 0.08)
	var p_lo := build_anatomical_limb(joint, end_pt, r_joint * 0.96, r_end, 0.34 if is_leg else 0.30, 0.06, 0.34 if is_leg else 0.14)
	draw_shaded_poly(canvas, p_up, col_upper, ow)
	draw_shaded_poly(canvas, p_lo, col_lower, ow)
	# Seamless overlapping joint cap hides internal dark seam between upper & lower segments!
	if col_upper.is_equal_approx(col_lower):
		canvas.draw_circle(joint, r_joint * 0.88, col_upper)

# ==============================================================================
# POSE BUILDERS — Upright Creator Stance + Platformer + Collapsed + Undead
# ==============================================================================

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
	rig.scale = scale_mult * clampf(profile.height_scale(), 0.88, 1.15)
	rig.view_angle = p_view
	rig.breath = sin(anim_time * 2.3) * 0.5 + 0.5
	var blink_cyc := fmod(anim_time, 3.8)
	rig.blink = 1.0 if (blink_cyc > 3.62 and blink_cyc < 3.76) else 0.0
	var s := rig.scale
	var f := rig.facing

	var leg_u := 19.5 * s
	var leg_l := 19.5 * s
	var torso_l1 := 12.0 * s # pelvis -> spine
	var torso_l2 := 12.5 * s # spine -> chest
	var neck_l := 4.6 * s
	var head_l := 6.6 * s
	var arm_u := 13.8 * s
	var arm_l := 13.2 * s

	rig.bone_lengths = {
		"leg_u": leg_u, "leg_l": leg_l, "arm_u": arm_u, "arm_l": arm_l,
		"neck_l": neck_l, "head_l": head_l,
	}

	if collapsed:
		rig.expression = "strain"
		rig.blink = 0.75
		var gy := foot_pos.y - 3.5 * s
		var pel := Vector2(foot_pos.x - f * 6.0 * s, gy - 5.0 * s)
		var sp := pel + Vector2(f * torso_l1, -1.5 * s)
		var ch := sp + Vector2(f * torso_l2, -1.5 * s)
		var nk := ch + Vector2(f * neck_l, -0.5 * s)
		var hd := nk + Vector2(f * head_l, 0.8 * s)
		rig.bones["pelvis"] = pel; rig.bones["spine"] = sp; rig.bones["chest"] = ch; rig.bones["neck"] = nk; rig.bones["head"] = hd
		rig.bones["hip_l"] = pel + Vector2(-f * 1.5 * s, -1.5 * s)
		rig.bones["hip_r"] = pel + Vector2(f * 1.5 * s, 1.5 * s)
		var lk := solve_2bone_ik(rig.bones["hip_l"], Vector2(pel.x - f * 33.0 * s, gy), leg_u, leg_l, -f)
		var rk := solve_2bone_ik(rig.bones["hip_r"], Vector2(pel.x - f * 26.0 * s, gy + 1.0 * s), leg_u, leg_l, -f)
		rig.bones["knee_l"] = lk["joint"]; rig.bones["foot_l"] = lk["end"]
		rig.bones["knee_r"] = rk["joint"]; rig.bones["foot_r"] = rk["end"]
		rig.bones["shoulder_l"] = ch + Vector2(-f * 1.5 * s, -3.0 * s)
		rig.bones["shoulder_r"] = ch + Vector2(f * 1.5 * s, 2.5 * s)
		var la := solve_2bone_ik(rig.bones["shoulder_l"], ch + Vector2(f * 14.0 * s, 6.0 * s), arm_u, arm_l, f)
		var ra := solve_2bone_ik(rig.bones["shoulder_r"], ch + Vector2(f * 8.0 * s, 7.5 * s), arm_u, arm_l, f)
		rig.bones["elbow_l"] = la["joint"]; rig.bones["hand_l"] = la["end"]
		rig.bones["elbow_r"] = ra["joint"]; rig.bones["hand_r"] = ra["end"]
		_compute_secondary_anchors(rig, profile, jiggle)
		return rig

	var is_run := anim_state == "run"
	var run_cyc := anim_time * 9.5 if is_run else anim_time * 2.0
	var stride := 15.5 * s if is_run else 0.0
	var bob := absf(sin(run_cyc)) * 2.8 * s if is_run else sin(anim_time * 2.3) * 0.55 * s
	var crouch_drop := 8.5 * s if anim_state == "crouch" else 0.0
	var lean := (0.12 if is_run else 0.0) * f

	# Upright, graceful standing height (NO squatty knees!)
	var slack := 0.05 * s if p_view == "front" else 0.16 * s
	var pel_y := foot_pos.y - (leg_u + leg_l - slack) + bob + crouch_drop
	var pel := Vector2(foot_pos.x, pel_y)
	var sp := pel + Vector2(sin(lean) * torso_l1, -cos(lean) * torso_l1)
	var ch := sp + Vector2(sin(lean) * torso_l2, -cos(lean) * torso_l2 - rig.breath * 0.65 * s)
	var nk := ch + Vector2(f * 0.4 * s, -neck_l)
	var hd := nk + Vector2(f * 0.3 * s, -head_l)

	rig.bones["pelvis"] = pel
	rig.bones["spine"] = sp
	rig.bones["chest"] = ch
	rig.bones["neck"] = nk
	rig.bones["head"] = hd

	# Clean hip & shoulder anchor placement per view_angle so shoulders connect naturally to torso!
	var hip_w_mult := 0.88 if profile.sex_anatomy == "male" else (0.94 + profile.hips * 0.28)
	var sh_w_mult := 1.14 if profile.sex_anatomy == "male" else 0.96
	var hip_spread := (5.8 * hip_w_mult) * s if p_view == "front" else ((3.6 * hip_w_mult) * s if p_view == "three_quarter" else 1.4 * s)
	var sh_spread := (8.4 * sh_w_mult) * s if p_view == "front" else ((5.8 * sh_w_mult) * s if p_view == "three_quarter" else 1.6 * s)

	rig.bones["hip_l"] = pel + Vector2(-hip_spread, 0.5 * s)
	rig.bones["hip_r"] = pel + Vector2(hip_spread, 0.5 * s)
	rig.bones["shoulder_l"] = ch + Vector2(-sh_spread, 1.0 * s)
	rig.bones["shoulder_r"] = ch + Vector2(sh_spread, 1.0 * s)

	# Upright feet with tiny natural knee soften (never bent into a squat!)
	var lf_t: Vector2
	var rf_t: Vector2
	if p_view == "front":
		lf_t = Vector2(foot_pos.x - hip_spread * 0.95, foot_pos.y)
		rf_t = Vector2(foot_pos.x + hip_spread * 0.95, foot_pos.y)
	elif p_view == "three_quarter":
		lf_t = Vector2(foot_pos.x - hip_spread * 1.15, foot_pos.y - 0.5 * s)
		rf_t = Vector2(foot_pos.x + hip_spread * 0.85, foot_pos.y)
	else:
		lf_t = Vector2(foot_pos.x - f * 2.5 * s + sin(run_cyc) * stride, foot_pos.y - (maxf(0.0, -cos(run_cyc)) * 6.5 * s if is_run else 0.0))
		rf_t = Vector2(foot_pos.x + f * 2.5 * s - sin(run_cyc) * stride, foot_pos.y - (maxf(0.0, cos(run_cyc)) * 6.5 * s if is_run else 0.0))
	if anim_state == "jump":
		lf_t = pel + Vector2(-f * 5.0 * s, (leg_u + leg_l) * 0.75)
		rf_t = pel + Vector2(f * 7.0 * s, (leg_u + leg_l) * 0.68)

	var kb_l := 0.08 if p_view == "front" else -f
	var kb_r := -0.08 if p_view == "front" else -f
	var ik_ll := solve_2bone_ik(rig.bones["hip_l"], lf_t, leg_u, leg_l, kb_l)
	var ik_rl := solve_2bone_ik(rig.bones["hip_r"], rf_t, leg_u, leg_l, kb_r)
	rig.bones["knee_l"] = ik_ll["joint"]; rig.bones["foot_l"] = ik_ll["end"]
	rig.bones["knee_r"] = ik_rl["joint"]; rig.bones["foot_r"] = ik_rl["end"]

	# Relaxed natural hanging arms in Creator (front & 3/4), aiming stance in platformer side view
	var lh_t: Vector2
	var rh_t: Vector2
	if p_view == "front":
		var sway := sin(anim_time * 1.6) * 0.8 * s
		lh_t = rig.bones["shoulder_l"] + Vector2(-3.2 * s - sway, (arm_u + arm_l) * 0.94)
		rh_t = rig.bones["shoulder_r"] + Vector2(3.2 * s + sway, (arm_u + arm_l) * 0.94)
	elif p_view == "three_quarter":
		# Swap shoulder_l (far, front-right) & shoulder_r (near, back-left) so near arm frames torso cleanly!
		rig.bones["shoulder_l"] = ch + Vector2(f * sh_spread * 0.88, 1.0 * s)
		rig.bones["shoulder_r"] = ch + Vector2(-f * sh_spread * 0.95, 1.0 * s)
		var sway := sin(anim_time * 1.6) * 0.7 * s
		lh_t = rig.bones["shoulder_l"] + Vector2(f * 2.5 * s, (arm_u + arm_l) * 0.92)
		rh_t = rig.bones["shoulder_r"] + Vector2(-f * 2.6 * s + sway, (arm_u + arm_l) * 0.93)
	else:
		lh_t = ch + Vector2(f * 17.0 * s, 3.0 * s + sin(run_cyc) * 1.5 * s)
		rh_t = ch + Vector2(f * 11.0 * s, 5.5 * s - sin(run_cyc) * 1.2 * s)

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

	# Compute local torso up & forward basis so breasts/butt/groin ALWAYS stay locked to the torso orientation!
	var up := (ch - pel).normalized() if (ch - pel).length_squared() > 0.01 else Vector2(0.0, -1.0)
	var perp := Vector2(-up.y, up.x)
	var fwd := rig.custom_front_dir if rig.custom_front_dir.length_squared() > 0.01 else (perp if (perp.x * f >= 0.0) else -perp)

	if rig.view_angle == "front":
		var spread := 4.4 * s
		rig.bones["bust_l"] = ch + Vector2(-spread, 4.6 * s) + jb * (0.25 * s)
		rig.bones["bust_r"] = ch + Vector2(spread, 4.6 * s) + jb * (0.25 * s)
	elif rig.view_angle == "three_quarter":
		# Both breasts clearly on the FRONT of the chest in 3/4 view!
		rig.bones["bust_l"] = ch + Vector2(f * 3.8 * s, 4.6 * s) + jb * (0.25 * s)
		rig.bones["bust_r"] = ch + Vector2(f * 0.2 * s, 4.8 * s) + jb * (0.25 * s)
	else:
		var fwd_off := (4.0 + profile.bust * 2.6) * s
		rig.bones["bust_l"] = ch + fwd * (fwd_off * 0.85) - up * (4.2 * s) + jb * (0.25 * s)
		rig.bones["bust_r"] = ch + fwd * fwd_off - up * (4.5 * s) + jb * (0.28 * s)

	rig.bones["butt"] = pel - fwd * ((4.2 + profile.butt * 3.8) * s) - up * (1.8 * s) + jbu * (0.24 * s)
	rig.bones["belly"] = sp.lerp(pel, 0.55) + fwd * ((3.0 + profile.belly_size() * 7.2) * s) + jbe * (0.20 * s)

	# Pelvis-anchored genital points (ALWAYS attached to pelvis!)
	rig.bones["vagina_target"] = pel - up * (3.6 * s) + fwd * (1.0 * s)
	rig.bones["cock_base"] = pel - up * (3.2 * s) + fwd * (2.6 * s)
	var c_len := (5.5 + profile.cock_length_in * 0.95) * s * (0.55 + rig.arousal * 0.45)
	# Resting/unengaged cock hangs naturally downward/forward from pelvis (never floating horizontally across torso!)
	var rest_dir := (fwd * 0.55 - up * 0.85).normalized()
	rig.bones["cock_tip"] = rig.bones["cock_base"] + rest_dir * c_len
	rig.bones["balls"] = pel - up * (5.8 * s) + fwd * (1.2 * s) + jba * (0.24 * s)
	rig.bones["hair_root"] = hd + up * (4.5 * s)
	rig.bones["tail_root"] = pel - fwd * (5.5 * s)

static func build_undead_pose(kind: String, foot_pos: Vector2, p_facing: float, anim_state: String, anim_time: float) -> CharacterRig:
	var rig := CharacterRig.new()
	rig.is_undead = true
	rig.undead_kind = kind
	rig.facing = 1.0 if p_facing >= 0.0 else -1.0
	var s := 1.16 if kind == "brute" else (0.94 if kind == "runner" else 1.0)
	rig.scale = s
	var f := rig.facing
	var cyc := anim_time * (10.5 if kind == "runner" else 5.2)
	var stride := (15.0 if kind == "runner" else 8.5) * s
	var hunch := 0.40 if kind == "shambler" else (0.50 if kind == "runner" else 0.32)
	var pel := Vector2(foot_pos.x, foot_pos.y - 34.0 * s + absf(sin(cyc)) * 2.2 * s)
	var sp := pel + Vector2(f * sin(hunch) * 12.0 * s, -cos(hunch) * 12.0 * s)
	var ch := sp + Vector2(f * sin(hunch + 0.12) * 13.0 * s, -cos(hunch + 0.12) * 13.0 * s)
	var nk := ch + Vector2(f * 4.0 * s, -3.5 * s)
	var hd := nk + Vector2(f * 4.2 * s, -4.5 * s + sin(cyc * 0.5) * 1.2 * s)
	rig.bones["pelvis"] = pel; rig.bones["spine"] = sp; rig.bones["chest"] = ch; rig.bones["neck"] = nk; rig.bones["head"] = hd
	rig.bones["hip_l"] = pel + Vector2(-f * 1.5 * s, 1.0 * s); rig.bones["hip_r"] = pel + Vector2(f * 1.5 * s, 1.0 * s)
	rig.bones["shoulder_l"] = ch + Vector2(-f * 1.5 * s, 1.0 * s); rig.bones["shoulder_r"] = ch + Vector2(f * 1.5 * s, 1.0 * s)
	var lf := Vector2(foot_pos.x + sin(cyc) * stride, foot_pos.y)
	var rf := Vector2(foot_pos.x - sin(cyc) * stride, foot_pos.y)
	var ik_l := solve_2bone_ik(rig.bones["hip_l"], lf, 18.0 * s, 18.0 * s, -f)
	var ik_r := solve_2bone_ik(rig.bones["hip_r"], rf, 18.0 * s, 18.0 * s, -f)
	rig.bones["knee_l"] = ik_l["joint"]; rig.bones["foot_l"] = ik_l["end"]
	rig.bones["knee_r"] = ik_r["joint"]; rig.bones["foot_r"] = ik_r["end"]
	var reach := 23.0 * s if anim_state in ["lunge", "grab"] else 18.0 * s
	var la := solve_2bone_ik(rig.bones["shoulder_l"], ch + Vector2(f * reach, -2.0 * s + sin(cyc) * 2.5 * s), 13.5 * s, 13.5 * s, f)
	var ra := solve_2bone_ik(rig.bones["shoulder_r"], ch + Vector2(f * (reach - 3.0 * s), 3.5 * s - sin(cyc) * 2.5 * s), 13.5 * s, 13.5 * s, f)
	rig.bones["elbow_l"] = la["joint"]; rig.bones["hand_l"] = la["end"]
	rig.bones["elbow_r"] = ra["joint"]; rig.bones["hand_r"] = ra["end"]
	return rig

# ==============================================================================
# RENDERING — Seamless tapered anatomy, expressive readable faces & occlusion
# ==============================================================================

static func draw_rig(
	canvas: CanvasItem,
	rig: CharacterRig,
	profile: BodyProfile,
	undress_stage: int = 0,
	weapon_id: String = "",
	muzzle_flash: float = 0.0,
	draw_layer: String = "all" # "all" | "back" | "body" | "penetration" | "front_arms"
) -> void:
	if rig.is_undead:
		_draw_undead_rig(canvas, rig)
		return
	var s := rig.scale
	var f := rig.facing
	var skin := profile.effective_skin_color()
	var skin_back := skin.darkened(0.10)
	var sp_name := profile.effective_species()
	var ow := maxf(0.32, 1.30 * minf(s, 1.45) * outline_zoom_inv)

	var thigh_r := (4.8 + profile.build * 1.9 + profile.hips * 1.5) * s
	var knee_r := (3.1 + profile.build * 0.9) * s
	var ankle_r := (1.9 + profile.build * 0.5) * s
	var arm_r := (2.9 + profile.build * 1.0 + profile.muscle * 0.9) * s
	var elbow_r := (2.2 + profile.build * 0.6) * s
	var wrist_r := (1.5 + profile.build * 0.4) * s

	var show_top := undress_stage == 0
	var show_bottom := undress_stage <= 1
	var show_undies := undress_stage <= 2
	var show_boots := undress_stage <= 1

	var top_col := profile.top_color
	var bot_col := profile.bottom_color
	var und_col := profile.underwear_color
	var boot_col := Color(0.18, 0.14, 0.12)

	if draw_layer == "all" or draw_layer == "back":
		_draw_hair_back(canvas, rig, profile, ow)
		if sp_name != "human":
			_draw_anthro_tail(canvas, rig, sp_name, skin, profile.hair_color, ow)
		# Far arm
		var sl_l := top_col if (show_top and profile.top_style in ["jacket", "hoodie", "tactical"]) else skin_back
		draw_connected_limb(canvas, rig.bones["shoulder_l"], rig.bones["elbow_l"], rig.bones["hand_l"], arm_r, elbow_r, wrist_r, sl_l, skin_back, ow, false)
		canvas.draw_circle(rig.bones["hand_l"], wrist_r * 1.15, skin_back)
		# Far leg
		var pt_l := bot_col if (show_bottom and profile.bottom_style != "skirt") else skin_back
		var cf_l := bot_col if (show_bottom and profile.bottom_style in ["jeans", "cargo"]) else skin_back
		draw_connected_limb(canvas, rig.bones["hip_l"], rig.bones["knee_l"], rig.bones["foot_l"], thigh_r, knee_r, ankle_r, pt_l, cf_l, ow, true)
		_draw_foot(canvas, rig.bones["foot_l"], f, s, boot_col if show_boots else skin_back, ow)

	if draw_layer == "all" or draw_layer == "body":
		# Sculpted torso (chest -> tapered waist -> hips)
		_draw_torso_and_butt(canvas, rig, profile, skin, ow)
		if show_undies:
			_draw_underwear(canvas, rig, profile, und_col, ow)
		if show_bottom:
			_draw_bottoms_pelvis(canvas, rig, profile, bot_col, ow)
		if show_top:
			_draw_top(canvas, rig, profile, top_col, ow)

		# Breasts cleanly seated on front of chest
		if profile.bust > 0.08:
			_draw_breasts(canvas, rig, profile, skin, show_top, top_col, show_undies, und_col, ow)

		# Unengaged resting genitals (only when NOT covered and NOT the engaged penetrating cock)
		if not show_bottom and not show_undies:
			if profile.has_vagina():
				_draw_vulva(canvas, rig, skin, ow)
			if profile.has_penis() and not rig.is_giver_engaged:
				_draw_cock_and_balls(canvas, rig, profile, skin, ow, false)

		# Near leg (with seamless hip overlap so thigh flows smoothly into hip!)
		var pt_r := bot_col if (show_bottom and profile.bottom_style != "skirt") else skin
		var cf_r := bot_col if (show_bottom and profile.bottom_style in ["jeans", "cargo"]) else skin
		draw_connected_limb(canvas, rig.bones["hip_r"], rig.bones["knee_r"], rig.bones["foot_r"], thigh_r, knee_r, ankle_r, pt_r, cf_r, ow, true)
		if not show_bottom:
			canvas.draw_circle(rig.bones["hip_r"], thigh_r * 0.82, pt_r)
		_draw_foot(canvas, rig.bones["foot_r"], f, s, boot_col if show_boots else skin, ow)

		# Connected neck extending cleanly from chest INTO head base (zero floating head gap!)
		var neck_top: Vector2 = rig.bones["head"].lerp(rig.bones["neck"], 0.25)
		var neck_poly := build_anatomical_limb(rig.bones["chest"], neck_top, 3.6 * s, 2.9 * s, 0.5, 0.0, 0.0)
		draw_shaded_poly(canvas, neck_poly, skin, ow * 0.8)

		_draw_head_and_face(canvas, rig, profile, skin, sp_name, ow)
		_draw_hair_front(canvas, rig, profile, ow)

	if draw_layer == "penetration":
		if profile.has_penis() and rig.is_giver_engaged:
			_draw_cock_and_balls(canvas, rig, profile, skin, ow, true)

	if draw_layer == "all" or draw_layer == "front_arms":
		var sl_r := top_col if (show_top and profile.top_style in ["jacket", "hoodie", "tactical"]) else skin
		draw_connected_limb(canvas, rig.bones["shoulder_r"], rig.bones["elbow_r"], rig.bones["hand_r"], arm_r, elbow_r, wrist_r, sl_r, skin, ow, false)
		# Seamless shoulder blend cap
		canvas.draw_circle(rig.bones["shoulder_r"], arm_r * 0.86, sl_r)
		canvas.draw_circle(rig.bones["hand_r"], wrist_r * 1.18, skin)
		if weapon_id != "" and rig.view_angle == "side":
			_draw_weapon(canvas, rig.bones["hand_r"], f, s, weapon_id, muzzle_flash)

	if debug_draw_bones and (draw_layer == "all" or draw_layer == "front_arms"):
		_draw_debug_skeleton(canvas, rig)

static func _draw_debug_skeleton(canvas: CanvasItem, rig: CharacterRig) -> void:
	var links := [
		["pelvis", "spine"], ["spine", "chest"], ["chest", "neck"], ["neck", "head"],
		["chest", "shoulder_l"], ["shoulder_l", "elbow_l"], ["elbow_l", "hand_l"],
		["chest", "shoulder_r"], ["shoulder_r", "elbow_r"], ["elbow_r", "hand_r"],
		["pelvis", "hip_l"], ["hip_l", "knee_l"], ["knee_l", "foot_l"],
		["pelvis", "hip_r"], ["hip_r", "knee_r"], ["knee_r", "foot_r"],
	]
	var lw := maxf(0.5, 1.4 * outline_zoom_inv)
	for lk in links:
		canvas.draw_line(rig.bones[lk[0]], rig.bones[lk[1]], Color(0.15, 0.96, 0.55, 0.9), lw)
	for b in PRIMARY_BONES:
		canvas.draw_circle(rig.bones[b], maxf(0.9, 2.4 * outline_zoom_inv), Color(1.0, 0.92, 0.20, 0.95))
	canvas.draw_circle(rig.bones["cock_base"], maxf(1.0, 2.8 * outline_zoom_inv), Color(1.0, 0.25, 0.55, 0.95))
	canvas.draw_circle(rig.bones["vagina_target"], maxf(1.0, 2.8 * outline_zoom_inv), Color(0.25, 0.72, 1.0, 0.95))

static func _draw_foot(canvas: CanvasItem, foot: Vector2, f: float, s: float, col: Color, ow: float) -> void:
	var poly := PackedVector2Array([
		foot + Vector2(-f * 2.4 * s, -2.0 * s),
		foot + Vector2(f * 5.2 * s, -0.8 * s),
		foot + Vector2(f * 5.8 * s, 1.8 * s),
		foot + Vector2(-f * 2.8 * s, 1.8 * s),
	])
	draw_shaded_poly(canvas, poly, col, ow * 0.85)

static func _draw_torso_and_butt(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, skin: Color, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var pel: Vector2 = rig.bones["pelvis"]
	var sp: Vector2 = rig.bones["spine"]
	var ch: Vector2 = rig.bones["chest"]
	var up := (ch - pel).normalized() if (ch - pel).length_squared() > 0.01 else Vector2(0.0, -1.0)
	var perp := Vector2(-up.y, up.x)
	var fwd := rig.custom_front_dir if rig.custom_front_dir.length_squared() > 0.01 else (perp if (perp.x * f >= 0.0) else -perp)

	if rig.view_angle == "front":
		var sh_w := (9.2 + profile.muscle * 2.4 + profile.build * 1.8) * s * (1.16 if profile.sex_anatomy == "male" else 0.94)
		var waist_w := (5.8 + profile.build * 2.4 + profile.belly_size() * 4.0) * s * (1.14 if profile.sex_anatomy == "male" else 0.82)
		var hip_w := (7.8 + profile.hips * 3.8 + profile.build * 1.8) * s * (0.86 if profile.sex_anatomy == "male" else 1.04)
		var pts: Array = [
			ch + Vector2(-sh_w, -1.2 * s),
			sp + Vector2(-waist_w, 0.5 * s),
			pel + Vector2(-hip_w, 1.2 * s),
			pel + Vector2(0.0, 5.8 * s),
			pel + Vector2(hip_w, 1.2 * s),
			sp + Vector2(waist_w, 0.5 * s),
			ch + Vector2(sh_w, -1.2 * s),
			ch + Vector2(0.0, -2.8 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 5, true), skin, ow)
	elif rig.view_angle == "three_quarter":
		# Flattering 3/4 hourglass taper: chest -> narrow waist -> curved hips/glute!
		var sh_f := (6.5 + profile.build * 1.4) * s
		var sh_b := (6.8 + profile.muscle * 1.5) * s
		var wa_f := (4.4 + profile.build * 1.6 + profile.belly_size() * 3.8) * s
		var wa_b := (4.2 + profile.build * 1.4) * s
		var hi_f := (5.8 + profile.hips * 2.2) * s
		var hi_b := (6.6 + profile.butt * 3.4 + profile.hips * 1.5) * s
		var pts: Array = [
			ch + Vector2(0.0, -2.6 * s),
			ch + Vector2(f * sh_f, -0.8 * s),
			sp + Vector2(f * wa_f, 0.5 * s),
			pel + Vector2(f * hi_f, 1.8 * s),
			pel + Vector2(0.0, 5.8 * s),
			pel + Vector2(-f * hi_b, 1.8 * s),
			sp + Vector2(-f * wa_b, 0.2 * s),
			ch + Vector2(-f * sh_b, -0.8 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 5, true), skin, ow)
	else:
		# Clean profile torso with graceful spinal arch & balanced glute curve
		var chest_d := (5.4 + profile.build * 1.5 + profile.muscle * 1.0) * s
		var waist_d := (4.2 + profile.build * 1.4) * s
		var belly_bump := (1.2 + profile.belly_size() * 7.2) * s
		var butt_d := (5.2 + profile.butt * 3.8 + profile.hips * 1.4) * s
		var pts: Array = [
			ch + up * 2.2 * s + fwd * (chest_d * 0.55),
			ch + fwd * chest_d,
			sp + fwd * (waist_d + belly_bump * 0.6),
			pel + fwd * (waist_d + belly_bump),
			pel - up * 4.8 * s,
			pel - fwd * butt_d - up * 1.0 * s,
			sp - fwd * (waist_d * 0.68),
			ch - fwd * (chest_d * 0.80),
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
	var r := (3.2 + profile.bust * 4.2) * s
	var col := top_col.lightened(0.04) if show_top else (und_col if show_undies else skin)
	var areola_col := skin.darkened(0.26).lerp(Color(0.76, 0.36, 0.42), 0.42 + rig.arousal * 0.22)
	var nipple_col := areola_col.darkened(0.18)

	if rig.view_angle == "front" or rig.view_angle == "three_quarter":
		# Draw far breast then near breast on the chest front!
		var sides := [-1.0, 1.0] if rig.view_angle == "front" else [1.0, -1.0]
		for side in sides:
			var bc: Vector2 = rig.bones["bust_l"] if side < 0.0 else rig.bones["bust_r"]
			var poly := _ellipse_poly(bc, r * 0.92, r * 1.02, side * 0.08, 16)
			draw_shaded_poly(canvas, poly, col, ow * 0.85)
			if not show_top and not show_undies:
				var nx: float = float(side) * r * 0.12 if rig.view_angle == "front" else f * r * 0.34
				var nip := bc + Vector2(nx, r * 0.16)
				canvas.draw_circle(nip, maxf(0.9, r * 0.23), areola_col)
				canvas.draw_circle(nip, maxf(0.5, r * 0.10), nipple_col)
	else:
		var bc: Vector2 = rig.bones["bust_r"]
		var b_dir := rig.custom_front_dir if rig.custom_front_dir.length_squared() > 0.01 else Vector2(f, 0.18).normalized()
		var b_perp := Vector2(-b_dir.y, b_dir.x)
		var pts: Array = [
			bc - b_dir * (r * 0.50) - b_perp * (r * 0.70),
			bc + b_dir * (r * 0.55) - b_perp * (r * 0.38),
			bc + b_dir * (r * 1.02),
			bc + b_dir * (r * 0.55) + b_perp * (r * 0.72),
			bc - b_dir * (r * 0.48) + b_perp * (r * 0.68),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), col, ow * 0.85)
		if not show_top and not show_undies:
			var nip := bc + b_dir * (r * 0.92)
			canvas.draw_circle(nip, maxf(0.85, r * 0.20), areola_col)
			canvas.draw_circle(nip + b_dir * (0.40 * s), maxf(0.45, r * 0.09), nipple_col)

static func _draw_vulva(canvas: CanvasItem, rig: CharacterRig, skin: Color, _ow: float) -> void:
	var s := rig.scale
	var vc: Vector2 = rig.bones["vagina_target"]
	var flush := skin.lerp(Color(0.82, 0.36, 0.46), 0.32 + rig.arousal * 0.40)
	canvas.draw_colored_polygon(_ellipse_poly(vc, 1.8 * s, 2.4 * s, 0.0, 12), flush)
	canvas.draw_line(vc + Vector2(0.0, -1.6 * s), vc + Vector2(0.0, 1.8 * s), flush.darkened(0.32), maxf(0.5, 0.9 * s * outline_zoom_inv))

# Draw penis anchored strictly to pelvis ("cock_base").
# When engaged=true, clips shaft cleanly at rig.penetration_entry so partial insertion is shown by occlusion!
static func _draw_cock_and_balls(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, skin: Color, ow: float, engaged: bool) -> void:
	var s := rig.scale
	var base: Vector2 = rig.bones["cock_base"]
	var tip: Vector2 = rig.penetration_entry if engaged else rig.bones["cock_tip"]
	var balls: Vector2 = rig.bones["balls"]
	var girth := (1.85 + profile.cock_girth_in * 0.28) * s
	var ball_r := (2.2 + profile.ball_size * 1.9) * s
	var shaft_col := skin.lerp(Color(0.86, 0.48, 0.52), 0.16 + rig.arousal * 0.22)
	var glans_col := shaft_col.lerp(Color(0.84, 0.36, 0.46), 0.42 + rig.arousal * 0.18)

	# Swaying shaded testicles anchored under pelvis
	draw_shaded_poly(canvas, _ellipse_poly(balls + Vector2(-ball_r * 0.3, 0.0), ball_r * 0.82, ball_r * 0.96, 0.1, 12), skin.darkened(0.08), ow * 0.75)
	draw_shaded_poly(canvas, _ellipse_poly(balls + Vector2(ball_r * 0.3, 0.2 * s), ball_r * 0.85, ball_r, -0.1, 12), skin, ow * 0.75)

	var delta := tip - base
	var exposed_len := delta.length()
	if exposed_len < 1.2 * s:
		# Fully buried inside receiver -> only base ring & balls visible!
		return
	var dir := delta / exposed_len
	if engaged:
		# Draw ONLY the exposed shaft up to penetration_entry (glans is occluded inside partner!)
		var shaft_poly := build_anatomical_limb(base, tip, girth * 1.02, girth * 0.94, 0.5, 0.02, 0.02)
		draw_shaded_poly(canvas, shaft_poly, shaft_col, ow * 0.8)
	else:
		var neck_pt := tip - dir * (girth * 1.0)
		if (neck_pt - base).length() > 0.8 * s:
			draw_shaded_poly(canvas, build_anatomical_limb(base, neck_pt, girth * 1.0, girth * 0.92, 0.5, 0.02, 0.02), shaft_col, ow * 0.8)
		var glans_poly := _ellipse_poly(tip - dir * (girth * 0.35), girth * 1.08, girth * 0.92, dir.angle(), 14)
		draw_shaded_poly(canvas, glans_poly, glans_col, ow * 0.8)

static func _draw_underwear(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, col: Color, ow: float) -> void:
	var s := rig.scale
	var pel: Vector2 = rig.bones["pelvis"]
	var w := (7.4 + profile.hips * 3.4) * s if rig.view_angle == "front" else (6.0 + profile.butt * 3.0) * s
	var pts: Array = [
		pel + Vector2(-w, -1.8 * s),
		pel + Vector2(w, -1.8 * s),
		pel + Vector2(w * 0.52, 4.8 * s),
		pel + Vector2(0.0, 5.8 * s),
		pel + Vector2(-w * 0.52, 4.8 * s),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(pts, 3, true), col, ow * 0.8)

static func _draw_bottoms_pelvis(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, col: Color, ow: float) -> void:
	var s := rig.scale
	var pel: Vector2 = rig.bones["pelvis"]
	var w := (8.0 + profile.hips * 3.6) * s if rig.view_angle == "front" else (6.4 + profile.butt * 3.2) * s
	var drop := 14.0 * s if profile.bottom_style == "skirt" else 7.2 * s
	var pts: Array = [
		pel + Vector2(-w, -2.2 * s),
		pel + Vector2(w, -2.2 * s),
		pel + Vector2(w * (1.14 if profile.bottom_style == "skirt" else 0.94), drop),
		pel + Vector2(-w * (1.14 if profile.bottom_style == "skirt" else 0.94), drop),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(pts, 3, true), col, ow * 0.85)

static func _draw_top(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, col: Color, ow: float) -> void:
	var s := rig.scale
	var ch: Vector2 = rig.bones["chest"]
	var sp: Vector2 = rig.bones["spine"]
	var pel: Vector2 = rig.bones["pelvis"]
	var hem := sp.lerp(pel, 0.22 if profile.top_style == "crop" else 0.82)
	var w_top := (9.2 + profile.muscle * 2.0) * s if rig.view_angle == "front" else (6.4 + profile.build * 1.6) * s
	var w_bot := (6.2 + profile.build * 2.2) * s if rig.view_angle == "front" else (4.8 + profile.build * 1.6) * s
	var pts: Array = [
		ch + Vector2(-w_top, -1.6 * s),
		ch + Vector2(w_top, -1.6 * s),
		hem + Vector2(w_bot, 0.0),
		hem + Vector2(-w_bot, 0.0),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(pts, 3, true), col, ow * 0.85)

static func _draw_head_and_face(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, skin: Color, sp_name: String, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var rx := 7.0 * s
	var ry := 8.2 * s
	var head_pts: Array = [
		hd + Vector2(0.0, -ry),
		hd + Vector2(rx * 0.96, -ry * 0.28),
		hd + Vector2(rx * 0.70, ry * 0.56),
		hd + Vector2(0.0, ry * 1.00),
		hd + Vector2(-rx * 0.70, ry * 0.56),
		hd + Vector2(-rx * 0.96, -ry * 0.28),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(head_pts, 4, true), skin, ow)

	if sp_name != "human":
		_draw_anthro_head_features(canvas, rig, sp_name, skin, profile.hair_color, ow)

	var blush_a := clampf(0.08 + rig.arousal * 0.20, 0.0, 0.28)
	if rig.expression in ["flushed", "pleasure", "edge", "climax"]:
		blush_a = maxf(blush_a, 0.22)
	var blush_col := Color(0.90, 0.36, 0.44, blush_a)

	if rig.view_angle == "front":
		canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(-3.4 * s, 1.8 * s), 2.1 * s, 1.1 * s, 0.0, 10), blush_col)
		canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(3.4 * s, 1.8 * s), 2.1 * s, 1.1 * s, 0.0, 10), blush_col)
		for side in [-1.0, 1.0]:
			_draw_eye(canvas, hd + Vector2(side * 2.8 * s, -0.8 * s), s, rig.blink, rig.expression, side)
		canvas.draw_line(hd + Vector2(0.0, -0.2 * s), hd + Vector2(0.25 * s, 1.8 * s), skin.darkened(0.28), maxf(0.45, 0.9 * s * outline_zoom_inv))
		_draw_mouth(canvas, hd + Vector2(0.0, 4.0 * s), s, rig.expression)
	elif rig.view_angle == "three_quarter":
		canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(f * 3.8 * s, 1.7 * s), 1.8 * s, 1.0 * s, 0.0, 10), blush_col)
		canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(-f * 0.8 * s, 1.8 * s), 1.8 * s, 1.0 * s, 0.0, 10), blush_col)
		# Both eyes clearly readable in 3/4 view!
		_draw_eye(canvas, hd + Vector2(f * 3.9 * s, -0.8 * s), s * 0.92, rig.blink, rig.expression, f)
		_draw_eye(canvas, hd + Vector2(-f * 0.6 * s, -0.8 * s), s, rig.blink, rig.expression, f)
		canvas.draw_line(hd + Vector2(f * 2.1 * s, -0.2 * s), hd + Vector2(f * 2.7 * s, 1.7 * s), skin.darkened(0.28), maxf(0.45, 0.9 * s * outline_zoom_inv))
		_draw_mouth(canvas, hd + Vector2(f * 1.9 * s, 4.1 * s), s, rig.expression)
	else:
		canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(f * 2.4 * s, 1.5 * s), 2.1 * s, 1.0 * s, 0.0, 10), blush_col)
		_draw_eye(canvas, hd + Vector2(f * 3.0 * s, -0.9 * s), s * 1.08, rig.blink, rig.expression, f)
		var nose := PackedVector2Array([
			hd + Vector2(f * 5.6 * s, -0.5 * s),
			hd + Vector2(f * 6.5 * s, 1.3 * s),
			hd + Vector2(f * 5.5 * s, 1.9 * s),
		])
		canvas.draw_polyline(nose, skin.darkened(0.28), maxf(0.45, 0.9 * s * outline_zoom_inv), true)
		_draw_mouth(canvas, hd + Vector2(f * 4.0 * s, 3.9 * s), s, rig.expression)

static func _draw_eye(canvas: CanvasItem, pos: Vector2, s: float, blink: float, expr: String, dir: float) -> void:
	var closed := blink > 0.5 or expr == "climax"
	var half_w := 1.85 * s
	var lw := clampf(0.85 * s * outline_zoom_inv, 0.42, 2.0)
	var brow_y := -2.3 * s + (0.45 * s if expr in ["pleasure", "edge", "climax", "strain"] else 0.0)
	canvas.draw_line(pos + Vector2(-half_w, brow_y), pos + Vector2(half_w, brow_y - 0.30 * s * dir), Color(0.16, 0.10, 0.09), lw)
	if closed:
		var arc := PackedVector2Array([
			pos + Vector2(-half_w, 0.0),
			pos + Vector2(0.0, 0.85 * s),
			pos + Vector2(half_w, 0.0),
		])
		canvas.draw_polyline(arc, Color(0.12, 0.08, 0.09), lw * 1.15, true)
		return
	var half_h := (0.95 if expr in ["pleasure", "edge"] else 1.25) * s
	# Crisp readable almond eye: white sclera + colored iris + pupil + bright catchlight + curved upper lash
	canvas.draw_colored_polygon(_ellipse_poly(pos, half_w, half_h, 0.0, 12), Color(0.97, 0.96, 0.97))
	canvas.draw_circle(pos + Vector2(dir * 0.25 * s, 0.05 * s), half_h * 0.78, Color(0.22, 0.44, 0.58))
	canvas.draw_circle(pos + Vector2(dir * 0.28 * s, 0.05 * s), half_h * 0.44, Color(0.07, 0.07, 0.10))
	canvas.draw_circle(pos + Vector2(dir * 0.48 * s, -half_h * 0.35), maxf(0.40, 0.34 * s), Color(1.0, 1.0, 1.0, 0.95))
	var lash := PackedVector2Array([
		pos + Vector2(-half_w * 1.05, -half_h * 0.15),
		pos + Vector2(0.0, -half_h * 0.98),
		pos + Vector2(half_w * 1.08, -half_h * 0.25),
	])
	canvas.draw_polyline(lash, Color(0.09, 0.06, 0.08), lw * 1.2, true)

static func _draw_mouth(canvas: CanvasItem, pos: Vector2, s: float, expr: String) -> void:
	var lip := Color(0.76, 0.34, 0.40)
	var lw := clampf(0.80 * s * outline_zoom_inv, 0.38, 1.8)
	if expr in ["climax", "edge", "pleasure"]:
		var open_h := (1.10 if expr == "climax" else 0.78) * s
		canvas.draw_colored_polygon(_ellipse_poly(pos, 1.85 * s, open_h, 0.0, 10), Color(0.32, 0.10, 0.14))
		var rim := _ellipse_poly(pos, 1.92 * s, open_h * 1.05, 0.0, 10)
		rim.append(rim[0])
		canvas.draw_polyline(rim, lip, lw, true)
	elif expr == "strain":
		canvas.draw_line(pos + Vector2(-1.8 * s, 0.2 * s), pos + Vector2(1.8 * s, -0.3 * s), lip.darkened(0.18), lw * 1.1)
	else:
		# Soft sculpted adult lips
		canvas.draw_colored_polygon(_ellipse_poly(pos + Vector2(0.0, 0.2 * s), 1.8 * s, 0.65 * s, 0.0, 10), lip)
		canvas.draw_line(pos + Vector2(-1.8 * s, 0.0), pos + Vector2(1.8 * s, 0.0), lip.darkened(0.28), lw * 0.85)

static func _draw_hair_back(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var col := profile.hair_color.darkened(0.14)
	if profile.hair_style == "long":
		var pts: Array = [
			hd + Vector2(-f * 5.0 * s, -6.5 * s),
			hd + Vector2(-f * 10.0 * s, 4.0 * s),
			hd + Vector2(-f * 8.5 * s, 18.0 * s),
			hd + Vector2(-f * 1.5 * s, 16.5 * s),
			hd + Vector2(f * 3.0 * s, 4.0 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), col, ow * 0.8)
	elif profile.hair_style == "ponytail":
		var sway := sin(rig.breath * PI) * 1.8 * s
		var pts: Array = [
			hd + Vector2(-f * 5.5 * s, -3.5 * s),
			hd + Vector2(-f * 13.0 * s, -1.0 * s + sway),
			hd + Vector2(-f * 14.2 * s, 11.0 * s + sway),
			hd + Vector2(-f * 9.0 * s, 12.8 * s),
			hd + Vector2(-f * 5.8 * s, 2.5 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), col, ow * 0.8)

static func _draw_hair_front(canvas: CanvasItem, rig: CharacterRig, profile: BodyProfile, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var col := profile.hair_color
	var crown: Array = [
		hd + Vector2(-7.8 * s, -1.5 * s),
		hd + Vector2(-6.2 * s, -8.8 * s),
		hd + Vector2(0.0, -10.2 * s),
		hd + Vector2(6.5 * s, -8.5 * s),
		hd + Vector2(7.6 * s, -2.0 * s),
		hd + Vector2(f * 3.2 * s, -5.0 * s),
		hd + Vector2(-f * 3.8 * s, -4.4 * s),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(crown, 4, true), col, ow * 0.8)
	# Soft curved highlight arc (not a flat horizontal bar!)
	var arc := PackedVector2Array([
		hd + Vector2(-4.0 * s, -6.4 * s),
		hd + Vector2(0.0, -7.8 * s),
		hd + Vector2(4.0 * s, -6.4 * s),
	])
	canvas.draw_polyline(arc, col.lightened(0.24), maxf(0.45, 1.0 * s * outline_zoom_inv), true)

static func _draw_anthro_head_features(canvas: CanvasItem, rig: CharacterRig, sp_name: String, skin: Color, _hair: Color, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var hd: Vector2 = rig.bones["head"]
	var ear_h := 13.5 * s if sp_name == "bunny" else 8.2 * s
	var ear_pts: Array = [
		hd + Vector2(-f * 2.4 * s, -7.2 * s),
		hd + Vector2(-f * 4.8 * s, -7.2 * s - ear_h),
		hd + Vector2(f * 1.2 * s, -7.4 * s),
	]
	draw_shaded_poly(canvas, sample_catmull_rom(ear_pts, 3, true), skin, ow * 0.8)
	if sp_name in ["wolf", "fox", "dragon"]:
		var muz := _ellipse_poly(hd + Vector2(f * 6.2 * s, 2.0 * s), 3.8 * s, 2.4 * s, 0.0, 12)
		draw_shaded_poly(canvas, muz, skin.lightened(0.08), ow * 0.75)

static func _draw_anthro_tail(canvas: CanvasItem, rig: CharacterRig, sp_name: String, skin: Color, hair: Color, ow: float) -> void:
	var s := rig.scale
	var f := rig.facing
	var tr: Vector2 = rig.bones["tail_root"]
	if sp_name == "bunny":
		draw_shaded_poly(canvas, _ellipse_poly(tr + Vector2(-f * 3.0 * s, 0.0), 4.0 * s, 4.0 * s, 0.0, 12), skin.lightened(0.18), ow * 0.75)
	else:
		var pts: Array = [
			tr,
			tr + Vector2(-f * 9.0 * s, -3.0 * s),
			tr + Vector2(-f * 16.5 * s, 4.0 * s),
			tr + Vector2(-f * 10.5 * s, 7.5 * s),
		]
		draw_shaded_poly(canvas, sample_catmull_rom(pts, 4, true), skin.lerp(hair, 0.35), ow * 0.8)

static func _draw_weapon(canvas: CanvasItem, hand: Vector2, f: float, s: float, wid: String, flash: float) -> void:
	var len_w := 14.0 * s if wid == "pistol" else (24.0 * s if wid == "shotgun" else 20.0 * s)
	var gun_col := Color(0.20, 0.22, 0.25)
	canvas.draw_line(hand, hand + Vector2(f * len_w, -1.2 * s), gun_col, 3.5 * s)
	canvas.draw_line(hand + Vector2(f * 3.0 * s, 0.0), hand + Vector2(f * 2.0 * s, 4.5 * s), gun_col.darkened(0.2), 2.6 * s)
	if flash > 0.0:
		var muzzle := hand + Vector2(f * (len_w + 3.0 * s), -1.2 * s)
		canvas.draw_circle(muzzle, 5.5 * s, Color(1.0, 0.86, 0.38, 0.92))
		canvas.draw_circle(muzzle, 9.0 * s, Color(1.0, 0.56, 0.16, 0.45))

static func _draw_undead_rig(canvas: CanvasItem, rig: CharacterRig) -> void:
	var s := rig.scale
	var f := rig.facing
	var rot_skin := Color(0.42, 0.48, 0.37) if rig.undead_kind == "shambler" else (Color(0.48, 0.42, 0.39) if rig.undead_kind == "runner" else Color(0.36, 0.40, 0.34))
	var rag := Color(0.22, 0.20, 0.19)
	var ow := maxf(0.4, 1.35 * s * outline_zoom_inv)
	draw_connected_limb(canvas, rig.bones["shoulder_l"], rig.bones["elbow_l"], rig.bones["hand_l"], 3.2 * s, 2.4 * s, 1.8 * s, rot_skin.darkened(0.15), rot_skin.darkened(0.18), ow, false)
	draw_connected_limb(canvas, rig.bones["hip_l"], rig.bones["knee_l"], rig.bones["foot_l"], 4.6 * s, 3.2 * s, 2.0 * s, rag.darkened(0.12), rot_skin.darkened(0.15), ow, true)
	draw_shaded_poly(canvas, build_anatomical_limb(rig.bones["pelvis"], rig.bones["chest"], 6.4 * s, 7.2 * s, 0.5, 0.1, 0.1), rag, ow)
	var sp: Vector2 = rig.bones["spine"]
	canvas.draw_line(sp + Vector2(-2.0 * s, -2.0 * s), sp + Vector2(3.5 * s, -1.0 * s), Color(0.76, 0.72, 0.62, 0.65), 1.3 * s)
	canvas.draw_line(sp + Vector2(-2.0 * s, 1.0 * s), sp + Vector2(3.0 * s, 2.0 * s), Color(0.76, 0.72, 0.62, 0.65), 1.3 * s)
	draw_connected_limb(canvas, rig.bones["hip_r"], rig.bones["knee_r"], rig.bones["foot_r"], 4.8 * s, 3.4 * s, 2.1 * s, rag, rot_skin, ow, true)
	var hd: Vector2 = rig.bones["head"]
	draw_shaded_poly(canvas, _ellipse_poly(hd, 6.0 * s, 6.8 * s, f * 0.15, 14), rot_skin, ow)
	canvas.draw_circle(hd + Vector2(f * 3.0 * s, -0.8 * s), 1.4 * s, Color(0.88, 0.96, 0.36))
	canvas.draw_circle(hd + Vector2(f * 3.0 * s, -0.8 * s), 2.8 * s, Color(0.75, 0.92, 0.24, 0.28))
	canvas.draw_colored_polygon(_ellipse_poly(hd + Vector2(f * 3.8 * s, 3.6 * s), 2.1 * s, 1.5 * s, 0.0, 10), Color(0.24, 0.08, 0.08))
	draw_connected_limb(canvas, rig.bones["shoulder_r"], rig.bones["elbow_r"], rig.bones["hand_r"], 3.3 * s, 2.5 * s, 1.9 * s, rot_skin, rot_skin, ow, false)
