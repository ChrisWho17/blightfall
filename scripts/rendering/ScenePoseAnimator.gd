extends RefCounted
class_name ScenePoseAnimator

# v0.4.1 Anatomically Coherent Keyframed Pose Animator for ALL 5 positions:
# missionary, doggy, cowgirl, standing, pinned.
# Guarantees:
# - Every limb segment strictly solved via 2-bone IK (exact bone lengths, zero detached limbs!)
# - Head strictly connected to neck
# - Giver's cock_base anchored to pelvis and aligned directly into receiver's vagina_target
# - Partial insertion depth rendered cleanly via occlusion at penetration_entry
# - Only ONE engaged cock (giver's), never floating mid-air!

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

static func _solve_leg_exact(rig: CharacterRig, side: String, hip: Vector2, foot_target: Vector2, l1: float, l2: float, bend: float) -> void:
	rig.bones["hip_" + side] = hip
	var ik := CharacterRig.solve_2bone_ik(hip, foot_target, l1, l2, bend)
	rig.bones["knee_" + side] = ik["joint"]
	rig.bones["foot_" + side] = ik["end"]

static func _solve_arm_exact(rig: CharacterRig, side: String, shoulder: Vector2, hand_target: Vector2, l1: float, l2: float, bend: float) -> void:
	rig.bones["shoulder_" + side] = shoulder
	var ik := CharacterRig.solve_2bone_ik(shoulder, hand_target, l1, l2, bend)
	rig.bones["elbow_" + side] = ik["joint"]
	rig.bones["hand_" + side] = ik["end"]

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
	g.scale = clampf(giver_prof.height_scale(), 0.90, 1.12)
	r.scale = clampf(recv_prof.height_scale(), 0.90, 1.12)
	g.arousal = clampf(0.45 + arousal * 0.55, 0.0, 1.0)
	r.arousal = clampf(0.35 + arousal * 0.65, 0.0, 1.0)
	g.expression = stage_to_expression(arousal, is_climax, false)
	r.expression = stage_to_expression(arousal, is_climax, is_cnc and arousal < 0.55)
	g.breath = sin(phase * 0.5) * 0.5 + 0.5
	r.breath = sin(phase * 0.5 + 0.8) * 0.5 + 0.5
	g.view_angle = "side"
	r.view_angle = "side"
	g.is_giver_engaged = giver_prof.has_penis()
	r.is_giver_engaged = false

	var gs := g.scale
	var rs := r.scale
	var g_lu := 19.0 * gs; var g_ll := 19.0 * gs; var g_au := 13.8 * gs; var g_al := 13.2 * gs
	var r_lu := 19.0 * rs; var r_ll := 19.0 * rs; var r_au := 13.8 * rs; var r_al := 13.2 * rs
	g.bone_lengths = {"leg_u": g_lu, "leg_l": g_ll, "arm_u": g_au, "arm_l": g_al, "neck_l": 4.6 * gs, "head_l": 6.6 * gs}
	r.bone_lengths = {"leg_u": r_lu, "leg_l": r_ll, "arm_u": r_au, "arm_l": r_al, "neck_l": 4.6 * rs, "head_l": 6.6 * rs}

	# Smooth eased thrust 0..depth (0 = pulled back showing shaft, 1 = buried deep!)
	var thrust := (0.5 - 0.5 * cos(phase)) * clampf(depth, 0.25, 1.0)
	var arc_y := sin(phase) * (2.0 * depth)
	var recoil := thrust * 3.0

	if pos_id == "doggy":
		# Clear, readable Doggy: Receiver on hands & knees (breasts/belly hang DOWN!); Giver kneeling upright behind!
		g.facing = 1.0
		r.facing = 1.0
		r.custom_front_dir = Vector2(0.15, 0.99).normalized()
		var r_pel := anchor + Vector2(14.0 * rs + recoil, -25.0 * rs)
		var r_sp := r_pel + Vector2(12.0 * rs, 1.0 * rs)
		var r_ch := r_sp + Vector2(12.5 * rs, 1.2 * rs - r.breath * 0.9)
		var r_nk := r_ch + Vector2(4.4 * rs, -2.0 * rs)
		var r_hd := r_nk + Vector2(6.0 * rs, -2.2 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		# Kneeling legs via exact 2-bone IK (knees on floor under pelvis, feet back behind!)
		_solve_leg_exact(r, "l", r_pel + Vector2(-1.0 * rs, -1.0 * rs), Vector2(r_pel.x - 14.0 * rs, anchor.y - 2.0 * rs), r_lu, r_ll, -1.0)
		_solve_leg_exact(r, "r", r_pel + Vector2(1.0 * rs, 1.0 * rs), Vector2(r_pel.x - 11.0 * rs, anchor.y - 1.5 * rs), r_lu, r_ll, -1.0)
		# Bracing straight-ish arms supporting chest cleanly on the floor!
		_solve_arm_exact(r, "l", r_ch + Vector2(-1.0 * rs, -1.0 * rs), Vector2(r_ch.x + 2.0 * rs, anchor.y - 1.5 * rs), r_au, r_al, -1.0)
		_solve_arm_exact(r, "r", r_ch + Vector2(1.0 * rs, 1.0 * rs), Vector2(r_ch.x + 5.0 * rs, anchor.y - 1.5 * rs), r_au, r_al, -1.0)

		# Giver kneeling upright behind with smooth hip thrust into receiver's pelvis!
		var g_pel := r_pel + Vector2((-11.5 + thrust * 5.8) * gs, -0.5 * gs + arc_y * 0.30)
		var g_sp := g_pel + Vector2(3.0 * gs, -12.0 * gs)
		var g_ch := g_sp + Vector2(4.0 * gs, -12.2 * gs)
		var g_nk := g_ch + Vector2(2.2 * gs, -4.2 * gs)
		var g_hd := g_nk + Vector2(2.4 * gs, -6.2 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		_solve_leg_exact(g, "l", g_pel + Vector2(-1.0 * gs, -1.0 * gs), Vector2(g_pel.x - 16.0 * gs, anchor.y - 2.0 * gs), g_lu, g_ll, -1.0)
		_solve_leg_exact(g, "r", g_pel + Vector2(1.0 * gs, 1.0 * gs), Vector2(g_pel.x - 12.0 * gs, anchor.y - 1.5 * gs), g_lu, g_ll, -1.0)
		# Giver hands gripping receiver's waist/hips via 2-bone IK!
		_solve_arm_exact(g, "l", g_ch + Vector2(-1.0 * gs, -1.0 * gs), r_pel + Vector2(2.0 * rs, -4.0 * rs), g_au, g_al, 1.0)
		_solve_arm_exact(g, "r", g_ch + Vector2(1.0 * gs, 1.0 * gs), r_pel + Vector2(3.0 * rs, 0.5 * rs), g_au, g_al, 1.0)

	elif pos_id == "pinned":
		# Clear, readable CNC Pinned (prone bone / face-down press — breasts/belly hang DOWN!)
		g.facing = 1.0
		r.facing = 1.0
		r.custom_front_dir = Vector2(0.10, 0.99).normalized()
		var r_pel := anchor + Vector2(12.0 * rs + recoil, -18.5 * rs)
		var r_sp := r_pel + Vector2(12.0 * rs, 4.0 * rs)
		var r_ch := r_sp + Vector2(12.0 * rs, 4.5 * rs - r.breath * 0.7)
		var r_nk := r_ch + Vector2(4.4 * rs, -1.0 * rs)
		var r_hd := r_nk + Vector2(6.2 * rs, -1.0 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		# Receiver legs neatly extended back along the street floor (zero jumble!)
		_solve_leg_exact(r, "l", r_pel + Vector2(-1.0 * rs, -1.0 * rs), Vector2(r_pel.x - 16.0 * rs, anchor.y - 2.0 * rs), r_lu, r_ll, -1.0)
		_solve_leg_exact(r, "r", r_pel + Vector2(1.0 * rs, 1.0 * rs), Vector2(r_pel.x - 13.0 * rs, anchor.y - 1.5 * rs), r_lu, r_ll, -1.0)
		# Receiver arms cleanly braced forward in front of head/shoulders on the ground!
		_solve_arm_exact(r, "l", r_ch + Vector2(-1.0 * rs, -1.0 * rs), Vector2(r_hd.x + 14.0 * rs, anchor.y - 1.5 * rs), r_au, r_al, 1.0)
		_solve_arm_exact(r, "r", r_ch + Vector2(1.0 * rs, 1.0 * rs), Vector2(r_hd.x + 10.0 * rs, anchor.y - 1.5 * rs), r_au, r_al, 1.0)

		# Giver kneeling & leaning forward over receiver's back, pinning shoulder & hip!
		var g_pel := r_pel + Vector2((-11.2 + thrust * 5.5) * gs, -2.5 * gs + arc_y * 0.30)
		var g_sp := g_pel + Vector2(8.0 * gs, -9.2 * gs)
		var g_ch := g_sp + Vector2(8.5 * gs, -8.8 * gs)
		var g_nk := g_ch + Vector2(3.6 * gs, -2.8 * gs)
		var g_hd := g_nk + Vector2(4.4 * gs, -4.6 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		_solve_leg_exact(g, "l", g_pel + Vector2(-1.0 * gs, -1.0 * gs), Vector2(g_pel.x - 18.0 * gs, anchor.y - 2.0 * gs), g_lu, g_ll, -1.0)
		_solve_leg_exact(g, "r", g_pel + Vector2(1.0 * gs, 1.0 * gs), Vector2(g_pel.x - 14.0 * gs, anchor.y - 1.5 * gs), g_lu, g_ll, -1.0)
		_solve_arm_exact(g, "l", g_ch + Vector2(-1.0 * gs, -1.0 * gs), r_ch + Vector2(-1.0 * rs, -3.5 * rs), g_au, g_al, 1.0)
		_solve_arm_exact(g, "r", g_ch + Vector2(1.0 * gs, 1.0 * gs), r_sp + Vector2(2.0 * rs, -2.0 * rs), g_au, g_al, 1.0)

	elif pos_id == "missionary":
		# Clear, readable Missionary: Receiver on back (front UP!), Giver hovering on top (front DOWN!)
		g.facing = 1.0
		r.facing = -1.0
		r.custom_front_dir = Vector2(-0.15, -0.99).normalized()
		g.custom_front_dir = Vector2(0.45, 0.89).normalized()
		var r_pel := anchor + Vector2(4.0 * rs + recoil * 0.6, -7.5 * rs)
		var r_sp := r_pel + Vector2(12.2 * rs, -0.8 * rs)
		var r_ch := r_sp + Vector2(12.2 * rs, -0.8 * rs - r.breath * 0.8)
		var r_nk := r_ch + Vector2(4.5 * rs, -1.0 * rs)
		var r_hd := r_nk + Vector2(6.4 * rs, -0.8 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		# Receiver bent knees raised comfortably around giver's hips
		_solve_leg_exact(r, "l", r_pel + Vector2(-1.0 * rs, -1.0 * rs), Vector2(r_pel.x - 20.0 * rs, anchor.y - 8.0 * rs), r_lu, r_ll, 1.0)
		_solve_leg_exact(r, "r", r_pel + Vector2(1.0 * rs, 1.0 * rs), Vector2(r_pel.x - 16.0 * rs, anchor.y - 5.0 * rs), r_lu, r_ll, 1.0)

		var g_pel := r_pel + Vector2((-10.8 + thrust * 5.5) * gs, -6.2 * gs + arc_y * 0.35)
		var g_sp := g_pel + Vector2(10.5 * gs, -5.8 * gs)
		var g_ch := g_sp + Vector2(10.8 * gs, -5.6 * gs)
		var g_nk := g_ch + Vector2(4.2 * gs, -2.0 * gs)
		var g_hd := g_nk + Vector2(5.6 * gs, -2.4 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		_solve_leg_exact(g, "l", g_pel + Vector2(-1.0 * gs, -1.0 * gs), Vector2(g_pel.x - 24.0 * gs, anchor.y - 2.0 * gs), g_lu, g_ll, -1.0)
		_solve_leg_exact(g, "r", g_pel + Vector2(1.0 * gs, 1.0 * gs), Vector2(g_pel.x - 20.0 * gs, anchor.y - 1.5 * gs), g_lu, g_ll, -1.0)
		# Giver hands brace beside receiver's shoulders; Receiver hands hold giver's back!
		_solve_arm_exact(g, "l", g_ch + Vector2(-1.0 * gs, -1.0 * gs), Vector2(r_ch.x + 2.0 * rs, anchor.y - 2.0 * rs), g_au, g_al, -1.0)
		_solve_arm_exact(g, "r", g_ch + Vector2(1.0 * gs, 1.0 * gs), Vector2(r_ch.x - 2.0 * rs, anchor.y - 1.5 * rs), g_au, g_al, -1.0)
		_solve_arm_exact(r, "l", r_ch + Vector2(-1.0 * rs, -1.0 * rs), g_ch + Vector2(-2.0 * gs, -1.0 * gs), r_au, r_al, 1.0)
		_solve_arm_exact(r, "r", r_ch + Vector2(1.0 * rs, 1.0 * rs), g_sp + Vector2(2.0 * gs, -1.0 * gs), r_au, r_al, 1.0)

	elif pos_id == "cowgirl":
		# Clear, readable Cowgirl: Giver lying back (front UP!), Receiver straddling upright on top!
		g.facing = -1.0
		r.facing = 1.0
		g.custom_front_dir = Vector2(-0.10, -0.99).normalized()
		var g_pel := anchor + Vector2(-4.0 * gs, -7.5 * gs)
		var g_sp := g_pel + Vector2(12.2 * gs, -1.5 * gs)
		var g_ch := g_sp + Vector2(12.0 * gs, -2.5 * gs)
		var g_nk := g_ch + Vector2(4.2 * gs, -2.2 * gs)
		var g_hd := g_nk + Vector2(5.2 * gs, -3.6 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		_solve_leg_exact(g, "l", g_pel + Vector2(-1.0 * gs, -1.0 * gs), Vector2(g_pel.x - 32.0 * gs, anchor.y - 2.0 * gs), g_lu, g_ll, 1.0)
		_solve_leg_exact(g, "r", g_pel + Vector2(1.0 * gs, 1.0 * gs), Vector2(g_pel.x - 28.0 * gs, anchor.y - 1.5 * gs), g_lu, g_ll, 1.0)

		var bounce := (1.0 - thrust) * 7.5 * rs
		var r_pel := g_pel + Vector2(0.0 + sin(phase) * 2.0 * rs, -6.5 * rs - bounce)
		var r_sp := r_pel + Vector2(-1.5 * rs, -12.0 * rs)
		var r_ch := r_sp + Vector2(-0.5 * rs, -12.2 * rs - r.breath * 0.9)
		var r_nk := r_ch + Vector2(1.0 * rs, -4.5 * rs)
		var r_hd := r_nk + Vector2(1.5 * rs, -6.4 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		_solve_leg_exact(r, "l", r_pel + Vector2(-1.0 * rs, 0.0), Vector2(r_pel.x - 14.0 * rs, anchor.y - 2.0 * rs), r_lu, r_ll, 1.0)
		_solve_leg_exact(r, "r", r_pel + Vector2(1.0 * rs, 1.0 * rs), Vector2(r_pel.x - 10.0 * rs, anchor.y - 1.5 * rs), r_lu, r_ll, 1.0)
		_solve_arm_exact(g, "l", g_ch + Vector2(-1.0 * gs, -1.0 * gs), r_pel + Vector2(2.0 * rs, -2.0 * rs), g_au, g_al, 1.0)
		_solve_arm_exact(g, "r", g_ch + Vector2(1.0 * gs, 1.0 * gs), r_pel + Vector2(3.0 * rs, 1.0 * rs), g_au, g_al, 1.0)
		_solve_arm_exact(r, "l", r_ch + Vector2(-1.0 * rs, 0.0), g_ch + Vector2(-2.0 * gs, -1.0 * gs), r_au, r_al, -1.0)
		_solve_arm_exact(r, "r", r_ch + Vector2(1.0 * rs, 1.0 * rs), g_sp + Vector2(2.0 * gs, -1.5 * gs), r_au, r_al, -1.0)

	else:
		# Clear, readable Standing (from behind, receiver leaning forward with hands on knees!)
		g.facing = 1.0
		r.facing = 1.0
		r.custom_front_dir = Vector2(0.55, 0.84).normalized()
		var r_pel := anchor + Vector2(11.0 * rs + recoil, -36.5 * rs)
		var r_sp := r_pel + Vector2(10.5 * rs, -6.0 * rs)
		var r_ch := r_sp + Vector2(10.8 * rs, -5.2 * rs - r.breath * 0.8)
		var r_nk := r_ch + Vector2(4.0 * rs, -2.8 * rs)
		var r_hd := r_nk + Vector2(4.8 * rs, -4.6 * rs)
		r.bones["pelvis"] = r_pel; r.bones["spine"] = r_sp; r.bones["chest"] = r_ch; r.bones["neck"] = r_nk; r.bones["head"] = r_hd
		_solve_leg_exact(r, "l", r_pel + Vector2(-1.0 * rs, 0.5 * rs), Vector2(r_pel.x - 2.0 * rs, anchor.y), r_lu, r_ll, -1.0)
		_solve_leg_exact(r, "r", r_pel + Vector2(1.0 * rs, 0.5 * rs), Vector2(r_pel.x + 3.0 * rs, anchor.y), r_lu, r_ll, -1.0)
		_solve_arm_exact(r, "l", r_ch + Vector2(-1.0 * rs, 0.5 * rs), r.bones["knee_l"] + Vector2(4.0 * rs, -2.0 * rs), r_au, r_al, -1.0)
		_solve_arm_exact(r, "r", r_ch + Vector2(1.0 * rs, 1.0 * rs), r.bones["knee_r"] + Vector2(5.0 * rs, -2.0 * rs), r_au, r_al, -1.0)

		var g_pel := r_pel + Vector2((-11.5 + thrust * 5.5) * gs, -0.5 * gs + arc_y * 0.25)
		var g_sp := g_pel + Vector2(2.2 * gs, -12.0 * gs)
		var g_ch := g_sp + Vector2(2.6 * gs, -12.2 * gs)
		var g_nk := g_ch + Vector2(1.5 * gs, -4.4 * gs)
		var g_hd := g_nk + Vector2(1.8 * gs, -6.4 * gs)
		g.bones["pelvis"] = g_pel; g.bones["spine"] = g_sp; g.bones["chest"] = g_ch; g.bones["neck"] = g_nk; g.bones["head"] = g_hd
		_solve_leg_exact(g, "l", g_pel + Vector2(-1.0 * gs, 0.5 * gs), Vector2(g_pel.x - 4.0 * gs, anchor.y), g_lu, g_ll, -1.0)
		_solve_leg_exact(g, "r", g_pel + Vector2(1.0 * gs, 0.5 * gs), Vector2(g_pel.x + 2.0 * gs, anchor.y), g_lu, g_ll, -1.0)
		_solve_arm_exact(g, "l", g_ch + Vector2(-1.0 * gs, 0.5 * gs), r_pel + Vector2(2.0 * rs, -3.0 * rs), g_au, g_al, 1.0)
		_solve_arm_exact(g, "r", g_ch + Vector2(1.0 * gs, 1.0 * gs), r_pel + Vector2(3.5 * rs, 0.5 * rs), g_au, g_al, 1.0)

	# Compute pelvis-anchored secondary bones (bust, butt, balls, cock_base, vagina_target!)
	CharacterRig._compute_secondary_anchors(g, giver_prof, g_jiggle)
	CharacterRig._compute_secondary_anchors(r, recv_prof, r_jiggle)

	if pos_id == "cowgirl":
		g.bones["cock_base"] = (g.bones["pelvis"] as Vector2) + Vector2(0.0, -3.2 * gs)
		r.bones["vagina_target"] = (r.bones["pelvis"] as Vector2) + Vector2(0.0, 3.8 * rs)
	# Lock giver's engaged cock strictly from giver.cock_base -> receiver.vagina_target (with occlusion at entry!)
	var entry_pt: Vector2 = r.bones["vagina_target"]
	g.penetration_entry = entry_pt
	if giver_prof.has_penis():
		var delta_c: Vector2 = entry_pt - (g.bones["cock_base"] as Vector2)
		var dir_c: Vector2 = delta_c.normalized() if delta_c.length_squared() > 0.01 else Vector2(g.facing, 0.0)
		var c_len := (6.5 + giver_prof.cock_length_in * 0.95) * gs
		g.bones["cock_tip"] = (g.bones["cock_base"] as Vector2) + dir_c * c_len

	return {
		"giver_rig": g,
		"receiver_rig": r,
		"contact_pt": entry_pt,
		"cock_tip": g.bones["cock_tip"],
	}
