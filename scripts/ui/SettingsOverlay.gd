extends Control
class_name SettingsOverlay

signal closed

var _auto_accept_chk: CheckButton
var _furries_chk: CheckButton
var _cnc_chk: CheckButton
var _jiggle_chk: CheckButton
var _jiggle_slider: HSlider
var _jiggle_lbl: Label
var _audio_chk: CheckButton
var _haptics_chk: CheckButton
var _vol_slider: HSlider
var _ctrl_slider: HSlider
var _ctrl_lbl: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660, 540)
	UIKit.style_panel(panel, UIKit.PANEL_BG, UIKit.ACCENT, 12)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	v.add_child(UIKit.make_label("SETTINGS", 22, UIKit.ACCENT))

	_auto_accept_chk = CheckButton.new()
	_auto_accept_chk.text = "Auto-accept living seducers (standing choice)"
	_auto_accept_chk.toggled.connect(func(on: bool):
		Settings.auto_accept_seducers = on
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	v.add_child(_auto_accept_chk)

	var note := UIKit.make_label("When ON, your survivor automatically accepts propositions from living 21+ seducers without showing the prompt. Undead are never sexual, defeat never triggers scenes, and Stop is always instant.", 13, UIKit.TEXT_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

	_furries_chk = CheckButton.new()
	_furries_chk.text = "Furries & Anthro species (OFF by default)"
	_furries_chk.toggled.connect(func(on: bool):
		Settings.furries_enabled = on
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	v.add_child(_furries_chk)

	_cnc_chk = CheckButton.new()
	_cnc_chk.text = "CNC Ambush (OFF by default — requires negotiated safehouse pact)"
	_cnc_chk.toggled.connect(func(on: bool):
		Settings.cnc_ambush_enabled = on
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	v.add_child(_cnc_chk)

	_jiggle_chk = CheckButton.new()
	_jiggle_chk.text = "Soft-Body Jiggle Physics (bust, butt, thighs, belly, balls)"
	_jiggle_chk.toggled.connect(func(on: bool):
		Settings.jiggle_enabled = on
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	v.add_child(_jiggle_chk)

	var jig_row := HBoxContainer.new()
	_jiggle_lbl = UIKit.make_label("Jiggle Intensity: 100%", 15)
	jig_row.add_child(_jiggle_lbl)
	_jiggle_slider = HSlider.new()
	_jiggle_slider.min_value = 0.0
	_jiggle_slider.max_value = 2.0
	_jiggle_slider.step = 0.1
	_jiggle_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jiggle_slider.value_changed.connect(func(val: float):
		Settings.jiggle_intensity = val
		_jiggle_lbl.text = "Jiggle Intensity: %d%%" % int(round(val * 100.0))
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	jig_row.add_child(_jiggle_slider)
	v.add_child(jig_row)

	_audio_chk = CheckButton.new()
	_audio_chk.text = "Sound Effects"
	_audio_chk.toggled.connect(func(on: bool):
		Settings.audio_enabled = on
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	v.add_child(_audio_chk)

	var vol_row := HBoxContainer.new()
	vol_row.add_child(UIKit.make_label("Volume:", 15))
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.value_changed.connect(func(val: float):
		Settings.master_volume = val
		Settings.save_settings()
	)
	vol_row.add_child(_vol_slider)
	v.add_child(vol_row)

	_haptics_chk = CheckButton.new()
	_haptics_chk.text = "Android Haptics / Vibration"
	_haptics_chk.toggled.connect(func(on: bool):
		Settings.haptics_enabled = on
		Settings.save_settings()
	)
	v.add_child(_haptics_chk)

	var ctrl_row := HBoxContainer.new()
	_ctrl_lbl = UIKit.make_label("Touch Controls Size: 100%", 15)
	ctrl_row.add_child(_ctrl_lbl)
	_ctrl_slider = HSlider.new()
	_ctrl_slider.min_value = 0.8
	_ctrl_slider.max_value = 1.3
	_ctrl_slider.step = 0.05
	_ctrl_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ctrl_slider.value_changed.connect(func(val: float):
		Settings.controls_scale = val
		_ctrl_lbl.text = "Touch Controls Size: %d%%" % int(round(val * 100.0))
		Settings.save_settings()
		Settings.settings_changed.emit()
	)
	ctrl_row.add_child(_ctrl_slider)
	v.add_child(ctrl_row)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var close_btn := UIKit.make_button("Save & Close", UIKit.SAFE, Vector2(180, 44), 16)
	close_btn.pressed.connect(func():
		Settings.save_settings()
		visible = false
		closed.emit()
	)
	v.add_child(close_btn)

func open() -> void:
	_auto_accept_chk.set_pressed_no_signal(Settings.auto_accept_seducers)
	_furries_chk.set_pressed_no_signal(Settings.furries_enabled)
	_jiggle_chk.set_pressed_no_signal(Settings.jiggle_enabled)
	_jiggle_slider.set_value_no_signal(Settings.jiggle_intensity)
	_jiggle_lbl.text = "Jiggle Intensity: %d%%" % int(round(Settings.jiggle_intensity * 100.0))
	_audio_chk.set_pressed_no_signal(Settings.audio_enabled)
	_haptics_chk.set_pressed_no_signal(Settings.haptics_enabled)
	_vol_slider.set_value_no_signal(Settings.master_volume)
	_ctrl_slider.set_value_no_signal(Settings.controls_scale)
	_ctrl_lbl.text = "Touch Controls Size: %d%%" % int(round(Settings.controls_scale * 100.0))
	visible = true
