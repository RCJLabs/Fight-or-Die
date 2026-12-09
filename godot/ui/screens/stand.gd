extends Screen
## Last stand (LastStand, laststand.json): today's warrior holds the pass
## on one life against foe after foe, the same for everyone today. Shows
## the foes beaten, your warrior (blood and wounds carried), the next foe,
## your tactics, and Fight; after a win, the beaten foe's gear to take one
## piece of; at the end, how many you held. Opened from the title screen
## (Main.open_stand); Esc goes back.

const WOUND_WORDS := ["", "light", "serious", "grave"]


func build() -> void:
	var s = main.stand
	if not (s is Dictionary):
		return
	var compact: bool = main.compact
	var page := Ui.scroll_page(self, 10 if compact else 12)
	var head := Ui.hbox(page, 12)
	var ht := Ui.vbox(head, 0)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(ht, "Last stand", "H1")
	Ui.label(ht, "%s · hold the pass on one life. The same warrior and foes for everyone today; no market, but a beaten foe's gear is yours to take." % s["date"], "SmallMuted")
	var back := Ui.button(head, "Back", main.home, "GhostButton")
	back.tooltip_text = "Esc"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# The foes so far.
	var ladder := HFlowContainer.new()
	ladder.add_theme_constant_override("h_separation", 6)
	ladder.add_theme_constant_override("v_separation", 6)
	page.add_child(ladder)
	for k in s["history"].size():
		var h: Dictionary = s["history"][k]
		var name: String = GameData.warrior(h["foe"])["name"]
		match h["outcome"]:
			"win":
				Ui.chip(ladder, "✓ " + name, Ui.c("win"))
			"draw":
				Ui.chip(ladder, "= " + name, Ui.c("gold"))
			_:
				Ui.chip(ladder, "✗ " + name, Ui.c("loss"))
	if s["status"] != "over":
		Ui.chip(ladder, "%d · ?" % (s["history"].size() + 1), Ui.c("accent"))

	if s["status"] == "over":
		_over(page, s)
		return
	if s["status"] == "spoils":
		_spoils(page, s)
	var cols: Container = Ui.vbox(page, 10) if compact else Ui.hbox(page, 12)
	_you(cols, s)
	_foe(cols, s)
	var go := Ui.button(page, "Fight foe %d  →" % (s["history"].size() + 1), main.stand_fight, "PrimaryButton")
	go.custom_minimum_size.y = 46
	go.tooltip_text = "Enter"
	go.disabled = s["status"] != "ready"
	if go.disabled:
		go.tooltip_text = "Take a piece of the spoils, or leave them, first."


## Your warrior: the figure, blood and wounds carried, gear and tactics.
func _you(parent: Container, s: Dictionary) -> void:
	var compact: bool = main.compact
	var card := Ui.card(parent, "Card", 6)
	card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.get_parent().size_flags_stretch_ratio = 1.4
	var b := LastStand.stand_build(s)
	var top := Ui.hbox(card, 12)
	var fig := FightStage.new()
	fig.custom_minimum_size = Vector2(80, 124) if compact else Vector2(96, 150)
	fig.show_one(b, "", "dusk")
	top.add_child(fig)
	var info := Ui.vbox(top, 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(info, "You: the %s" % GameData.warrior(s["warriorId"])["name"], "H3")
	var hurt := Ui.rich(info, _condition(s), 13)
	hurt.fit_content = true
	Ui.rich(info, Ui.gear_list(b), 13)
	for key in ["range", "target", "tempo"]:
		var opts: Array = GameData.tactic_options()[key].map(func(o): return [o["name"], o["id"], o["desc"]])
		var row := Ui.hbox(card, 8)
		var l := Ui.label(row, key.capitalize(), "SmallMuted", false)
		l.custom_minimum_size.x = 90
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.segmented(row, opts, s["tactics"][key], func(v): main.set_stand_tactic(key, v), true).size_flags_horizontal = Control.SIZE_EXPAND_FILL


## "Blood 72 of 100 · wounds: arms (light)", healed a little after each fight.
func _condition(s: Dictionary) -> String:
	var r: Dictionary = LastStand.rules()
	var parts: Array = []
	for l in LastStand.LOCS:
		var lv := int(s["wounds"][l])
		if lv > 0:
			parts.append("%s (%s)" % [l, WOUND_WORDS[mini(lv, 3)]])
	var col := "win" if int(s["blood"]) >= 80 else ("gold" if int(s["blood"]) >= 50 else "loss")
	var line := "[color=%s][b]Blood %d[/b][/color] of 100" % [Ui.hex(col), int(s["blood"])]
	line += " · wounds: " + (", ".join(parts) if not parts.is_empty() else "none")
	if not s["history"].is_empty():
		line += "\n" + Ui.muted("After each fight: +%d blood, wounds a level lighter." % int(r["heal"]["blood"]))
	return line


func _foe(parent: Container, s: Dictionary) -> void:
	var i: int = s["history"].size()
	var foe := LastStand.next_foe(s)
	var card := Ui.card(parent, "Card", 6)
	card.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := Ui.hbox(card, 10)
	top.add_child(Ui.token(foe["warriorId"], 44))
	var t := Ui.vbox(top, 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(t, "Foe %d: the %s" % [i + 1, GameData.warrior(foe["warriorId"])["name"]], "H3")
	Ui.label(t, "Kitted out like a round-%d rival. Each foe comes a little better armed." % LastStand.foe_round(i), "SmallMuted")
	Ui.rich(card, Ui.gear_list(foe["build"]), 13)


## The beaten foe's gear: take one piece (free, stars and all), or leave it.
func _spoils(page: VBoxContainer, s: Dictionary) -> void:
	var card := Ui.card(page, "Card", 6)
	var last: Dictionary = s["history"][s["history"].size() - 1]
	Ui.rich(card, "[b]Spoils of the %s.[/b] Take one piece of their gear, free; it replaces yours in that slot. Or leave it." % Ui.esc(GameData.warrior(last["foe"])["name"]), 15).fit_content = true
	var row: Container = Ui.vbox(card, 6) if main.compact else Ui.hbox(card, 8)
	for k in s["offer"].size():
		var e: Dictionary = s["offer"][k]
		var item: Dictionary = GameData.item(e["id"])
		var box := Ui.card(row, "Card", 4)
		box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.label(box, Ui.slot_label(item["slot"]).to_upper(), "SmallMuted")
		Ui.label(box, item["name"] + ((" " + Describe.stars(int(e["q"]))) if int(e["q"]) > 1 else ""), "H3")
		Ui.label(box, Ui.stat_lines(item, int(e["q"])), "Small")
		var mine = s["loadout"].get(item["slot"])
		Ui.label(box, ("Replaces your %s" % GameData.item(mine["id"])["name"]) if mine != null else "Fills an empty slot", "SmallMuted")
		box.get_parent().tooltip_text = Ui.item_tooltip(item, int(e["q"]))
		Ui.button(box, "Take", func(): main.stand_take(k), "PrimaryButton" if k == 0 else "")
	Ui.button(card, "Leave it", main.stand_leave, "GhostButton")


## The end: foes held, how the last fight went, and the best of past days.
func _over(page: VBoxContainer, s: Dictionary) -> void:
	var card := Ui.card(page, "Card", 8)
	var n := int(s["beaten"])
	var full: bool = n >= int(LastStand.rules()["maxFoes"])
	var big := Ui.label(card, ("You held the pass: all %d foes." % n) if full else ("You held the pass against %d foe%s." % [n, "" if n == 1 else "s"]), "H2", false)
	big.add_theme_color_override("font_color", Ui.c("gold"))
	if not full and not s["history"].is_empty():
		var h: Dictionary = s["history"][s["history"].size() - 1]
		Ui.label(card, "The %s ended it (%s, tick %d)." % [GameData.warrior(h["foe"])["name"], str(h["method"]).replace("_", " "), int(h["ticks"])], "Small")
	var days: Dictionary = main.stand_days
	var best := 0
	var best_day := ""
	for d in days:
		if int(days[d]) > best:
			best = int(days[d])
			best_day = d
	if best > 0:
		Ui.label(card, "Your best stand: %d foe%s (%s). %d day%s stood." % [best, "" if best == 1 else "s", best_day, days.size(), "" if days.size() == 1 else "s"], "SmallMuted")
	Ui.label(card, "A new stand, with a new warrior and foes, comes tomorrow.", "SmallMuted")
	_board(page, s)
	var row := Ui.hbox(page, 10)
	var home := Ui.button(row, "Back", main.home, "PrimaryButton")
	home.tooltip_text = "Enter"


## The day's board, when you're online: the best stands, and yours.
func _board(page: VBoxContainer, s: Dictionary) -> void:
	if not main.is_registered():
		return
	var card := Ui.card(page, "Card", 4)
	var head := Ui.hbox(card, 8)
	Ui.label(head, "Today's board", "H3").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rk = main.stand_ranks.get(s["date"])
	if rk is Dictionary and int(rk["rank"]) > 0:
		Ui.label(head, "You: #%d of %d" % [int(rk["rank"]), int(rk["players"])], "Small", false)
	var b: Dictionary = main.stand_board
	if b.get("date") != s["date"] or not (b.get("data") is Dictionary):
		Ui.label(card, "Loading…" if b.get("busy", false) else str(b.get("error", "")) if str(b.get("error", "")) != "" else "Not loaded yet.", "SmallMuted")
		return
	var entries: Array = b["data"].get("entries", [])
	if entries.is_empty():
		Ui.label(card, "No stands sent yet today.", "SmallMuted")
		return
	var you = b["data"].get("you")
	var rows: Array = entries.slice(0, 10)
	if you is Dictionary and int(you["rank"]) > rows.size():
		rows.append(you)
	for e in rows:
		var line := "#%d  %s · %d foe%s · %d ticks" % [int(e["rank"]), e["name"], int(e["beaten"]), "" if int(e["beaten"]) == 1 else "s", int(e["ticks"])]
		var l := Ui.label(card, line, "Small")
		if e.get("you", false):
			l.add_theme_color_override("font_color", Ui.c("accent"))


func on_key(k: Key) -> bool:
	var s = main.stand
	if not (s is Dictionary):
		return false
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		if s["status"] == "ready":
			main.stand_fight()
		elif s["status"] == "over":
			main.home()
		return true
	return false
