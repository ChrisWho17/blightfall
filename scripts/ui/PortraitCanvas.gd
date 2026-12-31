extends Control
class_name PortraitCanvas

const VIEW_ANGLES: Array[String] = ["front", "three_quarter", "side"]

var profile: BodyProfile = null
var clothed: bool = true
var arousal: float = 0.0
var motion_phase: float = 0.0
var view_angle_idx: int = 1 # default flattering 3/4 view!

func _process(delta: float) -> void:
	if visible and profile != null:
		motion_phase += delta
		queue_redraw()

func cycle_view_angle() -> String:
	view_angle_idx = (view_angle_idx + 1) % VIEW_ANGLES.size()
	queue_redraw()
	return VIEW_ANGLES[view_angle_idx]

func _draw() -> void:
	if profile == null:
		return
	BodyDrawer.draw_portrait(self, Rect2(Vector2.ZERO, size), profile, clothed, arousal, motion_phase, null, -1, VIEW_ANGLES[view_angle_idx])
