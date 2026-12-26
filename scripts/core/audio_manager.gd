extends Node
## Zero-dependency procedural SFX synthesizer using AudioStreamWAV + haptic helper.

const SAMPLE_RATE: int = 22050
const PENTATONIC: Array[float] = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.5]

var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0


func _ready() -> void:
	for i in range(8):
		var player := AudioStreamPlayer.new()
		player.volume_db = -6.0
		add_child(player)
		_pool.append(player)


func _enabled() -> bool:
	return bool(SaveManager.get_setting("sound", true))


func _play_stream(stream: AudioStreamWAV, vol_db: float = -6.0) -> void:
	if not _enabled() or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = stream
	p.volume_db = vol_db
	p.play()


func vibrate(ms: int = 25) -> void:
	if not bool(SaveManager.get_setting("haptics", true)):
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(ms)


func _synth_tone(freq_start: float, freq_end: float, duration: float, wave: String = "sine", decay: float = 4.5, amp: float = 0.55) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(max(1, count - 1))
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = exp(-decay * t)
		if t < 0.04:
			env *= t / 0.04
		var sample: float = 0.0
		match wave:
			"triangle":
				sample = (2.0 / PI) * asin(sin(phase))
			"square":
				sample = 0.55 if sin(phase) >= 0.0 else -0.55
			"noise_click":
				sample = sin(phase) * 0.6 + (randf() * 2.0 - 1.0) * 0.4
			_:
				sample = sin(phase)
		var pcm: int = clampi(int(sample * env * amp * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_chord(freqs: Array[float], duration: float, stagger: float = 0.06) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * (duration + stagger * float(freqs.size())))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var time: float = float(i) / float(SAMPLE_RATE)
		var sum: float = 0.0
		for n in range(freqs.size()):
			var local_t: float = time - float(n) * stagger
			if local_t >= 0.0 and local_t <= duration:
				var p: float = local_t / duration
				var env: float = exp(-3.5 * p) * minf(1.0, p / 0.05)
				sum += sin(TAU * freqs[n] * local_t) * env * 0.28
		var pcm: int = clampi(int(sum * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func play_click() -> void:
	_play_stream(_synth_tone(620.0, 420.0, 0.055, "triangle", 7.0, 0.4), -8.0)


func play_slide() -> void:
	_play_stream(_synth_tone(260.0, 340.0, 0.07, "sine", 6.0, 0.3), -10.0)


func play_launch() -> void:
	_play_stream(_synth_tone(320.0, 760.0, 0.14, "triangle", 3.8, 0.45), -6.0)
	vibrate(18)


func play_ricochet(bounce_idx: int) -> void:
	var freq: float = PENTATONIC[clampi(bounce_idx, 0, PENTATONIC.size() - 1)]
	_play_stream(_synth_tone(freq, freq * 1.12, 0.12, "sine", 5.5, 0.55), -5.0)
	vibrate(12)


func play_portal() -> void:
	_play_stream(_synth_tone(440.0, 1080.0, 0.22, "sine", 2.5, 0.5), -6.0)
	vibrate(20)


func play_unlock() -> void:
	_play_stream(_synth_chord([659.25, 880.0, 1174.66], 0.22, 0.05), -5.0)
	vibrate(30)


func play_rotate() -> void:
	_play_stream(_synth_tone(420.0, 630.0, 0.10, "triangle", 5.0, 0.4), -7.0)


func play_blocked() -> void:
	_play_stream(_synth_tone(180.0, 95.0, 0.18, "square", 5.2, 0.45), -7.0)
	vibrate(65)


func play_hint() -> void:
	_play_stream(_synth_chord([783.99, 1046.5], 0.20, 0.06), -6.0)


func play_victory() -> void:
	_play_stream(_synth_chord([523.25, 659.25, 783.99, 1046.5], 0.45, 0.08), -4.0)
	vibrate(50)


func play_fail() -> void:
	_play_stream(_synth_chord([329.63, 277.18, 220.0], 0.35, 0.09), -5.0)
	vibrate(90)
