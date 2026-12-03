class_name UiSmoke
extends RefCounted
## Headless smoke test of the UI: builds every screen and plays a whole run
## through Main's actions (the ones the buttons call), then runs the Lab in
## both modes. Checks that screens build, the run reaches its end, and saves
## round-trip. On Godot 4.5+ it also counts engine and script errors raised
## meanwhile, since Godot only prints those and carries on.
##
## Uses its own save file, never the player's.

const SAVE := "user://ui_smoke_test.json"
const DRAFT := "user://ui_smoke_draft.json"
const LOGGER_SOURCE := """extends Logger
var errors: Array = []
func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array) -> void:
	errors.append("%s:%d %s %s" % [file, line, code, rationale])
func _log_message(message: String, error: bool) -> void:
	if error and message.begins_with("SCRIPT ERROR"):
		errors.append(message.strip_edges())
"""


## Returns "" on success, else the first problem. `summary` gets a short report.
static func run(tree: SceneTree, summary: Array) -> String:
	var logger = _make_logger()
	var err := _run(tree, summary)
	if logger != null:
		OS.remove_logger(logger)
		if err == "" and not logger.errors.is_empty():
			err = "%d error(s) logged, first: %s" % [logger.errors.size(), logger.errors[0]]
	elif err == "":
		summary.append("error capture needs Godot 4.5+")
	for f in [SAVE, DRAFT]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	return err


static func _make_logger():
	if not ClassDB.class_exists("Logger"):
		return null
	var script := GDScript.new()
	script.source_code = LOGGER_SOURCE
	if script.reload() != OK:
		return null
	var logger = script.new()
	OS.add_logger(logger)
	return logger


static func _expect(cond: bool, what: String) -> String:
	return "" if cond else what


static func _run(tree: SceneTree, summary: Array) -> String:
	for f in [SAVE, DRAFT]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var main: Main = load("res://ui/main.tscn").instantiate()
	main.save_path = SAVE
	main.draft_path = DRAFT
	tree.root.add_child(main)
	var err := ""
	err = _expect(main.screen_name == "title" and main.screen.get_child_count() > 0, "title screen did not build")
	if err != "":
		return _done(main, err)

	# The draft: rivals ahead pick, you pick, the rest pick, the run starts.
	main.start_draft("ui-smoke:1")
	err = _expect(main.screen_name == "draft" and main.draft != null and Lobby.on_the_clock(main.draft) == Lobby.PLAYER,
		"draft did not open on the player's pick")
	if err != "":
		return _done(main, err)
	main.draft_seen = int(main.draft["turn"])
	main.refresh()
	main.draft_pick(Lobby.available(main.draft)[0])
	err = _expect(Lobby.is_done(main.draft) and FileAccess.file_exists(DRAFT), "draft did not finish and save")
	if err != "":
		return _done(main, err)
	main.start_drafted_run()
	err = _expect(main.screen_name == "shop" and main.run != null and main.run.has("lobby") and main.draft == null
		and not FileAccess.file_exists(DRAFT), "drafted run did not open the shop")
	if err != "":
		return _done(main, err)
	main.home()
	err = _expect(main.screen_name == "title", "menu did not return to title")
	if err != "":
		return _done(main, err)
	main.continue_run()

	var rounds := 0
	var buys := 0
	var events := 0
	while main.run["status"] == "shopping" and rounds < 40:
		# Shop like a cautious player: take the event's offer, buy what's
		# affordable, try one reroll and a tactic.
		var ev = main.run.get("event")
		if ev is Dictionary and not ev.get("taken", false) and ev["cost"] <= main.run["gold"]:
			var gold_before := int(main.run["gold"])
			main.take_event()
			err = _expect(main.run["event"].get("taken", false) and int(main.run["gold"]) <= gold_before, "taking the %s offer failed" % ev["id"])
			if err != "":
				return _done(main, err)
			events += 1
		for i in main.run["shop"].size():
			var p = Run.preview_buy(main.run, i)
			if p != null and p["cost"] <= main.run["gold"] and p["action"] != "perks-full":
				main.buy(i)
				buys += 1
		if rounds == 1:
			main.reroll()
			main.set_tactic("tempo", "patient")
			main.sell_slot("dagger")
		# Buy the next market tier when it's cheap; freeze once.
		var price = Run.market_price(main.run)
		if price != null and price <= 3 and price <= main.run["gold"]:
			var tier := int(main.run["market"])
			main.upgrade_market()
			err = _expect(int(main.run["market"]) == tier + 1, "buying market tier %d failed" % (tier + 1))
			if err != "":
				return _done(main, err)
		if rounds == 2:
			var left: Array = main.run["shop"].filter(func(id): return id != null)
			main.toggle_freeze()
			main.start_fight()
			main.screen.finish()
			main.after_fight()
			rounds += 1
			if main.run["status"] != "shopping":
				break
			err = _expect(main.run["shop"].slice(0, left.size()) == left and not main.run["frozen"], "a frozen shop did not keep its offers")
			if err != "":
				return _done(main, err)
		main.start_fight()
		err = _expect(main.screen_name == "fight", "fight screen did not open")
		if err != "":
			return _done(main, err)
		main.screen.finish()
		err = _expect(main.fight["revealed"], "finishing playback did not reveal the result")
		if err != "":
			return _done(main, err)
		main.after_fight()
		rounds += 1
	err = _expect(main.screen_name == "end", "run did not reach the end screen after %d rounds" % rounds)
	if err != "":
		return _done(main, err)

	# The saved run reads back as the same object.
	var loaded = main.load_run()
	err = GoldenCompare.compare(main.run, loaded, "saved run")
	if err != "":
		return _done(main, err)
	var status: String = main.run["status"]
	var record := "%d-%d-%d" % [main.run["wins"], main.run["losses"], main.run["draws"]]
	main.clear_run()
	err = _expect(main.screen_name == "title" and main.run == null and not FileAccess.file_exists(SAVE), "clearing the run failed")
	if err != "":
		return _done(main, err)

	# The clock: a draft and run left alone play on without you.
	main.start_draft("ui-smoke:2")
	RunClock.skew = 6 * 3600.0
	var away := main.catch_up()
	RunClock.skew = 0.0
	err = _expect(main.draft == null and main.run != null and main.run["status"] != "shopping" and away.size() >= 5,
		"a run left alone did not play to its end: %s" % "; ".join(away))
	if err != "":
		return _done(main, err)
	var away_rounds := int(main.run["round"])
	main.clear_run()
	# The shop's time running out while you're there starts the fight.
	main.new_run("viking", "ui-smoke:3")
	main.run["deadline"] = RunClock.deadline_in(-1)
	main.tick_clock()
	err = _expect(main.screen_name == "fight" and int(main.run["round"]) == 2 and RunClock.left(main.run) > 60,
		"the shop's time running out did not start the fight")
	if err != "":
		return _done(main, err)
	main.clear_run()

	# Lab, both modes, finished synchronously.
	main.lab["n"] = 100
	for mode in ["iconic", "drafted"]:
		main.open_lab()
		main.lab["mode"] = mode
		main.lab["result"] = null
		main.screen.rebuild()
		main.screen._start()
		err = _expect(main.screen.is_running(), "lab (%s) did not start" % mode)
		if err != "":
			return _done(main, err)
		main.screen.finish_job()
		var res = main.lab["result"]
		err = _expect(res != null and res["n"] == 100 and res["mode"] == mode, "lab (%s) produced no result" % mode)
		if err != "":
			return _done(main, err)
	summary.append("run %s in %d rounds (%s, %d buys, %d events taken), a run left alone played %d rounds, lab iconic + drafted" % [
		status, rounds, record, buys, events, away_rounds])
	return _done(main, "")


static func _done(main: Main, err: String) -> String:
	main.get_parent().remove_child(main)
	main.free()
	return err
