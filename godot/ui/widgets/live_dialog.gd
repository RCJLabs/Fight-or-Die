class_name LiveDialog
extends AcceptDialog
## The live lobby's waiting room (Main's live lobbies): quick match, a new
## lobby or a code to join, then the seats filling up until the host starts
## the draft. It lives on Main and follows Main.live_changed, closing itself
## once the draft begins (the draft screen takes over).

var main: Main
var _box: VBoxContainer
var _code: LineEdit
var _status: Label
var _busy := false
## Teams of two (a Duo lobby) for quick match and a new lobby.
var _duo := false
## A Duo lobby's meetings played as relays (Duo.lobby_relay).
var _relay := false


static func open(m: Main) -> LiveDialog:
	var d := LiveDialog.new()
	d.main = m
	m.add_child(d)
	d.popup_centered()
	return d


func _ready() -> void:
	title = "Live lobby"
	ok_button_text = "Close"
	min_size = Vector2i(380 if main.compact else 480, 0)
	_box = Ui.dialog_body(self)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	main.live_changed.connect(_fill)
	_fill()


func _fill() -> void:
	if not is_instance_valid(_box):
		return
	var live = main.live
	if main.live_code != "" and live is Dictionary and str(live.get("status")) != "open":
		# The draft has begun: the draft screen shows it.
		queue_free()
		return
	var keep := _code.text if is_instance_valid(_code) else ""
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if main.live_code == "" or not (live is Dictionary):
		_outside(keep)
	else:
		_inside(live)
	_status = Ui.label(_box, "", "SmallMuted")
	_status.custom_minimum_size.x = 320
	reset_size.call_deferred()


func _outside(keep: String) -> void:
	var about := "Play a run with up to five other people: draft together, shop on one clock and fight each other. Bots fill the empty seats."
	if _relay:
		about = "Teams of two, as a relay: each round your pair meets another one duel at a time, the winner staying in with its wounds. Each pair chooses who goes first; the pair left standing wins."
	elif _duo:
		about = "Teams of two: eight seats as four pairs. Each round your pair meets another, two duels: 2–0 wins, a split goes on blood left. Sit beside a friend, or play with a bot partner."
	Ui.label(_box, about, "Small")
	var now := "relay" if _relay else ("duo" if _duo else "alone")
	var mode := Ui.segmented(_box, [["Alone", "alone", "Six seats, one each"], ["Teams of two", "duo", "Eight seats as four pairs, two duels a round"],
		["Relay", "relay", "Eight seats as four pairs, a relay a round"]], now, func(v):
			_duo = v != "alone"
			_relay = v == "relay"
			_fill())
	mode.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := Ui.hbox(_box, 8)
	var quick := Ui.button(row, "Quick match", func(): _go(main.live_create.bind(true, _duo, _relay)), "PrimaryButton")
	quick.tooltip_text = "Join whoever is waiting, or wait for someone. It starts 30 seconds after a second player joins."
	quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mine := Ui.button(row, "New lobby", func(): _go(main.live_create.bind(false, _duo, _relay)))
	mine.tooltip_text = "A lobby of your own, with a code to send to friends. You start it."
	mine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(_box, "Or join a friend's lobby with its code:", "SmallMuted")
	var join := Ui.hbox(_box, 8)
	_code = LineEdit.new()
	_code.placeholder_text = "ABCDE"
	_code.text = keep
	_code.max_length = 8
	_code.custom_minimum_size = Vector2(140, 40)
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.text_submitted.connect(func(_t): _go(func(): return await main.live_join(_code.text)))
	join.add_child(_code)
	Ui.button(join, "Join", func(): _go(func(): return await main.live_join(_code.text)))


func _inside(live: Dictionary) -> void:
	var head := Ui.hbox(_box, 8)
	Ui.label(head, "Lobby %s" % live["code"], "H2", false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var copy := Ui.button(head, "Copy code", func():
		DisplayServer.clipboard_set(str(live["code"]))
		_say("Code copied. Friends enter it under Live lobby."), "SmallButton")
	copy.tooltip_text = "Friends join with this code"
	var n := int(live["players"])
	var wait := ""
	if live.get("startsIn") != null:
		wait = "Quick match: the draft starts in %d s." % ceili(float(live["startsIn"]) / 1000.0)
	elif live.get("quick", false):
		wait = "Quick match: waiting for another player."
	elif live.get("host", false):
		wait = "Send the code to friends, then start when everyone's in."
	else:
		wait = "Waiting for the host to start the draft."
	Ui.label(_box, wait, "Small")
	var bots: int = live["seats"].size() - n
	if live.get("duo", false):
		# Four pairs: a seat beside a friend is yours to take.
		var by := {}
		for s in live["seats"]:
			by[s["seat"]] = s
		var i := 0
		for t in live.get("teams", []):
			i += 1
			var pair := Ui.card(_box, "Card", 4)
			Ui.label(pair, "Pair %d" % i, "Tag")
			for seat in t:
				var s: Dictionary = by.get(seat, {})
				var row := Ui.hbox(pair, 8)
				var name = s.get("name")
				var l := Ui.label(row, ("%s (you)" % name if s.get("you", false) else str(name)) if name != null else "Open seat: a bot partner, if nobody sits here",
					"Small" if name != null else "SmallMuted", false)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if name == null:
					Ui.button(row, "Sit here", func(): _go(main.live_sit.bind(seat)), "SmallButton")
	else:
		for s in live["seats"]:
			var row := Ui.hbox(_box, 8)
			var name = s["name"]
			var l := Ui.label(row, ("%s (you)" % name if s["you"] else str(name)) if name != null else "Open seat: a bot, if nobody takes it",
				"Small" if name != null else "SmallMuted", false)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := Ui.hbox(_box, 8)
	if live.get("host", false):
		var start := Ui.button(row, "Start the draft (%d player%s, %d bot%s)" % [n, "" if n == 1 else "s", bots, "" if bots == 1 else "s"],
			func(): _go(main.live_start), "PrimaryButton")
		start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.button(row, "Leave", func():
		main.live_leave()
		_fill())


## Runs a lobby call (a Main coroutine returning "" or an error), then says what went wrong, if anything.
func _go(call: Callable) -> void:
	if _busy:
		return
	_busy = true
	_say("Talking to the server…")
	var e: String = await call.call()
	_busy = false
	if not is_instance_valid(self):
		return
	if e != "":
		_say(e, true)
	else:
		_fill()


func _say(text: String, error := false) -> void:
	if not is_instance_valid(_status):
		return
	_status.text = text
	if error:
		_status.add_theme_color_override("font_color", Ui.c("loss"))
	else:
		_status.remove_theme_color_override("font_color")
