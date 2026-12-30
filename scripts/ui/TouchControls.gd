extends Control
class_name TouchControls

signal weapon_cycle_pressed
signal medkit_pressed

var input_state: Dictionary = {
	"left": false, "right": false, "up": false, "down": false,
	"jump": false, "shoot": false, "reload": false, "interact": false,
}

var _left_box: Control
var _right_box: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_controls()
	Settings.settings_changed.connect(_apply_scale)
	_apply_scale()

func _build_controls() -> void:
	_left_box = Control.new()
	_left_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_left_box.offset_left = 18
	_left_box.offset_top = -185
	_left_box.offset_right = 260
	_left_box.offset_bottom = -16
	_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left_box)

	_add_hold_btn(_left_box, "◀", "left", Rect2(0, 56, 72, 64))
	_add_hold_btn(_left_box, "▶", "right", Rect2(148, 56, 72, 64))
	_add_hold_btn(_left_box, "▲", "up", Rect2(74, 0, 72, 54))
	_add_hold_btn(_left_box, "▼", "down", Rect2(74, 118, 72, 52))

	_right_box = Control.new()
	_right_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_right_box.offset_left = -315
	_right_box.offset_top = -195
	_right_box.offset_right = -18
	_right_box.offset_bottom = -16
	_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right_box)

	_add_hold_btn(_right_box, "SHOOT", "shoot", Rect2(185, 86, 108, 78), Color(0.76, 0.28, 0.18, 0.85))
	_add_hold_btn(_right_box, "JUMP", "jump", Rect2(74, 96, 102, 68), Color(0.24, 0.46, 0.66, 0.85))
	_add_hold_btn(_right_box, "USE", "interact", Rect2(0, 104, 66, 60), Color(0.24, 0.56, 0.38, 0.85))
	_add_hold_btn(_right_box, "RELOAD", "reload", Rect2(198, 16, 94, 56), Color(0.32, 0.30, 0.36, 0.85))

	var gun_btn := UIKit.make_button("GUN", Color(0.38, 0.32, 0.24, 0.88), Vector2(88, 56), 15)
	gun_btn.position = Vector2(98, 16)
	gun_btn.size = Vector2(88, 56)
	gun_btn.pressed.connect(func(): weapon_cycle_pressed.emit())
	_right_box.add_child(gun_btn)

	var med_btn := UIKit.make_button("MED", Color(0.58, 0.22, 0.24, 0.88), Vector2(76, 56), 15)
	med_btn.position = Vector2(10, 16)
	med_btn.size = Vector2(76, 56)
	med_btn.pressed.connect(func(): medkit_pressed.emit())
	_right_box.add_child(med_btn)

func _add_hold_btn(parent: Control, label: String, key: String, rect: Rect2, col: Color = Color(0.18, 0.18, 0.22, 0.80)) -> void:
	var b := UIKit.make_button(label, col, rect.size, 17)
	b.position = rect.position
	b.size = rect.size
	b.button_down.connect(func(): input_state[key] = true)
	b.button_up.connect(func(): input_state[key] = false)
	b.mouse_exited.connect(func(): input_state[key] = false)
	parent.add_child(b)

func _apply_scale() -> void:
	var sc := Vector2(Settings.controls_scale, Settings.controls_scale)
	if _left_box != null:
		_left_box.pivot_offset = Vector2(0, _left_box.size.y)
		_left_box.scale = sc
	if _right_box != null:
		_right_box.pivot_offset = Vector2(_right_box.size.x, _right_box.size.y)
		_right_box.scale = sc
