extends Control
class_name PortraitCanvas

var profile: BodyProfile = null
var clothed: bool = true
var arousal: float = 0.0
var motion_phase: float = 0.0

func _draw() -> void:
	if profile == null:
		return
	BodyDrawer.draw_portrait(self, Rect2(Vector2.ZERO, size), profile, clothed, arousal, motion_phase)
