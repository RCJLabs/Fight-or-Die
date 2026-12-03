class_name Main
extends Control
## Root of the game UI. Holds the state the screens render (the saved run,
## the fight being shown, the Lab's settings, UI selections) and the actions
## they trigger; all game rules live in engine/. Port of src/ui/app.js's
## state and actions, plus the top bar, toasts and keyboard handling.

const SAVE_PATH := "user://run.json"
const LAB_ROUND := 6
const SCREENS := {
	"title": preload("res://ui/screens/title.tscn"),
	"shop": preload("res://ui/screens/shop.tscn"),
	"fight": preload("res://ui/screens/fight.tscn"),
	"end": preload("res://ui/screens/end.tscn"),
	"lab": preload("res://ui/screens/lab.tscn"),
}

var run = null ## the run Dictionary, or null
## {result, opponent, outcome, round, before, revealed}, or null
var fight = null
var lab := {"a": "samurai", "b": "knight", "n": 1000, "mode": "iconic", "result": null}
## Where the run is saved. Tests point this elsewhere before adding Main to the tree.
var save_path := SAVE_PATH
var screen_name := ""
var screen: Screen

# UI state that survives rebuilds.
var title_pick := ""
## What the shop's inspector shows: {kind: "shop", i} | {kind: "slot", slot} | {kind: "perk", id} | null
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
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	Ui.fill(self)
	_apply_scale()
	compact = _wants_compact()
	theme = UiTheme.build(DisplayServer.is_dark_mode(), compact)
	get_viewport().size_changed.connect(_on_resized)
	var bg := ColorRect.new()
	bg.color = UiTheme.P["bg"]
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Ui.fill(bg)
	var root := Ui.vbox(self, 0)
	Ui.fill(root)
	_bar = TopBar.new(self)
	root.add_child(_bar)
	_host = Control.new()
	_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.clip_contents = true
	root.add_child(_host)
	_build_toast()
	add_child(Sfx.new())
	run = load_run()
	if run != null:
		title_pick = run["warriorId"]
	show_screen("title")


## On phones and tablets, scale so one layout unit is about one Android dp
## (160 per inch), the size Android text and buttons are designed at.
## Desktop keeps the 1280 x 720 design scaled to the window. "--phone" on
## the command line fakes a phone on desktop for testing.
func _apply_scale() -> void:
	var win := get_window()
	if win == null:
		return
	var fake_phone := "--phone" in OS.get_cmdline_user_args()
	if fake_phone:
		win.size = Vector2i(1200, 540)
	elif not OS.has_feature("mobile"):
		return
	var dpi := 200.0 if fake_phone else float(DisplayServer.screen_get_dpi())
	var px: Vector2 = Vector2(win.size)
	if dpi <= 0 or px.y <= 0:
		return
	# The stretch already maps the 1280 x 720 design onto the window; this
	# factor then shrinks the layout to the window's size in dp.
	var base := minf(px.x / 1280.0, px.y / 720.0)
	win.content_scale_factor = clampf((dpi / 160.0) / base, 1.0, 4.0)


func _wants_compact() -> bool:
	var s := get_viewport().get_visible_rect().size
	return s.y < 560 or s.x < 980


func _on_resized() -> void:
	var c := _wants_compact()
	if c == compact:
		return
	compact = c
	theme = UiTheme.build(DisplayServer.is_dark_mode(), compact)
	_bar.relayout()
	# Don't restart a fight that's playing; it picks up the layout next screen.
	if screen != null and not (screen_name == "fight" and not fight["revealed"]):
		refresh()


## Outer margin for screens.
func pad() -> int:
	return 10 if compact else 16


func show_screen(name: String) -> void:
	if screen != null:
		_host.remove_child(screen)
		screen.queue_free()
	screen_name = name
	screen = SCREENS[name].instantiate()
	screen.main = self
	_host.add_child(screen)
	Ui.fill(screen)
	update_bar()
	# After update_bar: the fight screen swaps in its pre-fight snapshot.
	screen.rebuild()
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, 0.15)


## Re-renders the current screen from the state.
func refresh() -> void:
	screen.rebuild()
	update_bar()


## snapshot: what to show instead of the run (the fight screen shows the
## pre-fight numbers until the result is revealed).
func update_bar(snapshot = null) -> void:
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


## A short message near the bottom of the window. kind: "info" or "error".
func toast(text: String, kind := "info") -> void:
	_toast_label.text = text
	var sb: StyleBoxFlat = _toast.get_theme_stylebox("panel").duplicate()
	sb.bg_color = Ui.c("loss") if kind == "error" else Ui.c("fg")
	_toast.add_theme_stylebox_override("panel", sb)
	_toast_label.add_theme_color_override("font_color", Color.WHITE if kind == "error" else Ui.c("bg"))
	_toast.reset_size()
	var place := func():
		# On a phone the bottom edge holds the main buttons; use the top.
		var y: float = (_bar.size.y + 8) if compact else (size.y - _toast.size.y - 28)
		_toast.position = Vector2((size.x - _toast.size.x) / 2.0, y)
	place.call_deferred()
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.12)
	_toast_tween.tween_interval(2.2 if kind == "error" else 1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)


# ── Input ───────────────────────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		go_back()
		get_viewport().set_input_as_handled()
	elif screen != null and screen.on_key(event.keycode):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if screen_name == "title":
			get_tree().quit()
		else:
			go_back()


## Esc / Android back: one step towards the title screen.
func go_back() -> void:
	match screen_name:
		"fight":
			if not fight["revealed"]:
				screen.finish()
			else:
				after_fight()
		"shop", "lab", "end":
			home()


# ── Persistence ─────────────────────────────────────────────────────────────

func load_run() -> Variant:
	if not FileAccess.file_exists(save_path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (data is Dictionary) or data.get("version") != 1 or not GameData.warriors().has(data.get("warriorId")):
		return null
	return _whole_numbers_to_int(data)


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

func request_new_run(warrior_id: String) -> void:
	if run != null and run["status"] == "shopping":
		Ui.confirm(self, "Abandon your current run (%s, round %d) and start a new one?" % [
			GameData.warrior(run["warriorId"])["name"], int(run["round"])], func(): new_run(warrior_id))
	else:
		new_run(warrior_id)


func new_run(warrior_id: String, seed_value = null) -> void:
	run = Run.create_run(warrior_id, new_seed() if seed_value == null else seed_value)
	title_pick = warrior_id
	shop_sel = null
	shop_tab = "item"
	save_run()
	show_screen("shop")
	toast("New run as the %s. Buy gear, set tactics, then fight." % GameData.warrior(warrior_id)["name"])


func continue_run() -> void:
	show_screen("shop")


## Saves and re-renders after a shop action; toasts the error, or ok_text.
func _after(res: Dictionary, ok_text := "", sound := "coin") -> bool:
	if res["ok"]:
		save_run()
		if sound != "":
			Sfx.play(sound, -4.0, 0.0)
		if ok_text != "":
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
	var key: String = ("perk:" + it["id"]) if it["slot"] == "perk" else ("slot:" + it["slot"])
	var res: Dictionary = Run.buy(run, i)
	if res["ok"]:
		pulse_key = key
		shop_sel = {"kind": "perk", "id": it["id"]} if it["slot"] == "perk" else {"kind": "slot", "slot": it["slot"]}
		shop_tab = "item"
	_after(res, text)


func sell_slot(slot: String) -> void:
	var e = run["loadout"].get(slot)
	var text := "" if e == null else "Sold %s (+%dg)." % [GameData.item(e["id"])["name"], Run.refund_for(e)]
	_after(Run.sell_slot(run, slot), text)


func sell_perk(id: String) -> void:
	var text := "Unlearned %s (+%dg)." % [GameData.item(id)["name"], floori(float(GameData.item(id)["cost"]) * Run.RULES["sellRefund"])]
	if shop_sel is Dictionary and shop_sel.get("id") == id:
		shop_sel = null
	_after(Run.sell_perk(run, id), text)


func reroll() -> void:
	if shop_sel is Dictionary and shop_sel["kind"] == "shop":
		shop_sel = null
	_after(Run.reroll(run), "Rerolled the market.", "reroll")


func set_tactic(key: String, value: String) -> void:
	_after(Run.set_tactic(run, key, value), "", "")


func select_in_shop(sel) -> void:
	shop_sel = sel
	shop_tab = "item"
	refresh()


func set_shop_pane(pane: String) -> void:
	shop_pane = pane
	refresh()


func set_shop_tab(tab: String) -> void:
	shop_tab = tab
	refresh()


## Plays this round's fight. The result is recorded before playback, so
## quitting mid-fight can't undo a loss; the top bar keeps the pre-fight
## numbers until the result is revealed.
func start_fight() -> void:
	var r: Dictionary = run
	var opponent := Bot.opponent_for(r["seed"], int(r["round"]))
	var you: String = GameData.warrior(r["warriorId"])["name"]
	var them: String = GameData.warrior(opponent["warriorId"])["name"]
	var result := Combat.simulate_fight(Run.to_build(r), opponent["build"], "%s:fight:%d" % [r["seed"], int(r["round"])],
		{"names": {"a": "Your %s" % you, "b": "Rival %s" % them}})
	var outcome := "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw")
	var round := int(r["round"])
	var before := {"warriorId": r["warriorId"], "round": r["round"], "wins": r["wins"], "lives": r["lives"], "gold": r["gold"]}
	Run.record_result(r, outcome, {"opponent": opponent["warriorId"], "method": result["method"], "ticks": result["ticks"]})
	save_run()
	fight = {"result": result, "opponent": opponent, "outcome": outcome, "round": round, "before": before, "revealed": false}
	shop_sel = null
	show_screen("fight")


func after_fight() -> void:
	show_screen("shop" if run["status"] == "shopping" else "end")


func request_abandon() -> void:
	Ui.confirm(self, "Abandon this run? It can't be resumed.", clear_run)


func clear_run() -> void:
	run = null
	save_run()
	show_screen("title")


func home() -> void:
	show_screen("title")


func open_lab() -> void:
	show_screen("lab")
