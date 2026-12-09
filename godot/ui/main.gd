class_name Main
extends Control
## Root of the game UI. Holds the state the screens render (the saved run,
## the fight being shown, the Lab's settings, UI selections) and the actions
## they trigger; all game rules live in engine/. Port of src/ui/app.js's
## state and actions, plus the top bar, toasts and keyboard handling.

const SAVE_PATH := "user://run.json"
const LAB_ROUND := 6
## The shortest screen, in layout units, the compact screens are built for.
## Phones shorter than this in dp get slightly smaller text instead of a
## cut-off screen.
const MIN_LAYOUT_H := 440.0
const SCREENS := {
	"title": preload("res://ui/screens/title.tscn"),
	"warriors": preload("res://ui/screens/warriors.tscn"),
	"draft": preload("res://ui/screens/draft.tscn"),
	"shop": preload("res://ui/screens/shop.tscn"),
	"fight": preload("res://ui/screens/fight.tscn"),
	"end": preload("res://ui/screens/end.tscn"),
	"lobby": preload("res://ui/screens/lobby.tscn"),
	"picks": preload("res://ui/screens/picks.tscn"),
	"lab": preload("res://ui/screens/lab.tscn"),
	"armory": preload("res://ui/screens/armory.tscn"),
	"achievements": preload("res://ui/screens/achievements.tscn"),
	"scenarios": preload("res://ui/screens/scenarios.tscn"),
	"stand": preload("res://ui/screens/stand.tscn"),
}

var run = null ## the run Dictionary, or null
## An unfinished warrior draft (Lobby), or null. Saved, so restarting the
## game can't buy a better pick position.
var draft = null
## How many draft picks the draft screen has already revealed.
var draft_seen := 0
## {result, opponent, outcome, round, before, revealed}, or null
var fight = null
## Settle the debate (screens/lab.gd): each side's warrior, where its build
## comes from (kit, drafts or build) and its build code's side; the drafts'
## round, the battlefield, the number of fights and the last result.
var lab := {"a": "samurai", "b": "knight", "src_a": "kit", "src_b": "kit", "build_a": null, "build_b": null,
	"round": 6, "arena": null, "n": 1000, "result": null}
## Where the run is saved. Tests point this elsewhere before adding Main to the tree.
var save_path := SAVE_PATH
## Where an unfinished draft is saved; tests point this elsewhere too.
var draft_path := "user://draft.json"
var screen_name := ""
var screen: Screen

# UI state that survives rebuilds.
var title_pick := ""
## Daily challenge records (Daily), saved at daily_path.
var daily := {"days": {}}
var daily_path := "user://daily.json"
## Your roster across runs (Unlocks): who you can draft, and progress
## towards recruiting the rest. Saved at profile_path; tests point it
## elsewhere.
var profile := {}
var profile_path := "user://profile.json"
## The tutorial (Tips): the tips you've seen, and whether you skipped them,
## saved at tips_path. Tests set tips_on false.
var tips_on := true
var tips_seen := {}
var tips_path := "user://tips.json"
## A historical battle in progress (Scenario): {id, fight (the next to
## fight; past the last when done), log: [[attempt, ...] per fight], picks,
## tactics}, or null. Saved, so it can be left and resumed.
var scenario = null
var scenario_path := "user://scenario.json"
## The scenarios screen shows that battle (true) or the list.
var scenario_open := false
## Today's Last stand (LastStand), or null: saved at stand_path as its day,
## warrior and log, and played back on load. stand_days: foes beaten on
## each day stood ({date: n}), in the same file.
var stand = null
var stand_days := {}
## Your place on each day's board once sent ({date: {rank, players}}),
## and the day's board as last fetched ({date, data, busy, error}).
var stand_ranks := {}
var stand_board := {}
var stand_path := "user://stand.json"
## Accessibility settings (Settings), on this device.
var settings_path := "user://settings.json"
## Your record with each warrior across runs: {warriorId: {runs, best,
## crowns}}, best being the most wins in a run. UI only, like the daily;
## saved at records_path. record_news: how the run that just ended compares
## ({seed, prevBest, runs}), for the end screen.
var records := {}
## Your stats across runs beside them (PlayerStats), saved in the same file.
var stats := PlayerStats.empty()
var records_path := "user://records.json"
## Build plans (BuildPlan): warrior id -> item ids, saved at plans_path.
## Loaded when first asked for.
var plans_path := "user://plans.json"
var _plans = null
## Tactics presets (TacticPresets), in the same file: warrior id -> SLOTS
## presets or nulls.
var _presets := {}
var record_news := {}
## The Heroic level a crown just unlocked: {seed, level}, for the end screen.
var heroic_news := {}
## The Heroic level chosen for new drafts; -1: the highest unlocked.
var heroic_pick := -1
## The run mutator chosen for new drafts of your own ("" for none).
var mutator_pick := ""
## You online (Online): {id, token, name}, empty until you register. Saved
## at online_path.
var online := {}
var online_path := "user://online.json"
## The server's client (Online).
var net: Online
## The armory's culture and selected item.
var armory := {"culture": "", "item": ""}
## What the shop's inspector shows: {kind: "shop", i} | {kind: "slot", slot} | {kind: "perk", id}
## | {kind: "relic", id} | {kind: "discover", i} (an option of the pending discovery) | null
var shop_sel = null
var shop_tab := "item"
## The shop's left pane in the compact layout: "market", "loadout" or "tactics".
var shop_pane := "market"
var fight_speed := 1
## Phone-sized layout: true when the window, in layout units, is too small
## for the desktop screens (a phone in landscape is about 900 x 410).
var compact := false
## A control to flash after the next rebuild: "slot:<slot>", "perk:<id>", "gold"...
var pulse_key := ""

var _bar: TopBar
var _host: Control
var _safe: MarginContainer
var _scaling := false
var _toast: PanelContainer
## Tooltips by holding a finger on things (phones).
var hold_tip: HoldTip
var _toast_label: Label
var _toast_tween: Tween
var _clock_acc := 0.0
var _clock_warned := false
## A run that ended while you were on another screen; Home shows its end.
var _end_unseen := false
## The tip on screen (TipOverlay), and when it opened: the clock waits.
var _tip: TipOverlay = null
var _tip_since := 0.0
## Controller input (Pad).
var pad_input: Pad
## The page behind everything (parchment, UiTheme.paper_material).
var _bg: ColorRect


func _ready() -> void:
	Ui.fill(self)
	Settings.load_from(settings_path)
	_apply_scale()
	compact = _wants_compact()
	theme = UiTheme.build(DisplayServer.is_dark_mode(), compact)
	get_viewport().size_changed.connect(_on_resized)
	var bg := ColorRect.new()
	_bg = bg
	bg.color = UiTheme.P["bg"]
	bg.material = UiTheme.paper_material()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Ui.fill(bg)
	# Keeps the UI clear of notches, rounded corners and system bars.
	_safe = MarginContainer.new()
	add_child(_safe)
	Ui.fill(_safe)
	var root := Ui.vbox(_safe, 0)
	_bar = TopBar.new(self)
	root.add_child(_bar)
	_host = Control.new()
	_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.clip_contents = true
	root.add_child(_host)
	_build_toast()
	hold_tip = HoldTip.new()
	add_child(hold_tip)
	_apply_safe_area()
	add_child(Sfx.new())
	pad_input = Pad.new(self)
	add_child(pad_input)
	add_child(Music.new())
	add_child(Ambience.new())
	run = load_run()
	if run != null:
		title_pick = run["warriorId"]
	draft = _load_draft()
	if draft != null:
		draft_seen = int(draft["turn"])
	daily = Daily.load_from(daily_path)
	profile = _load_profile()
	_load_records()
	_load_scenario()
	_load_stand()
	_load_tips()
	net = Online.new()
	add_child(net)
	_load_online()
	# Saves from before the clock: theirs starts now.
	if run != null and run["status"] == "shopping" and run.get("deadline") == null:
		run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(int(run["round"])))
		save_run()
	if draft != null and draft.get("deadline") == null:
		_set_draft_deadline()
		save_draft()
	# A fight left by quitting the game is recorded as it stood.
	_settle_left_fight()
	# The run went on without you: play what you missed, then go straight
	# back to it.
	var away := catch_up()
	if draft != null:
		show_screen("draft")
	elif run != null and (run["status"] == "shopping" or not away.is_empty()):
		show_screen("shop" if run["status"] == "shopping" else "end")
	else:
		show_screen("title")
	if not away.is_empty():
		Ui.notice(self, "While you were away", "\n".join(away))
	# Checks or a daily result the server didn't get last time.
	if run != null and run.get("online") is Dictionary and int(run["online"].get("checked", 0)) < run["history"].size():
		_check_run()
	if is_live_run():
		live_code = str(run["live"]["code"])
	if run != null and run.get("daily") != null and run["status"] != "shopping":
		send_daily(run)
	fetch_ghost_news()


## Copies a day's challenge result to the clipboard, to share.
func copy_daily(date: String) -> void:
	var rec = daily["days"].get(date)
	if rec is Dictionary and rec.has("warriorId"):
		DisplayServer.clipboard_set(Daily.share_text(date, rec))
		toast("Result copied. Paste it anywhere.")


## On phones and tablets, scale so one layout unit is about one Android dp
## (160 per inch), the size Android text and buttons are designed at.
## Desktop keeps the 1280 x 720 design scaled to the window. "--phone" on
## the command line fakes a phone on desktop for testing.
## "--phone=WxH" sets the fake window's size (default 1200x540).
func _apply_scale() -> void:
	var win := get_window()
	if win == null:
		return
	var fake := _fake_phone_size()
	if fake != Vector2i.ZERO:
		if win.size != fake:
			win.size = fake
	elif not OS.has_feature("mobile") and not OS.has_feature("web"):
		# Desktop: the design scaled to the window, times the chosen size.
		if absf(win.content_scale_factor - Settings.size) > 0.001:
			win.content_scale_factor = Settings.size
		return
	var dpi := 200.0 if fake != Vector2i.ZERO else float(DisplayServer.screen_get_dpi())
	# In a browser a CSS pixel is about one dp (it is on phones), so the
	# page's devicePixelRatio says how many window pixels make one.
	if fake == Vector2i.ZERO and OS.has_feature("web"):
		dpi = 160.0 * float(JavaScriptBridge.eval("window.devicePixelRatio || 1", true))
	var px: Vector2 = Vector2(win.size)
	if dpi <= 0 or px.y <= 0:
		return
	# The stretch already maps the 1280 x 720 design onto the window; this
	# factor then shrinks the layout to the window's size in dp, but never
	# below MIN_LAYOUT_H tall.
	var base := minf(px.x / 1280.0, px.y / 720.0)
	var by_dp := (dpi / 160.0) / base
	var to_fit := px.y / (MIN_LAYOUT_H * base)
	# The chosen size (Settings) on top, as far as the floor allows.
	var f := clampf(minf(by_dp * Settings.size, maxf(to_fit, by_dp)), 1.0, 4.0)
	if absf(win.content_scale_factor - f) > 0.001:
		win.content_scale_factor = f


## Tests (LayoutCheck) set this to lay the game out as on a phone of that
## many pixels, like "--phone=WxH".
var fake_phone := Vector2i.ZERO


func _fake_phone_size() -> Vector2i:
	if fake_phone != Vector2i.ZERO:
		return fake_phone
	for a in OS.get_cmdline_user_args():
		if a == "--phone":
			return Vector2i(1200, 540)
		if a.begins_with("--phone="):
			var wh := a.trim_prefix("--phone=").split("x")
			if wh.size() == 2:
				return Vector2i(int(wh[0]), int(wh[1]))
	return Vector2i.ZERO


## Margins for the parts of the screen the system covers (notch, rounded
## corners, navigation bar), in layout units. "--safe=N" fakes N px.
func _apply_safe_area() -> void:
	var insets := [0.0, 0.0, 0.0, 0.0]  # left, top, right, bottom in px
	var fake_inset := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--safe="):
			fake_inset = float(a.trim_prefix("--safe="))
	if fake_inset > 0.0:
		insets = [fake_inset, 0.0, fake_inset, fake_inset * 0.5]
	elif OS.has_feature("mobile"):
		var screen := Vector2(DisplayServer.screen_get_size())
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			insets = [safe.position.x, safe.position.y, screen.x - safe.end.x, screen.y - safe.end.y]
	var win := get_window()
	var px := Vector2(win.size)
	var units := get_viewport().get_visible_rect().size
	var per_px := units.x / px.x if px.x > 0 else 1.0
	var names := ["left", "top", "right", "bottom"]
	for i in 4:
		_safe.add_theme_constant_override("margin_" + names[i], int(ceilf(maxf(0.0, insets[i]) * per_px)))


func _wants_compact() -> bool:
	var s := get_viewport().get_visible_rect().size
	return s.y < 560 or s.x < 980


func _on_resized() -> void:
	if _scaling:
		return
	# Phones: rotating, or system bars appearing, changes the window.
	_scaling = true
	_apply_scale()
	_scaling = false
	_apply_safe_area()
	var c := _wants_compact()
	if c == compact:
		return
	compact = c
	theme = UiTheme.build(DisplayServer.is_dark_mode(), compact)
	_bar.relayout()
	# Don't restart a fight that's playing; it picks up the layout next screen.
	if screen != null and not (screen_name == "fight" and not fight["revealed"]):
		refresh()


## After the Settings dialog: the new scale, palette and layout, and the
## screen rebuilt with them.
func apply_settings() -> void:
	Settings.save()
	_scaling = true
	_apply_scale()
	_scaling = false
	_apply_safe_area()
	compact = _wants_compact()
	theme = UiTheme.build(DisplayServer.is_dark_mode(), compact)
	_bg.color = UiTheme.P["bg"]
	_bar.relayout()
	if screen != null:
		refresh()


## Outer margin for screens.
func pad() -> int:
	return 10 if compact else 16


func show_screen(name: String) -> void:
	# Leaving a fight before it's over records it as it stands.
	if name != "fight":
		settle_fight()
	if name == "title":
		fetch_ghost_news()
	if _tip != null:
		close_tip()
	if name == "end":
		_end_unseen = false
		# The end screen tells its own news (rewards, nemesis): a toast left
		# from the last fight would only cover it.
		if _toast_tween != null:
			_toast_tween.kill()
		_toast.modulate.a = 0.0
	if screen != null:
		_host.remove_child(screen)
		screen.queue_free()
	screen_name = name
	Music.set_mood(_music_mood(name))
	if name != "fight":
		Ambience.set_scene("")
	screen = SCREENS[name].instantiate()
	screen.main = self
	_host.add_child(screen)
	Ui.fill(screen)
	update_bar()
	# After update_bar: the fight screen swaps in its pre-fight snapshot.
	screen.rebuild()
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, 0.15)
	tick_clock()


func _music_mood(name: String) -> String:
	match name:
		"end":
			return "win" if run != null and run.get("status") == "won" else "lose"
		"title", "warriors", "lab", "armory", "achievements", "scenarios", "lobby", "picks", "stand":
			return "menu"
	return name


## Re-renders the current screen from the state.
func refresh() -> void:
	screen.rebuild()
	update_bar()


## snapshot: what to show instead of the run (the fight screen shows the
## pre-fight numbers until the result is revealed).
func update_bar(snapshot = null) -> void:
	# A replay isn't the run's fight: the bar leaves the run out.
	if screen_name == "fight" and fight is Dictionary and fight.get("replay", false):
		_bar.update(null, screen_name)
		return
	_bar.update(run if snapshot == null else snapshot, screen_name)


# ── Toasts ──────────────────────────────────────────────────────────────────

func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.theme_type_variation = "Toast"
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	_toast_label = Label.new()
	_toast_label.add_theme_color_override("font_color", UiTheme.P["bg"])
	_toast.add_child(_toast_label)


## A short message just under the top bar, centered over the page, so it
## never hides the run's status, the clock or the gold. kind: "info",
## "error" or "achievement" (gold, and it stays a little longer). Too long
## for the window, it wraps.
func toast(text: String, kind := "info") -> void:
	_toast_label.text = text
	var sb: StyleBoxFlat = _toast.get_theme_stylebox("panel").duplicate()
	sb.bg_color = {"error": Ui.c("loss"), "achievement": Ui.c("gold")}.get(kind, Ui.c("fg"))
	_toast.add_theme_stylebox_override("panel", sb)
	_toast_label.add_theme_color_override("font_color", Color.WHITE if kind in ["error", "achievement"] else Ui.c("bg"))
	_toast_serial += 1
	_place_toast.call_deferred(_toast_serial)
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.modulate.a = 0.0
	_toast_tween = create_tween()
	# Shown once placed (the next frame).
	_toast_tween.tween_interval(0.04)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval({"error": 2.2, "achievement": 2.8}.get(kind, 1.6))
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)


var _toast_serial := 0


## Sizes and places the toast once the bar is laid out for the screen it
## came with (a new run's toast came before the bar showed the run).
func _place_toast(serial: int) -> void:
	await get_tree().process_frame
	if serial != _toast_serial:
		return
	var view := get_viewport_rect().size
	var room := Vector2(12.0, view.x - 12.0)
	var sb: StyleBoxFlat = _toast.get_theme_stylebox("panel")
	var pad: float = sb.content_margin_left + sb.content_margin_right
	var font := _toast_label.get_theme_font("font")
	var w: float = font.get_string_size(_toast_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _toast_label.get_theme_font_size("font_size")).x + pad
	var width := minf(room.y - room.x, 640.0)
	if w > width:
		_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast_label.custom_minimum_size.x = width - pad
	else:
		_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_toast_label.custom_minimum_size.x = 0
	_toast.custom_minimum_size.x = 0
	_toast.reset_size()
	# A wrapped label knows its height once it has its width.
	await get_tree().process_frame
	if serial != _toast_serial:
		return
	_toast.reset_size()
	_toast.position = Vector2(maxf(4.0, (view.x - _toast.size.x) / 2.0), _bar.size.y + 6.0)


# ── The clock ───────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_live_tick()
	_live_watch_tick()
	_clock_acc += delta
	if _clock_acc >= 0.25:
		_clock_acc = 0.0
		tick_clock()


## What the clock is running for: the draft, or the run while it shops.
func _clock_holder() -> Variant:
	if draft != null:
		return draft
	if run != null and run["status"] == "shopping":
		return run
	return null


## Moves the draft or run on when its time is up (RunClock), and shows the
## time left in the top bar and on the screen.
func tick_clock() -> void:
	# The clock stands still while a tip is open (close_tip moves it on).
	if _bar == null or _tip != null:
		return
	# An online run asks for its round's ghost as soon as the round opens.
	# A live run says it's ready only when you are (Fight, or time up).
	if _online_run() and not is_live_run():
		ghost_ready()
	var holder = _clock_holder()
	# The fight screen counts down to the shop on its own.
	if holder != null and RunClock.expired(holder) and screen_name != "fight":
		_on_time_up()
		holder = _clock_holder()
	if holder == null or screen_name == "fight":
		_bar.set_clock("", false)
		return
	var left := RunClock.left(holder)
	var here := screen_name in ["shop", "draft"]
	var what := ""
	if draft != null:
		what = "Run starts in" if Lobby.is_done(draft) else "Pick in"
	else:
		what = "Fight in" if here else "Round %d fight in" % int(run["round"])
	_bar.set_clock(("%s %s" % ["" if compact and here else what, RunClock.fmt(left)]).strip_edges(), left <= RunClock.URGENT_SEC)
	if here and left <= RunClock.URGENT_SEC and not _clock_warned:
		_clock_warned = true
		Sfx.play("ring", -6.0, 0.0)
	elif left > RunClock.URGENT_SEC:
		_clock_warned = false
	if screen != null:
		screen.clock_tick(left)


func _on_time_up() -> void:
	# A live draft's clock is the server's: it picks for you when time's up.
	if draft != null and draft.has("live"):
		return
	if draft != null and screen_name == "draft":
		if Lobby.on_the_clock(draft) == Lobby.PLAYER:
			var id := _auto_pick_id()
			draft_pick(id)
			toast("Time's up: you drafted the %s." % GameData.warrior(id)["name"])
		elif Lobby.is_done(draft):
			start_drafted_run()
		return
	if draft == null and screen_name == "shop":
		if not ghost_ready():
			return
		toast("Time's up: to the fight!")
		start_fight()
		return
	# On another screen: the run goes on in the background.
	var lines := catch_up()
	if lines.is_empty():
		return
	toast("Time ran out. " + lines[lines.size() - 1])
	if run != null and run["status"] != "shopping":
		if screen_name == "title":
			show_screen("end")
			return
		_end_unseen = true
	if screen_name == "title":
		refresh()
	else:
		update_bar()


## Your draft pick when time runs out: the warrior you were looking at, if
## still free, else the first one free.
func _auto_pick_id() -> String:
	var free := Lobby.pickable(draft)
	return title_pick if free.has(title_pick) else free[0]


## A draft's deadline: the rivals ahead of you are shown first, then your
## pick; once everyone has picked, the run starts a little later.
func _set_draft_deadline() -> void:
	var to_show := maxi(0, int(draft["turn"]) - draft_seen)
	var then := RunClock.DRAFT_START_SEC if Lobby.is_done(draft) else RunClock.DRAFT_PICK_SEC
	draft["deadline"] = RunClock.deadline_in(RunClock.DRAFT_REVEAL_SEC * to_show + then)


## Plays the phases whose time ran out while nobody was there to play them:
## the draft pick, the run's start, then each round's fight with the build
## as it stood, one deadline after the next. Returns a line for each.
func catch_up() -> Array:
	var lines: Array = []
	if draft != null and draft.has("live"):
		return lines
	if draft != null and Lobby.on_the_clock(draft) == Lobby.PLAYER and RunClock.expired(draft):
		var at := int(draft["deadline"])
		var id := _auto_pick_id()
		Lobby.pick(draft, id)
		title_pick = id
		draft_seen = int(draft["turn"])
		draft["deadline"] = at + RunClock.DRAFT_START_SEC
		save_draft()
		lines.append("Your draft pick ran out of time: you got the %s." % GameData.warrior(id)["name"])
	if draft != null and Lobby.is_done(draft) and RunClock.expired(draft):
		var at := int(draft["deadline"])
		_begin_drafted_run()
		run["deadline"] = at + RunClock.shop_sec(1)
		save_run()
		lines.append("Your run as the %s began." % GameData.warrior(run["warriorId"])["name"])
	var guard := 0
	while run != null and run["status"] == "shopping" and RunClock.expired(run) and guard < 200 and ghost_ready():
		guard += 1
		var at := int(run["deadline"])
		var f := _resolve_round()
		var them: String = "the " + GameData.warrior(f["opponent"]["warriorId"])["name"]
		if f["opponent"].has("ghost"):
			them = opponent_name(f["opponent"])
		if f["opponent"].has("champion"):
			them = "%s, %s" % [f["opponent"]["champion"]["name"], "the final champion" if f["opponent"]["champion"]["kind"] == "final" else "a champion"]
		lines.append("Round %d: %s %s." % [f["round"], {"win": "beat", "loss": "lost to"}.get(f["outcome"], "drew with"), them])
		if f["recruit"].get("recruited", false):
			lines.append("The %s joined your roster." % GameData.warrior(f["recruit"]["id"])["name"])
		for id in f["earned"]:
			lines.append("Achievement: %s." % achievement_name(id))
		if run["status"] == "shopping":
			run["deadline"] = at + RunClock.AWAY_FIGHT_SEC + RunClock.shop_sec(int(run["round"]))
			save_run()
		else:
			var how := "out of lives"
			if run["status"] == "won":
				how = "crowned Champion" if run.get("crowned", false) else "a %d-win finish" % int(run["wins"])
			lines.append("The run is over: %s, %d–%d." % [how, int(run["wins"]), int(run["losses"])])
	return lines


# ── Tips ────────────────────────────────────────────────────────────────────

## Shows the next tip due on this screen, if any (Tips). Screens ask after
## each build; the fight screen again when the result shows.
func show_tips() -> void:
	if not tips_on or _tip != null or screen == null or not is_inside_tree():
		return
	var t = Tips.next_for(self)
	if t == null:
		return
	_tip = TipOverlay.new(self, t)
	add_child(_tip)
	Ui.fill(_tip)
	_tip_since = RunClock.now()
	screen.tip_shown(true)


func has_tip() -> bool:
	return _tip != null


## Closes the tip on screen as seen; skip_all turns the tips off. The
## clock moves on by the time it was open, then the next tip, if any.
func close_tip(skip_all := false) -> void:
	if _tip == null:
		return
	tips_seen[_tip.tip["id"]] = true
	if skip_all:
		tips_on = false
	save_tips()
	remove_child(_tip)
	_tip.queue_free()
	_tip = null
	var held := ceili(RunClock.now() - _tip_since)
	var holder = _clock_holder()
	if holder != null and holder.get("deadline") != null and held > 0:
		holder["deadline"] = int(holder["deadline"]) + held
		if draft != null:
			save_draft()
		else:
			save_run()
	if screen != null:
		screen.tip_shown(false)
	show_tips.call_deferred()


## Every tip again, from this screen on (the title screen's button).
func replay_tips() -> void:
	tips_seen = {}
	tips_on = true
	save_tips()
	show_tips()


## A control in the top bar a tip can point at.
func bar_anchor(name: String) -> Control:
	return _bar.anchor(name) if _bar != null else null


func _load_records() -> void:
	records = {}
	stats = PlayerStats.empty()
	if not FileAccess.file_exists(records_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(records_path))
	if not (d is Dictionary) or not (d.get("warriors") is Dictionary):
		return
	for id in d["warriors"]:
		var r = d["warriors"][id]
		if GameData.warriors().has(id) and r is Dictionary:
			records[id] = PlayerStats.record(r)
	stats = PlayerStats.from(d.get("stats"))
	Codex.settle(records, stats)


## The warrior's build plan (BuildPlan), [] if none.
func plan_for(warrior_id: String) -> Array:
	_load_plans()
	return _plans.get(warrior_id, [])


func _load_plans() -> void:
	if _plans != null:
		return
	_plans = {}
	_presets = {}
	if not FileAccess.file_exists(plans_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(plans_path))
	if not (d is Dictionary):
		return
	if d.get("plans") is Dictionary:
		for wid in d["plans"]:
			var ids = d["plans"][wid]
			if GameData.warriors().has(wid) and ids is Array:
				_plans[wid] = ids.filter(func(x): return x is String and GameData.items().has(x))
	if d.get("presets") is Dictionary:
		for wid in d["presets"]:
			var list = d["presets"][wid]
			if GameData.warriors().has(wid) and list is Array:
				var slots: Array = []
				for i in TacticPresets.SLOTS:
					slots.append(TacticPresets.clean(list[i]) if i < list.size() else null)
				_presets[wid] = slots


## The warrior's tactics presets: SLOTS entries, each a preset or null.
func presets_for(warrior_id: String) -> Array:
	_load_plans()
	if not _presets.has(warrior_id):
		var empty: Array = []
		empty.resize(TacticPresets.SLOTS)
		return empty
	return _presets[warrior_id]


## Saves the run's tactics as the warrior's preset `slot`.
func save_preset(slot: int) -> void:
	if run == null or slot < 0 or slot >= TacticPresets.SLOTS:
		return
	var wid: String = run["warriorId"]
	var list := presets_for(wid).duplicate()
	list[slot] = TacticPresets.of(run)
	_presets[wid] = list
	_save_plans()
	Sfx.play("click", -6.0, 0.0)
	toast("Saved as preset %d: %s." % [slot + 1, TacticPresets.words(list[slot])])
	refresh()


## Sets the run's tactics to the warrior's preset `slot`.
func apply_preset(slot: int) -> void:
	if run == null:
		return
	var p = presets_for(run["warriorId"])[slot] if slot >= 0 and slot < TacticPresets.SLOTS else null
	if not (p is Dictionary):
		return
	_after(TacticPresets.apply(run, p), "Preset %d: %s." % [slot + 1, TacticPresets.words(p)], "click")


func _save_plans() -> void:
	var f := FileAccess.open(plans_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": 1, "plans": _plans, "presets": _presets}))


## Puts the item on the warrior's plan, or takes it off. redraw false:
## the caller updates the screen itself (the Armory keeps its scroll).
func toggle_plan(item_id: String, warrior_id: String, redraw := true) -> void:
	var plan := plan_for(warrior_id)
	var name: String = GameData.item(item_id)["name"]
	if plan.has(item_id):
		_plans[warrior_id] = plan.filter(func(x): return x != item_id)
		toast("Took %s off your plan." % name)
	else:
		var r := BuildPlan.added(plan, item_id)
		if r["error"] != "":
			toast(r["error"], "error")
			return
		var swapped: Array = plan.filter(func(x): return not r["plan"].has(x))
		_plans[warrior_id] = r["plan"]
		toast("Planned: %s%s." % [name, " instead of %s" % GameData.item(swapped[0])["name"] if not swapped.is_empty() else ""])
	if (_plans[warrior_id] as Array).is_empty():
		_plans.erase(warrior_id)
	_save_plans()
	Sfx.play("click")
	if redraw:
		refresh()


func clear_plan(warrior_id: String) -> void:
	plan_for(warrior_id)
	_plans.erase(warrior_id)
	_save_plans()
	toast("Plan cleared.")
	refresh()


func save_records() -> void:
	_write_records()
	_sync_soon()


func _write_records() -> void:
	var f := FileAccess.open(records_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": 1, "warriors": records, "stats": stats}))


## A run just ended (won or out of lives): count it in the warrior's record.
func _record_run(r: Dictionary) -> void:
	var id: String = r["warriorId"]
	var rec := PlayerStats.record(records.get(id))
	record_news = {"seed": Rng.seed_string(r["seed"]), "prevBest": int(rec["best"]), "runs": int(rec["runs"]),
		"mastery": Mastery.level(records, id), "xp": Mastery.xp(records, id)}
	rec["runs"] = int(rec["runs"]) + 1
	rec["best"] = maxi(int(rec["best"]), int(r["wins"]))
	if r.get("crowned", false):
		rec["crowns"] = int(rec["crowns"]) + 1
	# The run's contract (Contracts), paid in mastery XP if it was met.
	var c := Contracts.for_run(r)
	if not c.is_empty():
		var met: bool = Contracts.status(c, r)["done"]
		record_news["contract"] = {"id": c["id"], "met": met}
		if met:
			rec["contractXp"] = int(rec["contractXp"]) + int(c["xp"])
	PlayerStats.record_run(stats, rec, r, Time.get_date_string_from_system())
	records[id] = rec
	save_records()


func _load_tips() -> void:
	if not FileAccess.file_exists(tips_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(tips_path))
	if not (d is Dictionary):
		return
	if d.get("off", false) == true:
		tips_on = false
	if d.get("seen") is Array:
		for id in d["seen"]:
			tips_seen[str(id)] = true


func save_tips() -> void:
	var f := FileAccess.open(tips_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"seen": tips_seen.keys(), "off": not tips_on}))


# ── Input ───────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if hold_tip != null and hold_tip.feed(event):
		get_viewport().set_input_as_handled()
		return
	Ui.track_pointer(event)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _tip != null:
		_tip.on_key(event.keycode)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		go_back()
		get_viewport().set_input_as_handled()
	elif screen != null and screen.on_key(event.keycode):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Closing the game mid-fight: record it now (the next start would too).
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if fight is Dictionary and fight.get("pending", false):
			settle_fight()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _tip != null:
			close_tip()
		elif screen_name == "title":
			get_tree().quit()
		else:
			go_back()


## Esc / Android back: one step towards the title screen.
func go_back() -> void:
	if screen != null and screen.close_overlay():
		return
	# In the shop, Escape first lets go of the selected item (the panel goes
	# back to the next opponent).
	if screen_name == "shop" and shop_sel != null:
		shop_sel = null
		refresh()
		return
	match screen_name:
		"fight":
			if not fight["revealed"]:
				screen.finish()
			else:
				after_fight()
		"scenarios":
			if scenario_open:
				close_scenario()
			else:
				home()
		"lobby":
			show_screen("end" if run != null else "title")
		"shop", "lab", "armory", "end", "draft", "achievements", "warriors", "picks", "stand":
			home()


# ── Persistence ─────────────────────────────────────────────────────────────

func load_run() -> Variant:
	if not FileAccess.file_exists(save_path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (data is Dictionary) or data.get("version") != 1 or not GameData.warriors().has(data.get("warriorId")):
		return null
	return Run.migrate(_whole_numbers_to_int(data))


func save_run() -> void:
	if run == null:
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the run: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(run))


func _load_draft() -> Variant:
	if not FileAccess.file_exists(draft_path):
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(draft_path))
	if not (d is Dictionary) or d.get("version") != 1 or not (d.get("order") is Array) or not (d.get("offered") is Array):
		return null
	return _whole_numbers_to_int(d)


func save_draft() -> void:
	if draft == null:
		if FileAccess.file_exists(draft_path):
			DirAccess.remove_absolute(draft_path)
		return
	var f := FileAccess.open(draft_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(draft))


func _load_profile() -> Dictionary:
	var data = null
	if FileAccess.file_exists(profile_path):
		data = JSON.parse_string(FileAccess.get_file_as_string(profile_path))
	return Unlocks.migrate_profile(_whole_numbers_to_int(data))


func save_profile() -> void:
	var f := FileAccess.open(profile_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(profile))
	_sync_soon()


## A run holds only whole numbers; JSON parsing gives floats back.
static func _whole_numbers_to_int(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Dictionary:
		for k in v:
			v[k] = _whole_numbers_to_int(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _whole_numbers_to_int(v[i])
	return v


## A fresh run or Lab seed. Wall clock and randomness are fine here: the
## seed is recorded, and everything after it is deterministic.
static func new_seed() -> String:
	return "%x%x" % [int(Time.get_unix_time_from_system() * 1000), randi()]


# ── Actions ─────────────────────────────────────────────────────────────────

## "Draft your warrior": back to an unfinished draft, or a new one (after
## confirming, if it would abandon a run in progress).
func request_draft() -> void:
	if draft != null:
		show_screen("draft")
	elif run != null and run["status"] == "shopping":
		Ui.confirm(self, "Abandon your current run (%s, round %d) and draft a new one?" % [
			GameData.warrior(run["warriorId"])["name"], int(run["round"])], func(): start_draft())
	else:
		start_draft()


## Today's daily challenge: back to it if it's under way, otherwise a new
## daily draft (after confirming, if it would abandon a run or draft).
func request_daily() -> void:
	var date := Daily.today()
	if draft != null and draft.get("daily") == date:
		show_screen("draft")
		return
	if run != null and run.get("daily") == date:
		show_screen("shop" if run["status"] == "shopping" else "end")
		return
	if daily["days"].has(date) and not Daily.finished(daily["days"][date]):
		# Started, but its save is gone: that was today's try.
		daily["days"][date]["status"] = "abandoned"
		save_daily()
	if Daily.finished(daily["days"].get(date)):
		toast("You've played today's challenge. A new one comes tomorrow.")
		refresh()
		return
	if run != null and run["status"] == "shopping":
		Ui.confirm(self, "Abandon your current run (%s, round %d) for today's challenge?" % [
			GameData.warrior(run["warriorId"])["name"], int(run["round"])], start_daily)
	elif draft != null:
		Ui.confirm(self, "Leave your unfinished draft for today's challenge?", start_daily)
	else:
		start_daily()


func start_daily() -> void:
	var date := Daily.today()
	# The same draft for everyone: any warrior, recruited or not.
	start_draft(Daily.seed_for(date), true)
	draft["daily"] = date
	# The day's twist, the same for everyone (the server checks under it).
	var mut = Run.daily_mutator(date)
	if mut != null:
		if Run.era_warriors(mut) != null:
			_redraw_draft(mut)
		draft["mutator"] = mut
	save_draft()
	daily["days"][date] = {"status": "drafting"}
	save_daily()
	refresh()


func save_daily() -> void:
	Daily.save_to(daily_path, daily)
	_sync_soon()


## A daily run or draft being thrown away (a new run, Home after the end,
## Abandon) counts as that day's attempt.
func _drop_daily() -> void:
	var date = null
	if run != null and run.get("daily") != null:
		date = run["daily"]
	elif draft != null and draft.get("daily") != null:
		date = draft["daily"]
	if date == null or Daily.finished(daily["days"].get(date)):
		return
	var rec: Dictionary = Daily.record_of(run) if run != null and run.get("daily") == date else {"status": "drafting"}
	rec["status"] = "abandoned"
	daily["days"][date] = rec
	save_daily()


## every_warrior: let you pick any warrior (the daily challenge), not only
## your roster.
func start_draft(seed_value = null, every_warrior := false) -> void:
	if seed_value == null and not every_warrior and plays_online():
		_start_online_draft()
		return
	_make_draft(seed_value, every_warrior)


## An online run: the server deals the seed, so the run can be checked and
## meet ghosts. Offline if the server can't be reached.
func _start_online_draft() -> void:
	if _online_busy:
		return
	_online_busy = true
	toast("Asking the server for a run…")
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/runs", {"stamp": Replay.rules_stamp()})
	_online_busy = false
	if r["ok"]:
		_make_draft(str(r["data"]["seed"]), false, str(r["data"]["id"]))
	else:
		_make_draft(null, false)
		toast("This run is offline. %s" % r["error"], "error")


## The draft itself. online_id: the server's id for an online run.
func _make_draft(seed_value, every_warrior: bool, online_id := "") -> void:
	_drop_daily()
	run = null
	save_run()
	var roster = null if every_warrior else profile["unlocked"].duplicate()
	# Your nemesis comes to your own runs; the daily is the same for everyone.
	var nemesis = null if every_warrior else PlayerStats.nemesis_for_draft(stats)
	# Your twist: an era draft keeps to its era from the start.
	draft = Lobby.create_draft(new_seed() if seed_value == null else seed_value, roster, nemesis,
		null if every_warrior else Run.mutator_id(mutator_pick))
	# Kept to draw the draft again if the twist changes its era (_redraw_draft).
	draft["nemesisFor"] = nemesis
	# Heroic levels are for your own runs; the daily is the same for everyone.
	var top := Unlocks.heroic_of(profile)
	if not every_warrior and top > 0:
		var level := top if heroic_pick < 0 else mini(heroic_pick, top)
		if level > 0:
			draft["heroic"] = level
	# A twist of your choosing; the daily rolls its own (start_daily).
	if not every_warrior and Run.mutator_id(mutator_pick) != null:
		draft["mutator"] = mutator_pick
	# The roster it was drawn for: a server replays the draft from it (verify.js).
	draft["roster"] = roster
	if online_id != "":
		draft["online"] = online_id
	draft_seen = 0
	_set_draft_deadline()
	save_draft()
	show_screen("draft")


## Chooses the Heroic level for the draft in progress (and the next ones).
func set_heroic(level: int) -> void:
	if draft == null or draft.has("live") or draft.get("daily") != null:
		return
	level = clampi(level, 0, Unlocks.heroic_of(profile))
	heroic_pick = level
	if level > 0:
		draft["heroic"] = level
	else:
		draft.erase("heroic")
	save_draft()
	refresh()


## Chooses the run mutator for the draft in progress (and the next ones);
## "" for none.
func set_mutator(id: String) -> void:
	if draft == null or draft.has("live") or draft.get("daily") != null:
		return
	var before = Run.era_warriors(draft.get("mutator"))
	mutator_pick = id if Run.mutator_id(id) != null else ""
	if Run.era_warriors(mutator_pick) != before:
		_redraw_draft(Run.mutator_id(mutator_pick))
	if mutator_pick != "":
		draft["mutator"] = mutator_pick
	else:
		draft.erase("mutator")
	save_draft()
	refresh()


## The draft drawn again for a twist that changes who may be drafted (an
## era draft, src/data/eras.js): the same seed, roster and nemesis, the rest
## kept (Heroic level, the daily, the online id); a pick made goes with it.
## The server draws it the same way (verify.js).
func _redraw_draft(mut) -> void:
	var old: Dictionary = draft
	draft = Lobby.create_draft(old["seed"], old.get("roster"), old.get("nemesisFor"), mut)
	for k in old:
		if not k in ["version", "seed", "order", "offered", "prefs", "picks", "turn", "rivals", "locked", "mutator"]:
			draft[k] = old[k]
	draft_seen = 0
	_set_draft_deadline()


## A run mutator's name and what it does, for labels and tooltips.
static func mutator_line(id) -> String:
	if Run.mutator_id(id) == null:
		return ""
	var m: Dictionary = GameData.mutators()[id]
	return "%s: %s" % [m["name"], m["desc"]]


## Every handicap a Heroic level adds up to, one per line.
static func heroic_text(level: int) -> String:
	var lines: Array = []
	for l in GameData.heroic_levels():
		if int(l["level"]) <= level:
			lines.append("%d. %s" % [int(l["level"]), l["text"]])
	return "\n".join(lines)


func draft_pick(warrior_id: String) -> void:
	if draft.has("live"):
		_live_pick(warrior_id)
		return
	var res := Lobby.pick(draft, warrior_id)
	if res["ok"]:
		title_pick = warrior_id
		# Your own pick shows at once; the rivals after you reveal in turn.
		draft_seen = draft["order"].find(Lobby.PLAYER) + 1
		_set_draft_deadline()
		save_draft()
		Sfx.play("coin", -4.0, 0.0)
	else:
		Sfx.play("error", -6.0, 0.0)
		toast(res["error"], "error")
	refresh()


func start_drafted_run() -> void:
	# A live run starts when the server says the draft is done.
	if draft != null and draft.has("live"):
		_live_next = 0
		return
	_begin_drafted_run()
	run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(1))
	save_run()
	show_screen("shop")
	var first: Dictionary = Lobby.rival_for(run["lobby"], 1)
	var kit_name := " (%s)" % GameData.alt_kits()[run["warriorId"]]["name"] if run.get("kit") == "alt" else ""
	var text := "You drafted the %s%s. First up: %s, the %s." % [GameData.warrior(run["warriorId"])["name"], kit_name,
		rival_label(first), GameData.warrior(first["warriorId"])["name"]]
	var nem = nemesis_of_run(run)
	if nem != null:
		text += " Your nemesis %s is here." % nem["name"]
	toast(text)


## The run from the finished draft, without changing screens.
func _begin_drafted_run() -> void:
	var date = draft.get("daily")
	# Your alternate kit, if mastery has unlocked it and you chose it: your
	# own runs only, as the daily and a live lobby are the same for everyone.
	var picked = draft["picks"].get(Lobby.PLAYER)
	if date == null and not draft.has("live") and picked != null and kit_for(picked) != null:
		draft["kit"] = "alt"
	run = Lobby.start_run(draft)
	# A drafted run keeps its action log and roster, so a server can replay
	# it from the seed (verify.js): online play and the daily's leaderboard.
	run["roster"] = draft.get("roster")
	run["log"] = []
	if draft.get("online") != null:
		# asked: what the server answered for each round's ghost ("ghost" or
		# "none"); checked: the rounds it has checked.
		run["online"] = {"id": draft["online"], "asked": {}, "checked": 0}
		run["ghosts"] = {}
	if date != null:
		run["daily"] = date
		daily["days"][date] = Daily.record_of(run)
		save_daily()
	draft = null
	save_draft()
	title_pick = run["warriorId"]
	shop_sel = null
	shop_tab = "item"
	shop_pane = "market"
	save_run()


func request_new_run(warrior_id: String) -> void:
	if run != null and run["status"] == "shopping":
		Ui.confirm(self, "Abandon your current run (%s, round %d) and start a new one?" % [
			GameData.warrior(run["warriorId"])["name"], int(run["round"])], func(): new_run(warrior_id))
	else:
		new_run(warrior_id)


func new_run(warrior_id: String, seed_value = null) -> void:
	_drop_daily()
	draft = null
	save_draft()
	run = Run.create_run(warrior_id, new_seed() if seed_value == null else seed_value, null, 0, null, kit_for(warrior_id))
	run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(1))
	title_pick = warrior_id
	shop_sel = null
	shop_tab = "item"
	save_run()
	show_screen("shop")
	toast("New run as the %s. Buy gear, set tactics, then fight." % GameData.warrior(warrior_id)["name"])


## A Duo run (Duo): you as warrior_id with an AI partner, offline. seed: the
## one its offer was drawn from (Title's duo dialog).
func new_duo_run(warrior_id: String, partner: String, seed_value, relay_format := false) -> void:
	_drop_daily()
	draft = null
	save_draft()
	run = Duo.create_duo_run(warrior_id, partner, seed_value, kit_for(warrior_id), relay_format)
	run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(1))
	title_pick = warrior_id
	shop_sel = null
	shop_tab = "item"
	shop_pane = "market"
	save_run()
	show_screen("shop")
	toast(("Duo relay: your %s and their partner, the %s, against a pair each round. The winner of each duel stays in, wounds and all; the pair left standing wins."
		if relay_format else "Duo run: your %s and their partner, the %s, against a pair each round. Two duels: 2–0 wins, a split goes on blood left.") % [
		GameData.warrior(warrior_id)["name"], GameData.warrior(partner)["name"]])


## Asks first if a run is going (as request_new_run does).
func request_duo_run(warrior_id: String, partner: String, seed_value, relay_format := false) -> void:
	if run != null and run["status"] == "shopping":
		Ui.confirm(self, "Abandon your current run (%s, round %d) and start a Duo run?" % [
			GameData.warrior(run["warriorId"])["name"], int(run["round"])], func(): new_duo_run(warrior_id, partner, seed_value, relay_format))
	else:
		new_duo_run(warrior_id, partner, seed_value, relay_format)


func is_duo() -> bool:
	return run is Dictionary and run.get("duo") is Dictionary


var _duo_key := ""
var _duo := {}


## This round's pair and partner (Duo), worked out once a round:
## {pair: [first, second], partner, face (the one you face), choose (you
## may change it now), fights (a Duo lobby's: Duo.lobby_fights), home
## (a Duo lobby: your pair chooses), served (paired: builds are theirs)}.
func duo_round() -> Dictionary:
	if is_duo_lobby():
		return _lobby_duo_round()
	var key := "%s:%d:%d" % [Rng.seed_string(run["seed"]), int(run["round"]), run["history"].size()]
	if key != _duo_key:
		_duo = {"pair": Duo.pair_for(run), "partner": Duo.partner_of(run)}
		_duo_key = key
	_duo["face"] = int(run["duo"].get("face", 0)) if Duo.can_choose(run) else 0
	_duo["choose"] = Duo.can_choose(run)
	return _duo


## A run in a Duo lobby (Duo.create_lobby_run).
func is_duo_lobby() -> bool:
	return is_duo() and run["duo"].get("lobby") is Dictionary


## A Duo lobby's round: once paired, the builds and matchup served; before,
## the matchup the home pair has chosen so far (the lobby's view) and bots'
## builds standing in for players'.
func _lobby_duo_round() -> Dictionary:
	var round := int(run["round"])
	var served: bool = run.get("ghosts", {}).has(str(round))
	var meeting = live.get("meeting") if live is Dictionary and int(live.get("round", 0)) == round else null
	var m_face := Duo.lobby_face(run) if served else (int(meeting.get("face", 0)) if meeting is Dictionary else 0)
	# A relay lobby: your pair's lead (the index in your team of who goes
	# first), as served or as chosen so far.
	var relay_lobby := Duo.is_relay(run)
	var my_team := Duo.team_of(run["duo"]["lobby"], run["duo"]["lobby"]["seat"])
	var lead := 0
	if relay_lobby:
		lead = Duo.lobby_lead(run, my_team) if served else (int(live.get("lead", 0)) if live is Dictionary and int(live.get("round", 0)) == round else 0)
	var key := "%s:%d:%d:%s:%d:%d:%s" % [Rng.seed_string(run["seed"]), round, run["history"].size(), served, m_face, lead, JSON.stringify(Run.to_build(run)).md5_text()]
	if key == _duo_key:
		return _duo
	var r: Dictionary = run
	if not served:
		r = run.duplicate(true)
		var g: Dictionary = r.get("ghosts", {})
		g[str(round)] = {"face": m_face, "builds": {}}
		r["ghosts"] = g
	var fights := Duo.lobby_fights(r)
	var lobby: Dictionary = run["duo"]["lobby"]
	var names: Dictionary = lobby.get("names", {})
	for f in fights:
		var o: Dictionary = f["opponent"]
		var seat = o.get("seat")
		# A player not yet paired: their name, and no build to show yet.
		if seat != null and names.has(seat) and not o.has("ghost") and not served:
			o["player"] = str(names[seat])
	var pair: Array = [fights[0]["opponent"], fights[1]["opponent"]]
	var face := 0
	var champ := Run.champion_round(run) != null
	if not champ:
		# Their pair in seat order, the one you face marked.
		var theirs: Array = lobby["teams"][Duo.team_of(lobby, str(fights[0]["opponent"]["seat"]))]
		pair = [fights[0]["opponent"], fights[1]["opponent"]]
		if fights[0]["opponent"]["seat"] != theirs[0]:
			pair = [fights[1]["opponent"], fights[0]["opponent"]]
		face = 0 if pair[0] == fights[0]["opponent"] else 1
	var mate = Duo.mate_of(lobby, lobby["seat"])
	var partner := {"warriorId": lobby["picks"][mate], "build": fights[1]["build"]}
	if names.has(mate):
		partner["player"] = str(names[mate])
	var home: bool = meeting is Dictionary and meeting.get("home", false)
	var readied := _live_readied == "%s:%d" % [live_code, round]
	if relay_lobby:
		# A relay: their pair in the order they chose (seat order until it's
		# served: theirs is kept from you), a champion and a second foe in a
		# champion's round; face 0 is you first. Either of you chooses.
		if champ:
			pair = Duo.lobby_champion_pair(r)
		else:
			var other := Duo.team_of(lobby, str(pair[0]["seat"]))
			if served and Duo.lobby_lead(run, other) == 1:
				pair = [pair[1], pair[0]]
		var mine_i: int = lobby["teams"][my_team].find(lobby["seat"])
		_duo = {"pair": pair, "partner": partner, "face": 0 if lead == mine_i else 1, "fights": fights, "served": served, "home": home,
			"choose": not served and not readied, "m": m_face, "relay": true}
		_duo_key = key
		return _duo
	_duo = {"pair": pair, "partner": partner, "face": face, "fights": fights, "served": served, "home": home,
		"choose": not served and not champ and home and not readied, "m": m_face}
	_duo_key = key
	return _duo


## Which of the pair you face (0 or 1); a champion is always yours.
func duo_face() -> int:
	return int(duo_round()["face"])


func set_duo_face(i: int) -> void:
	if not is_duo() or run["status"] != "shopping" or run.get("fighting", false) or not duo_round()["choose"]:
		return
	if is_duo_lobby() and Duo.is_relay(run):
		# A relay lobby: your pair's lead, the index in your team of who goes
		# first (i: 0 you, 1 your partner).
		var rl: Dictionary = run["duo"]["lobby"]
		var mine_i: int = rl["teams"][Duo.team_of(rl, rl["seat"])].find(rl["seat"])
		var lead := mine_i if i == 0 else 1 - mine_i
		if live is Dictionary:
			live["lead"] = lead
		_duo_key = ""
		_scout_key = ""
		refresh()
		var le := await _live_post("face", {"round": int(run["round"]), "face": lead})
		if le != "":
			toast(le, "error")
		return
	if is_duo_lobby():
		# The matchup: your pair's first faces theirs face-th (Duo.lobby_duels).
		var lobby: Dictionary = run["duo"]["lobby"]
		var ours: Array = lobby["teams"][Duo.team_of(lobby, lobby["seat"])]
		var m := i if ours[0] == lobby["seat"] else 1 - i
		if live is Dictionary and live.get("meeting") is Dictionary:
			live["meeting"]["face"] = m
		_duo_key = ""
		_scout_key = ""
		refresh()
		var e := await _live_post("face", {"round": int(run["round"]), "face": m})
		if e != "":
			toast(e, "error")
		return
	run["duo"]["face"] = clampi(i, 0, 1)
	save_run()
	Sfx.play("click", -8.0, 0.0)
	refresh()


func continue_run() -> void:
	show_screen("shop")


## Back to whatever the clock is running for (the top bar's clock).
func resume() -> void:
	if draft != null:
		show_screen("draft")
	elif run != null:
		show_screen("shop" if run["status"] == "shopping" else "end")


## Saves and re-renders after a shop action; toasts the error, or ok_text.
func _after(res: Dictionary, ok_text := "", sound := "coin") -> bool:
	if res["ok"]:
		save_run()
		if sound != "":
			Sfx.play(sound, -4.0, 0.0)
		# What the build now earns (Achievements), said along with the action.
		var earned := check_achievements()
		if not earned.is_empty():
			toast(("%s  " % ok_text if ok_text != "" else "") + achievements_text(earned), "achievement")
		elif ok_text != "":
			toast(ok_text)
	else:
		Sfx.play("error", -6.0, 0.0)
		toast(res["error"], "error")
	refresh()
	return res["ok"]


func buy(i: int) -> void:
	var p = Run.preview_buy(run, i)
	if p == null:
		return
	var it: Dictionary = p["item"]
	var text: String = {
		"learn": "Learned %s." % it["name"],
		"upgrade": "Upgraded %s to %s." % [it["name"], Describe.stars(p.get("toQ", 1))],
		"replace": "Bought %s, sold %s (+%dg)." % [it["name"], GameData.item(p["replaces"]["id"])["name"], p.get("refund", 0)] if p.get("replaces") else "",
	}.get(p["action"], "Bought %s." % it["name"])
	var key: String = ("slot:" + it["slot"]) if it["slot"] not in ["perk", "relic"] else ("%s:%s" % [it["slot"], it["id"]])
	var found := int(run["discovered"])
	var from := _icon_rect("shop:%d" % i)
	var res: Dictionary = Run.buy(run, i)
	if res["ok"]:
		PlayerStats.bought(stats, it["id"])
		_write_records()
		# The slot flashes when the picture lands in it (_fly), or now.
		pulse_key = key if from.size.x <= 0.0 else ""
		shop_sel = {"kind": "slot", "slot": it["slot"]} if it["slot"] not in ["perk", "relic"] else {"kind": it["slot"], "id": it["id"]}
		shop_tab = "item"
		text = _masterwork_text(found, text)
	_after(res, text)
	if res["ok"] and from.size.x > 0.0:
		_fly(it, int(p.get("toQ", 1)) if p["action"] == "upgrade" else 1, from, key)


## Takes the last purchase back (Run.undo_buy): its gold back in full, the
## run as it was before it.
func undo_buy() -> void:
	var u = Run.last_buy(run)
	if u == null:
		return
	var back := int(u["gold"]) - int(run["gold"])
	var res := Run.undo_buy(run)
	if res["ok"]:
		PlayerStats.unbought(stats, res["id"])
		_write_records()
		shop_sel = null
	_after(res, "Took back the %s: +%dg." % [GameData.item(res.get("id", u["id"]))["name"], back])


## Where a shop picture is on screen ("shop:2"), or an empty rect.
func _icon_rect(key: String) -> Rect2:
	if screen_name != "shop" or screen == null or not ("icons" in screen):
		return Rect2()
	var icon = screen.icons.get(key)
	if icon == null or not is_instance_valid(icon) or not icon.is_visible_in_tree():
		return Rect2()
	return icon.get_global_rect()


## Buy feedback: the item's picture flies from the offer (from) to its slot
## in the loadout (key, as Shop.icons), which pops as it lands; on a phone,
## where the loadout is another pane, into that pane's button. A ★★★ shines.
func _fly(it: Dictionary, q: int, from: Rect2, key: String) -> void:
	# The shop was rebuilt: lay it out before measuring where to go.
	await get_tree().process_frame
	if screen_name != "shop" or screen == null or not ("icons" in screen):
		return
	var target = screen.icons.get(key)
	var tile = screen.pulse_targets.get(key)
	var land: Control = target if target != null and target.is_visible_in_tree() else null
	if land == null:
		land = screen.pulse_targets.get("pane:loadout")
		tile = land
	if land == null or not land.is_visible_in_tree():
		if tile != null:
			Ui.pulse(tile)
		return
	var to := land.get_global_rect()
	var ghost := ItemIcon.new(it, q, from.size.x)
	ghost.top_level = true
	ghost.z_index = 50
	add_child(ghost)
	ghost.position = from.position
	var end_scale := minf(to.size.x, to.size.y) / from.size.x if target == land else 0.5
	var a := from.get_center()
	var b := to.get_center()
	# Up and over: a control point above the higher end.
	var ctrl := (a + b) * 0.5 + Vector2(0, -absf(b.x - a.x) * 0.25 - 40.0)
	var half := from.size * 0.5
	var into_slot: bool = target == land
	var step := func(t: float) -> void:
		var p := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		ghost.position = p - half
		ghost.scale = Vector2.ONE * lerpf(1.0, end_scale, t) * (1.0 + 0.18 * sin(PI * t))
		ghost.modulate.a = 1.0 if into_slot else 1.0 - t * 0.6
	var tw := ghost.create_tween()
	tw.tween_method(step, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Weak: a refresh while it flies (a tactic set at once) frees the slot,
	# and a lambda can't be called with a freed node in its captures.
	var land_ref: WeakRef = weakref(land)
	var tile_ref = weakref(tile) if tile is Object else null
	tw.tween_callback(func():
		ghost.queue_free()
		var l = land_ref.get_ref()
		if l != null:
			_land(l, tile_ref.get_ref() if tile_ref != null else null, q))


## The slot the picture landed in: a pop, a flash, and for a ★★★ a ring of
## gold and a chime.
func _land(icon: Control, tile, q: int) -> void:
	if tile != null and is_instance_valid(tile):
		Ui.pulse(tile)
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2.ONE * 1.3
	icon.create_tween().tween_property(icon, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if q < 3:
		return
	Sfx.play("ring", -8.0, 0.0)
	var r := icon.get_global_rect()
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.box(Color.TRANSPARENT, ItemIcon.TIER_COLORS[2], int(r.size.x * 0.25), 3, 0, 0)
	ring.add_theme_stylebox_override("panel", sb)
	ring.top_level = true
	ring.z_index = 50
	add_child(ring)
	ring.position = r.position
	ring.size = r.size
	ring.pivot_offset = r.size * 0.5
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE * 2.2, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(ring.queue_free)


## A buy or the smith that made a ★★★ masterwork says so: a relic awaits.
func _masterwork_text(found: int, text: String) -> String:
	if int(run["discovered"]) > found and not run["discoveries"].is_empty():
		shop_pane = "market"
		return text + " Masterwork! Choose a free relic."
	return text


func sell_slot(slot: String) -> void:
	var e = run["loadout"].get(slot)
	var text := "" if e == null else "Sold %s (+%dg)." % [GameData.item(e["id"])["name"], Run.refund_for(e)]
	_after(Run.sell_slot(run, slot), text)


func sell_perk(id: String) -> void:
	var text := "Unlearned %s (+%dg)." % [GameData.item(id)["name"], floori(float(GameData.item(id)["cost"]) * Run.RULES["sellRefund"])]
	if shop_sel is Dictionary and shop_sel.get("id") == id:
		shop_sel = null
	_after(Run.sell_perk(run, id), text)


func sell_relic(id: String) -> void:
	var text := "Sold %s (+%dg)." % [GameData.item(id)["name"], floori(float(GameData.item(id)["cost"]) * Run.RULES["sellRefund"])]
	if shop_sel is Dictionary and shop_sel.get("id") == id:
		shop_sel = null
	_after(Run.sell_relic(run, id), text)


## Takes option i of the pending discovery (a masterwork's free relic).
func pick_discovery(i: int) -> void:
	var id: String = run["discoveries"][0]["options"][i] if not run["discoveries"].is_empty() and i < run["discoveries"][0]["options"].size() else ""
	var from := _icon_rect("discover:%d" % i)
	var res := Run.pick_discovery(run, i)
	# A relic goes to the relic row; spoils of war (gear) to its slot.
	var it: Dictionary = GameData.item(id) if id != "" else {}
	var relic: bool = id != "" and it["slot"] == "relic"
	var key := ("relic:" + id) if relic else ("slot:" + str(it.get("slot", "")))
	if res["ok"]:
		pulse_key = key if from.size.x <= 0.0 else ""
		shop_sel = {"kind": "relic", "id": id} if relic else {"kind": "slot", "slot": it["slot"]}
	elif shop_sel is Dictionary and shop_sel["kind"] == "discover":
		shop_sel = null
	_after(res, "Took %s." % it["name"] if id != "" else "")
	if res["ok"] and from.size.x > 0.0:
		_fly(it, 1, from, key)


## Duo: your partner's name, if a player's (a Duo lobby), else "your partner".
func partner_name() -> String:
	if is_duo_lobby():
		var lobby: Dictionary = run["duo"]["lobby"]
		var n = lobby.get("names", {}).get(Duo.mate_of(lobby, lobby["seat"]))
		if n != null:
			return str(n)
	return "your partner"


## Duo: gold to your partner, arriving at their next shop (Run.gift_gold).
func gift_gold(n: int) -> void:
	_after(Run.gift_gold(run, n), "Sent %s %dg: it reaches them at their next shop." % [partner_name(), n])


## Duo: the gear in a slot to your partner, stars and all (Run.gift_slot).
func gift_slot(slot: String) -> void:
	var e = run["loadout"].get(slot)
	if shop_sel is Dictionary and shop_sel.get("kind") == "slot" and shop_sel.get("slot") == slot:
		shop_sel = null
	var text := "" if e == null else "Sent %s your %s %s: it reaches them at their next shop." % [partner_name(), GameData.item(e["id"])["name"], Describe.stars(int(e["q"]))]
	_after(Run.gift_slot(run, slot), text, "click")


func skip_discovery() -> void:
	if shop_sel is Dictionary and shop_sel["kind"] == "discover":
		shop_sel = null
	_after(Run.skip_discovery(run), "", "")


func upgrade_market() -> void:
	var res := Run.upgrade_market(run)
	_after(res, "The market now offers tier %d gear." % int(run["market"]), "coin")


func toggle_freeze() -> void:
	var frozen: bool = not run.get("frozen", false)
	_after(Run.toggle_freeze(run), "Frozen: these offers stay for next round." if frozen else "Unfrozen.", "click")


## Buys a level of drill (Run.drill).
func drill() -> void:
	var res := Run.drill(run)
	_after(res, "Drill level %d: %s in all." % [int(run["drill"]), Ui.drill_text(int(run["drill"]))], "coin")


func reroll() -> void:
	if shop_sel is Dictionary and shop_sel["kind"] == "shop":
		shop_sel = null
	_after(Run.reroll(run), "Rerolled the market.", "reroll")


## Takes the round's event offer (Run.take_event).
func take_event() -> void:
	var ev: Dictionary = run["event"]
	var it: Dictionary = GameData.item(ev["item"]) if ev.has("item") else {}
	var text := ""
	match ev["id"]:
		"smith":
			text = "The smith improved your %s to %s." % [it["name"], Describe.stars(int(run["loadout"][ev["slot"]]["q"]) + 1)]
			pulse_key = "slot:" + ev["slot"]
		"veteran":
			text = "Learned %s from the veteran." % it["name"]
			pulse_key = "perk:" + it["id"]
		"caravan":
			text = "Bought %s from the caravan." % it["name"]
			pulse_key = "slot:" + it["slot"]
		"wound":
			text = "The surgeon treated your wound."
	var found := int(run["discovered"])
	var res := Run.take_event(run)
	if res["ok"]:
		text = _masterwork_text(found, text)
	if not _after(res, text):
		pulse_key = ""


func set_tactic(key: String, value: String) -> void:
	_after(Run.set_tactic(run, key, value), "", "")


## Sets the tactics switch ("Plan B"); value null clears it or keeps a tactic.
func set_switch(key: String, value) -> void:
	_after(Run.set_switch(run, key, value), "", "")


## Packs a battle supply for the next fight (Run.buy_supply).
func buy_supply(id: String) -> void:
	_after(Run.buy_supply(run, id), "Packed: %s." % GameData.supply(id)["name"], "coin")


## Unpacks a supply, for its gold back (Run.drop_supply).
func drop_supply(id: String) -> void:
	_after(Run.drop_supply(run, id), "Unpacked %s: +%dg." % [GameData.supply(id)["name"], int(GameData.supply(id)["cost"])], "click")


## Issues a battle order for the next fight (null withdraws it).
func set_order(id) -> void:
	var was = run.get("order")
	var text := ""
	if id != null:
		text = "Order issued: %s." % GameData.order(id)["name"]
	elif was != null:
		text = "Withdrew %s: +%dg." % [GameData.order(was)["name"], int(GameData.order(was)["cost"])]
	_after(Run.set_order(run, id), text)


func select_in_shop(sel) -> void:
	shop_sel = sel
	# The opponent's gear is shown where it's scouted.
	shop_tab = "scout" if _foe_sel(sel) else "item"
	refresh()


func set_shop_pane(pane: String) -> void:
	shop_pane = pane
	if pane != "scout" and _foe_sel(shop_sel):
		shop_sel = null
	refresh()


func set_shop_tab(tab: String) -> void:
	shop_tab = tab
	if tab != "scout" and _foe_sel(shop_sel):
		shop_sel = null
	refresh()


static func _foe_sel(sel) -> bool:
	return sel is Dictionary and sel.get("kind") == "foe"


## The opponent this round's fight meets (Bot.opponent_for_run), kept for
## the round so the shop can scout it. Rival bots shop before the round
## opens and know only the build you last fought with, so nothing bought
## now changes it: the scout shows the build the fight will meet.
var _scout_key := ""
var _scout := {}


func scout() -> Dictionary:
	var key := "%s:%s:%d:%d:%d:%s" % [run["warriorId"], Rng.seed_string(run["seed"]), int(run["round"]), int(run["wins"]), run["history"].size(),
		run.get("ghosts", {}).has(str(int(run["round"])))]
	if is_duo():
		key += ":duo%d:%s" % [duo_face(), _duo_key]
	if key != _scout_key:
		_scout = duo_round()["pair"][duo_face()] if is_duo() else Bot.opponent_for_run(run)
		_scout_key = key
		# Your own best run as this round's ghost: named as it is.
		if _scout.get("ghost") is Dictionary and run.get("ghosts", {}).get(str(int(run["round"])), {}).get("self", false):
			_scout["ghost"]["self"] = true
		# A lobby rival bot: their name, style and whether they're your nemesis.
		if _scout.has("seat") and not _scout.has("ghost") and run.get("lobby") is Dictionary:
			var rival: Dictionary = Lobby.rival_for(run["lobby"], int(run["round"]))
			if rival.get("name") is String:
				_scout["rival"] = {"name": rival["name"], "style": rival.get("style"), "nemesis": rival.get("nemesis", false)}
	return _scout


## Plays this round's fight. It's simulated now and recorded when it's over
## on screen (settle_fight), since a battle cry (battle_cry) can change it
## on the way. The run is marked as fighting meanwhile: leave the screen,
## or the game, and the fight is recorded as it stands, so quitting can't
## undo a loss.
func start_fight() -> void:
	if not ghost_ready():
		if not _fight_when_ready:
			toast("Ready. Waiting for the lobby…" if is_live_run() else "Finding your opponent…")
		_fight_when_ready = true
		return
	_fight_when_ready = false
	fight = _prepare_round()
	fight["pending"] = true
	run["fighting"] = true
	# If nobody watches the fight, the next shop opens a fight's length later.
	run["deadline"] = RunClock.deadline_in(RunClock.AWAY_FIGHT_SEC + RunClock.shop_sec(int(run["round"])))
	save_run()
	shop_sel = null
	show_screen("fight")


## Records the fight on screen, once: when it's over on screen, or when it's
## left early. Fills in what the result card shows.
func settle_fight() -> void:
	if not (fight is Dictionary) or not fight.get("pending", false):
		return
	fight.erase("pending")
	# The run was dropped meanwhile (abandoned): nothing to record.
	if run == null:
		return
	run.erase("fighting")
	fight.merge(_record_round(fight), true)


## Whether a battle cry can be called in the fight on screen: a run's fight
## still playing, none called yet, not in a live lobby (where both players
## must see one fight).
func can_cry() -> bool:
	return fight is Dictionary and fight.get("pending", false) and run != null and not run.get("cry") is Dictionary and not run.has("live")


## A battle cry (GameData.battle_cries()) on tick t of the fight on screen:
## logged in the run (Run.battle_cry), the fight simulated again with it
## (the same up to tick t), and played on from there.
func battle_cry(t: int, kind: String) -> bool:
	if not can_cry():
		return false
	var res := Run.battle_cry(run, t, kind)
	if not res["ok"]:
		toast(res["error"], "error")
		return false
	var keep: Dictionary = fight
	fight = _prepare_round()
	fight["pending"] = true
	fight["cried"] = {"t": t, "kind": kind}
	fight["revealed"] = keep["revealed"]
	save_run()
	return true


## A fight left mid-way by quitting the game: recorded as it stands, on the
## next start.
func _settle_left_fight() -> void:
	if run == null or not run.get("fighting", false):
		return
	fight = _prepare_round()
	fight["pending"] = true
	settle_fight()
	var left: String = fight["team"]["outcome"] if fight.has("team") else fight["outcome"]
	toast("Your last %s was decided while you were away: %s." % ["round" if fight.has("team") else "fight", {"win": "a win", "loss": "a loss"}.get(left, "a draw")])
	fight = null


## Fights this round and records the result (and the daily's), as when the
## run goes on without you. Returns what the fight screen shows.
func _resolve_round() -> Dictionary:
	var f := _prepare_round()
	f.merge(_record_round(f), true)
	return f


## The round's fight, simulated, with what the fight screen plays: the
## run isn't touched (_record_round does that).
func _prepare_round() -> Dictionary:
	if Duo.is_relay(run):
		return _prepare_relay()
	var r: Dictionary = run
	var opponent := scout()
	var you: String = GameData.warrior(r["warriorId"])["name"]
	var mine := Run.to_build(r)
	var seed := "%s:fight:%d" % [r["seed"], int(r["round"])]
	if is_duo():
		# Duo: your duel as the round sets it up, both pairs' team synergies
		# on the builds; in a Duo lobby, its seed and side too.
		var d := duo_round()
		var lf: Dictionary = (Duo.lobby_fights(r) if is_duo_lobby() else Duo.duo_fights(r, duo_face(), d["pair"], d["partner"]))[0]
		mine = lf["build"]
		opponent = lf["opponent"]
		seed = lf["seed"]
	var names := {"a": "Your %s" % you, "b": opponent_name(opponent)}
	var arena = Arena.arena_for_run(r)
	# The battlefield, and the duel custom of the run's twist if it has one.
	var rules := Arena.fight_rules_for_run(r)
	# A live opponent may have you fight as side b: the result is mirrored,
	# so you're still a here (Bot.fight_opponent).
	var result := Bot.fight_opponent(mine, opponent, seed, rules.merged({"names": names}))
	# The fight as a code to share or watch again (Replay); the round's tile
	# on the end screen keeps it. It's the fight as simulated, sides and all.
	var fc := {"a": mine, "b": opponent["build"], "seed": seed, "arena": arena, "names": names, "round": int(r["round"])}
	if opponent.get("side") == "b":
		fc = {"a": opponent["build"], "b": mine, "seed": seed, "arena": arena, "names": {"a": names["b"], "b": names["a"]}, "round": int(r["round"])}
	if rules.has("custom"):
		fc["custom"] = rules["custom"]
	var code := Replay.encode_fight(fc)
	var outcome := "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw")
	var round := int(r["round"])
	var before := {"warriorId": r["warriorId"], "round": r["round"], "wins": r["wins"], "lives": r["lives"], "gold": r["gold"]}
	# For "What would have won" (WhatIf): the fight as it was set up.
	var what_if := {"build": mine, "arena": arena, "rules": rules, "seed": seed, "market": int(r.get("market", 1)), "mutator": r.get("mutator")}
	var summary := {"opponent": opponent["warriorId"], "method": result["method"], "ticks": result["ticks"], "code": code}
	if opponent.get("ghost") is Dictionary and opponent["ghost"].get("name") != null:
		summary["ghost"] = opponent["ghost"]["name"]
	var out := {"result": result, "opponent": opponent, "outcome": outcome, "round": round, "before": before, "revealed": false,
		"code": code, "whatif": what_if, "summary": summary}
	if is_duo():
		_prepare_duo(out, rules, arena)
	return out


## A relay round (Duo.relay_fights): its duels in order, chained for the
## fight screen ("duo_next"), the last showing the round's result
## ("relay_last"); "relay" says whose duel each is and how the relay went.
## "mine" is your own last duel ({outcome, result, opponent}), or null if
## your partner held without you: recruiting, achievements and the coach go
## by it.
func _prepare_relay() -> Dictionary:
	var r: Dictionary = run
	var d := duo_round()
	var arena = Arena.arena_for_run(r)
	var rules := Arena.fight_rules_for_run(r)
	var lobby_run := is_duo_lobby()
	var played := Duo.lobby_relay(r) if lobby_run else Duo.relay_fights(r, duo_face(), d["pair"], d["partner"], rules)
	var team: Dictionary = played["team"]
	var round := int(r["round"])
	var before := {"warriorId": r["warriorId"], "round": r["round"], "wins": r["wins"], "lives": r["lives"], "gold": r["gold"]}
	var seq: Array = played["fights"].map(func(x): return {"who": x["who"], "foe": x["opponent"]["warriorId"], "outcome": x["outcome"], "name": opponent_name(x["opponent"]) if x["opponent"].has("champion") else null})
	var shown: Array = []
	var mine = null
	var n: int = played["fights"].size()
	for k in n:
		var f: Dictionary = played["fights"][k]
		var w: String = GameData.warrior(f["build"]["warriorId"])["name"]
		var mate = d["partner"].get("player") if f["who"] == "partner" else null
		var names := {"a": ("%s’s %s" % [mate, w]) if mate != null else "Your %s" % w, "b": opponent_name(f["opponent"])}
		var result: Dictionary = f["result"]
		result["names"] = names
		var fc := {"a": f["build"], "b": f["opponent"]["build"], "seed": f["seed"], "arena": arena, "names": names, "round": round}
		# A lobby relay's duel fought from the other pair's side: the code is
		# the fight as simulated (the result is mirrored, so you're still a).
		if f["opponent"].get("side") == "b":
			fc = {"a": f["opponent"]["build"], "b": f["build"], "seed": f["seed"], "arena": arena, "names": {"a": names["b"], "b": names["a"]}, "round": round}
		if rules.has("custom"):
			fc["custom"] = rules["custom"]
		if f["who"] == "you":
			mine = {"outcome": f["outcome"], "result": result, "opponent": f["opponent"]}
		shown.append({"result": result, "opponent": f["opponent"], "outcome": f["outcome"], "round": round, "before": before, "revealed": false,
			"code": Replay.encode_fight(fc), "team": team, "relay_last": k == n - 1, "partner_duel": false,
			"relay": {"k": k, "n": n, "who": f["who"], "seq": seq, "champion": played["fights"][0]["opponent"].get("champion")},
			"title": "Round %d · relay, duel %d" % [round, k + 1]})
	for k in range(n - 1, 0, -1):
		shown[k - 1]["duo_next"] = shown[k]
	var out: Dictionary = shown[0]
	out["summary"] = Duo.relay_summary(played["fights"], team, r["duo"]["partner"])
	out["summary"]["code"] = out["code"]
	out["mine"] = mine
	return out


## A Duo round (Duo): your partner's duel, played after yours on the fight
## screen ("duo_next"), and the team's result ("team"), what the run records.
func _prepare_duo(f: Dictionary, rules: Dictionary, arena) -> void:
	var r: Dictionary = run
	var d := duo_round()
	var fights := Duo.lobby_fights(r) if is_duo_lobby() else Duo.duo_fights(r, duo_face(), d["pair"], d["partner"])
	var pf: Dictionary = fights[1]
	var mate_name = d["partner"].get("player")
	var pw: String = GameData.warrior(pf["build"]["warriorId"])["name"]
	var names := {"a": ("%s’s %s" % [mate_name, pw]) if mate_name != null else "Your %s" % pw, "b": opponent_name(pf["opponent"])}
	# A Duo lobby's duel may be fought as side b: mirrored, your pair is a.
	var presult := Bot.fight_opponent(pf["build"], pf["opponent"], pf["seed"], rules.merged({"names": names}))
	var fc := {"a": pf["build"], "b": pf["opponent"]["build"], "seed": pf["seed"], "arena": arena, "names": names, "round": int(r["round"])}
	if pf["opponent"].get("side") == "b":
		fc = {"a": pf["opponent"]["build"], "b": pf["build"], "seed": pf["seed"], "arena": arena, "names": {"a": names["b"], "b": names["a"]}, "round": int(r["round"])}
	if rules.has("custom"):
		fc["custom"] = rules["custom"]
	var team := Duo.team_outcome([f["result"], presult])
	var mine := {"result": f["result"], "outcome": f["outcome"], "opponent": f["opponent"], "build": fights[0]["build"]}
	var theirs := {"result": presult, "outcome": Duo.outcome_of(presult), "opponent": pf["opponent"], "build": pf["build"]}
	f["team"] = team
	f["duel"] = f["outcome"]
	f["summary"].merge(Duo.duo_summary([mine, theirs], team), true)
	f["duo_next"] = {"result": presult, "opponent": pf["opponent"], "outcome": theirs["outcome"], "round": f["round"], "before": f["before"],
		"revealed": false, "code": Replay.encode_fight(fc), "team": team, "partner_duel": true,
		"title": "Round %d · your partner's duel" % int(r["round"]),
		"mine": {"outcome": f["outcome"], "opponent": f["opponent"]["warriorId"], "champion": f["opponent"].get("champion")}}


## Records the prepared fight (_prepare_round) in the run, the records and
## the rest. Returns what it adds to the fight: {recruit, earned, codex}.
func _record_round(f: Dictionary) -> Dictionary:
	var r: Dictionary = run
	var outcome: String = f["outcome"]
	var opponent: Dictionary = f["opponent"]
	var result: Dictionary = f["result"]
	var round := int(f["round"])
	var summary: Dictionary = f["summary"]
	# A relay: records go by your own last duel, and by none if you didn't
	# fight (the round, for the codex).
	var relay_round: bool = f.has("relay")
	var own = f.get("mine") if relay_round else null
	if relay_round and own is Dictionary:
		outcome = own["outcome"]
		result = own["result"]
	var fought: bool = not relay_round or own is Dictionary
	# The collection codex (Codex): the items you fought with, as you fought.
	var codex_new := Codex.mark_fight(stats, r, outcome if fought else f["team"]["outcome"]).size()
	# A Duo round: the run records the team's result.
	Run.record_result(r, f["team"]["outcome"] if f.has("team") else outcome, summary, opponent["build"])
	if relay_round and own is Dictionary:
		opponent = own["opponent"]
	if r.get("duo") is Dictionary:
		r["duo"].erase("face")
	# A Duo lobby: your partner's gift, served with the round, arrives now.
	if is_duo_lobby() and r["status"] == "shopping":
		var gh = r.get("ghosts", {}).get(str(round))
		var g = gh.get("gift") if gh is Dictionary else null
		Duo.receive_served_gift(r, round)
		if Run.valid_gift(g):
			toast("%s sent you %s." % [partner_name(), ("%dg" % int(g["gold"])) if g.has("gold") else
				"their %s %s: take it in the shop" % [GameData.item(g["item"]["id"])["name"], Describe.stars(int(g["item"]["q"]))]])
	if r.get("crowned", false):
		codex_new += Codex.mark(stats, r, Codex.CROWNED).size()
	var codex_done := Codex.settle(records, stats)
	if codex_new > 0:
		_write_records()
	# What beat you, for the shop to mark offers that answer it.
	coach = {}
	if fought and outcome != "win":
		var ins := FightInsight.for_player(result)
		if not ins.is_empty() and not ins["wants"].is_empty():
			coach = {"seed": r["seed"], "round": round, "wants": ins["wants"], "text": ins["text"]}
	save_run()
	_check_run()
	# A rival who beats you twice becomes your nemesis; beating one settles it.
	if not is_live_run() and not r.has("live"):
		var ev := PlayerStats.rival_fight(stats, r, Daily.today())
		if ev != "":
			nemesis_news = {"event": ev, "name": opponent.get("rival", {}).get("name", ""), "warriorId": opponent["warriorId"]}
			_write_records()
	if r.get("daily") != null and r["status"] != "shopping":
		send_daily(r)
	if r["status"] != "shopping":
		_record_run(r)
		# A crown unlocks the next Heroic level (not a Duo run's: it isn't Heroic).
		var up = Unlocks.record_crown(profile, r) if not r.has("duo") else null
		if up != null:
			heroic_news = {"seed": Rng.seed_string(r["seed"]), "level": up}
			save_profile()
	if r.get("daily") != null:
		daily["days"][r["daily"]] = Daily.record_of(r)
		save_daily()
	# A win over a warrior you haven't recruited counts towards recruiting it.
	var recruit := {}
	var them_id: String = opponent["warriorId"]
	if fought and not Unlocks.is_unlocked(profile, them_id):
		var got = Unlocks.record_fight(profile, them_id, outcome, r["seed"])
		if outcome == "win":
			save_profile()
		var prog := Unlocks.recruit_progress(profile, them_id)
		recruit = {"id": them_id, "recruited": got != null, "wins": prog["wins"], "need": prog["need"]}
	# What the fight earned, the run's end and a recruit included.
	var earned := check_achievements({"outcome": outcome, "blood": result["final"]["a"]["blood"], "ticks": result["ticks"]} if fought else null)
	return {"recruit": recruit, "earned": earned, "codex": codex_done}


## Where a replay goes back to when it's done.
var _replay_back := "title"


## Plays the fight a code holds (Replay) on the fight screen, outside any
## run: nothing is recorded. Returns "" or why the code can't be played.
## spectate: a fight between others (the lobby playing on, a live lobby
## watched): the fight screen names its winner, not Victory or Defeat.
func watch_code(code: String, spectate := false) -> String:
	var d := Replay.decode_fight(code)
	if not d["ok"]:
		return d["error"]
	var f: Dictionary = d["fight"]
	var opts := {"arena": f["arena"]}
	if f.get("custom") != null:
		opts["custom"] = f["custom"]
	if f["names"] is Dictionary:
		opts["names"] = f["names"]
	var result := Combat.simulate_fight(f["a"], f["b"], f["seed"], opts)
	var opponent := {"warriorId": f["b"]["warriorId"], "build": f["b"]}
	# A champion is known by name; they fight on their home ground.
	if f["names"] is Dictionary:
		for id in GameData.champion_ids():
			if GameData.champions()[id]["name"] == f["names"]["b"]:
				opponent["champion"] = {"id": id, "name": f["names"]["b"], "kind": "replay"}
	if screen_name != "fight":
		_replay_back = screen_name if screen_name in ["title", "end", "lab", "lobby", "picks"] else "title"
	shop_sel = null
	fight = {"result": result, "opponent": opponent, "outcome": "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw"),
		"round": int(f["round"]) if f["round"] != null else 0, "before": null, "revealed": false, "replay": true, "spectate": spectate,
		"code": Replay.encode_fight(f) if d["sameRules"] else str(code).strip_edges()}
	show_screen("fight")
	if not d["sameRules"]:
		toast("This code is from another version of the game: the fight may not play out as it did.")
	return ""


## The run's build as a build code (Replay.encode_build), or "" with no run.
func build_code() -> String:
	if run == null:
		return ""
	var name := "%s %s" % [player_name(), GameData.warrior(run["warriorId"])["name"]] if player_name() != "" else ""
	return Replay.encode_build({"build": Run.to_build(run), "name": name if name != "" else null, "round": int(run["round"])})


## The name you go by online and in duels, or "".
func player_name() -> String:
	return str(online.get("name", "")) if online is Dictionary else ""


func copy_build_code() -> void:
	var code := build_code()
	if code == "":
		return
	DisplayServer.clipboard_set(code)
	toast("Build code copied. Send it to a friend: they paste it in Duel a friend, on the main menu.")


## A duel between two build codes (Replay.duel_fight), watched like a fight
## code: nothing is recorded. Returns "" or why it can't be fought.
func duel(mine: String, theirs: String) -> String:
	var d := Replay.duel_fight(mine, theirs)
	if not d["ok"]:
		return d["error"]
	var e := watch_code(Replay.encode_fight(d["fight"]))
	if e == "" and not d["sameRules"]:
		toast("A build code is from another version of the game: your friend may see a different fight.")
	return e


## Copies the fight's code (Replay) to share.
func copy_fight_code(code: String) -> void:
	DisplayServer.clipboard_set(code)
	toast("Fight code copied. Paste it in Watch, on the main menu, to see it again.")


## Checks the run for achievements (Achievements.check) and saves any
## earned. fight: after a fight, {outcome, blood, ticks}.
func check_achievements(fight = null) -> Array:
	if run == null:
		return []
	var earned := Achievements.check(profile, run, fight)
	if not earned.is_empty():
		save_profile()
	return earned


func achievement_name(id: String) -> String:
	for a in GameData.achievements():
		if a["id"] == id:
			return a["name"]
	return id


## "Achievement: Masterwork", or "Achievements: A, B".
func achievements_text(ids: Array) -> String:
	return "Achievement%s: %s" % ["" if ids.size() == 1 else "s", ", ".join(ids.map(achievement_name))]


func after_fight() -> void:
	settle_fight()
	# A Duo round: your partner's duel next, then the team's result.
	if fight is Dictionary and fight.get("duo_next") is Dictionary:
		var next: Dictionary = fight["duo_next"]
		fight.erase("duo_next")
		fight = next
		show_screen("fight")
		return
	if fight is Dictionary and fight.get("scenario", false):
		scenario_open = true
		show_screen("scenarios")
		return
	if fight is Dictionary and fight.get("stand", false):
		show_screen("stand")
		return
	if fight is Dictionary and fight.get("replay", false):
		show_screen(_replay_back if not (_replay_back in ["end", "lobby"]) or run != null else "title")
		return
	# A run that ended tells of its nemesis on the end screen, not over it.
	if run["status"] != "shopping" and not nemesis_news.is_empty():
		end_nemesis = nemesis_news.merged({"seed": Rng.seed_string(run["seed"])})
		nemesis_news = {}
	_nemesis_toast()
	if run["status"] == "shopping":
		# The shop's full time, from when you get there.
		run["deadline"] = RunClock.deadline_in(RunClock.shop_sec(int(run["round"])))
		save_run()
	show_screen("shop" if run["status"] == "shopping" else "end")


## After a lost fight: what would have helped (FightInsight "wants"), for
## the shop to mark offers that answer it. {seed, round, wants, text}, or
## {} (it's for the run with that seed, until the next fight).
var coach := {}


## What the last fight changed about your nemesis (PlayerStats.rival_fight),
## told once the fight is over: {event, name, warriorId}, or {}.
var nemesis_news := {}
## The nemesis news of a run that just ended, for its end screen: as
## nemesis_news, with the run's seed.
var end_nemesis := {}


func _nemesis_toast() -> void:
	if nemesis_news.is_empty():
		return
	var n := nemesis_news
	nemesis_news = {}
	toast(nemesis_text(n), {"new": "error", "settled": "achievement"}.get(n["event"], "info"))


# ── The lobby plays on (PlayOn) ────────────────────────────────────────────

## The finished run's lobby playing on: {seed, state (PlayOn), before (the
## seats before the newest round, shown until its results are), revealed,
## watched: {fight index: true}, view: the round shown}. Kept for the run in
## memory; a new run starts it over.
var play_on := {}


## Whether the run is over and has a lobby of rivals to watch play on. Not a
## live lobby's run: its rivals are players.
func can_play_on() -> bool:
	return run != null and run["status"] != "shopping" and run.get("lobby") is Dictionary and not run["lobby"].get("rivals", []).is_empty() and not is_live_lobby_run()


func open_play_on() -> void:
	if not can_play_on():
		return
	if play_on.get("seed") != Rng.seed_string(run["seed"]):
		play_on = {"seed": Rng.seed_string(run["seed"]), "state": PlayOn.start(run), "before": null, "revealed": true, "watched": {}, "view": 0,
			"calls": {}, "scored": {}, "tally": {"made": 0, "right": 0, "hows": 0}}
	lobby_live = false
	show_screen("lobby")


## The run's last round: the lobby catches up to it before you watch on.
func play_on_caught_up() -> bool:
	return int(play_on["state"]["round"]) >= int(run["history"].back()["round"]) if not run["history"].is_empty() else true


## Plays the lobby's next round; its results wait until revealed (or, while
## catching up to your exit, show at once).
func play_on_next(reveal := false) -> void:
	var st: Dictionary = play_on["state"]
	if PlayOn.is_done(st):
		return
	var catching := not play_on_caught_up()
	# The round shown until now: its results show from here on.
	score_play_on_round()
	play_on["before"] = st["seats"].duplicate(true)
	PlayOn.play_round(st, run)
	# A champions' round changes nothing in the table: on to the next.
	while not catching and st["rounds"].back()["loot"] and not PlayOn.is_done(st):
		PlayOn.play_round(st, run)
	play_on["revealed"] = catching or reveal
	play_on["watched"] = {}
	play_on["view"] = int(st["round"])


func play_on_reveal() -> void:
	play_on["revealed"] = true
	score_play_on_round()


# ── Pick the winner (Calls) ────────────────────────────────────────────────

## Your call on a fight of the lobby playing on, by "round:index":
## {w: "a" | "b", how: method or ""}.
func call_play_on(round: int, i: int, w: String, how := "") -> void:
	var key := "%d:%d" % [round, i]
	if play_on["scored"].has(key):
		return
	play_on["calls"][key] = {"w": w, "how": how}


## Scores the calls on the newest round (or only fight `only` of it) whose
## results now show. Returns how many it scored.
func score_play_on_round(only := -1) -> int:
	var st: Dictionary = play_on.get("state", {})
	if st.is_empty() or st["rounds"].is_empty():
		return 0
	var rec: Dictionary = st["rounds"].back()
	var n := 0
	for i in rec["fights"].size():
		if only >= 0 and i != only:
			continue
		var key := "%d:%d" % [int(rec["round"]), i]
		var c = play_on["calls"].get(key)
		if c == null or play_on["scored"].has(key):
			continue
		var f: Dictionary = rec["fights"][i]
		var v := Calls.judge(c, f["outcome"], f.get("method"))
		play_on["scored"][key] = v
		Calls.count(stats, v)
		var t: Dictionary = play_on["tally"]
		t["made"] += 1
		t["right"] += 1 if v["right"] else 0
		t["hows"] += 1 if v["how"] else 0
		n += 1
	if n > 0:
		save_records()
	return n


## A live lobby's fight by key, for calls: "round|a|b|champion".
static func live_key(f: Dictionary) -> String:
	return "%d|%s|%s|%s" % [int(f["round"]), str(f.get("a")), str(f.get("b")), str(f.get("champion"))]


func call_live(f: Dictionary, w: String, how := "") -> void:
	var key := live_key(f)
	if live_watch_scored.has(key):
		return
	live_watch_calls[key] = {"w": w, "how": how}


## Whether a live round's results show: rounds there when you started
## watching do; later ones once you show them (live_reveal).
func live_round_shown(round: int) -> bool:
	return live_watch_shown.has(round)


## Shows a live round's results (or one fight's, watched), scoring the calls on them.
func live_reveal(round: int, only: Dictionary = {}) -> void:
	if only.is_empty():
		live_watch_shown[round] = true
	var n := 0
	var fights: Array = live_watch_view.get("fights", []) if live_watch_view is Dictionary else []
	for f in fights:
		if int(f["round"]) != round or (not only.is_empty() and live_key(f) != live_key(only)):
			continue
		var key := live_key(f)
		live_watch_seen[key] = true
		var c = live_watch_calls.get(key)
		if c == null or live_watch_scored.has(key):
			continue
		var v := Calls.judge(c, f["outcome"], f.get("method"))
		live_watch_scored[key] = v
		Calls.count(stats, v)
		n += 1
	if n > 0:
		save_records()


## A seat's name as the lobby shows it: "You", "Kit (Brawler)".
func seat_label(seat: String) -> String:
	if seat == Lobby.PLAYER:
		return "You"
	for rv in run["lobby"]["rivals"]:
		if rv["seat"] == seat:
			return rival_label(rv)
	return seat


## A seat's fighter by name: "Your Knight", "Kit’s Spartan".
func seat_fighter(seat: String) -> String:
	var st: Dictionary = play_on["state"]
	var w: String = GameData.warrior(st["seats"][seat]["warriorId"])["name"]
	if seat == Lobby.PLAYER:
		return "Your %s" % w
	for rv in run["lobby"]["rivals"]:
		if rv["seat"] == seat and rv.get("name") is String:
			return "%s’s %s" % [rv["name"], w]
	return "Rival %s" % w


## Watches one of the lobby's fights (a PlayOn round's fight record).
func watch_lobby_fight(round: int, f: Dictionary) -> void:
	if f.get("fight") == null:
		var h = null
		for x in run["history"]:
			if int(x["round"]) == round:
				h = x
		if h != null and str(h.get("code", "")) != "":
			watch_code(h["code"])
		return
	var fi: Dictionary = f["fight"]
	var b_name := ""
	match str(f["b"]):
		"champion":
			b_name = GameData.champions()[Run.champions_for_run(run)["final"]]["name"]
		"field":
			b_name = "A wandering %s" % GameData.warrior(fi["b"]["warriorId"])["name"]
		_:
			b_name = seat_fighter(f["b"])
	var fc := {"a": fi["a"], "b": fi["b"], "seed": fi["seed"], "arena": fi["arena"], "round": round,
		"names": {"a": seat_fighter(f["a"]), "b": b_name}}
	if fi.get("custom") != null:
		fc["custom"] = fi["custom"]
	watch_code(Replay.encode_fight(fc), true)


## What happened with your nemesis: {event: new | again | settled, name, warriorId}.
static func nemesis_text(n: Dictionary) -> String:
	var w: String = GameData.warrior(n["warriorId"])["name"]
	match n["event"]:
		"new":
			return "%s’s %s has beaten you twice. %s is your nemesis now, and will be back in your next runs." % [n["name"], w, n["name"]]
		"again":
			return "Your nemesis %s beat you again." % n["name"]
		"settled":
			return "You beat your nemesis %s. Score settled." % n["name"]
	return ""


## The kit your next run as `warrior_id` starts with: "alt" if mastery has
## unlocked its alternate kit and you chose it (set_kit), else null.
func kit_for(warrior_id: String) -> Variant:
	if stats.get("kits", {}).get(warrior_id) == "alt" and Mastery.alt_kit_open(records, warrior_id):
		return "alt"
	return null


## Chooses a warrior's starting kit for your next runs: its alternate one
## (once mastery unlocks it) or its usual one.
func set_kit(warrior_id: String, alt: bool) -> void:
	if alt and Mastery.alt_kit_open(records, warrior_id):
		stats["kits"][warrior_id] = "alt"
	else:
		stats["kits"].erase(warrior_id)
	_write_records()
	refresh()


## A lobby rival as the shop and the draft name them: "Ulla (Hoarder)", or
## "Rival 3" for a rival from before names.
static func rival_label(rival: Dictionary) -> String:
	if not (rival.get("name") is String):
		return "Rival %s" % str(rival.get("seat", "")).substr(1)
	var style := PlayerStats.style_name(rival.get("style"))
	return "%s (%s)" % [rival["name"], style] if style != "" else str(rival["name"])


## The nemesis in a run's lobby: {name, style, warriorId}, or null.
static func nemesis_of_run(r) -> Variant:
	if not (r is Dictionary) or not (r.get("lobby") is Dictionary):
		return null
	for rival in r["lobby"]["rivals"]:
		if rival.get("nemesis", false):
			return {"name": rival["name"], "style": rival["style"], "warriorId": rival["warriorId"]}
	return null


func request_abandon() -> void:
	Ui.confirm(self, "Abandon this run? It can't be resumed.", clear_run)


func clear_run() -> void:
	if is_live_run():
		live_leave()
	_drop_daily()
	# A fight still playing goes with the run.
	if fight is Dictionary and fight.get("pending", false):
		fight = null
	run = null
	save_run()
	show_screen("title")


func home() -> void:
	settle_fight()
	if _end_unseen and run != null and run["status"] != "shopping":
		show_screen("end")
		return
	show_screen("title")


## The roster: every warrior, the selected one large (Warriors screen).
func open_warriors() -> void:
	show_screen("warriors")


func open_lab() -> void:
	show_screen("lab")


## Opens a debate code (Replay) in Settle the debate and runs it. Returns ""
## or why the code can't be run.
func open_debate_code(code: String) -> String:
	var d := Replay.decode_debate(code)
	if not d["ok"]:
		return d["error"]
	var spec: Dictionary = d["debate"]
	if spec["n"] > 5000:
		return "That debate is too long to run here: 5,000 fights at most."
	if screen_name != "lab":
		show_screen("lab")
	screen.start_spec(spec)
	if not d["sameRules"]:
		toast("This code is from another version of the game: the answer may differ from the one it was shared with.")
	return ""


func open_armory() -> void:
	show_screen("armory")


func open_achievements() -> void:
	show_screen("achievements")


# ── Historical scenarios (Scenario; ui/screens/scenarios.gd) ───────────────

func open_scenarios() -> void:
	scenario_open = false
	show_screen("scenarios")


## Opens a battle: the one in progress if it's this one (unless fresh),
## else from the start with the default choices.
func open_scenario(id: String, fresh := false) -> void:
	var scn = Scenario.by_id(id)
	if scn == null:
		return
	if fresh or not (scenario is Dictionary) or scenario["id"] != id:
		var log: Array = []
		for f in scn["fights"]:
			log.append([])
		var tactics: Dictionary = scenario["tactics"] if scenario is Dictionary and scenario["id"] == id else GameData.default_tactics().duplicate()
		var picks: Dictionary = scenario["picks"] if scenario is Dictionary and scenario["id"] == id else Scenario.default_picks(scn)
		scenario = {"id": id, "fight": 0, "log": log, "picks": picks, "tactics": tactics}
		save_scenario()
	scenario_open = true
	if screen_name == "scenarios":
		refresh()
	else:
		show_screen("scenarios")


func close_scenario() -> void:
	scenario_open = false
	if screen_name == "scenarios":
		refresh()
	else:
		show_screen("scenarios")


func set_scenario_pick(slot: String, id) -> void:
	if scenario is Dictionary:
		scenario["picks"][slot] = id
		save_scenario()
		refresh()


func set_scenario_tactic(key: String, value: String) -> void:
	if scenario is Dictionary:
		scenario["tactics"][key] = value
		save_scenario()
		refresh()


## The stars earned in a battle, best of every time it was played:
## {done, flawless, goal} (PlayerStats).
func scenario_stars(id: String) -> Dictionary:
	return stats.get("scenarios", {}).get(id, {})


## Fights the battle's next fight and shows it. The attempt is logged first,
## so leaving mid-fight doesn't undo it.
func scenario_fight() -> void:
	if not (scenario is Dictionary):
		return
	var scn = Scenario.by_id(scenario["id"])
	var i := int(scenario["fight"])
	if scn == null or i >= scn["fights"].size():
		return
	var f: Dictionary = scn["fights"][i]
	var names := {"a": "Your %s" % GameData.warrior(scn["warriorId"])["name"], "b": f["name"]}
	var attempt: int = scenario["log"][i].size()
	var r := Scenario.fight(scn, i, scenario["picks"], scenario["tactics"], attempt, names)
	scenario["log"][i].append(r["entry"])
	if r["entry"]["won"]:
		scenario["fight"] = i + 1
		if i + 1 >= scn["fights"].size():
			_record_scenario(scn)
	save_scenario()
	var result: Dictionary = r["result"]
	var foe := Scenario.foe_build(scn, i)
	var code := Replay.encode_fight({"round": null, "seed": result["seed"], "arena": f.get("arena"), "names": names,
		"a": result["builds"]["a"], "b": foe})
	shop_sel = null
	fight = {"result": result, "opponent": {"warriorId": f["warriorId"], "build": foe, "name": f["name"]},
		"outcome": "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw"),
		"round": 0, "before": null, "revealed": false, "replay": true, "scenario": true,
		"title": "%s · fight %d of %d" % [scn["name"], i + 1, scn["fights"].size()], "code": code}
	show_screen("fight")


# ── Last stand (LastStand; ui/screens/stand.gd) ────────────────────────────

## Opens today's stand: the one going, or a new one with the day's warrior.
func open_stand() -> void:
	var today := Daily.today()
	if not (stand is Dictionary) or stand["date"] != today:
		stand = LastStand.create_stand(today)
		save_stand()
	show_screen("stand")
	# A stand that ended offline goes to the board now; the board shows at the end.
	if stand["status"] == "over":
		if not stand_ranks.has(today):
			send_stand()
		else:
			load_stand_board()


## Fights the stand's next foe and shows it. Saved first, so leaving
## mid-fight doesn't undo it.
func stand_fight() -> void:
	if not (stand is Dictionary) or stand["status"] != "ready":
		return
	var i: int = stand["history"].size()
	var me := LastStand.stand_build(stand)
	var r := LastStand.fight(stand)
	if not r["ok"]:
		toast(r["error"])
		return
	var foe: Dictionary = r["foe"]
	if stand["status"] == "over":
		stand_days[stand["date"]] = maxi(int(stand_days.get(stand["date"], 0)), int(stand["beaten"]))
	save_stand()
	if stand["status"] == "over":
		send_stand()
	var result: Dictionary = r["result"]
	var names := {"a": "Your %s" % GameData.warrior(stand["warriorId"])["name"], "b": "Foe %d · %s" % [i + 1, GameData.warrior(foe["warriorId"])["name"]]}
	result["names"] = names
	var code := Replay.encode_fight({"round": null, "seed": result["seed"], "arena": null, "names": names, "a": me, "b": foe["build"]})
	shop_sel = null
	fight = {"result": result, "opponent": {"warriorId": foe["warriorId"], "build": foe["build"], "name": names["b"]},
		"outcome": "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw"),
		"round": 0, "before": null, "revealed": false, "replay": true, "stand": true,
		"title": "Last stand · foe %d" % (i + 1), "code": code}
	show_screen("fight")


func stand_take(i: int) -> void:
	if stand is Dictionary and LastStand.take(stand, i)["ok"]:
		save_stand()
		refresh()


func stand_leave() -> void:
	if stand is Dictionary and LastStand.leave(stand)["ok"]:
		save_stand()
		refresh()


func set_stand_tactic(key: String, value: String) -> void:
	if stand is Dictionary and LastStand.set_tactic(stand, key, value)["ok"]:
		save_stand()
		refresh()


## A finished stand, for the day's board (POST /v1/stand/:date): today's
## only, once. Your place is kept with the stand.
func send_stand() -> void:
	if not (stand is Dictionary) or stand["status"] != "over" or not is_registered():
		return
	var date: String = stand["date"]
	if date != Daily.today() or stand_ranks.has(date):
		return
	var res := await net.api(HTTPClient.METHOD_POST, "/v1/stand/%s" % date, {"stamp": Replay.rules_stamp(), "log": stand["log"]})
	if res["ok"] or res["status"] == 409:
		var data: Dictionary = res["data"] if res["data"] is Dictionary else {}
		stand_ranks[date] = {"rank": int(data.get("rank", 0)), "players": int(data.get("players", 0))}
		save_stand()
		if res["ok"]:
			toast("Today's Last stand: you're #%d of %d." % [stand_ranks[date]["rank"], stand_ranks[date]["players"]])
		load_stand_board()
	elif res["status"] != 0:
		toast("The board didn't take your stand. %s" % res["error"], "error")


## The day's board (GET /v1/stand/:date), into stand_board.
func load_stand_board() -> void:
	if not is_registered() or not (stand is Dictionary) or stand_board.get("busy", false):
		return
	var date: String = stand["date"]
	stand_board = {"date": date, "data": stand_board.get("data") if stand_board.get("date") == date else null, "busy": true, "error": ""}
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/stand/%s" % date)
	stand_board["busy"] = false
	if r["ok"]:
		stand_board["data"] = r["data"]
	else:
		stand_board["error"] = r["error"]
	if screen_name == "stand":
		refresh()


func save_stand() -> void:
	var f := FileAccess.open(stand_path, FileAccess.WRITE)
	if f == null:
		return
	var cur = null
	if stand is Dictionary:
		cur = {"date": stand["date"], "warriorId": stand["warriorId"], "log": stand["log"]}
	f.store_string(JSON.stringify({"stand": cur, "days": stand_days, "ranks": stand_ranks}))


func _load_stand() -> void:
	stand = null
	stand_days = {}
	if not FileAccess.file_exists(stand_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(stand_path))
	if not (d is Dictionary):
		return
	if d.get("days") is Dictionary:
		for k in d["days"]:
			stand_days[str(k)] = int(d["days"][k])
	stand_ranks = {}
	if d.get("ranks") is Dictionary:
		for k in d["ranks"]:
			var rk = d["ranks"][k]
			if rk is Dictionary:
				stand_ranks[str(k)] = {"rank": int(rk.get("rank", 0)), "players": int(rk.get("players", 0))}
	var cur = d.get("stand")
	if cur is Dictionary and cur.get("log") is Array:
		var r := LastStand.replay_stand(str(cur.get("date", "")), str(cur.get("warriorId", "")), cur["log"])
		if r["ok"]:
			stand = r["stand"]


## A finished battle's stars, kept with the best of every time (stats).
func _record_scenario(scn: Dictionary) -> void:
	var st := Scenario.stars(scn, scenario["log"])
	var all: Dictionary = stats.get("scenarios", {})
	var had: Dictionary = all.get(scn["id"], {})
	all[scn["id"]] = {"done": had.get("done", false) or st["done"], "flawless": had.get("flawless", false) or st["flawless"],
		"goal": had.get("goal", false) or st["goal"]}
	stats["scenarios"] = all
	save_records()


func save_scenario() -> void:
	if scenario == null:
		if FileAccess.file_exists(scenario_path):
			DirAccess.remove_absolute(scenario_path)
		return
	var f := FileAccess.open(scenario_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(scenario))


func _load_scenario() -> void:
	scenario = null
	if not FileAccess.file_exists(scenario_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(scenario_path))
	if not (d is Dictionary) or Scenario.by_id(str(d.get("id", ""))) == null:
		return
	var scn = Scenario.by_id(d["id"])
	var log: Array = []
	for k in scn["fights"].size():
		var attempts = d.get("log", [])[k] if d.get("log") is Array and k < d["log"].size() else []
		log.append((attempts if attempts is Array else []).filter(func(a): return a is Dictionary).map(func(a):
			return {"won": a.get("won", false) == true, "blood": int(a.get("blood", 0)), "ticks": int(a.get("ticks", 0)),
				"picks": a.get("picks", {}), "tactics": a.get("tactics", {})}))
	scenario = {"id": d["id"], "fight": clampi(int(d.get("fight", 0)), 0, scn["fights"].size()), "log": log,
		"picks": Scenario.clean_picks(scn, d.get("picks")), "tactics": Scenario.clean_tactics(d.get("tactics"))}


# ── Online (Online, server/app.js; docs/MULTIPLAYER.md) ─────────────────────

## A ghost request in flight ("run id:round"), failures in a row, and when
## to try again.
var _ghost_req := ""
var _ghost_fails := 0
var _ghost_retry_at := 0
## The Fight button was pressed while the round's ghost was on its way.
var _fight_when_ready := false
var _online_busy := false
## A check is on its way to the server, and another is wanted after it.
var _checking := false
var _check_again := false
const GHOST_TRIES := 3


func _load_online() -> void:
	online = {}
	if FileAccess.file_exists(online_path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(online_path))
		if d is Dictionary:
			online = d
	net.base = server_url()
	net.token = str(online.get("token", ""))


func save_online() -> void:
	var f := FileAccess.open(online_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(online))
	net.base = server_url()
	net.token = str(online.get("token", ""))


## The server's address: yours, or the game's (project setting
## fight_or_die/online/server), or "" for none.
func server_url() -> String:
	var url := str(online.get("server", "")).strip_edges()
	if url == "":
		url = str(ProjectSettings.get_setting("fight_or_die/online/server", "")).strip_edges()
	return url.trim_suffix("/")


## Registered with a server.
func is_registered() -> bool:
	return net != null and net.configured() and str(online.get("token", "")) != ""


## New runs go online: against ghosts, checked by the server.
func plays_online() -> bool:
	return is_registered() and online.get("play", true)


## The run is online and still in the server's good books.
func _online_run() -> bool:
	return run != null and run.get("online") is Dictionary and not run["online"].get("off", false) and run["status"] == "shopping"


## Whether this round's fight can be fought: true unless an online run is
## still waiting for the server's answer about its ghost (then it asks).
## The server keeps the ghost it gave for a round, and a run that fights
## that round without it fails its check, so the fight waits.
## Whether this round's opponent is settled (ghost_ready, without asking
## the server): the war council needs to know whom it plans for.
func opponent_known() -> bool:
	if run == null:
		return false
	var asked: bool = run.get("online") is Dictionary and run["online"].get("asked", {}).has(str(int(run["round"])))
	if is_live_run():
		return asked
	if not _online_run() or Run.champion_round(run) != null or asked:
		return true
	return Lobby.rival_for(run["lobby"], int(run["round"])).get("nemesis", false)


# ── War council ─────────────────────────────────────────────────────────────

## This round's council results (Council), by build and opponent:
## {round_key, results: {key: {wins, draws, n}}, busy: key or ""}.
var council := {"round_key": "", "results": {}, "busy": ""}


func _council_round_key() -> String:
	return "%s:%d" % [Rng.seed_string(run["seed"]), int(run["round"])]


func council_held() -> bool:
	return run != null and run.get("council") != null and int(run["council"]) == int(run["round"])


## The build a market offer would make (shop index i), or the build as it is (-1).
func council_build(i := -1) -> Dictionary:
	if i < 0:
		return Run.to_build(run)
	var trial: Dictionary = run.duplicate(true)
	trial["gold"] = 1 << 40
	trial.erase("log")
	return Run.to_build(trial) if Run.buy(trial, i)["ok"] else {}


func _council_key(build: Dictionary) -> String:
	return JSON.stringify([build, scout()["build"], Arena.fight_rules_for_run(run)])


## A result for this build against this opponent, this round, or null.
func council_result(build: Dictionary):
	if council["round_key"] != _council_round_key():
		return null
	return council["results"].get(_council_key(build))


func council_busy(build: Dictionary) -> bool:
	return council["round_key"] == _council_round_key() and council["busy"] == _council_key(build)


## Pays for the round's council if it isn't paid, then plays the fights for
## the build (shop index i, or -1 for the build as it is) and, for an offer,
## for the build as it is too.
func ask_council(i := -1) -> void:
	if run == null or not opponent_known():
		return
	if not council_held():
		if not _after(Run.council(run), "The war council sits: %d fights against them." % Council.FIGHTS, "click"):
			return
	var rk := _council_round_key()
	if council["round_key"] != rk:
		council = {"round_key": rk, "results": {}, "busy": ""}
	var builds: Array = [Run.to_build(run)]
	if i >= 0:
		var b := council_build(i)
		if b.is_empty():
			return
		builds.append(b)
	for b in builds:
		var key := _council_key(b)
		if council["results"].has(key) or council["busy"] != "":
			continue
		council["busy"] = key
		refresh()
		var r: Dictionary = await Council.play(self, b, scout(), Arena.fight_rules_for_run(run), "council:" + rk)
		if council["round_key"] != rk:
			return
		council["results"][key] = r
		council["busy"] = ""
	refresh()


func ghost_ready() -> bool:
	if is_live_run():
		if run["online"]["asked"].has(str(int(run["round"]))):
			return true
		_live_ready()
		return false
	if not _online_run() or Run.champion_round(run) != null:
		return true
	if run["online"]["asked"].has(str(int(run["round"]))):
		return true
	# A nemesis comes in person: no ghost to ask for.
	if Lobby.rival_for(run["lobby"], int(run["round"])).get("nemesis", false):
		return true
	_ask_ghost()
	return false


func _ask_ghost() -> void:
	var id := str(run["online"]["id"])
	var round := int(run["round"])
	var key := "%s:%d" % [id, round]
	if _ghost_req == key or Time.get_ticks_msec() < _ghost_retry_at:
		return
	_ghost_req = key
	var rival: Dictionary = Lobby.rival_for(run["lobby"], round)
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/runs/%s/ghost" % id,
		{"round": round, "seat": rival["seat"], "warriorId": rival["warriorId"], "wins": int(run["wins"]), "mutator": run.get("mutator")})
	_ghost_req = ""
	# The run may have moved on, or been dropped, meanwhile.
	if not _online_run() or str(run["online"]["id"]) != id or int(run["round"]) != round:
		return
	if r["ok"]:
		_ghost_fails = 0
		var g = r["data"].get("ghost")
		if g is Dictionary:
			run["ghosts"][str(round)] = {"id": g["id"], "name": g["name"], "code": g["code"]}
			# Your own best crowned run, come back (the server's selfGhost).
			if g.get("self", false) == true:
				run["ghosts"][str(round)]["self"] = true
		run["online"]["asked"][str(round)] = "ghost" if g is Dictionary else "none"
	else:
		_ghost_fails += 1
		_ghost_retry_at = Time.get_ticks_msec() + 3000
		if r["status"] == 0 and _ghost_fails < GHOST_TRIES:
			return
		_go_offline(r["error"])
	save_run()
	_scout_key = ""
	if screen_name == "shop":
		refresh()
	if _fight_when_ready and screen_name == "shop":
		start_fight()


## Sends the run so far to be checked (POST /v1/runs/:id/check): the
## server replays it, and each round becomes a ghost for others. A check
## that doesn't reach the server is sent again with the next one.
func _check_run() -> void:
	if run == null or not (run.get("online") is Dictionary) or run["online"].get("off", false):
		return
	# One at a time: a check asked for meanwhile goes when this one is back,
	# with the whole run so far.
	if _checking:
		_check_again = true
		return
	_checking = true
	await _send_check()
	_checking = false
	if _check_again:
		_check_again = false
		_check_run()


func _send_check() -> void:
	var id := str(run["online"]["id"])
	var claim := {"warriorId": run["warriorId"], "roster": run.get("roster"), "heroic": int(run.get("heroic", 0)), "mutator": run.get("mutator"),
		"nemesis": nemesis_of_run(run), "kit": run.get("kit"), "log": run.get("log", []), "ghosts": run.get("ghosts", {})}
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/runs/%s/check" % id, claim)
	if run == null or not (run.get("online") is Dictionary) or str(run["online"]["id"]) != id:
		return
	if r["ok"]:
		run["online"]["checked"] = int(r["data"].get("fights", 0))
		save_run()
	elif r["status"] in [401, 404, 409, 422]:
		_go_offline(r["error"])


## The run carries on without the server: rival bots, no checks.
func _go_offline(why: String) -> void:
	if run == null or not (run.get("online") is Dictionary):
		return
	run["online"]["off"] = true
	run["online"]["why"] = why
	save_run()
	toast("This run carries on offline. %s" % why, "error")


## A finished daily run's result, for the day's leaderboard (POST
## /v1/daily/:date). The day's record keeps your rank.
func send_daily(r: Dictionary) -> void:
	var date: String = r["daily"]
	if not is_registered() or daily.get("ranks", {}).has(date):
		return
	var res := await net.api(HTTPClient.METHOD_POST, "/v1/daily/%s" % date,
		{"stamp": Replay.rules_stamp(), "warriorId": r["warriorId"], "log": r.get("log", [])})
	if res["ok"] or res["status"] == 409:
		if not daily.has("ranks"):
			daily["ranks"] = {}
		daily["ranks"][date] = {"rank": int(res["data"].get("rank", 0)), "players": int(res["data"].get("players", 0))}
		save_daily()
		if res["ok"]:
			toast("Today's leaderboard: you're #%d of %d." % [daily["ranks"][date]["rank"], daily["ranks"][date]["players"]])
		if screen_name in ["title", "end"]:
			refresh()
	elif res["status"] != 0:
		toast("The leaderboard didn't take your result. %s" % res["error"], "error")


## Sets up online play: checks the server, then registers you (or renames
## you). Returns "" or what went wrong.
func connect_online(server: String, name: String, play: bool) -> String:
	if _online_busy:
		return "Still connecting…"
	_online_busy = true
	var err := await _connect_online(server, name, play)
	_online_busy = false
	return err


func _connect_online(server: String, name: String, play: bool) -> String:
	var url := server.strip_edges().trim_suffix("/")
	if url != "" and not (url.begins_with("http://") or url.begins_with("https://")):
		url = "https://" + url
	if url != str(online.get("server", "")) and online.has("token"):
		# Another server: a new player there.
		online.erase("token")
		online.erase("id")
	online["server"] = url
	save_online()
	if not net.configured():
		return "Enter the server's address."
	var h := await net.api(HTTPClient.METHOD_GET, "/v1/health")
	if not h["ok"]:
		return "Can't reach the server. %s" % h["error"]
	if str(h["data"].get("stamp", "")) != Replay.rules_stamp():
		return "The server plays by other rules. Update the game, or the server."
	var r: Dictionary
	if str(online.get("token", "")) == "":
		r = await net.api(HTTPClient.METHOD_POST, "/v1/players", {"name": name})
		if r["ok"]:
			online["id"] = r["data"]["id"]
			online["token"] = r["data"]["token"]
	elif name.strip_edges() != str(online.get("name", "")):
		r = await net.api(HTTPClient.METHOD_PATCH, "/v1/players/me", {"name": name})
	else:
		r = {"ok": true, "data": {"name": online.get("name", "")}}
	if not r["ok"]:
		return r["error"]
	online["name"] = r["data"]["name"]
	online["play"] = play
	save_online()
	fetch_ghost_news(true)
	return ""


# ── Pick the winner, the daily (server/picks.js) ──

## The day's five matchups of real players' builds and your calls on them:
## {date, view (GET /v1/picks/:date: matchups, hows, and `you` once you've
## called), calls ([{w, how}] or null each), error, busy}.
var picks := {}


func open_picks() -> void:
	var date := Daily.today()
	if picks.get("date") != date:
		picks = {"date": date, "view": null, "calls": [], "error": "", "busy": false}
	show_screen("picks")
	if picks["view"] == null:
		load_picks()


func load_picks() -> void:
	if picks.is_empty() or picks["busy"]:
		return
	var date: String = picks["date"]
	picks["busy"] = true
	picks["error"] = ""
	if screen_name == "picks":
		refresh()
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/picks/%s" % date)
	if picks.get("date") != date:
		return
	picks["busy"] = false
	if r["ok"]:
		picks["view"] = r["data"]
		var n := int(r["data"].get("count", 0))
		if picks["calls"].size() != n:
			picks["calls"] = []
			for i in n:
				picks["calls"].append(null)
	else:
		picks["error"] = r["error"]
	if screen_name == "picks":
		refresh()


## Your call on matchup i, before you've sent them.
func call_pick(i: int, w: String, how := "") -> void:
	if not (picks.get("view") is Dictionary) or picks["view"].get("you") != null or i < 0 or i >= picks["calls"].size():
		return
	picks["calls"][i] = {"w": w, "how": how}


## Whether every matchup has a call, so they can be sent.
func picks_ready() -> bool:
	return picks.get("view") is Dictionary and picks["view"].get("you") == null and not picks["calls"].is_empty() and picks["calls"].all(func(c): return c != null)


## Sends your calls (POST /v1/picks/:date): the server fights the matchups
## and scores them. Counted in your stats (Calls) once, here.
func send_picks() -> void:
	if not picks_ready() or picks["busy"]:
		return
	var date: String = picks["date"]
	picks["busy"] = true
	refresh()
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/picks/%s" % date, {"calls": picks["calls"]})
	if picks.get("date") != date:
		return
	picks["busy"] = false
	if r["ok"]:
		picks["view"]["you"] = r["data"]
		for v in r["data"].get("verdicts", []):
			Calls.count(stats, v)
		save_records()
		toast("You called %d of %d right." % [int(r["data"]["right"]), picks["calls"].size()])
	elif r["status"] == 409:
		# Called on another device: that day's calls stand.
		picks["view"] = null
		load_picks()
		return
	else:
		toast("The server didn't take your calls. %s" % r["error"], "error")
	if screen_name == "picks":
		refresh()


## Every day's callers together (GET /v1/picks/alltime), into picks["alltime"].
func load_picks_alltime() -> void:
	if picks.is_empty() or picks.get("alltime_busy", false):
		return
	picks["alltime_busy"] = true
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/picks/alltime")
	if picks.is_empty():
		return
	picks["alltime_busy"] = false
	picks["alltime"] = r["data"] if r["ok"] else {"error": r["error"]}
	if screen_name == "picks":
		refresh()


## Plays matchup i's fight, once you've called.
func watch_pick(i: int) -> void:
	var you = picks.get("view", {}).get("you") if picks.get("view") is Dictionary else null
	if not (you is Dictionary) or i >= you["results"].size() or you["results"][i] == null:
		return
	watch_code(str(you["results"][i]["code"]), true)


## The day's leaderboard (GET /v1/daily/:date): {ok, data: {entries, you,
## players}, error}.
func daily_board(date: String) -> Dictionary:
	return await net.api(HTTPClient.METHOD_GET, "/v1/daily/%s" % date)


## The week's best finished online runs (GET /v1/runs/week): {ok, data: {entries}}.
func week_board() -> Dictionary:
	return await net.api(HTTPClient.METHOD_GET, "/v1/runs/week")


# ── Your ghosts ──

## How your ghosts did against other players (GET /v1/players/me/ghosts),
## newest first: the last 50 fights, the ones you haven't seen, and your
## ghosts' record. online["ghostSeen"] is the newest fight you've seen.
var ghost_fights: Array = []
var ghost_news: Array = []
var ghost_record := {}
var _news_at := -1
var _news_busy := false
const NEWS_EVERY_MS := 60000


## Asks how your ghosts did, at most once a minute unless forced. New
## fights since you last looked get a toast.
func fetch_ghost_news(force := false) -> void:
	if not is_registered() or _news_busy:
		return
	if not force and _news_at >= 0 and Time.get_ticks_msec() - _news_at < NEWS_EVERY_MS:
		return
	_news_busy = true
	_news_at = Time.get_ticks_msec()
	sync_save()
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/players/me/ghosts")
	_news_busy = false
	if not r["ok"]:
		return
	ghost_fights = r["data"].get("fights", [])
	ghost_record = r["data"].get("record", {})
	var seen := int(online.get("ghostSeen", 0))
	var fresh: Array = ghost_fights.filter(func(g): return int(g["id"]) > seen)
	if fresh.size() > ghost_news.size():
		var w := fresh.filter(func(g): return g["outcome"] == "win").size()
		toast("Your ghosts fought %d time%s: %d win%s. See Your ghosts on the main menu." % [
			fresh.size(), "" if fresh.size() == 1 else "s", w, "" if w == 1 else "s"])
	ghost_news = fresh
	await fetch_challenge_news()
	if screen_name == "title":
		refresh()


# ── Friend challenges ──
# Your build, sent as a challenge by a short code (server/app.js): a
# friend answers it with a build of theirs, once, and the server plays
# the fight. The answers come back as news, like your ghosts'.

## Your challenges, newest first: [{id, warriorId, round, created, open,
## answers, wins, losses}].
var challenges: Array = []
## The answers to them, newest first: [{id, challengeId, outcome (from
## your side), opponent, opponentWarriorId, code, created}].
var challenge_answers: Array = []
## The answers since you last looked.
var challenge_news: Array = []
const CHALLENGE_PREFIX := "FOD-CH-"


## Asks how your challenges did (with the ghost news, fetch_ghost_news).
func fetch_challenge_news() -> void:
	if not is_registered():
		return
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/players/me/challenges")
	if not r["ok"]:
		return
	challenges = r["data"].get("challenges", [])
	challenge_answers = r["data"].get("answers", [])
	var seen := int(online.get("challengeSeen", 0))
	var fresh: Array = challenge_answers.filter(func(a): return int(a["id"]) > seen)
	if fresh.size() > challenge_news.size():
		var a: Dictionary = fresh[0]
		if fresh.size() == 1:
			toast("%s answered your challenge: %s. See Challenges on the main menu." % [a["opponent"],
				{"win": "you won", "loss": "they won"}.get(a["outcome"], "a draw")])
		else:
			var w := fresh.filter(func(x): return x["outcome"] == "win").size()
			toast("%d friends answered your challenges: you won %d. See Challenges on the main menu." % [fresh.size(), w])
	challenge_news = fresh


## You've looked at the answers.
func mark_challenges_seen() -> void:
	if challenge_answers.is_empty():
		return
	online["challengeSeen"] = maxi(int(online.get("challengeSeen", 0)), int(challenge_answers[0]["id"]))
	save_online()
	challenge_news = []


## The challenge id in what was pasted ("FOD-CH-K7QX2M", the message it
## came in, or the six letters alone), or "".
static func challenge_id(text: String) -> String:
	var up := text.strip_edges().to_upper()
	var m := RegEx.create_from_string("FOD-CH-([2-9A-HJKMNP-Z]{6})").search(up)
	if m != null:
		return m.get_string(1)
	m = RegEx.create_from_string("^[2-9A-HJKMNP-Z]{6}$").search(up)
	return m.get_string(0) if m != null else ""


## "Astrid's Zulu answered your Viking: you won."
static func challenge_line(a: Dictionary, sent: Array) -> String:
	var yours := "build"
	for c in sent:
		if c["id"] == a["challengeId"]:
			yours = GameData.warrior(c["warriorId"])["name"]
	return "%s’s %s answered your %s: %s" % [a["opponent"], GameData.warrior(a["opponentWarriorId"])["name"], yours,
		{"win": "you won", "loss": "they won"}.get(a["outcome"], "a draw")]


## What a friend sends: the code, and how to answer it (and the duel
## custom it's fought by, if one).
func challenge_message(id: String, custom := "") -> String:
	var rules := " (rules: %s)" % GameData.customs()[custom]["name"] if GameData.customs().has(custom) else ""
	return "Beat my %s in Fight or Die%s: open Challenges on the main menu and paste %s%s" % [
		GameData.warrior(run["warriorId"])["name"] if run != null else "build", rules, CHALLENGE_PREFIX, id]


## The duel custom a challenge from this run starts on: the run twist's, if
## it brings one (src/data/mutators.js), or "".
func challenge_custom() -> String:
	var m = run.get("mutator") if run != null else null
	if m == null or not GameData.mutators().has(m):
		return ""
	return String(GameData.mutators()[m]["effect"].get("custom", ""))


## Sends your run's build as a challenge, fought by a duel custom if one is
## named (src/data/customs.js), and copies the message to send.
## Returns {ok, id, custom} or {ok: false, error}. Awaitable.
func send_challenge(custom := "") -> Dictionary:
	if not is_registered():
		return {"ok": false, "error": "Connect under Online first: challenges go through the server."}
	var code := build_code()
	if code == "":
		return {"ok": false, "error": "Start a run first: a challenge is your run's build."}
	var body := {"build": code}
	if custom != "":
		body["custom"] = custom
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/challenges", body)
	if not r["ok"]:
		return {"ok": false, "error": r["error"] if r["status"] != 0 else "Couldn't reach the server."}
	var id: String = r["data"]["id"]
	# The custom the server kept (one from before customs would drop it).
	var kept = r["data"].get("custom")
	custom = String(kept) if kept != null else ""
	DisplayServer.clipboard_set(challenge_message(id, custom))
	challenges.push_front({"id": id, "warriorId": r["data"]["warriorId"], "round": r["data"].get("round"), "open": true,
		"answers": 0, "wins": 0, "losses": 0, "custom": kept})
	return {"ok": true, "id": id, "custom": custom}


## A challenge as a friend sees it before answering (or an error).
## Awaitable.
func look_challenge(id: String) -> Dictionary:
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/challenges/%s" % id)
	if not r["ok"]:
		return {"ok": false, "error": r["error"] if r["status"] != 0 else "Couldn't reach the server."}
	var d: Dictionary = r["data"]
	d["ok"] = true
	return d


## Answers a friend's challenge with a build code of yours: the server
## plays the fight (only your first answer counts), and it's shown.
## Returns "" or what went wrong. Awaitable.
func answer_challenge(id: String, build: String) -> String:
	if not is_registered():
		return "Connect under Online first (just a name): your friend sees who answered."
	if build.strip_edges() == "":
		return "Start a run first, or paste one of your build codes: you answer with a build."
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/challenges/%s/answer" % id, {"build": build.strip_edges()})
	if not r["ok"]:
		return r["error"] if r["status"] != 0 else "Couldn't reach the server."
	var e := watch_code(r["data"]["code"])
	if e != "":
		return e
	if not r["data"].get("counted", true):
		toast("You'd answered this challenge already: that answer stands, and here it is again.")
	return ""


## You've looked: the news is old now.
func mark_ghosts_seen() -> void:
	if ghost_fights.is_empty():
		return
	online["ghostSeen"] = maxi(int(online.get("ghostSeen", 0)), int(ghost_fights[0]["id"]))
	save_online()
	ghost_news = []


## "Your Viking beat Bo's Zulu in round 3."
static func ghost_line(g: Dictionary) -> String:
	var verb: String = {"win": "beat", "loss": "lost to"}.get(g["outcome"], "drew with")
	return "Your %s %s %s’s %s in round %d" % [GameData.warrior(g["warriorId"])["name"], verb, g["opponent"],
		GameData.warrior(g["opponentWarriorId"])["name"], int(g["round"])]


# ── Your save on every device ──
# The profile, records and daily days (SaveSync), as a code to paste, and
# for a registered player kept on the server: each sync fetches the
# server's copy, merges it in, and sends the merged save back if it holds
# anything the server's didn't.

var _sync_busy := false
var _sync_pending := false
## The save code last fetched from or sent to the server.
var _synced_code := ""


## This device's progress as a save code.
func save_code() -> String:
	return SaveSync.encode(profile, records, daily, stats)


## Merges a save code's progress into this device's. Returns what it
## added, in words, or an error starting "!".
func load_save_code(code: String) -> String:
	var d := SaveSync.decode(code)
	if d.is_empty():
		return "!That isn't a save code. They start with %s." % SaveSync.PREFIX
	var added := _merge_save(d)
	sync_save()
	return added


## Merges a decoded save in and saves the result. Returns what it added.
func _merge_save(d: Dictionary) -> String:
	var p := SaveSync.merge_profile(profile, d["profile"])
	var days := SaveSync.merge_days(daily["days"], d["days"])
	var added := SaveSync.news(profile, p, daily["days"], days)
	var recs := SaveSync.merge_records(records, d["records"])
	var st := PlayerStats.merge(stats, d.get("stats"))
	# A codex the merge completed pays its XP.
	Codex.settle(recs, st)
	var changed := JSON.stringify(p) != JSON.stringify(profile) or JSON.stringify(recs) != JSON.stringify(records) 			or JSON.stringify(days) != JSON.stringify(daily["days"]) or JSON.stringify(st) != JSON.stringify(stats)
	if changed:
		profile = p
		records = recs
		stats = st
		daily["days"] = days
		var f := FileAccess.open(profile_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(profile))
		_write_records()
		Daily.save_to(daily_path, daily)
	return added


## A local save changed: send it to the server shortly (several saves in a
## row send once).
func _sync_soon() -> void:
	if _sync_pending or not is_registered() or not is_inside_tree():
		return
	_sync_pending = true
	get_tree().create_timer(4.0).timeout.connect(func():
		_sync_pending = false
		sync_save())


## Fetches the server's copy of your save, merges it in, and sends back
## the merged save if it differs. Quiet unless the server's copy added
## something here.
func sync_save() -> void:
	if not is_registered() or _sync_busy:
		return
	_sync_busy = true
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/players/me/save")
	if not r["ok"]:
		_sync_busy = false
		return
	var theirs = r["data"].get("save")
	if theirs is String and theirs != "" and theirs != _synced_code:
		var d := SaveSync.decode(theirs)
		if not d.is_empty():
			var added := _merge_save(d)
			if added != "":
				toast("From your other devices: %s." % added)
				if screen != null and screen_name == "title":
					refresh()
	var code := save_code()
	if code != theirs:
		var w := await net.api(HTTPClient.METHOD_POST, "/v1/players/me/save", {"save": code})
		if w["ok"]:
			_synced_code = code
	else:
		_synced_code = code
	_sync_busy = false


# ── Linking another device ──

const LINK_PREFIX := "FODP-"


## A code that makes another device play as you: your token. Anyone with it
## can, so it's shown only on request.
func link_code() -> String:
	return LINK_PREFIX + str(online.get("token", "")) if is_registered() else ""


## Plays as the player a link code belongs to (GET /v1/players/me with its
## token), on the server given. Returns "" or what went wrong.
func link_device(server: String, code: String) -> String:
	var token := code.strip_edges()
	if not token.begins_with(LINK_PREFIX) or token.length() < LINK_PREFIX.length() + 8:
		return "That isn't a link code. They start with %s." % LINK_PREFIX
	token = token.substr(LINK_PREFIX.length())
	var url := server.strip_edges().trim_suffix("/")
	if url != "" and not (url.begins_with("http://") or url.begins_with("https://")):
		url = "https://" + url
	var keep := online.duplicate()
	online["server"] = url
	online["token"] = token
	save_online()
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/players/me")
	if not r["ok"]:
		online = keep
		save_online()
		return "That code didn't work on this server. %s" % r["error"]
	online["id"] = r["data"]["id"]
	online["name"] = r["data"]["name"]
	online.erase("ghostSeen")
	if not online.has("play"):
		online["play"] = true
	save_online()
	ghost_news = []
	fetch_ghost_news(true)
	return ""


## Who an opponent is, as the fight and the shop name them: a champion by
## name, a ghost as "Alice's Viking", a rival bot as "Ulla's Viking" (or
## "Rival Viking" from before names).
static func opponent_name(opp: Dictionary) -> String:
	var w: String = GameData.warrior(opp["warriorId"])["name"]
	if opp.has("champion"):
		return opp["champion"]["name"]
	if opp.get("ghost") is Dictionary and opp["ghost"].get("self", false) and opp["ghost"].get("name") != null:
		return opp["ghost"]["name"]
	if opp.get("ghost") is Dictionary and opp["ghost"].get("name") != null:
		return "%s’s %s" % [opp["ghost"]["name"], w]
	if opp.get("rival") is Dictionary:
		return "%s’s %s" % [opp["rival"]["name"], w]
	return "Rival %s" % w


# ── Live lobbies ──
# Up to six players draft together and shop on one clock (server/lobbies.js).
# The server's view of the lobby comes back from every call and from a poll
# each second or two; live holds the latest. A live run is an online run
# with run["live"]: each round, Fight (or time up) says ready, with the run
# so far, and the fight waits until the server pairs the round. Dropped from
# the lobby, the run plays on as an ordinary online run.

signal live_changed
var live = null
var live_code := ""
var live_error := ""
var _live_busy := false
var _live_next := 0
var _live_readied := ""
var _live_key := ""
## Seconds a live run's own clock runs ahead of the server's, so time up
## says ready before the server's deadline.
const LIVE_MARGIN_SEC := 8.0


func is_live_run() -> bool:
	return _online_run() and run.get("live") is Dictionary


## Whether the run was drafted in a live lobby (in it still or not).
func is_live_lobby_run() -> bool:
	return run != null and (run.get("live") is Dictionary or run.has("liveLobby"))


# ── Watching a live lobby after your run (the lobby screen's live mode) ───

## The live lobby you watch after your run ended in it (its code), its last
## view from the server, and fight codes fetched by round.
var live_watch := ""
## True when the lobby screen shows the live lobby, false for the solo
## lobby playing on (PlayOn).
var lobby_live := false
var live_watch_view = null
var live_watch_error := ""
var live_watch_codes := {}
## Pick the winner in a live lobby: calls and verdicts by live_key, the
## rounds whose results show, and fights seen one by one.
var live_watch_calls := {}
var live_watch_scored := {}
var live_watch_shown := {}
var live_watch_seen := {}
var _live_watch_primed := false
var _live_watch_busy := false
var _live_watch_next := 0


## Whether the finished run was a live lobby's that can still be watched.
func can_watch_live() -> bool:
	return run != null and run["status"] != "shopping" and str(run.get("liveLobby", "")) != "" and plays_online()


func open_live_watch() -> void:
	if not can_watch_live():
		return
	if live_watch != str(run["liveLobby"]):
		live_watch = str(run["liveLobby"])
		live_watch_view = null
		live_watch_error = ""
		live_watch_codes = {}
		live_watch_calls = {}
		live_watch_scored = {}
		live_watch_shown = {}
		live_watch_seen = {}
		_live_watch_primed = false
	_live_watch_next = 0
	lobby_live = true
	show_screen("lobby")


## Polls the watched lobby while its screen is open, until it's done.
func _live_watch_tick() -> void:
	if live_watch == "" or screen_name != "lobby" or _live_watch_busy or Time.get_ticks_msec() < _live_watch_next:
		return
	if live_watch_view is Dictionary and str(live_watch_view.get("status")) == "done":
		return
	_live_watch_busy = true
	var code := live_watch
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/lobbies/%s" % code)
	_live_watch_busy = false
	_live_watch_next = Time.get_ticks_msec() + 2500
	if code != live_watch:
		return
	var before := JSON.stringify(live_watch_view)
	if r["ok"]:
		live_watch_view = r["data"]
		live_watch_error = ""
		# What was played before you started watching shows at once; what
		# comes after waits for your calls.
		if not _live_watch_primed:
			_live_watch_primed = true
			for f in live_watch_view.get("fights", []):
				live_watch_shown[int(f["round"])] = true
	elif r["status"] in [401, 404, 409]:
		live_watch_error = "The lobby is gone: the server keeps a lobby only while it plays."
		live_watch = ""
	else:
		live_watch_error = r["error"]
	if screen_name == "lobby" and JSON.stringify(live_watch_view) + live_watch_error != before + live_watch_error:
		refresh()


## Watches a fight of the watched lobby: the round's codes are fetched once.
func watch_live_fight(round: int, f: Dictionary) -> void:
	var code := str(run.get("liveLobby", ""))
	if not live_watch_codes.has(round):
		var r := await net.api(HTTPClient.METHOD_GET, "/v1/lobbies/%s/fights/%d" % [code, round])
		if not r["ok"]:
			toast(r["error"], "error")
			return
		live_watch_codes[round] = r["data"]["fights"]
	for x in live_watch_codes[round]:
		if x["a"] == f["a"] and x["b"] == f["b"] and x.get("champion") == f.get("champion"):
			# Watching it shows its result: a call on it is scored.
			live_reveal(round, f)
			watch_code(str(x["code"]), true)
			return
	toast("That fight isn't on the server any more.", "error")


# ── Calls while you wait (Calls) ──

## Your calls on the others' fights of the live round you're playing
## (view.next, known before the round is paired), by live_pair_key: {w: the
## seat label you called, how: ""}. Scored as each fight comes in.
var live_round_calls := {}
var live_round_scored := {}


## A fight of a live lobby by its two seats, either way round.
func live_pair_key(round: int, a, b) -> String:
	var p := [str(a), str(b)]
	p.sort()
	return "%s|%d|%s|%s" % [live_code, round, p[0], p[1]]


## Your call on fight f of view.next: side "a" or "b" wins.
func call_live_round(f: Dictionary, side: String) -> void:
	if not (live is Dictionary):
		return
	var key := live_pair_key(int(live.get("round", 0)), f["a"], f["b"])
	if not live_round_scored.has(key):
		live_round_calls[key] = {"w": str(f[side]), "how": ""}


## Your call on fight f of view.next as Calls.call_box shows it, or null.
func live_round_call(f: Dictionary) -> Variant:
	var c = live_round_calls.get(live_pair_key(int(live.get("round", 0)), f["a"], f["b"])) if live is Dictionary else null
	if c == null:
		return null
	return {"w": "a" if c["w"] == str(f["a"]) else "b", "how": ""}


## Scores the calls whose fights the lobby now lists.
func _score_live_round(v: Dictionary) -> void:
	var n := 0
	var right := 0
	var rounds := {}
	for f in v.get("fights", []):
		if f.get("a") == null or f.get("b") == null:
			continue
		var key := live_pair_key(int(f["round"]), f["a"], f["b"])
		var c = live_round_calls.get(key)
		if c == null or live_round_scored.has(key):
			continue
		var verdict := Calls.judge({"w": "a" if c["w"] == str(f["a"]) else "b", "how": ""}, str(f["outcome"]), f.get("method"))
		live_round_scored[key] = verdict
		Calls.count(stats, verdict)
		n += 1
		right += 1 if verdict["right"] else 0
		rounds[int(f["round"])] = true
	if n == 0:
		return
	save_records()
	var r: int = rounds.keys().max()
	toast("Your call on round %d: %s." % [r, "right" if right == 1 else "wrong"] if n == 1 else "Your calls on round %d: %d of %d right." % [r, right, n])


## Whether the lobby is being waited on: before the run, or a round said ready.
func live_waiting() -> bool:
	return live_code != "" and (not is_live_run() or _live_readied == "%s:%d" % [live_code, int(run["round"])])


func _live_tick() -> void:
	if live_code == "" or _live_busy or Time.get_ticks_msec() < _live_next:
		return
	_live_busy = true
	var code := live_code
	var r := await net.api(HTTPClient.METHOD_GET, "/v1/lobbies/%s" % code)
	_live_busy = false
	_live_next = Time.get_ticks_msec() + (1000 if live_waiting() else 2500)
	if code != live_code:
		return
	if r["ok"]:
		_on_live_view(r["data"])
	elif r["status"] in [401, 404, 409]:
		_live_gone("The lobby is gone. %s" % r["error"])
	# A ready that didn't get through goes again.
	if is_live_run() and _fight_when_ready and _live_readied == "":
		ghost_ready()


## Quick match or a new lobby. Returns "" or what went wrong.
func live_create(quick: bool, duo := false, relay_format := false) -> String:
	return await _live_enter(await net.api(HTTPClient.METHOD_POST, "/v1/lobbies", {"stamp": Replay.rules_stamp(), "quick": quick, "duo": duo, "relay": duo and relay_format}))


## A Duo lobby: a quick ping to your partner (GameData.pings()).
func live_ping(id: String) -> void:
	var e := await _live_post("ping", {"ping": id})
	if e != "":
		toast(e, "error")
	else:
		Sfx.play("click", -8.0, 0.0)
		if screen_name == "shop":
			refresh()


## Pings already seen, by seat and server time, so each is said once.
var _pings_seen := {}


## Your partner's new pings, said as toasts (recent ones only: a view
## opened late doesn't replay the old ones).
func _say_pings(v: Dictionary) -> void:
	var fresh := false
	for p in v.get("pings", []):
		var key := "%s:%s:%s" % [v["code"], p["seat"], str(p["at"])]
		if _pings_seen.has(key):
			continue
		_pings_seen[key] = true
		if not p["you"] and float(p["ago"]) < 15000.0:
			toast("%s: %s" % [p["name"] if p["name"] != null else "Your partner", GameData.ping_text(p["ping"])])
			fresh = true
	if fresh:
		Sfx.play("coin", -10.0, 0.0)
		if screen_name == "shop":
			refresh()


## A Duo lobby, before the draft: sit in an empty seat (beside a friend).
func live_sit(seat: String) -> String:
	return await _live_post("sit", {"seat": seat})


func live_join(code: String) -> String:
	code = code.strip_edges().to_upper()
	if code.length() < 4:
		return "A lobby code is five letters and digits."
	return await _live_enter(await net.api(HTTPClient.METHOD_POST, "/v1/lobbies/%s/join" % code.uri_encode(), {"stamp": Replay.rules_stamp()}))


func _live_enter(r: Dictionary) -> String:
	if not r["ok"]:
		return r["error"]
	live_code = str(r["data"]["code"])
	_on_live_view(r["data"])
	return ""


func live_start() -> String:
	return await _live_post("start", {})


func _live_pick(warrior_id: String) -> void:
	var e := await _live_post("pick", {"warriorId": warrior_id})
	if e != "":
		Sfx.play("error", -6.0, 0.0)
		toast(e, "error")
	else:
		title_pick = warrior_id
		Sfx.play("coin", -4.0, 0.0)


## Leaves the lobby: before the draft your seat empties, after it a bot takes it.
func live_leave() -> void:
	var code := live_code
	if code == "":
		return
	live_code = ""
	live = null
	if is_live_run():
		run.erase("live")
		save_run()
	if draft != null and draft.has("live"):
		draft = null
	live_changed.emit()
	await net.api(HTTPClient.METHOD_POST, "/v1/lobbies/%s/leave" % code, {})


func _live_post(action: String, body: Dictionary) -> String:
	var code := live_code
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/lobbies/%s/%s" % [code, action], body)
	if code != live_code:
		return ""
	if not r["ok"]:
		if r["status"] == 404:
			_live_gone("The lobby is gone.")
		return r["error"]
	_on_live_view(r["data"])
	return ""


## Says this round's shopping is done (POST …/ready, with the run so far,
## which the server checks). The fight waits for the lobby to pair the round.
func _live_ready() -> void:
	var key := "%s:%d" % [run["live"]["code"], int(run["round"])]
	if _live_readied == key:
		return
	_live_readied = key
	var code := str(run["live"]["code"])
	var r := await net.api(HTTPClient.METHOD_POST, "/v1/lobbies/%s/ready" % code,
		{"round": int(run["round"]), "log": run.get("log", []), "ghosts": run.get("ghosts", {})})
	if code != live_code:
		return
	if r["ok"]:
		_live_next = 0
		_on_live_view(r["data"])
	elif r["status"] == 0:
		# Not there: say it again on the next try.
		_live_readied = ""
	elif r["status"] == 422:
		_go_offline(r["error"])
		_live_gone("")
	else:
		_live_gone("You've left the lobby: %s Your run plays on against ghosts." % r["error"])


## The lobby moved on: the waiting room, the draft, or the run's rounds.
func _on_live_view(v: Dictionary) -> void:
	live = v
	live_error = ""
	_score_live_round(v)
	if v.get("duo", false):
		_say_pings(v)
	match str(v["status"]):
		"draft":
			_live_draft(v)
		"play", "done":
			var vr = v.get("run")
			if not (vr is Dictionary):
				# The draft ended without you (you'd left it).
				live_code = ""
			else:
				var mine: bool = run != null and run.get("online") is Dictionary and str(run["online"].get("id", "")) == str(vr["id"])
				if not mine:
					_begin_live_run(v)
				if is_live_run():
					_live_sync(v)
				elif run != null and run["status"] != "shopping":
					# Your run is over: the lobby goes on without you.
					live_code = ""
	live_changed.emit()


## The server's draft as the draft screen shows it: you, and rivals r1–r5.
func _live_draft(v: Dictionary) -> void:
	var label := {}
	var names := {}
	for s in v["seats"]:
		label[s["seat"]] = s["label"]
		if s["name"] != null and not s["you"]:
			names[s["label"]] = s["name"]
	var picks := {}
	for seat in v["draft"]["picks"]:
		picks[label[seat]] = v["draft"]["picks"][seat]
	var fresh: bool = draft == null or not draft.has("live")
	draft = {"version": 1, "seed": "live", "order": v["draft"]["order"].map(func(x): return label[x]),
		"offered": v["draft"]["offered"], "prefs": {}, "picks": picks, "turn": int(v["draft"]["turn"]),
		"live": v["code"], "names": names}
	# A Duo lobby: your partner's seat, by its label.
	if v.get("duo", false) and v.get("you") != null:
		for t in v.get("teams", []):
			if t.has(v["you"]):
				for x in t:
					if x != v["you"]:
						draft["mate"] = label[x]
	draft["deadline"] = RunClock.deadline_in(float(v["draft"]["left"]) / 1000.0)
	draft_seen = int(draft["turn"])
	if fresh:
		_drop_daily()
		run = null
		save_run()
		show_screen("draft")
		toast("The draft is on: %d seats, one pick each%s." % [v["seats"].size(), ", in pairs" if v.get("duo", false) else ""])
	elif screen_name == "draft":
		refresh()


func _begin_live_run(v: Dictionary) -> void:
	_drop_daily()
	if v["run"].get("duo") is Dictionary:
		run = Duo.create_lobby_run(v["run"]["warriorId"], v["run"]["seed"], v["run"]["duo"])
	else:
		run = Run.create_run(v["run"]["warriorId"], v["run"]["seed"], v["run"]["lobby"])
	run["roster"] = null
	run["log"] = []
	run["online"] = {"id": v["run"]["id"], "asked": {}, "checked": 0}
	run["ghosts"] = {}
	run["live"] = {"code": v["code"]}
	# Kept after the run leaves the lobby: its rivals were players.
	run["liveLobby"] = v["code"]
	run["deadline"] = RunClock.deadline_in(maxf(5.0, float(v.get("left", 60000)) / 1000.0 - LIVE_MARGIN_SEC))
	draft = null
	save_draft()
	title_pick = run["warriorId"]
	shop_sel = null
	shop_tab = "item"
	shop_pane = "market"
	_live_readied = ""
	save_run()
	show_screen("shop")
	if run.get("duo") is Dictionary:
		toast("You drafted the %s, your partner the %s. Everyone shops on one clock: Fight says you're ready." % [
			GameData.warrior(run["warriorId"])["name"], GameData.warrior(run["duo"]["partner"])["name"]])
	else:
		toast("You drafted the %s. Everyone shops on one clock: Fight says you're ready." % GameData.warrior(run["warriorId"])["name"])


## A live run catches up with its lobby: dropped or not, this round's
## opponent once paired, and the clock.
func _live_sync(v: Dictionary) -> void:
	var me: Dictionary = {}
	for s in v["seats"]:
		if s["you"]:
			me = s
	if me.is_empty() or str(me["state"]) in ["dropped", "left"]:
		_live_gone("You ran out of time and left the lobby. Your run plays on against ghosts.")
		return
	var round := int(run["round"])
	var ghosts: Dictionary = v.get("ghosts", {})
	for k in ghosts:
		if int(k) >= round and not run["ghosts"].has(str(k)):
			run["ghosts"][str(k)] = ghosts[k]
	var changed := false
	if int(v.get("resolved", 0)) >= round and run["status"] == "shopping" and not run["online"]["asked"].has(str(round)):
		run["online"]["asked"][str(round)] = "ghost" if run["ghosts"].has(str(round)) else "none"
		_scout_key = ""
		changed = true
	elif int(v.get("round", 0)) == round and _live_readied != "%s:%d" % [live_code, round]:
		# The run's own clock runs a little ahead of the lobby's.
		run["deadline"] = RunClock.deadline_in(maxf(0.0, float(v["left"]) / 1000.0 - LIVE_MARGIN_SEC))
	save_run()
	var key := JSON.stringify(v["seats"]) + str(v.get("resolved")) + JSON.stringify(v.get("meeting"))
	if key != _live_key:
		_live_key = key
		changed = true
	if changed and screen_name == "shop":
		refresh()
	if run["online"]["asked"].has(str(round)) and _fight_when_ready and screen_name == "shop":
		start_fight()
	elif run["online"]["asked"].has(str(round)) and screen_name != "shop" and RunClock.expired(run):
		_on_time_up()


## The lobby is gone, or you left it: the run plays on as an ordinary online run.
func _live_gone(why: String) -> void:
	live_code = ""
	live = null
	if draft != null and draft.has("live"):
		draft = null
		show_screen("title")
	if run != null and run.get("live") is Dictionary:
		run.erase("live")
		save_run()
		if screen_name == "shop":
			refresh()
	if why != "":
		toast(why, "error")
	live_changed.emit()


## "Ada 3–1 ✓ · Bo 2–2 · Cy out": the lobby's players, for the shop.
func live_standings() -> String:
	if live == null or not (live.get("seats") is Array):
		return ""
	var parts: Array = []
	for s in live["seats"]:
		if s["name"] == null:
			continue
		var who: String = "You" if s["you"] else str(s["name"])
		var tag := ""
		match str(s["state"]):
			"ready":
				tag = " ✓"
			"out":
				tag = " (out)"
			"dropped", "left":
				tag = " (left)"
		parts.append("%s %d–%d%s" % [who, int(s["wins"]), int(s["losses"]), tag])
	return " · ".join(parts)

