extends Screen
## Matchup lab: any two warriors, historical kits or equal-budget drafts,
## run 100 to 5,000 times. Fights run in slices of about FRAME_BUDGET_USEC
## per frame (web exports are single-threaded), with progress and Cancel.
## Keys: Enter run, S swap sides, Esc back.

const FRAME_BUDGET_USEC := 8000

var _job: MatchupJob = null
var _job_setup := {}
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
		left = Ui.vbox(cols, 12)
		left.custom_minimum_size.x = 470
		bottom = left
	Ui.label(left, "Matchup lab", "H1")
	if not compact:
		Ui.label(left, "The same engine as the game, run many times. Historical kits differ in value, so plate-heavy kits have an edge; equal budget compares warriors for the same gold.", "SmallMuted")
	_seg(left, [["Historical kits", "iconic", "Each warrior in their standard kit"],
		["Equal budget", "drafted", "A fresh bot draft per fight with round-%d gold" % Main.LAB_ROUND]], L["mode"], "mode", running)

	var sides := Ui.hbox(left, 8)
	_side_card(Ui.expand(Ui.vbox(sides, 0)), "a", running)
	var mid := CenterContainer.new()
	sides.add_child(mid)
	var swap := Ui.button(mid, "⇄", _swap, "SmallButton")
	swap.tooltip_text = "Swap sides (S)"
	swap.disabled = running
	_side_card(Ui.expand(Ui.vbox(sides, 0)), "b", running)

	var row := Ui.hbox(bottom, 10)
	var counts := [100, 1000] if L["mode"] == "drafted" else [100, 1000, 5000]
	_seg(row, counts.map(func(n): return [Ui.thousands(n), n]), L["n"], "n", running)
	Ui.spacer(row)
	var run_b := Ui.button(row, "Run %s fights" % Ui.thousands(L["n"]), _start, "PrimaryButton")
	run_b.disabled = running
	run_b.tooltip_text = "Enter"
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
		Ui.label(body, "Results", "H2")
		Ui.label(body, "Running…" if running else "Pick two warriors and run the matchup.", "Muted")


func _seg(parent: Node, items: Array, selected, key: String, running: bool) -> void:
	var s := Ui.segmented(parent, items, selected, func(v): _set_option(key, v))
	for b in s.get_children():
		b.disabled = running


func _side_card(box: VBoxContainer, key: String, running: bool) -> void:
	var L: Dictionary = main.lab
	if main.compact:
		_side_card_compact(box, key, running)
		return
	var card := Ui.card(box, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var head := Ui.hbox(card, 8)
	head.add_child(Ui.token(L[key], 32))
	var names := Ui.vbox(head, 0)
	Ui.label(names, "SIDE " + key.to_upper(), "Tag", false)
	Ui.label(names, GameData.warrior(L[key])["name"], "H3", false)
	var grid := GridContainer.new()
	grid.columns = 3 if main.compact else 6
	grid.add_theme_constant_override("h_separation", 4)
	card.add_child(grid)
	for id in GameData.warrior_ids():
		var b := Button.new()
		b.theme_type_variation = "NavButton"
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = GameData.warrior(id)["name"]
		var d := 38 if main.compact else 30
		b.custom_minimum_size = Vector2(d, d)
		b.disabled = running or id == L[key]
		var t := Ui.token(id, d - 6)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.modulate.a = 1.0 if id == L[key] else 0.55
		b.add_child(t)
		t.position = Vector2(3, 3)
		b.pressed.connect(func(): _set_option(key, id))
		grid.add_child(b)
	_kit_lines(card, key)


## Phone: the side as one card; tapping it opens the warrior picker.
func _side_card_compact(box: VBoxContainer, key: String, running: bool) -> void:
	var L: Dictionary = main.lab
	var tile := ClickCard.new()
	tile.set_padding(10, 8)
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.dimmed = running
	box.add_child(tile)
	var card := Ui.vbox(tile, 6)
	var head := Ui.hbox(card, 8)
	head.add_child(Ui.token(L[key], 36))
	var names := Ui.expand(Ui.vbox(head, 0))
	Ui.label(names, "SIDE %s · CHANGE ▾" % key.to_upper(), "Tag", false)
	var n := Ui.label(names, GameData.warrior(L[key])["name"], "H3", false)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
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


## The side's kit (historical mode) or what it draws from (equal budget).
func _kit_lines(card: VBoxContainer, key: String) -> void:
	var L: Dictionary = main.lab
	if L["mode"] == "iconic":
		var build := Builds.iconic_build(L[key])
		var gear: Array = []
		for slot in GameData.const_value("GEAR_SLOTS"):
			var e = build["loadout"].get(slot)
			if e != null:
				gear.append(GameData.item(e["id"])["name"])
		var kit := Ui.label(card, ", ".join(gear), "SmallMuted")
		kit.tooltip_text = "Kit value: %dg" % Matchup.build_value(build)
		kit.mouse_filter = Control.MOUSE_FILTER_PASS
		Ui.label(card, "Kit value %dg" % Matchup.build_value(build), "Gold")
	else:
		Ui.label(card, "Random round-%d drafts" % Main.LAB_ROUND, "SmallMuted")


func _set_option(key: String, value) -> void:
	var L: Dictionary = main.lab
	L[key] = value
	if key == "mode" and value == "drafted" and L["n"] > 1000:
		L["n"] = 1000
	L["result"] = null
	rebuild()


func _swap() -> void:
	var L: Dictionary = main.lab
	var a = L["a"]
	L["a"] = L["b"]
	L["b"] = a
	L["result"] = null
	rebuild()


func _start() -> void:
	var L: Dictionary = main.lab
	var seed := "lab:%s" % Main.new_seed()
	if L["mode"] == "drafted":
		_job = Matchup.drafted_job(L["a"], L["b"], {"n": L["n"], "round": Main.LAB_ROUND, "seed": seed})
	else:
		_job = Matchup.matchup_job(Builds.iconic_build(L["a"]), Builds.iconic_build(L["b"]), {"n": L["n"], "seed": seed})
	_job_setup = {"a": L["a"], "b": L["b"], "mode": L["mode"]}
	L["result"] = null
	rebuild()


func _cancel() -> void:
	_job = null
	rebuild()
	main.toast("Matchup cancelled.")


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
	res.merge(_job_setup, true)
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


func _results(box: VBoxContainer, R: Dictionary) -> void:
	var same: bool = R["a"] == R["b"]
	var name_a: String = GameData.warrior(R["a"])["name"] + (" A" if same else "")
	var name_b: String = GameData.warrior(R["b"])["name"] + (" B" if same else "")
	var n: int = R["n"]
	var pa := Ui.pct(R["wins"]["a"], n)
	var pb := Ui.pct(R["wins"]["b"], n)
	var pd := maxi(0, 100 - pa - pb)
	Ui.label(box, "%s · %s fights" % ["Equal budget, random drafts" if R["mode"] == "drafted" else "Historical kits", Ui.thousands(n)], "Tag")

	var head := Ui.hbox(box, 16)
	for part in [[R["a"], name_a, pa, "side_a", false], [R["b"], name_b, pb, "side_b", true]]:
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

	var stats := Ui.panel()
	stats.theme_type_variation = "Inset"
	box.add_child(stats)
	# Tighter on a phone, so the result fits its card.
	var fs := 13 if main.compact else 14
	var sv := Ui.vbox(stats, 2 if main.compact else 6)
	var endings: Array = []
	for m in R["methods"]:
		endings.append("%s %d%%" % [m, Ui.pct(R["methods"][m], n)])
	Ui.rich(sv, Ui.muted("Average fight:") + " %s ticks" % Ui.to_fixed(R["avgTicks"], 1), fs)
	Ui.rich(sv, Ui.muted("Endings:") + " " + Ui.esc(" · ".join(endings)), fs)
	Ui.rich(sv, "[color=%s]%s[/color] %s %s" % [Ui.hex("side_a"), Ui.esc(name_a), Ui.muted("kills with:"), Ui.esc(_killers(R, "a"))], fs)
	Ui.rich(sv, "[color=%s]%s[/color] %s %s" % [Ui.hex("side_b"), Ui.esc(name_b), Ui.muted("kills with:"), Ui.esc(_killers(R, "b"))], fs)

	var sample: Dictionary = R["sample"]
	var toggle := Ui.button(box, "Show one sample fight", func(): pass, "SmallButton")
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.tooltip_text = "Seed %s" % sample["seed"]
	var details := Ui.vbox(box, 6)
	details.visible = false
	toggle.pressed.connect(func():
		details.visible = not details.visible
		toggle.text = ("Hide" if details.visible else "Show") + " one sample fight")
	Ui.rich(details, "[color=%s]%s[/color]: %s" % [Ui.hex("side_a"), Ui.esc(name_a), Ui.gear_list(sample["builds"]["a"]).replace("\n", "  ·  ")], 13)
	Ui.rich(details, "[color=%s]%s[/color]: %s" % [Ui.hex("side_b"), Ui.esc(name_b), Ui.gear_list(sample["builds"]["b"]).replace("\n", "  ·  ")], 13)
	var lines: Array = Report.log_lines(sample).map(func(l): return "[color=%s]%d[/color]\t%s" % [Ui.hex("muted"), int(l["t"]), Ui.esc(l["text"])])
	Ui.rich(details, "\n".join(lines), 13)


## "Item count · ..." by count, highest first; ties keep first-seen order.
func _killers(R: Dictionary, side: String) -> String:
	var entries: Array = []
	var idx := 0
	for id in R["killers"][side]:
		entries.append([id, R["killers"][side][id], idx])
		idx += 1
	entries.sort_custom(func(x, y): return x[1] > y[1] if x[1] != y[1] else x[2] < y[2])
	var parts: Array = entries.map(func(e): return "%s %d" % [GameData.item(e[0])["name"], e[1]])
	return " · ".join(parts) if not parts.is_empty() else "none"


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
