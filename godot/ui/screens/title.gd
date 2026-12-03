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
	var grid := GridContainer.new()
	grid.columns = mini(_ids.size(), 8)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for id in _ids:
		var w := GameData.warrior(id)
		var tile := ClickCard.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.selected = id == main.title_pick
		tile.tooltip_text = w["blurb"]
		grid.add_child(tile)
		var v := Ui.vbox(tile, 6)
		var c := CenterContainer.new()
		v.add_child(c)
		c.add_child(_token(id, 40))
		var n := Ui.label(v, w["name"], "Small", false)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		_lock_tag(v, id)
		tile.pressed.connect(func(): _pick(id))
	_detail(right, main.title_pick)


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
	var w := GameData.warrior(id)
	var card := Ui.card(right, "Card", 8)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body := Ui.scroll(card, 8)
	var head2 := Ui.hbox(body, 12)
	head2.add_child(Ui.figure(id, Vector2(110, 170)))
	var names := Ui.expand(Ui.vbox(head2, 2))
	Ui.label(names, w["name"], "H1")
	Ui.label(names, str(w["era"]).to_upper(), "Tag")
	Ui.label(names, w["blurb"], "Small")
	if not Unlocks.is_unlocked(main.profile, id):
		Ui.recruit_note(body, main.profile, id, _LOCKED_EXTRA)
	Ui.label(body, "Passive · " + w["passive"]["name"], "H3")
	Ui.label(body, w["passive"]["desc"], "SmallMuted")
	Ui.label(body, "Starting kit", "H3")
	for slot in w["startingKit"]:
		var it := GameData.item(w["startingKit"][slot])
		var row := Ui.hbox(body, 8)
		Ui.label(row, Ui.slot_label(slot), "SmallMuted", false).custom_minimum_size.x = 90
		Ui.label(row, it["name"], "Small", false)
	Ui.label(body, "%d wins finishes a run, %d losses ends it. Buying what you own upgrades it; banked gold earns interest." % [
		Run.RULES["winsToFinish"], Run.RULES["lives"]], "SmallMuted")
	var start := Ui.button(right, _draft_label(), main.request_draft, "PrimaryButton")
	start.custom_minimum_size.y = 48
	pulse_targets["tip:start"] = start


func _detail(parent: Node, id: String) -> void:
	var w := GameData.warrior(id)
	var card := Ui.card(parent, "Card", 10)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The warrior drawn in their historical kit, beside the details.
	var top := Ui.hbox(card, 18)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fig := Ui.figure(id, Vector2(170, 0))
	fig.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_child(fig)
	var info := Ui.expand(Ui.vbox(top, 10))
	var names := Ui.vbox(info, 2)
	Ui.label(names, w["name"], "H1")
	Ui.label(names, str(w["era"]).to_upper(), "Tag")
	Ui.label(info, w["blurb"])
	if not Unlocks.is_unlocked(main.profile, id):
		Ui.recruit_note(info, main.profile, id, _LOCKED_EXTRA)

	var cols := Ui.hbox(info, 24)
	var passive := Ui.expand(Ui.vbox(cols, 4))
	Ui.label(passive, "Passive", "Tag")
	Ui.label(passive, w["passive"]["name"], "H3")
	Ui.label(passive, w["passive"]["desc"], "SmallMuted")
	var kit := Ui.expand(Ui.vbox(cols, 6))
	Ui.label(kit, "Starting kit", "Tag")
	for slot in w["startingKit"]:
		var it := GameData.item(w["startingKit"][slot])
		var row := Ui.hbox(kit, 8)
		row.tooltip_text = Ui.item_tooltip(it)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		Ui.label(row, Ui.slot_label(slot), "SmallMuted", false).custom_minimum_size.x = 96
		Ui.label(row, it["name"], "Small", false)

	var foot := Ui.hbox(card, 12)
	Ui.label(foot, "← → to browse · Enter to draft", "SmallMuted", false)
	Ui.spacer(foot)
	var start := Ui.button(foot, _draft_label(), main.request_draft, "PrimaryButton")
	start.custom_minimum_size = Vector2(260, 46)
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


## A warrior's token, faded if you haven't recruited them.
func _token(id: String, d: int) -> Control:
	var t := Ui.token(id, d)
	if not Unlocks.is_unlocked(main.profile, id):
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
