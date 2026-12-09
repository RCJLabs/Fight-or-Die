class_name LayoutCheck
extends RefCounted
## Lays every screen out at a few window sizes, phones included, and fails
## when something is cut off: a control that runs past the window's edge
## (not inside a ScrollContainer or a clipping parent, which mean to hide
## what overflows). Screens in NO_SCROLL must also fit without scrolling.
##
## Phone sizes go through Main.fake_phone, as "--phone=WxH" does: 1150x470
## lays out at about 920 x 376 units, a short wide phone in landscape.

const SIZES := {
	"short phone": Vector2i(1150, 470),
	"16:9 phone": Vector2i(1200, 675),
	"desktop": Vector2i.ZERO,
}
## Screens (and states) that should fit without scrolling.
const NO_SCROLL := ["draft pick", "draft done", "draft of eleven"]
const P := "user://layout_check_"
const PATHS := ["save_path", "draft_path", "profile_path", "tips_path", "records_path", "online_path", "settings_path", "scenario_path", "plans_path", "stand_path"]


## Returns "" if every screen fits at every size, else the problems found
## (up to a few). `summary` gets a short report.
static func run(tree: SceneTree, summary: Array) -> String:
	var problems: Array = []
	var shots := 0
	for size_name in SIZES:
		var r: Array = await _run_size(tree, size_name, SIZES[size_name])
		shots += int(r[0])
		problems.append_array(r[1])
	for k in PATHS:
		var f: String = P + k + ".json"
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	summary.append("%d screens at %d sizes" % [shots / SIZES.size(), SIZES.size()])
	if shots < 10 * SIZES.size():
		return "only %d screens laid out: the game didn't build" % shots
	if problems.is_empty():
		return ""
	return "%d layout problem(s): %s" % [problems.size(), "; ".join(PackedStringArray(problems.slice(0, 6)))]


## A day of Pick the winner as the server sends it (server/picks.js), offline.
static func fake_picks() -> Dictionary:
	var ids := ["viking", "samurai", "knight", "aztec", "zulu", "roman", "mongol", "celt", "spartan", "ming"]
	var names := ["Ragnhild", "Takeshi", null, "Itzel", "Bongani", "Marcus", "Temujin", null, "Leonidas", "Wei"]
	var matchups: Array = []
	for i in 5:
		var side := func(k: int) -> Dictionary:
			var b: Dictionary = Bot.draft_bot(ids[k], 6 + k % 3, "layout:picks:%d" % k, "smart")["build"]
			return {"name": names[k], "warriorId": ids[k], "round": 6 + k % 3, "ghost": names[k] != null,
				"code": Replay.encode_build({"build": b, "round": 6 + k % 3})}
		matchups.append({"a": side.call(i * 2), "b": side.call(i * 2 + 1), "arena": "open-field"})
	return {"date": Daily.today(), "view": {"date": Daily.today(), "count": 5, "hows": ["killed", "bled out", "decision"], "matchups": matchups, "you": null},
		"calls": [null, null, null, null, null], "error": "", "busy": false}


static func fake_picks_result(p: Dictionary) -> Dictionary:
	var results: Array = []
	var calls: Array = []
	var verdicts: Array = []
	for i in 5:
		results.append({"outcome": ["win", "loss", "win", "draw", "loss"][i], "method": ["killed", "bled out", "decision", "decision", "killed"][i],
			"ticks": 200, "code": ""})
		calls.append({"w": "a" if i % 2 == 0 else "b", "how": "killed" if i == 0 else ""})
		verdicts.append({"right": i != 3, "how": i == 0})
	var top: Array = []
	for i in 12:
		top.append({"rank": i + 1, "name": "Caller %d" % (i + 1), "right": 5 - i / 3, "hows": 1 if i < 2 else 0, "you": i == 4})
	return {"calls": calls, "right": 4, "hows": 1, "verdicts": verdicts, "results": results, "streak": 3,
		"board": {"date": p["date"], "players": 31, "top": top.slice(0, 10), "you": top[4]}}


static func fake_picks_alltime() -> Dictionary:
	var top: Array = []
	for i in 10:
		top.append({"rank": i + 1, "name": "Caller %d" % (i + 1), "right": 140 - i * 9, "hows": 30 - i, "days": 40 - i, "you": false})
	return {"players": 212, "top": top, "you": {"rank": 37, "name": "You", "right": 21, "hows": 3, "days": 6, "you": true}}


static func _run_size(tree: SceneTree, size_name: String, px: Vector2i) -> Array:
	for k in PATHS:
		var f: String = P + k + ".json"
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var win := tree.root
	if px == Vector2i.ZERO:
		win.size = Vector2i(1280, 720)
		win.content_scale_factor = 1.0
	var main: Main = load("res://ui/main.tscn").instantiate()
	for k in PATHS:
		main.set(k, P + k + ".json")
	main.tips_on = false
	main.fake_phone = px
	tree.root.add_child(main)
	var problems: Array = []
	var n := [0]  # (a lambda can't assign to an outer local)
	var look := func(what: String) -> void:
		for i in 4:
			await tree.process_frame
		n[0] += 1
		problems.append_array(_check(main, "%s, %s" % [size_name, what], NO_SCROLL.has(what)))

	await look.call("title")
	main.open_warriors()
	await look.call("warriors")
	main.open_armory()
	await look.call("armory")
	main.open_achievements()
	await look.call("stats")
	main.open_scenarios()
	await look.call("battles")
	# The Last stand: going (spoils offered), then over.
	main.stand = LastStand.create_stand("2027-04-03", "maori")
	while main.stand["status"] == "ready" and main.stand["history"].size() < 3:
		LastStand.fight(main.stand)
		if main.stand["status"] == "spoils" and main.stand["history"].size() >= 2:
			break
	main.show_screen("stand")
	await look.call("last stand")
	while main.stand["status"] != "over":
		if main.stand["status"] == "spoils":
			LastStand.leave(main.stand)
		else:
			LastStand.fight(main.stand)
	main.refresh()
	await look.call("last stand over")
	main.open_lab()
	await look.call("lab")
	if main.compact:
		# The warrior picker scrolls to its last warrior (34 don't fit a phone).
		var picker := Ui.warrior_picker(main.screen, "Side A", "viking", func(_id): pass)
		for i in 4:
			await tree.process_frame
		var lists := picker.find_children("*", "ScrollContainer", true, false)
		if lists.is_empty():
			problems.append("%s, warrior picker: no scroll" % size_name)
		else:
			var list: ScrollContainer = lists[0]
			list.scroll_vertical = 100000
			for i in 4:
				await tree.process_frame
			var grid: Control = list.get_child(0)
			var last: Control = grid.get_child(grid.get_child_count() - 1)
			if last.get_global_rect().end.y > list.get_global_rect().end.y + 1.0:
				problems.append("%s, warrior picker: the last warrior can't be reached (%d past)" % [size_name, int(last.get_global_rect().end.y - list.get_global_rect().end.y)])
		picker.queue_free()
	# Pick the winner, from a made-up day: calls half made, then the results.
	main.picks = fake_picks()
	main.call_pick(0, "a", "killed")
	main.call_pick(1, "b")
	main.show_screen("picks")
	await look.call("picks")
	main.picks["view"]["you"] = fake_picks_result(main.picks)
	main.refresh()
	await look.call("picks called")
	main.picks["board"] = "all"
	main.picks["alltime"] = fake_picks_alltime()
	main.refresh()
	await look.call("picks all time")
	# A nemesis brings their warrior: eleven to draft (Lobby.create_draft).
	var field: Array = Lobby.create_draft("layout:11")["offered"]
	var extra: String = GameData.warrior_ids().filter(func(w): return not field.has(w))[0]
	main.stats["nemesis"] = {"name": "Ulla", "style": "hoarder", "warriorId": extra, "beats": 2, "since": "layout"}
	main.start_draft("layout:11")
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.draft_seen = int(main.draft["turn"])
	main.refresh()
	if main.draft["offered"].size() != 11:
		problems.append("%s: the nemesis draft offers %d, not 11" % [size_name, main.draft["offered"].size()])
	await look.call("draft of eleven")
	main.stats.erase("nemesis")
	main.start_draft("layout:1")
	main.draft_seen = int(main.draft["turn"])
	main.refresh()
	await look.call("draft pick")
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.draft_seen = int(main.draft["turn"])
	main.refresh()
	await look.call("draft done")
	main.start_drafted_run()
	# A purchase, so the shop shows its Undo too.
	for i in main.run["shop"].size():
		var p = Run.preview_buy(main.run, i)
		if p != null and p["cost"] <= main.run["gold"]:
			main.buy(i)
			break
	await look.call("shop")
	if px != Vector2i.ZERO:
		problems.append_array(await _check_hold(tree, main, size_name))
	if main.compact:
		for pane in ["loadout", "tactics", "scout"]:
			main.shop_pane = pane
			main.refresh()
			await look.call("shop " + pane)
		main.shop_pane = "market"
	main.start_fight()
	main.screen._end_vs()
	for i in 4:
		main.screen._on_tick()
	main.screen.toggle_pause()
	await look.call("fight")
	main.screen.finish()
	await look.call("fight over")
	# On to the run's end: buy nothing, fight until it's over.
	var guard := 0
	var asked := false
	while main.run["status"] == "shopping" and guard < 40:
		main.start_fight()
		main.screen.finish()
		# The first loss: What would have won, answered and laid out.
		if not asked and main.fight["outcome"] != "win":
			asked = true
			problems.append_array(await _check_what_if(tree, main, size_name))
			await look.call("fight over, what if")
		main.after_fight()
		guard += 1
	if not asked:
		problems.append("%s: what if: the run had no loss to ask about" % size_name)
	if main.screen_name == "fight":
		main.after_fight()
	await look.call("end")
	main.get_parent().remove_child(main)
	main.free()
	return [n[0], problems]


## "What would have won?" after a loss: the button, the rematches, and an
## answer that keeps to its own rules and plays the same way twice.
static func _check_what_if(tree: SceneTree, main: Main, size_name: String) -> Array:
	var btn = main.screen.pulse_targets.get("tip:whatif")
	if not (btn is Button) or not btn.is_visible_in_tree():
		return ["%s: what if: no button after a loss" % size_name]
	var f: Dictionary = main.fight
	btn.pressed.emit()
	var frames := 0
	while not f.has("whatif_result") and frames < 5000:
		await tree.process_frame
		frames += 1
	if not f.has("whatif_result"):
		return ["%s: what if: no answer after %d frames" % [size_name, frames]]
	var r: Dictionary = f["whatif_result"]
	var out: Array = []
	if int(r["base"]["n"]) != WhatIf.FIGHTS or int(r["tried"]) < 8:
		out.append("%s: what if: %d rematches of %d versions" % [size_name, int(r["base"]["n"]), int(r["tried"])])
	for b in r["better"]:
		if int(b["wins"]) - int(r["base"]["wins"]) < WhatIf.MIN_GAIN:
			out.append("%s: what if: %s isn't clearly better" % [size_name, b["label"]])
	var said := [false]
	var walk := func(n: Node, self_ref: Callable) -> void:
		if n is RichTextLabel and "rematches" in n.get_parsed_text():
			said[0] = true
		for c in n.get_children():
			self_ref.call(c, self_ref)
	walk.call(main.screen, walk)
	if not said[0]:
		out.append("%s: what if: the answer isn't on the screen" % size_name)
	if size_name == SIZES.keys()[0]:
		var w: Dictionary = f["whatif"]
		var again: Dictionary = await WhatIf.play(main, w["build"], f["opponent"], w["rules"], w["seed"],
			{"market": w["market"], "mutator": w["mutator"]}, Callable())
		if JSON.stringify(again) != JSON.stringify(r):
			out.append("what if: asked twice, two answers")
	return out


## A finger held on a market offer shows its tooltip (HoldTip), inside the
## window, and lifting it doesn't buy the offer.
static func _check_hold(tree: SceneTree, main: Main, size_name: String) -> Array:
	var tiles: Array = []
	_find_tips(main.screen, tiles)
	if tiles.is_empty():
		return ["%s: hold: no market offer with a tooltip" % size_name]
	var tile: Control = tiles[0]
	var gold := int(main.run["gold"])
	var shop: Array = main.run["shop"].duplicate()
	var at := tile.get_global_rect().get_center()
	# Event positions are window pixels; the layout is scaled.
	var px_at: Vector2 = main.get_viewport().get_canvas_transform() * at
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = px_at
	main.hold_tip.feed(down)
	await tree.create_timer(HoldTip.HOLD_SEC + 0.15).timeout
	await tree.process_frame
	var out: Array = []
	if not main.hold_tip.is_showing():
		out.append("%s: hold: holding an offer showed no tooltip" % size_name)
	else:
		out.append_array(_check(main, size_name + ", hold tip", false).filter(func(x): return false))
		var r: Rect2 = main.hold_tip.get_child(0).get_global_rect()
		if not main.get_viewport().get_visible_rect().grow(1.5).encloses(r):
			out.append("%s: hold: the tooltip runs off the window (%s)" % [size_name, _rect(r)])
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = px_at
	if not main.hold_tip.feed(up):
		out.append("%s: hold: lifting the finger wasn't swallowed" % size_name)
	var mup := InputEventMouseButton.new()
	mup.button_index = MOUSE_BUTTON_LEFT
	mup.pressed = false
	mup.position = px_at
	if not main.hold_tip.feed(mup):
		out.append("%s: hold: the emulated mouse lift wasn't swallowed" % size_name)
	if int(main.run["gold"]) != gold or main.run["shop"] != shop:
		out.append("%s: hold: holding an offer bought it" % size_name)
	return out


## Market offer cards (ClickCards with a tooltip) under n.
static func _find_tips(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is ClickCard and c.is_visible_in_tree() and c.tooltip_text.length() > 20:
			out.append(c)
		_find_tips(c, out)


## What's cut off on the screen as laid out now.
static func _check(main: Main, where: String, no_scroll: bool) -> Array:
	var out: Array = []
	var view := main.get_viewport().get_visible_rect()
	for root in [main.screen, main.get("_bar")]:
		if root is Control:
			_walk(root, view, where, no_scroll, out)
	return out


static func _walk(c: Control, view: Rect2, where: String, no_scroll: bool, out: Array) -> void:
	if not c.is_visible_in_tree():
		return
	var r := c.get_global_rect()
	if r.size.x > 0.5 and r.size.y > 0.5 and not view.grow(1.5).encloses(r):
		var deep := _deepest_off(c, view)
		var over := maxf(r.end.y - view.end.y, r.end.x - view.end.x)
		out.append("%s: %s runs %.0f past the window; deepest: %s %s%s" % [where, _name(c), over, _name(deep), _rect(deep.get_global_rect()), _tall(deep)])
		return
	if c is ScrollContainer:
		var inner := c.get_child(0) as Control if c.get_child_count() > 0 else null
		if no_scroll and inner != null and (inner.get_combined_minimum_size().y > c.size.y + 1.5):
			out.append("%s: %s needs scrolling (%.0f of %.0f tall)" % [where, _name(c), inner.get_combined_minimum_size().y, c.size.y])
		# What's inside may scroll; the container itself is what must fit.
		return
	if c.clip_contents:
		return
	for ch in c.get_children():
		if ch is Control and not (ch is Window):
			_walk(ch, view, where, no_scroll, out)


## The innermost visible control under c that runs off the window.
static func _deepest_off(c: Control, view: Rect2) -> Control:
	if c is ScrollContainer or c.clip_contents:
		return c
	for ch in c.get_children():
		if ch is Control and ch.is_visible_in_tree():
			var r: Rect2 = ch.get_global_rect()
			if r.size.x > 0.5 and r.size.y > 0.5 and not view.grow(1.5).encloses(r):
				return _deepest_off(ch, view)
	return c


## What makes a container as tall as it is: its children's minimum heights
## (down through single children), for the report.
static func _tall(c: Control) -> String:
	var n := c
	while n.get_child_count() == 1 and n.get_child(0) is Control:
		n = n.get_child(0)
	if n.get_child_count() < 2:
		return ""
	var parts: Array = []
	for ch in n.get_children():
		if ch is Control and ch.visible:
			parts.append("%s %.0f" % [_name(ch).get_file() if false else str(ch.name).left(20) + (' "%s"' % str(ch.text).left(16) if (ch is Label or ch is Button) else ""), ch.get_combined_minimum_size().y])
	return " [min heights: %s]" % ", ".join(PackedStringArray(parts))


static func _name(c: Control) -> String:
	var bits: Array = []
	var n: Node = c
	for i in 4:
		if n == null or n is Main:
			break
		var label := str(n.name)
		if n is Label or n is Button:
			label += ' "%s"' % str(n.text).left(24)
		bits.push_front(label)
		n = n.get_parent()
	return "/".join(PackedStringArray(bits))


static func _rect(r: Rect2) -> String:
	return "%.0f,%.0f %.0fx%.0f" % [r.position.x, r.position.y, r.size.x, r.size.y]
