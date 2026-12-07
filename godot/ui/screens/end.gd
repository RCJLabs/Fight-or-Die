extends Screen
## End of run: the record, round by round, the final build, and what next.
## Keys: Enter runs again as the same warrior.


func build() -> void:
	var r: Dictionary = main.run
	var won: bool = r["status"] == "won"
	var w := GameData.warrior(r["warriorId"])
	var compact: bool = main.compact
	# Desktop: one column. Phone: the record, recruits and final build on the
	# left, the rounds on the right, and the buttons pinned under both.
	var page: VBoxContainer
	var rounds_col: VBoxContainer
	var outer: VBoxContainer
	if compact:
		outer = Ui.vbox(Ui.margin(self, main.pad()), 8)
		var cols := Ui.hbox(outer, 12)
		cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page = Ui.scroll(Ui.expand(Ui.vbox(cols, 0)), 6)
		rounds_col = Ui.scroll(Ui.expand(Ui.vbox(cols, 0)), 8)
	else:
		# One column that scrolls if it must, the buttons pinned under it.
		outer = Ui.vbox(Ui.margin(self, 24), 12)
		page = Ui.scroll(outer, 16)
		page.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
		rounds_col = page

	var banner := Ui.panel()
	var color := Ui.c("win") if won else Ui.c("loss")
	var sb := UiTheme.box(Ui.c("card"), Ui.c("line"), 12, 1, 14 if compact else 20, 8 if compact else 16)
	sb.border_color = color
	sb.border_width_left = 6
	banner.add_theme_stylebox_override("panel", sb)
	page.add_child(banner)
	var row := Ui.hbox(banner, 14 if compact else 20)
	row.add_child(Ui.token(r["warriorId"], 48 if compact else 72))
	var text := Ui.expand(Ui.vbox(row, 4))
	var title := Ui.label(text, "Crowned Champion" if r.get("crowned", false) else ("Run complete" if won else "Run over"), "H1" if compact else "Display")
	title.add_theme_color_override("font_color", color)
	var n_rounds: int = r["history"].size()
	var hero := int(r.get("heroic", 0))
	var twist: String = (GameData.mutators()[r["mutator"]]["name"] + " · ") if Run.mutator_id(r.get("mutator")) != null else ""
	Ui.label(text, "%s%s%s%s · %d round%s" % ["Daily challenge · " if r.get("daily") != null else "", ("Heroic %d · " % hero) if hero > 0 else "",
		twist, w["name"], n_rounds, "" if n_rounds == 1 else "s"], "Muted")
	# A crown unlocks the next Heroic level.
	var hn: Dictionary = main.heroic_news
	if hn.get("seed") == Rng.seed_string(r["seed"]):
		var lv := int(hn["level"])
		var add: String = GameData.heroic_levels()[lv - 1]["text"]
		var up := Ui.label(text, "Heroic %d unlocked: %s Choose it at the top of the draft." % [lv, add], "Small")
		up.add_theme_color_override("font_color", Ui.c("gold"))
		up.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A new best with this warrior (Main.records), when there was one to beat.
	var news: Dictionary = main.record_news
	if news.get("seed") == Rng.seed_string(r["seed"]) and int(news["runs"]) > 0 and int(r["wins"]) > int(news["prevBest"]):
		var best := Ui.label(text, "New best: %d wins (was %d)." % [int(r["wins"]), int(news["prevBest"])], "Small")
		best.add_theme_color_override("font_color", Ui.c("gold"))
	# The run's contract (Contracts): met and paid, or missed.
	if news.get("seed") == Rng.seed_string(r["seed"]) and news.get("contract") is Dictionary:
		var c := Contracts.for_run(r)
		if not c.is_empty():
			var met: bool = news["contract"]["met"]
			var cl := Ui.label(text, ("Contract met: %s, +%d mastery XP." if met else "Contract missed: %s.") % ([c["name"], int(c["xp"])] if met else [c["name"]]), "Small")
			cl.add_theme_color_override("font_color", Ui.c("gold") if met else Ui.c("muted"))
			cl.tooltip_text = c["text"]
	# A mastery level the run reached (Mastery), and what it unlocks.
	if news.get("seed") == Rng.seed_string(r["seed"]) and news.has("mastery"):
		var now := Mastery.level(main.records, r["warriorId"])
		if now > int(news["mastery"]):
			var unlock: String = GameData.mastery()["levels"][now - 1]["unlock"]
			if now == int(GameData.mastery()["kitLevel"]) and GameData.alt_kits().has(r["warriorId"]):
				unlock = "the %s kit. Choose it in the draft" % GameData.alt_kits()[r["warriorId"]]["name"]
			# A chronicle chapter it opens (Chronicle).
			var ch := Chronicle.chapter_at(now)
			if not ch.is_empty():
				unlock = unlock.trim_suffix(".") + ", and the chronicle's next chapter, %s" % str(ch["title"]).to_lower()
			var ml := Ui.label(text, "%s mastery %d: %s." % [GameData.warrior(r["warriorId"])["name"], now, unlock.trim_suffix(".")], "Small")
			ml.add_theme_color_override("font_color", Ui.c("gold"))
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var record := Ui.hbox(row, 16 if compact else 28)
	for part in [["Wins", r["wins"], "win"], ["Losses", r["losses"], "loss"], ["Draws", r["draws"], "draw"]]:
		var v := Ui.vbox(record, 0)
		var n := Ui.label(v, str(part[1]), "H1" if compact else "Display", false)
		n.add_theme_color_override("font_color", Ui.c(part[2]))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l := Ui.label(v, part[0].to_upper(), "Tag", false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# What this run added across runs: recruits (Unlocks) and achievements.
	var seed := str(r["seed"])
	var recruited: Array = GameData.warrior_ids().filter(func(id): return main.profile["recruitedIn"].get(id) == seed)
	var earned: Array = GameData.achievements().filter(func(a): return main.profile["achievements"].get(a["id"], "") == seed)
	if not recruited.is_empty() or not earned.is_empty():
		var rc: Container = Ui.vbox(Ui.card(page, "Card", 6), 8) if compact else Ui.hbox(Ui.card(page, "Card", 6), 32)
		if not recruited.is_empty():
			var col := Ui.vbox(rc, 6)
			Ui.label(col, "Recruited this run", "H3")
			var line := Ui.hbox(col, 14)
			for id in recruited:
				var it := Ui.hbox(line, 6)
				it.add_child(Ui.token(id, 26))
				Ui.label(it, GameData.warrior(id)["name"], "Small", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not earned.is_empty():
			var col := Ui.expand(Ui.vbox(rc, 6))
			var h := Ui.hbox(col, 10)
			Ui.label(h, "Achievements this run", "H3", false)
			Ui.button(h, "See all", main.open_achievements, "SmallButton")
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 6)
			col.add_child(flow)
			for a in earned:
				Ui.chip(flow, a["name"], Ui.c("gold")).tooltip_text = a["desc"]

	Ui.label(rounds_col, "Round by round", "H2")
	var rounds := HFlowContainer.new()
	rounds.add_theme_constant_override("h_separation", 6 if compact else 8)
	rounds.add_theme_constant_override("v_separation", 6 if compact else 8)
	rounds_col.add_child(rounds)
	for h in r["history"]:
		var oc: String = h["outcome"]
		var tile := Ui.panel()
		var tsb := UiTheme.box(Ui.c("card"), Ui.c({"win": "win", "loss": "loss"}.get(oc, "draw")), 10, 2, 8 if compact else 10, 6 if compact else 8)
		tile.add_theme_stylebox_override("panel", tsb)
		tile.custom_minimum_size.x = 100 if compact else 104
		var opp = GameData.warriors().get(h.get("opponent"))
		var champ = GameData.champions().get(h.get("champion", ""))
		var opp_name: String = "?" if opp == null else opp["name"]
		if champ != null:
			opp_name = champ["name"]
		elif h.get("ghost") != null:
			# A ghost: the player whose build it was.
			opp_name = "%s’s %s" % [h["ghost"], opp_name]
		tile.tooltip_text = "Round %d: %s vs %s, %s in %s ticks" % [h["round"], oc, Ui.champion_who(champ["id"]) if champ != null else opp_name,
			h.get("method", "?"), JsText.js_num(h.get("ticks", 0))]
		if champ != null:
			tsb.border_width_left = 6
		rounds.add_child(tile)
		var v := Ui.vbox(tile, 2 if compact else 4)
		var top := Ui.hbox(v, 6)
		Ui.label(top, "R%d" % h["round"], "Tag", false)
		Ui.spacer(top)
		var res := Ui.label(top, oc.to_upper(), "Tag", false)
		res.add_theme_color_override("font_color", Ui.c({"win": "win", "loss": "loss"}.get(oc, "draw")))
		var opp_row := Ui.hbox(v, 6)
		if opp != null:
			opp_row.add_child(Ui.token(h["opponent"], 22))
		var opp_label := Ui.label(opp_row, opp_name, "Small", false)
		opp_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		opp_label.clip_text = true
		opp_label.custom_minimum_size.x = 60
		if not compact:
			Ui.label(v, "%s, %s t" % [h.get("method", "?"), JsText.js_num(h.get("ticks", 0))], "SmallMuted", false)
		# Watch it again (Main.watch_code): the round keeps its fight code.
		if str(h.get("code", "")) != "":
			var code: String = h["code"]
			var watch := Ui.button(v, "▶ Watch", func(): main.watch_code(code), "SmallButton")
			watch.tooltip_text = "Watch this fight again"

	Ui.label(page, "Final build", "H2")
	var build := Ui.card(page, "Card", 4)
	Ui.rich(build, Ui.gear_list(Run.to_build(r)), 14)

	if not compact:
		var grow := Control.new()
		grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.add_child(grow)
	var actions := Ui.hbox(outer, 10 if compact else 12)
	var again := Ui.button(actions, "Draft a new run  →", func(): main.start_draft(), "PrimaryButton")
	again.custom_minimum_size.x = 260
	if compact:
		again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.tooltip_text = "Enter"
	if r.get("daily") != null:
		Ui.button(actions, "Copy result", func(): main.copy_daily(r["daily"]), "GhostButton").tooltip_text = "To share: one square per round"
	Ui.button(actions, "Copy build code", main.copy_build_code, "GhostButton").tooltip_text = "Your final build, for a duel with a friend"
	Ui.button(actions, "Share card", share_card, "GhostButton").tooltip_text = "A picture of the run, with your build code on it (the code is copied too)"
	Ui.button(actions, "Home", main.clear_run, "GhostButton")
	if not compact:
		Ui.button(actions, "Settle the debate", main.open_lab, "GhostButton")


## The run as a picture (ShareCard): your warrior in their final kit, the
## record, a square per round, and the build code.
func share_card() -> void:
	var r: Dictionary = main.run
	var w := GameData.warrior(r["warriorId"])
	var won: bool = r["status"] == "won"
	var losses := 0
	for h in r["history"]:
		if h["outcome"] == "loss":
			losses += 1
	var bits: Array = []
	if r.get("daily") != null:
		bits.append("Daily %s" % r["daily"])
	if int(r.get("heroic", 0)) > 0:
		bits.append("Heroic %d" % int(r["heroic"]))
	if Run.mutator_id(r.get("mutator")) != null:
		bits.append(GameData.mutators()[r["mutator"]]["name"])
	bits.append("%d rounds" % r["history"].size())
	ShareCard.share(main, {
		"tag": " · ".join(bits),
		"headline": "Crowned Champion" if r.get("crowned", false) else ("Run complete" if won else "Run over"),
		"head_color": Ui.c("win") if won else Ui.c("loss"),
		"lines": ["%s · %d wins, %d losses" % [w["name"], int(r["wins"]), losses]],
		"squares": r["history"].map(func(h): return h["outcome"]),
		"builds": [Run.to_build(r)],
		"code": main.build_code(), "code_hint": "Duel a friend → paste:", "file": "run"})


func on_key(k: Key) -> bool:
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		main.start_draft()
		return true
	return false
