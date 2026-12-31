extends RefCounted
class_name BodyDrawer

# v0.4.1 High-Craft 2D Skeletal Renderer facade.

static func draw_platformer_body(
	canvas: CanvasItem,
	foot_pos: Vector2,
	facing: float,
	profile: BodyProfile,
	anim_state: String,
	anim_time: float,
	weapon_id: String = "",
	_recoil: float = 0.0,
	muzzle_flash: float = 0.0,
	_grabbed: bool = false,
	_squash_x: float = 1.0,
	_squash_y: float = 1.0,
	_reload_p: float = 0.0,
	jiggle: JiggleBody = null,
	collapsed: bool = false
) -> void:
	canvas.draw_colored_polygon(
		CharacterRig._ellipse_poly(foot_pos + Vector2(0.0, 1.5), 24.0 if collapsed else 14.0, 4.2, 0.0, 14),
		Color(0.02, 0.02, 0.03, 0.44)
	)
	var rig := CharacterRig.build_standing_pose(profile, foot_pos, facing, anim_state, anim_time, 1.0, jiggle, "side", collapsed)
	CharacterRig.draw_rig(canvas, rig, profile, 0, weapon_id if not collapsed else "", muzzle_flash, "all")

static func draw_undead(
	canvas: CanvasItem,
	foot_pos: Vector2,
	facing: float,
	kind: String,
	anim_state: String,
	anim_time: float,
	flash: float = 0.0
) -> void:
	canvas.draw_colored_polygon(
		CharacterRig._ellipse_poly(foot_pos + Vector2(0.0, 1.5), 15.0, 4.2, 0.0, 12),
		Color(0.02, 0.02, 0.03, 0.42)
	)
	var rig := CharacterRig.build_undead_pose(kind, foot_pos, facing, anim_state, anim_time)
	CharacterRig.draw_rig(canvas, rig, null, 0, "", 0.0, "all")
	if flash > 0.0:
		canvas.draw_circle(rig.bones["chest"], 15.0 * rig.scale, Color(1.0, 0.85, 0.80, 0.35 * flash))

static func draw_portrait(
	canvas: CanvasItem,
	rect: Rect2,
	profile: BodyProfile,
	clothed: bool = true,
	arousal: float = 0.0,
	motion_phase: float = 0.0,
	jiggle: JiggleBody = null,
	undress_stage: int = -1,
	view_angle: String = "front"
) -> void:
	canvas.draw_rect(rect, Color(0.09, 0.09, 0.13, 1.0))
	var glow_c := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.44)
	canvas.draw_circle(glow_c, rect.size.x * 0.46, Color(0.24, 0.18, 0.28, 0.26))
	canvas.draw_circle(glow_c, rect.size.x * 0.28, Color(0.36, 0.24, 0.32, 0.18))

	var stage := undress_stage if undress_stage >= 0 else (0 if clothed else 3)
	var foot := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.90)
	var target_scale := clampf((rect.size.y * 0.78) / 80.0, 1.8, 5.2)
	canvas.draw_colored_polygon(
		CharacterRig._ellipse_poly(foot + Vector2(0.0, 3.5), 30.0 * (target_scale / 3.0), 8.0 * (target_scale / 3.0), 0.0, 18),
		Color(0.02, 0.02, 0.04, 0.48)
	)
	var rig := CharacterRig.build_standing_pose(profile, foot, 1.0, "idle", motion_phase, target_scale, jiggle, view_angle, false)
	rig.arousal = arousal
	CharacterRig.draw_rig(canvas, rig, profile, stage, "", 0.0, "all")

static func draw_inworld_scene(
	canvas: CanvasItem,
	anchor: Vector2,
	player_prof: BodyProfile,
	partner_prof: BodyProfile,
	giver_role: String,
	position_id: String,
	phase: float,
	depth: float,
	arousal: float,
	is_climax: bool,
	undress_stage: int,
	p_jiggle: JiggleBody,
	n_jiggle: JiggleBody,
	fluid: SceneFluidSystem,
	is_cnc: bool = false
) -> Vector2:
	var giver_prof := player_prof if giver_role == "player" else partner_prof
	var recv_prof := partner_prof if giver_role == "player" else player_prof
	var g_j := p_jiggle if giver_role == "player" else n_jiggle
	var r_j := n_jiggle if giver_role == "player" else p_jiggle

	canvas.draw_colored_polygon(
		CharacterRig._ellipse_poly(anchor + Vector2(4.0, 2.0), 40.0, 7.5, 0.0, 20),
		Color(0.02, 0.02, 0.04, 0.50)
	)

	var pose := ScenePoseAnimator.build_scene_rigs(
		anchor, giver_prof, recv_prof, position_id, phase, depth, arousal, is_climax, g_j, r_j, is_cnc
	)
	var g_rig: CharacterRig = pose["giver_rig"]
	var r_rig: CharacterRig = pose["receiver_rig"]
	var contact_pt: Vector2 = pose["contact_pt"]

	# Proper anatomically occluded layering:
	# 1. Back limbs of both characters
	CharacterRig.draw_rig(canvas, r_rig, recv_prof, undress_stage, "", 0.0, "back")
	CharacterRig.draw_rig(canvas, g_rig, giver_prof, undress_stage, "", 0.0, "back")
	# 2. Main bodies + occluded penetrating shaft cleanly visible at the groin junction!
	if position_id == "cowgirl":
		CharacterRig.draw_rig(canvas, g_rig, giver_prof, undress_stage, "", 0.0, "body")
		CharacterRig.draw_rig(canvas, g_rig, giver_prof, undress_stage, "", 0.0, "penetration")
		CharacterRig.draw_rig(canvas, r_rig, recv_prof, undress_stage, "", 0.0, "body")
	else:
		CharacterRig.draw_rig(canvas, r_rig, recv_prof, undress_stage, "", 0.0, "body")
		CharacterRig.draw_rig(canvas, g_rig, giver_prof, undress_stage, "", 0.0, "penetration")
		CharacterRig.draw_rig(canvas, g_rig, giver_prof, undress_stage, "", 0.0, "body")
	# 4. Foreground gripping arms
	CharacterRig.draw_rig(canvas, r_rig, recv_prof, undress_stage, "", 0.0, "front_arms")
	CharacterRig.draw_rig(canvas, g_rig, giver_prof, undress_stage, "", 0.0, "front_arms")

	if fluid != null:
		fluid.draw(canvas, contact_pt)
		var fill_r := fluid.internal_fill_ratio()
		if fill_r > 0.05:
			var bel_pt: Vector2 = r_rig.bones["pelvis"].lerp(r_rig.bones["spine"], 0.35)
			canvas.draw_colored_polygon(
				CharacterRig._ellipse_poly(bel_pt, 4.8 * clampf(fill_r, 0.25, 1.0), 3.2 * clampf(fill_r, 0.25, 1.0), 0.0, 12),
				Color(1.0, 0.95, 0.96, 0.38 * fill_r)
			)

	return contact_pt
