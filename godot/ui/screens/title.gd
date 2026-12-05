extends Screen
## Main menu (Home): the game's name over a field where two warriors face
## off, and everything you can do from here: continue the run, start a new
## one, the daily challenge, the warriors, the armory, the lab, the
## achievements and how to play.
## Keys: Enter continues (or starts a run), N new run, C continue, D daily,
## W warriors, A armory, L lab, V achievements, H how to play, R watch a
## fight (paste a fight code), F duel a friend (two build codes), O online,
## B the daily leaderboard.

## How a run works, for "How to play".
static func how_lines() -> Array:
	return [
		"Draft a warrior against five rivals. Each warrior goes to one of you.",
		"Buy weapons, armor and training in the market, and set your tactics.",
		"Your warrior then duels the next rival on their own. Rivals gear up too.",
		"%d wins finishes a run. %d losses ends it." % [Run.RULES["winsToFinish"], Run.RULES["lives"]],
		"You start with %d warriors. Beat the others twice to recruit them." % GameData.unlock_rules()["starting"].size(),
		"Buying what you own upgrades it. Banked gold earns interest.",
	]


func build() -> void:
	_scene()
	var m := Ui.margin(self, main.pad() if main.compact else 32)
	var row := Ui.hbox(m, 0)
	var panel := Ui.panel()
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(Ui.c("card"), 0.9), Ui.c("line"), 14, 1,
		16 if main.compact else 26, 14 if main.compact else 22))
	panel.custom_minimum_size.x = 300 if main.compact else 380
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	var col := Ui.vbox(panel, 0)
	# Scrolls only if the window is too short for every button.
	var body := Ui.scroll(col, 8)
	body.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	Ui.label(body, "Fight or Die", "Display", false)
	if not main.compact and not (main.run != null and main.run["status"] == "shopping"):
		Ui.label(body, "Historical warriors. You buy the gear; the duel plays itself.", "Muted")
	var gap := Control.new()
	gap.custom_minimum_size.y = 2 if main.compact else 6
	body.add_child(gap)
	_menu(body)


## The field behind the menu: your warrior (the one picked on the Warriors
## screen, or your run's) facing a rival, both shifting about, on your
## warrior's home ground. The rival changes with the day.
func _scene() -> void:
	var me: String = main.run["warriorId"] if main.run != null else main.title_pick
	var ids := GameData.warrior_ids()
	if not ids.has(me):
		me = ids[0]
	var day := Daily.today().hash()
	var foe: String = ids[posmod(day, ids.size())]
	if foe == me:
		foe = ids[posmod(day + 1, ids.size())]
	var field := FightStage.new()
	add_child(field)
	Ui.fill(field)
	field.show_backdrop(FightStage.iconic_build(me), FightStage.home_scene(me))
	# The pair stands to the right of the menu, a little apart.
	# Figures scale with their height: the bottom 60% of the screen, so they
	# stand on the field's ground line with the sky over them.
	for side in [[me, false, 0.4 if not main.compact else 0.44, 0.66], [foe, true, 0.62 if not main.compact else 0.66, 0.88]]:
		var fig := FightStage.new()
		add_child(fig)
		fig.anchor_left = side[2]
		fig.anchor_right = side[3]
		fig.anchor_top = 0.4
		fig.anchor_bottom = 1.0
		fig.show_figure(FightStage.iconic_build(side[0]), side[1])
		fig.start_idle()


func _menu(body: VBoxContainer) -> void:
	var r = main.run
	var going: bool = r != null and r["status"] == "shopping"
	if going:
		var cont := _item(body, "Continue run", main.continue_run, "PrimaryButton", "C")
		pulse_targets["tip:start"] = cont
		var info := Ui.hbox(body, 8)
		info.add_child(Ui.token(r["warriorId"], 28))
		var l := Ui.label(info, "%s · round %d" % [GameData.warrior(r["warriorId"])["name"], int(r["round"])], "Small", false)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.spacer(info)
		var pips := Ui.hbox(info, 6)
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips.add_child(Pips.new(int(r["wins"]), Run.RULES["winsToFinish"], Ui.c("win"), 7))
		pips.add_child(Pips.new(int(r["lives"]), Run.RULES["lives"], Ui.c("accent"), 9))
	var new_run := _item(body, "Back to the draft" if main.draft != null else "New run", main.request_draft,
		"" if going else "PrimaryButton", "N")
	if not going:
		pulse_targets["tip:start"] = new_run
	_daily(body)
	_rule(body)
	var n: int = main.profile["unlocked"].size()
	_item(body, "Warriors", main.open_warriors, "", "W", "%d/%d" % [n, GameData.warrior_ids().size()] if n < GameData.warrior_ids().size() else "")
	var pair := Ui.hbox(body, 8)
	for it in [["Armory", main.open_armory, "A"], ["Matchup lab", main.open_lab, "L"]]:
		_item(pair, it[0], it[1], "", it[2]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all: Array = GameData.achievements()
	var got: int = all.filter(func(a): return Achievements.is_earned(main.profile, a["id"])).size()
	pulse_targets["tip:achievements"] = _item(body, "Achievements", main.open_achievements, "", "V", "%d/%d" % [got, all.size()])
	var pair2 := Ui.hbox(body, 8)
	for it in [["How to play", _how, "H"], ["Watch a fight", watch_dialog, "R"]]:
		_item(pair2, it[0], it[1], "", it[2]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pair3 := Ui.hbox(body, 8)
	_item(pair3, "Duel a friend", duel_dialog, "", "F").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var who: String = str(main.online.get("name", "")) if main.is_registered() else ""
	_item(pair3, "Online", online_dialog, "", "O", (who if main.plays_online() else "off") if who != "" else "").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if OS.has_feature("pc"):
		_rule(body)
		_item(body, "Quit", func(): get_tree().quit(), "GhostButton", "")


## A menu button: its name, and on the right a count or its key.
func _item(parent: Node, text: String, on_press: Callable, variation: String, key: String, extra := "") -> Button:
	var b := Ui.button(parent, text, on_press, variation)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 38 if main.compact else 42
	b.tooltip_text = key
	if extra != "":
		var l := Label.new()
		l.text = extra
		l.theme_type_variation = "SmallMuted" if variation == "" else "Small"
		if variation == "PrimaryButton":
			l.add_theme_color_override("font_color", Ui.c("accent_fg"))
		l.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE, Control.PRESET_MODE_MINSIZE, 14)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	return b


func _rule(parent: Node) -> void:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 6)
	parent.add_child(sep)


## Today's challenge: play or continue it, or once done its result to copy.
func _daily(menu: VBoxContainer) -> void:
	var date := Daily.today()
	# Online, the leaderboard sits beside the daily.
	var body: Control = menu
	if main.is_registered():
		body = Ui.hbox(menu, 8)
		_item(body, "Leaderboard", board_dialog, "", "B").tooltip_text = "Today's leaderboard (B)"
	var rec = main.daily["days"].get(date)
	var streak := Daily.streak(main.daily["days"], date)
	var tag := ("streak %d" % streak) if streak > 0 else ""
	if Daily.finished(rec):
		var line := "abandoned" if rec["status"] == "abandoned" and not rec.has("warriorId") else "%d–%d" % [int(rec["wins"]), int(rec["losses"])]
		var rank = main.daily.get("ranks", {}).get(date)
		if rank is Dictionary and int(rank["rank"]) > 0:
			line += " · #%d of %d" % [int(rank["rank"]), int(rank["players"])]
		var b := _item(body, "Daily: done today", func(): main.copy_daily(date) if rec.has("warriorId") else null, "", "",
			line + ((" · " + tag) if tag != "" else ""))
		b.tooltip_text = "Copy today's result" if rec.has("warriorId") else "A new challenge comes tomorrow"
		b.disabled = not rec.has("warriorId")
		_daily_first(body, b)
		return
	_daily_first(body, _item(body, "Continue today's challenge" if rec is Dictionary else "Daily challenge", main.request_daily, "", "D", tag))


## The daily's button first and widest, the leaderboard after it.
func _daily_first(body: Control, b: Button) -> void:
	if body is HBoxContainer:
		body.move_child(b, 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 2.0


## Today's leaderboard (Main.daily_board), when you're online.
func board_dialog() -> void:
	var date := Daily.today()
	var d := AcceptDialog.new()
	d.title = "Leaderboard · %s" % Daily.pretty(date)
	d.min_size = Vector2i(460 if not main.compact else 360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	d.add_child(v)
	var status := Label.new()
	status.text = "Loading…"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()
	var r: Dictionary = await main.daily_board(date)
	if not is_instance_valid(d):
		return
	if not r["ok"]:
		status.text = r["error"]
		return
	var entries: Array = r["data"].get("entries", [])
	status.text = "Nobody has finished today's challenge yet." if entries.is_empty() else 		"%d played today's challenge. Ranked by the crown, then wins, lives left and losses." % int(r["data"].get("players", 0))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, mini(360, 34 * entries.size() + 8))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var rows: Array = entries.duplicate()
	var you = r["data"].get("you")
	if you is Dictionary and not entries.any(func(e): return e.get("you", false)):
		rows.append(you)
	for e in rows:
		var row := Ui.hbox(list, 8)
		Ui.label(row, "#%d" % int(e["rank"]), "Small" if e.get("you", false) else "SmallMuted", false).custom_minimum_size.x = 40
		row.add_child(Ui.token(e["warriorId"], 24))
		var n := Ui.label(row, str(e["name"]) + ("  (you)" if e.get("you", false) else ""), "Small", false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(row, ("♛ " if e.get("crowned", false) else "") + "%d–%d" % [int(e["wins"]), int(e["losses"])], "Small", false)


## Online play (Main.connect_online): the server, your name, and whether
## new runs go online, to meet ghosts and be checked.
func online_dialog() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Online"
	d.ok_button_text = "Connect" if not main.is_registered() else "Save"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	d.add_child(v)
	var about := Label.new()
	about.text = "Online runs meet ghosts: other players' builds from the same round, as they fought with them. The server replays each run to check it, and keeps the daily challenge's leaderboard."
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 300
	v.add_child(about)
	Ui.label(v, "Server", "Small", false)
	var server := LineEdit.new()
	server.placeholder_text = "https://… (or http://localhost:8787)"
	server.text = main.server_url()
	server.custom_minimum_size.y = 40
	v.add_child(server)
	Ui.label(v, "Your name", "Small", false)
	var name := LineEdit.new()
	name.placeholder_text = "2 to 20 letters"
	name.max_length = 20
	name.text = str(main.online.get("name", ""))
	name.custom_minimum_size.y = 40
	v.add_child(name)
	var play := CheckBox.new()
	play.text = "Play new runs online"
	play.button_pressed = main.online.get("play", true)
	v.add_child(play)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = ("Connected as %s." % main.online["name"]) if main.is_registered() else "Not connected."
	v.add_child(status)
	if main.is_registered():
		var board := Ui.button(v, "Today's leaderboard", func():
			d.queue_free()
			board_dialog(), "SmallButton")
		board.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var go := func(_t = ""):
		status.remove_theme_color_override("font_color")
		status.text = "Connecting…"
		var e: String = await main.connect_online(server.text, name.text, play.button_pressed)
		if not is_instance_valid(d):
			return
		if e != "":
			status.text = e
			status.add_theme_color_override("font_color", Ui.c("loss"))
			return
		d.queue_free()
		main.toast("Online as %s.%s" % [main.online["name"], "" if main.plays_online() else " New runs stay offline."])
		main.refresh()
	d.confirmed.connect(go)
	name.text_submitted.connect(go)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()
	(name if server.text != "" else server).grab_focus.call_deferred()


## How a run works, and the tips again.
func _how() -> void:
	var text := "\n".join(how_lines().map(func(l): return "•  " + l))
	text += "\n\nThe tips that explain each screen come back on with \"Show the tips again\" below."
	var d := AcceptDialog.new()
	d.title = "How to play"
	d.dialog_text = text
	d.dialog_autowrap = true
	d.min_size = Vector2i(460, 0)
	d.add_button("Show the tips again", true, "tips")
	d.custom_action.connect(func(_a):
		d.hide()
		main.replay_tips())
	add_child(d)
	d.popup_centered()


## Paste a fight code (Replay) to watch that fight. Opens with the code
## already in if one is on the clipboard.
func watch_dialog() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Watch a fight"
	d.ok_button_text = "Watch"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	d.add_child(v)
	var about := Label.new()
	about.text = "Paste a fight code. After any fight, Copy fight code gives you one to keep or send."
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 300
	v.add_child(about)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = "FOD-…"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 40
	row.add_child(field)
	var paste := Button.new()
	paste.text = "Paste"
	paste.pressed.connect(func(): field.text = DisplayServer.clipboard_get().strip_edges())
	row.add_child(paste)
	var err := Label.new()
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err.add_theme_color_override("font_color", Ui.c("loss"))
	err.visible = false
	v.add_child(err)
	var clip := DisplayServer.clipboard_get().strip_edges()
	if clip.begins_with(Replay.prefix()):
		field.text = clip
	var go := func(_t = ""):
		var e: String = main.watch_code(field.text)
		if e != "":
			err.text = e
			err.visible = true
		else:
			d.queue_free()
	d.confirmed.connect(go)
	field.text_submitted.connect(go)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()
	field.grab_focus.call_deferred()


## Two build codes (Replay.duel_fight): yours, filled in from the run if
## there is one, and your friend's, from the clipboard if it holds one.
func duel_dialog() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Duel a friend"
	d.ok_button_text = "Fight"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	d.add_child(v)
	var about := Label.new()
	about.text = "Swap build codes with a friend (Copy build code, in the shop or at a run's end) and paste both here. You both see the same fight."
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 300
	v.add_child(about)
	var fields: Array = []
	for label in ["Your build", "Your friend's build"]:
		Ui.label(v, label, "Small", false)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var field := LineEdit.new()
		field.placeholder_text = Replay.build_prefix() + "…"
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.custom_minimum_size.y = 40
		row.add_child(field)
		var paste := Button.new()
		paste.text = "Paste"
		paste.pressed.connect(func(): field.text = DisplayServer.clipboard_get().strip_edges())
		row.add_child(paste)
		fields.append(field)
	var mine: String = main.build_code()
	fields[0].text = mine
	var clip := DisplayServer.clipboard_get().strip_edges()
	if clip.begins_with(Replay.build_prefix()) and clip != mine:
		fields[1].text = clip
	if mine != "":
		var copy := Ui.button(v, "Copy my build code to send", func(): DisplayServer.clipboard_set(fields[0].text.strip_edges()), "SmallButton")
		copy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var err := Label.new()
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err.add_theme_color_override("font_color", Ui.c("loss"))
	err.visible = false
	v.add_child(err)
	var go := func(_t = ""):
		var e: String = main.duel(fields[0].text, fields[1].text)
		if e != "":
			err.text = e
			err.visible = true
		else:
			d.queue_free()
	d.confirmed.connect(go)
	fields[1].text_submitted.connect(go)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()
	(fields[1] if mine != "" else fields[0]).grab_focus.call_deferred()


func on_key(k: Key) -> bool:
	match k:
		KEY_ENTER, KEY_KP_ENTER:
			if main.run != null and main.run["status"] == "shopping":
				main.continue_run()
			else:
				main.request_draft()
		KEY_N:
			main.request_draft()
		KEY_C:
			if main.run != null and main.run["status"] == "shopping":
				main.continue_run()
			else:
				return false
		KEY_D:
			main.request_daily()
		KEY_W:
			main.open_warriors()
		KEY_L:
			main.open_lab()
		KEY_A:
			main.open_armory()
		KEY_V:
			main.open_achievements()
		KEY_H:
			_how()
		KEY_R:
			watch_dialog()
		KEY_F:
			duel_dialog()
		KEY_O:
			online_dialog()
		KEY_B:
			if not main.is_registered():
				return false
			board_dialog()
		_:
			return false
	return true
