extends Screen
## Warrior draft: you and five rivals pick in a seeded random order, and
## each warrior goes to one seat (Lobby). The rivals' picks ahead of you are
## revealed one by one, then you pick, then the rest reveal and the run can
## start. Warriors you haven't recruited (Unlocks) are on offer to the
## rivals but not to you. Keys: ← → browse, Enter picks or starts.

var _ids: Array[String] = []
## Set by _reveal_next: the seat index (in pick order) whose card turns over
## on this build, or -1.
var _flip := -1
## The warrior tiles in the grid, by id, to pulse the one just taken.
var _tiles := {}


## The Heroic level for this run, once one is unlocked: − Heroic n +.
func _heroic(head: HBoxContainer, d: Dictionary) -> void:
	var top := Unlocks.heroic_of(main.profile)
	if top == 0 or d.has("live") or d.get("daily") != null:
		return
	var level := int(d.get("heroic", 0))
	var box := Ui.hbox(head, 4)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var less := Ui.button(box, "−", func(): main.set_heroic(level - 1), "SmallButton")
	less.disabled = level <= 0
	less.tooltip_text = "Easier"
	var l := Ui.label(box, ("Heroic %d" % level) if level > 0 else "Normal", "Small", false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size.x = 72
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.tooltip_text = ("Heroic %d adds up every handicap to it:\n%s" % [level, Main.heroic_text(level)]) if level > 0 else "No handicaps. Win the final to unlock the next Heroic level."
	if level > 0:
		l.add_theme_color_override("font_color", Ui.c("gold"))
	var more := Ui.button(box, "+", func(): main.set_heroic(level + 1), "SmallButton")
	more.disabled = level >= top
	more.tooltip_text = "Harder (Heroic %d is the highest you've unlocked)" % top


## The run's twist (a mutator): a choice for your own runs, fixed for the
## daily, none in a live lobby.
func _twist(head: HBoxContainer, d: Dictionary) -> void:
	if d.has("live"):
		return
	var mut = d.get("mutator")
	if d.get("daily") != null:
		if mut == null:
			return
		var t := Ui.label(head, "Today: " + GameData.mutators()[mut]["name"], "Small", false)
		t.add_theme_color_override("font_color", Ui.c("gold"))
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.tooltip_text = Main.mutator_line(mut) + "\nThe day's twist, the same for everyone."
		return
	var items: Array = [["No twist", ""]]
	for id in GameData.mutator_ids():
		items.append([GameData.mutators()[id]["name"], id])
	var o := Ui.option(head, items, mut if mut != null else "", func(v): main.set_mutator(v))
	o.custom_minimum_size.y = 32 if main.compact else 36
	o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	o.tooltip_text = (Main.mutator_line(mut) + "\nRivals and champions play by it too.") if mut != null else "A twist on the run's rules, for you and your rivals alike."
	for i in items.size():
		if items[i][1] != "":
			o.set_item_tooltip(i, GameData.mutators()[items[i][1]]["desc"])


func build() -> void:
	var d = main.draft
	if d == null:
		main.home.call_deferred()
		return
	_ids.assign(d["offered"])
	var flip := _flip
	_flip = -1
	_tiles = {}
	var compact: bool = main.compact
	var order: Array = d["order"]
	var turn := int(d["turn"])
	var shown := mini(main.draft_seen, turn)
	var revealing := shown < turn
	var done := Lobby.is_done(d) and not revealing
	var my_turn: bool = Lobby.on_the_clock(d) == Lobby.PLAYER and not revealing
	var seat_of := {}
	for i in shown:
		seat_of[d["picks"][order[i]]] = order[i]
	if not _ids.has(main.title_pick):
		main.title_pick = _ids[0]
	# On your turn, keep the highlight on someone you can still take.
	if my_turn and seat_of.has(main.title_pick) and not Lobby.pickable(d).is_empty():
		main.title_pick = Lobby.pickable(d)[0]

	var page := Ui.vbox(Ui.margin(self, main.pad()), 8 if compact else 12)
	var head := Ui.hbox(page, 10)
	var title := "Daily draft" if main.draft.get("daily") != null else ("Live draft" if main.draft.has("live") else "Warrior draft")
	Ui.label(head, title, "H3" if compact else "H1", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var status := "Your pick." if my_turn else ("Draft complete. You meet the rivals in pick order." if done else "Rivals are picking…")
	if d.has("live"):
		var who := _seat_name(str(Lobby.on_the_clock(d))) if not done else ""
		status = "Your pick." if my_turn else ("Draft complete. The run starts in a moment." if done else "%s is picking…" % who)
	if compact and done and not d.has("live"):
		status = "Done: you meet them in pick order."
	var st := Ui.label(head, status, "SmallMuted" if compact else "Muted", false)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if compact:
		Ui.spacer(head)
	_heroic(head, d)
	_twist(head, d)
	if not compact:
		var hint := "Each warrior goes to one seat."
		if d.has("locked"):
			hint += " Beat a warrior you haven't recruited to recruit it."
		# It takes the room that's left, cut short with … (whole in its tooltip).
		var hl := Ui.label(head, hint, "SmallMuted", false)
		hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hl.clip_text = true
		hl.mouse_filter = Control.MOUSE_FILTER_STOP
		hl.tooltip_text = hint

	# The six seats in pick order.
	var seats := Ui.hbox(page, 4 if compact else 6)
	for i in order.size():
		var panel := _seat(seats, d, i, shown, done)
		if i == flip:
			_turn_over(panel)

	var body := Ui.hbox(page, 8 if compact else 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Always two rows, so it all fits with no scrolling: five to a row, or
	# six when a nemesis brings an eleventh warrior (Lobby.createDraft), and
	# the grid's side gets the room the sixth needs.
	var cols := ceili(_ids.size() / 2.0)
	var left := Ui.expand(Ui.vbox(body, 8), (1.2 if compact else 1.7) * pow(maxf(1.0, cols / 5.0), 2.0))
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6 if compact else 8)
	grid.add_theme_constant_override("v_separation", 6 if compact else 8)
	left.add_child(grid)
	pulse_targets["tip:seats"] = seats
	for id in _ids:
		_tile(grid, id, seat_of.get(id, ""), compact)

	var right := Ui.expand(Ui.vbox(body, 8), 1.25)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card := Ui.card(right, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	if compact:
		_detail_compact(Ui.scroll(card, 4), main.title_pick)
	else:
		_detail(Ui.scroll(card, 8), main.title_pick)
	var btn: Button
	if done:
		btn = Ui.button(right, "Start the run  →", main.start_drafted_run, "PrimaryButton")
	elif my_turn:
		var id := main.title_pick
		var free: bool = not seat_of.has(id)
		var locked: bool = _locked(d, id)
		var text := ("Pick the %s  →" % GameData.warrior(id)["name"]) if free else "Taken"
		if free and locked:
			text = "Not recruited yet"
		btn = Ui.button(right, text, func(): main.draft_pick(id), "PrimaryButton")
		btn.disabled = not free or locked
	else:
		btn = Ui.button(right, "Rivals are picking…", func(): pass, "PrimaryButton")
		btn.disabled = true
	btn.custom_minimum_size.y = 44 if compact else 48
	btn.tooltip_text = "Enter"
	if done or my_turn:
		clock_on(btn)
	pulse_targets["tip:pick"] = btn

	if flip >= 0 and flip < shown:
		Ui.pulse(_tiles.get(d["picks"][order[flip]]))
	if revealing:
		get_tree().create_timer(RunClock.DRAFT_REVEAL_SEC).timeout.connect(_reveal_next)


func _reveal_next() -> void:
	if not is_inside_tree() or main.draft == null:
		return
	_flip = main.draft_seen
	main.draft_seen += 1
	Sfx.play("click", -4.0, 0.1)
	rebuild()


## The card flip for a pick just revealed: the seat shows its back (the
## unrevealed look), narrows to an edge, and opens again on the warrior.
func _turn_over(panel: PanelContainer) -> void:
	var face: StyleBox = panel.get_theme_stylebox("panel")
	var content := panel.get_child(0) as Control
	panel.add_theme_stylebox_override("panel", _back_style())
	content.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.tween_callback(func(): panel.pivot_offset = panel.size / 2)
	tw.tween_property(panel, "scale:x", 0.0, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		panel.add_theme_stylebox_override("panel", face)
		content.modulate.a = 1.0)
	tw.tween_property(panel, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A seat card's back: the accent color, as a face-down card.
static func _back_style() -> StyleBox:
	return UiTheme.box(Ui.c("accent"), Ui.c("accent").darkened(0.2), 8, 2, 8, 5)


func _seat_name(seat: String) -> String:
	if seat == Lobby.PLAYER:
		return "You"
	# A live draft names the players in it.
	var names = main.draft.get("names", {}) if main.draft != null else {}
	# A Duo lobby: your partner's seat.
	var partner: bool = main.draft != null and main.draft.get("mate") == seat
	if names is Dictionary and names.has(seat):
		return ("Partner · %s" % names[seat]) if partner else str(names[seat])
	if partner:
		return "Your partner"
	# Rival bots have names of their own (src/data/rivals.js).
	var rival = _rival(seat)
	return str(rival["name"]) if rival != null else "Rival %s" % seat.substr(1)


## A rival bot's {name, style, nemesis?} in this draft, or null.
func _rival(seat: String) -> Variant:
	var rivals = main.draft.get("rivals") if main.draft != null else null
	if main.draft == null or main.draft.has("names") or not (rivals is Dictionary) or not rivals.has(seat):
		return null
	return rivals[seat]


func _seat(row: HBoxContainer, d: Dictionary, i: int, shown: int, done: bool) -> PanelContainer:
	var seat: String = d["order"][i]
	var mine := seat == Lobby.PLAYER
	var now := i == shown and not done
	var panel := Ui.panel()
	var border := Ui.c("accent") if now else (Ui.c("side_a") if mine else Ui.c("line"))
	# A rival picking shows a face-down card, which turns over on the reveal.
	var back := now and not mine
	panel.add_theme_stylebox_override("panel", _back_style() if back else UiTheme.box(Ui.c("card"), border, 8, 2 if (now or mine) else 1, 8, 5))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	var compact: bool = main.compact
	if compact:
		var sb: StyleBox = panel.get_theme_stylebox("panel").duplicate()
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		panel.add_theme_stylebox_override("panel", sb)
	var v := Ui.vbox(panel, 0 if compact else 2)
	var tag := Ui.label(v, "%d · %s" % [i + 1, _seat_name(seat).to_upper()], "Tag", false)
	tag.clip_text = true
	tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var rival = null if mine else _rival(seat)
	if compact:
		var line_c := Ui.hbox(v, 4)
		var text := "Picking…" if now else "—"
		var nem := false
		if rival != null:
			var st: Dictionary = GameData.rival_styles().get(rival.get("style"), {})
			nem = rival.get("nemesis", false)
			if not now:
				text = ("Nemesis" if nem else str(st.get("name", "")))
			panel.tooltip_text = ("%s, your nemesis: beat them to settle the score. " % rival["name"] if nem else "%s: " % str(st.get("name", ""))) + str(st.get("desc", ""))
			if nem and not back:
				var nb: StyleBox = UiTheme.box(Ui.c("card"), Ui.c("loss"), 8, 2, 6, 3)
				panel.add_theme_stylebox_override("panel", nb)
		var l: Label
		if i < shown:
			var w: String = d["picks"][seat]
			line_c.add_child(Ui.token(w, 18))
			l = Ui.label(line_c, GameData.warrior(w)["name"], "Small", false)
		else:
			l = Ui.label(line_c, text, "SmallMuted", false)
			if nem:
				l.add_theme_color_override("font_color", Ui.c("loss"))
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 20
		if back:
			tag.add_theme_color_override("font_color", Ui.c("accent_fg"))
			l.add_theme_color_override("font_color", Ui.c("accent_fg"))
		return panel
	if rival != null:
		var st: Dictionary = GameData.rival_styles().get(rival.get("style"), {})
		var nem: bool = rival.get("nemesis", false)
		var sl := Ui.label(v, ("Nemesis · " if nem else "") + str(st.get("name", "")), "SmallMuted", false)
		sl.clip_text = true
		sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if nem:
			sl.add_theme_color_override("font_color", Ui.c("loss"))
			if not back:
				panel.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("card"), Ui.c("loss"), 8, 2, 8, 5))
		elif back:
			sl.add_theme_color_override("font_color", Ui.c("accent_fg"))
		panel.tooltip_text = ("%s, your nemesis: beat them to settle the score. " % rival["name"] if nem else "") + str(st.get("desc", ""))
	var line := Ui.hbox(v, 6)
	if i < shown:
		var w: String = d["picks"][seat]
		line.add_child(Ui.token(w, 22))
		var n := Ui.label(line, GameData.warrior(w)["name"], "Small", false)
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var l := Ui.label(line, "Picking…" if now else "—", "SmallMuted", false)
		if back:
			tag.add_theme_color_override("font_color", Ui.c("accent_fg"))
			l.add_theme_color_override("font_color", Ui.c("accent_fg"))
	return panel


## A warrior on offer that you haven't recruited (and nobody has taken).
func _locked(d: Dictionary, id: String) -> bool:
	return d.get("locked", []).has(id)


func _tile(grid: GridContainer, id: String, taken_by: String, compact: bool) -> void:
	var tile := ClickCard.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.selected = id == main.title_pick
	var locked := taken_by == "" and _locked(main.draft, id)
	tile.dimmed = (taken_by != "" and taken_by != Lobby.PLAYER) or locked
	grid.add_child(tile)
	_tiles[id] = tile
	if compact:
		tile.set_padding(4, 4)
	var v := Ui.vbox(tile, 2 if compact else 4)
	var c := CenterContainer.new()
	v.add_child(c)
	var token := Ui.token(id, 26 if compact else 40)
	if tile.dimmed:
		token.modulate.a = 0.45
	c.add_child(token)
	var n := Ui.label(v, GameData.warrior(id)["name"], "Small" if compact else "H3", false)
	if not compact:
		n.add_theme_font_size_override("font_size", 15)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var tag := "Yours" if taken_by == Lobby.PLAYER else (("Taken · " + _seat_name(taken_by)) if taken_by != "" else "Available")
	if compact and taken_by != "" and taken_by != Lobby.PLAYER:
		tag = _seat_name(taken_by) if _rival(taken_by) != null else "R" + taken_by.substr(1)
	if locked:
		tag = "Locked" if compact else "Not recruited"
	if tag == "Available":
		tag = " "
	tile.tooltip_text = "%s: %s" % [GameData.warrior(id)["name"], tag if tag != " " else "available"]
	var t := Ui.label(v, tag, "Tag", false)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if taken_by == Lobby.PLAYER:
		t.add_theme_color_override("font_color", Ui.c("win"))
	tile.pressed.connect(func():
		if main.title_pick != id:
			main.title_pick = id
			rebuild())


func _detail(body: VBoxContainer, id: String) -> void:
	var w := GameData.warrior(id)
	var head := Ui.hbox(body, 12)
	head.add_child(Ui.figure(id, Vector2(110, 170)))
	var names := Ui.expand(Ui.vbox(head, 2))
	Ui.label(names, w["name"], "H1")
	Ui.label(names, str(w["era"]).to_upper(), "Tag")
	Ui.label(names, w["blurb"], "Small")
	if Ui.record_text(main.records, id) != "":
		Ui.rich(names, Ui.record_text(main.records, id), 13)
	Ui.label(body, "Passive · " + w["passive"]["name"], "H3")
	Ui.label(body, w["passive"]["desc"], "SmallMuted")
	if _locked(main.draft, id):
		Ui.recruit_note(body, main.profile, id, "Rivals can still draft them.")
	var kit: Dictionary = GameData.alt_kits()[id]["kit"] if main.kit_for(id) != null and _kits_allowed() else w["startingKit"]
	var kit_names: Array = kit.values().map(func(i): return str(GameData.item(i)["name"]))
	Ui.rich(body, "[b]Starts with[/b] %s" % Ui.muted(Ui.esc(", ".join(kit_names))), 15)
	_kit_choice(body, id)


## Phone: the picked warrior in a few lines beside their figure, sized to
## fit without scrolling: name, passive, starting kit, then mastery.
func _detail_compact(body: VBoxContainer, id: String) -> void:
	var w := GameData.warrior(id)
	var locked := _locked(main.draft, id)
	var row := Ui.hbox(body, 10)
	var fig := Vector2(64, 104)
	var st := Ui.figure(id, fig)
	st.tooltip_text = "%s. %s" % [str(w["era"]), w["blurb"]]
	if locked:
		# Not recruited: a silhouette, over a backdrop of its own.
		var back := FightStage.new()
		back.custom_minimum_size = fig
		back.show_backdrop(FightStage.iconic_build(id))
		row.add_child(back)
		st.show_figure(FightStage.iconic_build(id))
		st.material = FightStage.silhouette_material()
		st.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.add_child(st)
	else:
		st.start_idle()
		row.add_child(st)
	var info := Ui.expand(Ui.vbox(row, 1))
	var name_row := Ui.hbox(info, 8)
	Ui.label(name_row, w["name"], "H3", false)
	var era := Ui.label(name_row, str(w["era"]).to_upper(), "Tag", false)
	era.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	era.clip_text = true
	era.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	era.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	era.custom_minimum_size.x = 20
	Ui.rich(info, "[b]%s[/b] · %s" % [Ui.esc(w["passive"]["name"]), Ui.muted(Ui.esc(w["passive"]["desc"]))], 12)
	var kit: Dictionary = GameData.alt_kits()[id]["kit"] if main.kit_for(id) != null and _kits_allowed() else w["startingKit"]
	var names: Array = kit.values().map(func(i): return str(GameData.item(i)["name"]))
	Ui.rich(info, "[b]Starts with[/b] %s" % Ui.muted(Ui.esc(", ".join(names))), 12)
	if locked:
		var p := Unlocks.recruit_progress(main.profile, id)
		Ui.rich(info, "[color=%s][b]Not recruited[/b] (%d of %d wins).[/color] %s" % [Ui.hex("gold"), int(p["wins"]), int(p["need"]),
			Ui.muted("Rivals can still draft them.")], 12)
		return
	_kit_choice(info, id, true)


## Your own runs may start with a warrior's alternate kit; the daily and a
## live lobby are the same for everyone.
func _kits_allowed() -> bool:
	return main.draft != null and main.draft.get("daily") == null and not main.draft.has("live")


## Mastery and the alternate kit: a choice between the two kits once it's
## unlocked (Main.set_kit), else how far there is to go.
func _kit_choice(parent: Node, id: String, short := false) -> void:
	if not GameData.alt_kits().has(id) or _locked(main.draft, id):
		return
	var alt: Dictionary = GameData.alt_kits()[id]
	if short:
		# Phone: one line, the rest in its tooltip; the choice once it's open.
		var l := Ui.label(parent, Mastery.progress_text(main.records, id).get_slice(":", 0), "SmallMuted")
		l.add_theme_font_size_override("font_size", 12)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.tooltip_text = "%s\nMastery %d unlocks a second kit: %s." % [Mastery.progress_text(main.records, id), int(GameData.mastery()["kitLevel"]), alt["name"]]
		if Mastery.alt_kit_open(main.records, id) and _kits_allowed():
			var seg := Ui.segmented(parent, [["Usual kit", "usual"], [alt["name"], "alt"]], "alt" if main.kit_for(id) != null else "usual",
				func(key): main.set_kit(id, key == "alt"))
			seg.tooltip_text = alt["note"]
		return
	Ui.label(parent, Mastery.progress_text(main.records, id), "SmallMuted")
	if not Mastery.alt_kit_open(main.records, id):
		Ui.rich(parent, "%s[b]%s[/b]" % [Ui.muted("Mastery %d unlocks a second kit: " % int(GameData.mastery()["kitLevel"])), Ui.esc(alt["name"])], 13)
		return
	if not _kits_allowed():
		Ui.label(parent, "The daily and live lobbies start with the usual kit.", "SmallMuted")
		return
	var seg := Ui.segmented(parent, [["Usual kit", "usual"], [alt["name"], "alt"]], "alt" if main.kit_for(id) != null else "usual",
		func(key): main.set_kit(id, key == "alt"))
	seg.tooltip_text = alt["note"]
	if main.kit_for(id) != null:
		var items: Array = alt["kit"].values().map(func(i): return Ui.esc(GameData.item(i)["name"]))
		Ui.rich(parent, "%s %s" % [", ".join(items), Ui.muted("· " + str(alt["note"]))], 12)


func on_key(k: Key) -> bool:
	var d = main.draft
	if d == null:
		return false
	var i := _ids.find(main.title_pick)
	match k:
		KEY_LEFT, KEY_UP:
			main.title_pick = _ids[(i - 1 + _ids.size()) % _ids.size()]
			rebuild()
		KEY_RIGHT, KEY_DOWN:
			main.title_pick = _ids[(i + 1) % _ids.size()]
			rebuild()
		KEY_ENTER, KEY_KP_ENTER:
			var revealing: bool = main.draft_seen < int(d["turn"])
			if revealing:
				return false
			if Lobby.is_done(d):
				main.start_drafted_run()
			elif Lobby.pickable(d).has(main.title_pick):
				main.draft_pick(main.title_pick)
		_:
			return false
	return true
