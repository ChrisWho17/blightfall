extends RefCounted
class_name ScenePoseAnimator

# Keyframed, eased 2D skeletal pose animator for all 5 in-world positions:
# missionary, doggy, cowgirl, standing, pinned.
# Uses 2-bone analytical IK so knees/elbows bend naturally and hands grip the partner's body!

const POSITIONS: Array[String] = ["missionary", "doggy", "cowgirl", "standing", "pinned"]

static func stage_to_expression(arousal: float, is_climax: bool, is_cnc_struggle: bool = false) -> String:
	if is_climax:
		return "climax"
	if is_cnc_struggle:
		return "strain"
	if arousal >= 0.80:
		return "edge"
	if arousal >= 0.50:
		return "pleasure"
	if arousal >= 0.25:
		return "flushed"
	return "calm"

static func build_scene_rigs(
	anchor: Vector2,
	giver_prof: BodyProfile,
	recv_prof: BodyProfile,
	pos_id: String,
	phase: float,
	depth: float,
	arousal: float,
	is_climax: bool,
	g_jiggle: JiggleBody = null,
	r_jiggle: JiggleBody = null,
	is_cnc: bool = false
) -> Dictionary:
	var g := CharacterRig.new()
	var r := CharacterRig.new()
	g.scale = clampf(giver_prof.height_scale(), 0.90, 1.14)
	r.scale = clampf(recv_prof.height_scale(), 0.90, 1.14)
	g.arousal = clampf(0.45 + arousal * 0.55, 0.0, 1.0)
	r.arousal = clampf(0.35 + arousal * 0.65, 0.0, 1.0)
	g.expression = stage_to_expression(arousal, is_climax, false)
	r.expression = stage_to_expression(arousal, is_climax, is_cnc and arousal < 0.5)
	g.breath = sin(phase * 0.5) * 0.5 + 0.5
	r.breath = sin(phase * 0.5 + 0.8) * 0.5 + 0.5
	g.view_angle = "side"
	r.view_angle = "side"

	# Smooth eased elliptical hip thrust arc + partner recoil
	var thrust := (0.5 - 0.5 * cos(phase)) * depth # 0..depth smooth ease-in-out
	var arc_y := sin(phase) * (2.6 * depth)
	var recoil := thrust * 3.8 # partner rocks with each deep thrust
	var gs := g.scale
	var rs := r.scale

	var contact_pt := anchor + Vector2(0.0, -20.0)

	if pos_id == "doggy" or pos_id == "pinned":
		# Receiver on hands & knees (or pressed low on chest for CNC Pinned); Giver kneeling behind gripping hips!
		g.facing = 1.0
		r.facing = 1.0
		var pinned_drop := 9.0 * rs if pos_id == "pinned" else 0.0
		var r_pel := anchor + Vector2(14.0 * rs + recoil, -27.0 * rs + pinned_drop * 0.35 - arc_y * 0.3)
		var r_sp := r_pel + Vector2(12.5 * rs, 1.5 * rs + pinned_drop * 0.35)
		var r_ch := r_sp + Vector2(12.5 * rs, 2.5 * rs + pinned_drop * 0.55 - r.breath * 1.2)
		var r_nk := r_ch + Vector2(5.5 * rs, -2.5 * rs)
		var r_hd := r_nk + Vector2(5.5 * rs, -2.0 * rs + (2.5 if is_climax else 0.0))
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		r.bones["hip_l"] = r_pel + Vector2(-1.5 * rs, -1.0 * rs)
		r.bones["hip_r"] = r_pel + Vector2(1.5 * rs, 1.0 * rs)
		# Kneeling legs with 2-bone IK
		var r_knee_pos := Vector2(r_pel.x - 1.0 * rs, anchor.y - 3.5 * rs)
		var r_foot_pos := Vector2(r_pel.x - 17.0 * rs, anchor.y - 2.0 * rs)
		r.bones["knee_l"] = r_knee_pos + Vector2(-2.0 * rs, -1.0 * rs); r.bones["foot_l"] = r_foot_pos + Vector2(-2.0 * rs, 0.0)
		r.bones["knee_r"] = r_knee_pos; r.bones["foot_r"] = r_foot_pos
		# Bracing arms on floor (or pinned forearms) via 2-bone IK
		r.bones["shoulder_l"] = r_ch + Vector2(-1.0 * rs, -2.0 * rs)
		r.bones["shoulder_r"] = r_ch + Vector2(1.5 * rs, 1.5 * rs)
		var r_hand_t := Vector2(r_ch.x + (9.0 if pos_id == "pinned" else 4.0) * rs, anchor.y - 2.0 * rs)
		var r_la := CharacterRig.solve_2bone_ik(r.bones["shoulder_l"], r_hand_t + Vector2(-2.0 * rs, 0.0), 14.0 * rs, 13.5 * rs, -1.0)
		var r_ra := CharacterRig.solve_2bone_ik(r.bones["shoulder_r"], r_hand_t, 14.0 * rs, 13.5 * rs, -1.0)
		r.bones["elbow_l"] = r_la["joint"]; r.bones["hand_l"] = r_la["end"]
		r.bones["elbow_r"] = r_ra["joint"]; r.bones["hand_r"] = r_ra["end"]

		# Giver kneeling behind with elliptical hip thrust
		var g_pel := anchor + Vector2(-10.0 * gs + thrust * 13.0 * gs, -28.0 * gs + arc_y * 0.5)
		var g_lean := 0.58 if pos_id == "pinned" else 0.34
		var g_sp := g_pel + Vector2(sin(g_lean) * 12.5 * gs, -cos(g_lean) * 12.5 * gs)
		var g_ch := g_sp + Vector2(sin(g_lean) * 12.5 * gs, -cos(g_lean) * 12.5 * gs)
		var g_nk := g_ch + Vector2(4.0 * gs, -4.0 * gs)
		var g_hd := g_nk + Vector2(4.5 * gs, -5.0 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		g.bones["hip_l"] = g_pel + Vector2(-1.5 * gs, -1.0 * gs)
		g.bones["hip_r"] = g_pel + Vector2(1.5 * gs, 1.0 * gs)
		g.bones["knee_l"] = Vector2(g_pel.x - 4.0 * gs, anchor.y - 3.5 * gs)
		g.bones["foot_l"] = Vector2(g_pel.x - 21.0 * gs, anchor.y - 2.0 * gs)
		g.bones["knee_r"] = Vector2(g_pel.x + 1.0 * gs, anchor.y - 3.5 * gs)
		g.bones["foot_r"] = Vector2(g_pel.x - 16.0 * gs, anchor.y - 2.0 * gs)
		g.bones["shoulder_l"] = g_ch + Vector2(-1.5 * gs, -1.5 * gs)
		g.bones["shoulder_r"] = g_ch + Vector2(1.5 * gs, 1.5 * gs)
		# IK hands ACTUALLY GRIPPING receiver's hips / upper back!
		var grip_l := r_sp + Vector2(-2.0 * rs, -2.0 * rs) if pos_id == "pinned" else r_pel + Vector2(2.0 * rs, -3.5 * rs)
		var grip_r := r_ch + Vector2(-1.0 * rs, -1.5 * rs) if pos_id == "pinned" else r_pel + Vector2(3.0 * rs, 1.0 * rs)
		var g_la := CharacterRig.solve_2bone_ik(g.bones["shoulder_l"], grip_l, 14.5 * gs, 14.0 * gs, 1.0)
		var g_ra := CharacterRig.solve_2bone_ik(g.bones["shoulder_r"], grip_r, 14.5 * gs, 14.0 * gs, 1.0)
		g.bones["elbow_l"] = g_la["joint"]; g.bones["hand_l"] = g_la["end"]
		g.bones["elbow_r"] = g_ra["joint"]; g.bones["hand_r"] = g_ra["end"]

		contact_pt = r_pel + Vector2(-5.5 * rs, 3.0 * rs)

	elif pos_id == "missionary":
		# Receiver lying on back with knees bent up; Giver hovering/thrusting on top
		g.facing = 1.0
		r.facing = -1.0
		var r_pel := anchor + Vector2(6.0 * rs + recoil * 0.7, -8.0 * rs)
		var r_sp := r_pel + Vector2(12.5 * rs, -1.2 * rs - thrust * 1.4)
		var r_ch := r_sp + Vector2(12.0 * rs, -1.0 * rs - r.breath * 1.2)
		var r_nk := r_ch + Vector2(5.0 * rs, -1.5 * rs)
		var r_hd := r_nk + Vector2(5.5 * rs, -1.0 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		r.bones["hip_l"] = r_pel + Vector2(-1.0 * rs, -1.5 * rs); r.bones["hip_r"] = r_pel + Vector2(1.0 * rs, 1.0 * rs)
		var r_ll := CharacterRig.solve_2bone_ik(r.bones["hip_l"], r_pel + Vector2(-15.0 * rs, -14.0 * rs), 19.0 * rs, 18.5 * rs, 1.0)
		var r_rl := CharacterRig.solve_2bone_ik(r.bones["hip_r"], r_pel + Vector2(-10.0 * rs, -12.0 * rs), 19.0 * rs, 18.5 * rs, 1.0)
		r.bones["knee_l"] = r_ll["joint"]; r.bones["foot_l"] = r_ll["end"]
		r.bones["knee_r"] = r_rl["joint"]; r.bones["foot_r"] = r_rl["end"]
		r.bones["shoulder_l"] = r_ch + Vector2(-1.0 * rs, -1.5 * rs); r.bones["shoulder_r"] = r_ch + Vector2(1.0 * rs, 1.5 * rs)

		var g_pel := anchor + Vector2(-10.0 * gs + thrust * 12.0 * gs, -16.0 * gs + arc_y * 0.45)
		var g_sp := g_pel + Vector2(11.0 * gs, -6.5 * gs)
		var g_ch := g_sp + Vector2(11.0 * gs, -6.0 * gs)
		var g_nk := g_ch + Vector2(5.0 * gs, -2.5 * gs)
		var g_hd := g_nk + Vector2(5.5 * gs, -1.5 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		g.bones["hip_l"] = g_pel + Vector2(-1.5 * gs, -1.0 * gs); g.bones["hip_r"] = g_pel + Vector2(1.5 * gs, 1.0 * gs)
		g.bones["knee_l"] = Vector2(g_pel.x - 14.0 * gs, anchor.y - 3.0 * gs); g.bones["foot_l"] = Vector2(g_pel.x - 29.0 * gs, anchor.y - 2.0 * gs)
		g.bones["knee_r"] = Vector2(g_pel.x - 10.0 * gs, anchor.y - 3.0 * gs); g.bones["foot_r"] = Vector2(g_pel.x - 25.0 * gs, anchor.y - 2.0 * gs)
		g.bones["shoulder_l"] = g_ch + Vector2(-1.0 * gs, -1.5 * gs); g.bones["shoulder_r"] = g_ch + Vector2(1.5 * gs, 1.5 * gs)
		# Giver braces hands beside receiver's shoulders; Receiver grips giver's back!
		var g_la := CharacterRig.solve_2bone_ik(g.bones["shoulder_l"], r_ch + Vector2(2.0 * rs, 5.0 * rs), 14.5 * gs, 14.0 * gs, -1.0)
		var g_ra := CharacterRig.solve_2bone_ik(g.bones["shoulder_r"], r_ch + Vector2(-3.0 * rs, 6.0 * rs), 14.5 * gs, 14.0 * gs, -1.0)
		g.bones["elbow_l"] = g_la["joint"]; g.bones["hand_l"] = g_la["end"]
		g.bones["elbow_r"] = g_ra["joint"]; g.bones["hand_r"] = g_ra["end"]
		var r_la := CharacterRig.solve_2bone_ik(r.bones["shoulder_l"], g_ch + Vector2(-3.0 * gs, -1.0 * gs), 14.0 * rs, 13.5 * rs, 1.0)
		var r_ra := CharacterRig.solve_2bone_ik(r.bones["shoulder_r"], g_sp + Vector2(1.0 * gs, -1.0 * gs), 14.0 * rs, 13.5 * rs, 1.0)
		r.bones["elbow_l"] = r_la["joint"]; r.bones["hand_l"] = r_la["end"]
		r.bones["elbow_r"] = r_ra["joint"]; r.bones["hand_r"] = r_ra["end"]

		contact_pt = r_pel + Vector2(-4.0 * rs, -1.0 * rs)

	elif pos_id == "cowgirl":
		# Giver lying back; Receiver straddling on top riding with vertical bounce + hip grind!
		g.facing = -1.0
		r.facing = 1.0
		var g_pel := anchor + Vector2(-2.0 * gs, -8.5 * gs)
		var g_sp := g_pel + Vector2(12.5 * gs, -2.5 * gs)
		var g_ch := g_sp + Vector2(12.0 * gs, -3.5 * gs)
		var g_nk := g_ch + Vector2(4.5 * gs, -3.0 * gs)
		var g_hd := g_nk + Vector2(4.0 * gs, -3.5 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		g.bones["hip_l"] = g_pel + Vector2(-1.0 * gs, -1.0 * gs); g.bones["hip_r"] = g_pel + Vector2(1.0 * gs, 1.0 * gs)
		g.bones["knee_l"] = Vector2(g_pel.x - 16.0 * gs, anchor.y - 4.0 * gs); g.bones["foot_l"] = Vector2(g_pel.x - 32.0 * gs, anchor.y - 2.0 * gs)
		g.bones["knee_r"] = Vector2(g_pel.x - 13.0 * gs, anchor.y - 3.5 * gs); g.bones["foot_r"] = Vector2(g_pel.x - 29.0 * gs, anchor.y - 2.0 * gs)
		g.bones["shoulder_l"] = g_ch + Vector2(-1.0 * gs, -1.5 * gs); g.bones["shoulder_r"] = g_ch + Vector2(1.0 * gs, 1.5 * gs)

		# Receiver bouncing & grinding on top
		var bounce := (1.0 - thrust) * 10.5 * rs
		var r_pel := g_pel + Vector2(sin(phase) * 3.5 * rs, -9.5 * rs - bounce)
		var r_sp := r_pel + Vector2(-2.5 * rs, -12.0 * rs)
		var r_ch := r_sp + Vector2(-1.0 * rs, -12.0 * rs - r.breath * 1.2)
		var r_nk := r_ch + Vector2(1.5 * rs, -4.5 * rs)
		var r_hd := r_nk + Vector2(2.0 * rs, -5.8 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		r.bones["hip_l"] = r_pel + Vector2(-1.5 * rs, 0.0); r.bones["hip_r"] = r_pel + Vector2(1.5 * rs, 1.0 * rs)
		r.bones["knee_l"] = Vector2(r_pel.x + 8.0 * rs, anchor.y - 3.5 * rs); r.bones["foot_l"] = Vector2(r_pel.x - 10.0 * rs, anchor.y - 2.0 * rs)
		r.bones["knee_r"] = Vector2(r_pel.x + 11.0 * rs, anchor.y - 3.5 * rs); r.bones["foot_r"] = Vector2(r_pel.x - 7.0 * rs, anchor.y - 2.0 * rs)
		r.bones["shoulder_l"] = r_ch + Vector2(-1.0 * rs, 0.0); r.bones["shoulder_r"] = r_ch + Vector2(1.5 * rs, 1.5 * rs)
		# Giver hands grip receiver's hips; Receiver hands brace on giver's chest!
		var g_la := CharacterRig.solve_2bone_ik(g.bones["shoulder_l"], r_pel + Vector2(2.0 * rs, -2.0 * rs), 14.5 * gs, 14.0 * gs, 1.0)
		var g_ra := CharacterRig.solve_2bone_ik(g.bones["shoulder_r"], r_pel + Vector2(3.0 * rs, 1.0 * rs), 14.5 * gs, 14.0 * gs, 1.0)
		g.bones["elbow_l"] = g_la["joint"]; g.bones["hand_l"] = g_la["end"]
		g.bones["elbow_r"] = g_ra["joint"]; g.bones["hand_r"] = g_ra["end"]
		var r_la := CharacterRig.solve_2bone_ik(r.bones["shoulder_l"], g_ch + Vector2(-2.0 * gs, -1.0 * gs), 14.0 * rs, 13.5 * rs, -1.0)
		var r_ra := CharacterRig.solve_2bone_ik(r.bones["shoulder_r"], g_sp + Vector2(2.0 * gs, -2.0 * gs), 14.0 * rs, 13.5 * rs, -1.0)
		r.bones["elbow_l"] = r_la["joint"]; r.bones["hand_l"] = r_la["end"]
		r.bones["elbow_r"] = r_ra["joint"]; r.bones["hand_r"] = r_ra["end"]

		contact_pt = g_pel + Vector2(0.0, -5.0 * gs)

	else:
		# Standing (face-to-face lifted embrace or bent-forward standing thrust)
		g.facing = 1.0
		r.facing = 1.0
		var g_pel := anchor + Vector2(-10.0 * gs + thrust * 10.5 * gs, -38.0 * gs + arc_y * 0.4)
		var g_sp := g_pel + Vector2(2.5 * gs, -12.5 * gs)
		var g_ch := g_sp + Vector2(3.0 * gs, -12.5 * gs)
		var g_nk := g_ch + Vector2(2.0 * gs, -4.5 * gs)
		var g_hd := g_nk + Vector2(2.0 * gs, -6.2 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		g.bones["hip_l"] = g_pel + Vector2(-1.5 * gs, 1.0 * gs); g.bones["hip_r"] = g_pel + Vector2(1.5 * gs, 1.0 * gs)
		var g_ll := CharacterRig.solve_2bone_ik(g.bones["hip_l"], Vector2(anchor.x - 14.0 * gs, anchor.y), 19.5 * gs, 19.5 * gs, -1.0)
		var g_rl := CharacterRig.solve_2bone_ik(g.bones["hip_r"], Vector2(anchor.x - 6.0 * gs, anchor.y), 19.5 * gs, 19.5 * gs, -1.0)
		g.bones["knee_l"] = g_ll["joint"]; g.bones["foot_l"] = g_ll["end"]
		g.bones["knee_r"] = g_rl["joint"]; g.bones["foot_r"] = g_rl["end"]
		g.bones["shoulder_l"] = g_ch + Vector2(-1.5 * gs, 1.0 * gs); g.bones["shoulder_r"] = g_ch + Vector2(1.5 * gs, 1.5 * gs)

		var r_pel := anchor + Vector2(11.0 * rs + recoil, -37.0 * rs)
		var r_sp := r_pel + Vector2(11.0 * rs, -6.5 * rs)
		var r_ch := r_sp + Vector2(11.5 * rs, -5.0 * rs - r.breath * 1.1)
		var r_nk := r_ch + Vector2(4.5 * rs, -3.5 * rs)
		var r_hd := r_nk + Vector2(4.5 * rs, -4.5 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		r.bones["hip_l"] = r_pel + Vector2(-1.5 * rs, 1.0 * rs); r.bones["hip_r"] = r_pel + Vector2(1.5 * rs, 1.0 * rs)
		var r_ll := CharacterRig.solve_2bone_ik(r.bones["hip_l"], Vector2(anchor.x + 8.0 * rs, anchor.y), 19.5 * rs, 19.5 * rs, -1.0)
		var r_rl := CharacterRig.solve_2bone_ik(r.bones["hip_r"], Vector2(anchor.x + 15.0 * rs, anchor.y), 19.5 * rs, 19.5 * rs, -1.0)
		r.bones["knee_l"] = r_ll["joint"]; r.bones["foot_l"] = r_ll["end"]
		r.bones["knee_r"] = r_rl["joint"]; r.bones["foot_r"] = r_rl["end"]
		r.bones["shoulder_l"] = r_ch + Vector2(-1.0 * rs, 1.0 * rs); r.bones["shoulder_r"] = r_ch + Vector2(1.0 * rs, 1.5 * rs)
		var g_la := CharacterRig.solve_2bone_ik(g.bones["shoulder_l"], r_pel + Vector2(1.0 * rs, -3.0 * rs), 14.5 * gs, 14.0 * gs, 1.0)
		var g_ra := CharacterRig.solve_2bone_ik(g.bones["shoulder_r"], r_pel + Vector2(3.0 * rs, 1.0 * rs), 14.5 * gs, 14.0 * gs, 1.0)
		g.bones["elbow_l"] = g_la["joint"]; g.bones["hand_l"] = g_la["end"]
		g.bones["elbow_r"] = g_ra["joint"]; g.bones["hand_r"] = g_ra["end"]
		var r_la := CharacterRig.solve_2bone_ik(r.bones["shoulder_l"], r_ch + Vector2(10.0 * rs, 14.0 * rs), 14.0 * rs, 13.5 * rs, -1.0)
		var r_ra := CharacterRig.solve_2bone_ik(r.bones["shoulder_r"], r_ch + Vector2(8.0 * rs, 16.0 * rs), 14.0 * rs, 13.5 * rs, -1.0)
		r.bones["elbow_l"] = r_la["joint"]; r.bones["hand_l"] = r_la["end"]
		r.bones["elbow_r"] = r_ra["joint"]; r.bones["hand_r"] = r_ra["end"]

		contact_pt = r_pel + Vector2(-5.5 * rs, 2.0 * rs)

	# Compute secondary anchors & aim giver's cock directly into contact_pt
	CharacterRig._compute_secondary_anchors(g, giver_prof, g_jiggle)
	CharacterRig._compute_secondary_anchors(r, recv_prof, r_jiggle)
	if giver_prof.has_penis():
		var delta_c: Vector2 = contact_pt - (g.bones["cock_base"] as Vector2)
		var dir_to_c: Vector2 = delta_c.normalized() if delta_c.length_squared() > 0.01 else Vector2(g.facing, 0.0)
		var c_len := (8.0 + giver_prof.cock_length_in * 1.25) * gs
		g.bones["cock_tip"] = g.bones["cock_base"] + dir_to_c * c_len

	return {
		"giver_rig": g,
		"receiver_rig": r,
		"contact_pt": contact_pt,
		"cock_tip": g.bones["cock_tip"],
	}
