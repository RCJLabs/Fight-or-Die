class_name Chronicle
extends RefCounted
## Warrior chronicles (src/data/chronicles.js): a history page for each
## warrior, opened from the Warriors screen. The first chapter is open to
## everyone; the others open with the warrior's mastery (Mastery), at the
## levels in CHRONICLE_RULES.chapters. The VS card before a fight gives one
## of the opponent's facts (fact). Below the chapters, open to all, the
## warriors they met in battle (Rivalry). UI only: nothing here touches a run.


## The chapters: [{id, title, level}], in order.
static func chapters() -> Array:
	return GameData.chronicle_rules().get("chapters", [])


## How many of the warrior's chapters you can read.
static func open_count(records: Dictionary, warrior_id: String) -> int:
	var l := Mastery.level(records, warrior_id)
	return chapters().filter(func(c): return l >= int(c["level"])).size()


## The chapter that opens at a mastery level, or {}.
static func chapter_at(level: int) -> Dictionary:
	for c in chapters():
		if int(c["level"]) == level and level > 0:
			return c
	return {}


## One of the warrior's facts, picked by key (a fight's seed, so a fight
## always shows the same one), or "".
static func fact(warrior_id: String, key: String) -> String:
	var facts: Array = GameData.chronicle(warrior_id).get("facts", [])
	if facts.is_empty():
		return ""
	return facts[absi(key.hash()) % facts.size()]


## The warrior's champion (CHAMPIONS), or {}.
static func champion_of(warrior_id: String) -> Dictionary:
	for id in GameData.champion_ids():
		var c: Dictionary = GameData.champions()[id]
		if c["warriorId"] == warrior_id:
			return c
	return {}


## "Chronicle · 2/4": on the button that opens it.
static func button_text(records: Dictionary, warrior_id: String, short := false) -> String:
	return "%s · %d/%d" % ["Chronicle" if short else "Read the chronicle", open_count(records, warrior_id), chapters().size()]


## The chronicle, in a dialog on Main: the chapters you've opened in full,
## the others by name, with the mastery that opens them.
static func show(main: Main, warrior_id: String) -> AcceptDialog:
	var w := GameData.warrior(warrior_id)
	var c := GameData.chronicle(warrior_id)
	var d := AcceptDialog.new()
	d.title = "Chronicle: %s" % w["name"]
	d.ok_button_text = "Close"
	# Wide, so it reads in long lines: on a phone the height is what's short.
	var room: float = main.get_viewport_rect().size.x - 60.0
	var width := int(minf(720.0, room))
	d.min_size = Vector2i(width, 0)
	var v := Ui.dialog_body(d, 6)
	var text_w := width - 48
	var era := Ui.label(v, str(w["era"]).to_upper(), "Tag", false)
	era.add_theme_color_override("font_color", Ui.c("muted"))
	var level := Mastery.level(main.records, warrior_id)
	var points := Mastery.xp(main.records, warrior_id)
	var i := 0
	for ch in chapters():
		i += 1
		var open := level >= int(ch["level"])
		if i > 1:
			v.add_child(HSeparator.new())
		var head := Ui.label(v, "%d · %s" % [i, ch["title"]], "H3", false)
		if not open:
			head.add_theme_color_override("font_color", Ui.c("muted"))
			var need := 0
			for m in GameData.mastery()["levels"]:
				if int(m["level"]) == int(ch["level"]):
					need = int(m["xp"]) - points
			var how := "Opens at mastery %d with the %s: %d XP to go. Each fight won is 1 XP, each crown %d." % [
				int(ch["level"]), w["name"], maxi(need, 0), int(GameData.mastery()["crownXp"])]
			if not Unlocks.is_unlocked(main.profile, warrior_id):
				how = "Opens at mastery %d with the %s, once you've recruited them." % [int(ch["level"]), w["name"]]
			_para(v, how, text_w, "SmallMuted")
			continue
		match str(ch["id"]):
			"champion":
				var champ := champion_of(warrior_id)
				if champ.is_empty():
					_para(v, "No champion fights for them yet.", text_w, "SmallMuted")
				else:
					var name := Ui.label(v, champ["name"], "", false)
					name.add_theme_color_override("font_color", Ui.c("gold"))
					_para(v, champ["note"], text_w)
					_para(v, "You may meet them as a champion in your runs.", text_w, "SmallMuted")
			"myth":
				_para(v, c.get("myth", ""), text_w)
				Ui.label(v, "In the game", "Tag", false).add_theme_color_override("font_color", Ui.c("muted"))
				_para(v, c.get("game", ""), text_w)
			_:
				_para(v, c.get(str(ch["id"]), ""), text_w)
	# Met in battle (Rivalry): open to all, so you can go looking for them.
	var rivals := Rivalry.of_warrior(warrior_id)
	if not rivals.is_empty():
		v.add_child(HSeparator.new())
		Ui.label(v, "Met in battle", "Tag", false).add_theme_color_override("font_color", Ui.c("gold"))
		for rv in rivals:
			var head := Ui.label(v, "vs %s · %s · %s" % [GameData.warrior(rv["rival"])["name"], rv["battle"], "won" if rv["won"] else "lost"], "", false)
			head.add_theme_color_override("font_color", Ui.c("win") if rv["won"] else Ui.c("loss"))
			_para(v, rv["text"], text_w, "Small")
		_para(v, "Win one of these fights for an achievement: History repeats as the side that won that day, Rewrite history as the side that lost.", text_w, "SmallMuted")
	var facts: Array = c.get("facts", [])
	if not facts.is_empty():
		v.add_child(HSeparator.new())
		Ui.label(v, "Did you know?", "Tag", false).add_theme_color_override("font_color", Ui.c("gold"))
		for f in facts:
			_para(v, "· " + f, text_w, "Small")
	var close := func():
		if is_instance_valid(d):
			d.queue_free()
	d.confirmed.connect(close)
	d.canceled.connect(close)
	main.add_child(d)
	d.popup_centered()
	return d


## A paragraph that wraps at the dialog's width.
static func _para(parent: Node, text: String, width: int, variation := "") -> Label:
	var l := Ui.label(parent, text, variation, true)
	l.custom_minimum_size.x = width
	return l
