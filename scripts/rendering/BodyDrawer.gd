extends RefCounted
class_name BodyDrawer

# Draws a side-view platformer survivor at foot position pos (feet at pos.y)
# with smooth squash & stretch, secondary hair sway, reload tilt, and JiggleBody soft-body offsets.
static func draw_platformer_body(
	canvas: CanvasItem,
	pos: Vector2,
	facing: float,
	profile: BodyProfile,
	anim_state: String,
	anim_time: float,
	weapon_id: String = "",
	recoil: float = 0.0,
	muzzle_flash: float = 0.0,
	is_grabbed: bool = false,
	squash_x: float = 1.0,
	squash_y: float = 1.0,
	reload_prog: float = 0.0,
	jiggle: JiggleBody = null
) -> void:
	var s := profile.height_scale()
	var sx := s * squash_x
	var sy := s * squash_y
	var dir := 1.0 if facing >= 0.0 else -1.0
	var skin := profile.skin_color
	var outfit := profile.outfit_color
	var accent := profile.accent_color
	var outline := Color(0.08, 0.07, 0.09, 0.92)

	var stride := 0.0
	var bob := 0.0
	var lean := 0.0
	if anim_state == "run":
		var cyc := anim_time * 13.0
		stride = sin(cyc) * 11.5 * sx
		bob = pow(absf(cos(cyc)), 1.4) * 3.8 * sy
		lean = dir * 3.5 * sx
	elif anim_state == "climb":
		stride = sin(anim_time * 10.0) * 7.5 * sx
		bob = sin(anim_time * 10.0) * 2.0 * sy
	elif anim_state == "jump":
		stride = 9.0 * sx
		lean = dir * 2.5 * sx
	else:
		# Subtle idle breathing
		bob = sin(anim_time * 3.0) * 1.1 * sy
	if is_grabbed:
		bob += sin(anim_time * 28.0) * 2.5

	var j_bust_y := (jiggle.bust_y * 0.35) if jiggle != null else 0.0
	var j_bust_x := (jiggle.bust_x * 0.25) if jiggle != null else 0.0
	var j_butt_y := (jiggle.butt_y * 0.35) if jiggle != null else 0.0
	var j_belly_y := (jiggle.belly_y * 0.35) if jiggle != null else 0.0

	var hip_y := pos.y - 30.0 * sy - bob
	var waist_y := pos.y - 44.0 * sy - bob
	var chest_y := pos.y - 58.0 * sy - bob
	var head_y := pos.y - 72.0 * sy - bob

	var torso_w := (9.5 + profile.build * 6.0 + profile.muscle * 2.5) * sx
	var hip_w := (9.0 + profile.hips * 6.0 + profile.build * 3.0) * sx

	# Ground shadow
	canvas.draw_circle(Vector2(pos.x, pos.y + 1.0), 14.0 * sx, Color(0, 0, 0, 0.28))

	# Optional furry tail behind body
	if profile.species != BodyProfile.SPECIES_HUMAN:
		_draw_side_tail(canvas, Vector2(pos.x - dir * hip_w * 0.6, hip_y), dir, s, profile, anim_time)

	# Back & front legs with knee bend on run
	var back_foot := Vector2(pos.x - stride * dir, pos.y - 2.0 - maxf(0.0, -stride * 0.25))
	var front_foot := Vector2(pos.x + stride * dir, pos.y - 2.0 - maxf(0.0, stride * 0.25))
	canvas.draw_line(Vector2(pos.x - dir * 2.0, hip_y), back_foot, outfit.darkened(0.32), 6.5 * sx, true)
	canvas.draw_circle(back_foot, 3.6 * sx, Color(0.14, 0.12, 0.12))
	canvas.draw_line(Vector2(pos.x + dir * 2.0, hip_y), front_foot, outfit.darkened(0.14), 7.0 * sx, true)
	canvas.draw_circle(front_foot, 3.8 * sx, Color(0.18, 0.15, 0.14))

	# Butt contour with jiggle
	var butt_r := (5.5 + profile.butt * 6.0) * s
	canvas.draw_circle(Vector2(pos.x - dir * (hip_w * 0.55), hip_y + 2.0 * sy + j_butt_y), butt_r, outfit.darkened(0.08))

	# Torso polygon with forward run lean
	var torso_pts := PackedVector2Array([
		Vector2(pos.x + lean - torso_w * 0.65, chest_y - 4.0 * sy),
		Vector2(pos.x + lean + torso_w * 0.65, chest_y - 4.0 * sy),
		Vector2(pos.x + hip_w * 0.62, hip_y + 4.0 * sy),
		Vector2(pos.x - hip_w * 0.62, hip_y + 4.0 * sy),
	])
	canvas.draw_colored_polygon(torso_pts, outfit)
	canvas.draw_polyline(torso_pts + PackedVector2Array([torso_pts[0]]), outline, 1.5, true)

	# Belt / accent trim
	canvas.draw_line(
		Vector2(pos.x + lean * 0.4 - hip_w * 0.65, waist_y + 8.0 * sy),
		Vector2(pos.x + lean * 0.4 + hip_w * 0.65, waist_y + 8.0 * sy),
		accent, 3.0 * sy, true
	)

	# Bust silhouette with live spring jiggle
	if profile.bust > 0.15:
		var bust_r := (3.5 + profile.bust * 6.8) * s
		canvas.draw_circle(Vector2(pos.x + lean + dir * (torso_w * 0.52) + j_bust_x, chest_y + 4.0 * sy + j_bust_y), bust_r, outfit.lightened(0.08))

	# Visible pregnancy belly curve with jiggle
	var belly := profile.belly_size()
	if belly > 0.05:
		var belly_r := (4.5 + belly * 10.5) * s
		canvas.draw_circle(Vector2(pos.x + lean * 0.5 + dir * (torso_w * 0.45 + belly * 5.0 * sx), waist_y + 6.0 * sy + j_belly_y), belly_r, outfit.lightened(0.05))

	# Head & secondary swaying hair tail
	var head_r := 9.2 * s
	var head_pos := Vector2(pos.x + lean + dir * 1.0, head_y)
	var hair_sway := -dir * (3.0 + absf(stride) * 0.35) + sin(anim_time * 9.0) * 1.6
	canvas.draw_line(head_pos + Vector2(-dir * 5.0 * s, 0.0), head_pos + Vector2(-dir * 10.0 * s + hair_sway, 11.0 * sy), profile.hair_color, 5.0 * s, true)
	canvas.draw_circle(head_pos, head_r, skin)
	canvas.draw_arc(head_pos, head_r, 0.0, TAU, 20, outline, 1.4, true)
	canvas.draw_arc(head_pos + Vector2(-dir * 1.5, -2.0 * sy), head_r * 0.92, PI * 0.85, TAU * 1.08, 16, profile.hair_color, 4.8 * s, true)
	canvas.draw_circle(head_pos + Vector2(dir * 4.2 * s, -1.0 * sy), 1.6 * s, Color(0.10, 0.10, 0.12))

	if profile.species != BodyProfile.SPECIES_HUMAN:
		_draw_ears(canvas, head_pos, head_r, dir, profile)

	# Weapon & Aiming Arm (with recoil kick + reload tilt!)
	if weapon_id != "":
		var shoulder := Vector2(pos.x + lean + dir * 2.0, chest_y + 1.0 * sy)
		var kick := recoil * 6.0
		var reload_tilt := sin(reload_prog * PI) * 14.0 if reload_prog > 0.0 else 0.0
		var gun_start := shoulder + Vector2(dir * (10.0 * sx - kick), 2.0 * sy + reload_tilt * 0.3)
		var w_stats: Dictionary = WeaponData.BASE.get(weapon_id, WeaponData.BASE["pistol"])
		var m_len := float(w_stats["muzzle_len"]) * s
		var gun_end := gun_start + Vector2(dir * m_len, -reload_tilt)
		var gun_col: Color = w_stats["color"]
		canvas.draw_line(shoulder, gun_start + Vector2(dir * 4.0, 2.0), skin.lerp(outfit, 0.55), 5.0 * s, true)
		var thick := 5.8 * s if weapon_id == "shotgun" else (5.0 * s if weapon_id == "smg" else 4.2 * s)
		canvas.draw_line(gun_start, gun_end, gun_col, thick, true)
		canvas.draw_line(gun_start + Vector2(0, 3.0), gun_start + Vector2(-dir * 4.0, 7.0), gun_col.darkened(0.25), 3.0 * s, true)
		if muzzle_flash > 0.01:
			var flash_r := (10.0 + muzzle_flash * 14.0) * s
			canvas.draw_circle(gun_end + Vector2(dir * 6.0, 0.0), flash_r, Color(1.0, 0.85, 0.35, 0.85))
			canvas.draw_circle(gun_end + Vector2(dir * 10.0, 0.0), flash_r * 0.55, Color(1.0, 0.98, 0.85, 0.95))

static func _draw_side_tail(canvas: CanvasItem, root: Vector2, dir: float, s: float, profile: BodyProfile, t: float) -> void:
	var wag := sin(t * 5.0) * 6.0 * s
	var col := profile.skin_color.darkened(0.08)
	if profile.species == "bunny":
		canvas.draw_circle(root + Vector2(-dir * 6.0 * s, 0.0), 6.0 * s, col.lightened(0.18))
	else:
		var tip := root + Vector2(-dir * 20.0 * s, -8.0 * s + wag)
		var mid := root + Vector2(-dir * 11.0 * s, -2.0 * s + wag * 0.4)
		var w := 6.5 * s if (profile.species == "fox" or profile.species == "wolf") else 4.0 * s
		canvas.draw_line(root, mid, col, w, true)
		canvas.draw_line(mid, tip, col.lightened(0.12), w * 0.8, true)

static func _draw_ears(canvas: CanvasItem, head_pos: Vector2, head_r: float, dir: float, profile: BodyProfile) -> void:
	var ear_col := profile.skin_color.darkened(0.10)
	var base := head_pos + Vector2(-dir * 2.0, -head_r * 0.78)
	if profile.species == "bunny":
		canvas.draw_line(base, base + Vector2(-dir * 3.0, -head_r * 1.45), ear_col, 4.5, true)
		canvas.draw_line(base + Vector2(dir * 3.0, 0), base + Vector2(dir * 1.0, -head_r * 1.35), ear_col, 4.2, true)
	elif profile.species == "dragon":
		var horn := PackedVector2Array([base, base + Vector2(-dir * 8.0, -head_r * 0.9), base + Vector2(dir * 2.0, -head_r * 0.35)])
		canvas.draw_colored_polygon(horn, Color(0.84, 0.78, 0.64))
	else:
		var tri := PackedVector2Array([
			base + Vector2(-4.0, 2.0),
			base + Vector2(0.0, -head_r * 0.85),
			base + Vector2(5.0, 2.0),
		])
		canvas.draw_colored_polygon(tri, ear_col)

# Draws stylized post-virus undead enemy (combat-only, zero gore, never sexualized).
static func draw_undead(
	canvas: CanvasItem,
	pos: Vector2,
	facing: float,
	kind: String,
	anim_time: float,
	hp_ratio: float,
	flash_t: float,
	lunge_t: float = 0.0,
	stagger_t: float = 0.0
) -> void:
	var dir := 1.0 if facing >= 0.0 else -1.0
	var s := 1.0
	var skin := Color(0.46, 0.56, 0.44)
	var coat := Color(0.22, 0.24, 0.22)
	var eye_col := Color(0.95, 0.78, 0.22)
	if kind == "runner":
		s = 0.92
		skin = Color(0.52, 0.56, 0.48)
		coat = Color(0.28, 0.20, 0.18)
		eye_col = Color(1.0, 0.45, 0.18)
	elif kind == "brute":
		s = 1.34
		skin = Color(0.38, 0.48, 0.40)
		coat = Color(0.18, 0.20, 0.24)
		eye_col = Color(0.96, 0.30, 0.24)

	if flash_t > 0.0:
		skin = skin.lerp(Color(0.95, 0.95, 0.90), 0.75)
		coat = coat.lerp(Color(0.95, 0.95, 0.90), 0.65)

	var freq := 14.0 if kind == "runner" else 6.5
	var shamble := sin(anim_time * freq) * 9.5 * s
	var bob := absf(cos(anim_time * freq)) * 2.5 * s
	var hunch := dir * ((12.5 if lunge_t > 0.0 else 8.0) if kind == "runner" else (9.0 if lunge_t > 0.0 else 4.5)) * s
	if stagger_t > 0.0:
		hunch -= dir * 9.0 * s
	var hip_y := pos.y - 29.0 * s - bob
	var chest_y := pos.y - 54.0 * s - bob
	var head_y := pos.y - 68.0 * s - bob

	canvas.draw_circle(Vector2(pos.x, pos.y + 1.0), 15.0 * s, Color(0, 0, 0, 0.32))
	canvas.draw_line(Vector2(pos.x, hip_y), Vector2(pos.x - shamble * dir, pos.y - 2.0), coat.darkened(0.25), 6.5 * s, true)
	canvas.draw_line(Vector2(pos.x, hip_y), Vector2(pos.x + shamble * dir, pos.y - 2.0), coat.darkened(0.1), 7.0 * s, true)
	var w := (13.5 if kind == "brute" else 10.0) * s
	var pts := PackedVector2Array([
		Vector2(pos.x + hunch - w * 0.7, chest_y),
		Vector2(pos.x + hunch + w * 0.7, chest_y),
		Vector2(pos.x + w * 0.55, hip_y + 4.0),
		Vector2(pos.x - w * 0.55, hip_y + 4.0),
	])
	canvas.draw_colored_polygon(pts, coat)
	var reach_ext := (27.0 if lunge_t > 0.0 else 21.0) * s
	var reach := Vector2(pos.x + hunch + dir * reach_ext, chest_y + 6.0 * s + sin(anim_time * 8.0) * 3.5)
	canvas.draw_line(Vector2(pos.x + hunch, chest_y + 4.0 * s), reach, skin, 5.5 * s, true)
	var head_pos := Vector2(pos.x + hunch + dir * 3.0 * s, head_y)
	canvas.draw_circle(head_pos, 9.2 * s, skin)
	canvas.draw_circle(head_pos + Vector2(dir * 4.5 * s, -1.0 * s), 2.1 * s, eye_col)

	if hp_ratio < 0.99 and hp_ratio > 0.0:
		var bw := 38.0 * s
		var by := head_y - 18.0 * s
		canvas.draw_rect(Rect2(pos.x - bw * 0.5, by, bw, 5.0), Color(0.10, 0.10, 0.12, 0.85))
		canvas.draw_rect(Rect2(pos.x - bw * 0.5, by, bw * clampf(hp_ratio, 0.0, 1.0), 5.0), Color(0.86, 0.28, 0.24))

# Detailed close-up body portrait with JiggleBody offsets and facial expressions.
static func draw_portrait(
	canvas: CanvasItem,
	rect: Rect2,
	profile: BodyProfile,
	clothed: bool = true,
	arousal: float = 0.0,
	motion_phase: float = 0.0,
	jiggle: JiggleBody = null
) -> void:
	canvas.draw_rect(rect, Color(0.11, 0.10, 0.13, 0.92))
	canvas.draw_rect(rect, Color(0.32, 0.27, 0.24, 0.75), false, 1.5)

	var cx := rect.position.x + rect.size.x * 0.5
	var bottom_y := rect.position.y + rect.size.y * 0.94
	var base_h := rect.size.y * 0.82
	var hs := clampf(profile.height_in / 68.0, 0.84, 1.18)
	var fig_h := minf(base_h * hs, rect.size.y * 0.86)
	var bob := sin(motion_phase) * 5.0 * clampf(arousal, 0.0, 1.0)

	var jb_y := jiggle.bust_y if jiggle != null else 0.0
	var jb_x := jiggle.bust_x if jiggle != null else 0.0
	var jth_y := (jiggle.thigh_y * 0.5) if jiggle != null else 0.0
	var jbel_y := jiggle.belly_y if jiggle != null else 0.0
	var jbal_y := jiggle.balls_y if jiggle != null else 0.0
	var jbal_x := jiggle.balls_x if jiggle != null else 0.0

	var skin := profile.skin_color
	var skin_shade := skin.darkened(0.14)
	var outline := Color(0.14, 0.10, 0.12, 0.85)
	var outfit := profile.outfit_color

	var head_r := fig_h * 0.088
	var head_y := bottom_y - fig_h + head_r + bob
	var neck_y := head_y + head_r * 1.15
	var sh_y := neck_y + fig_h * 0.045
	var chest_y := sh_y + fig_h * 0.095
	var waist_y := sh_y + fig_h * 0.21
	var hip_y := sh_y + fig_h * 0.31
	var crotch_y := hip_y + fig_h * 0.055
	var knee_y := crotch_y + fig_h * 0.22
	var foot_y := bottom_y

	var sh_w := fig_h * (0.115 + profile.muscle * 0.035 + profile.build * 0.025)
	var waist_w := fig_h * (0.072 + profile.build * 0.045)
	var hip_w := fig_h * (0.105 + profile.hips * 0.058 + profile.build * 0.028)
	var thigh_w := fig_h * (0.050 + profile.build * 0.024 + profile.butt * 0.018)

	if profile.species != BodyProfile.SPECIES_HUMAN:
		var wag := sin(motion_phase * 0.7 + 1.0) * 10.0
		var tail_root := Vector2(cx + hip_w * 0.65, hip_y)
		var tail_tip := Vector2(cx + hip_w * 1.65, hip_y - fig_h * 0.10 + wag)
		if profile.species == "bunny":
			canvas.draw_circle(Vector2(cx + hip_w * 0.85, hip_y), fig_h * 0.05, skin.lightened(0.18))
		else:
			canvas.draw_line(tail_root, tail_tip, skin_shade, fig_h * 0.048, true)

	var left_hip := Vector2(cx - hip_w * 0.48, hip_y + jth_y)
	var right_hip := Vector2(cx + hip_w * 0.48, hip_y + jth_y)
	var leg_col := outfit.darkened(0.18) if clothed else skin
	canvas.draw_line(left_hip, Vector2(cx - hip_w * 0.44, knee_y), leg_col, thigh_w * 1.65, true)
	canvas.draw_line(right_hip, Vector2(cx + hip_w * 0.44, knee_y), leg_col, thigh_w * 1.65, true)
	canvas.draw_line(Vector2(cx - hip_w * 0.44, knee_y), Vector2(cx - hip_w * 0.40, foot_y), leg_col, thigh_w * 1.2, true)
	canvas.draw_line(Vector2(cx + hip_w * 0.44, knee_y), Vector2(cx + hip_w * 0.40, foot_y), leg_col, thigh_w * 1.2, true)

	var arm_w := fig_h * (0.032 + profile.muscle * 0.015 + profile.build * 0.012)
	canvas.draw_line(Vector2(cx - sh_w, sh_y + 4.0), Vector2(cx - sh_w * 1.22, hip_y + 10.0), skin, arm_w, true)
	canvas.draw_line(Vector2(cx + sh_w, sh_y + 4.0), Vector2(cx + sh_w * 1.22, hip_y + 10.0), skin, arm_w, true)

	var torso := PackedVector2Array([
		Vector2(cx - sh_w, sh_y),
		Vector2(cx + sh_w, sh_y),
		Vector2(cx + waist_w, waist_y),
		Vector2(cx + hip_w, hip_y),
		Vector2(cx + hip_w * 0.55, crotch_y + 4.0),
		Vector2(cx - hip_w * 0.55, crotch_y + 4.0),
		Vector2(cx - hip_w, hip_y),
		Vector2(cx - waist_w, waist_y),
	])
	canvas.draw_colored_polygon(torso, outfit if clothed else skin)
	canvas.draw_polyline(torso + PackedVector2Array([torso[0]]), outline, 1.5, true)

	canvas.draw_line(Vector2(cx, head_y + head_r * 0.7), Vector2(cx, sh_y + 3.0), skin, head_r * 0.58, true)

	if profile.bust > 0.10:
		var br := fig_h * (0.032 + profile.bust * 0.056)
		var b_sep := fig_h * (0.044 + profile.bust * 0.016)
		var b_col := outfit.lightened(0.08) if clothed else skin
		var lb := Vector2(cx - b_sep + jb_x * 0.5, chest_y + br * 0.18 + jb_y * 0.65)
		var rb := Vector2(cx + b_sep + jb_x * 0.5, chest_y + br * 0.18 + jb_y * 0.65)
		canvas.draw_circle(lb, br, b_col)
		canvas.draw_circle(rb, br, b_col)
		canvas.draw_arc(lb, br, 0.2, PI - 0.2, 16, outline, 1.2, true)
		canvas.draw_arc(rb, br, 0.2, PI - 0.2, 16, outline, 1.2, true)
		if not clothed:
			var nip_col := skin.lerp(Color(0.76, 0.34, 0.38), 0.55)
			canvas.draw_circle(lb + Vector2(0, br * 0.16), maxf(2.2, br * 0.22), nip_col)
			canvas.draw_circle(rb + Vector2(0, br * 0.16), maxf(2.2, br * 0.22), nip_col)

	var belly := profile.belly_size()
	if belly > 0.05:
		var bel_r := fig_h * (0.055 + belly * 0.075)
		var bel_col := outfit.lightened(0.05) if clothed else skin.lightened(0.03)
		canvas.draw_circle(Vector2(cx, waist_y + fig_h * 0.065 + jbel_y * 0.6), bel_r, bel_col)
		canvas.draw_arc(Vector2(cx, waist_y + fig_h * 0.065 + jbel_y * 0.6), bel_r, 0.25, PI - 0.25, 18, outline, 1.2, true)

	if not clothed:
		if profile.has_vagina():
			var v_col := skin.lerp(Color(0.72, 0.32, 0.38), 0.50)
			canvas.draw_line(Vector2(cx, crotch_y - 3.0), Vector2(cx, crotch_y + 8.0), v_col, 3.2, true)
		if profile.has_penis():
			var len_norm := clampf((profile.cock_length_in - 4.5) / 8.5, 0.0, 1.0)
			var girth_norm := clampf((profile.cock_girth_in - 4.0) / 4.5, 0.0, 1.0)
			var shaft_len := fig_h * (0.075 + len_norm * 0.105)
			var shaft_w := fig_h * (0.022 + girth_norm * 0.028)
			var ball_r := fig_h * (0.018 + profile.ball_size * 0.032)
			var c_col := skin.lerp(Color(0.78, 0.38, 0.42), 0.28 + arousal * 0.25)
			if profile.cock_style == "canine":
				c_col = Color(0.84, 0.26, 0.32)
			elif profile.cock_style == "draconic":
				c_col = skin.lerp(Color(0.66, 0.22, 0.36), 0.55)
			canvas.draw_circle(Vector2(cx - ball_r * 0.72 + jbal_x * 0.5, crotch_y + ball_r * 0.9 + jbal_y * 0.65), ball_r, skin_shade)
			canvas.draw_circle(Vector2(cx + ball_r * 0.72 + jbal_x * 0.5, crotch_y + ball_r * 0.9 + jbal_y * 0.65), ball_r, skin_shade)
			var tip := Vector2(cx, crotch_y + shaft_len * (0.75 - arousal * 1.15))
			canvas.draw_line(Vector2(cx, crotch_y), tip, c_col, shaft_w, true)
			canvas.draw_circle(tip, shaft_w * 0.58, c_col.lightened(0.08))
			if profile.cock_style == "canine":
				canvas.draw_circle(Vector2(cx, crotch_y).lerp(tip, 0.28), shaft_w * 0.74, c_col.darkened(0.08))

	_draw_expressive_head(canvas, Vector2(cx, head_y), head_r, profile, arousal, motion_phase, false)

static func _draw_expressive_head(
	canvas: CanvasItem,
	head_pos: Vector2,
	head_r: float,
	profile: BodyProfile,
	arousal: float,
	phase: float,
	is_climax: bool
) -> void:
	var outline := Color(0.14, 0.10, 0.12, 0.85)
	canvas.draw_circle(head_pos, head_r, profile.skin_color)
	canvas.draw_arc(head_pos, head_r, 0.0, TAU, 24, outline, 1.4, true)
	canvas.draw_arc(head_pos + Vector2(0, -head_r * 0.12), head_r * 1.02, PI * 0.92, TAU * 1.04, 20, profile.hair_color, head_r * 0.45, true)
	if profile.species != BodyProfile.SPECIES_HUMAN:
		_draw_ears(canvas, head_pos - Vector2(head_r * 0.42, 0), head_r, -1.0, profile)
		_draw_ears(canvas, head_pos + Vector2(head_r * 0.42, 0), head_r, 1.0, profile)

	# Blinking or half-lidded aroused eyes
	var blink := fposmod(phase, 14.0) > 13.5
	var eye_l := head_pos + Vector2(-head_r * 0.34, -head_r * 0.06)
	var eye_r := head_pos + Vector2(head_r * 0.34, -head_r * 0.06)
	if is_climax or blink:
		canvas.draw_arc(eye_l, head_r * 0.16, PI * 0.15, PI * 0.85, 8, Color(0.12, 0.10, 0.14), 2.0, true)
		canvas.draw_arc(eye_r, head_r * 0.16, PI * 0.15, PI * 0.85, 8, Color(0.12, 0.10, 0.14), 2.0, true)
	else:
		canvas.draw_circle(eye_l, head_r * 0.13, Color(0.10, 0.10, 0.14))
		canvas.draw_circle(eye_r, head_r * 0.13, Color(0.10, 0.10, 0.14))
		if arousal > 0.55:
			# Half-lidded pleasure brow
			canvas.draw_line(eye_l + Vector2(-head_r * 0.18, -head_r * 0.10), eye_l + Vector2(head_r * 0.18, -head_r * 0.04), Color(0.16, 0.12, 0.14), 2.0, true)
			canvas.draw_line(eye_r + Vector2(-head_r * 0.18, -head_r * 0.04), eye_r + Vector2(head_r * 0.18, -head_r * 0.10), Color(0.16, 0.12, 0.14), 2.0, true)

	# Blush
	if arousal > 0.15 or is_climax:
		var a_val := clampf(arousal + (0.35 if is_climax else 0.0), 0.0, 1.0)
		var blush := Color(0.95, 0.34, 0.44, 0.45 * a_val)
		canvas.draw_circle(head_pos + Vector2(-head_r * 0.46, head_r * 0.18), head_r * 0.24, blush)
		canvas.draw_circle(head_pos + Vector2(head_r * 0.46, head_r * 0.18), head_r * 0.24, blush)

	# Mouth expression (smile -> panting -> climax O-face)
	var mouth_pos := Vector2(head_pos.x, head_pos.y + head_r * 0.36)
	if is_climax:
		canvas.draw_circle(mouth_pos, head_r * 0.22, Color(0.68, 0.18, 0.26))
		canvas.draw_circle(mouth_pos + Vector2(0, head_r * 0.06), head_r * 0.11, Color(0.92, 0.46, 0.52))
	elif arousal > 0.45:
		var pant := 0.13 + absf(sin(phase * 0.5)) * 0.05
		canvas.draw_circle(mouth_pos, head_r * pant, Color(0.62, 0.20, 0.26))
	else:
		canvas.draw_arc(mouth_pos - Vector2(0, 2.0), head_r * 0.24, 0.2, PI - 0.2, 10, Color(0.45, 0.20, 0.22), 1.6, true)

# Full animated procedural consensual sex scene with 4 switchable positions, eased thrusts,
# hip rolls, live JiggleBody soft-body physics, M/F/Futa anatomy combos, and climax creampie/fluid.
static func draw_animated_scene(
	canvas: CanvasItem,
	rect: Rect2,
	player_prof: BodyProfile,
	npc_prof: BodyProfile,
	position_id: String,
	phase: float,
	arousal: float,
	climax_t: float,
	p_jiggle: JiggleBody,
	n_jiggle: JiggleBody
) -> void:
	# Warm shelter backdrop
	canvas.draw_rect(rect, Color(0.11, 0.09, 0.12, 0.96))
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * 0.78, rect.size.x, rect.size.y * 0.22), Color(0.18, 0.14, 0.15))
	canvas.draw_rect(rect, Color(0.46, 0.34, 0.26, 0.85), false, 2.0)

	# Eased thrust curve (smooth in, crisp impact, slight recoil hold)
	var raw := sin(phase)
	var thrust := raw * 0.72 + sin(phase * 2.0 - 0.5) * 0.22
	var hip_roll := cos(phase) * 8.0
	var cx := rect.position.x + rect.size.x * 0.5
	var floor_y := rect.position.y + rect.size.y * 0.80
	var is_climax := climax_t > 0.0

	# Determine giver (penetrator) vs receiver based on M/F/Futa anatomy
	var giver: BodyProfile = player_prof
	var receiver: BodyProfile = npc_prof
	var g_jig: JiggleBody = p_jiggle
	var r_jig: JiggleBody = n_jiggle
	if not player_prof.has_penis() and npc_prof.has_penis():
		giver = npc_prof
		receiver = player_prof
		g_jig = n_jiggle
		r_jig = p_jiggle

	var g_skin := giver.skin_color
	var r_skin := receiver.skin_color
	var outline := Color(0.14, 0.10, 0.12, 0.85)
	var contact_pt := Vector2(cx, floor_y - 72.0)

	if position_id == "cowgirl":
		# Giver reclined below, Receiver riding on top with vertical bounce & bust/belly jiggle
		var g_hip := Vector2(cx - 10.0, floor_y - 26.0)
		var g_chest := Vector2(cx - 98.0, floor_y - 44.0)
		var g_head := Vector2(cx - 142.0, floor_y - 68.0)
		var bounce := -absf(thrust) * 34.0
		var r_hip := Vector2(cx + 4.0 + hip_roll * 0.5, floor_y - 54.0 + bounce)
		var r_chest := Vector2(cx + 12.0 + hip_roll * 0.7, floor_y - 142.0 + bounce)
		var r_head := Vector2(cx + 16.0 + hip_roll, floor_y - 188.0 + bounce)
		contact_pt = Vector2(cx + 2.0, floor_y - 42.0)

		# Giver body reclined
		canvas.draw_line(g_head, g_chest, g_skin, 18.0, true)
		canvas.draw_line(g_chest, g_hip, g_skin, 34.0 + giver.build * 16.0, true)
		canvas.draw_line(g_hip, Vector2(cx + 108.0, floor_y - 14.0), g_skin, 26.0, true)
		_draw_expressive_head(canvas, g_head, 24.0, giver, arousal, phase + 0.5, is_climax)

		# Penis & jiggling balls between them
		if giver.has_penis():
			var c_col := g_skin.lerp(Color(0.80, 0.36, 0.42), 0.38)
			var shaft_w := 11.0 + clampf((giver.cock_girth_in - 4.0) / 4.5, 0.0, 1.0) * 10.0
			var ball_r := 9.0 + giver.ball_size * 12.0
			canvas.draw_circle(contact_pt + Vector2(-10.0 + g_jig.balls_x * 0.5, 14.0 + g_jig.balls_y * 0.6), ball_r, g_skin.darkened(0.14))
			canvas.draw_line(contact_pt + Vector2(0, 8.0), r_hip + Vector2(0, 6.0), c_col, shaft_w, true)

		# Receiver riding on top
		var butt_r := 18.0 + receiver.butt * 18.0
		canvas.draw_circle(r_hip + Vector2(18.0, 6.0 + r_jig.butt_y * 0.7), butt_r, r_skin.darkened(0.06))
		canvas.draw_line(r_hip, Vector2(cx + 58.0, floor_y - 16.0), r_skin, 24.0 + receiver.hips * 10.0, true)
		canvas.draw_line(r_chest, r_hip, r_skin, 30.0 + receiver.build * 16.0, true)
		# Receiver pregnant belly & bust with full jiggle
		if receiver.belly_size() > 0.05:
			var br := 16.0 + receiver.belly_size() * 26.0
			canvas.draw_circle(r_hip + Vector2(-18.0, -26.0 + r_jig.belly_y * 0.8), br, r_skin.lightened(0.03))
		if receiver.bust > 0.12:
			var bust_r := 12.0 + receiver.bust * 20.0
			var bp := r_chest + Vector2(-18.0 + r_jig.bust_x * 0.6, 12.0 + r_jig.bust_y * 0.9)
			canvas.draw_circle(bp, bust_r, r_skin)
			canvas.draw_arc(bp, bust_r, 0.0, TAU, 16, outline, 1.2, true)
			canvas.draw_circle(bp + Vector2(-bust_r * 0.55, 2.0), maxf(3.0, bust_r * 0.2), r_skin.lerp(Color(0.76, 0.34, 0.38), 0.55))
		_draw_expressive_head(canvas, r_head, 24.0, receiver, arousal, phase, is_climax)

	elif position_id == "doggy":
		# Receiver on hands & knees facing right, Giver thrusting from behind
		var tx := thrust * 24.0
		var r_hip := Vector2(cx + 12.0 + tx * 0.45, floor_y - 86.0 + hip_roll * 0.4)
		var r_chest := Vector2(cx + 106.0 + tx * 0.35, floor_y - 78.0)
		var r_head := Vector2(cx + 148.0 + tx * 0.35, floor_y - 102.0)
		var g_hip := Vector2(cx - 38.0 + tx, floor_y - 90.0)
		var g_chest := Vector2(cx - 88.0 + tx * 0.7, floor_y - 150.0)
		var g_head := Vector2(cx - 106.0 + tx * 0.6, floor_y - 194.0)
		contact_pt = Vector2(cx - 6.0 + tx * 0.6, floor_y - 86.0)

		# Receiver on hands & knees
		canvas.draw_line(r_hip, Vector2(cx + 4.0, floor_y - 12.0), r_skin, 25.0 + receiver.hips * 10.0, true)
		canvas.draw_line(r_chest, Vector2(cx + 116.0, floor_y - 12.0), r_skin, 18.0, true)
		canvas.draw_line(r_hip, r_chest, r_skin, 30.0 + receiver.build * 15.0, true)
		var butt_r := 18.0 + receiver.butt * 19.0
		canvas.draw_circle(r_hip + Vector2(-14.0, 2.0 + r_jig.butt_y * 0.8), butt_r, r_skin)
		canvas.draw_arc(r_hip + Vector2(-14.0, 2.0 + r_jig.butt_y * 0.8), butt_r, 0.0, TAU, 16, outline, 1.2, true)
		if receiver.belly_size() > 0.05:
			var bel_r := 16.0 + receiver.belly_size() * 26.0
			canvas.draw_circle(r_hip.lerp(r_chest, 0.45) + Vector2(0, 22.0 + r_jig.belly_y * 0.9), bel_r, r_skin.lightened(0.03))
		if receiver.bust > 0.12:
			var bust_r := 12.0 + receiver.bust * 20.0
			var bp := r_chest + Vector2(-6.0 + r_jig.bust_x * 0.7, 22.0 + r_jig.bust_y * 0.95)
			canvas.draw_circle(bp, bust_r, r_skin)
			canvas.draw_circle(bp + Vector2(0, bust_r * 0.55), maxf(3.0, bust_r * 0.2), r_skin.lerp(Color(0.76, 0.34, 0.38), 0.55))
		_draw_expressive_head(canvas, r_head, 24.0, receiver, arousal, phase, is_climax)

		# Giver behind
		if giver.has_penis():
			var c_col := g_skin.lerp(Color(0.80, 0.36, 0.42), 0.38)
			var shaft_w := 11.0 + clampf((giver.cock_girth_in - 4.0) / 4.5, 0.0, 1.0) * 10.0
			var ball_r := 9.0 + giver.ball_size * 12.0
			canvas.draw_circle(g_hip + Vector2(10.0 + g_jig.balls_x * 0.8, 18.0 + g_jig.balls_y * 0.8), ball_r, g_skin.darkened(0.14))
			canvas.draw_line(g_hip + Vector2(8.0, 2.0), r_hip + Vector2(-8.0, 2.0), c_col, shaft_w, true)
		canvas.draw_line(g_hip, Vector2(cx - 58.0, floor_y - 12.0), g_skin, 25.0, true)
		canvas.draw_line(g_hip, g_chest, g_skin, 32.0 + giver.build * 15.0, true)
		canvas.draw_line(g_chest, r_hip + Vector2(-4.0, -8.0), g_skin, 16.0, true) # Hands gripping hips
		if giver.bust > 0.12:
			canvas.draw_circle(g_chest + Vector2(16.0 + g_jig.bust_x * 0.6, 12.0 + g_jig.bust_y * 0.8), 10.0 + giver.bust * 18.0, g_skin)
		_draw_expressive_head(canvas, g_head, 24.0, giver, arousal, phase + 0.4, is_climax)

	elif position_id == "standing":
		# Standing embrace against shelter wall with lifted leg & hip thrust
		var tx := thrust * 20.0
		var r_hip := Vector2(cx + 42.0 + tx * 0.35, floor_y - 108.0 + hip_roll * 0.35)
		var r_chest := Vector2(cx + 48.0 + tx * 0.2, floor_y - 186.0)
		var r_head := Vector2(cx + 48.0, floor_y - 232.0)
		var g_hip := Vector2(cx - 12.0 + tx, floor_y - 108.0)
		var g_chest := Vector2(cx - 24.0 + tx * 0.6, floor_y - 188.0)
		var g_head := Vector2(cx - 22.0 + tx * 0.5, floor_y - 236.0)
		contact_pt = Vector2(cx + 16.0 + tx * 0.5, floor_y - 106.0)

		canvas.draw_line(r_hip, Vector2(cx + 48.0, floor_y - 8.0), r_skin, 24.0, true)
		canvas.draw_line(r_hip, Vector2(cx - 18.0, floor_y - 98.0), r_skin, 22.0, true) # Wrapped leg
		canvas.draw_line(r_hip, r_chest, r_skin, 30.0 + receiver.build * 15.0, true)
		if receiver.belly_size() > 0.05:
			canvas.draw_circle(r_hip + Vector2(-18.0, -28.0 + r_jig.belly_y * 0.8), 15.0 + receiver.belly_size() * 25.0, r_skin.lightened(0.03))
		if receiver.bust > 0.12:
			canvas.draw_circle(r_chest + Vector2(-18.0 + r_jig.bust_x * 0.6, 12.0 + r_jig.bust_y * 0.85), 12.0 + receiver.bust * 20.0, r_skin)
		_draw_expressive_head(canvas, r_head, 23.0, receiver, arousal, phase, is_climax)

		if giver.has_penis():
			var c_col := g_skin.lerp(Color(0.80, 0.36, 0.42), 0.38)
			var shaft_w := 11.0 + clampf((giver.cock_girth_in - 4.0) / 4.5, 0.0, 1.0) * 10.0
			var ball_r := 9.0 + giver.ball_size * 12.0
			canvas.draw_circle(g_hip + Vector2(10.0 + g_jig.balls_x * 0.7, 18.0 + g_jig.balls_y * 0.8), ball_r, g_skin.darkened(0.14))
			canvas.draw_line(g_hip + Vector2(8.0, 0.0), r_hip + Vector2(-8.0, 0.0), c_col, shaft_w, true)

		canvas.draw_line(g_hip, Vector2(cx - 28.0, floor_y - 8.0), g_skin, 25.0, true)
		canvas.draw_line(g_hip, g_chest, g_skin, 32.0 + giver.build * 15.0, true)
		canvas.draw_line(g_chest, r_hip + Vector2(6.0, 8.0), g_skin, 16.0, true)
		if giver.bust > 0.12:
			canvas.draw_circle(g_chest + Vector2(16.0 + g_jig.bust_x * 0.6, 12.0 + g_jig.bust_y * 0.8), 10.0 + giver.bust * 18.0, g_skin)
		_draw_expressive_head(canvas, g_head, 23.0, giver, arousal, phase + 0.3, is_climax)

	else: # missionary
		var tx := thrust * 24.0
		var r_hip := Vector2(cx + 18.0 + tx * 0.3, floor_y - 30.0)
		var r_chest := Vector2(cx + 104.0 + tx * 0.2, floor_y - 36.0)
		var r_head := Vector2(cx + 148.0 + tx * 0.2, floor_y - 54.0)
		var g_hip := Vector2(cx - 28.0 + tx, floor_y - 58.0 + hip_roll * 0.45)
		var g_chest := Vector2(cx + 42.0 + tx * 0.65, floor_y - 116.0)
		var g_head := Vector2(cx + 88.0 + tx * 0.55, floor_y - 142.0)
		contact_pt = Vector2(cx - 2.0 + tx * 0.5, floor_y - 40.0)

		# Receiver on back
		canvas.draw_line(r_head, r_chest, r_skin, 18.0, true)
		canvas.draw_line(r_chest, r_hip, r_skin, 32.0 + receiver.build * 16.0, true)
		canvas.draw_line(r_hip, Vector2(cx - 56.0, floor_y - 84.0), r_skin, 23.0 + receiver.hips * 9.0, true) # Raised legs
		if receiver.belly_size() > 0.05:
			canvas.draw_circle(r_hip.lerp(r_chest, 0.45) + Vector2(0, -18.0 + r_jig.belly_y * 0.8), 16.0 + receiver.belly_size() * 26.0, r_skin.lightened(0.03))
		if receiver.bust > 0.12:
			var bust_r := 12.0 + receiver.bust * 20.0
			var bp := r_chest + Vector2(-8.0 + r_jig.bust_x * 0.6, -18.0 + r_jig.bust_y * 0.85)
			canvas.draw_circle(bp, bust_r, r_skin)
			canvas.draw_circle(bp + Vector2(0, -bust_r * 0.55), maxf(3.0, bust_r * 0.2), r_skin.lerp(Color(0.76, 0.34, 0.38), 0.55))
		_draw_expressive_head(canvas, r_head, 24.0, receiver, arousal, phase, is_climax)

		# Penis & balls
		if giver.has_penis():
			var c_col := g_skin.lerp(Color(0.80, 0.36, 0.42), 0.38)
			var shaft_w := 11.0 + clampf((giver.cock_girth_in - 4.0) / 4.5, 0.0, 1.0) * 10.0
			var ball_r := 9.0 + giver.ball_size * 12.0
			canvas.draw_circle(g_hip + Vector2(6.0 + g_jig.balls_x * 0.7, 16.0 + g_jig.balls_y * 0.8), ball_r, g_skin.darkened(0.14))
			canvas.draw_line(g_hip + Vector2(10.0, 6.0), r_hip + Vector2(-8.0, -4.0), c_col, shaft_w, true)

		# Giver above
		canvas.draw_line(g_hip, Vector2(cx - 116.0, floor_y - 14.0), g_skin, 25.0, true)
		canvas.draw_line(g_hip, g_chest, g_skin, 32.0 + giver.build * 16.0, true)
		canvas.draw_line(g_chest, Vector2(cx + 92.0, floor_y - 24.0), g_skin, 16.0, true)
		if giver.bust > 0.12:
			canvas.draw_circle(g_chest + Vector2(6.0 + g_jig.bust_x * 0.6, 18.0 + g_jig.bust_y * 0.85), 10.0 + giver.bust * 18.0, g_skin)
		_draw_expressive_head(canvas, g_head, 24.0, giver, arousal, phase + 0.4, is_climax)

	# Visible creampie / fluid burst & dripping overflow on climax
	if climax_t > 0.0:
		var fluid_col := Color(0.97, 0.96, 0.92, clampf(climax_t * 1.1, 0.35, 0.95))
		var pulse := 1.0 + sin(climax_t * 18.0) * 0.25
		canvas.draw_circle(contact_pt, 13.0 * pulse, fluid_col)
		for i in 6:
			var ang := float(i) * 1.05 + climax_t * 2.0
			var dist := 14.0 + float(i) * 6.5 + (1.0 - minf(1.0, climax_t)) * 18.0
			var drop := contact_pt + Vector2(cos(ang) * dist * 0.8, absf(sin(ang)) * dist + 10.0)
			canvas.draw_circle(drop, 4.2 + float(i % 3) * 1.4, fluid_col)
