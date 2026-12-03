class_name Ambience
extends Node
## Battlefield ambience: a quiet bed of wind, rain, desert wind or crickets
## under the fight, one for each stage setting (FightStage.scene_for). The
## fight screen starts it and every other screen fades it out (Main). It
## follows the sound setting: on with effects, off when muted.
##
## It loops by crossfading two copies, since not every recording is cut to
## loop, and starts each fight at a random point in the recording so fights
## in the same setting don't all open alike.
##
## The recordings come from res://audio/ambience/ (licensed, not in git; see
## tools/import_audio.gd), each with a gain that evens them out. Without
## them it stays silent. Like Sfx and Music, presentation only: its random
## numbers never touch the engine's.

const DIR := "res://audio/ambience/"
## Under the music (Music.VOLUME_DB) and well under the blows.
const VOLUME_DB := -12.0
const SILENT_DB := -60.0
const FADE_SEC := 1.5
## How long the two copies overlap at each loop.
const LOOP_FADE_SEC := 3.0

static var _inst: Ambience = null

var _beds := {}  ## scene -> {file, gain_db}
var _players: Array[AudioStreamPlayer] = []
## Each player's share of the bed's power, 0-1: two copies crossfading sum
## to 1, so the loop never swells or dips.
var _level: Array[float] = [0.0, 0.0]
var _fades: Array = [null, null]
var _cur := 0
## Each player's bed's gain (the manifest's gain_db).
var _gains: Array[float] = [0.0, 0.0]
var _scene := ""
var _gain_db := 0.0
var _pending := ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	var path := DIR + "manifest.json"
	if FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			_beds = d


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


## Plays the bed for a stage setting ("dawn", "rain", "night"...), or fades
## out with "". The same setting again keeps it playing.
static func set_scene(scene: String) -> void:
	if _inst != null:
		_inst._set_scene(scene, false)


## Starts or stops the bed after the sound setting changed.
static func refresh() -> void:
	if _inst != null:
		_inst._set_scene(_inst._scene, true)


## The setting asked for last ("" for none), whether or not it can be heard.
static func current() -> String:
	return _inst._scene if _inst != null else ""


## Whether a bed is playing (or fading in) now.
static func playing() -> bool:
	return _inst != null and (_inst._players[0].playing or _inst._players[1].playing) and _inst._pending == "" \
		and _inst._level[_inst._cur] > 0.0


func _set_scene(scene: String, force: bool) -> void:
	if scene == _scene and not force:
		return
	var same := scene == _scene
	_scene = scene
	if scene == "" or not Sfx.is_on() or not _beds.has(scene):
		_pending = ""
		for i in 2:
			_fade(i, 0.0, FADE_SEC)
		return
	# Sound switched back on while this bed still plays: keep it.
	if same and _players[_cur].playing and _level[_cur] > 0.0:
		return
	_gain_db = float(_beds[scene].get("gain_db", 0.0))
	_pending = DIR + str(_beds[scene]["file"])
	ResourceLoader.load_threaded_request(_pending)
	set_process(true)


func _process(_delta: float) -> void:
	if _pending != "":
		match ResourceLoader.load_threaded_get_status(_pending):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			ResourceLoader.THREAD_LOAD_LOADED:
				var s := ResourceLoader.load_threaded_get(_pending) as AudioStream
				_pending = ""
				if s != null:
					_start(s)
			_:
				_pending = ""
		return
	if not _players[0].playing and not _players[1].playing:
		set_process(false)
		return
	# Near the end of the recording: bring in a fresh copy from the top.
	var p := _players[_cur]
	if p.playing and p.stream != null and _level[_cur] > 0.0:
		var left := p.stream.get_length() - p.get_playback_position()
		if left <= LOOP_FADE_SEC:
			var nxt := 1 - _cur
			_stop_fade(nxt)
			_players[nxt].stream = p.stream
			_gains[nxt] = _gains[_cur]
			_level[nxt] = 0.0
			_players[nxt].play(0.0)
			_fade(nxt, 1.0, maxf(left, 0.1))
			_fade(_cur, 0.0, maxf(left, 0.1))
			_cur = nxt


## Starts a new bed somewhere in its first part, crossfading from the old.
func _start(stream: AudioStream) -> void:
	var old := _cur
	_cur = 1 - _cur
	var p := _players[_cur]
	_stop_fade(_cur)
	p.stream = stream
	_gains[_cur] = _gain_db
	var room := stream.get_length() - 4.0 * LOOP_FADE_SEC
	p.play(_rng.randf_range(0.0, room) if room > 0.0 else 0.0)
	_level[_cur] = 0.0
	_apply(_cur)
	_fade(_cur, 1.0, FADE_SEC)
	_fade(old, 0.0, FADE_SEC)
	set_process(true)


## Fades player i to a share of the bed's power, stopping it at 0.
func _fade(i: int, to: float, sec: float) -> void:
	_stop_fade(i)
	var p := _players[i]
	if not p.playing:
		_level[i] = 0.0
		return
	var t := create_tween()
	t.tween_method(_set_level.bind(i), _level[i], to, sec)
	if to <= 0.0:
		t.tween_callback(p.stop)
	_fades[i] = t


func _set_level(v: float, i: int) -> void:
	_level[i] = v
	_apply(i)


func _apply(i: int) -> void:
	var db := VOLUME_DB + _gains[i] + 10.0 * log(maxf(_level[i], 0.000001)) / log(10.0)
	_players[i].volume_db = maxf(SILENT_DB, db)


func _stop_fade(i: int) -> void:
	var t = _fades[i]
	_fades[i] = null
	if t != null and t.is_valid():
		t.kill()
