extends Screen
## End of run: your warrior in their final kit with the run's story, its
## highlights (each to watch again), what it earned, the rounds one by one,
## and what next, the lobby playing on without you included (PlayOn).
## Keys: Enter runs again as the same warrior, L watches the lobby.

## Fights played back from their codes, for the highlights: code → result.
static var _results := {}


func build() -> void:
	var r: Dictionary = main.run
	var compact: bool = main.compact
	# Desktop: one column that scrolls if it must. Phone: the run and what it
	# earned on the left, highlights and rounds on the right. The buttons are
	# pinned under both.
	var outer: VBoxContainer
	var left: VBoxContainer
	var right: VBoxContainer
	if compact:
		outer = Ui.vbox(Ui.margin(self, main.pad()), 8)
		var cols := Ui.hbox(outer, 12)
		cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left = Ui.scroll(Ui.expand(Ui.vbox(cols, 0)), 8)
		right = Ui.scroll(Ui.expand(Ui.vbox(cols, 0)), 8)
	else:
		outer = Ui.vbox(Ui.margin(self, 24), 12)
		left = Ui.scroll(outer, 14)
		left.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
		right = left

	_hero(left, r, compact)
	if compact:
		_rewards(left, r, compact)
		_highlights(right, r, compact)
	else:
		var row := Ui.hbox(left, 14)
		_highlights(Ui.expand(Ui.vbox(row, 0)), r, compact)
		_rewards(Ui.expand(Ui.vbox(row, 0)), r, compact)
	_tale(right, r)
	_rounds(right, r, compact)

	var actions := Ui.hbox(outer, 10 if compact else 12)
	var again := Ui.button(actions, "Draft a new run  →", func(): main.start_draft(), "PrimaryButton")
	again.custom_minimum_size.x = 240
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


# ── The run ────────────────────────────────────────────────────────────────

## Your warrior in their final kit, the headline, the run's story in a
## line, the record, and the lobby playing on.
func _hero(page: VBoxContainer, r: Dictionary, compact: bool) -> void:
	var won: bool = r["status"] == "won"
	var color := Ui.c("win") if won else Ui.c("loss")
	var w := GameData.warrior(r["warriorId"])
	var banner := Ui.panel()
	var sb := UiTheme.box(Ui.c("card"), Ui.c("line"), 12, 1, 12 if compact else 18, 8 if compact else 12)
	sb.border_color = color
	sb.border_width_left = 6
	banner.add_theme_stylebox_override("panel", sb)
	page.add_child(banner)
	var row := Ui.hbox(banner, 12 if compact else 20)
	# The warrior as they finished, gear and all.
	var frame := Ui.panel()
	frame.add_theme_stylebox_override("panel", UiTheme.box(Ui.c("card"), Ui.c("line"), 10, 1, 0, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = Vector2(78, 104) if compact else Vector2(150, 196)
	row.add_child(frame)
	var fig := FightStage.new()
	frame.add_child(fig)
	fig.trims = {"a": Mastery.trim(main.records, r["warriorId"])}
	fig.show_one(Run.to_build(r), "", "dusk" if not won else "noon")

	var text := Ui.expand(Ui.vbox(row, 4 if compact else 6))
	var head := Ui.hbox(text, 12)
	var title := Ui.label(head, "Crowned Champion" if r.get("crowned", false) else ("Run complete" if won else "Run over"), "H1" if compact else "Display", false)
	title.add_theme_color_override("font_color", color)
	Ui.spacer(head)
	var record := Ui.hbox(head, 14 if compact else 24)
	for part in [["Wins", r["wins"], "win"], ["Losses", r["losses"], "loss"], ["Draws", r["draws"], "draw"]]:
		var v := Ui.vbox(record, 0)
		var n := Ui.label(v, str(part[1]), "H2" if compact else "H1", false)
		n.add_theme_color_override("font_color", Ui.c(part[2]))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l := Ui.label(v, part[0].to_upper(), "Tag", false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n_rounds: int = r["history"].size()
	var hero := int(r.get("heroic", 0))
	var twist: String = (GameData.mutators()[r["mutator"]]["name"] + " · ") if Run.mutator_id(r.get("mutator")) != null else ""
	Ui.label(text, "%s%s%s%s · %d round%s" % ["Daily challenge · " if r.get("daily") != null else "", ("Heroic %d · " % hero) if hero > 0 else "",
		twist, w["name"], n_rounds, "" if n_rounds == 1 else "s"], "Muted")
	var story := Ui.label(text, story_line(r), "Small" if compact else "H3")
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A rival who became your nemesis in this run, or one you settled with.
	var nem: Dictionary = main.end_nemesis
	if nem.get("seed") == Rng.seed_string(r["seed"]):
		var nl := Ui.label(text, Main.nemesis_text(nem), "Small")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_color_override("font_color", Ui.c("gold") if nem["event"] == "settled" else Ui.c("loss"))
	if not compact:
		var gear := Ui.rich(text, Ui.gear_list(Run.to_build(r)), 13)
		gear.add_theme_color_override("default_color", Ui.c("muted"))
	# A live lobby's players fight on: watch them (Main.open_live_watch).
	if main.can_watch_live():
		var watch := Ui.hbox(text, 10)
		var b := Ui.button(watch, "▶  Watch your lobby", main.open_live_watch, "PrimaryButton" if not won else "SmallButton")
		b.tooltip_text = "The other players fight on: their fights round by round, and the table until a winner (L)"
		if not compact:
			var t := Ui.label(watch, "The other players fight on. Watch them to the end.", "SmallMuted", false)
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The rest of the lobby fights on (PlayOn): yours to watch.
	elif main.can_play_on():
		var watch := Ui.hbox(text, 10)
		var b := Ui.button(watch, "▶  Watch the lobby play on", main.open_play_on, "PrimaryButton" if not won else "SmallButton")
		b.tooltip_text = "Your five rivals fight on without you, round by round, until one is crowned or the last one standing (L)"
		if not compact:
			var t := Ui.label(watch, "Your rivals fight on without you. Who wins?" if not won else "Your rivals fight on. Who else makes the final?", "SmallMuted", false)
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## The run in one line: how it was won, or how it ended.
func story_line(r: Dictionary) -> String:
	var hist: Array = r["history"]
	if hist.is_empty():
		return "The run ended before its first fight."
	var last: Dictionary = hist.back()
	var who := opponent_of(r, last)
	if r.get("crowned", false):
		return "You beat %s in the final, in round %d, and took the crown." % [who, int(last["round"])]
	if r["status"] == "won":
		return "Ten wins, then the final: %s beat you in round %d." % [who, int(last["round"])]
	var how: String = Report.METHOD_WORDS.get(str(last.get("method", "")), "")
	return "Out of lives in round %d: %s beat you%s." % [int(last["round"]), who, (" (%s)" % how) if how != "" else ""]


## Who you met in a round, by name: a champion, a ghost, a lobby rival.
func opponent_of(r: Dictionary, h: Dictionary) -> String:
	var opp = GameData.warriors().get(h.get("opponent"))
	var wname: String = "?" if opp == null else opp["name"]
	var champ = GameData.champions().get(h.get("champion", ""))
	if champ != null:
		return champ["name"]
	if h.get("ghost") != null:
		return "%s’s %s" % [h["ghost"], wname]
	if r.get("lobby") is Dictionary and not r["lobby"]["rivals"].is_empty():
		var rival: Dictionary = Lobby.rival_for(r["lobby"], int(h["round"]))
		if rival.get("name") is String and rival.get("warriorId") == h.get("opponent"):
			return "%s’s %s" % [rival["name"], wname]
	return "the %s" % wname


# ── Highlights ─────────────────────────────────────────────────────────────

## The fight a code holds, played back (cached): its result, or {}.
static func result_of(code: String) -> Dictionary:
	if code == "":
		return {}
	if _results.has(code):
		return _results[code]
	var d := Replay.decode_fight(code)
	var out := {}
	if d["ok"]:
		var f: Dictionary = d["fight"]
		var opts := {"arena": f["arena"]}
		if f.get("custom") != null:
			opts["custom"] = f["custom"]
		if f["names"] is Dictionary:
			opts["names"] = f["names"]
		out = Combat.simulate_fight(f["a"], f["b"], f["seed"], opts)
	if _results.size() > 64:
		_results.clear()
	_results[code] = out
	return out


## The run's highlights: [{tag, title, line, code, color}], at most three:
## the best win (the crown, a champion, else the closest win), the fight
## that ended the run, and the foe who beat you most.
func highlights(r: Dictionary) -> Array:
	var hist: Array = r["history"]
	var out: Array = []
	var final_id = Run.champions_for_run(r)["final"]
	# The best win.
	var best = null
	var tag := "Best win"
	for h in hist:
		if h["outcome"] == "win" and h.get("champion") != null:
			if best == null or h["champion"] == final_id:
				best = h
	var line := ""
	if best != null:
		tag = "The crown" if best.get("champion") == final_id else "Champion beaten"
	else:
		# The closest of the last few wins: the least blood left.
		var least := 1 << 30
		for h in hist.slice(maxi(0, hist.size() - 8)):
			if h["outcome"] != "win":
				continue
			var res := result_of(str(h.get("code", "")))
			var left: int = int(res["final"]["a"]["blood"]) if not res.is_empty() else 1 << 29
			if left < least:
				least = left
				best = h
		if best != null:
			tag = "Closest win"
			if least < 1 << 29:
				line = "You won with %d blood left." % least
	if best != null:
		if line == "":
			line = _decisive(str(best.get("code", "")))
		out.append({"tag": tag, "title": "Round %d · %s" % [int(best["round"]), opponent_of(r, best)], "line": line,
			"code": str(best.get("code", "")), "color": Ui.c("win")})
	# The end: the fight that finished the run, if it was lost.
	var last = hist.back() if not hist.is_empty() else null
	if last != null and last["outcome"] != "win" and (best == null or int(best["round"]) != int(last["round"])):
		out.append({"tag": "The final" if r["status"] == "won" else "The end", "title": "Round %d · %s" % [int(last["round"]), opponent_of(r, last)],
			"line": _decisive(str(last.get("code", ""))), "code": str(last.get("code", "")), "color": Ui.c("loss")})
	# The foe who beat you most: twice or more.
	var beat := {}
	for h in hist:
		if h["outcome"] == "loss":
			var who := opponent_of(r, h)
			beat[who] = beat.get(who, []) + [h]
	var top := ""
	for who in beat:
		if beat[who].size() >= 2 and (top == "" or beat[who].size() > beat[top].size()):
			top = who
	if top != "":
		var lh: Dictionary = beat[top].back()
		var rounds: Array = beat[top].map(func(h): return str(int(h["round"])))
		out.append({"tag": "Hardest foe", "title": top, "line": "Beat you %d times (rounds %s)." % [beat[top].size(), ", ".join(rounds)],
			"code": str(lh.get("code", "")), "color": Ui.c("loss")})
	return out


func _decisive(code: String) -> String:
	var res := result_of(code)
	if res.is_empty():
		return ""
	var b := Report.breakdown(res)
	return "Decisive blow: %s" % b["decisive"] if b["decisive"] != null else b["headline"]


func _highlights(col: VBoxContainer, r: Dictionary, compact: bool) -> void:
	var hl := highlights(r)
	if hl.is_empty():
		return
	var card := Ui.card(col, "Card", 8)
	Ui.label(card, "Highlights", "H3")
	for x in hl:
		var row := Ui.hbox(card, 10)
		var bar := ColorRect.new()
		bar.color = x["color"]
		bar.custom_minimum_size = Vector2(4, 0)
		row.add_child(bar)
		var v := Ui.expand(Ui.vbox(row, 1))
		Ui.label(v, str(x["tag"]).to_upper(), "Tag", false).add_theme_color_override("font_color", x["color"])
		var t := Ui.label(v, x["title"], "Small" if compact else "H3", false)
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		if x["line"] != "":
			var l := Ui.label(v, x["line"], "SmallMuted")
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if x["code"] != "":
			var code: String = x["code"]
			var b := Ui.button(row, "▶ Watch", func(): main.watch_code(code), "SmallButton")
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.tooltip_text = "Watch this fight again"


# ── The tale ───────────────────────────────────────────────────────────────

## The run told in its warrior's tradition (RunTale).
func tale(r: Dictionary) -> Dictionary:
	return RunTale.tell(r, func(h): return opponent_of(r, h), main.player_name())


func _tale(col: VBoxContainer, r: Dictionary) -> void:
	if r.get("history", []).is_empty():
		return
	var t := tale(r)
	var card := Ui.card(col, "Card", 6)
	var head := Ui.hbox(card, 8)
	var title := Ui.label(head, t["title"], "H3", false)
	title.add_theme_font_override("font", UiTheme.HEADING_FONT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tag := Ui.label(head, "A %s" % t["voice"], "Tag", false)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body := Ui.label(card, " ".join(PackedStringArray(t["lines"])), "Muted")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := Ui.hbox(card, 8)
	Ui.button(row, "Copy the tale", func():
		DisplayServer.clipboard_set(RunTale.as_text(t))
		main.toast("The tale is copied."), "SmallButton").tooltip_text = "As text, to paste anywhere"
	Ui.button(row, "Share as a card", func(): tale_card(t), "SmallButton").tooltip_text = "A picture of the tale, with your warrior"


## The tale as a picture (ShareCard), with your warrior in their final kit.
func tale_card(t: Dictionary) -> void:
	var r: Dictionary = main.run
	ShareCard.share(main, {"tag": "A %s · %d rounds" % [t["voice"], r["history"].size()], "headline": t["title"], "head_variation": "H1",
		"prose": " ".join(PackedStringArray(t["lines"])), "builds": [Run.to_build(r)], "code": main.build_code(),
		"code_hint": "Duel a friend → paste:", "file": "tale"})


# ── Rewards ────────────────────────────────────────────────────────────────

## What the run earned, in one place: mastery XP, the contract, a Heroic
## level, a new best, recruits and achievements.
func _rewards(col: VBoxContainer, r: Dictionary, compact: bool) -> void:
	var card := Ui.card(col, "Card", 8)
	Ui.label(card, "Rewards", "H3")
	var id: String = r["warriorId"]
	var seed := Rng.seed_string(r["seed"])
	var news: Dictionary = main.record_news
	var ours: bool = news.get("seed") == seed
	# Mastery: the bar to the next level, and what this run added.
	var points := Mastery.xp(main.records, id)
	var lv := Mastery.level_for(points)
	var nxt := Mastery.next_level(points)
	var floor_xp := 0
	for l in GameData.mastery()["levels"]:
		if int(l["level"]) == lv:
			floor_xp = int(l["xp"])
	var gained := points - int(news["xp"]) if ours and news.has("xp") else 0
	var mrow := Ui.hbox(card, 8)
	var mt := Ui.label(mrow, "%s mastery %d" % [GameData.warrior(id)["name"], lv], "Small", false)
	mt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if gained > 0:
		var g := Ui.label(mrow, "+%d XP" % gained, "Small", false)
		g.add_theme_color_override("font_color", Ui.c("gold"))
	Ui.spacer(mrow)
	Ui.label(mrow, ("%d / %d XP" % [points, int(nxt["xp"])]) if not nxt.is_empty() else "%d XP · mastered" % points, "SmallMuted", false)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = 100
	bar.value = 100.0 if nxt.is_empty() else 100.0 * float(points - floor_xp) / float(maxi(1, int(nxt["xp"]) - floor_xp))
	bar.add_theme_stylebox_override("fill", UiTheme.box(Mastery.badge_color(maxi(1, lv)), Color.TRANSPARENT, 4, 0, 0, 0))
	bar.add_theme_stylebox_override("background", UiTheme.box(Ui.c("line"), Color.TRANSPARENT, 4, 0, 0, 0))
	card.add_child(bar)
	if not nxt.is_empty():
		Ui.label(card, "Level %d: %s" % [int(nxt["level"]), str(nxt["unlock"]).trim_suffix(".")], "SmallMuted").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var gold := func(text: String, tip := "") -> void:
		var l := Ui.label(card, text, "Small")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", Ui.c("gold"))
		if tip != "":
			l.tooltip_text = tip
	# A mastery level the run reached, and what it unlocks.
	if ours and news.has("mastery") and lv > int(news["mastery"]):
		var unlock: String = GameData.mastery()["levels"][lv - 1]["unlock"]
		if lv == int(GameData.mastery()["kitLevel"]) and GameData.alt_kits().has(id):
			unlock = "the %s kit. Choose it in the draft" % GameData.alt_kits()[id]["name"]
		var ch := Chronicle.chapter_at(lv)
		if not ch.is_empty():
			unlock = unlock.trim_suffix(".") + ", and the chronicle's next chapter, %s" % str(ch["title"]).to_lower()
		gold.call("Mastery %d reached: %s." % [lv, unlock.trim_suffix(".")])
	# The run's contract: met and paid, or missed.
	if ours and news.get("contract") is Dictionary:
		var c := Contracts.for_run(r)
		if not c.is_empty():
			var met: bool = news["contract"]["met"]
			if met:
				gold.call("Contract met: %s, +%d mastery XP." % [c["name"], int(c["xp"])], c["text"])
			else:
				var l := Ui.label(card, "Contract missed: %s." % c["name"], "SmallMuted")
				l.tooltip_text = c["text"]
	# A crown unlocks the next Heroic level.
	var hn: Dictionary = main.heroic_news
	if hn.get("seed") == seed:
		var hl := int(hn["level"])
		gold.call("Heroic %d unlocked: %s Choose it at the top of the draft." % [hl, GameData.heroic_levels()[hl - 1]["text"]])
	# A new best with this warrior, when there was one to beat.
	if ours and int(news["runs"]) > 0 and int(r["wins"]) > int(news["prevBest"]):
		gold.call("New best with the %s: %d wins (was %d)." % [GameData.warrior(id)["name"], int(r["wins"]), int(news["prevBest"])])
	# Recruits and achievements this run.
	var recruited: Array = GameData.warrior_ids().filter(func(x): return main.profile["recruitedIn"].get(x) == str(r["seed"]))
	if not recruited.is_empty():
		var line := Ui.hbox(card, 10)
		Ui.label(line, "Recruited", "Small", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for x in recruited:
			var it := Ui.hbox(line, 4)
			it.add_child(Ui.token(x, 22))
			Ui.label(it, GameData.warrior(x)["name"], "Small", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var earned: Array = GameData.achievements().filter(func(a): return main.profile["achievements"].get(a["id"], "") == str(r["seed"]))
	if not earned.is_empty():
		var h := Ui.hbox(card, 10)
		Ui.label(h, "Achievements", "Small", false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Ui.spacer(h)
		Ui.button(h, "See all", main.open_achievements, "SmallButton")
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		card.add_child(flow)
		for a in earned:
			Ui.chip(flow, a["name"], Ui.c("gold")).tooltip_text = a["desc"]


# ── Round by round ─────────────────────────────────────────────────────────

func _rounds(col: VBoxContainer, r: Dictionary, compact: bool) -> void:
	Ui.label(col, "Round by round", "H3" if compact else "H2")
	var rounds := HFlowContainer.new()
	rounds.add_theme_constant_override("h_separation", 6 if compact else 8)
	rounds.add_theme_constant_override("v_separation", 6 if compact else 8)
	col.add_child(rounds)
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
		tile.tooltip_text = "Round %d: %s vs %s, %s in %s ticks" % [h["round"], oc, Ui.champion_who(champ["id"]) if champ != null else opponent_of(r, h),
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
	if k == KEY_L and main.can_watch_live():
		main.open_live_watch()
		return true
	if k == KEY_L and main.can_play_on():
		main.open_play_on()
		return true
	return false
