extends Screen
## Main menu (Home): the game's name over a field where two warriors face
## off, and everything you can do from here: continue the run, start a new
## one, the daily challenge, the warriors, the armory, the lab, the
## achievements and how to play.
## Keys: Enter continues (or starts a run), N new run, C continue, D daily,
## W warriors, A armory, L settle the debate, V achievements, H how to play, R watch a
## fight (paste a fight code), F duel a friend (two build codes), O online,
## B the leaderboards, G your ghosts, M a live lobby, U a Duo run, E the Last stand.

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


## How tightly the menu is packed: 0 as designed; 1 without the dividers
## and the tagline; 2 also with shorter buttons and no big title; 3 a wider
## panel with the buttons four to a row. Raised
## one step at a time while the menu would have to scroll in this window
## (phones differ in height, and interface size multiplies it).
var _dense := 0
var _dense_for := Vector2.ZERO
var _menu_scroll: ScrollContainer = null
## Packing 3: the grid every _pair row goes into.
var _grid: GridContainer = null


func build() -> void:
	var view := get_viewport_rect().size
	if view != _dense_for:
		_dense = 0
		_dense_for = view
	_scene()
	var tight := main.compact or _dense >= 2
	var m := Ui.margin(self, main.pad() if main.compact else 32)
	var row := Ui.hbox(m, 0)
	var panel := Ui.panel()
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(Ui.c("card"), 0.9), Ui.c("line"), 14, 1,
		16 if main.compact else 26, (8 if _dense >= 2 else 14) if tight else 22))
	panel.custom_minimum_size.x = (620 if _dense >= 3 else 380) if main.compact else (640 if _dense >= 3 else 400)
	_grid = null
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	var col := Ui.vbox(panel, 0)
	# Scrolls only if the window is too short for every button, at the
	# tightest packing.
	var body := Ui.scroll(col, (4 if _dense >= 2 else 6) if main.compact else 8)
	body.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu_scroll = body.get_parent()
	# On a phone the top bar names the game, and the menu needs the room.
	if not main.compact and _dense < 2:
		Ui.label(body, "Fight or Die", "Display", false)
		if not (main.run != null and main.run["status"] == "shopping") and _dense == 0:
			Ui.label(body, "Historical warriors. You buy the gear; the duel plays itself.", "Muted")
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		body.add_child(gap)
	_menu(body)
	_check_fit.call_deferred()


## Packs the menu tighter if it doesn't fit without scrolling.
func _check_fit() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or _dense >= 3 or _menu_scroll == null or not is_instance_valid(_menu_scroll):
		return
	var content: Control = _menu_scroll.get_child(0)
	if content.get_combined_minimum_size().y > _menu_scroll.size.y + 0.5:
		_dense += 1
		rebuild()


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
		if not side[1]:
			fig.trims = {"a": Mastery.trim(main.records, side[0])}
		fig.show_figure(FightStage.iconic_build(side[0]), side[1])
		fig.idle_slots = ["ranged", "main", "dagger"]
		fig.start_idle()


## The menu in three groups, two to a row so it fits a phone held sideways
## and never scrolls: play (the run, the daily, the battles), with others
## (online), the collection; then a footer of small buttons for help,
## codes, settings and quitting.
func _menu(body: VBoxContainer) -> void:
	var r = main.run
	var going: bool = r != null and r["status"] == "shopping"
	var new_text := "Back to the draft" if main.draft != null else "New run"
	if going:
		var top := Ui.hbox(body, 8)
		# On a phone the round rides on the button, instead of a row of its own.
		var cont := _item(top, ("Continue · round %d" % int(r["round"])) if main.compact else "Continue run", main.continue_run, "PrimaryButton", "C")
		cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cont.size_flags_stretch_ratio = 1.6
		pulse_targets["tip:start"] = cont
		_item(top, new_text, main.request_draft, "", "N").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if going and not main.compact:
		var info := Ui.hbox(body, 8)
		info.add_child(Ui.token(r["warriorId"], 24 if main.compact else 28))
		var l := Ui.label(info, "%s%s · round %d%s" % [GameData.warrior(r["warriorId"])["name"],
			(" with the %s" % GameData.warrior(r["duo"]["partner"])["name"]) if r.get("duo") is Dictionary else "", int(r["round"]),
			((" · Heroic %d" % int(r["heroic"])) if int(r.get("heroic", 0)) > 0 else "")
			+ ((" · " + GameData.mutators()[r["mutator"]]["name"]) if Run.mutator_id(r.get("mutator")) != null else "")], "Small", false)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.spacer(info)
		var pips := Ui.hbox(info, 6)
		pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips.add_child(Pips.new(int(r["wins"]), Run.RULES["winsToFinish"], Ui.c("win"), 7))
		pips.add_child(Pips.new(int(r["lives"]), int(Run.RULES["lives"]) + int(Run.heroic_rules(r)["lives"]), Ui.c("accent"), 9))
	if not going:
		pulse_targets["tip:start"] = _item(body, new_text, main.request_draft, "PrimaryButton", "N")
	var play := _pair(body)
	_daily(play)
	var stars := 0
	for scn in GameData.scenarios():
		for k in ["done", "flawless", "goal"]:
			stars += int(main.scenario_stars(scn["id"]).get(k, false))
	_item(play, "Battles", main.open_scenarios, "", "T", "%d/%d ★" % [stars, GameData.scenarios().size() * 3]).tooltip_text = \
		"Thermopylae, Hastings and more: three fights each, with the gear that fought them (T)"
	var play2 := _pair(body)
	_item(play2, "Last stand" if not _short() else "Stand", main.open_stand, "", "E", _stand_tag()).tooltip_text = "Today's warrior on one life against foe after foe, the same for everyone: how many can you hold? (E)"
	_item(play2, "Duo run" if not _short() else "Duo", duo_dialog, "", "U").tooltip_text = \
		"You and an AI partner against a pair each round: two duels, 2–0 wins, a split goes on blood left (U)"

	# With others.
	_rule(body)
	var who: String = str(main.online.get("name", "")) if main.is_registered() else ""
	var online_tag: String = (who if main.plays_online() else "off") if who != "" else ""
	# Challenges: open to anyone, since a friend's challenge code may be how
	# they come to play online.
	var ch_news: int = main.challenge_news.size()
	var ch_tip := "Send your build for friends to beat, or answer theirs (K)"
	if main.is_registered():
		var row := _pair(body)
		_item(row, "Live lobby", live_dialog, "", "M", str(main.live_code)).tooltip_text = \
			"Play with up to five other people at once: one draft, one clock (M)"
		var news: int = main.ghost_news.size()
		var rec: Dictionary = main.ghost_record
		var fought := int(rec.get("wins", 0)) + int(rec.get("losses", 0)) + int(rec.get("draws", 0))
		var tally := "%d–%d" % [int(rec.get("wins", 0)), int(rec.get("losses", 0))] if fought > 0 else ""
		var g := _item(row, "Your ghosts", ghosts_dialog, "PrimaryButton" if news > 0 else "", "G", "" if _dense >= 3 else (("%d new" % news) if news > 0 else tally))
		g.tooltip_text = "How your builds did as ghosts in other players' runs (G)"
		var row2 := _pair(body)
		# Packed four to a row, the color alone says there's news.
		_item(row2, "Challenges", challenges_dialog, "PrimaryButton" if ch_news > 0 else "", "K", ("%d new" % ch_news) if ch_news > 0 and _dense < 3 else "").tooltip_text = ch_tip
		var called = main.picks["view"].get("you") if main.picks.get("date") == Daily.today() and main.picks.get("view") is Dictionary else null
		_item(row2, "Pick the winner" if not _short() else "Picks", main.open_picks, "", "P", ("%d/5" % int(called["right"])) if called is Dictionary and _dense < 3 else "").tooltip_text = "Five fights between real players' builds, the same for everyone today: call the winners (P)"
	else:
		var row := _pair(body)
		_item(row, "Challenges", challenges_dialog, "", "K").tooltip_text = ch_tip
		_item(row, "Online", online_dialog, "", "O").tooltip_text = "Play online: ghosts, live lobbies, challenges and leaderboards (O)"

	# The collection.
	_rule(body)
	var n: int = main.profile["unlocked"].size()
	var all: Array = GameData.achievements()
	var got: int = all.filter(func(a): return Achievements.is_earned(main.profile, a["id"])).size()
	var row3 := _pair(body)
	_item(row3, "Warriors", main.open_warriors, "", "W", "%d/%d" % [n, GameData.warrior_ids().size()] if n < GameData.warrior_ids().size() else "")
	_item(row3, "Armory", main.open_armory, "", "A")
	var row4 := _pair(body)
	_item(row4, "Settle the debate" if not _short() else "Debate", main.open_lab, "", "L").tooltip_text = "Who would actually win? Any two warriors, a thousand fights (L)"
	pulse_targets["tip:achievements"] = _item(row4, "Stats & awards", main.open_achievements, "", "V", "" if _short() else "%d/%d" % [got, all.size()])

	# Help, codes and settings: small, in one row.
	_rule(body)
	var foot := HFlowContainer.new()
	foot.add_theme_constant_override("h_separation", 4)
	foot.add_theme_constant_override("v_separation", 4)
	body.add_child(foot)
	_foot(foot, "How to play" if not _short() else "Help", _how, "How a run works (H)")
	_foot(foot, "Watch", watch_dialog, "Paste a fight or debate code (R)")
	_foot(foot, "Duel", duel_dialog, "Fight a friend's build code here, offline (F)")
	if main.is_registered():
		_foot(foot, "Leaderboards" if not _short() else "Boards", board_dialog, "Today's daily and the week's online runs (B)")
		_foot(foot, "Online" if online_tag == "" or _short() else "Online: %s" % online_tag, online_dialog, "Your name, the server, and your save on other devices (O)")
	_foot(foot, "Settings", settings_dialog, "Colors, interface size, motion, vibration and controller (S)")
	if OS.has_feature("pc") and not main.compact:
		_foot(foot, "Quit", func(): get_tree().quit(), "")


## Today's stand on its button: foes held so far, or at the end.
func _stand_tag() -> String:
	var s = main.stand
	if s is Dictionary and s["date"] == Daily.today():
		if s["status"] == "over":
			return "held %d" % int(s["beaten"])
		return ("%d held" % int(s["beaten"])) if int(s["beaten"]) > 0 else "going"
	return ""


## Short button names: on a phone, and four to a row.
func _short() -> bool:
	return main.compact or _dense >= 3


## A footer button: small and plain.
func _foot(parent: Node, text: String, on_press: Callable, tip: String) -> Button:
	var b := Ui.button(parent, text, on_press, "GhostButton")
	b.tooltip_text = tip
	b.custom_minimum_size.y = (30 if main.compact else 34) - (4 if _dense >= 2 else 0)
	return b


## A row for two menu buttons that share it evenly; at packing 3, the one
## grid they all share, four to a row.
func _pair(body: VBoxContainer) -> Container:
	if _dense >= 3:
		if _grid == null:
			_grid = GridContainer.new()
			_grid.columns = 4
			_grid.add_theme_constant_override("h_separation", 6)
			_grid.add_theme_constant_override("v_separation", 4)
			body.add_child(_grid)
			_grid.child_entered_tree.connect(func(c):
				if c is Control:
					c.size_flags_horizontal = Control.SIZE_EXPAND_FILL)
		return _grid
	var row := Ui.hbox(body, 8)
	row.child_entered_tree.connect(func(c):
		if c is Control:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	return row


## A menu button: its name, and on the right a count or its key.
func _item(parent: Node, text: String, on_press: Callable, variation: String, key: String, extra := "") -> Button:
	var b := Ui.button(parent, text, on_press, variation)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = (34 if main.compact else 40) - (6 if _dense >= 2 else 0)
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
	if _dense >= 1:
		return
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 4 if main.compact else 8)
	parent.add_child(sep)


## Today's challenge: play or continue it, or once done its result to copy.
func _daily(menu: Control) -> void:
	var date := Daily.today()
	var body: Control = menu
	var rec = main.daily["days"].get(date)
	var streak := Daily.streak(main.daily["days"], date)
	var tag := ("streak %d" % streak) if streak > 0 else ""
	if Daily.finished(rec):
		var line := "abandoned" if rec["status"] == "abandoned" and not rec.has("warriorId") else "%d–%d" % [int(rec["wins"]), int(rec["losses"])]
		var rank = main.daily.get("ranks", {}).get(date)
		if rank is Dictionary and int(rank["rank"]) > 0:
			line += " · #%d of %d" % [int(rank["rank"]), int(rank["players"])]
		var b := _item(body, "Daily: done" if _short() else "Daily: done today", func(): main.copy_daily(date) if rec.has("warriorId") else null, "", "",
			line + ((" · " + tag) if tag != "" else ""))
		b.tooltip_text = "Copy today's result" if rec.has("warriorId") else "A new challenge comes tomorrow"
		b.disabled = not rec.has("warriorId")
		return
	var start := _item(body, ("Continue daily" if rec is Dictionary else "Daily challenge") if not _short() else "Daily", main.request_daily, "", "D", tag)
	var mut = Run.daily_mutator(date)
	if mut != null:
		start.tooltip_text = "Today's twist, the same for everyone. %s (D)" % Main.mutator_line(mut)


## The leaderboards, when you're online: today's daily challenge
## (Main.daily_board) or the week's online runs (Main.week_board).
func board_dialog(kind := "daily") -> void:
	var date := Daily.today()
	var d := AcceptDialog.new()
	d.title = "Leaderboards"
	d.min_size = Vector2i(460 if not main.compact else 360, 0)
	var v := Ui.dialog_body(d, 6)
	var tabs := Ui.hbox(v, 6)
	for t in [["daily", "Today's daily"], ["week", "Online runs this week"]]:
		var b := Ui.button(tabs, t[1], func():
			d.queue_free()
			board_dialog(t[0]), "SmallButton")
		b.disabled = t[0] == kind
	var status := Label.new()
	status.text = "Loading…"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	# On Main, not this screen: a refresh rebuilds the screen.
	main.add_child(d)
	d.popup_centered()
	var r: Dictionary
	if kind == "daily":
		r = await main.daily_board(date)
	else:
		r = await main.week_board()
	if not is_instance_valid(d):
		return
	if not r["ok"]:
		status.text = r["error"]
		return
	var entries: Array = r["data"].get("entries", [])
	if kind == "daily":
		status.text = ("Nobody has finished %s's challenge yet." % Daily.pretty(date)) if entries.is_empty() else \
			"%s: %d played. Ranked by the crown, then wins, lives left and losses." % [Daily.pretty(date), int(r["data"].get("players", 0))]
	else:
		status.text = "No online run has finished this week yet." if entries.is_empty() else \
			"Finished online runs from the last seven days, checked by the server. Ranked by the crown, then wins and fewer losses."
	var rows: Array = entries.duplicate()
	var you = r["data"].get("you")
	if you is Dictionary and not entries.any(func(e): return e.get("you", false)):
		rows.append(you)
	_board_rows(v, rows)


func _board_rows(v: VBoxContainer, rows: Array) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, mini(360, 34 * rows.size() + 8))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for e in rows:
		var row := Ui.hbox(list, 8)
		Ui.label(row, "#%d" % int(e["rank"]), "Small" if e.get("you", false) else "SmallMuted", false).custom_minimum_size.x = 40
		row.add_child(Ui.token(e["warriorId"], 24))
		var n := Ui.label(row, str(e["name"]) + ("  (you)" if e.get("you", false) else ""), "Small", false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(row, ("♛ " if e.get("crowned", false) else "") + "%d–%d" % [int(e["wins"]), int(e["losses"])], "Small", false)


## The live lobby's waiting room (LiveDialog).
func live_dialog() -> void:
	LiveDialog.open(main)


## How your builds did as ghosts in other players' runs (Main.ghost_fights),
## newest first, each with its fight to watch. Opening it marks them seen.
func ghosts_dialog() -> void:
	var d := AcceptDialog.new()
	d.title = "Your ghosts"
	d.min_size = Vector2i(520 if not main.compact else 380, 0)
	var v := Ui.dialog_body(d, 6)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 300
	v.add_child(status)
	# Closing it updates the menu's count of new fights.
	var close := func():
		d.queue_free()
		main.refresh()
	d.confirmed.connect(close)
	d.canceled.connect(close)
	# On Main, not this screen: a refresh rebuilds the screen.
	main.add_child(d)
	d.popup_centered()
	status.text = "Loading…"
	await main.fetch_ghost_news(true)
	if not is_instance_valid(d):
		return
	var fresh := {}
	for g in main.ghost_news:
		fresh[int(g["id"])] = true
	var fights: Array = main.ghost_fights
	var rec: Dictionary = main.ghost_record
	if fights.is_empty():
		status.text = "Each round of an online run leaves your build behind as a ghost for other players to meet. Nobody has met yours yet."
	else:
		status.text = "Every round of your online runs became a ghost in other players' runs. Against them: %d won, %d lost, %d drawn." % [
			int(rec.get("wins", 0)), int(rec.get("losses", 0)), int(rec.get("draws", 0))]
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, mini(380, 40 * fights.size() + 8))
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		for g in fights:
			var row := Ui.hbox(list, 8)
			row.add_child(Ui.token(g["warriorId"], 26))
			var res := Ui.label(row, {"win": "WON", "loss": "LOST"}.get(g["outcome"], "DRAW"), "Tag", false)
			res.add_theme_color_override("font_color", Ui.c({"win": "win", "loss": "loss"}.get(g["outcome"], "draw")))
			res.custom_minimum_size.x = 44
			var l := Ui.label(row, Main.ghost_line(g) + ("  · new" if fresh.has(int(g["id"])) else ""), "Small", true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var code: String = g["code"]
			Ui.button(row, "▶ Watch", func():
				d.queue_free()
				main.watch_code(code), "SmallButton")
	main.mark_ghosts_seen()


## Online play (Main.connect_online): the server, your name, and whether
## new runs go online, to meet ghosts and be checked.
func online_dialog() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Online"
	d.ok_button_text = "Connect" if not main.is_registered() else "Save"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := Ui.dialog_body(d, 8)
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
	var link := LineEdit.new()
	if main.is_registered():
		var row := Ui.hbox(v, 6)
		Ui.button(row, "Leaderboards", func():
			d.queue_free()
			board_dialog(), "SmallButton")
		Ui.button(row, "Your ghosts", func():
			d.queue_free()
			ghosts_dialog(), "SmallButton")
		var copy := Ui.button(row, "Copy a link code", func():
			DisplayServer.clipboard_set(main.link_code())
			status.text = "Link code copied. On your other device, paste it under Online. Anyone with it plays as you, so keep it to yourself.", "SmallButton")
		copy.tooltip_text = "Play as %s on another device: your ghosts, name and leaderboards go with you" % main.online["name"]
	else:
		Ui.label(v, "Already playing on another device? Paste its link code (Online, Copy a link code there) instead of a name:", "SmallMuted")
		link.placeholder_text = Main.LINK_PREFIX + "…"
		link.custom_minimum_size.y = 40
		v.add_child(link)
	_save_section(v)
	var go := func(_t = ""):
		status.remove_theme_color_override("font_color")
		status.text = "Connecting…"
		var e: String
		if link.text.strip_edges() != "":
			e = await main.link_device(server.text, link.text)
		else:
			e = await main.connect_online(server.text, name.text, play.button_pressed)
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


## Your progress on other devices: copy this one's save code, or paste
## another's to merge it in. Online, linked devices sync on their own.
func _save_section(v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	Ui.label(v, "Your progress on other devices", "H3", false)
	var say := Label.new()
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say.custom_minimum_size.x = 300
	say.add_theme_font_size_override("font_size", 13)
	say.text = ("Recruited warriors, achievements, records and daily challenges sync on their own between devices you link with a link code. A save code does it by hand, for any device." if main.is_registered()
		else "Recruited warriors, achievements, records and daily challenges travel in a save code. Loading one merges it with this device's: nothing is lost.")
	v.add_child(say)
	var row := Ui.hbox(v, 6)
	var code := LineEdit.new()
	code.placeholder_text = "Paste a save code (%s…)" % SaveSync.PREFIX
	code.custom_minimum_size.y = 40
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(code)
	var load := func(_t = ""):
		if code.text.strip_edges() == "":
			say.text = "Paste a save code from your other device first (Online, Copy save code there)."
			return
		var added: String = main.load_save_code(code.text)
		say.remove_theme_color_override("font_color")
		if added.begins_with("!"):
			say.text = added.substr(1)
			say.add_theme_color_override("font_color", Ui.c("loss"))
			return
		code.text = ""
		say.text = ("Loaded: %s." % added) if added != "" else "Loaded. This device already had everything in it."
		# The menu's counts catch up once the dialog closes.
		if not v.tree_exited.is_connected(main.refresh):
			v.tree_exited.connect(main.refresh, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	code.text_submitted.connect(load)
	Ui.button(row, "Load", load, "SmallButton").custom_minimum_size.y = 40
	Ui.button(v, "Copy this device's save code", func():
		DisplayServer.clipboard_set(main.save_code())
		say.remove_theme_color_override("font_color")
		say.text = "Save code copied. On your other device, paste it here, under Online.", "SmallButton")


## How a run works, and the tips again.
func _how() -> void:
	var text := "\n".join(how_lines().map(func(l): return "•  " + l))
	text += "\n\nThe tips that explain each screen come back on with \"Show the tips again\" below."
	var d := AcceptDialog.new()
	d.title = "How to play"
	d.min_size = Vector2i(460 if not main.compact else 360, 0)
	Ui.label(Ui.dialog_body(d), text, "", true).custom_minimum_size.x = 320
	d.add_button("Show the tips again", true, "tips")
	d.custom_action.connect(func(_a):
		d.hide()
		main.replay_tips())
	add_child(d)
	d.popup_centered()


## Accessibility (Settings): colors, interface size, motion; and what the
## controller's buttons do. Saved and applied with Save.
func settings_dialog() -> void:
	var pick := {"colors": Settings.colors, "size": Settings.size, "motion": Settings.motion, "vibration": Settings.vibration, "commentary": Settings.commentary}
	var d := ConfirmationDialog.new()
	d.title = "Settings"
	d.ok_button_text = "Save"
	d.min_size = Vector2i(500 if not main.compact else 380, 0)
	var v := Ui.dialog_body(d, 6)
	var section := func(head: String, about: String, items: Array, key: String):
		Ui.label(v, head, "H3")
		var a := Ui.label(v, about, "SmallMuted")
		a.custom_minimum_size.x = 320
		Ui.segmented(v, items, pick[key], func(val): pick[key] = val)
		Ui.spacer(v).custom_minimum_size.y = 4
	section.call("Colors", "Colorblind-safe: wins and losses in blue and orange instead of green and red, and item tiers told apart by brightness as well as color.",
		[["Standard", "standard"], ["Colorblind-safe", "safe"]], "colors")
	section.call("Interface size", "Text, buttons and everything else, larger. On a small screen this can switch to the compact layout.",
		[["100%", 1.0], ["115%", 1.15], ["130%", 1.3]], "size")
	section.call("Motion", "Reduced: no screen shake, pauses on heavy blows or slow motion in fights.",
		[["Full", "full"], ["Reduced", "reduced"]], "motion")
	section.call("Fight commentary", "A line of play-by-play over the fight at its big moments: first blood, a knockdown, a shield split, the end.",
		[["On", "on"], ["Off", "off"]], "commentary")
	if Haptics.available():
		section.call("Vibration", "A buzz for heavy blows, knockdowns and deaths, two taps for a win and a long buzz for a loss. Sound on or off.",
			[["On", "on"], ["Off", "off"]], "vibration")
	Ui.label(v, "Controller", "H3")
	var pad := Ui.label(v, "D-pad or left stick: move between buttons  ·  A: press  ·  B: back  ·  Start: the screen's main action (draft, fight, skip, continue)  ·  "
		+ "Shop: X reroll, Y freeze, LB/RB switch panels  ·  Fight: X pause, LB/RB speed", "SmallMuted")
	pad.custom_minimum_size.x = 320
	d.confirmed.connect(func():
		Settings.colors = pick["colors"]
		Settings.size = pick["size"]
		Settings.motion = pick["motion"]
		Settings.vibration = pick["vibration"]
		Settings.commentary = pick["commentary"]
		main.apply_settings.call_deferred())
	main.add_child(d)
	d.visibility_changed.connect(func():
		if not d.visible:
			d.queue_free())
	d.popup_centered()


## Paste a fight code (Replay) to watch that fight. Opens with the code
## already in if one is on the clipboard.
func watch_dialog() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Watch a fight"
	d.ok_button_text = "Watch"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := Ui.dialog_body(d, 8)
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
		# A debate code pasted here opens in Settle the debate.
		var opens_debate: bool = Replay._squeeze(field.text).begins_with(Replay.DEBATE_PREFIX)
		var e: String = main.open_debate_code(field.text) if opens_debate else main.watch_code(field.text)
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
## Friend challenges (Main.send_challenge, Main.answer_challenge): answer a
## friend's by its code, send your run's build as one, and see how yours
## went.
func challenges_dialog() -> void:
	var d := AcceptDialog.new()
	d.title = "Challenges"
	d.ok_button_text = "Close"
	d.min_size = Vector2i(560 if not main.compact else 380, 0)
	var v := Ui.dialog_body(d, 8)
	var close := func():
		if is_instance_valid(d):
			d.queue_free()
		main.refresh()
	d.confirmed.connect(close)
	d.canceled.connect(close)
	# On Main, not this screen: a refresh rebuilds the screen.
	main.add_child(d)
	var wide := 300

	# Answer one.
	Ui.label(v, "Answer a friend's challenge", "H3", false)
	var row := Ui.hbox(v, 6)
	var code := LineEdit.new()
	code.placeholder_text = Main.CHALLENGE_PREFIX + "…"
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code.custom_minimum_size.y = 40
	row.add_child(code)
	Ui.button(row, "Paste", func():
		code.text = DisplayServer.clipboard_get().strip_edges()
		code.text_changed.emit(code.text), "SmallButton")
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = wide
	about.add_theme_font_size_override("font_size", 13)
	v.add_child(about)
	var with_row := Ui.hbox(v, 6)
	var yours := LineEdit.new()
	yours.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yours.custom_minimum_size.y = 40
	yours.placeholder_text = "or paste a build code of yours (%s…)" % Replay.build_prefix() if main.run != null else "Paste a build code of yours (%s…)" % Replay.build_prefix()
	var fight := Ui.button(with_row, "Fight", func(): pass, "PrimaryButton")
	with_row.move_child(fight, 0)
	with_row.add_child(yours)
	var mine_text := ""
	if main.run != null:
		mine_text = "With your %s from your run (round %d)" % [GameData.warrior(main.run["warriorId"])["name"], int(main.run["round"])]
	var err := Label.new()
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	err.custom_minimum_size.x = wide
	err.add_theme_color_override("font_color", Ui.c("loss"))
	err.visible = false
	v.add_child(err)
	var shown := [""]
	var show_about := func(t: String) -> void:
		var id := Main.challenge_id(t)
		err.visible = false
		fight.disabled = id == ""
		if id == "":
			shown[0] = ""
			about.text = "A friend sends you a code to beat their build. You fight it with yours: you see their warrior and gear, not their tactics, and only your first answer counts." + \
				("" if mine_text == "" else " " + mine_text + ".")
			return
		if id == shown[0]:
			return
		shown[0] = id
		about.text = "Looking up %s%s…" % [Main.CHALLENGE_PREFIX, id]
		var c: Dictionary = await main.look_challenge(id)
		if not is_instance_valid(d) or shown[0] != id:
			return
		if not c["ok"]:
			about.text = c["error"]
			fight.disabled = true
			return
		var gear: Array = []
		for g in c.get("gear", []):
			gear.append(GameData.item(g)["name"])
		var round_s := " (round %d)" % int(c["round"]) if c.get("round") != null else ""
		var line := "%s’s %s%s: %s." % [c["from"], GameData.warrior(c["warriorId"])["name"], round_s, ", ".join(gear)]
		var cu = c.get("custom")
		if cu != null and GameData.customs().has(cu):
			line += " Rules: %s. %s" % [GameData.customs()[cu]["name"], _custom_rule(cu, false)]
		if c.get("yours", false):
			line += " That's yours: send it to a friend."
			fight.disabled = true
		elif c.get("answered") is Dictionary:
			line += " You've answered it: %s. Fight shows it again." % {"win": "you won", "loss": "you lost"}.get(c["answered"]["outcome"], "a draw")
		elif mine_text != "":
			line += " " + mine_text + "."
		about.text = line
	code.text_changed.connect(show_about)
	var go := func(_t = ""):
		var id := Main.challenge_id(code.text)
		if id == "":
			return
		var build := yours.text.strip_edges()
		if build == "":
			build = main.build_code()
		fight.disabled = true
		var e: String = await main.answer_challenge(id, build)
		if not is_instance_valid(d):
			return
		if e != "":
			err.text = e
			err.visible = true
			fight.disabled = false
		else:
			d.queue_free()
	fight.pressed.connect(go)
	code.text_submitted.connect(go)
	var clip := DisplayServer.clipboard_get()
	if Main.challenge_id(clip) != "":
		code.text = Main.challenge_id(clip)
	show_about.call(code.text)

	# Send yours.
	v.add_child(HSeparator.new())
	Ui.label(v, "Challenge your friends", "H3", false)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = wide
	status.add_theme_font_size_override("font_size", 13)
	if not main.is_registered():
		status.text = "Challenges go through the server: connect under Online (just a name) to send one or answer one."
		v.add_child(status)
		Ui.button(v, "Online…", func():
			d.queue_free()
			online_dialog(), "SmallButton").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	elif main.run == null:
		status.text = "Start a run: the build you have in it is what you send. Friends see your warrior and gear, never your tactics."
		v.add_child(status)
	else:
		# The rules it's fought by: as usual, or a duel custom (the run
		# twist's, if it brings one, to begin with).
		var rules_row := Ui.hbox(v, 8)
		Ui.label(rules_row, "Rules", "Small", false)
		var pick := [main.challenge_custom()]
		var said := "Your build as it is now: friends see your warrior and gear, never your tactics. The code to send is copied for you."
		var rules_text := func() -> String:
			return said if pick[0] == "" else "%s %s" % [said, _custom_rule(pick[0])]
		var items := [["As usual", ""]]
		for id in GameData.customs():
			items.append([String(GameData.customs()[id]["name"]), id])
		Ui.option(rules_row, items, pick[0], func(val):
			pick[0] = String(val)
			status.text = rules_text.call())
		var send := Ui.button(v, "Send my %s as a challenge" % GameData.warrior(main.run["warriorId"])["name"], func(): pass, "SmallButton")
		send.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		status.text = rules_text.call()
		v.add_child(status)
		send.pressed.connect(func():
			send.disabled = true
			status.text = "Sending…"
			var r: Dictionary = await main.send_challenge(pick[0])
			if not is_instance_valid(d):
				return
			send.disabled = false
			if r["ok"]:
				status.text = "Copied, ready to send: %s" % main.challenge_message(r["id"], r["custom"])
			else:
				status.text = r["error"])

	# How yours went.
	if not main.is_registered():
		d.popup_centered()
		return
	v.add_child(HSeparator.new())
	Ui.label(v, "Your challenges", "H3", false)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	v.add_child(list)
	Ui.label(list, "Loading…", "SmallMuted")
	d.popup_centered()
	await main.fetch_challenge_news()
	if not is_instance_valid(d):
		return
	for c in list.get_children():
		c.queue_free()
	if main.challenges.is_empty():
		Ui.label(list, "None sent yet.", "SmallMuted")
		return
	var fresh := {}
	for a in main.challenge_news:
		fresh[int(a["id"])] = true
	for a in main.challenge_answers:
		var r := Ui.hbox(list, 8)
		r.add_child(Ui.token(a["opponentWarriorId"], 26))
		var res := Ui.label(r, {"win": "WON", "loss": "LOST"}.get(a["outcome"], "DRAW"), "Tag", false)
		res.add_theme_color_override("font_color", Ui.c({"win": "win", "loss": "loss"}.get(a["outcome"], "draw")))
		res.custom_minimum_size.x = 44
		var l := Ui.label(r, Main.challenge_line(a, main.challenges) + ("  · new" if fresh.has(int(a["id"])) else ""), "Small", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fc: String = a["code"]
		Ui.button(r, "▶ Watch", func():
			d.queue_free()
			main.watch_code(fc), "SmallButton")
	for c in main.challenges.slice(0, 6):
		var r := Ui.hbox(list, 8)
		var n := int(c["answers"])
		var tally := "no answers yet" if n == 0 else "%d answer%s, you %d–%d" % [n, "" if n == 1 else "s", int(c["wins"]), int(c["losses"])]
		var cu = c.get("custom")
		var rules := " · %s" % GameData.customs()[cu]["name"] if cu != null and GameData.customs().has(cu) else ""
		var l := Ui.label(r, "%s%s · %s%s%s · %s" % [Main.CHALLENGE_PREFIX, c["id"], GameData.warrior(c["warriorId"])["name"],
			" round %d" % int(c["round"]) if c.get("round") != null else "", rules, tally if c.get("open", true) else tally + ", closed"], "SmallMuted", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if c.get("open", true):
			var id: String = c["id"]
			Ui.button(r, "Copy", func():
				DisplayServer.clipboard_set(Main.CHALLENGE_PREFIX + id)
				main.toast("Challenge code copied."), "SmallButton")
	main.mark_challenges_seen()


## A duel custom's rule, as the fight screen gives it (named, or short).
static func _custom_rule(id: String, named := true) -> String:
	return load("res://ui/screens/fight.gd").custom_rule(id, named)


## A Duo run (Duo): pick your warrior, then your partner, from the offer.
## Your partner may be one you haven't recruited: the AI plays them.
func duo_dialog() -> void:
	var seed := Main.new_seed()
	var offer := Duo.duo_offer(seed, main.profile["unlocked"])
	var picks := {"you": "", "partner": "", "relay": false}
	var d := ConfirmationDialog.new()
	d.title = "Duo run"
	d.ok_button_text = "Start"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(620 if not main.compact else 360, 0)
	var v := Ui.dialog_body(d, 8)
	var about := Label.new()
	about.text = "You and an AI partner against a pair each round." if main.compact else "You and an AI partner against a pair each round. Lives and gold are the team's."
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 300
	v.add_child(about)
	# The format: two duels a round, or the relay (DUO_RULES.relay).
	var fmt := Ui.hbox(v, 8)
	var fl := Ui.label(fmt, "Each round", "SmallMuted", false)
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fmt_about := Label.new()
	fmt_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fmt_about.custom_minimum_size.x = 300
	fmt_about.theme_type_variation = "SmallMuted"
	var say_fmt := func() -> void:
		fmt_about.text = ("Relay: one duel at a time, and the winner stays in, with the blood and wounds it left, against the other pair's next. The pair with someone standing wins. You choose who of you goes first."
			if picks["relay"] else "Two duels side by side: you choose which of the pair you face, your partner takes the other. 2–0 wins the round; a split goes to the pair with more blood left.")
	# Nothing selected to start (so either choice always fires; the dialog
	# isn't rebuilt), then "Two duels" pressed by hand.
	var seg := Ui.segmented(fmt, [["Two duels", false, "Two duels side by side: 2–0 wins, a split goes on blood left"],
		["Relay", true, "The winner stays in, wounds and all, against the other pair's next fighter"]], null, func(val):
			picks["relay"] = val
			say_fmt.call())
	(seg.get_child(0) as Button).set_pressed_no_signal(true)
	say_fmt.call()
	v.add_child(fmt_about)
	var grids := {}
	for who in ["you", "partner"]:
		Ui.label(v, "You" if who == "you" else "Your partner (any of them: the AI plays them)", "H3", false)
		var g := GridContainer.new()
		g.columns = 6 if not main.compact else 3
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		v.add_child(g)
		grids[who] = g
	var ok := d.get_ok_button()
	# Old allies (a team synergy): said when the two picked fought side by side.
	var allied := Label.new()
	allied.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	allied.custom_minimum_size.x = 300
	allied.theme_type_variation = "Small"
	allied.add_theme_color_override("font_color", Ui.c("win"))
	v.add_child(allied)
	var fill := func(self_ref: Callable) -> void:
		for who in grids:
			for c in grids[who].get_children():
				c.queue_free()
			for id in offer:
				var locked: bool = who == "you" and not Unlocks.is_unlocked(main.profile, id)
				var other: String = picks["partner" if who == "you" else "you"]
				var tile := ClickCard.new()
				tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tile.selected = picks[who] == id
				tile.dimmed = locked or id == other
				tile.set_padding(4, 4)
				grids[who].add_child(tile)
				var tv := Ui.vbox(tile, 2)
				tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var cc := CenterContainer.new()
				cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tv.add_child(cc)
				cc.add_child(Ui.token(id, 30 if not main.compact else 24))
				var n := Ui.label(tv, GameData.warrior(id)["name"], "Small", false)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				n.clip_text = true
				n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				tile.tooltip_text = GameData.warrior(id)["name"] + (": not recruited" if locked else "")
				if not locked and id != other:
					tile.pressed.connect(func():
						picks[who] = "" if picks[who] == id else id
						self_ref.call(self_ref))
		ok.disabled = picks["you"] == "" or picks["partner"] == ""
		allied.text = ""
		for al in GameData.duo_rules().get("allies", []):
			if picks["you"] != "" and picks["partner"] != "" and al["pair"].has(picks["you"]) and al["pair"].has(picks["partner"]):
				var ts: Dictionary = GameData.team_synergy("old-allies")
				allied.text = "✓ Old allies: %s %s" % [ts["effect"], al["note"]]
		allied.visible = allied.text != ""
	fill.call(fill)
	d.confirmed.connect(func():
		if picks["you"] != "" and picks["partner"] != "":
			d.queue_free()
			main.request_duo_run(picks["you"], picks["partner"], seed, picks["relay"]))
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()


func duel_dialog() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Duel a friend"
	d.ok_button_text = "Fight"
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := Ui.dialog_body(d, 8)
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
		KEY_U:
			duo_dialog()
		KEY_E:
			main.open_stand()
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
		KEY_S:
			settings_dialog()
		KEY_T:
			main.open_scenarios()
		KEY_R:
			watch_dialog()
		KEY_F:
			duel_dialog()
		KEY_O:
			online_dialog()
		KEY_G:
			if not main.is_registered():
				return false
			ghosts_dialog()
		KEY_M:
			if not main.is_registered():
				return false
			live_dialog()
		KEY_K:
			challenges_dialog()
		KEY_B:
			if not main.is_registered():
				return false
			board_dialog()
		KEY_P:
			if not main.is_registered():
				return false
			main.open_picks()
		_:
			return false
	return true
