extends Node

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _next_idx: int = 0

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_build_sounds()

func _build_sounds() -> void:
	_streams["pistol"] = _make_noise_burst(0.09, 260.0, 0.7)
	_streams["shotgun"] = _make_noise_burst(0.18, 110.0, 0.9)
	_streams["smg"] = _make_noise_burst(0.06, 360.0, 0.55)
	_streams["reload"] = _make_tone(0.12, 520.0, 740.0, 0.35)
	_streams["jump"] = _make_tone(0.10, 190.0, 390.0, 0.30)
	_streams["hit"] = _make_noise_burst(0.07, 140.0, 0.5)
	_streams["pickup"] = _make_tone(0.16, 440.0, 880.0, 0.35)
	_streams["ui"] = _make_tone(0.05, 620.0, 680.0, 0.25)
	_streams["breath_soft"] = _make_noise_burst(0.18, 220.0, 0.22)
	_streams["breath_intense"] = _make_tone(0.24, 340.0, 480.0, 0.30)
	_streams["wet_pulse"] = _make_noise_burst(0.08, 170.0, 0.26)
	_streams["climax_pulse"] = _make_tone(0.32, 420.0, 290.0, 0.38)

func play(sound_name: String) -> void:
	if not Settings.audio_enabled or not _streams.has(sound_name):
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[sound_name]
	p.volume_db = linear_to_db(maxf(0.01, Settings.master_volume * 0.6))
	p.play()

func vibrate(ms: int = 25) -> void:
	if Settings.haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func _make_noise_burst(duration: float, tone_hz: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tone_hz * 100.0)
	for i in count:
		var t := float(i) / float(rate)
		var env := pow(1.0 - float(i) / float(count), 1.8)
		var sample := (rng.randf_range(-1.0, 1.0) * 0.65 + sin(TAU * tone_hz * t) * 0.35) * env * gain
		var s16 := clampi(int(sample * 32767.0), -32768, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _make_tone(duration: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var frac := float(i) / float(count)
		var freq := lerpf(f0, f1, frac)
		phase += TAU * freq / float(rate)
		var env := sin(frac * PI)
		var sample := sin(phase) * env * gain
		var s16 := clampi(int(sample * 32767.0), -32768, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
