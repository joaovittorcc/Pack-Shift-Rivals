extends Node

## Gerador e gerenciador de áudio 100% procedural e original (sem assets externos licenciados).
## Gera SFX suaves e música ambiente leve via AudioStreamWAV em memória.

const SAMPLE_RATE: int = 22050
const KENNEY_ENGINE_PATH: String = "res://assets/kenney_racing/audio/engine.ogg"
const KENNEY_SKID_PATH: String = "res://assets/kenney_racing/audio/skid.ogg"
const KENNEY_IMPACT_PATH: String = "res://assets/kenney_racing/audio/impact.ogg"

var _sfx_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer

var master_volume: float = 0.8
var music_volume: float = 0.55
var sfx_volume: float = 0.8
var ambient_volume: float = 0.45
var _current_music_mode: String = ""


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i: int in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%d" % i
		add_child(p)
		_sfx_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	add_child(_ambient_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.name = "EngineLoopPlayer"
	add_child(_engine_player)
	if ResourceLoader.exists(KENNEY_ENGINE_PATH):
		var eng_stream: AudioStream = load(KENNEY_ENGINE_PATH) as AudioStream
		if eng_stream is AudioStreamOggVorbis:
			(eng_stream as AudioStreamOggVorbis).loop = true
		_engine_player.stream = eng_stream

	_skid_player = AudioStreamPlayer.new()
	_skid_player.name = "SkidLoopPlayer"
	add_child(_skid_player)
	if ResourceLoader.exists(KENNEY_SKID_PATH):
		var skid_stream: AudioStream = load(KENNEY_SKID_PATH) as AudioStream
		if skid_stream is AudioStreamOggVorbis:
			(skid_stream as AudioStreamOggVorbis).loop = true
		_skid_player.stream = skid_stream

	_build_sfx_bank()
	apply_volumes()


func set_race_engine(active: bool, speed_ratio: float = 0.5, is_boosting: bool = false, is_skidding: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _engine_player == null or _engine_player.stream == null:
		return
	if not active:
		stop_race_loops()
		return
	if not _engine_player.playing:
		_engine_player.play()
	var spd: float = clampf(speed_ratio, 0.0, 1.4)
	var target_pitch: float = clampf(0.75 + spd * 0.95 + (0.28 if is_boosting else 0.0), 0.65, 2.3)
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, target_pitch, 0.15)
	var eng_lin: float = master_volume * sfx_volume * (0.28 if is_boosting else 0.19)
	_engine_player.volume_db = _linear_to_db_safe(eng_lin)

	if _skid_player != null and _skid_player.stream != null:
		if is_skidding:
			if not _skid_player.playing:
				_skid_player.play()
			_skid_player.pitch_scale = clampf(0.95 + spd * 0.35, 0.8, 1.6)
			_skid_player.volume_db = _linear_to_db_safe(master_volume * sfx_volume * 0.18)
		elif _skid_player.playing:
			_skid_player.stop()


func stop_race_loops() -> void:
	if _engine_player != null and _engine_player.playing:
		_engine_player.stop()
	if _skid_player != null and _skid_player.playing:
		_skid_player.stop()


func apply_settings(settings: SettingsService) -> void:
	if settings == null:
		return
	master_volume = settings.master_volume
	music_volume = settings.music_volume
	sfx_volume = settings.sfx_volume
	ambient_volume = settings.ambient_volume
	apply_volumes()


func apply_volumes() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _music_player != null:
		_music_player.volume_db = _linear_to_db_safe(master_volume * music_volume * 0.35)
	if _ambient_player != null:
		_ambient_player.volume_db = _linear_to_db_safe(master_volume * ambient_volume * 0.25)


func play_sfx(sfx_name: String, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _sfx_cache.has(sfx_name):
		return
	var stream: AudioStream = _sfx_cache[sfx_name] as AudioStream
	if stream == null:
		return
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch_scale
			p.volume_db = _linear_to_db_safe(master_volume * sfx_volume * 0.65)
			p.play()
			return
	# Se todos estiverem ocupados, reaproveita o primeiro
	var fallback: AudioStreamPlayer = _sfx_players[0]
	fallback.stream = stream
	fallback.pitch_scale = pitch_scale
	fallback.volume_db = _linear_to_db_safe(master_volume * sfx_volume * 0.65)
	fallback.play()


func set_music_mode(mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if mode != "race" and mode != "championship":
		stop_race_loops()
	if mode == _current_music_mode:
		return
	_current_music_mode = mode
	if _music_player == null:
		return

	if mode.is_empty():
		_music_player.stop()
		return

	var stream: AudioStreamWAV = null
	if mode == "city":
		stream = _synth_loop_melody([261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0, 349.23], 0.45, 0.22)
	elif mode == "race":
		stream = _synth_loop_melody([220.0, 261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0], 0.24, 0.26)
	elif mode == "championship":
		stream = _synth_loop_melody([293.66, 369.99, 440.0, 587.33, 523.25, 440.0, 392.0, 493.88], 0.2, 0.28)
	else:
		stream = _synth_loop_melody([261.63, 392.0, 329.63, 440.0], 0.55, 0.18)

	if stream != null:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = stream.data.size() / 2
		_music_player.stream = stream
		apply_volumes()
		_music_player.play()


func _build_sfx_bank() -> void:
	_sfx_cache["click"] = _synth_tone(640.0, 720.0, 0.06, 0.35, "sine")
	_sfx_cache["buy"] = _synth_chord([523.25, 659.25, 783.99], 0.22, 0.35)
	_sfx_cache["reveal_common"] = _synth_chord([440.0, 554.37], 0.28, 0.35)
	_sfx_cache["reveal_rare"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.45, 0.42)
	_sfx_cache["reveal_legendary"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.08, 0.45)
	_sfx_cache["scan_complete"] = _synth_arpeggio([392.0, 523.25, 659.25, 783.99], 0.07, 0.4)
	_sfx_cache["countdown_tick"] = _synth_tone(480.0, 480.0, 0.12, 0.42, "sine")
	_sfx_cache["countdown_go"] = _synth_tone(784.0, 987.77, 0.28, 0.48, "triangle")
	_sfx_cache["turbo"] = _synth_tone(240.0, 720.0, 0.3, 0.4, "triangle")
	_sfx_cache["missile"] = _synth_tone(680.0, 140.0, 0.32, 0.44, "saw")
	if ResourceLoader.exists(KENNEY_IMPACT_PATH):
		_sfx_cache["impact"] = load(KENNEY_IMPACT_PATH) as AudioStream
	else:
		_sfx_cache["impact"] = _synth_tone(260.0, 70.0, 0.25, 0.5, "saw")
	_sfx_cache["freeze"] = _synth_arpeggio([1174.66, 987.77, 1318.51], 0.06, 0.36)
	_sfx_cache["shield"] = _synth_chord([392.0, 587.33, 783.99], 0.28, 0.4)
	_sfx_cache["recovery"] = _synth_arpeggio([440.0, 587.33, 880.0], 0.06, 0.38)
	_sfx_cache["blocked"] = _synth_tone(320.0, 220.0, 0.12, 0.35, "saw")
	_sfx_cache["victory"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.1, 0.48)
	_sfx_cache["finish"] = _synth_chord([392.0, 493.88, 587.33], 0.35, 0.4)


func _synth_tone(freq_start: float, freq_end: float, duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var count: int = maxi(int(SAMPLE_RATE * duration), 64)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = sin(PI * t) if t < 0.1 else (1.0 - t)
		var sample_f: float = 0.0
		match wave:
			"saw":
				sample_f = (fposmod(phase / TAU, 1.0) * 2.0 - 1.0)
			"triangle":
				sample_f = asin(sin(phase)) * (2.0 / PI)
			_:
				sample_f = sin(phase)
		var s16: int = clampi(int(sample_f * amp * env * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s16)
	return _pack_wav(data)


func _synth_chord(freqs: Array[float], duration: float, amp: float) -> AudioStreamWAV:
	var count: int = maxi(int(SAMPLE_RATE * duration), 64)
	var data := PackedByteArray()
	data.resize(count * 2)
	var inv_n: float = 1.0 / maxf(float(freqs.size()), 1.0)
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var env: float = minf(t * 14.0, 1.0) * pow(1.0 - t, 1.3)
		var acc: float = 0.0
		for f: float in freqs:
			acc += sin(TAU * f * (float(i) / float(SAMPLE_RATE)))
		var s16: int = clampi(int(acc * inv_n * amp * env * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s16)
	return _pack_wav(data)


func _synth_arpeggio(notes: Array[float], step_sec: float, amp: float) -> AudioStreamWAV:
	var total_dur: float = float(notes.size()) * step_sec + 0.12
	var count: int = maxi(int(SAMPLE_RATE * total_dur), 64)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var sec: float = float(i) / float(SAMPLE_RATE)
		var note_idx: int = mini(int(sec / step_sec), notes.size() - 1)
		var local_t: float = fmod(sec, step_sec) / maxf(step_sec, 0.01)
		var env: float = minf(local_t * 10.0, 1.0) * (1.0 - local_t * 0.6)
		var f: float = notes[note_idx]
		var val: float = sin(TAU * f * sec) * 0.75 + sin(TAU * f * 2.0 * sec) * 0.25
		var s16: int = clampi(int(val * amp * env * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s16)
	return _pack_wav(data)


func _synth_loop_melody(notes: Array[float], note_dur: float, amp: float) -> AudioStreamWAV:
	var samples_per_note: int = maxi(int(SAMPLE_RATE * note_dur), 64)
	var total_samples: int = samples_per_note * notes.size()
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	for n: int in range(notes.size()):
		var freq: float = notes[n]
		for j: int in range(samples_per_note):
			var idx: int = n * samples_per_note + j
			var t: float = float(j) / float(samples_per_note)
			var env: float = minf(t * 16.0, 1.0) * (1.0 - t * 0.45)
			var sec: float = float(idx) / float(SAMPLE_RATE)
			var val: float = sin(TAU * freq * sec) * 0.65 + sin(TAU * (freq * 0.5) * sec) * 0.35
			var s16: int = clampi(int(val * amp * env * 32767.0), -32768, 32767)
			data.encode_s16(idx * 2, s16)
	return _pack_wav(data)


func _pack_wav(pcm16: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm16
	return wav


func _linear_to_db_safe(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(linear)
