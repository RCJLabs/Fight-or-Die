class_name Music
extends Node
## Background music: one mood per screen (Main.show_screen calls set_mood),
## crossfaded, looped. The fight mood rotates through its tracks, a new one
## each fight.
##
## A layered track (manifest "layers") plays its calmer versions in sync with
## the main one, and set_intensity crossfades between them: 0 the calmest,
## 2 the full track. The fight screen raises it as the fight heats up.
##
## The tracks come from res://audio/music/ (licensed, not in git; see
## tools/import_audio.gd). Without them, or with music switched off
## (Sfx.music_on), this stays silent. Like Sfx, presentation only.

const DIR := "res://audio/music/"
const VOLUME_DB := -14.0
const SILENT_DB := -50.0
const FADE_SEC := 1.2
## How long a change of intensity takes.
const LAYER_FADE_SEC := 2.5

static var _inst: Music = null

var _tracks := {}  ## mood -> [{file, loop}]
var _turn := {}  ## mood -> index of the next track to play
var _players: Array[AudioStreamPlayer] = []
## Each player's running fade: a new fade replaces it, so a fade-out still
## running can't stop a player that has since started the next track.
var _fades: Array = [null, null]
var _cur := 0
var _mood := ""
var _loop := true
var _pending: Array = []  ## paths loading in the background: main, then layers
var _level := 0  ## intensity, 0-2
var _layered: AudioStreamSynchronized = null  ## the playing layered track
var _layer_db: Array = [0.0, SILENT_DB, SILENT_DB]
var _layer_fade: Tween = null


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT_DB
		add_child(p)
		p.finished.connect(_on_finished.bind(i))
		_players.append(p)
	var path := DIR + "manifest.json"
	if FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			_tracks = d
	set_process(false)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


## Switches to a mood ("menu", "draft", "shop", "fight", "win", "lose").
## The same mood again keeps the track playing.
static func set_mood(mood: String) -> void:
	if _inst != null:
		_inst._set_mood(mood, false)


## Starts or stops the music after the music setting changed.
static func refresh() -> void:
	if _inst != null:
		_inst._set_mood(_inst._mood, true)


func _set_mood(mood: String, force: bool) -> void:
	if mood == _mood and not force:
		return
	_mood = mood
	var list: Array = _tracks.get(mood, [])
	if not Sfx.music_on() or list.is_empty():
		_pending = []
		_fade_out(_cur)
		return
	# Music switched back on while this mood's track still plays: keep it.
	if force and _players[_cur].playing and _fades[_cur] == null:
		return
	var i: int = _turn.get(mood, 0)
	_turn[mood] = (i + 1) % list.size()
	_loop = bool(list[i].get("loop", true))
	_pending = [DIR + str(list[i]["file"])]
	for f in list[i].get("layers", []):
		_pending.append(DIR + str(f))
	for p in _pending:
		ResourceLoader.load_threaded_request(p)
	set_process(true)


## Sets how intense the music is, 0 (calmest) to 2 (the full track), for
## layered tracks; others ignore it. Starts calm on each new track.
static func set_intensity(level: int) -> void:
	if _inst != null:
		_inst._set_level(clampi(level, 0, 2))


func _set_level(level: int) -> void:
	if level == _level:
		return
	_level = level
	if _layered != null:
		_fade_layers(LAYER_FADE_SEC)


func _process(_delta: float) -> void:
	if _pending.is_empty():
		set_process(false)
		return
	for p in _pending:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	var paths := _pending
	_pending = []
	set_process(false)
	var streams: Array = []
	for p in paths:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_LOADED:
			return
		streams.append(ResourceLoader.load_threaded_get(p) as AudioStream)
	if streams.has(null):
		return
	if streams.size() == 3:
		# Calmest first: Intensity 1, Intensity 2, then the main version.
		var sync := AudioStreamSynchronized.new()
		sync.stream_count = 3
		for i in 3:
			sync.set_sync_stream(i, streams[[1, 2, 0][i]])
		_layered = sync
		_fade_layers(0.0)
		_crossfade(sync)
	else:
		_layered = null
		_crossfade(streams[0])


## Brings the current intensity's version up and the others down.
func _fade_layers(sec: float) -> void:
	if _layer_fade != null and _layer_fade.is_valid():
		_layer_fade.kill()
	var sync := _layered
	var target: Array = []
	for i in 3:
		target.append(0.0 if i == _level else SILENT_DB)
	if sec <= 0.0:
		for i in 3:
			_layer_db[i] = target[i]
			sync.set_sync_stream_volume(i, target[i])
		return
	_layer_fade = create_tween()
	_layer_fade.tween_method(_layer_step.bind(_layer_db.duplicate(), target, sync), 0.0, 1.0, sec)


## One step of a change of intensity, k from 0 to 1. Works in amplitude: the
## incoming version is up by k = 0.6 and the outgoing one only starts down
## at k = 0.3, so the music never dips in between.
func _layer_step(k: float, from: Array, target: Array, sync: AudioStreamSynchronized) -> void:
	for i in 3:
		var rising: bool = target[i] > from[i]
		var t := minf(1.0, k / 0.6) if rising else clampf((k - 0.3) / 0.7, 0.0, 1.0)
		var amp := lerpf(db_to_linear(from[i]), db_to_linear(target[i]), t)
		_layer_db[i] = maxf(SILENT_DB, linear_to_db(maxf(amp, 0.00001)))
		sync.set_sync_stream_volume(i, _layer_db[i])


func _crossfade(stream: AudioStream) -> void:
	var old := _cur
	_cur = 1 - _cur
	var now := _players[_cur]
	_stop_fade(_cur)
	now.stream = stream
	now.volume_db = SILENT_DB
	now.play()
	var t := create_tween()
	t.tween_property(now, "volume_db", VOLUME_DB, FADE_SEC)
	t.tween_callback(_stop_fade.bind(_cur))
	_fades[_cur] = t
	_fade_out(old)


func _fade_out(i: int) -> void:
	_stop_fade(i)
	var p := _players[i]
	if not p.playing:
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", SILENT_DB, FADE_SEC)
	t.tween_callback(p.stop)
	t.tween_callback(_stop_fade.bind(i))
	_fades[i] = t


## Ends player i's running fade, if any (it's left at its current volume).
func _stop_fade(i: int) -> void:
	var t = _fades[i]
	_fades[i] = null
	if t != null and t.is_valid():
		t.kill()


func _on_finished(i: int) -> void:
	# Loop the current track; stings (win, lose) play once.
	if i == _cur and _loop and Sfx.music_on():
		_players[i].play()
