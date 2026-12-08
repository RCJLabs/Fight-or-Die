extends Screen
## Pick the winner, the daily (Main.picks, server/picks.js): five fights
## between real players' builds, the same for everyone today. Call each
## winner, and how if you like, then send your calls: the server fights
## them, scores the calls and ranks the day's callers. Then watch them.
## Keys: Enter sends your calls once all five are made, Esc goes back.


func build() -> void:
	var p: Dictionary = main.picks
	var compact: bool = main.compact
	var outer := Ui.vbox(Ui.margin(self, main.pad() if compact else 24), 8 if compact else 12)

	var head := Ui.hbox(outer, 12)
	Ui.label(head, "Pick the winner", "H1" if not compact else "H2", false)
	var sub := Ui.label(head, Daily.pretty(str(p.get("date", Daily.today()))), "Muted", false)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(head)
	var rec := Calls.summary(main.stats)
	if rec != "" and not compact:
		Ui.label(head, "All time: " + rec, "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var view = p.get("view")
	if not (view is Dictionary):
		var box := Ui.card(outer, "Card", 6)
		if str(p.get("error", "")) != "":
			Ui.label(box, "Today's fights didn't load.", "H3")
			Ui.label(box, str(p["error"]), "SmallMuted")
			Ui.button(box, "Try again", main.load_picks, "SmallButton")
		else:
			Ui.label(box, "Loading today's fights…", "H3")
		Ui.spacer(outer).size_flags_vertical = Control.SIZE_EXPAND_FILL
		_actions(outer, null)
		return

	var you = view.get("you")
	if you is Dictionary:
		_score(outer, you, compact)
	else:
		var intro := Ui.label(outer, "Five fights between real players' builds, the same for everyone today. Call each winner, and how it ends if you like. Then send your calls and see how you did.", "SmallMuted")
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var body := Ui.hbox(outer, 12 if compact else 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := Ui.scroll(Ui.expand(Ui.vbox(body, 0), 1.6), 6)
	var matchups: Array = view.get("matchups", [])
	for i in matchups.size():
		_matchup(list, i, matchups[i], view, you, compact)
	if you is Dictionary:
		var board := Ui.scroll(Ui.expand(Ui.vbox(body, 0)), 6)
		_board(board, you)
	_actions(outer, you)


## "You called 3 of 5", how many hows, and your days in a row.
func _score(outer: VBoxContainer, you: Dictionary, compact: bool) -> void:
	var line := Ui.hbox(outer, 10)
	var n: int = main.picks["calls"].size()
	var right := int(you.get("right", 0))
	var big := Ui.label(line, "You called %d of %d" % [right, n], "H2" if not compact else "H3", false)
	big.add_theme_color_override("font_color", Ui.c("gold") if right == n else (Ui.c("win") if right * 2 > n else Ui.c("fg")))
	var bits: Array = []
	if int(you.get("hows", 0)) > 0:
		bits.append("%d with how it ended" % int(you["hows"]))
	if int(you.get("streak", 0)) > 1:
		bits.append("%d days in a row" % int(you["streak"]))
	var b = you.get("board", {})
	if b is Dictionary and b.get("you") is Dictionary:
		bits.append("#%d of %d today" % [int(b["you"]["rank"]), int(b.get("players", 0))])
	if not bits.is_empty():
		Ui.label(line, " · ".join(bits), "Muted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A side's name: the player's warrior, or a bot's.
static func side_name(s: Dictionary) -> String:
	var w: String = GameData.warrior(s["warriorId"])["name"]
	return "%s's %s" % [s["name"], w] if s.get("name") != null and str(s["name"]) != "" else "A rival %s" % w


## The gear a side took in, in a line.
static func gear_line(s: Dictionary) -> String:
	var d := Replay.decode_build(s.get("code", ""))
	if not d["ok"]:
		return ""
	var names: Array = []
	var loadout: Dictionary = d["entry"]["build"].get("loadout", {})
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = loadout.get(slot)
		if e != null and GameData.items().has(e["id"]):
			names.append(GameData.item(e["id"])["name"])
	return ", ".join(names)


func _matchup(list: VBoxContainer, i: int, m: Dictionary, view: Dictionary, you, compact: bool) -> void:
	var card := Ui.card(list, "Card", 4)
	var row := Ui.hbox(card, 10)
	for side in ["a", "b"]:
		var s: Dictionary = m[side]
		var col := Ui.hbox(row, 8)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(Ui.token(s["warriorId"], 32 if not compact else 26))
		var names := Ui.expand(Ui.vbox(col, 0))
		var t := Ui.label(names, side_name(s), "Small", false)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		var g := Ui.label(names, "Round %d · %s" % [int(s.get("round", 0)), gear_line(s)], "SmallMuted", false)
		g.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		g.clip_text = true
		g.tooltip_text = gear_line(s)
		if side == "a":
			Ui.label(row, "vs", "Muted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if you is Dictionary:
		var r = you["results"][i] if i < you["results"].size() else null
		var line := Ui.hbox(card, 8)
		var res := Ui.expand(Ui.vbox(line, 0))
		if r is Dictionary:
			var how: String = Report.METHOD_WORDS.get(str(r.get("method", "")), "")
			var text: String = "A draw" if r["outcome"] == "draw" else "%s won" % side_name(m["a" if r["outcome"] == "win" else "b"])
			if how != "" and r["outcome"] != "draw":
				text += " (%s)" % how
			var rl := Ui.label(res, text, "Small", false)
			rl.add_theme_color_override("font_color", Ui.c("gold") if r["outcome"] != "draw" else Ui.c("draw"))
			var c = you["calls"][i] if i < you["calls"].size() else null
			var v = you["verdicts"][i] if i < you["verdicts"].size() else null
			if c is Dictionary and v is Dictionary:
				var called: String = side_name(m[c["w"]]).replace("A rival ", "a rival ") + ((", " + Calls.HOW_LABELS.get(c["how"], c["how"]).to_lower()) if str(c.get("how", "")) != "" else "")
				var vl := Ui.label(res, ("✓ " if v["right"] else "✗ ") + "You called %s%s" % [called, ", and how" if v["how"] else ""], "SmallMuted", false)
				vl.add_theme_color_override("font_color", Ui.c("win") if v["right"] else Ui.c("loss"))
			var w := Ui.button(line, "▶ Watch", func(): main.watch_pick(i), "SmallButton")
			w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			Ui.label(res, "This fight couldn't be fought.", "SmallMuted", false)
		return
	Calls.call_box(card, main.picks["calls"][i], side_name(m["a"]), side_name(m["b"]), view.get("hows", Calls.hows(null)),
		func(w: String, how: String): main.call_pick(i, w, how); rebuild())


## The day's callers, best first, or every day's together.
func _board(v: VBoxContainer, you: Dictionary) -> void:
	var card := Ui.card(v, "Card", 4)
	var all: bool = main.picks.get("board", "today") == "all"
	var tabs := Ui.hbox(card, 6)
	Ui.label(tabs, "Callers", "H3", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(tabs)
	for t in [["today", "Today"], ["all", "All time"]]:
		var b := Ui.button(tabs, t[1], func():
			main.picks["board"] = t[0]
			if t[0] == "all":
				main.picks.erase("alltime")
				main.load_picks_alltime()
			rebuild(), "SmallButton")
		b.disabled = main.picks.get("board", "today") == t[0]
	var b: Dictionary = you.get("board", {})
	if all:
		var at = main.picks.get("alltime")
		if not (at is Dictionary):
			Ui.label(card, "Loading…", "SmallMuted")
			return
		if at.has("error"):
			Ui.label(card, str(at["error"]), "SmallMuted")
			return
		b = at
	var rows: Array = b.get("top", []).duplicate()
	var mine = b.get("you")
	if mine is Dictionary and not rows.any(func(e): return e.get("you", false)):
		rows.append(mine)
	for e in rows:
		var row := Ui.hbox(card, 8)
		Ui.label(row, "#%d" % int(e["rank"]), "Small" if e.get("you", false) else "SmallMuted", false).custom_minimum_size.x = 36
		var n := Ui.label(row, str(e["name"]) + ("  (you)" if e.get("you", false) else ""), "Small", false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		var score: String = ("%d right in %d day%s" % [int(e["right"]), int(e["days"]), "" if int(e["days"]) == 1 else "s"]) if all else "%d/%d" % [int(e["right"]), main.picks["calls"].size()]
		var hows := int(e.get("hows", 0))
		Ui.label(row, score + ((" · %d how%s" % [hows, "" if hows == 1 else "s"]) if hows > 0 else ""), "Small", false)
	if int(b.get("players", 0)) > rows.size():
		Ui.label(card, ("%d have called." if all else "%d called today.") % int(b["players"]), "SmallMuted")


func _actions(outer: VBoxContainer, you) -> void:
	var actions := Ui.hbox(outer, 10)
	if main.picks.get("view") is Dictionary and not (you is Dictionary):
		var made: int = main.picks["calls"].filter(func(c): return c != null).size()
		var n: int = main.picks["calls"].size()
		var send := Ui.button(actions, "Send my calls  →" if made == n else "Called %d of %d" % [made, n], main.send_picks, "PrimaryButton")
		send.custom_minimum_size.x = 200
		send.disabled = not main.picks_ready() or main.picks.get("busy", false)
		send.tooltip_text = "Once sent, today's calls are final (Enter)"
	elif you is Dictionary:
		Ui.label(actions, "New fights tomorrow.", "Muted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(actions)
	Ui.button(actions, "Back", main.home, "GhostButton")


func on_key(k: Key) -> bool:
	match k:
		KEY_ENTER, KEY_KP_ENTER:
			main.send_picks()
		_:
			return false
	return true
