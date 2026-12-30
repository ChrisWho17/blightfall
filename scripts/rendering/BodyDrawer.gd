extends RefCounted
class_name BodyDrawer

# Draws a side-view platformer survivor at foot position pos (feet at pos.y).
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
	is_grabbed: bool = false
) -> void:
	var s := profile.height_scale()
	var dir := 1.0 if facing >= 0.0 else -1.0
	var skin := profile.skin_color
	var outfit := profile.outfit_color
	var accent := profile.accent_color
	var outline := Color(0.08, 0.07, 0.09, 0.92)

	var stride := 0.0
	var bob := 0.0
	if anim_state == "run":
		stride = sin(anim_time * 13.0) * 11.0 * s
		bob = abs(cos(anim_time * 13.0)) * 3.0 * s
	elif anim_state == "climb":
		stride = sin(anim_time * 10.0) * 7.0 * s
	elif anim_state == "jump":
		stride = 8.0 * s
	if is_grabbed:
		bob += sin(anim_time * 28.0) * 2.5

	var hip_y := pos.y - 30.0 * s - bob
	var waist_y := pos.y - 44.0 * s - bob
	var chest_y := pos.y - 58.0 * s - bob
	var head_y := pos.y - 72.0 * s - bob

	var torso_w := (9.5 + profile.build * 6.0 + profile.muscle * 2.5) * s
	var hip_w := (9.0 + profile.hips * 6.0 + profile.build * 3.0) * s

	# Ground shadow
	canvas.draw_circle(Vector2(pos.x, pos.y + 1.0), 14.0 * s, Color(0, 0, 0, 0.28))

	# Optional furry tail behind body
	if profile.species != BodyProfile.SPECIES_HUMAN:
		_draw_side_tail(canvas, Vector2(pos.x - dir * hip_w * 0.6, hip_y), dir, s, profile, anim_time)

	# Back leg
	var back_foot := Vector2(pos.x - stride * dir, pos.y - 2.0)
	var front_foot := Vector2(pos.x + stride * dir, pos.y - 2.0)
	canvas.draw_line(Vector2(pos.x - dir * 2.0, hip_y), back_foot, outfit.darkened(0.32), 6.5 * s, true)
	canvas.draw_circle(back_foot, 3.6 * s, Color(0.14, 0.12, 0.12))

	# Front leg
	canvas.draw_line(Vector2(pos.x + dir * 2.0, hip_y), front_foot, outfit.darkened(0.14), 7.0 * s, true)
	canvas.draw_circle(front_foot, 3.8 * s, Color(0.18, 0.15, 0.14))

	# Butt contour (back of hip)
	var butt_r := (5.5 + profile.butt * 6.0) * s
	canvas.draw_circle(Vector2(pos.x - dir * (hip_w * 0.55), hip_y + 2.0 * s), butt_r, outfit.darkened(0.08))

	# Torso polygon
	var torso_pts := PackedVector2Array([
		Vector2(pos.x - torso_w * 0.65, chest_y - 4.0 * s),
		Vector2(pos.x + torso_w * 0.65, chest_y - 4.0 * s),
		Vector2(pos.x + hip_w * 0.62, hip_y + 4.0 * s),
		Vector2(pos.x - hip_w * 0.62, hip_y + 4.0 * s),
	])
	canvas.draw_colored_polygon(torso_pts, outfit)
	canvas.draw_polyline(torso_pts + PackedVector2Array([torso_pts[0]]), outline, 1.5, true)

	# Belt / accent trim
	canvas.draw_line(
		Vector2(pos.x - hip_w * 0.65, waist_y + 8.0 * s),
		Vector2(pos.x + hip_w * 0.65, waist_y + 8.0 * s),
		accent, 3.0 * s, true
	)

	# Bust silhouette (front of chest)
	if profile.bust > 0.15:
		var bust_r := (3.5 + profile.bust * 6.8) * s
		canvas.draw_circle(Vector2(pos.x + dir * (torso_w * 0.52), chest_y + 4.0 * s), bust_r, outfit.lightened(0.08))

	# Visible pregnancy belly curve
	var belly := profile.belly_size()
	if belly > 0.05:
		var belly_r := (4.5 + belly * 10.5) * s
		canvas.draw_circle(Vector2(pos.x + dir * (torso_w * 0.45 + belly * 5.0 * s), waist_y + 6.0 * s), belly_r, outfit.lightened(0.05))

	# Head & Hair
	var head_r := 9.2 * s
	var head_pos := Vector2(pos.x + dir * 1.0, head_y)
	canvas.draw_circle(head_pos, head_r, skin)
	canvas.draw_arc(head_pos, head_r, 0.0, TAU, 20, outline, 1.4, true)
	# Hair cap
	canvas.draw_arc(head_pos + Vector2(-dir * 1.5, -2.0 * s), head_r * 0.92, PI * 0.85, TAU * 1.08, 16, profile.hair_color, 4.8 * s, true)
	# Eye
	canvas.draw_circle(head_pos + Vector2(dir * 4.2 * s, -1.0 * s), 1.6 * s, Color(0.10, 0.10, 0.12))

	# Furry ears
	if profile.species != BodyProfile.SPECIES_HUMAN:
		_draw_ears(canvas, head_pos, head_r, dir, profile)

	# Weapon & Aiming Arm
	if weapon_id != "":
		var shoulder := Vector2(pos.x + dir * 2.0, chest_y + 1.0 * s)
		var kick := recoil * 5.5
		var gun_start := shoulder + Vector2(dir * (10.0 * s - kick), 2.0 * s)
		var w_stats: Dictionary = WeaponData.BASE.get(weapon_id, WeaponData.BASE["pistol"])
		var m_len := float(w_stats["muzzle_len"]) * s
		var gun_end := gun_start + Vector2(dir * m_len, 0.0)
		var gun_col: Color = w_stats["color"]
		# Arm
		canvas.draw_line(shoulder, gun_start + Vector2(dir * 4.0, 2.0), skin.lerp(outfit, 0.55), 5.0 * s, true)
		# Gun receiver & barrel
		var thick := 5.8 * s if weapon_id == "shotgun" else (5.0 * s if weapon_id == "smg" else 4.2 * s)
		canvas.draw_line(gun_start, gun_end, gun_col, thick, true)
		canvas.draw_line(gun_start + Vector2(0, 3.0), gun_start + Vector2(-dir * 4.0, 7.0), gun_col.darkened(0.25), 3.0 * s, true)
		# Muzzle flash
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

# Draws stylized post-virus undead enemy (combat-only, zero gore).
static func draw_undead(
	canvas: CanvasItem,
	pos: Vector2,
	facing: float,
	kind: String,
	anim_time: float,
	hp_ratio: float,
	flash_t: float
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

	var shamble := sin(anim_time * (14.0 if kind == "runner" else 6.5)) * 9.0 * s
	var hunch := dir * (8.0 if kind == "runner" else 4.5) * s
	var hip_y := pos.y - 29.0 * s
	var chest_y := pos.y - 54.0 * s
	var head_y := pos.y - 68.0 * s

	# Shadow
	canvas.draw_circle(Vector2(pos.x, pos.y + 1.0), 15.0 * s, Color(0, 0, 0, 0.32))
	# Legs
	canvas.draw_line(Vector2(pos.x, hip_y), Vector2(pos.x - shamble * dir, pos.y - 2.0), coat.darkened(0.25), 6.5 * s, true)
	canvas.draw_line(Vector2(pos.x, hip_y), Vector2(pos.x + shamble * dir, pos.y - 2.0), coat.darkened(0.1), 7.0 * s, true)
	# Torso
	var w := (13.5 if kind == "brute" else 10.0) * s
	var pts := PackedVector2Array([
		Vector2(pos.x + hunch - w * 0.7, chest_y),
		Vector2(pos.x + hunch + w * 0.7, chest_y),
		Vector2(pos.x + w * 0.55, hip_y + 4.0),
		Vector2(pos.x - w * 0.55, hip_y + 4.0),
	])
	canvas.draw_colored_polygon(pts, coat)
	# Outstretched grasping arms
	var reach := Vector2(pos.x + hunch + dir * (22.0 * s), chest_y + 6.0 * s + sin(anim_time * 8.0) * 3.0)
	canvas.draw_line(Vector2(pos.x + hunch, chest_y + 4.0 * s), reach, skin, 5.5 * s, true)
	# Head
	var head_pos := Vector2(pos.x + hunch + dir * 3.0 * s, head_y)
	canvas.draw_circle(head_pos, 9.2 * s, skin)
	canvas.draw_circle(head_pos + Vector2(dir * 4.5 * s, -1.0 * s), 2.1 * s, eye_col)

	# HP Bar if damaged
	if hp_ratio < 0.99 and hp_ratio > 0.0:
		var bw := 38.0 * s
		var by := head_y - 18.0 * s
		canvas.draw_rect(Rect2(pos.x - bw * 0.5, by, bw, 5.0), Color(0.10, 0.10, 0.12, 0.85))
		canvas.draw_rect(Rect2(pos.x - bw * 0.5, by, bw * clampf(hp_ratio, 0.0, 1.0), 5.0), Color(0.86, 0.28, 0.24))

# Draws a detailed front/3-quarter close-up body portrait inside rect for Character Creator,
# Seducer Proposition Card, and Consensual Scene Overlay.
static func draw_portrait(
	canvas: CanvasItem,
	rect: Rect2,
	profile: BodyProfile,
	clothed: bool = true,
	arousal: float = 0.0,
	motion_phase: float = 0.0
) -> void:
	# Soft backdrop card
	canvas.draw_rect(rect, Color(0.11, 0.10, 0.13, 0.92))
	canvas.draw_rect(rect, Color(0.32, 0.27, 0.24, 0.75), false, 1.5)

	var cx := rect.position.x + rect.size.x * 0.5
	var bottom_y := rect.position.y + rect.size.y * 0.94
	var base_h := rect.size.y * 0.82
	var hs := clampf(profile.height_in / 68.0, 0.84, 1.18)
	var fig_h := minf(base_h * hs, rect.size.y * 0.86)
	var bob := sin(motion_phase) * 5.0 * clampf(arousal, 0.0, 1.0)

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

	# Furry tail behind
	if profile.species != BodyProfile.SPECIES_HUMAN:
		var wag := sin(motion_phase * 0.7 + 1.0) * 10.0
		var tail_root := Vector2(cx + hip_w * 0.65, hip_y)
		var tail_tip := Vector2(cx + hip_w * 1.65, hip_y - fig_h * 0.10 + wag)
		if profile.species == "bunny":
			canvas.draw_circle(Vector2(cx + hip_w * 0.85, hip_y), fig_h * 0.05, skin.lightened(0.18))
		else:
			canvas.draw_line(tail_root, tail_tip, skin_shade, fig_h * 0.048, true)

	# Legs
	var left_hip := Vector2(cx - hip_w * 0.48, hip_y)
	var right_hip := Vector2(cx + hip_w * 0.48, hip_y)
	var leg_col := outfit.darkened(0.18) if clothed else skin
	canvas.draw_line(left_hip, Vector2(cx - hip_w * 0.44, knee_y), leg_col, thigh_w * 1.65, true)
	canvas.draw_line(right_hip, Vector2(cx + hip_w * 0.44, knee_y), leg_col, thigh_w * 1.65, true)
	canvas.draw_line(Vector2(cx - hip_w * 0.44, knee_y), Vector2(cx - hip_w * 0.40, foot_y), leg_col, thigh_w * 1.2, true)
	canvas.draw_line(Vector2(cx + hip_w * 0.44, knee_y), Vector2(cx + hip_w * 0.40, foot_y), leg_col, thigh_w * 1.2, true)

	# Arms
	var arm_w := fig_h * (0.032 + profile.muscle * 0.015 + profile.build * 0.012)
	canvas.draw_line(Vector2(cx - sh_w, sh_y + 4.0), Vector2(cx - sh_w * 1.22, hip_y + 10.0), skin, arm_w, true)
	canvas.draw_line(Vector2(cx + sh_w, sh_y + 4.0), Vector2(cx + sh_w * 1.22, hip_y + 10.0), skin, arm_w, true)

	# Torso silhouette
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

	# Neck
	canvas.draw_line(Vector2(cx, head_y + head_r * 0.7), Vector2(cx, sh_y + 3.0), skin, head_r * 0.58, true)

	# Bust
	if profile.bust > 0.10:
		var br := fig_h * (0.032 + profile.bust * 0.056)
		var b_sep := fig_h * (0.044 + profile.bust * 0.016)
		var b_col := outfit.lightened(0.08) if clothed else skin
		var lb := Vector2(cx - b_sep, chest_y + br * 0.18)
		var rb := Vector2(cx + b_sep, chest_y + br * 0.18)
		canvas.draw_circle(lb, br, b_col)
		canvas.draw_circle(rb, br, b_col)
		canvas.draw_arc(lb, br, 0.2, PI - 0.2, 16, outline, 1.2, true)
		canvas.draw_arc(rb, br, 0.2, PI - 0.2, 16, outline, 1.2, true)
		if not clothed:
			var nip_col := skin.lerp(Color(0.76, 0.34, 0.38), 0.55)
			canvas.draw_circle(lb + Vector2(0, br * 0.16), maxf(2.2, br * 0.22), nip_col)
			canvas.draw_circle(rb + Vector2(0, br * 0.16), maxf(2.2, br * 0.22), nip_col)

	# Pregnancy belly
	var belly := profile.belly_size()
	if belly > 0.05:
		var bel_r := fig_h * (0.055 + belly * 0.075)
		var bel_col := outfit.lightened(0.05) if clothed else skin.lightened(0.03)
		canvas.draw_circle(Vector2(cx, waist_y + fig_h * 0.065), bel_r, bel_col)
		canvas.draw_arc(Vector2(cx, waist_y + fig_h * 0.065), bel_r, 0.25, PI - 0.25, 18, outline, 1.2, true)

	# Unclothed lower anatomy (varied length, girth, ball size, style)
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
			# Balls
			canvas.draw_circle(Vector2(cx - ball_r * 0.72, crotch_y + ball_r * 0.9), ball_r, skin_shade)
			canvas.draw_circle(Vector2(cx + ball_r * 0.72, crotch_y + ball_r * 0.9), ball_r, skin_shade)
			# Shaft (angled upward slightly when aroused)
			var tip := Vector2(cx, crotch_y + shaft_len * (0.75 - arousal * 1.15))
			canvas.draw_line(Vector2(cx, crotch_y), tip, c_col, shaft_w, true)
			canvas.draw_circle(tip, shaft_w * 0.58, c_col.lightened(0.08))
			if profile.cock_style == "canine":
				canvas.draw_circle(Vector2(cx, crotch_y).lerp(tip, 0.28), shaft_w * 0.74, c_col.darkened(0.08))

	# Head & Face
	var head_pos := Vector2(cx, head_y)
	canvas.draw_circle(head_pos, head_r, skin)
	canvas.draw_arc(head_pos, head_r, 0.0, TAU, 24, outline, 1.4, true)
	# Hair
	canvas.draw_arc(head_pos + Vector2(0, -head_r * 0.12), head_r * 1.02, PI * 0.92, TAU * 1.04, 20, profile.hair_color, head_r * 0.45, true)
	# Furry ears
	if profile.species != BodyProfile.SPECIES_HUMAN:
		_draw_ears(canvas, head_pos - Vector2(head_r * 0.42, 0), head_r, -1.0, profile)
		_draw_ears(canvas, head_pos + Vector2(head_r * 0.42, 0), head_r, 1.0, profile)
	# Eyes
	canvas.draw_circle(head_pos + Vector2(-head_r * 0.34, -head_r * 0.06), head_r * 0.13, Color(0.10, 0.10, 0.14))
	canvas.draw_circle(head_pos + Vector2(head_r * 0.34, -head_r * 0.06), head_r * 0.13, Color(0.10, 0.10, 0.14))
	# Blush when aroused
	if arousal > 0.15:
		var blush := Color(0.95, 0.36, 0.44, 0.38 * clampf(arousal, 0.0, 1.0))
		canvas.draw_circle(head_pos + Vector2(-head_r * 0.46, head_r * 0.18), head_r * 0.22, blush)
		canvas.draw_circle(head_pos + Vector2(head_r * 0.46, head_r * 0.18), head_r * 0.22, blush)
	# Mouth
	var mouth_y := head_y + head_r * 0.36
	if arousal > 0.45:
		canvas.draw_circle(Vector2(cx, mouth_y), head_r * 0.16, Color(0.62, 0.20, 0.26))
	else:
		canvas.draw_arc(Vector2(cx, mouth_y - 2.0), head_r * 0.24, 0.2, PI - 0.2, 10, Color(0.45, 0.20, 0.22), 1.6, true)
