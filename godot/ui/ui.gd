class_name Ui
extends RefCounted
## Small helpers for building screens in code: layout boxes, themed labels,
## buttons, cards, and the text pieces several screens share (status bar,
## gear list). Builders take the parent and add the new node to it.

const SLOT_LABELS_KEY := "SLOT_LABELS"


static func c(name: String) -> Color:
	return UiTheme.P[name]


static func hex(name: String) -> String:
	return "#" + c(name).to_html(false)


## Text for BBCode: "[" would start a tag.
static func esc(s) -> String:
	return str(s).replace("[", "[lb]")


static func muted(s) -> String:
	return "[color=%s]%s[/color]" % [hex("muted"), esc(s)]


static func vbox(parent: Node, sep := 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	parent.add_child(b)
	return b


static func hbox(parent: Node, sep := 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	parent.add_child(b)
	return b


static func spacer(parent: Node) -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(s)
	return s


static func expand(node: Control, ratio := 1.0) -> Control:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.size_flags_stretch_ratio = ratio
	return node


static func label(parent: Node, text: String, variation := "", wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


static func rich(parent: Node, bbcode: String, font_size := 15) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", font_size)
	r.add_theme_font_size_override("bold_font_size", font_size)
	r.add_theme_font_size_override("italics_font_size", font_size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.text = bbcode
	parent.add_child(r)
	return r


# ── Touch: telling a tap from a scroll ─────────────────────────────────────
## How far a press may wander before it counts as a drag, not a tap.
const DRAG_PX := 12.0
static var _press_at := Vector2.INF
static var _dragged := false


## Main feeds every input event here before the GUI sees it, so taps and
## drags are told apart the same way everywhere.
static func track_pointer(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_press_at = event.position
		_dragged = false
	elif event is InputEventMouseMotion and _press_at != Vector2.INF and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if event.position.distance_to(_press_at) > DRAG_PX:
			_dragged = true


## True when the press that is ending moved like a scroll: callers then
## ignore the release instead of treating it as a tap.
static func was_drag() -> bool:
	return _dragged


static func _scroll_container() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A finger resting on a card shouldn't nudge the list.
	s.scroll_deadzone = int(DRAG_PX)
	# A controller's focus scrolls the list to it.
	s.follow_focus = true
	return s


static func button(parent: Node, text: String, on_press: Callable, variation := "") -> Button:
	var b := Button.new()
	# Let a drag that starts on a button reach the list behind it, so the
	# list scrolls; was_drag() then keeps the release from pressing it.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	# Taller on phones: these are touch targets there.
	if UiTheme.COMPACT:
		b.custom_minimum_size.y = 38 if variation == "SmallButton" else 44
	else:
		b.custom_minimum_size.y = 32 if variation == "SmallButton" else 40
	# Keyboard shortcuts drive the game; a focused button would also eat Space/Enter.
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		if was_drag():
			return
		Sfx.play("click", -10.0)
		on_press.call())
	parent.add_child(b)
	return b


## A PanelContainer that lets presses through to what's behind it (a tile
## to tap, a list to scroll). Godot's default stops them, which on a phone
## made drags starting on a panel do nothing.
static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A bordered card; returns its content column.
static func card(parent: Node, variation := "Card", sep := 4) -> VBoxContainer:
	var p := panel()
	p.theme_type_variation = variation
	parent.add_child(p)
	return vbox(p, sep)


## A dropdown. items: [[text, value], ...]; on_select(value).
static func option(parent: Node, items: Array, selected, on_select: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size.y = 40
	o.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		o.add_item(items[i][0], i)
		o.set_item_metadata(i, items[i][1])
		if items[i][1] == selected:
			o.select(i)
	o.item_selected.connect(func(idx): on_select.call(o.get_item_metadata(idx)))
	parent.add_child(o)
	return o


## Makes a node fill its (non-container) parent. Anchors alone are not
## enough: a node added to a plain Control first grows to its minimum size,
## and those offsets would stay.
static func fill(node: Control) -> Control:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node


## A vertical page that scrolls; returns its content column.
static func scroll_page(parent: Node, sep := 16) -> VBoxContainer:
	var s := _scroll_container()
	parent.add_child(s)
	if not (parent is Container):
		fill(s)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	s.add_child(m)
	return vbox(m, sep)


## A placeholder warrior token: a colored circle with the warrior's initial.
## The warrior drawn full-length in their historical kit, standing.
static func figure(warrior_id: String, min_size: Vector2) -> FightStage:
	var st := FightStage.new()
	st.custom_minimum_size = min_size
	st.show_one(FightStage.iconic_build(warrior_id), "", "noon")
	return st


## Tokens at least this wide show a portrait; smaller ones the initial.
const PORTRAIT_MIN := 28


static func token(warrior_id: String, diameter := 38) -> PanelContainer:
	var p := panel()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.WARRIOR_COLORS.get(warrior_id, Color("#777777"))
	sb.set_corner_radius_all(diameter / 2)
	sb.border_color = c("bg")
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(diameter, diameter)
	p.size = Vector2(diameter, diameter)
	# Keep it round inside boxes, which would otherwise stretch it.
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.pivot_offset = Vector2(diameter, diameter) / 2
	if diameter >= PORTRAIT_MIN:
		# The warrior drawn in their kit, clipped to the circle.
		sb.bg_color = sb.bg_color.lerp(Color.WHITE, 0.55)
		p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var art := FightStage.new()
		art.show_portrait(warrior_id)
		p.add_child(art)
		return p
	var l := Label.new()
	l.text = GameData.warrior(warrior_id)["name"].substr(0, 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_font_size_override("font_size", maxi(11, int(diameter * 0.42)))
	p.add_child(l)
	return p


## A dialog's content that never outgrows the screen: a column in a scroll
## box as tall as the column, up to what the screen has room for (a phone
## held sideways has little), so the dialog's buttons stay in view.
static func dialog_body(d: AcceptDialog, sep := 8) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	d.add_child(scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var fit := func():
		if not is_instance_valid(d) or not d.is_inside_tree():
			return
		# The title bar, the buttons and the margins take about this much.
		var room := d.get_tree().root.get_visible_rect().size.y - 150.0
		scroll.custom_minimum_size.y = minf(v.get_combined_minimum_size().y, maxf(100.0, room))
		if d.visible:
			d.reset_size()
			d.move_to_center()
	v.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	d.about_to_popup.connect(fit)
	return v


## Asks before doing something that can't be undone.
static func confirm(host: Node, text: String, on_yes: Callable) -> void:
	var d := ConfirmationDialog.new()
	d.dialog_text = text
	d.title = "Fight or Die"
	d.confirmed.connect(on_yes)
	d.visibility_changed.connect(func(): if not d.visible: d.queue_free())
	host.add_child(d)
	d.popup_centered()


## What a run's event offers, in words, and the label of the button that
## takes it (null for a gift). Same wording as the web version's eventText.
static func event_text(r: Dictionary) -> Dictionary:
	var ev: Dictionary = r["event"]
	var it: Dictionary = GameData.item(ev["item"]) if ev.has("item") else {}
	if ev.get("taken", false):
		match ev["id"]:
			"smith":
				var e = r["loadout"].get(ev["slot"])
				return {"text": "Improved your %s to %s." % [it["name"], Describe.stars(int(e["q"]) if e != null else 1)], "take": null}
			"veteran":
				return {"text": "Taught you %s." % it["name"], "take": null}
			"caravan":
				return {"text": "Sold you %s." % it["name"], "take": null}
			"wound":
				return {"text": "A surgeon treated your wound.", "take": null}
	match ev["id"]:
		"smith":
			var cur = r["loadout"].get(ev["slot"])
			var q: int = int(cur["q"]) if cur != null and cur["id"] == ev["item"] else 1
			return {"text": "Improves your %s from %s to %s for %dg (the market charges %dg)." % [it["name"], Describe.stars(q),
				Describe.stars(q + 1), int(ev["cost"]), int(it["cost"])], "take": "Improve it (%dg)" % int(ev["cost"])}
		"veteran":
			return {"text": "Teaches you %s for %dg (the market charges %dg): %s" % [it["name"], int(ev["cost"]), int(it["cost"]),
				it["effect"]], "take": "Learn it (%dg)" % int(ev["cost"])}
		"caravan":
			return {"text": "Sells %s, tier %d, for %dg: %s" % [it["name"], int(it["tier"]), int(ev["cost"]),
				Describe.describe_item(it, 1)], "take": "Buy it (%dg)" % int(ev["cost"])}
		"spoils":
			return {"text": "Your beaten rival’s purse: +%dg." % int(ev["gold"]), "take": null}
		"wound":
			return {"text": "Your warrior carries a light wound to the %s into the next fight, unless a surgeon treats it for %dg." % [
				ev["location"], int(ev["cost"])], "take": "Treat it (%dg)" % int(ev["cost"])}
	return {"text": "", "take": null}


## A message with an OK button.
static func notice(host: Node, title: String, text: String) -> void:
	var d := AcceptDialog.new()
	d.title = title
	d.dialog_text = text
	d.visibility_changed.connect(func(): if not d.visible: d.queue_free())
	host.add_child(d)
	d.popup_centered()


# ── Shared text ─────────────────────────────────────────────────────────────

static func slot_label(slot: String) -> String:
	return GameData.const_value(SLOT_LABELS_KEY).get(slot, slot)


## "Jaguar regalia (2)": a synergy status at its breakpoint; the count only
## for tiered synergies.
static func synergy_label(s: Dictionary) -> String:
	if s["tiers"].size() > 1 and int(s["tier"]) > 0:
		return "%s (%d)" % [s["name"], int(s["tiers"][int(s["tier"]) - 1]["need"])]
	return s["name"]


static func synergy_name(id: String) -> String:
	for s in GameData.synergy_defs():
		if s["id"] == id:
			return s["name"]
	return id


static func tactic_name(key: String, id) -> String:
	for o in GameData.tactic_options()[key]:
		if o["id"] == id:
			return o["name"]
	return str(id)


## What `level` levels of drill give (DRILL): "+6% damage, +4.5% defense".
static func drill_text(level: int) -> String:
	var mods: Dictionary = GameData.const_value("DRILL")["mods"]
	var pc := func(x: float) -> String:
		var s := to_fixed(x * 100 * level, 1)
		return s.trim_suffix(".0")
	return "+%s%% damage, +%s%% defense" % [pc.call(float(mods["power"])), pc.call(float(mods["defense"]))]


## JS pct(x, n): share of n as a whole percent, 0 when n is 0.
static func pct(x: float, n: float) -> int:
	return JsText.js_round((100 * x) / n) if n else 0


## JS Number.prototype.toFixed for the values the UI shows.
static func to_fixed(x: float, digits: int) -> String:
	var scale := pow(10.0, digits)
	var scaled := x * scale
	var r := floorf(scaled)
	if scaled - r >= 0.5:
		r += 1
	var s := str(int(r))
	if digits == 0:
		return s
	var neg := s.begins_with("-")
	if neg:
		s = s.substr(1)
	while s.length() <= digits:
		s = "0" + s
	return ("-" if neg else "") + s.substr(0, s.length() - digits) + "." + s.substr(s.length() - digits)


## 1000 -> "1,000"
static func thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


## What a champion fight's result means for the run.
static func champion_outcome(champ: Dictionary, outcome: String) -> String:
	var wins := int(Run.RULES["winsToFinish"])
	if champ["kind"] == "final":
		return "You are crowned Champion!" if outcome == "win" else "No crown, but your %d wins stand." % wins
	return "Champion beaten: choose a relic in the shop." if outcome == "win" else "A champion round: no life lost."


## "Shaka (Zulu)": a champion's name and warrior.
static func champion_who(id: String) -> String:
	var c: Dictionary = GameData.champions()[id]
	return "%s (%s)" % [c["name"], GameData.warrior(c["warriorId"])["name"]]


## The champions a run has still to meet, for tooltips.
static func champions_ahead(run: Dictionary) -> String:
	var picks := Run.champions_for_run(run)
	var loot: Array = GameData.champion_rules()["lootRounds"]
	var ahead: Array = []
	for i in loot.size():
		if int(loot[i]) > int(run["round"]):
			ahead.append("round %d, %s" % [int(loot[i]), champion_who(picks["loot"][i])])
	ahead.append("after %d wins, %s" % [int(Run.RULES["winsToFinish"]), champion_who(picks["final"])])
	return "Champions ahead: %s." % "; ".join(ahead)


## JS gearList(build) as BBCode lines.
static func gear_list(build: Dictionary) -> String:
	var gear: Array = []
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = build["loadout"].get(slot)
		if e != null:
			var q := int(e["q"])
			gear.append(esc(GameData.item(e["id"])["name"]) + (" " + Describe.stars(q) if q > 1 else ""))
	var lines: Array = [", ".join(gear)]
	var perks: Array = build.get("perks", []).map(func(p): return esc(GameData.item(p)["name"]))
	if not perks.is_empty():
		lines.append(muted("Training:") + " " + ", ".join(perks))
	var relics: Array = build.get("relics", []).map(func(p): return esc(GameData.item(p)["name"]))
	if not relics.is_empty():
		lines.append(muted("Relics:") + " " + ", ".join(relics))
	if int(build.get("drill", 0)) > 0:
		lines.append(muted("Drill:") + " level %d, %s" % [int(build["drill"]), drill_text(int(build["drill"]))])
	var syn: Array = Fighter.build_synergies(build).filter(func(s): return s["active"]).map(func(s): return esc(s["name"]))
	if not syn.is_empty():
		lines.append(muted("Synergies:") + " " + ", ".join(syn))
	var tac: Array = []
	for key in GameData.tactic_options():
		tac.append(tactic_name(key, build["tactics"].get(key)))
	lines.append(muted("Tactics:") + " " + esc(" · ".join(tac)))
	var sw = build["tactics"].get("switch")
	if sw is Dictionary:
		lines.append(muted("Plan B:") + " " + esc(switch_text(sw)))
	if build.get("order") != null:
		var o: Dictionary = GameData.order(build["order"])
		lines.append(muted("Battle order:") + " " + esc("%s: %s" % [o["name"], o["effect"]]))
	return "\n".join(lines)


## "When badly hurt: Hold distance · Patient": a tactics switch in words.
static func switch_text(sw: Dictionary) -> String:
	var when := str(sw["when"])
	for c in GameData.tactic_switches():
		if c["id"] == sw["when"]:
			when = c["name"]
	var changes: Array = []
	for key in GameData.tactic_options():
		if sw["then"].has(key):
			changes.append(tactic_name(key, sw["then"][key]))
	return "When %s: %s" % [when.to_lower(), " · ".join(changes) if not changes.is_empty() else "no change set"]



# ── Interactive pieces ──────────────────────────────────────────────────────

## A row of toggle buttons, one pressed. items: [[text, value], ...] or
## [[text, value, tooltip], ...]; on_select(value) fires on a change.
## wrap: flow onto several lines when narrow.
static func segmented(parent: Node, items: Array, selected, on_select: Callable, wrap := false) -> Container:
	var box: Container
	if wrap:
		box = HFlowContainer.new()
		box.add_theme_constant_override("h_separation", 6)
		box.add_theme_constant_override("v_separation", 6)
	else:
		box = HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
	parent.add_child(box)
	var group := ButtonGroup.new()
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.theme_type_variation = "SegButton"
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 40 if UiTheme.COMPACT else 34
		b.button_pressed = it[1] == selected
		if it.size() > 2:
			b.tooltip_text = it[2]
		var value = it[1]
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.set_meta("value", value)
		b.pressed.connect(func():
			if was_drag():
				# A scroll that ended on this button: put the selection back.
				for o in group.get_buttons():
					o.set_pressed_no_signal(o.get_meta("value") == selected)
				return
			Sfx.play("click", -10.0)
			if value != selected:
				on_select.call(value))
		box.add_child(b)
	return box


## A small rounded tag.
static func chip(parent: Node, text: String, fg: Color, bg := Color.TRANSPARENT, border := true) -> PanelContainer:
	var p := PanelContainer.new()
	var b := fg
	b.a = 0.45
	p.add_theme_stylebox_override("panel", UiTheme.box(bg, b if border else Color.TRANSPARENT, 9, 1, 8, 2))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(p)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p


## What it takes to recruit a warrior you haven't (Unlocks), with your
## progress. extra: a line for the context (the draft, the title screen).
static func recruit_note(parent: Node, profile: Dictionary, id: String, extra := "") -> void:
	var p := Unlocks.recruit_progress(profile, id)
	var box := card(parent, "Inset", 4)
	var head := hbox(box, 8)
	chip(head, "NOT RECRUITED", c("gold"))
	label(head, "%d of %d wins" % [p["wins"], p["need"]], "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var times := "twice" if int(p["need"]) == 2 else ("once" if int(p["need"]) == 1 else "%d times" % int(p["need"]))
	label(box, ("Beat the %s %s, as a rival or a champion, to add them to your roster. %s" % [
		GameData.warrior(id)["name"], times, extra]).strip_edges(), "Small")


## Phone: every warrior at once, full screen over `host`, to pick one (the
## lab's sides, the armory). on_pick(id) runs and the sheet closes; Close
## or Back (the screen's close_overlay frees it) closes it without a pick.
## Returns the sheet.
static func warrior_picker(host: Control, title: String, selected: String, on_pick: Callable) -> Control:
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiTheme.box(c("bg"), Color.TRANSPARENT, 0, 0, 0, 0))
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(sheet)
	fill(sheet)
	var page := vbox(margin(sheet, 10), 8)
	var head := hbox(page, 10)
	label(head, title, "H2", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spacer(head)
	var close := button(head, "Close", func(): sheet.queue_free(), "SmallButton")
	close.custom_minimum_size = Vector2(84, 46)
	var ids := GameData.warrior_ids()
	var grid := GridContainer.new()
	grid.columns = clampi(int((host.size.x - 20) / 100.0), 5, 9)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The warriors scroll: a phone's screen doesn't hold them all (the
	# tiles pass a drag on to the list, ClickCard).
	var list := _scroll_container()
	page.add_child(list)
	list.add_child(grid)
	for id in ids:
		var tile := ClickCard.new()
		tile.set_padding(6, 6)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.selected = id == selected
		grid.add_child(tile)
		var v := vbox(tile, 3)
		var cc := CenterContainer.new()
		v.add_child(cc)
		cc.add_child(token(id, 34))
		var n := label(v, GameData.warrior(id)["name"], "Small", false)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		tile.pressed.connect(func():
			sheet.queue_free()
			on_pick.call(id))
	return sheet


## Phone: a warrior in a short box, without scrolling. The figure stands
## beside the name, era, blurb and passive; the starting kit is one line,
## and a warrior not yet recruited says so in one line too.
## explain: say how to recruit them (the draft leaves that to its tip).
## kit: the kit the run would start with, if not the usual one (mastery's).
static func warrior_summary(parent: Node, profile: Dictionary, id: String, locked: bool, extra := "", fig := Vector2(96, 150),
		explain := true, record := "", kit := {}) -> void:
	var w := GameData.warrior(id)
	var row := hbox(parent, 12)
	var st := figure(id, fig)
	st.start_idle()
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
		row.add_child(st)
	var info := expand(vbox(row, 2))
	label(info, w["name"], "H2")
	label(info, str(w["era"]).to_upper(), "Tag")
	label(info, w["blurb"], "Small")
	rich(info, "[b]%s[/b] · %s" % [esc(w["passive"]["name"]), muted(esc(w["passive"]["desc"]))], 13)
	var names: Array = (kit if not kit.is_empty() else w["startingKit"]).values().map(func(i): return str(GameData.item(i)["name"]))
	rich(info, "[b]Starts with[/b] %s" % muted(", ".join(names)), 13)
	if locked:
		var p := Unlocks.recruit_progress(profile, id)
		var times := "twice" if int(p["need"]) == 2 else ("once" if int(p["need"]) == 1 else "%d times" % int(p["need"]))
		var how := ("Beat them %s, as a rival or a champion. %s" % [times, extra]) if explain else extra
		rich(info, "[color=%s][b]Not recruited[/b] (%d of %d wins).[/color] %s" % [hex("gold"), int(p["wins"]), int(p["need"]),
			muted(esc(how.strip_edges()))], 13)
	elif record != "":
		rich(info, record, 13)


## Your record with a warrior (Main.records) as a rich line: "Your record:
## 3 runs · best 7 wins · crowned once". "" for a warrior not played yet.
static func record_text(records: Dictionary, id: String) -> String:
	var r = records.get(id)
	if not (r is Dictionary) or int(r["runs"]) == 0:
		return ""
	var runs := int(r["runs"])
	var rec := PlayerStats.record(r)
	var parts: Array = ["%d run%s" % [runs, "" if runs == 1 else "s"]]
	if rec["fights"] > 0:
		parts.append("%d%% of %d fights won" % [pct(rec["won"], rec["fights"]), rec["fights"]])
	if rec["tracked"] > 0:
		parts.append("round %s on average" % to_fixed(float(rec["rounds"]) / rec["tracked"], 1))
	parts.append("best %d win%s" % [int(r["best"]), "" if int(r["best"]) == 1 else "s"])
	var crowns := int(r["crowns"])
	if crowns > 0:
		parts.append("[color=%s]crowned %s[/color]" % [hex("gold"), "once" if crowns == 1 else "%d times" % crowns])
	return "[b]Your record[/b] %s" % muted(" · ").join(parts.map(func(x): return x if x.begins_with("[") else muted(x)))


## An item's stats as short lines: one per " | " group of describeItem.
static func stat_lines(item: Dictionary, q := 1) -> String:
	return Describe.describe_item(item, q).replace(" | ", "
")


## An item's stats as Small labels in `parent`, one per " | " group of
## describeItem; a tier-2 or tier-3 item's signature effect last, its name in bold gold.
static func stat_labels(parent: Node, item: Dictionary, q := 1) -> void:
	var lines := Describe.describe_item(item, q).split(" | ")
	var sig = Describe.signature_of(item)
	for i in lines.size():
		if sig != null and i == lines.size() - 1:
			rich(parent, "[color=%s][b]%s[/b][/color]  %s" % [hex("gold"), esc(sig["name"]), esc(sig["text"])], 13)
		else:
			label(parent, lines[i], "Small")


## Everything about an item, for tooltips.
static func item_tooltip(item: Dictionary, q := 1) -> String:
	var head: String = item["name"] + ((" " + Describe.stars(q)) if q > 1 else "")
	return "%s
%s

%s" % [head, stat_lines(item, q), item.get("note", "")]


## Runs a quick "this just changed" flash on a control.
static func pulse(node: CanvasItem) -> void:
	if node == null or not node.is_inside_tree():
		return
	node.modulate = Color(1.35, 1.35, 1.35)
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_SINE)


## A margin box that fills its parent (or its container slot); returns it.
static func margin(parent: Node, m := 16) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(mc)
	if not (parent is Container):
		fill(mc)
	return mc


## A vertical scroll area inside a container slot; returns its content column.
static func scroll(parent: Node, sep := 10) -> VBoxContainer:
	var s := _scroll_container()
	parent.add_child(s)
	var v := vbox(s, sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v
