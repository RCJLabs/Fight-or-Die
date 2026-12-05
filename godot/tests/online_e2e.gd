extends SceneTree
## End to end against a running server (npm run server): two players connect,
## each plays an online run through Main's actions, the second meets the
## first's ghosts, and every round is checked; then a daily result goes on
## the leaderboard. Not part of run_golden.gd, as it needs the server:
##
##   npm run server  (another terminal; DB_PATH=:memory: for a clean one)
##   FOD_SERVER=http://localhost:8787 godot --headless --path godot -s res://tests/online_e2e.gd

const PREFIX := "user://online_e2e_"


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var server := OS.get_environment("FOD_SERVER")
	if server == "":
		print("Set FOD_SERVER to the server's address (npm run server).")
		quit(2)
		return
	var tag := str(Time.get_unix_time_from_system()).right(5).replace(".", "")
	var err := ""
	var runs: Array = []
	for who in ["Ada%s" % tag, "Bo%s" % tag]:
		var r = await _play(server, who)
		if r is String:
			err = r
			break
		runs.append(r)
	if err == "":
		var ghosts: int = runs[1]["ghosts"]
		print("PASS     %s: %d rounds checked; %s: %d rounds checked, %d ghost(s) met" % [
			runs[0]["name"], runs[0]["checked"], runs[1]["name"], runs[1]["checked"], ghosts])
		if ghosts == 0:
			err = "the second player met no ghosts"
	if err == "":
		err = await _daily(server, "Cy%s" % tag)
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("online_e2e_"):
			DirAccess.remove_absolute("user://" + f)
	if err != "":
		print("FAIL     " + err)
	quit(0 if err == "" else 1)


func _new_main(who: String) -> Main:
	var main: Main = load("res://ui/main.tscn").instantiate()
	for k in ["save", "draft", "profile", "tips", "records", "online", "daily"]:
		main.set("%s_path" % k, "%s%s_%s.json" % [PREFIX, who, k])
	main.tips_on = false
	root.add_child(main)
	return main


## Waits for cond, a frame at a time, up to sec seconds.
func _until(cond: Callable, sec := 15.0) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


## A player connects and plays an online run to its end. Returns
## {name, checked, ghosts} or what went wrong.
func _play(server: String, who: String) -> Variant:
	var main := _new_main(who)
	var e: String = await main.connect_online(server, who, true)
	if e != "":
		return "%s couldn't connect: %s" % [who, e]
	main.start_draft()
	if not await _until(func(): return main.draft != null):
		return "%s's online draft never came" % who
	if main.draft.get("online") == null:
		return "%s's draft is offline" % who
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	var rounds := 0
	while main.run["status"] == "shopping" and rounds < 40:
		rounds += 1
		# Shop a little: buy what's affordable from the left.
		for i in Run.RULES["shopSize"]:
			var p = Run.preview_buy(main.run, i)
			if p != null and p["cost"] <= main.run["gold"] and p["action"] in ["equip", "upgrade"]:
				main.buy(i)
		main.start_fight()
		if not await _until(func(): return main.screen_name == "fight"):
			return "%s's round %d fight never started (ghost: %s)" % [who, int(main.run["round"]), main.run["online"]]
		main.screen.on_key(KEY_SPACE)
		main.screen.finish()
		main.after_fight()
		if main.run["online"].get("off", false):
			return "%s's run went offline: %s" % [who, main.run["online"].get("why", "")]
	if not await _until(func(): return int(main.run["online"].get("checked", 0)) == main.run["history"].size() or main.run["online"].get("off", false)):
		return "%s's last check never came back" % who
	if main.run["online"].get("off", false):
		return "%s's run failed its check: %s" % [who, main.run["online"].get("why", "")]
	var out := {"name": who, "checked": int(main.run["online"]["checked"]), "ghosts": main.run["ghosts"].size()}
	main.queue_free()
	return out


## A player plays today's daily to the end and finds themselves on the board.
func _daily(server: String, who: String) -> String:
	var main := _new_main(who)
	var e: String = await main.connect_online(server, who, true)
	if e != "":
		return e
	main.start_daily()
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	var guard := 0
	while main.run["status"] == "shopping" and guard < 40:
		guard += 1
		main.start_fight()
		main.screen.on_key(KEY_SPACE)
		main.screen.finish()
		main.after_fight()
	var date := Daily.today()
	if not await _until(func(): return main.daily.get("ranks", {}).has(date)):
		return "the daily result was never ranked"
	var b: Dictionary = await main.daily_board(date)
	if not b["ok"] or not b["data"]["entries"].any(func(x): return x["name"] == who):
		return "%s isn't on the leaderboard: %s" % [who, b]
	print("PASS     daily: %s ranked #%d of %d" % [who, int(main.daily["ranks"][date]["rank"]), int(main.daily["ranks"][date]["players"])])
	main.queue_free()
	return ""
