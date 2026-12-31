extends Node

const SETTINGS_PATH := "user://blightfall_settings.json"

var age_verified: bool = false
var auto_accept_seducers: bool = false # Default OFF; player's own standing choice
var furries_enabled: bool = false # Default OFF
var audio_enabled: bool = true
var master_volume: float = 0.8
var controls_scale: float = 1.0
var haptics_enabled: bool = true
var jiggle_enabled: bool = true
var jiggle_intensity: float = 1.0 # 0.0 .. 2.0
var cnc_ambush_enabled: bool = false # Default OFF; only active with negotiated CNC pact

signal settings_changed

func _ready() -> void:
	load_settings()

func to_dict() -> Dictionary:
	return {
		"age_verified": age_verified,
		"auto_accept_seducers": auto_accept_seducers,
		"furries_enabled": furries_enabled,
		"audio_enabled": audio_enabled,
		"master_volume": master_volume,
		"controls_scale": controls_scale,
		"haptics_enabled": haptics_enabled,
		"jiggle_enabled": jiggle_enabled,
		"jiggle_intensity": jiggle_intensity,
		"cnc_ambush_enabled": cnc_ambush_enabled,
	}

func from_dict(d: Dictionary) -> void:
	age_verified = bool(d.get("age_verified", false))
	auto_accept_seducers = bool(d.get("auto_accept_seducers", false))
	furries_enabled = bool(d.get("furries_enabled", false))
	audio_enabled = bool(d.get("audio_enabled", true))
	master_volume = clampf(float(d.get("master_volume", 0.8)), 0.0, 1.0)
	controls_scale = clampf(float(d.get("controls_scale", 1.0)), 0.8, 1.3)
	haptics_enabled = bool(d.get("haptics_enabled", true))
	jiggle_enabled = bool(d.get("jiggle_enabled", true))
	jiggle_intensity = clampf(float(d.get("jiggle_intensity", 1.0)), 0.0, 2.0)
	cnc_ambush_enabled = bool(d.get("cnc_ambush_enabled", false))
	settings_changed.emit()

func save_settings(path: String = SETTINGS_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true

func load_settings(path: String = SETTINGS_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		from_dict(parsed)
		return true
	return false
