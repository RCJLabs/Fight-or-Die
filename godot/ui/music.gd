class_name Music
extends Node
## Background music: one mood per screen (Main.show_screen calls set_mood),
## crossfaded, looped. The fight mood rotates through its tracks, a new one
## each fight.
##
## The tracks come from res://audio/music/ (licensed, not in git; see
## tools/import_audio.gd). Without them, or with music switched off
## (Sfx.music_on), this stays silent. Like Sfx, presentation only.

const DIR := "res://audio/music/"
const VOLUME_DB := -14.0
const SILENT_DB := -50.0
const FADE_SEC := 1.2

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
var _pending := ""  ## a track loading in the background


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
		_pending = ""
		_fade_out(_cur)
		return
	# Music switched back on while this mood's track still plays: keep it.
	if force and _players[_cur].playing and _fades[_cur] == null:
		return
	var i: int = _turn.get(mood, 0)
	_turn[mood] = (i + 1) % list.size()
	_loop = bool(list[i].get("loop", true))
	_pending = DIR + str(list[i]["file"])
	ResourceLoader.load_threaded_request(_pending)
	set_process(true)


func _process(_delta: float) -> void:
	if _pending == "":
		set_process(false)
		return
	var status := ResourceLoader.load_threaded_get_status(_pending)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var path := _pending
	_pending = ""
	set_process(false)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return
	var stream := ResourceLoader.load_threaded_get(path) as AudioStream
	if stream != null:
		_crossfade(stream)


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
