extends Screen
## The lobby plays on (PlayOn, Main.play_on): your run is over, and the
## rivals fight on round by round until one is crowned or none is left.
## Each round's results wait until you watch its fights or show them; the
## table shows the lobby as it stood before them until then.
## Keys: Enter or N plays the next round, R shows results, Esc goes back.

var _busy := false
var _target := 0


func build() -> void:
	if main.lobby_live:
		_build_live()
		return
	var po: Dictionary = main.play_on
	if main.run == null or po.is_empty():
		main.home.call_deferred()
		return
	var st: Dictionary = po["state"]
	var compact: bool = main.compact
	var outer := Ui.vbox(Ui.margin(self, main.pad() if compact else 24), 8 if compact else 12)

	var head := Ui.hbox(outer, 12)
	Ui.label(head, "The lobby plays on", "H1" if not compact else "H2", false)
	var sub := Ui.label(head, "Round %d" % int(st["round"]) if int(st["round"]) > 0 else "", "Muted", false)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(head)
	_calls_line(head, po.get("tally", {}))

	# Catching up to the round your run ended in, a round a frame.
	if not main.play_on_caught_up() or _busy:
		var msg := "Catching up on the lobby… round %d of %d" % [int(st["round"]), maxi(_target, int(main.run["history"].back()["round"]))]
		var box := Ui.card(outer, "Card", 6)
		Ui.label(box, msg, "H3")
		Ui.label(box, "Your rivals' fights while you were in the run.", "SmallMuted")
		if not _busy:
			_busy = true
			_target = int(main.run["history"].back()["round"])
			_run_until.call_deferred(_target, true)
		return

	var done := PlayOn.is_done(st)
	var revealed: bool = po["revealed"]
	var seats: Dictionary = st["seats"] if revealed or po["before"] == null else po["before"]

	if done and revealed:
		_finale(outer, st, compact)

	var body := Ui.hbox(outer, 12 if compact else 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := Ui.scroll(Ui.expand(Ui.vbox(body, 0)), 6)
	var right := Ui.scroll(Ui.expand(Ui.vbox(body, 0), 1.25), 6)
	_table(left, st, seats, compact)
	_round(right, st, compact)

	var actions := Ui.hbox(outer, 10)
	if not done:
		var next := Ui.button(actions, "Next round  →", _next, "PrimaryButton")
		next.custom_minimum_size.x = 200
		next.tooltip_text = "Enter"
		if not revealed:
			Ui.button(actions, "Show results", _reveal, "GhostButton").tooltip_text = "R"
		Ui.button(actions, "Skip to the end", _skip, "GhostButton").tooltip_text = "Play every round left and show the final table"
	elif not revealed:
		Ui.button(actions, "Show results", _reveal, "PrimaryButton").tooltip_text = "R"
	Ui.spacer(actions)
	Ui.button(actions, "Back to your run", func(): main.show_screen("end"), "GhostButton")
	Ui.button(actions, "Draft a new run  →", func(): main.start_draft(), "GhostButton" if not done else "PrimaryButton")


## Who won the lobby, and where you finished.
func _finale(outer: VBoxContainer, st: Dictionary, compact: bool) -> void:
	var places := PlayOn.places(st)
	var top: String = places[0]
	var s: Dictionary = st["seats"][top]
	var banner := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("gold"), 12, 1, 14, 10)
	sb.border_width_left = 6
	banner.add_theme_stylebox_override("panel", sb)
	outer.add_child(banner)
	var row := Ui.hbox(banner, 14)
	row.add_child(Ui.token(s["warriorId"], 40 if compact else 52))
	var v := Ui.expand(Ui.vbox(row, 2))
	var who: String = "You" if top == Lobby.PLAYER else main.seat_fighter(top)
	var line: String
	if s["crowned"]:
		line = "%s %s crowned." % [who, "were" if top == Lobby.PLAYER else "is"]
	else:
		line = "%s %s the lobby, with %d wins." % [who, "won" if top == Lobby.PLAYER else "wins", int(s["wins"])]
	var t := Ui.label(v, line, "H2" if not compact else "H3", false)
	t.add_theme_color_override("font_color", Ui.c("gold"))
	var place := places.find(Lobby.PLAYER) + 1
	Ui.label(v, "You finished %s of %d." % [_ordinal(place), places.size()], "Small")


static func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suffix]


## The standings: place, fighter, record, lives, and how they stand.
func _table(col: VBoxContainer, st: Dictionary, seats: Dictionary, compact: bool) -> void:
	var card := Ui.card(col, "Card", 6)
	Ui.label(card, "Standings", "H3")
	var places := PlayOn.places({"order": st["order"], "seats": seats})
	var wins_to_finish := int(Run.RULES["winsToFinish"])
	for i in places.size():
		var seat: String = places[i]
		var s: Dictionary = seats[seat]
		var row := Ui.hbox(card, 8)
		var mine := seat == Lobby.PLAYER
		var out: bool = s["status"] == "out"
		if out:
			row.modulate.a = 0.55
		Ui.label(row, str(i + 1), "H3", false).custom_minimum_size.x = 18
		row.add_child(Ui.token(s["warriorId"], 26 if compact else 30))
		var names := Ui.expand(Ui.vbox(row, 0))
		var n := Ui.label(names, main.seat_label(seat), "Small", false)
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		if mine:
			n.add_theme_color_override("font_color", Ui.c("accent"))
		var wname: String = GameData.warrior(s["warriorId"])["name"]
		Ui.label(names, wname + ("  · nemesis" if s.get("nemesis", false) else ""), "SmallMuted", false)
		var rec := Ui.label(row, "%d–%d%s" % [int(s["wins"]), int(s["losses"]), ("–%d" % int(s["draws"])) if int(s["draws"]) > 0 else ""], "Small", false)
		rec.custom_minimum_size.x = 44
		rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var state := ""
		var color := Ui.c("muted")
		if s["crowned"]:
			state = "Crowned"
			color = Ui.c("gold")
		elif s["status"] == "done":
			state = "Lost the final"
		elif out:
			state = "Out, round %d" % int(s["until"])
			color = Ui.c("loss")
		elif int(s["wins"]) >= wins_to_finish:
			state = "Final next"
			color = Ui.c("gold")
		else:
			state = "♥".repeat(maxi(0, int(s["lives"])))
			color = Ui.c("loss")
		var sl := Ui.label(row, state, "Small", false)
		sl.add_theme_color_override("font_color", color)
		sl.custom_minimum_size.x = 96 if not compact else 80
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## The round shown: its fights, each to watch, results hidden until shown.
func _round(col: VBoxContainer, st: Dictionary, compact: bool) -> void:
	var po: Dictionary = main.play_on
	var rounds: Array = st["rounds"]
	if rounds.is_empty():
		return
	var view := clampi(int(po.get("view", rounds.size())), 1, rounds.size())
	var rec: Dictionary = rounds[view - 1]
	var latest := view == rounds.size()
	var hidden: bool = latest and not po["revealed"]
	var card := Ui.card(col, "Card", 6)
	var nav := Ui.hbox(card, 8)
	var prev := Ui.button(nav, "◀", func(): _view(view - 1), "SmallButton")
	prev.disabled = view <= 1
	prev.tooltip_text = "The round before"
	var your_end := int(main.run["history"].back()["round"])
	var title := "Round %d" % int(rec["round"])
	if int(rec["round"]) <= your_end:
		title += " · while you were in it"
	Ui.label(nav, title, "H3", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(nav)
	var nxt := Ui.button(nav, "▶", func(): _view(view + 1), "SmallButton")
	nxt.disabled = latest
	nxt.tooltip_text = "The round after"
	if rec["loot"]:
		Ui.label(card, "A champions' round: every seat meets a champion, off stage. The table doesn't change.", "SmallMuted").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var watched: Dictionary = po.get("watched", {})
	for i in rec["fights"].size():
		var f: Dictionary = rec["fights"][i]
		var row := Ui.hbox(card, 8)
		var a_seat: String = f["a"]
		row.add_child(Ui.token(st["seats"][a_seat]["warriorId"], 24))
		var names := Ui.expand(Ui.vbox(row, 0))
		var b_name := _b_name(f, st, int(rec["round"]))
		var b_short := b_name.trim_suffix(", for the crown")
		var t := Ui.label(names, "%s  vs  %s" % [main.seat_fighter(a_seat), b_name], "Small", false)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		var show: bool = not hidden or a_seat == Lobby.PLAYER or watched.has(i)
		var res := ""
		var color := Ui.c("muted")
		if show:
			var how: String = Report.METHOD_WORDS.get(str(f.get("method", "")), "")
			match str(f["outcome"]):
				"win":
					res = "%s won" % ("You" if a_seat == Lobby.PLAYER else main.seat_fighter(a_seat))
				"loss":
					res = "%s won" % b_short
				_:
					res = "A draw"
			if how != "" and f["outcome"] != "draw":
				res += " (%s)" % how
			color = Ui.c("win") if f["outcome"] == "win" else (Ui.c("loss") if f["outcome"] == "loss" else Ui.c("draw"))
		var key := "%d:%d" % [int(rec["round"]), i]
		var rl := Ui.label(names, res, "SmallMuted", false)
		rl.add_theme_color_override("font_color", color)
		if show:
			_verdict(names, po.get("scored", {}).get(key))
		else:
			rl.visible = false
			var rnd := int(rec["round"])
			_call_box(names, po.get("calls", {}).get(key), main.seat_fighter(a_seat), b_short, Calls.hows(main.run.get("mutator")),
				func(w: String, how: String): main.call_play_on(rnd, i, w, how); rebuild())
		var b_warrior = _b_warrior(f, st, int(rec["round"]))
		if b_warrior != null:
			row.add_child(Ui.token(b_warrior, 24))
		var can_watch: bool = f.get("fight") != null or (a_seat == Lobby.PLAYER and _your_code(int(rec["round"])) != "")
		if can_watch:
			var round := int(rec["round"])
			var w := Ui.button(row, "▶ Watch", func(): _watch(round, i, f), "SmallButton")
			w.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _history(round: int) -> Variant:
	for h in main.run["history"]:
		if int(h["round"]) == round:
			return h
	return null


func _b_name(f: Dictionary, st: Dictionary, round: int) -> String:
	if f["a"] == Lobby.PLAYER:
		var h = _history(round)
		if h != null:
			var w: String = GameData.warrior(h["opponent"])["name"] if GameData.warriors().has(h.get("opponent")) else "?"
			if h.get("champion") != null and GameData.champions().has(h["champion"]):
				return GameData.champions()[h["champion"]]["name"]
			if h.get("ghost") != null:
				return "%s’s %s" % [h["ghost"], w]
			if f.get("b") != null and st["seats"].has(str(f["b"])):
				return main.seat_fighter(f["b"])
			return "the %s" % w
	match str(f["b"]):
		"champion":
			return GameData.champions()[Run.champions_for_run(main.run)["final"]]["name"] + ", for the crown"
		"field":
			return "a wandering %s" % GameData.warrior(f["bWarrior"])["name"]
	if st["seats"].has(str(f["b"])):
		return main.seat_fighter(f["b"])
	return "?"


func _b_warrior(f: Dictionary, st: Dictionary, round: int) -> Variant:
	if f.get("fight") is Dictionary:
		return f["fight"]["b"]["warriorId"]
	if f["a"] == Lobby.PLAYER:
		var h = _history(round)
		return h.get("opponent") if h != null and GameData.warriors().has(h.get("opponent")) else null
	if st["seats"].has(str(f["b"])):
		return st["seats"][f["b"]]["warriorId"]
	return null


func _your_code(round: int) -> String:
	for h in main.run["history"]:
		if int(h["round"]) == round:
			return str(h.get("code", ""))
	return ""


func _watch(round: int, i: int, f: Dictionary) -> void:
	var po: Dictionary = main.play_on
	if round == int(po["state"]["round"]):
		po["watched"][i] = true
		main.score_play_on_round(i)
		# Every fight of the round watched: its results are known.
		var rec: Dictionary = po["state"]["rounds"].back()
		var all := true
		for k in rec["fights"].size():
			if rec["fights"][k]["a"] != Lobby.PLAYER and not po["watched"].has(k):
				all = false
		if all:
			po["revealed"] = true
	main.watch_lobby_fight(round, f)


func _view(v: int) -> void:
	main.play_on["view"] = v
	rebuild()


func _next() -> void:
	if _busy or PlayOn.is_done(main.play_on["state"]):
		return
	main.play_on_next()
	Sfx.play("coin", -8.0, 0.0)
	rebuild()


func _reveal() -> void:
	main.play_on_reveal()
	rebuild()


func _skip() -> void:
	if _busy:
		return
	_busy = true
	_target = PlayOn.MAX_ROUNDS
	rebuild()
	_run_until(PlayOn.MAX_ROUNDS, false)


## Plays rounds a frame at a time up to `last` (or the end), then shows
## them: the work spread out so the screen keeps moving.
func _run_until(last: int, catching: bool) -> void:
	if not is_inside_tree() or not is_instance_valid(main) or main.play_on.is_empty():
		_busy = false
		return
	var st: Dictionary = main.play_on["state"]
	var tree := get_tree()
	while int(st["round"]) < last and not PlayOn.is_done(st):
		await tree.process_frame
		if not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(main) or not (main.play_on.get("state") is Dictionary) or not is_same(main.play_on["state"], st):
			_busy = false
			return
		main.play_on_next(true)
		if catching and int(st["round"]) % 2 == 0:
			rebuild()
	main.play_on_reveal()
	main.play_on["view"] = int(st["round"])
	_busy = false
	rebuild()


# ── A live lobby, watched after your run (Main.open_live_watch) ───────────

var _live_view_round := 0


func _build_live() -> void:
	if main.run == null:
		main.home.call_deferred()
		return
	var compact: bool = main.compact
	var v = main.live_watch_view
	var outer := Ui.vbox(Ui.margin(self, main.pad() if compact else 24), 8 if compact else 12)
	var head := Ui.hbox(outer, 12)
	Ui.label(head, "Your lobby plays on", "H1" if not compact else "H2", false)
	if v is Dictionary:
		var done: bool = str(v.get("status")) == "done"
		var sub := Ui.label(head, "Finished" if done else "Round %d · %ds left" % [int(v.get("round", 0)), int(float(v.get("left", 0)) / 1000.0)], "Muted", false)
		sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(head)
	_calls_line(head, {})
	if not (v is Dictionary):
		var box := Ui.card(outer, "Card", 6)
		Ui.label(box, main.live_watch_error if main.live_watch_error != "" else "Looking for your lobby…", "H3")
	else:
		if main.live_watch_error != "":
			Ui.label(outer, main.live_watch_error, "SmallMuted")
		if str(v.get("status")) == "done":
			_live_finale(outer, v, compact)
		var body := Ui.hbox(outer, 12 if compact else 16)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_live_table(Ui.scroll(Ui.expand(Ui.vbox(body, 0)), 6), v, compact)
		_live_round(Ui.scroll(Ui.expand(Ui.vbox(body, 0), 1.25), 6), v, compact)
	var actions := Ui.hbox(outer, 10)
	Ui.spacer(actions)
	Ui.button(actions, "Back to your run", func(): main.show_screen("end"), "GhostButton")
	Ui.button(actions, "Draft a new run  →", func(): main.start_draft(), "PrimaryButton")


## The players in the table: best record first, bots after them.
static func live_order(seats: Array) -> Array:
	var rows := seats.filter(func(s): return s.get("name") != null)
	rows.sort_custom(func(x, y):
		if int(x["wins"]) != int(y["wins"]):
			return int(x["wins"]) > int(y["wins"])
		return int(x["losses"]) < int(y["losses"]))
	return rows + seats.filter(func(s): return s.get("name") == null)


func _live_finale(outer: VBoxContainer, v: Dictionary, compact: bool) -> void:
	var rows := live_order(v["seats"])
	if rows.is_empty() or rows[0].get("name") == null:
		return
	var top: Dictionary = rows[0]
	var banner := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("gold"), 12, 1, 14, 10)
	sb.border_width_left = 6
	banner.add_theme_stylebox_override("panel", sb)
	outer.add_child(banner)
	var row := Ui.hbox(banner, 14)
	if top.get("warriorId") != null:
		row.add_child(Ui.token(top["warriorId"], 40 if compact else 52))
	var col := Ui.expand(Ui.vbox(row, 2))
	var who: String = "You" if top["you"] else str(top["name"])
	var t := Ui.label(col, "%s finished on top, with %d wins." % [who, int(top["wins"])], "H2" if not compact else "H3", false)
	t.add_theme_color_override("font_color", Ui.c("gold"))
	var players := rows.filter(func(s): return s.get("name") != null)
	for i in players.size():
		if players[i]["you"]:
			Ui.label(col, "You finished %s of %d players." % [_ordinal(i + 1), players.size()], "Small")


func _live_table(col: VBoxContainer, v: Dictionary, compact: bool) -> void:
	var card := Ui.card(col, "Card", 6)
	Ui.label(card, "Standings", "H3")
	var rows := live_order(v["seats"])
	var place := 0
	for s in rows:
		var row := Ui.hbox(card, 8)
		var bot: bool = s.get("name") == null
		if not bot:
			place += 1
		var gone: bool = str(s["state"]) in ["out", "left", "dropped"]
		if gone or bot:
			row.modulate.a = 0.55
		Ui.label(row, "" if bot else str(place), "H3", false).custom_minimum_size.x = 18
		if s.get("warriorId") != null:
			row.add_child(Ui.token(s["warriorId"], 26 if compact else 30))
		var names := Ui.expand(Ui.vbox(row, 0))
		var n := Ui.label(names, "You" if s["you"] else ("Bot" if bot else str(s["name"])), "Small", false)
		if s["you"]:
			n.add_theme_color_override("font_color", Ui.c("accent"))
		if s.get("warriorId") != null:
			Ui.label(names, GameData.warrior(s["warriorId"])["name"], "SmallMuted", false)
		var rec := Ui.label(row, "" if bot else "%d–%d" % [int(s["wins"]), int(s["losses"])], "Small", false)
		rec.custom_minimum_size.x = 44
		rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var state: String = {"out": "Out", "left": "Left", "dropped": "Dropped out", "ready": "Ready", "playing": "Shopping", "bot": "Rival bot"}.get(str(s["state"]), str(s["state"]))
		var sl := Ui.label(row, state, "Small", false)
		sl.add_theme_color_override("font_color", Ui.c("loss") if str(s["state"]) == "out" else Ui.c("muted"))
		sl.custom_minimum_size.x = 90
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _live_round(col: VBoxContainer, v: Dictionary, compact: bool) -> void:
	var fights: Array = v.get("fights", [])
	var last := 0
	for f in fights:
		last = maxi(last, int(f["round"]))
	var card := Ui.card(col, "Card", 6)
	if last == 0:
		Ui.label(card, "No fights checked yet. They show here as the players finish them.", "SmallMuted").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var view := _live_view_round if _live_view_round > 0 else last
	view = clampi(view, 1, last)
	var nav := Ui.hbox(card, 8)
	var prev := Ui.button(nav, "◀", func(): _live_view(view - 1), "SmallButton")
	prev.disabled = view <= 1
	Ui.label(nav, "Round %d" % view, "H3", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(nav)
	var nxt := Ui.button(nav, "▶", func(): _live_view(view + 1 if view + 1 < last else 0), "SmallButton")
	nxt.disabled = view >= last
	var any := false
	var hidden_any := false
	for f in fights:
		if int(f["round"]) != view:
			continue
		any = true
		var row := Ui.hbox(card, 8)
		var names := Ui.expand(Ui.vbox(row, 0))
		var t := Ui.label(names, "%s  vs  %s" % [f["names"]["a"], f["names"]["b"]], "Small", false)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		var key := Main.live_key(f)
		var round := int(f["round"])
		if main.live_round_shown(round) or main.live_watch_seen.has(key):
			var how: String = Report.METHOD_WORDS.get(str(f.get("method", "")), "")
			var res: String = "A draw" if f["outcome"] == "draw" else "%s won" % f["names"]["a" if f["outcome"] == "win" else "b"]
			if how != "" and f["outcome"] != "draw":
				res += " (%s)" % how
			var rl := Ui.label(names, res, "SmallMuted", false)
			rl.add_theme_color_override("font_color", Ui.c("gold") if f["outcome"] != "draw" else Ui.c("draw"))
			_verdict(names, main.live_watch_scored.get(key))
		else:
			hidden_any = true
			_call_box(names, main.live_watch_calls.get(key), str(f["names"]["a"]), str(f["names"]["b"]), Calls.hows(null),
				func(w: String, how: String): main.call_live(f, w, how); rebuild())
		var w := Ui.button(row, "▶ Watch", func(): main.watch_live_fight(round, f), "SmallButton")
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not any:
		Ui.label(card, "No fights checked in this round.", "SmallMuted")
	if hidden_any:
		var show := Ui.button(card, "Show results", func(): main.live_reveal(view); rebuild(), "GhostButton")
		show.tooltip_text = "Your calls on this round are scored when its results show"


# ── Pick the winner (Calls) ────────────────────────────────────────────────

## Your calls so far, and this lobby's: at the top right.
func _calls_line(head: HBoxContainer, tally: Dictionary) -> void:
	var text := Calls.summary(main.stats)
	if int(tally.get("made", 0)) > 0:
		text = "This lobby: %d of %d right" % [int(tally["right"]), int(tally["made"])] + ("  ·  all time: " + text if text != "" else "")
	if text == "":
		text = "Call the winners before you see them."
	var l := Ui.label(head, text, "SmallMuted", false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.tooltip_text = "Pick the winner: call a hidden fight's winner, and how if you like. Scored when its result shows."


## The call on a fight whose result is still hidden: who wins, then how.
## on_pick(w, how) records it.
func _call_box(box: VBoxContainer, call, a_name: String, b_name: String, hows: Array, on_pick: Callable) -> void:
	var line := Ui.hbox(box, 6)
	var q := Ui.label(line, "Who wins?" if call == null else "Your call:", "SmallMuted", false)
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for side in [["a", a_name], ["b", b_name]]:
		var picked: bool = call != null and call["w"] == side[0]
		var keep_how: String = str(call.get("how", "")) if call != null else ""
		var b := Ui.button(line, ("✓ " if picked else "") + side[1], func(): on_pick.call(side[0], keep_how), "SmallButton")
		b.tooltip_text = "Call %s to win" % side[1]
		if picked:
			b.add_theme_color_override("font_color", Ui.c("accent"))
	if call == null:
		return
	var hl := Ui.hbox(box, 6)
	Ui.label(hl, "How?", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for m in hows:
		var chosen: bool = str(call.get("how", "")) == m
		var w: String = call["w"]
		var hb := Ui.button(hl, ("✓ " if chosen else "") + Calls.HOW_LABELS.get(m, m), func(): on_pick.call(w, "" if chosen else m), "SmallButton")
		hb.tooltip_text = "Optional: call how it ends too"
		if chosen:
			hb.add_theme_color_override("font_color", Ui.c("accent"))


## How a scored call went, under the result.
func _verdict(box: VBoxContainer, v) -> void:
	if not (v is Dictionary):
		return
	var text := "Your call: right" if v["right"] else "Your call: wrong"
	if v["how"]:
		text += ", and how"
	var l := Ui.label(box, ("✓ " if v["right"] else "✗ ") + text, "SmallMuted", false)
	l.add_theme_color_override("font_color", Ui.c("win") if v["right"] else Ui.c("loss"))


func _live_view(r: int) -> void:
	_live_view_round = r
	rebuild()


func on_key(k: Key) -> bool:
	if main.lobby_live:
		return false
	if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_N:
		_next()
		return true
	if k == KEY_R:
		_reveal()
		return true
	return false
