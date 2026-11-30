extends Node

## Gerenciador de áudio de Pack Shift Rivals:
## - Usa buses dedicados (Master, Music, SFX, UI, Ambient) com volumes e mute persistentes
## - Reproduz WAVs originais do Menu Principal (seleção, confirmar, voltar, erro, transição, tema do café)
## - Mantém 100% compatibilidade com SFX procedurais de corrida/cidade e áudios CC0 da Kenney.

const SAMPLE_RATE: int = 22050
const KENNEY_ENGINE_PATH: String = "res://assets/kenney_racing/audio/engine.ogg"
const KENNEY_SKID_PATH: String = "res://assets/kenney_racing/audio/skid.ogg"
const KENNEY_IMPACT_PATH: String = "res://assets/kenney_racing/audio/impact.ogg"

const MENU_AUDIO_DIR: String = "res://assets/audio/menu/"
const MENU_THEME_PATH: String = "res://assets/audio/menu/menu_cafe_theme.wav"

var _sfx_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _day_ambient_player: AudioStreamPlayer
var _night_ambient_player: AudioStreamPlayer
var _footstep_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer

var master_volume: float = 0.8
var music_volume: float = 0.55
var sfx_volume: float = 0.8
var ui_volume: float = 0.85
var ambient_volume: float = 0.45
var muted: bool = false
var _current_music_mode: String = ""
var _last_ui_sfx_msec: Dictionary = {}
var _city_night_mix: float = 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sfx_bus: StringName = _resolve_bus(&"SFX")
	var ui_bus: StringName = _resolve_bus(&"UI")
	var music_bus: StringName = _resolve_bus(&"Music")
	var amb_bus: StringName = _resolve_bus(&"Ambient")

	for i: int in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%d" % i
		p.bus = sfx_bus
		add_child(p)
		_sfx_players.append(p)

	for i: int in range(4):
		var up := AudioStreamPlayer.new()
		up.name = "UI_%d" % i
		up.bus = ui_bus
		add_child(up)
		_ui_players.append(up)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = music_bus
	add_child(_music_player)

	_day_ambient_player = AudioStreamPlayer.new()
	_day_ambient_player.name = "CityDayAmbience"
	_day_ambient_player.bus = amb_bus
	add_child(_day_ambient_player)

	_night_ambient_player = AudioStreamPlayer.new()
	_night_ambient_player.name = "CityNightAmbience"
	_night_ambient_player.bus = amb_bus
	add_child(_night_ambient_player)

	_footstep_player = AudioStreamPlayer.new()
	_footstep_player.name = "CityFootsteps"
	_footstep_player.bus = sfx_bus
	_footstep_player.stream = _synth_footstep()
	add_child(_footstep_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.name = "EngineLoopPlayer"
	_engine_player.bus = sfx_bus
	add_child(_engine_player)
	if ResourceLoader.exists(KENNEY_ENGINE_PATH):
		var eng_stream: AudioStream = load(KENNEY_ENGINE_PATH) as AudioStream
		if eng_stream is AudioStreamOggVorbis:
			(eng_stream as AudioStreamOggVorbis).loop = true
		_engine_player.stream = eng_stream

	_skid_player = AudioStreamPlayer.new()
	_skid_player.name = "SkidLoopPlayer"
	_skid_player.bus = sfx_bus
	add_child(_skid_player)
	if ResourceLoader.exists(KENNEY_SKID_PATH):
		var skid_stream: AudioStream = load(KENNEY_SKID_PATH) as AudioStream
		if skid_stream is AudioStreamOggVorbis:
			(skid_stream as AudioStreamOggVorbis).loop = true
		_skid_player.stream = skid_stream

	_build_sfx_bank()
	apply_volumes()


func _resolve_bus(preferred: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred) != -1:
		return preferred
	return &"Master"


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
	_engine_player.volume_db = _linear_to_db_safe(0.28 if is_boosting else 0.19)

	if _skid_player != null and _skid_player.stream != null:
		if is_skidding:
			if not _skid_player.playing:
				_skid_player.play()
			_skid_player.pitch_scale = clampf(0.95 + spd * 0.35, 0.8, 1.6)
			_skid_player.volume_db = _linear_to_db_safe(0.18)
		elif _skid_player.playing:
			_skid_player.stop()


func stop_race_loops() -> void:
	if _engine_player != null and _engine_player.playing:
		_engine_player.stop()
	if _skid_player != null and _skid_player.playing:
		_skid_player.stop()


func update_city_ambience(hour: float, delta: float) -> void:
	if _current_music_mode != "city" or _day_ambient_player == null:
		return
	var sun_height: float = sin(TAU * (hour - 6.0) / 24.0)
	var target: float = 1.0 - smoothstep(-0.18, 0.14, sun_height)
	_city_night_mix = lerpf(_city_night_mix, target, 1.0 - exp(-delta * 2.0))
	_apply_city_ambience_mix()
	if not _day_ambient_player.playing:
		if _day_ambient_player.stream == null:
			_day_ambient_player.stream = _synth_city_ambience(false)
			_night_ambient_player.stream = _synth_city_ambience(true)
		_day_ambient_player.play()
		_night_ambient_player.play()


func _apply_city_ambience_mix() -> void:
	if _day_ambient_player == null:
		return
	var gain: float = 0.32
	if _day_ambient_player.bus == &"Master":
		gain *= ambient_volume
	_day_ambient_player.volume_db = _linear_to_db_safe(gain * (1.0 - _city_night_mix))
	_night_ambient_player.volume_db = _linear_to_db_safe(gain * _city_night_mix)


func play_city_footstep(sprinting: bool, alternate: bool) -> void:
	if _current_music_mode != "city" or _footstep_player == null or muted or sfx_volume <= 0.001:
		return
	var gain: float = 0.54 if sprinting else 0.42
	if _footstep_player.bus == &"Master":
		gain *= sfx_volume
	_footstep_player.volume_db = _linear_to_db_safe(gain)
	_footstep_player.pitch_scale = 1.04 if alternate else 0.96
	_footstep_player.play()


func stop_city_audio() -> void:
	if _day_ambient_player != null:
		_day_ambient_player.stop()
		_night_ambient_player.stop()
		_footstep_player.stop()


func apply_settings(settings: SettingsService) -> void:
	if settings == null:
		return
	master_volume = settings.master_volume
	music_volume = settings.music_volume
	sfx_volume = settings.sfx_volume
	ui_volume = settings.ui_volume
	ambient_volume = settings.ambient_volume
	muted = settings.muted
	apply_volumes()


func apply_volumes() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, muted)
		AudioServer.set_bus_volume_db(master_idx, _linear_to_db_safe(master_volume))

	_set_bus_vol(&"Music", music_volume)
	_set_bus_vol(&"SFX", sfx_volume)
	_set_bus_vol(&"UI", ui_volume)
	_set_bus_vol(&"Ambient", ambient_volume)

	# Headroom seguro por player (evita clipping mesmo com sobreposição)
	if _music_player != null:
		var use_bus: bool = AudioServer.get_bus_index(&"Music") != -1
		_music_player.volume_db = _linear_to_db_safe(0.55 if use_bus else master_volume * music_volume * 0.45)
	_apply_city_ambience_mix()


func _set_bus_vol(bus_name: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, _linear_to_db_safe(linear))


func play_ui_sfx(sfx_name: String, min_interval_ms: int = 45, pitch_scale: float = 1.0) -> bool:
	## Reproduz som de UI no bus UI com proteção contra duplicidade hover+focus e rajadas rápidas.
	if DisplayServer.get_name() == "headless":
		return false
	if muted or master_volume <= 0.001 or ui_volume <= 0.001:
		return false
	if not _sfx_cache.has(sfx_name):
		return false

	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_ui_sfx_msec.get(sfx_name, -10000))
	if min_interval_ms > 0 and (now_ms - prev_ms) < min_interval_ms:
		return false
	_last_ui_sfx_msec[sfx_name] = now_ms

	var stream: AudioStream = _sfx_cache[sfx_name] as AudioStream
	if stream == null or _ui_players.is_empty():
		return false

	var use_bus: bool = AudioServer.get_bus_index(&"UI") != -1
	var vol_db: float = _linear_to_db_safe(0.75 if use_bus else master_volume * ui_volume * 0.65)
	for p: AudioStreamPlayer in _ui_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch_scale
			p.volume_db = vol_db
			p.play()
			return true

	var fallback: AudioStreamPlayer = _ui_players[0]
	fallback.stream = stream
	fallback.pitch_scale = pitch_scale
	fallback.volume_db = vol_db
	fallback.play()
	return true


func play_sfx(sfx_name: String, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if muted:
		return
	if not _sfx_cache.has(sfx_name):
		return
	var stream: AudioStream = _sfx_cache[sfx_name] as AudioStream
	if stream == null or _sfx_players.is_empty():
		return
	var use_bus: bool = AudioServer.get_bus_index(&"SFX") != -1
	var vol_db: float = _linear_to_db_safe(0.72 if use_bus else master_volume * sfx_volume * 0.65)
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch_scale
			p.volume_db = vol_db
			p.play()
			return
	var fallback: AudioStreamPlayer = _sfx_players[0]
	fallback.stream = stream
	fallback.pitch_scale = pitch_scale
	fallback.volume_db = vol_db
	fallback.play()


func set_music_mode(mode: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if mode != "race" and mode != "championship":
		stop_race_loops()
	if mode != "city":
		stop_city_audio()
	if mode == _current_music_mode:
		return
	_current_music_mode = mode
	if _music_player == null:
		return

	if mode.is_empty():
		_music_player.stop()
		return

	var stream: AudioStream = null
	if mode == "menu" and ResourceLoader.exists(MENU_THEME_PATH):
		var loaded: AudioStream = load(MENU_THEME_PATH) as AudioStream
		if loaded is AudioStreamWAV:
			var wav: AudioStreamWAV = loaded as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			var bytes_per_frame: int = (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if wav.stereo else 1)
			wav.loop_begin = 0
			wav.loop_end = wav.data.size() / maxi(bytes_per_frame, 1)
		stream = loaded
	elif mode == "city":
		stream = _make_loop_wav(_synth_loop_melody([261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0, 349.23], 0.45, 0.22))
	elif mode == "race":
		stream = _make_loop_wav(_synth_loop_melody([220.0, 261.63, 329.63, 392.0, 329.63, 293.66, 349.23, 440.0], 0.24, 0.26))
	elif mode == "championship":
		stream = _make_loop_wav(_synth_loop_melody([293.66, 369.99, 440.0, 587.33, 523.25, 440.0, 392.0, 493.88], 0.2, 0.28))
	else:
		stream = _make_loop_wav(_synth_loop_melody([261.63, 392.0, 329.63, 440.0], 0.55, 0.18))

	if stream != null:
		_music_player.stream = stream
		apply_volumes()
		_music_player.play()


func _make_loop_wav(wav: AudioStreamWAV) -> AudioStreamWAV:
	if wav != null:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = wav.data.size() / 2
	return wav


func _load_menu_wav_or_fallback(key: String, filename: String, fallback: AudioStream) -> void:
	var full: String = MENU_AUDIO_DIR + filename
	if ResourceLoader.exists(full):
		var loaded: AudioStream = load(full) as AudioStream
		if loaded != null:
			_sfx_cache[key] = loaded
			return
	_sfx_cache[key] = fallback


func _build_sfx_bank() -> void:
	# Novos efeitos de UI originais (WAV com headroom normalizado)
	_load_menu_wav_or_fallback("ui_select", "ui_select.wav", _synth_tone(780.0, 960.0, 0.08, 0.28, "sine"))
	_load_menu_wav_or_fallback("ui_confirm", "ui_confirm.wav", _synth_chord([659.25, 987.77], 0.18, 0.34))
	_load_menu_wav_or_fallback("ui_back", "ui_back.wav", _synth_arpeggio([783.99, 587.33], 0.055, 0.3))
	_load_menu_wav_or_fallback("ui_error", "ui_error.wav", _synth_tone(185.0, 135.0, 0.18, 0.3, "triangle"))
	_load_menu_wav_or_fallback("ui_transition", "ui_transition.wav", _synth_tone(220.0, 480.0, 0.36, 0.25, "sine"))

	# SFX existentes do jogo preservados
	_sfx_cache["click"] = _sfx_cache.get("ui_select", _synth_tone(640.0, 720.0, 0.06, 0.35, "sine"))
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


func _synth_footstep() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 781
	var duration: float = 0.14
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var grit: float = 0.0
	for i: int in range(count):
		var time: float = float(i) / SAMPLE_RATE
		grit = lerpf(grit, rng.randf_range(-1.0, 1.0), 0.18)
		var envelope: float = minf(time / 0.009, 1.0) * pow(1.0 - time / duration, 3.0)
		var heel: float = sin(TAU * (110.0 - 140.0 * time) * time)
		var sample: float = (heel * 0.12 + grit * 0.20) * envelope
		data.encode_s16(i * 2, int(sample * 32767.0))
	return _pack_wav(data)


func _synth_city_ambience(night: bool) -> AudioStreamWAV:
	const DURATION: float = 12.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 473 if night else 864
	var count: int = int(SAMPLE_RATE * DURATION)
	var data := PackedByteArray()
	data.resize(count * 2)
	var breeze: float = 0.0
	for i: int in range(count):
		var time: float = float(i) / SAMPLE_RATE
		breeze = lerpf(breeze, rng.randf_range(-1.0, 1.0), 0.05 if night else 0.10)
		var bed: float = breeze * (0.085 + 0.025 * sin(TAU * time / DURATION))
		var call_time: float = fposmod(time + 0.35, 2.4 if night else 4.0)
		var call: float = 0.0
		if night and call_time < 0.48:
			var pulse: float = pow(maxf(0.0, sin(TAU * 8.33 * call_time)), 2.0)
			call = sin(TAU * 2900.0 * call_time) * pulse * 0.025
		elif not night and call_time < 0.27:
			var envelope: float = sin(PI * call_time / 0.27)
			call = sin(TAU * (1350.0 + 1700.0 * call_time) * call_time) * envelope * 0.035
		var seam: float = clampf(minf(time, DURATION - time) / 0.06, 0.0, 1.0)
		data.encode_s16(i * 2, int((bed + call) * seam * 32767.0))
	return _make_loop_wav(_pack_wav(data))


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
