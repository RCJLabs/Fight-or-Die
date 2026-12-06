extends Screen
## Historical scenarios (Scenario, scenarios.json): the list of battles with
## the stars earned in each, and a battle's briefing: the narration, your
## warrior with the kit choices and tactics, the foe, the goals, and Fight.
## A battle in progress (Main.scenario) is saved, so it can be left and
## resumed. Opened from the title screen; Esc goes back.


func build() -> void:
	var s = main.scenario
	if main.scenario_open and s is Dictionary and Scenario.by_id(s["id"]) != null:
		_briefing(Scenario.by_id(s["id"]), s)
	else:
		_list()


# ── The list ────────────────────────────────────────────────────────────────

func _list() -> void:
	var compact: bool = main.compact
	var page := Ui.scroll_page(self, 10 if compact else 14)
	var head := Ui.hbox(page, 12)
	Ui.label(head, "Historical battles", "H1", false)
	Ui.spacer(head)
	Ui.button(head, "Back", main.home, "GhostButton").tooltip_text = "Esc"
	Ui.label(page, "Three fights after a real battle, with the warrior and gear that fought it. Choose among a few items and set your tactics before each fight. Three stars: win, win every fight at the first try, and the battle's own goal.", "SmallMuted")
	var grid := GridContainer.new()
	grid.columns = 2 if compact else 3
	grid.add_theme_constant_override("h_separation", 8 if compact else 12)
	grid.add_theme_constant_override("v_separation", 8 if compact else 12)
	page.add_child(grid)
	for scn in GameData.scenarios():
		_list_card(grid, scn)


func _list_card(grid: GridContainer, scn: Dictionary) -> void:
	var card := ClickCard.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(card)
	card.pressed.connect(func(): main.open_scenario(scn["id"]))
	var v := Ui.vbox(card, 4)
	var top := Ui.hbox(v, 10)
	top.add_child(Ui.token(scn["warriorId"], 40))
	var t := Ui.vbox(top, 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(t, scn["name"], "H3")
	Ui.label(t, "%s · %s" % [scn["date"], GameData.warrior(scn["warriorId"])["name"]], "SmallMuted")
	var got: Dictionary = main.scenario_stars(scn["id"])
	var stars := Ui.label(top, _stars_text(got), "H3", false)
	stars.add_theme_color_override("font_color", Ui.c("gold"))
	stars.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stars.tooltip_text = "%d of 3 stars" % _count(got)
	var s = main.scenario
	if s is Dictionary and s["id"] == scn["id"] and int(s["fight"]) < scn["fights"].size():
		Ui.label(v, "In progress: fight %d of %d" % [int(s["fight"]) + 1, scn["fights"].size()], "Small").add_theme_color_override("font_color", Ui.c("accent"))
	else:
		Ui.label(v, scn["place"], "SmallMuted")


static func _count(got: Dictionary) -> int:
	return int(got.get("done", false)) + int(got.get("flawless", false)) + int(got.get("goal", false))


static func _stars_text(got: Dictionary) -> String:
	var n := _count(got)
	return "★".repeat(n) + "☆".repeat(3 - n)


# ── A battle ────────────────────────────────────────────────────────────────

func _briefing(scn: Dictionary, s: Dictionary) -> void:
	var compact: bool = main.compact
	var page := Ui.scroll_page(self, 10 if compact else 12)
	var n: int = scn["fights"].size()
	var i: int = mini(int(s["fight"]), n - 1)
	var finished: bool = int(s["fight"]) >= n

	var head := Ui.hbox(page, 12)
	var ht := Ui.vbox(head, 0)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(ht, scn["name"], "H1")
	Ui.label(ht, "%s · %s" % [scn["date"], scn["place"]], "SmallMuted")
	var back := Ui.button(head, "All battles", main.close_scenario, "GhostButton")
	back.tooltip_text = "Esc"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# The ladder: the three fights, the ones won ticked.
	var ladder := HFlowContainer.new()
	ladder.add_theme_constant_override("h_separation", 6)
	ladder.add_theme_constant_override("v_separation", 6)
	page.add_child(ladder)
	for k in n:
		var won: bool = (s["log"][k] as Array).any(func(a): return a.get("won", false))
		var col := Ui.c("win") if won else (Ui.c("accent") if k == i and not finished else Ui.c("muted"))
		Ui.chip(ladder, ("✓ " if won else "%d · " % (k + 1)) + scn["fights"][k]["name"], col)

	if finished:
		_finished(page, scn, s)
		return

	var f: Dictionary = scn["fights"][i]
	var attempts: Array = s["log"][i]
	# The story so far.
	var story := Ui.card(page, "Card", 6)
	if i == 0 and attempts.is_empty():
		Ui.label(story, scn["intro"], "")
	Ui.label(story, f["text"], "" if i > 0 or not attempts.is_empty() else "Muted")
	if not attempts.is_empty() and not attempts[-1]["won"]:
		var lost := Ui.label(story, "Beaten. %s Try again: attempt %d." % [scn["lost"] if i == n - 1 else "", attempts.size() + 1], "Small")
		lost.add_theme_color_override("font_color", Ui.c("loss"))

	var cols: Container = Ui.vbox(page, 10) if compact else Ui.hbox(page, 12)
	_you(cols, scn, s)
	_foe(cols, scn, i)
	_goals(page, scn)

	var go := Ui.button(page, "Fight the %s  →" % f["name"], main.scenario_fight, "PrimaryButton")
	go.custom_minimum_size.y = 46
	go.tooltip_text = "Enter"


func _you(parent: Container, scn: Dictionary, s: Dictionary) -> void:
	var compact: bool = main.compact
	var card := Ui.card(parent, "Card", 6)
	card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.get_parent().size_flags_stretch_ratio = 1.4
	var b := Scenario.build(scn, s["picks"], s["tactics"])
	var top := Ui.hbox(card, 12)
	var fig := FightStage.new()
	fig.custom_minimum_size = Vector2(80, 124) if compact else Vector2(96, 150)
	fig.show_one(b, "", "noon")
	top.add_child(fig)
	var info := Ui.vbox(top, 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(info, "You: the %s" % GameData.warrior(scn["warriorId"])["name"], "H3")
	Ui.rich(info, Ui.gear_list(b), 13)
	# The choices.
	for slot in scn["choices"]:
		var opts: Array = []
		for id in scn["choices"][slot]:
			opts.append([GameData.item(id)["name"] if id != null else "Nothing", id,
				GameData.item(id).get("note", "") if id != null else "Leave the %s slot empty." % Ui.slot_label(slot).to_lower()])
		var row := Ui.hbox(card, 8)
		var l := Ui.label(row, Ui.slot_label(slot), "SmallMuted", false)
		l.custom_minimum_size.x = 90
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.segmented(row, opts, s["picks"].get(slot), func(v): main.set_scenario_pick(slot, v), true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Tactics.
	var tac: Dictionary = Scenario.clean_tactics(s["tactics"])
	for key in ["range", "target", "tempo"]:
		var opts: Array = GameData.tactic_options()[key].map(func(o): return [o["name"], o["id"], o["desc"]])
		var row := Ui.hbox(card, 8)
		var l := Ui.label(row, key.capitalize(), "SmallMuted", false)
		l.custom_minimum_size.x = 90
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.segmented(row, opts, tac[key], func(v): main.set_scenario_tactic(key, v), true).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _foe(parent: Container, scn: Dictionary, i: int) -> void:
	var f: Dictionary = scn["fights"][i]
	var card := Ui.card(parent, "Card", 6)
	card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := Scenario.foe_build(scn, i)
	var top := Ui.hbox(card, 10)
	top.add_child(Ui.token(f["warriorId"], 44))
	var t := Ui.vbox(top, 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(t, f["name"], "H3")
	Ui.label(t, "Fights as the %s" % GameData.warrior(f["warriorId"])["name"], "SmallMuted")
	Ui.rich(card, Ui.gear_list(b), 13)
	var arena = f.get("arena")
	if arena != null and GameData.arenas().has(arena):
		var a: Dictionary = GameData.arenas()[arena]
		Ui.rich(card, "[b]Battlefield: %s.[/b] %s" % [Ui.esc(a["name"]), Ui.muted(a.get("desc", ""))], 13)


func _goals(page: VBoxContainer, scn: Dictionary) -> void:
	var got: Dictionary = main.scenario_stars(scn["id"])
	var card := Ui.card(page, "Card", 4)
	var lines := [["done", "Win all three fights."], ["flawless", "Win each fight at the first attempt."], ["goal", scn["goal"]["text"]]]
	for ln in lines:
		var row := Ui.hbox(card, 8)
		var star := Ui.label(row, "★" if got.get(ln[0], false) else "☆", "H3", false)
		star.add_theme_color_override("font_color", Ui.c("gold") if got.get(ln[0], false) else Ui.c("muted"))
		Ui.label(row, ln[1], "Small").size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _finished(page: VBoxContainer, scn: Dictionary, s: Dictionary) -> void:
	var st := Scenario.stars(scn, s["log"])
	var story := Ui.card(page, "Card", 8)
	Ui.label(story, scn["outro"], "")
	var tally := Ui.label(story, "This time: %s" % _stars_text(st), "H2", false)
	tally.add_theme_color_override("font_color", Ui.c("gold"))
	var miss: Array = []
	if not st["flawless"]:
		miss.append("win each fight at the first attempt")
	if not st["goal"]:
		miss.append(scn["goal"]["text"].substr(0, 1).to_lower() + scn["goal"]["text"].substr(1).trim_suffix("."))
	if not miss.is_empty():
		Ui.label(story, "For more stars: %s." % "; ".join(miss), "SmallMuted")
	var about := Ui.card(page, "Card", 4)
	Ui.label(about, "The history", "H3")
	Ui.label(about, scn["note"], "SmallMuted")
	_goals(page, scn)
	var row := Ui.hbox(page, 10)
	var again := Ui.button(row, "Fight it again", func(): main.open_scenario(scn["id"], true), "PrimaryButton")
	again.tooltip_text = "Enter"
	Ui.button(row, "All battles", main.close_scenario)


func on_key(k: Key) -> bool:
	if not main.scenario_open or main.scenario == null:
		return false
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		var scn = Scenario.by_id(main.scenario["id"])
		if int(main.scenario["fight"]) >= scn["fights"].size():
			main.open_scenario(scn["id"], true)
		else:
			main.scenario_fight()
		return true
	return false
