extends Screen
## Title: continue the saved run, browse the warriors (your roster and the
## ones still to recruit) and draft a new run, or open the Lab, the armory
## or the achievements. Arrow keys browse, Enter drafts, C continues, L
## opens the Lab, A the armory, V the achievements.

var _ids: Array[String] = []


func build() -> void:
	_ids = GameData.warrior_ids()
	if not _ids.has(main.title_pick):
		main.title_pick = _ids[0]
	if main.compact:
		_build_compact()
		return
	var r = main.run
	var page := Ui.hbox(Ui.margin(self, 24), 24)

	# Left: name, continue, daily, lab, how to play. Scrolls if it must.
	var left_host := Ui.vbox(page, 0)
	left_host.custom_minimum_size.x = 340
	left_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := Ui.scroll(left_host, 14)
	left.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	Ui.label(left, "Fight or Die", "Display")
	Ui.label(left, "A loadout auto-battler with historical warriors. Gear up between fights; the duel plays itself.", "Muted")
	if r != null and r["status"] == "shopping":
		var cont := Ui.card(left, "Card", 8)
		var head := Ui.hbox(cont, 10)
		head.add_child(Ui.token(r["warriorId"], 40))
		var info := Ui.expand(Ui.vbox(head, 2))
		Ui.label(info, "Run in progress", "Tag")
		Ui.label(info, "%s · round %d" % [GameData.warrior(r["warriorId"])["name"], int(r["round"])], "H3")
		var pips := Ui.hbox(cont, 10)
		Ui.label(pips, "Wins", "SmallMuted", false)
		pips.add_child(Pips.new(int(r["wins"]), Run.RULES["winsToFinish"], Ui.c("win"), 8))
		Ui.label(pips, "Lives", "SmallMuted", false)
		pips.add_child(Pips.new(int(r["lives"]), Run.RULES["lives"], Ui.c("accent"), 10))
		var b := Ui.button(cont, "Continue run", main.continue_run, "PrimaryButton")
		b.tooltip_text = "C"
	_daily_card(left, false)
	_achievements_card(left)
	var lab := Ui.card(left, "Card", 6)
	Ui.label(lab, "Lab and armory", "H3")
	Ui.label(lab, "Pit any two warriors against each other up to 5,000 times, or browse every item and its history.", "SmallMuted")
	var lab_row := Ui.hbox(lab, 8)
	var lb := Ui.button(lab_row, "Matchup lab", main.open_lab)
	lb.tooltip_text = "L"
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ab := Ui.button(lab_row, "Armory", main.open_armory)
	ab.tooltip_text = "A"
	ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var how := Ui.vbox(left, 4)
	Ui.label(how, "How a run works", "Tag")
	for line in [
		"Draft a warrior against five rivals. Each warrior goes to one of you.",
		"Buy weapons, armor and training in the market, and set your tactics.",
		"Your warrior then duels the next rival on their own. Rivals gear up too.",
		"%d wins finishes a run. %d losses ends it." % [Run.RULES["winsToFinish"], Run.RULES["lives"]],
		"You start with %d warriors. Beat the others twice to recruit them." % GameData.unlock_rules()["starting"].size(),
		"Buying what you own upgrades it. Banked gold earns interest.",
	]:
		Ui.label(how, "•  " + line, "SmallMuted")
	_tips_button(how)

	# Right: warrior picker and details.
	var right := Ui.expand(Ui.vbox(page, 12))
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var heading := Ui.hbox(right, 10)
	Ui.label(heading, "The warriors", "H2", false)
	_roster_count(heading)
	pulse_targets["tip:roster"] = heading
	_banner(right, main.title_pick)
	var grid := GridContainer.new()
	# As many across as fit beside the left column (tiles about 84 wide).
	var avail: float = main.size.x - 24 * 3 - 340
	grid.columns = clampi(int((avail + 6) / 78.0), 6, 12)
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
	var r = main.run
	var page := Ui.hbox(Ui.margin(self, main.pad()), 12)
	var col := Ui.expand(Ui.vbox(page, 8), 1.0)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The picker scrolls if the screen is short; the run card stays in view.
	var left := Ui.scroll(col, 8)
	_daily_card(left, true)
	var heading := Ui.hbox(left, 8)
	Ui.label(heading, "The warriors", "H2", false)
	_roster_count(heading)
	pulse_targets["tip:roster"] = heading
	Ui.spacer(heading)
	var got: int = GameData.achievements().filter(func(a): return Achievements.is_earned(main.profile, a["id"])).size()
	var ach := Ui.button(heading, "Achievements  %d/%d" % [got, GameData.achievements().size()], main.open_achievements, "SmallButton")
	pulse_targets["tip:achievements"] = ach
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
	_tips_button(left)
	if r != null and r["status"] == "shopping":
		var cont := Ui.card(col, "Card", 6)
		var head := Ui.hbox(cont, 10)
		head.add_child(Ui.token(r["warriorId"], 32))
		var info := Ui.expand(Ui.vbox(head, 0))
		Ui.label(info, "Run in progress", "Tag")
		Ui.label(info, "%s · round %d" % [GameData.warrior(r["warriorId"])["name"], int(r["round"])], "H3", false)
		var pips := Ui.hbox(cont, 8)
		pips.add_child(Pips.new(int(r["wins"]), Run.RULES["winsToFinish"], Ui.c("win"), 8))
		pips.add_child(Pips.new(int(r["lives"]), Run.RULES["lives"], Ui.c("accent"), 10))
		Ui.button(cont, "Continue run", main.continue_run, "PrimaryButton")

	var right := Ui.expand(Ui.vbox(page, 8), 1.3)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var id := main.title_pick
	var card := Ui.card(right, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The welcome tip has the run's rules; the card is about the warrior.
	Ui.warrior_summary(Ui.scroll(card, 8), main.profile, id, not Unlocks.is_unlocked(main.profile, id), _LOCKED_EXTRA,
		Vector2(110, 170) if main.size.x >= 900 else Vector2(76, 120), true, Ui.record_text(main.records, id))
	var start := Ui.button(right, _draft_label(), main.request_draft, "PrimaryButton")
	start.custom_minimum_size.y = 48
	pulse_targets["tip:start"] = start


## Where each warrior stands in the banner: a setting near their home
## where one fits; the rest take dawn, noon or dusk in turn.
const HOME_SCENES := {
	"viking": "snow", "varangian": "snow", "joseon": "snow", "highlander": "rain", "tlingit": "rain", "celt": "mud",
	"egyptian": "heat", "mamluk": "heat", "persian": "heat", "zulu": "heat", "apache": "heat", "moro": "forest",
	"aztec": "forest", "maori": "forest", "agojie": "forest", "haudenosaunee": "forest", "hawaiian": "dusk",
	"comanche": "dusk", "mongol": "dawn", "inca": "dawn", "samurai": "dawn", "shaolin": "dawn",
}


func _scene_for(id: String) -> String:
	return HOME_SCENES.get(id, ["dawn", "noon", "dusk"][_ids.find(id) % 3])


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
	var start := Ui.button(foot, _draft_label(), main.request_draft, "PrimaryButton")
	start.custom_minimum_size = Vector2(240, 46)
	pulse_targets["tip:start"] = start


## Today's challenge: play it, continue it, or its result and the streak.
func _daily_card(parent: Node, compact: bool) -> void:
	var date := Daily.today()
	var rec = main.daily["days"].get(date)
	var card := Ui.card(parent, "Card", 4 if compact else 6)
	var head := Ui.hbox(card, 8)
	Ui.label(head, "Daily challenge", "H3", false)
	Ui.spacer(head)
	var streak := Daily.streak(main.daily["days"], date)
	if streak > 0:
		Ui.chip(head, "STREAK %d" % streak, Ui.c("gold")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if Daily.finished(rec):
		var line := "Abandoned." if rec["status"] == "abandoned" and not rec.has("warriorId") else "%s%s: %d wins, %d losses." % [
			"Abandoned · " if rec["status"] == "abandoned" else "", GameData.warrior(rec["warriorId"])["name"],
			int(rec["wins"]), int(rec["losses"])]
		Ui.label(card, line, "Small")
		Ui.label(card, "A new challenge comes tomorrow.", "SmallMuted")
		if rec.has("warriorId"):
			Ui.button(card, "Copy result", func(): main.copy_daily(date), "SmallButton")
		return
	if not compact:
		Ui.label(card, "%s. The same draft, rivals and shops for everyone today; one try." % Daily.pretty(date), "SmallMuted")
	var going: bool = rec is Dictionary
	var b := Ui.button(card, "Continue today's challenge" if going else "Play today's challenge", main.request_daily,
		"PrimaryButton" if not compact and main.run == null else "")
	b.tooltip_text = "D"


const _LOCKED_EXTRA := "The daily challenge lets anyone play any warrior."


## Achievements earned so far, and the way to the list.
func _achievements_card(parent: Node) -> void:
	var all: Array = GameData.achievements()
	var got: int = all.filter(func(a): return Achievements.is_earned(main.profile, a["id"])).size()
	var card := Ui.card(parent, "Card", 6)
	var head := Ui.hbox(card, 8)
	Ui.label(head, "Achievements", "H3", false)
	Ui.spacer(head)
	var n := Ui.label(head, "%d of %d" % [got, all.size()], "Gold", false)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar := ProgressBar.new()
	bar.max_value = all.size()
	bar.value = got
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	card.add_child(bar)
	var b := Ui.button(card, "See them all", main.open_achievements)
	b.tooltip_text = "V"
	pulse_targets["tip:achievements"] = card


## Shows the tutorial's tips again (Main.replay_tips).
func _tips_button(parent: Node) -> HBoxContainer:
	var row := Ui.hbox(parent, 8)
	var b := Ui.button(row, "Show the tips again" if main.tips_on else "Turn the tips back on", main.replay_tips, "SmallButton")
	b.tooltip_text = "The short tips that explain each screen"
	return row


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
		sb.bg_color = Ui.c("line")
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
			if main.run != null and main.run["status"] == "shopping":
				main.continue_run()
			else:
				return false
		KEY_L:
			main.open_lab()
		KEY_A:
			main.open_armory()
		KEY_V:
			main.open_achievements()
		KEY_D:
			main.request_daily()
		_:
			return false
	return true
