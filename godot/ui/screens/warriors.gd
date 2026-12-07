extends Screen
## Warriors: your roster and the ones still to recruit. The selected warrior
## stands large on their home ground (the banner) with who they are; the
## roster below. Draft from here with them picked. Arrow keys browse, Enter
## drafts, C opens the chronicle (Chronicle). The main menu (title.gd) leads
## here.

var _ids: Array[String] = []


func build() -> void:
	_ids = GameData.warrior_ids()
	if not _ids.has(main.title_pick):
		main.title_pick = _ids[0]
	if main.compact:
		_build_compact()
		return
	var right := Ui.vbox(Ui.margin(self, 24), 12)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var heading := Ui.hbox(right, 10)
	Ui.label(heading, "The warriors", "H2", false)
	_roster_count(heading)
	pulse_targets["tip:roster"] = heading
	_banner(right, main.title_pick)
	var grid := GridContainer.new()
	# As many across as fit (tiles about 84 wide).
	var avail: float = main.size.x - 24 * 2
	grid.columns = clampi(int((avail + 6) / 84.0), 6, 17)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The roster takes what the banner leaves, and scrolls if that's short.
	var roster := ScrollContainer.new()
	roster.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster.size_flags_stretch_ratio = 0.75
	roster.custom_minimum_size.y = 150
	right.add_child(roster)
	roster.add_child(grid)
	for id in _ids:
		var w := GameData.warrior(id)
		var tile := ClickCard.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.set_padding(4, 5)
		tile.selected = id == main.title_pick
		if tile.selected:
			_keep_in_view.call_deferred(roster, tile)
		tile.tooltip_text = w["name"] + "
" + w["blurb"]
		grid.add_child(tile)
		var v := Ui.vbox(tile, 3)
		var c := CenterContainer.new()
		v.add_child(c)
		c.add_child(_token(id, 36))
		var n := Ui.label(v, w["name"], "Small", false)
		n.add_theme_font_size_override("font_size", 11)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		if not Unlocks.is_unlocked(main.profile, id):
			n.add_theme_color_override("font_color", Ui.c("muted"))
			var p := Unlocks.recruit_progress(main.profile, id)
			tile.tooltip_text += "
Not recruited: %d of %d wins." % [p["wins"], p["need"]]
			if int(p["wins"]) > 0:
				n.text = "%s %d/%d" % [w["name"], p["wins"], p["need"]]
				n.add_theme_color_override("font_color", Ui.c("gold"))
		tile.pressed.connect(func(): _pick(id))


## The picked warrior's tile stays in the roster's view across rebuilds.
func _keep_in_view(roster: ScrollContainer, tile: Control) -> void:
	if is_instance_valid(roster) and is_instance_valid(tile) and roster.is_inside_tree():
		roster.ensure_control_visible(tile)


## Phone layout: warriors and the saved run on the left, the chosen
## warrior's details (scrolling) and Start on the right.
func _build_compact() -> void:
	var page := Ui.hbox(Ui.margin(self, main.pad()), 12)
	var col := Ui.expand(Ui.vbox(page, 8), 1.0)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The picker scrolls if the screen is short; the run card stays in view.
	var left := Ui.scroll(col, 8)
	var heading := Ui.hbox(left, 8)
	Ui.label(heading, "The warriors", "H2", false)
	_roster_count(heading)
	pulse_targets["tip:roster"] = heading
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	for id in _ids:
		var tile := ClickCard.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.selected = id == main.title_pick
		grid.add_child(tile)
		var v := Ui.vbox(tile, 4)
		var c := CenterContainer.new()
		v.add_child(c)
		c.add_child(_token(id, 34))
		var n := Ui.label(v, GameData.warrior(id)["name"], "Small", false)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		_lock_tag(v, id)
		tile.pressed.connect(func(): _pick(id))

	var right := Ui.expand(Ui.vbox(page, 8), 1.3)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var id := main.title_pick
	var card := Ui.card(right, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The welcome tip has the run's rules; the card is about the warrior.
	var sum := Ui.scroll(card, 8)
	Ui.warrior_summary(sum, main.profile, id, not Unlocks.is_unlocked(main.profile, id), _LOCKED_EXTRA,
		Vector2(110, 170) if main.size.x >= 900 else Vector2(76, 120), true, Ui.record_text(main.records, id))
	if Unlocks.is_unlocked(main.profile, id):
		_mastery(sum, id)
	# The chronicle beside Start, where it's always in view.
	var bar := Ui.hbox(right, 8)
	var chron := Ui.button(bar, Chronicle.button_text(main.records, id, true), func(): Chronicle.show(main, id), "")
	chron.custom_minimum_size.y = 48
	chron.tooltip_text = "Who they were and how they fought: chapters open with mastery (C)"
	pulse_targets["chronicle"] = chron
	var start := Ui.button(bar, _draft_label(), main.request_draft, "PrimaryButton")
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.custom_minimum_size.y = 48
	pulse_targets["tip:start"] = start


func _scene_for(id: String) -> String:
	return FightStage.home_scene(id)


## The selected warrior large, in their historical kit on their home ground,
## shifting about (FightStage.start_idle), with who they are beside them. A
## warrior you haven't recruited stands as a silhouette.
func _banner(parent: Node, id: String) -> void:
	var w := GameData.warrior(id)
	var locked := not Unlocks.is_unlocked(main.profile, id)
	var card := Ui.card(parent, "Card", 10)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.get_parent().size_flags_stretch_ratio = 1.0
	var top := Ui.hbox(card, 18)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame := Ui.panel()
	frame.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("card"), Ui.c("line"), 10, 1, 0, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = Vector2(300, 0)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Ui.expand(frame, 0.8)
	top.add_child(frame)
	var build := FightStage.iconic_build(id)
	var stage := FightStage.new()
	frame.add_child(stage)
	if locked:
		stage.show_backdrop(build, _scene_for(id))
		var fig := FightStage.new()
		frame.add_child(fig)
		fig.show_figure(build)
		fig.material = FightStage.silhouette_material()
		fig.start_idle()
	else:
		stage.trims = {"a": Mastery.trim(main.records, id)}
		stage.show_one(build, "", _scene_for(id))
		stage.start_idle()
	pulse_targets["banner"] = frame

	var info := Ui.expand(Ui.vbox(top, 8))
	var names := Ui.vbox(info, 2)
	Ui.label(names, w["name"], "H1")
	Ui.label(names, str(w["era"]).to_upper(), "Tag")
	Ui.label(info, w["blurb"], "Small")
	if locked:
		Ui.recruit_note(info, main.profile, id, _LOCKED_EXTRA)
	elif Ui.record_text(main.records, id) != "":
		Ui.rich(info, Ui.record_text(main.records, id), 15)
	if not locked:
		_mastery(info, id)
	var passive := Ui.vbox(info, 2)
	Ui.label(passive, "Passive", "Tag")
	Ui.rich(passive, "[b]%s[/b] · %s" % [Ui.esc(w["passive"]["name"]), Ui.muted(Ui.esc(w["passive"]["desc"]))], 14)
	var kit := Ui.vbox(info, 4)
	Ui.label(kit, "Starting kit", "Tag")
	var icons := HFlowContainer.new()
	icons.add_theme_constant_override("h_separation", 8)
	icons.add_theme_constant_override("v_separation", 6)
	kit.add_child(icons)
	for slot in w["startingKit"]:
		var it := GameData.item(w["startingKit"][slot])
		var row := Ui.hbox(icons, 6)
		row.tooltip_text = "%s
%s" % [Ui.slot_label(slot), Ui.item_tooltip(it)]
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var icon := ItemIcon.new(it, 1, 30.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var l := Ui.label(row, it["name"], "Small", false)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(grow)
	var foot := Ui.hbox(info, 12)
	Ui.label(foot, "← → to browse · Enter to draft", "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(foot)
	var chron := Ui.button(foot, Chronicle.button_text(main.records, id), func(): Chronicle.show(main, id), "")
	chron.custom_minimum_size.y = 46
	chron.tooltip_text = "Who they were and how they fought: chapters open with mastery (C)"
	pulse_targets["chronicle"] = chron
	var start := Ui.button(foot, _draft_label(), main.request_draft, "PrimaryButton")
	start.custom_minimum_size = Vector2(240, 46)
	pulse_targets["tip:start"] = start


## Mastery (Mastery): the level and its badge, XP to the next level, and
## the alternate kit, unlocked or not.
func _mastery(parent: Node, id: String) -> void:
	var l := Mastery.level(main.records, id)
	var row := Ui.hbox(parent, 8)
	if l > 0:
		var badge := Ui.chip(row, "MASTERY %d" % l, Mastery.badge_color(l))
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p := Ui.label(row, Mastery.progress_text(main.records, id).get_slice(" · ", 1) if l > 0 else Mastery.progress_text(main.records, id), "SmallMuted")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.tooltip_text = "Mastery comes from playing a warrior: 1 XP for each fight won, %d for each crown. The chronicle's chapters open at mastery 1, 2 and 3.
%s" % [
		int(GameData.mastery()["crownXp"]), "
".join(GameData.mastery()["levels"].map(func(x): return "%d. %s (%d XP)" % [int(x["level"]), x["unlock"], int(x["xp"])]))]
	if GameData.alt_kits().has(id):
		var alt: Dictionary = GameData.alt_kits()[id]
		var open := Mastery.alt_kit_open(main.records, id)
		var items: Array = alt["kit"].values().map(func(i): return str(GameData.item(i)["name"]))
		var when := "Choose it in the draft." if open else "Unlocks at mastery %d." % int(GameData.mastery()["kitLevel"])
		var r := Ui.rich(parent, "[b]%s[/b] %s" % [Ui.esc(alt["name"]), Ui.muted("· %s. %s" % [", ".join(items), when])], 13)
		r.tooltip_text = alt["note"]


const _LOCKED_EXTRA := "The daily challenge lets anyone play any warrior."


## "12 of 22 recruited", beside the warriors' heading.
func _roster_count(parent: Node) -> void:
	var n: int = main.profile["unlocked"].size()
	var total := _ids.size()
	if n >= total:
		return
	var l := Ui.label(parent, "%d of %d recruited" % [n, total], "SmallMuted", false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A warrior's token; a dark silhouette on grey if you haven't recruited
## them.
func _token(id: String, d: int) -> Control:
	var t := Ui.token(id, d)
	if not Unlocks.is_unlocked(main.profile, id):
		var sb: StyleBoxFlat = t.get_theme_stylebox("panel").duplicate()
		# Light enough behind the dark shape in either palette.
		sb.bg_color = Ui.c("line") if UiTheme.P == UiTheme.LIGHT else Ui.c("muted").darkened(0.15)
		t.add_theme_stylebox_override("panel", sb)
		if t.get_child_count() > 0 and t.get_child(0) is FightStage:
			t.get_child(0).material = FightStage.silhouette_material()
		else:
			t.modulate.a = 0.45
	return t


func _lock_tag(parent: Node, id: String) -> void:
	if Unlocks.is_unlocked(main.profile, id):
		return
	var p := Unlocks.recruit_progress(main.profile, id)
	var t := Ui.label(parent, "LOCKED %d/%d" % [p["wins"], p["need"]], "Tag", false)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", Ui.c("gold"))


## Runs start with a draft: you and five rivals take turns picking warriors.
func _draft_label() -> String:
	return "Back to the draft  →" if main.draft != null else "Draft your warrior  →"


func _pick(id: String) -> void:
	if main.title_pick != id:
		main.title_pick = id
		rebuild()


func on_key(k: Key) -> bool:
	var i := _ids.find(main.title_pick)
	match k:
		KEY_LEFT, KEY_UP:
			_pick(_ids[(i - 1 + _ids.size()) % _ids.size()])
		KEY_RIGHT, KEY_DOWN:
			_pick(_ids[(i + 1) % _ids.size()])
		KEY_ENTER, KEY_KP_ENTER:
			main.request_draft()
		KEY_C:
			Chronicle.show(main, main.title_pick)
		_:
			return false
	return true
