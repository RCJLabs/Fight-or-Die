extends Screen
## Stats & awards, on one page without tabs: the achievements
## (Achievements, achievements.json) by group, earned or not, with progress
## for the counted ones; beside them your stats (PlayerStats): the headline
## numbers, your nemesis, best runs, foes, champions and the gear you buy
## most. Each warrior's own record is on the Warriors screen. Opened from
## the title screen; Esc goes back.


func build() -> void:
	var compact: bool = main.compact
	var m := Ui.margin(self, main.pad())
	var page := Ui.vbox(m, 8 if compact else 12)
	var all: Array = GameData.achievements()
	var got: int = all.filter(func(a): return Achievements.is_earned(main.profile, a["id"])).size()
	var head := Ui.hbox(page, 12)
	Ui.label(head, "Stats & awards", "H1", false)
	Ui.spacer(head)
	Ui.button(head, "Back", main.home, "GhostButton").tooltip_text = "Esc"
	var cols := Ui.hbox(page, 12 if compact else 20)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Each column scrolls only if the window is too short for it.
	var left := Ui.scroll(Ui.expand(Ui.vbox(cols, 0), 2.2), 6 if compact else 8)
	left.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.get_parent().get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var right := Ui.scroll(Ui.expand(Ui.vbox(cols, 0), 1.0), 6 if compact else 8)
	right.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.get_parent().get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL

	var ah := Ui.hbox(left, 8)
	Ui.label(ah, "Achievements", "H2", false)
	var count := Ui.label(ah, "%d of %d" % [got, all.size()], "SmallMuted", false)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count.tooltip_text = "Each is earned once, in any run, the daily challenge included."
	count.mouse_filter = Control.MOUSE_FILTER_PASS
	# One grid, in group order: fights, runs, builds, the roster.
	var grid := GridContainer.new()
	grid.columns = 3 if compact else 5
	grid.add_theme_constant_override("h_separation", 6 if compact else 8)
	grid.add_theme_constant_override("v_separation", 6 if compact else 8)
	left.add_child(grid)
	for g in GameData.achievement_groups():
		for a in all:
			if a["group"] == g["id"]:
				_card(grid, a)
	_stats(right)


func _card(grid: GridContainer, a: Dictionary) -> void:
	var earned := Achievements.is_earned(main.profile, a["id"])
	var panel := Ui.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_FILL
	var sb := UiTheme.box(Ui.c("card"), Ui.c("gold") if earned else Ui.c("line"), 8, 2 if earned else 1, 10, 6)
	panel.add_theme_stylebox_override("panel", sb)
	grid.add_child(panel)
	var v := Ui.vbox(panel, 2)
	var top := Ui.hbox(v, 6)
	var name := Ui.label(top, a["name"], "Small", false)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	if earned:
		name.add_theme_color_override("font_color", Ui.c("gold"))
		Ui.label(top, "✓", "Small", false).add_theme_color_override("font_color", Ui.c("gold"))
	var p = Achievements.progress(main.profile, a["id"])
	var desc: String = a["desc"]
	if p != null and not earned:
		desc += " %d of %d." % [p["have"], p["need"]]
	Ui.label(v, desc, "SmallMuted")


# ── Your stats ──────────────────────────────────────────────────────────────

func _stats(page: VBoxContainer) -> void:
	var t := PlayerStats.totals(main.records)
	var st: Dictionary = main.stats
	Ui.label(page, "Your stats", "H2")
	if t["runs"] == 0:
		Ui.label(page, "Finish a run and your stats start here: who beats you, what you buy and your best runs. Each warrior's record is on the Warriors screen.", "Muted")
		return
	# The headline numbers.
	var tiles := HFlowContainer.new()
	tiles.add_theme_constant_override("h_separation", 6)
	tiles.add_theme_constant_override("v_separation", 6)
	page.add_child(tiles)
	_tile(tiles, str(t["runs"]), "runs" if t["runs"] != 1 else "run")
	_tile(tiles, str(t["crowns"]), "crowns" if t["crowns"] != 1 else "crown", Ui.c("gold") if t["crowns"] > 0 else Color.TRANSPARENT)
	if t["fights"] > 0:
		_tile(tiles, "%d%%" % Ui.pct(t["won"], t["fights"]), "of %d fights won" % t["fights"])
		_tile(tiles, Ui.to_fixed(float(t["rounds"]) / t["tracked"], 1), "average round")
	_tile(tiles, str(t["best"]), "wins, best run")
	var h := Unlocks.heroic_of(main.profile)
	if h > 0:
		_tile(tiles, "H%d" % h, "highest Heroic", Ui.c("gold"))
	# Pick the winner (Calls): fights called while watching a lobby.
	var c := Calls.of(st)
	if c["made"] > 0:
		_tile(tiles, "%d/%d" % [c["right"], c["made"]], "winners called right")
		if c["best"] > 1:
			_tile(tiles, str(c["best"]), "calls right in a row, best")
	_nemesis(page, st)
	_top(page, st)
	_foes(page, st)
	_champions(page, st)
	_items(page, st)
	if t["tracked"] < t["runs"]:
		Ui.label(page, "Fights won, rounds and foes count from runs finished since December 2026.", "SmallMuted")


## A big number with what it counts.
func _tile(parent: Node, value: String, what: String, accent := Color.TRANSPARENT) -> void:
	var panel := Ui.panel()
	panel.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("card"), accent if accent.a > 0 else Ui.c("line"), 8, 2 if accent.a > 0 else 1, 10, 4))
	parent.add_child(panel)
	var v := Ui.vbox(panel, 0)
	var n := Ui.label(v, value, "H2", false)
	if accent.a > 0:
		n.add_theme_color_override("font_color", accent)
	Ui.label(v, what, "SmallMuted", false)


## The warriors that beat you most (and those you beat most), in ordinary rounds.
func _foes(parent: Node, st: Dictionary) -> void:
	var deadly := PlayerStats.most(st["foes"], 3, "lost")
	var prey := PlayerStats.most(st["foes"], 3, "won")
	if deadly.is_empty() and prey.is_empty():
		return
	Ui.label(parent, "Foes", "H2")
	var card := Ui.card(parent, "Card", 6)
	Ui.label(card, "In ordinary rounds; your record against them, won–lost.", "SmallMuted")
	if not deadly.is_empty():
		Ui.label(card, "Deadliest", "Tag")
		for row in deadly:
			_foe_row(card, row[0], st["foes"][row[0]], true)
	if not prey.is_empty():
		Ui.label(card, "Favorite prey", "Tag")
		for row in prey:
			_foe_row(card, row[0], st["foes"][row[0]], false)


## Your nemesis, a rival bot who beat you twice in a run, and the scores
## you've settled (PlayerStats.rival_fight).
func _nemesis(parent: Node, st: Dictionary) -> void:
	var n = st.get("nemesis")
	var settled: Array = st.get("settled", [])
	if not (n is Dictionary) and settled.is_empty():
		return
	Ui.label(parent, "Nemesis", "H2")
	var card := Ui.card(parent, "Card", 6)
	if n is Dictionary:
		var row := Ui.hbox(card, 8)
		row.add_child(Ui.token(n["warriorId"], 32))
		var v := Ui.expand(Ui.vbox(row, 0))
		var h := Ui.label(v, "%s · %s" % [n["name"], GameData.warrior(n["warriorId"])["name"]], "H3")
		h.add_theme_color_override("font_color", Ui.c("loss"))
		Ui.label(v, "%s. Has beaten you %d times. They take a seat in your next draft: beat them to settle the score." % [
			PlayerStats.style_name(n["style"]), int(n["beats"])], "SmallMuted")
	else:
		Ui.label(card, "No nemesis now. A rival who beats you twice in a run becomes one.", "SmallMuted")
	if not settled.is_empty():
		Ui.label(card, "Scores settled", "Tag")
		for s in settled.slice(0, 3):
			var row := Ui.hbox(card, 8)
			row.add_child(Ui.token(s["warriorId"], 24))
			var l := Ui.label(row, "%s’s %s" % [s["name"], GameData.warrior(s["warriorId"])["name"]], "", false)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			Ui.spacer(row)
			Ui.label(row, s["date"], "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _foe_row(parent: Node, id: String, f: Dictionary, deadly: bool) -> void:
	var row := Ui.hbox(parent, 8)
	row.add_child(Ui.token(id, 24))
	var name := Ui.label(row, GameData.warrior(id)["name"], "", false)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(row)
	_score(row, f, "loss" if deadly else "win")


## "2–1", won–lost, at the end of a row, in the color of how it's gone.
func _score(row: Node, f: Dictionary, color: String) -> void:
	var l := Ui.label(row, "%d–%d" % [f["won"], f["lost"]], "", false)
	l.add_theme_color_override("font_color", Ui.c(color))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Every champion you've met, your record against them.
func _champions(parent: Node, st: Dictionary) -> void:
	if st["champions"].is_empty():
		return
	var ids: Array = st["champions"].keys()
	ids.sort_custom(func(a, b):
		var la := int(st["champions"][a]["lost"])
		var lb := int(st["champions"][b]["lost"])
		return la > lb if la != lb else a < b)
	Ui.label(parent, "Champions", "H2")
	var card := Ui.card(parent, "Card", 6)
	var grid := GridContainer.new()
	grid.columns = 1 if main.size.x < 1100 else 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 6)
	card.add_child(grid)
	for id in ids:
		var c: Dictionary = GameData.champions()[id]
		var f: Dictionary = st["champions"][id]
		var row := Ui.hbox(grid, 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(Ui.token(c["warriorId"], 24))
		var name := Ui.label(row, c["name"], "", false)
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name.tooltip_text = Ui.champion_who(id)
		name.mouse_filter = Control.MOUSE_FILTER_PASS
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.clip_text = true
		_score(row, f, "win" if f["won"] >= f["lost"] else "loss")


## The gear you buy most.
func _items(parent: Node, st: Dictionary) -> void:
	var top := PlayerStats.most(st["items"], 8)
	if top.is_empty():
		return
	Ui.label(parent, "Most bought", "H2")
	var card := Ui.card(parent, "Card", 6)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	card.add_child(grid)
	for row in top:
		var it := GameData.item(row[0])
		var cell := Ui.hbox(grid, 8)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.tooltip_text = Ui.item_tooltip(it)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var icon := ItemIcon.new(it, 1, 28.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon)
		var name := Ui.label(cell, it["name"], "Small", false)
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.clip_text = true
		Ui.label(cell, "×%d" % row[1], "SmallMuted", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Your best runs.
func _top(parent: Node, st: Dictionary) -> void:
	if st["top"].is_empty():
		return
	Ui.label(parent, "Best runs", "H2")
	var card := Ui.card(parent, "Card", 6)
	for t in st["top"]:
		var row := Ui.hbox(card, 8)
		row.add_child(Ui.token(t["warriorId"], 24))
		var v := Ui.vbox(row, 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title: String = GameData.warrior(t["warriorId"])["name"]
		if t["heroic"] > 0:
			title += "  [color=%s]H%d[/color]" % [Ui.hex("gold"), t["heroic"]]
		Ui.rich(v, "[b]%s[/b]" % title, 14).fit_content = true
		Ui.label(v, "%d wins · %d losses · round %d%s" % [t["wins"], t["losses"], t["round"],
			(" · " + t["date"]) if t["date"] != "" else ""], "SmallMuted", false)
		if t["crowned"]:
			Ui.chip(row, "Crowned", Ui.c("gold")).size_flags_vertical = Control.SIZE_SHRINK_CENTER


func on_key(k: Key) -> bool:
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		main.home()
		return true
	return false
