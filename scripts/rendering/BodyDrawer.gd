extends RefCounted
class_name BodyDrawer

# Blightfall v0.3.0: Smooth 2.5D mature adult (21+, ~1:7.3 head-to-body ratio) procedural character renderer.
# Allocation-conscious curved-polygon anatomy, 2.5D skin shading + rim light, detailed breasts/nipples,
# sculpted cock/glans/vein/testicles (flaccid->partial->erect), vulva detail, and 4-stage survivor clothing.

const ADULT_HEAD_RATIO := 0.135 # Mature adult (~1:7.4 head-to-height ratio; never chibi)

static func _ellipse_pts(center: Vector2, rx: float, ry: float, segs: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var a := (float(i) / float(segs)) * TAU
		pts[i] = Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry)
	return pts

static func _capsule_poly(a: Vector2, b: Vector2, ra: float, rb: float) -> PackedVector2Array:
	var d := b - a
	var l := maxf(0.001, d.length())
	var n := Vector2(-d.y / l, d.x / l)
	var mid := (a + b) * 0.5
	var rm := (ra + rb) * 0.52
	return PackedVector2Array([
		a + n * ra,
		mid + n * rm,
		b + n * rb,
		b - n * rb,
		mid - n * rm,
		a - n * ra,
	])

static func _draw_limb(canvas: CanvasItem, a: Vector2, b: Vector2, ra: float, rb: float, col: Color, rim_col: Color) -> void:
	var poly := _capsule_poly(a, b, ra, rb)
	canvas.draw_colored_polygon(poly, col)
	canvas.draw_circle(a, ra * 0.96, col)
	canvas.draw_circle(b, rb * 0.94, col)
	# Subtle 2.5D rim highlight on leading edge
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	canvas.draw_line(a + n * (ra * 0.72), b + n * (rb * 0.72), rim_col, 1.4, true)

# ==============================================================================
# 1. OVERWORLD SIDE-VIEW PLATFORMER SPRITE (2.5D mature proportions + clothing)
# ==============================================================================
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
	jiggle: JiggleBody = null,
	collapsed: bool = false
) -> void:
	var s := profile.height_scale()
	var sx := s * squash_x
	var sy := s * squash_y
	var dir := 1.0 if facing >= 0.0 else -1.0
	var skin := profile.effective_skin_color()
	var skin_rim := skin.lightened(0.22)
	var top_col := profile.top_color
	var bot_col := profile.bottom_color
	var accent := profile.accent_color
	var outline := Color(0.10, 0.08, 0.11, 0.88)

	# In-world collapsed knockdown pose (non-sexual, right on the street)
	if collapsed:
		canvas.draw_circle(Vector2(pos.x, pos.y - 4.0), 26.0 * s, Color(0, 0, 0, 0.34))
		var hip := Vector2(pos.x - dir * 6.0, pos.y - 11.0 * s)
		var chest := Vector2(pos.x + dir * 20.0 * s, pos.y - 14.0 * s)
		var head := Vector2(pos.x + dir * 34.0 * s, pos.y - 16.0 * s)
		_draw_limb(canvas, hip, Vector2(pos.x - dir * 34.0 * s, pos.y - 6.0), 6.5 * s, 4.5 * s, bot_col, bot_col.lightened(0.15))
		_draw_limb(canvas, hip, chest, 8.5 * s, 9.0 * s, top_col, top_col.lightened(0.18))
		_draw_adult_head_side(canvas, head, 7.6 * s, dir, profile, 0.0, anim_time, false, true)
		return

	var stride := 0.0
	var bob := 0.0
	var lean := 0.0
	if anim_state == "run":
		var cyc := anim_time * 13.0
		stride = sin(cyc) * 12.0 * sx
		bob = pow(absf(cos(cyc)), 1.4) * 3.6 * sy
		lean = dir * 4.0 * sx
	elif anim_state == "climb":
		stride = sin(anim_time * 10.0) * 7.5 * sx
		bob = sin(anim_time * 10.0) * 2.0 * sy
	elif anim_state == "jump":
		stride = 9.0 * sx
		lean = dir * 2.8 * sx
	else:
		bob = sin(anim_time * 3.0) * 1.1 * sy
	if is_grabbed:
		bob += sin(anim_time * 28.0) * 2.5

	var j_bust_y := (jiggle.bust_y * 0.35) if jiggle != null else 0.0
	var j_bust_x := (jiggle.bust_x * 0.25) if jiggle != null else 0.0
	var j_butt_y := (jiggle.butt_y * 0.35) if jiggle != null else 0.0
	var j_belly_y := (jiggle.belly_y * 0.35) if jiggle != null else 0.0

	# Mature adult vertical proportions (~78px tall at 1.0 scale, head radius ~7.2px -> ~1:5.5..1:7 visual)
	var hip_y := pos.y - 36.0 * sy - bob
	var waist_y := pos.y - 49.0 * sy - bob
	var chest_y := pos.y - 61.0 * sy - bob
	var head_y := pos.y - 74.0 * sy - bob
	var torso_w := (8.0 + profile.build * 5.2 + profile.muscle * 2.0) * sx
	var hip_w := (8.2 + profile.hips * 5.2 + profile.build * 2.6) * sx

	canvas.draw_circle(Vector2(pos.x, pos.y + 1.0), 15.0 * sx, Color(0, 0, 0, 0.30))

	if profile.effective_species() != BodyProfile.SPECIES_HUMAN:
		_draw_side_tail(canvas, Vector2(pos.x - dir * hip_w * 0.65, hip_y), dir, s, profile, anim_time)

	# Curved legs with knee joint & boots
	var shorts_skin := (profile.bottom_style == "shorts" or profile.bottom_style == "skirt")
	var thigh_col := bot_col if not shorts_skin else skin
	var back_knee := Vector2(pos.x - stride * 0.55 * dir + dir * 2.0, pos.y - 18.0 * sy)
	var back_foot := Vector2(pos.x - stride * dir, pos.y - 3.0 - maxf(0.0, -stride * 0.22))
	var front_knee := Vector2(pos.x + stride * 0.55 * dir + dir * 3.0, pos.y - 18.0 * sy)
	var front_foot := Vector2(pos.x + stride * dir, pos.y - 3.0 - maxf(0.0, stride * 0.22))
	var boot_col := Color(0.16, 0.14, 0.13) if profile.boots_style == "combat_boots" else Color(0.26, 0.26, 0.30)

	_draw_limb(canvas, Vector2(pos.x - dir * 1.5, hip_y), back_knee, 5.4 * sx, 4.2 * sx, bot_col.darkened(0.22), bot_col)
	_draw_limb(canvas, back_knee, back_foot, 4.0 * sx, 3.2 * sx, thigh_col.darkened(0.22), thigh_col)
	canvas.draw_colored_polygon(_ellipse_pts(back_foot + Vector2(dir * 2.5, 0), 5.2 * sx, 3.0 * sy, 10), boot_col)

	_draw_limb(canvas, Vector2(pos.x + dir * 1.5, hip_y), front_knee, 5.8 * sx, 4.4 * sx, bot_col, bot_col.lightened(0.15))
	_draw_limb(canvas, front_knee, front_foot, 4.2 * sx, 3.3 * sx, thigh_col, thigh_col.lightened(0.14))
	canvas.draw_colored_polygon(_ellipse_pts(front_foot + Vector2(dir * 2.8, 0), 5.5 * sx, 3.2 * sy, 10), boot_col.lightened(0.08))

	# Curved butt contour
	var butt_r := (5.0 + profile.butt * 5.8) * s
	canvas.draw_circle(Vector2(pos.x - dir * (hip_w * 0.54), hip_y + 1.5 * sy + j_butt_y), butt_r, bot_col.darkened(0.06))

	# Curved hourglass torso polygon
	var torso_pts := PackedVector2Array([
		Vector2(pos.x + lean - torso_w * 0.62, chest_y - 3.5 * sy),
		Vector2(pos.x + lean + torso_w * 0.62, chest_y - 3.5 * sy),
		Vector2(pos.x + lean * 0.5 + torso_w * 0.46, waist_y),
		Vector2(pos.x + hip_w * 0.64, hip_y + 3.0 * sy),
		Vector2(pos.x - hip_w * 0.64, hip_y + 3.0 * sy),
		Vector2(pos.x + lean * 0.5 - torso_w * 0.48, waist_y),
	])
	canvas.draw_colored_polygon(torso_pts, top_col)
	canvas.draw_polyline(torso_pts + PackedVector2Array([torso_pts[0]]), outline, 1.3, true)

	# Skirt hem if wearing skirt
	if profile.bottom_style == "skirt":
		var sk := PackedVector2Array([
			Vector2(pos.x - hip_w * 0.68, hip_y - 1.0),
			Vector2(pos.x + hip_w * 0.68, hip_y - 1.0),
			Vector2(pos.x + hip_w * 0.92, hip_y + 14.0 * sy),
			Vector2(pos.x - hip_w * 0.92, hip_y + 14.0 * sy),
		])
		canvas.draw_colored_polygon(sk, bot_col)

	# Belt / accent
	canvas.draw_line(Vector2(pos.x + lean * 0.4 - hip_w * 0.62, waist_y + 7.0 * sy), Vector2(pos.x + lean * 0.4 + hip_w * 0.62, waist_y + 7.0 * sy), accent, 2.6 * sy, true)

	# Bust silhouette with perkiness & jiggle
	if profile.bust > 0.14:
		var bust_r := (3.2 + profile.bust * 6.6) * s
		var sag := (1.0 - profile.perkiness) * 3.2 * sy
		canvas.draw_circle(Vector2(pos.x + lean + dir * (torso_w * 0.52) + j_bust_x, chest_y + 3.2 * sy + sag + j_bust_y), bust_r, top_col.lightened(0.08))

	# Visible pregnancy belly curve
	var belly := profile.belly_size()
	if belly > 0.05:
		var belly_r := (4.5 + belly * 10.5) * s
		canvas.draw_circle(Vector2(pos.x + lean * 0.5 + dir * (torso_w * 0.45 + belly * 5.2 * sx), waist_y + 6.0 * sy + j_belly_y), belly_r, top_col.lightened(0.05))

	# Neck & mature adult side head
	var head_pos := Vector2(pos.x + lean + dir * 1.2, head_y)
	_draw_limb(canvas, Vector2(pos.x + lean, chest_y - 3.0 * sy), head_pos + Vector2(0, 5.0 * sy), 3.4 * sx, 3.0 * sx, skin, skin_rim)
	_draw_adult_head_side(canvas, head_pos, 7.6 * s, dir, profile, 0.0, anim_time, false, false)

	# Aiming arm & gun
	if weapon_id != "":
		var shoulder := Vector2(pos.x + lean + dir * 2.0, chest_y + 1.0 * sy)
		var kick := recoil * 6.0
		var reload_tilt := sin(reload_prog * PI) * 14.0 if reload_prog > 0.0 else 0.0
		var gun_start := shoulder + Vector2(dir * (10.5 * sx - kick), 2.0 * sy + reload_tilt * 0.3)
		var w_stats: Dictionary = WeaponData.BASE.get(weapon_id, WeaponData.BASE["pistol"])
		var m_len := float(w_stats["muzzle_len"]) * s
		var gun_end := gun_start + Vector2(dir * m_len, -reload_tilt)
		var gun_col: Color = w_stats["color"]
		var arm_col := top_col.lightened(0.06) if (profile.top_style == "jacket" or profile.top_style == "hoodie") else skin
		_draw_limb(canvas, shoulder, gun_start + Vector2(dir * 3.0, 2.0), 3.4 * s, 2.8 * s, arm_col, skin_rim)
		var thick := 5.6 * s if weapon_id == "shotgun" else (4.8 * s if weapon_id == "smg" else 4.0 * s)
		canvas.draw_line(gun_start, gun_end, gun_col, thick, true)
		canvas.draw_line(gun_start + Vector2(0, 3.0), gun_start + Vector2(-dir * 4.0, 7.0), gun_col.darkened(0.25), 2.8 * s, true)
		if muzzle_flash > 0.01:
			var flash_r := (10.0 + muzzle_flash * 14.0) * s
			canvas.draw_circle(gun_end + Vector2(dir * 6.0, 0.0), flash_r, Color(1.0, 0.85, 0.35, 0.85))
			canvas.draw_circle(gun_end + Vector2(dir * 10.0, 0.0), flash_r * 0.55, Color(1.0, 0.98, 0.85, 0.95))

static func _draw_adult_head_side(canvas: CanvasItem, head_pos: Vector2, r: float, dir: float, profile: BodyProfile, arousal: float, t: float, is_climax: bool, eyes_closed: bool) -> void:
	var skin := profile.effective_skin_color()
	var outline := Color(0.12, 0.09, 0.12, 0.86)
	# Hair back flow
	var sway := -dir * 2.5 + sin(t * 6.0) * 1.4
	if profile.hair_style == "long" or profile.hair_style == "wavy":
		_draw_limb(canvas, head_pos + Vector2(-dir * r * 0.55, 0), head_pos + Vector2(-dir * r * 1.15 + sway, r * 2.1), r * 0.55, r * 0.35, profile.hair_color, profile.hair_color.lightened(0.12))
	elif profile.hair_style == "ponytail":
		_draw_limb(canvas, head_pos + Vector2(-dir * r * 0.85, -r * 0.15), head_pos + Vector2(-dir * r * 1.65 + sway, r * 1.3), r * 0.36, r * 0.22, profile.hair_color, profile.hair_color.lightened(0.12))

	# Sculpted oval adult cranium + chin/jaw
	var oval := _ellipse_pts(head_pos, r * 0.92, r * 1.08, 16)
	canvas.draw_colored_polygon(oval, skin)
	canvas.draw_polyline(oval + PackedVector2Array([oval[0]]), outline, 1.2, true)
	# Subtle nose bridge
	canvas.draw_line(head_pos + Vector2(dir * r * 0.78, -r * 0.1), head_pos + Vector2(dir * r * 1.04, r * 0.16), skin.darkened(0.16), 1.4, true)
	# Hair crown
	canvas.draw_arc(head_pos + Vector2(-dir * r * 0.15, -r * 0.22), r * 0.94, PI * 0.85, TAU * 1.08, 16, profile.hair_color, r * 0.48, true)
	# Eye + brow
	var eye_p := head_pos + Vector2(dir * r * 0.44, -r * 0.12)
	if eyes_closed or is_climax:
		canvas.draw_line(eye_p + Vector2(-r * 0.16, 0), eye_p + Vector2(r * 0.16, 0), Color(0.12, 0.10, 0.14), 1.6, true)
	else:
		canvas.draw_circle(eye_p, r * 0.15, Color(0.96, 0.96, 0.98))
		canvas.draw_circle(eye_p + Vector2(dir * 0.5, 0), r * 0.10, Color(0.14, 0.18, 0.24))
	canvas.draw_line(eye_p + Vector2(-r * 0.18, -r * 0.24), eye_p + Vector2(r * 0.18, -r * 0.20), profile.hair_color.darkened(0.2), 1.4, true)
	# Blush & lips
	if arousal > 0.15 or is_climax:
		canvas.draw_circle(head_pos + Vector2(dir * r * 0.32, r * 0.16), r * 0.26, Color(0.94, 0.34, 0.44, 0.42 * clampf(arousal + (0.3 if is_climax else 0.0), 0.0, 1.0)))
	var lip_p := head_pos + Vector2(dir * r * 0.58, r * 0.46)
	if is_climax or arousal > 0.65:
		canvas.draw_circle(lip_p, r * (0.20 if is_climax else 0.14), Color(0.68, 0.20, 0.28))
	else:
		canvas.draw_line(lip_p + Vector2(-r * 0.16, 0), lip_p + Vector2(r * 0.18, 0), skin.lerp(Color(0.76, 0.30, 0.36), 0.6), 1.8, true)

	if profile.effective_species() != BodyProfile.SPECIES_HUMAN:
		_draw_ears(canvas, head_pos, r, dir, profile)

static func _draw_side_tail(canvas: CanvasItem, root: Vector2, dir: float, s: float, profile: BodyProfile, t: float) -> void:
	var sp := profile.effective_species()
	var wag := sin(t * 5.0) * 6.0 * s
	var col := profile.effective_skin_color().darkened(0.08)
	if sp == "bunny":
		canvas.draw_circle(root + Vector2(-dir * 6.0 * s, 0.0), 6.0 * s, col.lightened(0.18))
	else:
		var tip := root + Vector2(-dir * 20.0 * s, -8.0 * s + wag)
		var mid := root + Vector2(-dir * 11.0 * s, -2.0 * s + wag * 0.4)
		var w := 6.5 * s if (sp == "fox" or sp == "wolf") else 4.0 * s
		canvas.draw_line(root, mid, col, w, true)
		canvas.draw_line(mid, tip, col.lightened(0.12), w * 0.8, true)

static func _draw_ears(canvas: CanvasItem, head_pos: Vector2, head_r: float, dir: float, profile: BodyProfile) -> void:
	var sp := profile.effective_species()
	if sp == BodyProfile.SPECIES_HUMAN:
		return
	var ear_col := profile.effective_skin_color().darkened(0.10)
	var base := head_pos + Vector2(-dir * 2.0, -head_r * 0.78)
	if sp == "bunny":
		canvas.draw_line(base, base + Vector2(-dir * 3.0, -head_r * 1.45), ear_col, 4.5, true)
		canvas.draw_line(base + Vector2(dir * 3.0, 0), base + Vector2(dir * 1.0, -head_r * 1.35), ear_col, 4.2, true)
	elif sp == "dragon":
		var horn := PackedVector2Array([base, base + Vector2(-dir * 8.0, -head_r * 0.9), base + Vector2(dir * 2.0, -head_r * 0.35)])
		canvas.draw_colored_polygon(horn, Color(0.84, 0.78, 0.64))
	else:
		var tri := PackedVector2Array([
			base + Vector2(-4.0, 2.0),
			base + Vector2(0.0, -head_r * 0.85),
			base + Vector2(5.0, 2.0),
		])
		canvas.draw_colored_polygon(tri, ear_col)

# ==============================================================================
# 2. UNDEAD ENEMY (combat-only, zero gore, never sexualized)
# ==============================================================================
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
		s = 0.92; skin = Color(0.52, 0.56, 0.48); coat = Color(0.28, 0.20, 0.18); eye_col = Color(1.0, 0.45, 0.18)
	elif kind == "brute":
		s = 1.34; skin = Color(0.38, 0.48, 0.40); coat = Color(0.18, 0.20, 0.24); eye_col = Color(0.96, 0.30, 0.24)
	if flash_t > 0.0:
		skin = skin.lerp(Color(0.95, 0.95, 0.90), 0.75)
		coat = coat.lerp(Color(0.95, 0.95, 0.90), 0.65)

	var freq := 14.0 if kind == "runner" else 6.5
	var shamble := sin(anim_time * freq) * 9.5 * s
	var bob := absf(cos(anim_time * freq)) * 2.5 * s
	var hunch := dir * ((12.5 if lunge_t > 0.0 else 8.0) if kind == "runner" else (9.0 if lunge_t > 0.0 else 4.5)) * s
	if stagger_t > 0.0:
		hunch -= dir * 9.0 * s
	var hip_y := pos.y - 31.0 * s - bob
	var chest_y := pos.y - 55.0 * s - bob
	var head_y := pos.y - 69.0 * s - bob

	canvas.draw_circle(Vector2(pos.x, pos.y + 1.0), 15.0 * s, Color(0, 0, 0, 0.32))
	_draw_limb(canvas, Vector2(pos.x, hip_y), Vector2(pos.x - shamble * dir, pos.y - 2.0), 4.5 * s, 3.5 * s, coat.darkened(0.25), coat)
	_draw_limb(canvas, Vector2(pos.x, hip_y), Vector2(pos.x + shamble * dir, pos.y - 2.0), 4.8 * s, 3.6 * s, coat.darkened(0.1), coat.lightened(0.1))
	var w := (13.0 if kind == "brute" else 9.2) * s
	var pts := PackedVector2Array([
		Vector2(pos.x + hunch - w * 0.7, chest_y),
		Vector2(pos.x + hunch + w * 0.7, chest_y),
		Vector2(pos.x + w * 0.55, hip_y + 4.0),
		Vector2(pos.x - w * 0.55, hip_y + 4.0),
	])
	canvas.draw_colored_polygon(pts, coat)
	var reach_ext := (27.0 if lunge_t > 0.0 else 21.0) * s
	var reach := Vector2(pos.x + hunch + dir * reach_ext, chest_y + 6.0 * s + sin(anim_time * 8.0) * 3.5)
	_draw_limb(canvas, Vector2(pos.x + hunch, chest_y + 4.0 * s), reach, 3.6 * s, 2.8 * s, skin, skin.lightened(0.12))
	var head_pos := Vector2(pos.x + hunch + dir * 3.0 * s, head_y)
	canvas.draw_colored_polygon(_ellipse_pts(head_pos, 7.6 * s, 8.8 * s, 14), skin)
	canvas.draw_circle(head_pos + Vector2(dir * 4.0 * s, -1.0 * s), 2.0 * s, eye_col)

	if hp_ratio < 0.99 and hp_ratio > 0.0:
		var bw := 38.0 * s
		var by := head_y - 18.0 * s
		canvas.draw_rect(Rect2(pos.x - bw * 0.5, by, bw, 5.0), Color(0.10, 0.10, 0.12, 0.85))
		canvas.draw_rect(Rect2(pos.x - bw * 0.5, by, bw * clampf(hp_ratio, 0.0, 1.0), 5.0), Color(0.86, 0.28, 0.24))

# ==============================================================================
# 3. 2.5D MATURE ADULT FRONT PORTRAIT (Creator, Prompt, Endgame)
#    undress_stage: 0=Clothed, 1=Underwear, 2=Pushed Aside, 3=Nude
# ==============================================================================
static func draw_portrait(
	canvas: CanvasItem,
	rect: Rect2,
	profile: BodyProfile,
	clothed: bool = true,
	arousal: float = 0.0,
	motion_phase: float = 0.0,
	jiggle: JiggleBody = null,
	undress_stage: int = -1,
	wetness: float = 0.0
) -> void:
	var stage := undress_stage if undress_stage >= 0 else (0 if clothed else 3)
	canvas.draw_rect(rect, Color(0.10, 0.09, 0.13, 0.94))
	canvas.draw_rect(rect, Color(0.36, 0.29, 0.25, 0.80), false, 1.5)

	var cx := rect.position.x + rect.size.x * 0.5
	var bottom_y := rect.position.y + rect.size.y * 0.95
	var base_h := rect.size.y * 0.86
	var hs := clampf(profile.height_in / 68.0, 0.86, 1.14)
	var fig_h := minf(base_h * hs, rect.size.y * 0.90)
	var bob := sin(motion_phase) * 4.0 * clampf(arousal, 0.0, 1.0)

	var jb_y := jiggle.bust_y if jiggle != null else 0.0
	var jb_x := jiggle.bust_x if jiggle != null else 0.0
	var jth_y := (jiggle.thigh_y * 0.45) if jiggle != null else 0.0
	var jbel_y := jiggle.belly_y if jiggle != null else 0.0
	var jbal_y := jiggle.balls_y if jiggle != null else 0.0
	var jbal_x := jiggle.balls_x if jiggle != null else 0.0

	var skin := profile.effective_skin_color()
	var skin_shade := skin.darkened(0.16)
	var skin_rim := skin.lightened(0.20)
	var outline := Color(0.15, 0.10, 0.13, 0.82)
	var top_col := profile.top_color
	var bot_col := profile.bottom_color
	var und_col := profile.underwear_color

	# Mature adult ~1:7.3 proportions
	var head_ry := fig_h * (ADULT_HEAD_RATIO * 0.50)
	var head_rx := head_ry * 0.78
	var head_y := bottom_y - fig_h + head_ry + bob
	var neck_y := head_y + head_ry * 1.15
	var sh_y := neck_y + fig_h * 0.042
	var chest_y := sh_y + fig_h * 0.095
	var waist_y := sh_y + fig_h * 0.215
	var hip_y := sh_y + fig_h * 0.305
	var crotch_y := hip_y + fig_h * 0.062
	var knee_y := crotch_y + fig_h * 0.225
	var foot_y := bottom_y

	var sh_w := fig_h * (0.108 + profile.muscle * 0.032 + profile.build * 0.020)
	var rib_w := fig_h * (0.082 + profile.build * 0.032)
	var waist_w := fig_h * (0.064 + profile.build * 0.038)
	var hip_w := fig_h * (0.102 + profile.hips * 0.056 + profile.build * 0.024)
	var thigh_r := fig_h * (0.038 + profile.build * 0.018 + profile.butt * 0.015)

	# Back hair & optional furry tail
	if profile.hair_style == "long" or profile.hair_style == "wavy":
		canvas.draw_colored_polygon(_ellipse_pts(Vector2(cx, head_y + head_ry * 1.1), head_rx * 1.42, head_ry * 1.95, 16), profile.hair_color.darkened(0.12))
	if profile.effective_species() != BodyProfile.SPECIES_HUMAN:
		var wag := sin(motion_phase * 0.7 + 1.0) * 10.0
		var tail_root := Vector2(cx + hip_w * 0.65, hip_y)
		var tail_tip := Vector2(cx + hip_w * 1.55, hip_y - fig_h * 0.10 + wag)
		if profile.effective_species() == "bunny":
			canvas.draw_circle(Vector2(cx + hip_w * 0.85, hip_y), fig_h * 0.042, skin.lightened(0.18))
		else:
			canvas.draw_line(tail_root, tail_tip, skin_shade, fig_h * 0.040, true)

	# Curved legs (thighs + calves + boots)
	var pants_on := (stage == 0 and (profile.bottom_style == "jeans" or profile.bottom_style == "cargo_pants"))
	var shorts_on := (stage == 0 and profile.bottom_style == "shorts")
	var thigh_col := bot_col if (pants_on or shorts_on) else skin
	var calf_col := bot_col if pants_on else skin
	var l_hip := Vector2(cx - hip_w * 0.46, hip_y + jth_y)
	var r_hip := Vector2(cx + hip_w * 0.46, hip_y + jth_y)
	var l_knee := Vector2(cx - hip_w * 0.38, knee_y)
	var r_knee := Vector2(cx + hip_w * 0.38, knee_y)
	var l_foot := Vector2(cx - hip_w * 0.36, foot_y)
	var r_foot := Vector2(cx + hip_w * 0.36, foot_y)

	_draw_limb(canvas, l_hip, l_knee, thigh_r, thigh_r * 0.68, thigh_col, thigh_col.lightened(0.16))
	_draw_limb(canvas, r_hip, r_knee, thigh_r, thigh_r * 0.68, thigh_col, thigh_col.lightened(0.16))
	_draw_limb(canvas, l_knee, l_foot, thigh_r * 0.66, thigh_r * 0.44, calf_col, calf_col.lightened(0.14))
	_draw_limb(canvas, r_knee, r_foot, thigh_r * 0.66, thigh_r * 0.44, calf_col, calf_col.lightened(0.14))
	if stage <= 1:
		var b_col := Color(0.15, 0.13, 0.12) if profile.boots_style == "combat_boots" else Color(0.26, 0.26, 0.32)
		canvas.draw_colored_polygon(_ellipse_pts(l_foot, thigh_r * 0.58, fig_h * 0.022, 12), b_col)
		canvas.draw_colored_polygon(_ellipse_pts(r_foot, thigh_r * 0.58, fig_h * 0.022, 12), b_col)

	# Curved arms with elbow joints
	var arm_r := fig_h * (0.022 + profile.muscle * 0.011 + profile.build * 0.009)
	var sleeve_col := top_col if (stage == 0 and (profile.top_style == "jacket" or profile.top_style == "hoodie")) else skin
	var l_elb := Vector2(cx - sh_w * 1.18, waist_y + 4.0)
	var r_elb := Vector2(cx + sh_w * 1.18, waist_y + 4.0)
	_draw_limb(canvas, Vector2(cx - sh_w, sh_y + 4.0), l_elb, arm_r, arm_r * 0.85, sleeve_col, skin_rim)
	_draw_limb(canvas, Vector2(cx + sh_w, sh_y + 4.0), r_elb, arm_r, arm_r * 0.85, sleeve_col, skin_rim)
	_draw_limb(canvas, l_elb, Vector2(cx - hip_w * 1.18, crotch_y + 12.0), arm_r * 0.82, arm_r * 0.62, skin, skin_rim)
	_draw_limb(canvas, r_elb, Vector2(cx + hip_w * 1.18, crotch_y + 12.0), arm_r * 0.82, arm_r * 0.62, skin, skin_rim)

	# Smooth curved 12-point organic torso polygon
	var torso := PackedVector2Array([
		Vector2(cx - sh_w, sh_y),
		Vector2(cx - sh_w * 0.35, sh_y - fig_h * 0.014),
		Vector2(cx + sh_w * 0.35, sh_y - fig_h * 0.014),
		Vector2(cx + sh_w, sh_y),
		Vector2(cx + rib_w, chest_y + fig_h * 0.03),
		Vector2(cx + waist_w, waist_y),
		Vector2(cx + hip_w, hip_y),
		Vector2(cx + hip_w * 0.62, crotch_y + 4.0),
		Vector2(cx, crotch_y + 8.0),
		Vector2(cx - hip_w * 0.62, crotch_y + 4.0),
		Vector2(cx - hip_w, hip_y),
		Vector2(cx - waist_w, waist_y),
		Vector2(cx - rib_w, chest_y + fig_h * 0.03),
	])
	canvas.draw_colored_polygon(torso, skin)
	# Subtle 2.5D shading along torso edges + collarbone
	canvas.draw_polyline(torso + PackedVector2Array([torso[0]]), outline, 1.3, true)
	canvas.draw_line(Vector2(cx - sh_w * 0.55, sh_y + 5.0), Vector2(cx - sh_w * 0.12, sh_y + 9.0), skin_shade, 1.5, true)
	canvas.draw_line(Vector2(cx + sh_w * 0.55, sh_y + 5.0), Vector2(cx + sh_w * 0.12, sh_y + 9.0), skin_shade, 1.5, true)

	# Clothing layers over torso
	if stage == 0:
		var top_bot_y := waist_y + (0.0 if profile.top_style == "crop_top" else fig_h * 0.08)
		var top_poly := PackedVector2Array([
			Vector2(cx - sh_w * 0.96, sh_y),
			Vector2(cx + sh_w * 0.96, sh_y),
			Vector2(cx + waist_w * 1.04, top_bot_y),
			Vector2(cx - waist_w * 1.04, top_bot_y),
		])
		canvas.draw_colored_polygon(top_poly, top_col)
		if profile.bottom_style == "skirt":
			var sk := PackedVector2Array([
				Vector2(cx - waist_w * 1.02, waist_y + fig_h * 0.04),
				Vector2(cx + waist_w * 1.02, waist_y + fig_h * 0.04),
				Vector2(cx + hip_w * 1.18, crotch_y + fig_h * 0.08),
				Vector2(cx - hip_w * 1.18, crotch_y + fig_h * 0.08),
			])
			canvas.draw_colored_polygon(sk, bot_col)
		else:
			var bot_poly := PackedVector2Array([
				Vector2(cx - waist_w * 1.02, waist_y + fig_h * 0.05),
				Vector2(cx + waist_w * 1.02, waist_y + fig_h * 0.05),
				Vector2(cx + hip_w * 1.02, hip_y),
				Vector2(cx + hip_w * 0.65, crotch_y + 6.0),
				Vector2(cx - hip_w * 0.65, crotch_y + 6.0),
				Vector2(cx - hip_w * 1.02, hip_y),
			])
			canvas.draw_colored_polygon(bot_poly, bot_col)
	elif stage == 1 and profile.underwear_style != "none":
		# Underwear briefs
		var brf := PackedVector2Array([
			Vector2(cx - hip_w * 0.92, hip_y - fig_h * 0.02),
			Vector2(cx + hip_w * 0.92, hip_y - fig_h * 0.02),
			Vector2(cx + hip_w * 0.28, crotch_y + 7.0),
			Vector2(cx - hip_w * 0.28, crotch_y + 7.0),
		])
		canvas.draw_colored_polygon(brf, und_col)
	elif stage == 2 and profile.underwear_style != "none":
		# Pushed-aside underwear strap on one hip
		canvas.draw_line(Vector2(cx - hip_w * 0.92, hip_y - 2.0), Vector2(cx + hip_w * 0.92, hip_y + 10.0), und_col, 5.0, true)

	# Neck
	_draw_limb(canvas, Vector2(cx, head_y + head_ry * 0.72), Vector2(cx, sh_y + 4.0), head_rx * 0.44, head_rx * 0.50, skin, skin_rim)

	# Detailed Breasts (size + perkiness + under-bust shadow + areolas & nipples + poke-through)
	if profile.bust > 0.10:
		var br := fig_h * (0.028 + profile.bust * 0.052)
		var sag := (1.0 - profile.perkiness) * br * 0.55
		var b_sep := fig_h * (0.042 + profile.bust * 0.016)
		var lb := Vector2(cx - b_sep + jb_x * 0.5, chest_y + sag + jb_y * 0.65)
		var rb := Vector2(cx + b_sep + jb_x * 0.5, chest_y + sag + jb_y * 0.65)
		var bra_on := (stage == 1 and profile.underwear_style != "none")
		var b_col := top_col.lightened(0.06) if stage == 0 else (und_col if bra_on else skin)
		# Under-bust soft shadow
		canvas.draw_arc(lb + Vector2(0, 2.0), br, 0.25, PI - 0.25, 16, skin_shade, 2.4, true)
		canvas.draw_arc(rb + Vector2(0, 2.0), br, 0.25, PI - 0.25, 16, skin_shade, 2.4, true)
		canvas.draw_circle(lb, br, b_col)
		canvas.draw_circle(rb, br, b_col)
		# Soft specular highlight on upper curve
		canvas.draw_circle(lb + Vector2(-br * 0.24, -br * 0.26), br * 0.28, b_col.lightened(0.14))
		canvas.draw_circle(rb + Vector2(-br * 0.24, -br * 0.26), br * 0.28, b_col.lightened(0.14))
		canvas.draw_arc(lb, br, 0.15, PI - 0.15, 16, outline, 1.1, true)
		canvas.draw_arc(rb, br, 0.15, PI - 0.15, 16, outline, 1.1, true)
		# Areolas & Nipples (visible when nude/pushed-aside, OR subtle poke-through when aroused in tight top!)
		if stage >= 2:
			_draw_nipple(canvas, lb + Vector2(0, br * 0.16), br, profile, arousal)
			_draw_nipple(canvas, rb + Vector2(0, br * 0.16), br, profile, arousal)
		elif arousal > 0.45:
			var poke_col := b_col.lightened(0.18)
			canvas.draw_circle(lb + Vector2(0, br * 0.18), maxf(2.0, br * 0.14), poke_col)
			canvas.draw_circle(rb + Vector2(0, br * 0.18), maxf(2.0, br * 0.14), poke_col)

	# Pregnancy belly with 2.5D shading
	var belly := profile.belly_size()
	if belly > 0.05:
		var bel_r := fig_h * (0.050 + belly * 0.072)
		var bel_col := top_col.lightened(0.05) if stage == 0 else skin.lightened(0.03)
		var bp := Vector2(cx, waist_y + fig_h * 0.068 + jbel_y * 0.6)
		canvas.draw_circle(bp, bel_r, bel_col)
		canvas.draw_circle(bp + Vector2(-bel_r * 0.2, -bel_r * 0.2), bel_r * 0.35, bel_col.lightened(0.10))
		canvas.draw_arc(bp, bel_r, 0.2, PI - 0.2, 18, outline, 1.2, true)

	# Detailed Lower Anatomy (when stage >= 2: Pushed Aside or Nude)
	if stage >= 2:
		if profile.has_vagina():
			_draw_vulva_detail(canvas, Vector2(cx, crotch_y + 1.0), fig_h * 0.030, skin, arousal, wetness)
		if profile.has_penis():
			_draw_cock_and_balls(canvas, Vector2(cx, crotch_y), fig_h, profile, arousal, false, jbal_x, jbal_y)

	# Mature Adult Front Head
	_draw_adult_head_front(canvas, Vector2(cx, head_y), head_rx, head_ry, profile, arousal, motion_phase, false)

static func _draw_nipple(canvas: CanvasItem, p: Vector2, breast_r: float, profile: BodyProfile, arousal: float) -> void:
	var skin := profile.effective_skin_color()
	var areola_col := skin.lerp(Color(0.70, 0.30, 0.34), 0.50 + arousal * 0.15)
	var nip_col := areola_col.darkened(0.18)
	var ar := maxf(3.0, breast_r * (0.20 + profile.nipple_size * 0.18))
	canvas.draw_circle(p, ar, areola_col)
	var nr := maxf(1.8, ar * (0.58 if profile.nipple_style == "puffy" else (0.40 if profile.nipple_style == "pointy" else 0.46)))
	canvas.draw_circle(p, nr, nip_col)
	canvas.draw_circle(p + Vector2(-nr * 0.3, -nr * 0.3), nr * 0.32, nip_col.lightened(0.28))

static func _draw_vulva_detail(canvas: CanvasItem, center: Vector2, sz: float, skin: Color, arousal: float, wetness: float) -> void:
	var outer_col := skin.darkened(0.12)
	var inner_col := skin.lerp(Color(0.78, 0.28, 0.38), 0.55 + arousal * 0.25)
	canvas.draw_colored_polygon(_ellipse_pts(center, sz * 0.42, sz * 0.78, 12), outer_col)
	canvas.draw_colored_polygon(_ellipse_pts(center + Vector2(0, sz * 0.05), sz * 0.22, sz * 0.58, 10), inner_col)
	canvas.draw_line(center + Vector2(0, -sz * 0.42), center + Vector2(0, sz * 0.52), inner_col.darkened(0.35), 1.8, true)
	# Arousal wetness gloss tied to SceneFluidSystem
	if wetness > 0.10 or arousal > 0.30:
		var w := clampf(maxf(wetness, arousal * 0.6), 0.0, 1.0)
		canvas.draw_circle(center + Vector2(-sz * 0.10, -sz * 0.12), sz * 0.16, Color(0.96, 0.98, 1.0, w * 0.55))

static func _draw_cock_and_balls(canvas: CanvasItem, root: Vector2, fig_h: float, profile: BodyProfile, arousal: float, is_climax: bool, jbal_x: float, jbal_y: float) -> void:
	var skin := profile.effective_skin_color()
	var skin_shade := skin.darkened(0.16)
	var len_norm := clampf((profile.cock_length_in - 4.5) / 8.5, 0.0, 1.0)
	var girth_norm := clampf((profile.cock_girth_in - 4.0) / 4.5, 0.0, 1.0)
	# Flaccid (arousal < 0.25) -> Partial -> Erect (arousal > 0.55)
	var erect := clampf((arousal - 0.12) / 0.55, 0.0, 1.0)
	var shaft_len := fig_h * (0.048 + len_norm * 0.088) * (0.62 + 0.58 * erect)
	var shaft_w := fig_h * (0.018 + girth_norm * 0.024) * (0.82 + 0.24 * erect)
	var ball_r := fig_h * (0.018 + profile.ball_size * 0.030)
	var tight := -ball_r * 0.45 if is_climax else 0.0

	# Sculpted scrotum with 2 weighted swaying testicles
	var sac_center := root + Vector2(jbal_x * 0.5, ball_r * 1.15 + tight + jbal_y * 0.65)
	canvas.draw_colored_polygon(_ellipse_pts(sac_center, ball_r * 1.55, ball_r * 1.25, 14), skin_shade)
	canvas.draw_circle(sac_center + Vector2(-ball_r * 0.66, ball_r * 0.18), ball_r * 0.92, skin.darkened(0.08))
	canvas.draw_circle(sac_center + Vector2(ball_r * 0.66, ball_r * 0.24), ball_r * 0.92, skin.darkened(0.06))
	canvas.draw_line(sac_center + Vector2(0, -ball_r * 0.7), sac_center + Vector2(0, ball_r * 0.95), skin_shade.darkened(0.18), 1.3, true)

	# Distinct base, shaft, dorsal vein, corona ridge & glans
	var c_col := skin.lerp(Color(0.78, 0.36, 0.42), 0.24 + erect * 0.26)
	var glans_col := c_col.lerp(Color(0.84, 0.30, 0.40), 0.42)
	if profile.cock_style == "canine":
		c_col = Color(0.84, 0.24, 0.32); glans_col = Color(0.92, 0.34, 0.40)
	elif profile.cock_style == "draconic":
		c_col = skin.lerp(Color(0.64, 0.20, 0.38), 0.55); glans_col = c_col.lightened(0.12)

	var dir_y := lerpf(1.0, -0.78, erect)
	var tip := root + Vector2(0.0, shaft_len * dir_y)
	var base := root + Vector2(0.0, 2.0)
	_draw_limb(canvas, base, tip, shaft_w * 0.58, shaft_w * 0.50, c_col, c_col.lightened(0.18))
	# Subtle dorsal vein when partial/erect
	if erect > 0.35:
		canvas.draw_line(base.lerp(tip, 0.18) + Vector2(shaft_w * 0.16, 0), base.lerp(tip, 0.76) + Vector2(shaft_w * 0.10, 0), c_col.darkened(0.22), 1.3, true)
	# Corona ridge & glans
	var corona := base.lerp(tip, 0.80)
	canvas.draw_colored_polygon(_ellipse_pts(corona, shaft_w * 0.62, shaft_w * 0.34, 12), glans_col.darkened(0.10))
	canvas.draw_colored_polygon(_ellipse_pts(tip, shaft_w * 0.54, shaft_w * 0.58, 12), glans_col)
	if profile.cock_style == "canine":
		canvas.draw_circle(base.lerp(tip, 0.26), shaft_w * 0.76, c_col.darkened(0.08))

static func _draw_adult_head_front(canvas: CanvasItem, hp: Vector2, rx: float, ry: float, profile: BodyProfile, arousal: float, phase: float, is_climax: bool) -> void:
	var skin := profile.effective_skin_color()
	var outline := Color(0.14, 0.10, 0.13, 0.85)
	var oval := _ellipse_pts(hp, rx, ry, 18)
	canvas.draw_colored_polygon(oval, skin)
	canvas.draw_polyline(oval + PackedVector2Array([oval[0]]), outline, 1.3, true)

	# Hair crown & bangs
	canvas.draw_arc(hp + Vector2(0, -ry * 0.16), rx * 1.12, PI * 0.90, TAU * 1.05, 18, profile.hair_color, ry * 0.42, true)
	if profile.effective_species() != BodyProfile.SPECIES_HUMAN:
		_draw_ears(canvas, hp - Vector2(rx * 0.55, 0), ry, -1.0, profile)
		_draw_ears(canvas, hp + Vector2(rx * 0.55, 0), ry, 1.0, profile)

	# Adult almond eyes + eyebrows
	var blink := fposmod(phase, 14.0) > 13.5
	var el := hp + Vector2(-rx * 0.38, -ry * 0.08)
	var er := hp + Vector2(rx * 0.38, -ry * 0.08)
	if is_climax or blink:
		canvas.draw_arc(el, rx * 0.18, PI * 0.15, PI * 0.85, 8, Color(0.12, 0.10, 0.14), 1.8, true)
		canvas.draw_arc(er, rx * 0.18, PI * 0.15, PI * 0.85, 8, Color(0.12, 0.10, 0.14), 1.8, true)
	else:
		canvas.draw_colored_polygon(_ellipse_pts(el, rx * 0.19, ry * 0.10, 10), Color(0.96, 0.96, 0.98))
		canvas.draw_colored_polygon(_ellipse_pts(er, rx * 0.19, ry * 0.10, 10), Color(0.96, 0.96, 0.98))
		canvas.draw_circle(el, rx * 0.10, Color(0.18, 0.24, 0.32))
		canvas.draw_circle(er, rx * 0.10, Color(0.18, 0.24, 0.32))
		canvas.draw_circle(el, rx * 0.05, Color(0.06, 0.06, 0.08))
		canvas.draw_circle(er, rx * 0.05, Color(0.06, 0.06, 0.08))
	# Brows
	canvas.draw_line(el + Vector2(-rx * 0.20, -ry * 0.20), el + Vector2(rx * 0.18, -ry * 0.22), profile.hair_color.darkened(0.2), 1.6, true)
	canvas.draw_line(er + Vector2(-rx * 0.18, -ry * 0.22), er + Vector2(rx * 0.20, -ry * 0.20), profile.hair_color.darkened(0.2), 1.6, true)
	# Subtle nose bridge & tip
	canvas.draw_line(hp + Vector2(0, -ry * 0.02), hp + Vector2(0, ry * 0.20), skin.darkened(0.14), 1.3, true)
	# Blush & sweat
	if arousal > 0.15 or is_climax:
		var a_val := clampf(arousal + (0.35 if is_climax else 0.0), 0.0, 1.0)
		var blush := Color(0.94, 0.34, 0.44, 0.44 * a_val)
		canvas.draw_circle(hp + Vector2(-rx * 0.50, ry * 0.18), rx * 0.24, blush)
		canvas.draw_circle(hp + Vector2(rx * 0.50, ry * 0.18), rx * 0.24, blush)
	# Sculpted lips
	var mp := hp + Vector2(0, ry * 0.44)
	if is_climax:
		canvas.draw_colored_polygon(_ellipse_pts(mp, rx * 0.22, ry * 0.16, 10), Color(0.68, 0.18, 0.26))
	elif arousal > 0.45:
		canvas.draw_colored_polygon(_ellipse_pts(mp, rx * 0.18, ry * 0.11, 10), Color(0.64, 0.22, 0.30))
	else:
		canvas.draw_line(mp + Vector2(-rx * 0.22, 0), mp + Vector2(rx * 0.22, 0), skin.lerp(Color(0.76, 0.30, 0.38), 0.55), 2.2, true)

# ==============================================================================
# 4. IN-WORLD 2.5D ANIMATED CONSENSUAL / CNC SCENE RENDERER
#    Renders right on the live game world at anchor_pos (feet/ground level)!
#    Positions: "missionary", "cowgirl", "doggy", "standing", "pinned" (CNC rough-play)
# ==============================================================================
static func draw_inworld_scene(
	canvas: CanvasItem,
	anchor_pos: Vector2,
	player_prof: BodyProfile,
	npc_prof: BodyProfile,
	giver_role: String, # "player" or "npc"
	position_id: String,
	phase: float,
	depth: float,
	arousal: float,
	is_climax: bool,
	undress_stage: int,
	p_jiggle: JiggleBody,
	n_jiggle: JiggleBody,
	fluid: SceneFluidSystem
) -> Vector2:
	# Smooth eased thrust curve scaled by player-controlled depth (0.25..1.0)
	var raw := sin(phase)
	var thrust := (raw * 0.72 + sin(phase * 2.0 - 0.5) * 0.22) * clampf(depth, 0.25, 1.0)
	var hip_roll := cos(phase) * 6.0 * depth
	var cx := anchor_pos.x
	var floor_y := anchor_pos.y

	var giver: BodyProfile = player_prof if giver_role == "player" else npc_prof
	var receiver: BodyProfile = npc_prof if giver_role == "player" else player_prof
	var g_jig: JiggleBody = p_jiggle if giver_role == "player" else n_jiggle
	var r_jig: JiggleBody = n_jiggle if giver_role == "player" else p_jiggle

	var g_skin := giver.effective_skin_color()
	var r_skin := receiver.effective_skin_color()
	var g_body_col := giver.top_color if undress_stage == 0 else g_skin
	var r_body_col := receiver.top_color if undress_stage == 0 else r_skin
	var fill_bonus := fluid.internal_fill_ratio() * 11.0 if fluid != null else 0.0
	var contact_pt := Vector2(cx, floor_y - 32.0)

	# Ground shadow beneath both bodies
	canvas.draw_colored_polygon(_ellipse_pts(Vector2(cx, floor_y + 2.0), 84.0, 10.0, 16), Color(0, 0, 0, 0.42))

	if position_id == "cowgirl":
		var g_hip := Vector2(cx - 8.0, floor_y - 16.0)
		var g_chest := Vector2(cx - 64.0, floor_y - 26.0)
		var g_head := Vector2(cx - 90.0, floor_y - 38.0)
		var bounce := -absf(thrust) * 24.0
		var r_hip := Vector2(cx + 2.0 + hip_roll * 0.4, floor_y - 34.0 + bounce)
		var r_chest := Vector2(cx + 8.0 + hip_roll * 0.6, floor_y - 84.0 + bounce)
		var r_head := Vector2(cx + 12.0 + hip_roll * 0.8, floor_y - 110.0 + bounce)
		contact_pt = Vector2(cx, floor_y - 24.0)

		_draw_limb(canvas, g_chest, g_hip, 13.0 + giver.build * 6.0, 12.0 + giver.hips * 5.0, g_body_col, g_skin.lightened(0.18))
		_draw_limb(canvas, g_hip, Vector2(cx + 68.0, floor_y - 8.0), 10.0, 6.0, g_skin, g_skin.lightened(0.15))
		_draw_adult_head_side(canvas, g_head, 12.0, 1.0, giver, arousal, phase + 0.5, is_climax, false)

		if giver.has_penis() and undress_stage >= 2:
			_draw_scene_cock(canvas, contact_pt + Vector2(0, 6.0), r_hip + Vector2(0, 4.0), giver, g_jig, is_climax)

		canvas.draw_circle(r_hip + Vector2(12.0, 3.0 + r_jig.butt_y * 0.5), 11.0 + receiver.butt * 10.0, r_skin.darkened(0.06))
		_draw_limb(canvas, r_hip, Vector2(cx + 38.0, floor_y - 8.0), 10.0 + receiver.hips * 4.0, 6.0, r_skin, r_skin.lightened(0.16))
		_draw_limb(canvas, r_chest, r_hip, 12.0 + receiver.build * 6.0, 13.0 + receiver.hips * 5.0, r_body_col, r_skin.lightened(0.18))
		_draw_scene_belly_and_bust(canvas, r_chest, r_hip, -1.0, receiver, r_jig, undress_stage, arousal, fill_bonus)
		_draw_adult_head_side(canvas, r_head, 12.0, -1.0, receiver, arousal, phase, is_climax, false)

	elif position_id == "doggy" or position_id == "pinned":
		# Pinned (CNC playful rough-play takedown) lowers receiver's chest onto the ground while giver mounts from behind
		var pin_drop := 24.0 if position_id == "pinned" else 0.0
		var tx := thrust * 18.0
		var r_hip := Vector2(cx + 8.0 + tx * 0.4, floor_y - 52.0 + pin_drop * 0.45 + hip_roll * 0.3)
		var r_chest := Vector2(cx + 66.0 + tx * 0.3, floor_y - 48.0 + pin_drop)
		var r_head := Vector2(cx + 90.0 + tx * 0.3, floor_y - 60.0 + pin_drop)
		var g_hip := Vector2(cx - 28.0 + tx, floor_y - 54.0 + pin_drop * 0.4)
		var g_chest := Vector2(cx - 46.0 + tx * 0.7 + pin_drop * 0.6, floor_y - 96.0 + pin_drop * 0.8)
		var g_head := Vector2(cx - 56.0 + tx * 0.6 + pin_drop * 0.8, floor_y - 122.0 + pin_drop * 0.9)
		contact_pt = Vector2(cx - 4.0 + tx * 0.55, floor_y - 50.0 + pin_drop * 0.45)

		_draw_limb(canvas, r_hip, Vector2(cx + 4.0, floor_y - 6.0), 10.0 + receiver.hips * 4.0, 6.0, r_skin, r_skin.lightened(0.15))
		_draw_limb(canvas, r_chest, Vector2(cx + 74.0, floor_y - 6.0), 6.5, 4.8, r_skin, r_skin.lightened(0.14))
		_draw_limb(canvas, r_hip, r_chest, 12.0 + receiver.hips * 4.0, 11.5 + receiver.build * 5.0, r_body_col, r_skin.lightened(0.16))
		canvas.draw_circle(r_hip + Vector2(-9.0, 1.0 + r_jig.butt_y * 0.55), 11.0 + receiver.butt * 11.0, r_skin)
		_draw_scene_belly_and_bust(canvas, r_chest, r_hip, 1.0, receiver, r_jig, undress_stage, arousal, fill_bonus)
		_draw_adult_head_side(canvas, r_head, 12.0, 1.0, receiver, arousal, phase, is_climax, false)

		if giver.has_penis() and undress_stage >= 2:
			_draw_scene_cock(canvas, g_hip + Vector2(6.0, 2.0), r_hip + Vector2(-6.0, 2.0), giver, g_jig, is_climax)

		_draw_limb(canvas, g_hip, Vector2(cx - 42.0, floor_y - 6.0), 10.0, 6.2, g_skin, g_skin.lightened(0.15))
		_draw_limb(canvas, g_hip, g_chest, 12.0 + giver.hips * 4.0, 12.5 + giver.build * 5.0, g_body_col, g_skin.lightened(0.16))
		_draw_limb(canvas, g_chest, r_hip + Vector2(0, -6.0), 6.0, 4.6, g_skin, g_skin.lightened(0.14)) # Gripping hips/shoulders
		_draw_adult_head_side(canvas, g_head, 12.0, 1.0, giver, arousal, phase + 0.4, is_climax, false)

	elif position_id == "standing":
		var tx := thrust * 15.0
		var r_hip := Vector2(cx + 26.0 + tx * 0.3, floor_y - 64.0 + hip_roll * 0.3)
		var r_chest := Vector2(cx + 30.0 + tx * 0.2, floor_y - 112.0)
		var r_head := Vector2(cx + 30.0, floor_y - 138.0)
		var g_hip := Vector2(cx - 10.0 + tx, floor_y - 64.0)
		var g_chest := Vector2(cx - 16.0 + tx * 0.6, floor_y - 114.0)
		var g_head := Vector2(cx - 14.0 + tx * 0.5, floor_y - 140.0)
		contact_pt = Vector2(cx + 8.0 + tx * 0.5, floor_y - 62.0)

		_draw_limb(canvas, r_hip, Vector2(cx + 30.0, floor_y - 4.0), 10.0, 6.0, r_skin, r_skin.lightened(0.15))
		_draw_limb(canvas, r_hip, Vector2(cx - 14.0, floor_y - 58.0), 9.0, 5.5, r_skin, r_skin.lightened(0.15))
		_draw_limb(canvas, r_hip, r_chest, 12.0 + receiver.hips * 4.0, 11.5 + receiver.build * 5.0, r_body_col, r_skin.lightened(0.16))
		_draw_scene_belly_and_bust(canvas, r_chest, r_hip, -1.0, receiver, r_jig, undress_stage, arousal, fill_bonus)
		_draw_adult_head_side(canvas, r_head, 11.5, -1.0, receiver, arousal, phase, is_climax, false)

		if giver.has_penis() and undress_stage >= 2:
			_draw_scene_cock(canvas, g_hip + Vector2(6.0, 0.0), r_hip + Vector2(-6.0, 0.0), giver, g_jig, is_climax)

		_draw_limb(canvas, g_hip, Vector2(cx - 22.0, floor_y - 4.0), 10.5, 6.2, g_skin, g_skin.lightened(0.15))
		_draw_limb(canvas, g_hip, g_chest, 12.5 + giver.hips * 4.0, 12.5 + giver.build * 5.0, g_body_col, g_skin.lightened(0.16))
		_draw_limb(canvas, g_chest, r_hip + Vector2(4.0, 4.0), 6.0, 4.5, g_skin, g_skin.lightened(0.14))
		_draw_adult_head_side(canvas, g_head, 11.5, 1.0, giver, arousal, phase + 0.3, is_climax, false)

	else: # missionary
		var tx := thrust * 18.0
		var r_hip := Vector2(cx + 10.0 + tx * 0.25, floor_y - 18.0)
		var r_chest := Vector2(cx + 64.0 + tx * 0.18, floor_y - 22.0)
		var r_head := Vector2(cx + 92.0 + tx * 0.18, floor_y - 32.0)
		var g_hip := Vector2(cx - 22.0 + tx, floor_y - 36.0 + hip_roll * 0.4)
		var g_chest := Vector2(cx + 24.0 + tx * 0.6, floor_y - 72.0)
		var g_head := Vector2(cx + 52.0 + tx * 0.5, floor_y - 88.0)
		contact_pt = Vector2(cx - 4.0 + tx * 0.45, floor_y - 24.0)

		_draw_limb(canvas, r_chest, r_hip, 12.0 + receiver.build * 5.0, 13.0 + receiver.hips * 5.0, r_body_col, r_skin.lightened(0.18))
		_draw_limb(canvas, r_hip, Vector2(cx - 38.0, floor_y - 54.0), 9.5, 5.8, r_skin, r_skin.lightened(0.15))
		_draw_scene_belly_and_bust(canvas, r_chest, r_hip, -1.0, receiver, r_jig, undress_stage, arousal, fill_bonus)
		_draw_adult_head_side(canvas, r_head, 12.0, -1.0, receiver, arousal, phase, is_climax, false)

		if giver.has_penis() and undress_stage >= 2:
			_draw_scene_cock(canvas, g_hip + Vector2(6.0, 4.0), r_hip + Vector2(-6.0, -2.0), giver, g_jig, is_climax)

		_draw_limb(canvas, g_hip, Vector2(cx - 76.0, floor_y - 8.0), 10.0, 6.0, g_skin, g_skin.lightened(0.15))
		_draw_limb(canvas, g_hip, g_chest, 12.0 + giver.hips * 4.0, 12.5 + giver.build * 5.0, g_body_col, g_skin.lightened(0.16))
		_draw_limb(canvas, g_chest, Vector2(cx + 56.0, floor_y - 16.0), 6.0, 4.6, g_skin, g_skin.lightened(0.14))
		_draw_adult_head_side(canvas, g_head, 12.0, 1.0, giver, arousal, phase + 0.4, is_climax, false)

	# Sweat beads at high intensity
	if arousal > 0.55:
		var sw_col := Color(0.86, 0.94, 1.0, (arousal - 0.45) * 0.85)
		canvas.draw_circle(contact_pt + Vector2(-18, -34), 2.2, sw_col)
		canvas.draw_circle(contact_pt + Vector2(22, -40), 2.0, sw_col)

	# Render pooled fluid particles, internal fill X-ray hint, wetness, & mess decals
	if fluid != null:
		fluid.draw(canvas, contact_pt)
		if fluid.internal_fill_ratio() > 0.08:
			# Subtle translucent X-ray internal fill indicator near receiver's lower belly
			var xr_pos := Vector2(cx + 88.0, floor_y - 98.0)
			canvas.draw_rect(Rect2(xr_pos, Vector2(62, 54)), Color(0.10, 0.06, 0.12, 0.84))
			canvas.draw_rect(Rect2(xr_pos, Vector2(62, 54)), Color(0.92, 0.48, 0.58, 0.80), false, 1.5)
			var fill_h := 42.0 * fluid.internal_fill_ratio()
			canvas.draw_rect(Rect2(xr_pos.x + 8, xr_pos.y + 48 - fill_h, 46, fill_h), Color(0.97, 0.96, 0.92, 0.88))

	return contact_pt

static func _draw_scene_belly_and_bust(canvas: CanvasItem, chest: Vector2, hip: Vector2, dir: float, prof: BodyProfile, jig: JiggleBody, undress_stage: int, arousal: float, fill_bonus: float) -> void:
	var skin := prof.effective_skin_color()
	var col := prof.top_color if undress_stage == 0 else skin
	var belly_r := prof.belly_size() * 16.0 + fill_bonus
	if belly_r > 2.5:
		var mid := chest.lerp(hip, 0.55) + Vector2(dir * 6.0, 6.0 + jig.belly_y * 0.5)
		canvas.draw_circle(mid, 6.0 + belly_r, col.lightened(0.03))
	if prof.bust > 0.12:
		var br := 7.0 + prof.bust * 11.5
		var bp := chest + Vector2(dir * 10.0 + jig.bust_x * 0.45, 6.0 + jig.bust_y * 0.65)
		canvas.draw_circle(bp, br, col)
		if undress_stage >= 2:
			_draw_nipple(canvas, bp + Vector2(dir * br * 0.45, 1.0), br, prof, arousal)

static func _draw_scene_cock(canvas: CanvasItem, base: Vector2, tip: Vector2, giver: BodyProfile, jig: JiggleBody, is_climax: bool) -> void:
	var skin := giver.effective_skin_color()
	var c_col := skin.lerp(Color(0.82, 0.34, 0.42), 0.42)
	var shaft_w := 6.5 + clampf((giver.cock_girth_in - 4.0) / 4.5, 0.0, 1.0) * 6.5
	var ball_r := 5.5 + giver.ball_size * 7.5
	var tight := -3.0 if is_climax else 0.0
	canvas.draw_circle(base + Vector2(jig.balls_x * 0.45, 9.0 + tight + jig.balls_y * 0.55), ball_r, skin.darkened(0.15))
	canvas.draw_line(base, tip, c_col, shaft_w, true)
	canvas.draw_circle(tip, shaft_w * 0.56, c_col.lerp(Color(0.90, 0.32, 0.42), 0.35))
