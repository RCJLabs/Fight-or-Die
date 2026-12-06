class_name TopBar
extends PanelContainer
## The bar across the top of every screen: the game's name (home), the
## run's status when one is in progress, and Home / Lab navigation.
## Gold changes float up from the gold counter.

var main: Main
var _run_box: HBoxContainer
var _token_holder: Control
var _warrior: Label
var _round: Label
var _wins_holder: HBoxContainer
var _lives_holder: HBoxContainer
var _gold: Label
var _clock: Button
var _nav := {}
var _last := {}
var _home: Button
var _row: HBoxContainer
var _seps: Array = []
var _labels: Array = []


func _init(m: Main) -> void:
	main = m
	theme_type_variation = "TopBar"
	custom_minimum_size.y = 52
	var row := Ui.hbox(self, 18)
	_row = row
	var home := Button.new()
	_home = home
	home.text = "Fight or Die"
	home.theme_type_variation = "NavButton"
	home.add_theme_font_size_override("font_size", 20)
	home.add_theme_font_override("font", UiTheme.HEADING_FONT)
	home.focus_mode = Control.FOCUS_NONE
	home.tooltip_text = "Home (Esc)"
	home.pressed.connect(func(): main.home())
	row.add_child(home)

	_run_box = Ui.hbox(row, 16)
	_token_holder = CenterContainer.new()
	_run_box.add_child(_token_holder)
	_warrior = Ui.label(_run_box, "", "H3", false)
	_seps.append(VSeparator.new())
	_run_box.add_child(_seps[-1])
	_round = Ui.label(_run_box, "", "", false)
	_wins_holder = Ui.hbox(_run_box, 6)
	_lives_holder = Ui.hbox(_run_box, 6)
	Ui.spacer(row)
	# Time left in the draft or the shop (RunClock); takes you back to it.
	_clock = Button.new()
	_clock.theme_type_variation = "NavButton"
	_clock.focus_mode = Control.FOCUS_NONE
	_clock.tooltip_text = "Time left. The run goes on without you when it runs out."
	_clock.visible = false
	_clock.pressed.connect(func(): main.resume())
	row.add_child(_clock)
	_gold = Ui.label(row, "", "Gold", false)
	_gold.add_theme_font_size_override("font_size", 18)
	_gold.tooltip_text = "Gold"
	_gold.mouse_filter = Control.MOUSE_FILTER_PASS
	_seps.append(VSeparator.new())
	row.add_child(_seps[-1])
	var sound := Button.new()
	sound.theme_type_variation = "NavButton"
	sound.focus_mode = Control.FOCUS_NONE
	sound.tooltip_text = "Sound: all on, effects only, or muted"
	# Cycles: music and effects -> effects only -> muted -> both again.
	sound.pressed.connect(func():
		if Sfx.is_on() and Sfx.music_on():
			Sfx.set_music_on(false)
		elif Sfx.is_on():
			Sfx.set_on(false)
		else:
			Sfx.set_on(true)
			Sfx.set_music_on(true)
		_sound_text(sound)
		Sfx.play("click", -6.0))
	_sound_text.call_deferred(sound)
	row.add_child(sound)
	for key in ["title", "armory", "lab"]:
		var b := Button.new()
		b.text = {"title": "Home", "armory": "Armory", "lab": "Debate"}[key]
		b.theme_type_variation = "NavButton"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_go.bind(key))
		row.add_child(b)
		_nav[key] = b


## r: the run, a pre-fight snapshot of it, or null.
func update(r, screen_name: String) -> void:
	for key in _nav:
		_nav[key].disabled = key == screen_name
	var show_run: bool = r != null and screen_name in ["shop", "fight", "end"]
	_run_box.visible = show_run
	_gold.visible = show_run
	if not show_run:
		return
	if _last.get("warriorId") != r["warriorId"]:
		for ch in _token_holder.get_children():
			_token_holder.remove_child(ch)
			ch.queue_free()
		_token_holder.add_child(Ui.token(r["warriorId"], 30))
		_last = {}
	_warrior.text = GameData.warrior(r["warriorId"])["name"]
	var h := int(r.get("heroic", 0))
	_round.text = ("Round %d · H%d" % [int(r["round"]), h]) if h > 0 else "Round %d" % int(r["round"])
	_round.tooltip_text = ("Heroic %d:\n%s" % [h, Main.heroic_text(h)]) if h > 0 else ""
	if Run.mutator_id(r.get("mutator")) != null:
		_round.text += (" · " + GameData.mutators()[r["mutator"]]["name"]) if not main.compact else " ✦"
		_round.tooltip_text = (_round.tooltip_text + "\n\n" if _round.tooltip_text != "" else "") + Main.mutator_line(r["mutator"])
	_round.mouse_filter = Control.MOUSE_FILTER_STOP if _round.tooltip_text != "" else Control.MOUSE_FILTER_IGNORE
	_pips(_wins_holder, "Wins", int(r["wins"]), Run.RULES["winsToFinish"], Ui.c("win"), 8.0)
	_pips(_lives_holder, "Lives", int(r["lives"]), int(Run.RULES["lives"]) + int(Run.heroic_rules(r)["lives"]), Ui.c("accent"), 10.0)
	var gold := int(r["gold"])
	# The text first: _fit measures it.
	_gold.text = "%dg" % gold
	relayout()
	if _last.has("gold") and _last.get("warriorId") == r["warriorId"] and _last["gold"] != gold:
		_float_delta(gold - int(_last["gold"]))
		_count(int(_last["gold"]), gold)
	_last = {"warriorId": r["warriorId"], "gold": gold}


var _count_tw: Tween


## The counter runs to the new amount rather than jumping there.
func _count(from: int, to: int) -> void:
	if _count_tw != null and _count_tw.is_valid():
		_count_tw.kill()
	_count_tw = _gold.create_tween()
	_count_tw.tween_method(func(v: float) -> void: _gold.text = "%dg" % roundi(v), float(from), float(to),
		clampf(absi(to - from) * 0.04, 0.15, 0.45))


## Where a toast goes over the bar (Main.toast), as [from x, to x]: on
## desktop over the run's status, between the game's name and the clock (or
## the gold, or the navigation); on a phone over sound and navigation.
func toast_room() -> Vector2:
	if main.compact:
		return Vector2(nav_left(), size.x - 6)
	var x0 := _home.get_global_rect().end.x + 12
	var x1 := size.x - 6
	for c in [_clock, _gold, _seps[-1]]:
		if c.is_visible_in_tree():
			x1 = c.global_position.x - 12
			break
	return Vector2(x0, x1)


## Where the sound and navigation buttons start, from the window's left (a
## phone's toasts sit over them).
func nav_left() -> float:
	var sound: Control = _nav["title"].get_parent().get_child(_nav["title"].get_index() - 1)
	return sound.global_position.x


## A control a tutorial tip can point at (Tips), by name.
func anchor(name: String) -> Control:
	return {"gold": _gold, "clock": _clock, "wins": _wins_holder, "lives": _lives_holder}.get(name)


## The clock's text ("" hides it); urgent turns it red.
func set_clock(text: String, urgent: bool) -> void:
	var was := _clock.visible
	var was_len := _clock.text.length()
	var was_urgent := _clock.has_theme_font_size_override("font_size") and _clock.get_theme_font_size("font_size") == 17
	_clock.visible = text != ""
	if text != "":
		_clock.text = text
		var col := Ui.c("loss") if urgent else Ui.c("fg")
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			_clock.add_theme_color_override(k, col)
		_clock.add_theme_font_size_override("font_size", 17 if urgent else 15)
	# Refit once the text is in: when the clock comes or goes, or grows
	# ("9:59" to "10:00", or bigger when urgent).
	if _clock.visible != was or text.length() != was_len or urgent != was_urgent:
		_fit()


func _sound_text(b: Button) -> void:
	b.text = "Muted" if not Sfx.is_on() else ("Sound on" if Sfx.music_on() else "No music")


## Tightens the bar for the compact layout: no warrior name, no pip labels.
func relayout() -> void:
	var c := main.compact
	custom_minimum_size.y = 44 if c else 52
	_home.add_theme_font_size_override("font_size", 16 if c else 18)
	_fit()


## Fits the bar to the window, giving things up in turn until it does: the
## warrior's name (long ones like Persian Immortal, plus the clock, run past
## a 1280-wide window), then spacing, then the "Fight or Die" title (Home
## does the same). A bar wider than the window pushes every screen off its
## right edge. Then the dividers, for 16:9 phones, and last the Lab and
## Armory buttons while a run shows (Home leads to both).
func _fit() -> void:
	var c := main.compact
	_warrior.visible = not c
	_home.visible = true
	for sep in _seps:
		sep.visible = true
	for key in _nav:
		_nav[key].visible = true
	_row.add_theme_constant_override("separation", 18)
	_run_box.add_theme_constant_override("separation", 10 if c else 16)
	var steps := [
		func(): _warrior.visible = false,
		func():
			_row.add_theme_constant_override("separation", 10)
			_run_box.add_theme_constant_override("separation", 8),
		func(): _home.visible = false,
		func():
			for sep in _seps:
				sep.visible = false,
		func(): _nav["lab"].visible = not _run_box.visible,
		func(): _nav["armory"].visible = not _run_box.visible,
	]
	for step in steps:
		if get_combined_minimum_size().x <= get_viewport_rect().size.x:
			break
		step.call()
	# Lay the row out again: if it was laid out while everything showed, it
	# would keep that width, past the window's edge.
	queue_sort()


func _pips(holder: HBoxContainer, label: String, n: int, total: int, color: Color, d: float) -> void:
	# Out of the bar now, not at the end of the frame: _fit measures it.
	for ch in holder.get_children():
		holder.remove_child(ch)
		ch.queue_free()
	Ui.label(holder, label, "SmallMuted", false).visible = not main.compact
	holder.add_child(Pips.new(n, total, color, d))
	holder.tooltip_text = "%s: %d of %d" % [label, n, total]
	holder.mouse_filter = Control.MOUSE_FILTER_PASS


func _float_delta(delta: int) -> void:
	var l := Label.new()
	l.text = ("+%dg" if delta > 0 else "−%dg") % absi(delta)
	l.add_theme_color_override("font_color", Ui.c("win") if delta > 0 else Ui.c("loss"))
	l.add_theme_font_size_override("font_size", 16)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A child of the counter, so it hides with it when leaving the run's screens.
	# Below any still floating, so two at once don't print over each other.
	var y := 18.0 + 18.0 * mini(_gold.get_child_count(), 2)
	_gold.add_child(l)
	l.position = Vector2(-6, y)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", y + 26.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.tween_callback(l.queue_free)
	Ui.pulse(_gold)


func _go(key: String) -> void:
	match key:
		"title":
			main.home()
		"armory":
			main.open_armory()
		_:
			main.open_lab()
