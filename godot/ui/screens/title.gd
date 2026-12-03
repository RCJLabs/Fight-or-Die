extends Screen
## Title: continue the saved run, pick a warrior and start a new run, or
## open the Lab. Arrow keys pick, Enter starts, C continues, L opens the Lab.

var _ids: Array[String] = []


func build() -> void:
	_ids = GameData.warrior_ids()
	if not _ids.has(main.title_pick):
		main.title_pick = _ids[0]
	var r = main.run
	var page := Ui.hbox(Ui.margin(self, 24), 24)

	# Left: name, continue, lab, how to play.
	var left := Ui.vbox(page, 14)
	left.custom_minimum_size.x = 340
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
	var lab := Ui.card(left, "Card", 6)
	Ui.label(lab, "Matchup lab", "H3")
	Ui.label(lab, "Pit any two warriors against each other up to 5,000 times.", "SmallMuted")
	Ui.button(lab, "Open lab", main.open_lab).tooltip_text = "L"
	var how := Ui.vbox(left, 4)
	Ui.label(how, "How a run works", "Tag")
	for line in [
		"Buy weapons, armor and training in the market, and set your tactics.",
		"Your warrior then duels a rival on their own. Read the log to see why.",
		"%d wins finishes a run. %d losses ends it." % [Run.RULES["winsToFinish"], Run.RULES["lives"]],
		"Buying what you own upgrades it. Banked gold earns interest.",
	]:
		Ui.label(how, "•  " + line, "SmallMuted")

	# Right: warrior picker and details.
	var right := Ui.expand(Ui.vbox(page, 12))
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Ui.label(right, "Choose your warrior", "H2")
	var grid := GridContainer.new()
	grid.columns = _ids.size()
	grid.add_theme_constant_override("h_separation", 10)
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
		c.add_child(Ui.token(id, 52))
		var n := Ui.label(v, w["name"], "H3", false)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.clip_text = true
		tile.pressed.connect(func(): _pick(id))
	_detail(right, main.title_pick)


func _detail(parent: Node, id: String) -> void:
	var w := GameData.warrior(id)
	var card := Ui.card(parent, "Card", 10)
	card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var head := Ui.hbox(card, 16)
	head.add_child(Ui.token(id, 72))
	var names := Ui.expand(Ui.vbox(head, 2))
	Ui.label(names, w["name"], "H1")
	Ui.label(names, str(w["era"]).to_upper(), "Tag")
	Ui.label(card, w["blurb"])

	var cols := Ui.hbox(card, 24)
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

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(grow)
	var foot := Ui.hbox(card, 12)
	Ui.label(foot, "← → to choose · Enter to start", "SmallMuted", false)
	Ui.spacer(foot)
	var start := Ui.button(foot, "Start run as %s  →" % w["name"], func(): main.request_new_run(id), "PrimaryButton")
	start.custom_minimum_size = Vector2(260, 46)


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
			main.request_new_run(main.title_pick)
		KEY_C:
			if main.run != null and main.run["status"] == "shopping":
				main.continue_run()
			else:
				return false
		KEY_L:
			main.open_lab()
		_:
			return false
	return true
