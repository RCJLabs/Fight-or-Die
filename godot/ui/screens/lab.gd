extends Screen
## Settle the debate: any two warriors, each in their historical kit, a
## fresh bot draft per fight from round 3, 6 or 9, or one build from a build
## code; on any battlefield; run 100 to 5,000 times (Matchup.debate_job).
## The result: who wins and whether it's inside the noise, how the fights
## were won, a fight of each kind to watch, and a debate code (Replay) that
## gives anyone the same fights. Fights run in slices of about
## FRAME_BUDGET_USEC per frame (web exports are single-threaded), with
## progress and Cancel. Keys: Enter run, S swap sides, Esc back.

const FRAME_BUDGET_USEC := 8000
const ROUNDS := [3, 6, 9]

var _job: MatchupJob = null
var _job_spec := {}
var _progress: ProgressBar
var _progress_label: Label
## Phone: the full-screen warrior picker, while open.
var _picker: Control = null


func build() -> void:
	var L: Dictionary = main.lab
	var running := _job != null
	var compact: bool = main.compact
	var cols := Ui.hbox(Ui.margin(self, main.pad()), 12 if compact else 20)

	var left: VBoxContainer
	var bottom: VBoxContainer  # where Run and the progress go
	if compact:
		# Scrolls on a phone; the results keep the right side.
		var holder := Ui.vbox(cols, 0)
		holder.custom_minimum_size.x = 400
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left = Ui.scroll(holder, 8)
		bottom = Ui.vbox(holder, 6)
	else:
		# The settings scroll if they must; Run stays put under them.
		var holder := Ui.vbox(cols, 12)
		holder.custom_minimum_size.x = 500
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left = Ui.scroll(holder, 12)
		left.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
		bottom = Ui.vbox(holder, 6)
	var title := Ui.hbox(left, 8)
	Ui.label(title, "Settle the debate", "H1", false)
	Ui.spacer(title)
	var open_b := Ui.button(title, "Open a debate code", _open_dialog, "SmallButton")
	open_b.disabled = running
	open_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not compact:
		Ui.label(left, "Who would actually win? The same engine as the game, run many times. Historical kits differ in value; drafts give both sides the same gold.", "SmallMuted")

	var sides := Ui.hbox(left, 8)
	_side_card(Ui.expand(Ui.vbox(sides, 6)), "a", running)
	var mid := CenterContainer.new()
	sides.add_child(mid)
	var swap := Ui.button(mid, "⇄", _swap, "SmallButton")
	swap.tooltip_text = "Swap sides (S)"
	swap.disabled = running
	_side_card(Ui.expand(Ui.vbox(sides, 6)), "b", running)

	var opts := Ui.hbox(left, 10)
	if _drafts():
		Ui.label(opts, "Drafts from", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_seg(opts, ROUNDS.map(func(r): return ["Round %d" % r, r, "Bot drafts with round-%d gold" % r]), L["round"], "round", running)
	Ui.spacer(opts)
	var fields: Array = [["Open field", null]]
	for id in GameData.arena_ids():
		if id != "open-field":
			fields.append([GameData.arenas()[id]["name"], id])
	var field := Ui.option(opts, fields, L["arena"], func(v): _set_option("arena", v))
	field.disabled = running
	field.tooltip_text = "Battlefield" + ("" if L["arena"] == null else ": " + str(GameData.arenas()[L["arena"]].get("desc", "")))

	var row := Ui.hbox(bottom, 10)
	var counts := [100, 1000] if _drafts() else [100, 1000, 5000]
	_seg(row, counts.map(func(n): return [Ui.thousands(n), n]), L["n"], "n", running)
	Ui.spacer(row)
	var run_b := Ui.button(row, "Run %s fights" % Ui.thousands(L["n"]), _start, "PrimaryButton")
	run_b.disabled = running or not _ready_to_run()
	run_b.tooltip_text = "Enter" if _ready_to_run() else "Paste a build code for each side set to Build"
	if running:
		var prog := Ui.hbox(bottom, 10)
		_progress = ProgressBar.new()
		_progress.show_percentage = false
		_progress.custom_minimum_size = Vector2(0, 12)
		_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_progress.max_value = _job.n
		_progress.value = _job.fights_done()
		prog.add_child(_progress)
		_progress_label = Ui.label(prog, "", "SmallMuted", false)
		_update_progress()
		Ui.button(prog, "Cancel", _cancel, "SmallButton")

	var right := Ui.expand(Ui.vbox(cols, 0))
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card := Ui.card(right, "Card", 0)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body := Ui.scroll(card, 12)
	if L["result"] != null:
		_results(body, L["result"])
	else:
		Ui.label(body, "The verdict", "H2")
		Ui.label(body, "Running…" if running else "Pick two sides and run the debate.", "Muted")


func _seg(parent: Node, items: Array, selected, key: String, running: bool) -> void:
	var s := Ui.segmented(parent, items, selected, func(v): _set_option(key, v))
	for b in s.get_children():
		b.disabled = running


## Whether either side fights with fresh drafts.
func _drafts() -> bool:
	return main.lab["src_a"] == "drafts" or main.lab["src_b"] == "drafts"


func _ready_to_run() -> bool:
	var L: Dictionary = main.lab
	for key in ["a", "b"]:
		if L["src_" + key] == "build" and L["build_" + key] == null:
			return false
	return true


## The warrior a side shows: its build's, for a build.
func _warrior(key: String) -> String:
	var L: Dictionary = main.lab
	if L["src_" + key] == "build" and L["build_" + key] != null:
		return L["build_" + key]["build"]["warriorId"]
	return L[key]


func _source_seg(box: VBoxContainer, key: String, running: bool) -> void:
	_seg(box, [["Kit", "kit", "Their historical kit, every fight"],
		["Drafts", "drafts", "A fresh bot draft every fight, the same gold for both sides"],
		["Build", "build", "One build from a build code (Copy build code in the shop)"]], main.lab["src_" + key], "src_" + key, running)


func _side_card(box: VBoxContainer, key: String, running: bool) -> void:
	var L: Dictionary = main.lab
	if main.compact:
		_side_card_compact(box, key, running)
		return
	var card := Ui.card(box, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var head := Ui.hbox(card, 8)
	head.add_child(Ui.token(_warrior(key), 32))
	var names := Ui.vbox(head, 0)
	Ui.label(names, "SIDE " + key.to_upper(), "Tag", false)
	Ui.label(names, _side_label(key), "H3", false)
	_source_seg(card, key, running)
	if L["src_" + key] == "build":
		_build_lines(card, key, running)
		return
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 4)
	card.add_child(grid)
	for id in GameData.warrior_ids():
		var b := Button.new()
		b.theme_type_variation = "NavButton"
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = GameData.warrior(id)["name"]
		var d := 30
		b.custom_minimum_size = Vector2(d, d)
		b.disabled = running or id == L[key]
		# A drag that starts on a warrior scrolls the settings (Ui.button).
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		var t := Ui.token(id, d - 6)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.modulate.a = 1.0 if id == L[key] else 0.55
		b.add_child(t)
		t.position = Vector2(3, 3)
		b.pressed.connect(func():
			if not Ui.was_drag():
				_set_option(key, id))
		grid.add_child(b)
	_kit_lines(card, key)


## Phone: the side as one card; tapping it opens the warrior picker (or,
## for a build, the build code dialog).
func _side_card_compact(box: VBoxContainer, key: String, running: bool) -> void:
	var L: Dictionary = main.lab
	_source_seg(box, key, running)
	var tile := ClickCard.new()
	tile.set_padding(10, 8)
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.dimmed = running
	box.add_child(tile)
	var card := Ui.vbox(tile, 6)
	var head := Ui.hbox(card, 8)
	head.add_child(Ui.token(_warrior(key), 36))
	var names := Ui.expand(Ui.vbox(head, 0))
	Ui.label(names, "SIDE %s · CHANGE ▾" % key.to_upper(), "Tag", false)
	var n := Ui.label(names, _side_label(key), "H3", false)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	if L["src_" + key] == "build":
		if L["build_" + key] != null:
			Ui.label(card, _gear_text(L["build_" + key]["build"]), "SmallMuted")
		else:
			Ui.label(card, "Tap to paste a build code.", "SmallMuted")
		if not running:
			tile.pressed.connect(func(): _build_dialog(key))
		return
	_kit_lines(card, key)
	if not running:
		tile.pressed.connect(func():
			_picker = Ui.warrior_picker(self, "Side %s" % key.to_upper(), L[key], func(id): _set_option(key, id)))


func close_overlay() -> bool:
	if _picker == null or not is_instance_valid(_picker) or _picker.is_queued_for_deletion():
		return false
	_picker.queue_free()
	_picker = null
	return true


## The side's name: a build's own, or its warrior's.
func _side_label(key: String) -> String:
	var L: Dictionary = main.lab
	var b = L["build_" + key] if L["src_" + key] == "build" else null
	if b != null and b.get("name") != null:
		return b["name"]
	return GameData.warrior(_warrior(key))["name"]


func _gear_text(build: Dictionary) -> String:
	var gear: Array = []
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = build["loadout"].get(slot)
		if e != null:
			gear.append(GameData.item(e["id"])["name"] + ("" if int(e["q"]) <= 1 else " " + "★".repeat(int(e["q"]))))
	return ", ".join(gear)


## The side's kit (kit), what it draws from (drafts).
func _kit_lines(card: VBoxContainer, key: String) -> void:
	var L: Dictionary = main.lab
	if L["src_" + key] == "kit":
		var build := Builds.iconic_build(L[key])
		var kit := Ui.label(card, _gear_text(build), "SmallMuted")
		kit.tooltip_text = "Kit value: %dg" % Matchup.build_value(build)
		kit.mouse_filter = Control.MOUSE_FILTER_PASS
		Ui.label(card, "Kit value %dg" % Matchup.build_value(build), "Gold")
	else:
		Ui.label(card, "A fresh round-%d bot draft every fight" % int(L["round"]), "SmallMuted")


## A build side: the build, and buttons to change it.
func _build_lines(card: VBoxContainer, key: String, running: bool) -> void:
	var L: Dictionary = main.lab
	var b = L["build_" + key]
	if b != null:
		Ui.label(card, _gear_text(b["build"]), "SmallMuted")
		Ui.label(card, "Build value %dg" % Matchup.build_value(b["build"]), "Gold")
	else:
		Ui.label(card, "Paste a build code: Copy build code, in the shop or at a run's end, gives you one.", "SmallMuted")
	var row := Ui.hbox(card, 6)
	Ui.button(row, "Paste a build code", func(): _build_dialog(key), "SmallButton").disabled = running
	if main.run != null:
		var mine := Ui.button(row, "My run's build", func(): _use_code(key, main.build_code()), "SmallButton")
		mine.disabled = running
		mine.tooltip_text = "The build you have now, in your run"


## Sets a build side from a build code. Returns "" or why it can't.
func _use_code(key: String, code: String) -> String:
	var d := Replay.decode_build(code)
	if not d["ok"]:
		return d["error"]
	var side := {"from": "build", "build": d["entry"]["build"]}
	if d["entry"]["name"] != null:
		side["name"] = d["entry"]["name"]
	main.lab["build_" + key] = side
	main.lab["result"] = null
	if not d["sameRules"]:
		main.toast("That build code is from another version of the game: its gear may work differently now.")
	rebuild()
	return ""


func _build_dialog(key: String) -> void:
	_code_dialog("Side %s: a build" % key.to_upper(), "Paste a build code. Copy build code, in the shop or at a run's end, gives you one; so does a friend's Duel code.",
		Replay.build_prefix(), "Use", func(code): return _use_code(key, code))


func _open_dialog() -> void:
	_code_dialog("Open a debate code", "Paste a debate code. Anyone who opens it gets the same fights and the same answer.",
		Replay.DEBATE_PREFIX, "Run it", main.open_debate_code)


## A dialog with one code field. on_ok(code) returns "" or the error to show.
func _code_dialog(title: String, about_text: String, prefix: String, ok_text: String, on_ok: Callable) -> void:
	var d := ConfirmationDialog.new()
	d.title = title
	d.ok_button_text = ok_text
	d.dialog_hide_on_ok = false
	d.min_size = Vector2i(520 if not main.compact else 360, 0)
	var v := Ui.dialog_body(d, 8)
	var about := Label.new()
	about.text = about_text
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 300
	v.add_child(about)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = prefix + "…"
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
	if clip.begins_with(prefix):
		field.text = clip
	var go := func(_t = ""):
		var e: String = on_ok.call(field.text)
		if e != "":
			err.text = e
			err.visible = true
		elif is_instance_valid(d):
			d.queue_free()
	d.confirmed.connect(go)
	field.text_submitted.connect(go)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()
	field.grab_focus.call_deferred()


func _set_option(key: String, value) -> void:
	var L: Dictionary = main.lab
	L[key] = value
	if _drafts() and L["n"] > 1000:
		L["n"] = 1000
	L["result"] = null
	rebuild()


func _swap() -> void:
	var L: Dictionary = main.lab
	for k in ["", "src_", "build_"]:
		var a = L[k + "a"]
		L[k + "a"] = L[k + "b"]
		L[k + "b"] = a
	L["result"] = null
	rebuild()


## The debate the screen is set to (Matchup.debate_job's spec), with a new seed.
func _spec() -> Dictionary:
	var L: Dictionary = main.lab
	var side := func(key: String) -> Dictionary:
		var src: String = L["src_" + key]
		return L["build_" + key] if src == "build" else {"from": src, "warrior": L[key]}
	return {"a": side.call("a"), "b": side.call("b"), "round": int(L["round"]), "arena": L["arena"],
		"n": int(L["n"]), "seed": "lab:%s" % Main.new_seed()}


func _start() -> void:
	if _job != null or not _ready_to_run():
		return
	start_spec(_spec())


## Runs a debate (from the screen or a debate code, Main.open_debate_code),
## and sets the screen up as it was.
func start_spec(spec: Dictionary) -> void:
	var L: Dictionary = main.lab
	for key in ["a", "b"]:
		var s: Dictionary = spec[key]
		L["src_" + key] = s["from"]
		if s["from"] == "build":
			L["build_" + key] = s
		else:
			L[key] = s["warrior"]
	L["round"] = int(spec["round"])
	L["arena"] = spec["arena"]
	L["n"] = int(spec["n"])
	_job = Matchup.debate_job(spec)
	_job_spec = spec
	L["result"] = null
	rebuild()


func _cancel() -> void:
	_job = null
	rebuild()
	main.toast("Debate cancelled.")


func _process(_delta: float) -> void:
	if _job == null:
		return
	var t0 := Time.get_ticks_usec()
	while not _job.is_done() and Time.get_ticks_usec() - t0 < FRAME_BUDGET_USEC:
		_job.step(1)
	if _job.is_done():
		finish_job()
	else:
		_update_progress()


## Stores the finished job's result and shows it. (Also lets tests finish a run synchronously.)
func finish_job() -> void:
	while not _job.is_done():
		_job.step(64)
	var res := _job.result()
	res["spec"] = _job_spec
	main.lab["result"] = res
	_job = null
	rebuild()


func is_running() -> bool:
	return _job != null


func _update_progress() -> void:
	if _progress == null or _job == null:
		return
	_progress.value = _job.fights_done()
	_progress_label.text = "%s / %s" % [Ui.thousands(_job.fights_done()), Ui.thousands(_job.n)]


## Each side's name in a result: a build's own, or its warrior's, with A
## and B on a mirror match.
static func side_names(spec: Dictionary) -> Dictionary:
	var out := {}
	for key in ["a", "b"]:
		var s: Dictionary = spec[key]
		out[key] = s["name"] if s.get("name") != null else GameData.warrior(Matchup.side_warrior(s))["name"]
	if out["a"] == out["b"]:
		out["a"] += " A"
		out["b"] += " B"
	return out


func _source_words(s: Dictionary, round: int) -> String:
	match s["from"]:
		"kit":
			return "historical kit"
		"drafts":
			return "round-%d drafts" % round
	return "a build"


func _results(box: VBoxContainer, R: Dictionary) -> void:
	var spec: Dictionary = R["spec"]
	var names := side_names(spec)
	var name_a: String = names["a"]
	var name_b: String = names["b"]
	var n: int = R["n"]
	var pa := Ui.pct(R["wins"]["a"], n)
	var pb := Ui.pct(R["wins"]["b"], n)
	var pd := maxi(0, 100 - pa - pb)
	var setup := "%s vs %s · %s · %s fights" % [_source_words(spec["a"], spec["round"]),
		_source_words(spec["b"], spec["round"]), "open field" if spec["arena"] == null else GameData.arenas()[spec["arena"]]["name"].to_lower(), Ui.thousands(n)]
	Ui.label(box, setup.to_upper(), "Tag")

	var head := Ui.hbox(box, 16)
	for part in [[Matchup.side_warrior(spec["a"]), name_a, pa, "side_a", false], [Matchup.side_warrior(spec["b"]), name_b, pb, "side_b", true]]:
		var side := Ui.expand(Ui.hbox(head, 12))
		if part[4]:
			Ui.spacer(side)
		var t := Ui.token(part[0], 48)
		var v := Ui.vbox(side, 0)
		var pct := Ui.label(v, "%d%%" % part[2], "Display", false)
		pct.add_theme_color_override("font_color", Ui.c(part[3]))
		Ui.label(v, part[1], "H3", false)
		if part[4]:
			pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			side.add_child(t)
		else:
			side.add_child(t)
			side.move_child(t, 0)

	var bar := Ui.hbox(box, 0)
	bar.custom_minimum_size.y = 26
	for part in [[pa, UiTheme.BAR_A, true], [pd, UiTheme.BAR_DRAW, false], [pb, UiTheme.BAR_B, true]]:
		if part[0] <= 0:
			continue
		var seg := Ui.panel()
		seg.add_theme_stylebox_override("panel", UiTheme.box(part[1], Color.TRANSPARENT, 0, 0, 0, 0))
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.size_flags_stretch_ratio = part[0]
		bar.add_child(seg)
		if part[2]:
			var l := Ui.label(seg, "%d%%" % part[0], "Small", false)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_color_override("font_color", Color.WHITE)
			l.clip_text = true
	if pd > 0:
		Ui.label(box, "Draws %d%%" % pd, "SmallMuted")

	var v := Matchup.verdict(R)
	var margin := "±%s" % Ui.to_fixed(v["margin"], 1)
	if v["leader"] != null:
		var lead: String = v["leader"]
		var share: float = v["pct"] if lead == "a" else 100.0 - v["pct"]
		Ui.rich(box, "[b][color=%s]%s[/color] wins the debate.[/b] %s" % [Ui.hex("side_" + lead), Ui.esc(names[lead]),
			Ui.muted("%s%% of the fights someone won, %s points (95%% sure)." % [Ui.to_fixed(share, 1), margin])], 17)
	else:
		Ui.rich(box, "[b]Too close to call.[/b] %s" % Ui.muted("%s%%–%s%% of the fights someone won is inside the %s point margin: run more fights, or call it even." % [
			Ui.to_fixed(v["pct"], 1), Ui.to_fixed(100.0 - v["pct"], 1), margin]), 17)

	var stats := Ui.panel()
	stats.theme_type_variation = "Inset"
	box.add_child(stats)
	# Tighter on a phone, so the result fits its card.
	var fs := 13 if main.compact else 14
	var sv := Ui.vbox(stats, 2 if main.compact else 6)
	var endings: Array = []
	for m in R["methods"]:
		endings.append("%s %d%%" % [m, Ui.pct(R["methods"][m], n)])
	var bands: Array = R["bands"]
	var all_ticks := 0
	for t in bands:
		all_ticks += int(t)
	var ranges: Array = []
	var labels: Array = GameData.const_value("BAND_LABELS")
	for k in bands.size():
		ranges.append("%s %d%%" % [labels[k], Ui.pct(bands[k], all_ticks)])
	Ui.rich(sv, Ui.muted("Average fight:") + " %s ticks · " % Ui.to_fixed(R["avgTicks"], 1) + Ui.muted("Endings:") + " " + Ui.esc(" · ".join(endings)), fs)
	Ui.rich(sv, Ui.muted("Time at range:") + " " + Ui.esc(" · ".join(ranges)), fs)
	for key in ["a", "b"]:
		var who := "[color=%s]%s[/color]" % [Ui.hex("side_" + key), Ui.esc(names[key])]
		Ui.rich(sv, "%s %s %s" % [who, Ui.muted("damage by:"), Ui.esc(_damage(R, key))], fs)
		var extra := ""
		if int(R["comebacks"][key]) > 0:
			extra = " · %s" % Ui.muted("%d comeback%s from %d+ blood behind" % [int(R["comebacks"][key]), "" if int(R["comebacks"][key]) == 1 else "s", Report.COMEBACK])
		Ui.rich(sv, "%s %s %s%s" % [who, Ui.muted("kills with:"), Ui.esc(_killers(R, key)), extra], fs)

	var watch := Ui.hbox(box, 8)
	Ui.label(watch, "Watch", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ex: Dictionary = R["examples"]
	for key in ["a", "b"]:
		if ex[key] != null:
			var b := Ui.button(watch, "%s wins" % names[key], _watch.bind(R, int(ex[key])), "SmallButton")
			b.tooltip_text = "The first of their wins (fight %d)" % (int(ex[key]) + 1)
	if ex["close"] != null and ex["close"] != ex["a"] and ex["close"] != ex["b"]:
		var c := Ui.button(watch, "The closest", _watch.bind(R, int(ex["close"])), "SmallButton")
		c.tooltip_text = "The win its winner came out of with the least blood (fight %d)" % (int(ex["close"]) + 1)
	var shares := Ui.hbox(box, 8)
	var share := Ui.button(shares, "Copy debate code", func(): copy_code(R), "SmallButton")
	share.tooltip_text = "Anyone who opens it gets the same %s fights" % Ui.thousands(n)
	var card := Ui.button(shares, "Save a share card", func(): share_card(R), "SmallButton")
	card.tooltip_text = "A picture of the verdict, with the debate code on it (the code is copied too)"


## Plays fight i of a result on the fight screen (Main.watch_code); Back
## comes back here.
func _watch(R: Dictionary, i: int) -> void:
	main.watch_code(fight_code(R, i))


## Fight i of a debate result as a fight code.
static func fight_code(R: Dictionary, i: int) -> String:
	var spec: Dictionary = R["spec"]
	var job := Matchup.debate_job(spec)
	var builds := job.builds_at(i)
	var drafted: bool = spec["a"]["from"] == "drafts" or spec["b"]["from"] == "drafts"
	return Replay.encode_fight({"a": builds[0], "b": builds[1], "seed": "%s:%d" % [job.seed_s, i], "arena": spec["arena"],
		"names": side_names(spec), "round": int(spec["round"]) if drafted else null})


## The verdict as a picture (ShareCard): both fighters, the split, the code.
func share_card(R: Dictionary) -> void:
	var spec: Dictionary = R["spec"]
	var names := side_names(spec)
	var n: int = R["n"]
	var v := Matchup.verdict(R)
	var pa := Ui.pct(R["wins"]["a"], n)
	var pb := Ui.pct(R["wins"]["b"], n)
	var headline := "Too close to call"
	var col := Ui.c("fg")
	if v["leader"] != null:
		headline = "%s wins the debate" % names[v["leader"]]
		col = Ui.c("side_" + v["leader"])
	var builds := Matchup.debate_job(spec).builds_at(0)
	ShareCard.share(main, {
		"tag": "Settle the debate · %s fights · %s" % [Ui.thousands(n), "open field" if spec["arena"] == null else GameData.arenas()[spec["arena"]]["name"].to_lower()],
		"headline": headline, "head_color": col,
		"lines": ["%s %d%%  ·  %s %d%%" % [names["a"], pa, names["b"], pb],
			"±%s points, 95%% sure" % Ui.to_fixed(v["margin"], 1)],
		"builds": [builds[0], builds[1]],
		"scene": "noon" if spec["arena"] == null else FightStage.home_scene(builds[0]["warriorId"]),
		"code": Replay.encode_debate(spec), "code_hint": "Settle the debate → paste:", "file": "debate"})


func copy_code(R: Dictionary) -> void:
	DisplayServer.clipboard_set(Replay.encode_debate(R["spec"]))
	main.toast("Debate code copied. Anyone who opens it in Settle the debate gets the same fights.")


## "Weapon 41% · ..." by share of the side's damage, the top four.
func _damage(R: Dictionary, side: String) -> String:
	var by: Dictionary = R["damage"][side]
	var total := 0
	for id in by:
		total += int(by[id])
	return " · ".join(_ranked(by).slice(0, 4).map(func(e): return "%s %d%%" % [GameData.item(e[0])["name"], Ui.pct(e[1], total)])) if total > 0 else "none"


## "Item count · ..." by count, highest first; ties keep first-seen order.
func _killers(R: Dictionary, side: String) -> String:
	var parts: Array = _ranked(R["killers"][side]).map(func(e): return "%s %d" % [GameData.item(e[0])["name"], e[1]])
	return " · ".join(parts) if not parts.is_empty() else "none"


## [[id, count], ...] by count, highest first; ties keep first-seen order.
static func _ranked(counts: Dictionary) -> Array:
	var entries: Array = []
	var idx := 0
	for id in counts:
		entries.append([id, counts[id], idx])
		idx += 1
	entries.sort_custom(func(x, y): return x[1] > y[1] if x[1] != y[1] else x[2] < y[2])
	return entries


func on_key(k: Key) -> bool:
	match k:
		KEY_ENTER, KEY_KP_ENTER:
			if _job == null:
				_start()
		KEY_S:
			if _job == null:
				_swap()
		_:
			return false
	return true
