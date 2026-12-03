class_name Sfx
extends Node
## Sound effects. Each name plays a recorded sample when the licensed packs
## have been imported (res://audio/sfx/, see tools/import_audio.gd: not in
## git), picking a random variant; otherwise it's synthesized in code the
## first time it's played. Main adds one Sfx node; everything else calls
## Sfx.play("name"), which does nothing when there's no Sfx node (tests,
## tools) or sound is switched off.
##
## Samples play at the loudness of the synthesized sound they replace, so
## the mix tuned for those still holds. Sfx also keeps the music setting.
##
## Presentation only. Its random numbers (pitch wobble, noise) never touch
## the engine's.

const RATE := 22050
const VOICES := 12
const SETTINGS_PATH := "user://settings.json"
const SAMPLE_DIR := "res://audio/sfx/"
## The loudness tools/import_audio.gd evens the samples out to (dBFS).
const SAMPLE_TARGET_DB := -16.0

static var _inst: Sfx = null

var enabled := true
var music_enabled := true
var _cache := {}
var _manifest := {}  ## name -> [{file, gain_db}] from the importer
var _samples := {}  ## name -> [[AudioStream, gain_db]]
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_inst = self
	_rng.seed = 7
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_load_settings()
	var m := SAMPLE_DIR + "manifest.json"
	if FileAccess.file_exists(m):
		var d = JSON.parse_string(FileAccess.get_file_as_string(m))
		if d is Dictionary:
			_manifest = d


## Builds the sounds one per frame after startup, so the first swing or the
## victory sting never stalls a frame.
const WARM := ["click", "coin", "swing", "hit", "clash", "step", "swing_heavy", "hit_heavy", "block_wood", "bow",
	"arrow_hit", "throw", "crossbow", "gun", "fall", "ring", "error", "reroll", "victory", "defeat", "draw"]
var _warm_i := 0


func _process(_delta: float) -> void:
	if _warm_i >= WARM.size():
		set_process(false)
		return
	var n: String = WARM[_warm_i]
	_warm_i += 1
	if not _cache.has(n):
		_cache[n] = _make(n)
	_samples_for(n)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


## Plays a sound by name. volume_db: loudness offset; vary: random pitch
## spread (0.06 = ±6%).
static func play(name: String, volume_db := 0.0, vary := 0.06) -> void:
	if _inst == null or not _inst.enabled:
		return
	_inst._play(name, volume_db, vary)


static func is_on() -> bool:
	return _inst != null and _inst.enabled


static func set_on(on: bool) -> void:
	if _inst == null:
		return
	_inst.enabled = on
	_inst._save_settings()
	Ambience.refresh()


static func music_on() -> bool:
	return _inst != null and _inst.music_enabled


static func set_music_on(on: bool) -> void:
	if _inst == null:
		return
	_inst.music_enabled = on
	_inst._save_settings()
	Music.refresh()


## The recorded variants for a sound, each with the gain that brings it to
## the synthesized sound's loudness. Empty when the packs aren't imported.
func _samples_for(name: String) -> Array:
	if _samples.has(name):
		return _samples[name]
	var out := []
	if _manifest.has(name):
		var synth: AudioStreamWAV = _cache.get(name)
		if synth == null:
			synth = _make(name)
			_cache[name] = synth
		var match_db := _loudest_db(synth) - SAMPLE_TARGET_DB if synth != null else 0.0
		for e in _manifest[name]:
			var s = load(SAMPLE_DIR + str(e["file"]))
			if s is AudioStream:
				# Capped: a very quiet recording boosted further only adds noise.
				out.append([s, minf(float(e["gain_db"]) + match_db, 10.0)])
	_samples[name] = out
	return out


## The loudest 50 ms of a synthesized sound, in dBFS.
static func _loudest_db(s: AudioStreamWAV) -> float:
	var d := s.data
	var win := RATE / 20
	var best := 0.0
	var acc := 0.0
	var n := 0
	for i in range(0, d.size() - 1, 2):
		var v := d.decode_s16(i) / 32768.0
		acc += v * v
		n += 1
		if n == win:
			best = maxf(best, acc / n)
			acc = 0.0
			n = 0
	if n > 0:
		best = maxf(best, acc / n)
	return linear_to_db(sqrt(best)) if best > 0.0 else SAMPLE_TARGET_DB


func _play(name: String, volume_db: float, vary: float) -> void:
	var stream: AudioStream = null
	var gain := 0.0
	var variants := _samples_for(name)
	if not variants.is_empty():
		var v: Array = variants[_rng.randi() % variants.size()]
		stream = v[0]
		gain = v[1]
	else:
		stream = _cache.get(name)
		if stream == null:
			stream = _make(name)
			if stream == null:
				return
			_cache[name] = stream
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = stream
	p.volume_db = volume_db - 4.0 + gain
	p.pitch_scale = 1.0 + _rng.randf_range(-vary, vary)
	p.play()


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if d is Dictionary:
		enabled = bool(d.get("sound", true))
		music_enabled = bool(d.get("music", true))


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"sound": enabled, "music": music_enabled}))


# --- Synthesis ------------------------------------------------------------

func _make(name: String) -> AudioStreamWAV:
	var buf: PackedFloat32Array
	match name:
		"swing":
			buf = _buf(0.22)
			_whoosh(buf, 0.0, 0.22, 500.0, 2600.0, 0.55)
		"swing_heavy":
			buf = _buf(0.32)
			_whoosh(buf, 0.0, 0.32, 160.0, 1300.0, 0.7)
		"throw":
			buf = _buf(0.38)
			_whoosh(buf, 0.0, 0.38, 300.0, 1800.0, 0.5)
		"clash":
			buf = _buf(0.5)
			for f in [1870.0, 2630.0, 3410.0, 4720.0, 5980.0]:
				_tone(buf, 0.0, f * _rng.randf_range(0.97, 1.03), 0.08 + _rng.randf() * 0.1, 0.16, 0.0)
			_noise(buf, 0.0, 0.03, 0.008, 9000.0, 2500.0, 0.5)
		"block_wood":
			buf = _buf(0.3)
			_tone(buf, 0.0, 150.0, 0.06, 0.6, -60.0)
			_tone(buf, 0.0, 310.0, 0.035, 0.25, 0.0)
			_noise(buf, 0.0, 0.12, 0.035, 1100.0, 80.0, 0.6)
		"hit":
			buf = _buf(0.3)
			_noise(buf, 0.0, 0.2, 0.05, 750.0, 40.0, 0.9)
			_tone(buf, 0.0, 95.0, 0.08, 0.6, -40.0)
			_noise(buf, 0.0, 0.04, 0.012, 3500.0, 600.0, 0.25)
		"hit_heavy":
			buf = _buf(0.45)
			_noise(buf, 0.0, 0.3, 0.09, 500.0, 30.0, 1.0)
			_tone(buf, 0.0, 72.0, 0.14, 0.8, -30.0)
			_noise(buf, 0.0, 0.05, 0.02, 2600.0, 400.0, 0.45)
		"bow":
			buf = _buf(0.35)
			_tone(buf, 0.0, 230.0, 0.12, 0.5, -30.0)
			_tone(buf, 0.0, 460.0, 0.05, 0.2, -50.0)
			_noise(buf, 0.0, 0.03, 0.008, 8000.0, 2500.0, 0.3)
			_whoosh(buf, 0.03, 0.25, 1200.0, 4000.0, 0.25)
		"crossbow":
			buf = _buf(0.3)
			_noise(buf, 0.0, 0.04, 0.012, 6000.0, 900.0, 0.8)
			_tone(buf, 0.0, 170.0, 0.06, 0.6, -50.0)
			_whoosh(buf, 0.02, 0.2, 1200.0, 4000.0, 0.25)
		"gun":
			buf = _buf(0.9)
			_noise(buf, 0.0, 0.9, 0.22, 3200.0, 30.0, 1.0)
			_tone(buf, 0.0, 58.0, 0.22, 0.9, -20.0)
			_noise(buf, 0.0, 0.03, 0.006, 10000.0, 1000.0, 0.7)
		"arrow_hit":
			buf = _buf(0.15)
			_noise(buf, 0.0, 0.1, 0.03, 1600.0, 100.0, 0.7)
			_tone(buf, 0.0, 320.0, 0.03, 0.3, -80.0)
		"step":
			buf = _buf(0.09)
			_noise(buf, 0.0, 0.09, 0.022, 420.0, 40.0, 0.6)
		"fall":
			buf = _buf(0.7)
			_noise(buf, 0.0, 0.35, 0.12, 320.0, 25.0, 1.0)
			_tone(buf, 0.0, 55.0, 0.15, 0.8, -15.0)
			_noise(buf, 0.16, 0.3, 0.08, 450.0, 30.0, 0.6)
		"ring":
			buf = _buf(0.8)
			_tone(buf, 0.0, 1210.0, 0.35, 0.12, 0.0)
			_tone(buf, 0.0, 1223.0, 0.35, 0.12, 0.0)
			_tone(buf, 0.0, 2430.0, 0.15, 0.05, 0.0)
		"victory":
			buf = _buf(1.3)
			var notes := [523.25, 659.25, 783.99, 1046.5]
			for i in notes.size():
				_note(buf, i * 0.11, notes[i], 0.5 if i == notes.size() - 1 else 0.22, 0.3)
		"defeat":
			buf = _buf(1.5)
			var notes := [392.0, 349.23, 311.13, 261.63]
			for i in notes.size():
				_note(buf, i * 0.17, notes[i], 0.55 if i == notes.size() - 1 else 0.25, 0.3)
		"draw":
			buf = _buf(1.0)
			_note(buf, 0.0, 440.0, 0.25, 0.3)
			_note(buf, 0.2, 440.0, 0.4, 0.3)
		"click":
			buf = _buf(0.05)
			_tone(buf, 0.0, 1150.0, 0.012, 0.35, 0.0)
		"coin":
			buf = _buf(0.35)
			_tone(buf, 0.0, 1318.5, 0.08, 0.3, 0.0)
			_tone(buf, 0.06, 1975.5, 0.14, 0.3, 0.0)
		"error":
			buf = _buf(0.22)
			_tone(buf, 0.0, 140.0, 0.09, 0.4, 0.0)
			_tone(buf, 0.0, 420.0, 0.06, 0.13, 0.0)
		"reroll":
			buf = _buf(0.3)
			for i in 4:
				_noise(buf, i * 0.055, 0.05, 0.012, 5000.0, 1500.0, 0.4)
		_:
			push_warning("Unknown sound: " + name)
			return null
	return _to_stream(buf)


func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## A decaying sine; sweep: Hz per second the pitch slides by.
func _tone(buf: PackedFloat32Array, start: float, freq: float, tau: float, gain: float, sweep: float) -> void:
	var i0 := int(start * RATE)
	var n := mini(buf.size() - i0, int(tau * 7.0 * RATE))
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * maxf(20.0, freq + sweep * t) / RATE
		var env := exp(-t / tau) * minf(1.0, i / 40.0)
		buf[i0 + i] += sin(phase) * env * gain


## A plucked or struck note: a few harmonics.
func _note(buf: PackedFloat32Array, start: float, freq: float, tau: float, gain: float) -> void:
	_tone(buf, start, freq, tau, gain, 0.0)
	_tone(buf, start, freq * 2.0, tau * 0.6, gain * 0.35, 0.0)
	_tone(buf, start, freq * 3.0, tau * 0.35, gain * 0.15, 0.0)


## Filtered noise with a sharp attack and exponential decay.
func _noise(buf: PackedFloat32Array, start: float, dur: float, tau: float, lp: float, hp: float, gain: float) -> void:
	var i0 := int(start * RATE)
	var n := mini(buf.size() - i0, int(dur * RATE))
	var a_lp := 1.0 - exp(-TAU * lp / RATE)
	var a_hp := 1.0 - exp(-TAU * hp / RATE)
	var low := 0.0
	var base := 0.0
	for i in n:
		var t := float(i) / RATE
		low += a_lp * (_rng.randf_range(-1.0, 1.0) - low)
		base += a_hp * (low - base)
		buf[i0 + i] += (low - base) * exp(-t / tau) * gain * 1.8


## Band-passed noise that swells and fades: air moving.
func _whoosh(buf: PackedFloat32Array, start: float, dur: float, hp: float, lp: float, gain: float) -> void:
	var i0 := int(start * RATE)
	var n := mini(buf.size() - i0, int(dur * RATE))
	var low := 0.0
	var base := 0.0
	for i in n:
		var f := float(i) / n
		# The band slides up then down, like a blade passing.
		var lp_now := lerpf(lp * 0.5, lp, sin(PI * f))
		var a_lp := 1.0 - exp(-TAU * lp_now / RATE)
		var a_hp := 1.0 - exp(-TAU * hp / RATE)
		low += a_lp * (_rng.randf_range(-1.0, 1.0) - low)
		base += a_hp * (low - base)
		buf[i0 + i] += (low - base) * pow(sin(PI * f), 2.0) * gain * 2.2


func _to_stream(buf: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.0
	for v in buf:
		peak = maxf(peak, absf(v))
	var scale := 0.9 / peak if peak > 0.9 else 1.0
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i] * scale, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
