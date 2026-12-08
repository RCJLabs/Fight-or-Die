extends SceneTree
## Live lobby end to end against a running server (npm run server): three
## players join one lobby by its code, draft, and play rounds on one clock.
## Players paired in a round must see the same fight, one as side b, with
## opposite results, and every round must pass the server's check. Not part
## of run_golden.gd, as it needs the server:
##
##   npm run server  (another terminal; DB_PATH=:memory: for a clean one)
##   FOD_SERVER=http://localhost:8787 godot --headless --path godot -s res://tests/live_e2e.gd

const PREFIX := "user://live_e2e_"
const ROUNDS := 6


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var server := OS.get_environment("FOD_SERVER")
	if server == "":
		print("Set FOD_SERVER to the server's address (npm run server).")
		quit(2)
		return
	var err: String = await _play(server)
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("live_e2e_"):
			DirAccess.remove_absolute("user://" + f)
	print("PASS     live lobby" if err == "" else "FAIL     " + err)
	quit(0 if err == "" else 1)


func _new_main(who: String) -> Main:
	var main: Main = load("res://ui/main.tscn").instantiate()
	for k in ["save", "draft", "profile", "tips", "records", "online", "daily", "settings", "scenario"]:
		main.set("%s_path" % k, "%s%s_%s.json" % [PREFIX, who, k])
	main.tips_on = false
	root.add_child(main)
	return main


func _until(cond: Callable, sec := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func _play(server: String) -> String:
	var tag := str(Time.get_unix_time_from_system()).right(5).replace(".", "")
	var names := ["Ada%s" % tag, "Bo%s" % tag, "Cy%s" % tag]
	var mains: Array = []
	for n in names:
		var m := _new_main(n)
		var e: String = await m.connect_online(server, n, true)
		if e != "":
			return "%s couldn't connect: %s" % [n, e]
		mains.append(m)
	var host: Main = mains[0]
	var e: String = await host.live_create(false)
	if e != "":
		return "no lobby: %s" % e
	var code := host.live_code
	if await mains[1].live_join("nope") == "":
		return "a wrong code joined"
	for m in mains.slice(1):
		e = await m.live_join(code)
		if e != "":
			return "couldn't join %s: %s" % [code, e]
	# The host's view catches up on its next poll.
	await _until(func(): return int(host.live["players"]) == 3, 10.0)
	if int(host.live["players"]) != 3:
		return "the lobby has %s players, not 3" % host.live["players"]
	e = await host.live_start()
	if e != "":
		return "couldn't start: %s" % e
	print("PASS     lobby %s: 3 players joined; draft started" % code)
	# The draft: whoever's on the clock picks the first warrior free.
	var drafted := func():
		for m in mains:
			if m.draft != null and m.draft.has("live") and Lobby.on_the_clock(m.draft) == Lobby.PLAYER and m.screen_name == "draft":
				var free := Lobby.pickable(m.draft)
				if not free.is_empty() and not m.get_meta("picking", false):
					m.set_meta("picking", true)
					m.draft_pick(free[0])
					m.set_meta("picking", false)
		return mains.all(func(m): return m.run != null and m.is_live_run())
	if not await _until(drafted, 60.0):
		return "the draft never finished: %s" % [mains.map(func(m): return m.draft)]
	print("PASS     drafted: %s" % ", ".join(mains.map(func(m): return GameData.warrior(m.run["warriorId"])["name"])))
	var met := 0
	for round in range(1, ROUNDS + 1):
		var playing: Array = mains.filter(func(m): return m.run["status"] == "shopping" and m.is_live_run())
		if playing.is_empty():
			break
		for m in playing:
			for i in Run.RULES["shopSize"]:
				var p = Run.preview_buy(m.run, i)
				if p != null and p["cost"] <= m.run["gold"] and p["action"] in ["equip", "upgrade"]:
					m.buy(i)
			m.start_fight()
		if not await _until(func(): return playing.all(func(m): return m.screen_name == "fight"), 30.0):
			return "round %d's fights never started: %s" % [round, playing.map(func(m): return [m.screen_name, m.live_standings()])]
		var seen := {}
		for m in playing:
			var f: Dictionary = m.fight
			var opp: Dictionary = f["opponent"]
			seen[m.online["name"]] = {"outcome": f["outcome"], "against": opp["ghost"]["name"] if opp.has("ghost") else "",
				"side": opp.get("side", "a"), "ticks": int(f["result"]["ticks"]), "you": f["result"]["names"]["a"]}
			m.screen.on_key(KEY_SPACE)
			m.screen.finish()
			m.after_fight()
		for n in seen:
			var s: Dictionary = seen[n]
			if s["against"] == "":
				continue
			met += 1
			var t: Dictionary = seen.get(s["against"], {})
			if t.get("against") != n:
				return "round %d: %s met %s, who met %s" % [round, n, s["against"], t.get("against")]
			if t["outcome"] != {"win": "loss", "loss": "win", "draw": "draw"}[s["outcome"]] or t["ticks"] != s["ticks"] or t["side"] == s["side"]:
				return "round %d: %s and %s saw different fights: %s / %s" % [round, n, s["against"], s, t]
			if not str(s["you"]).begins_with("Your "):
				return "round %d: %s isn't side a on their own screen: %s" % [round, n, s["you"]]
		print("PASS     round %d: %s" % [round, seen])
	if met == 0:
		return "nobody met anybody"
	for m in mains:
		var r: Dictionary = m.run
		if not await _until(func(): return int(r["online"].get("checked", 0)) == r["history"].size() or r["online"].get("off", false), 20.0):
			return "%s's checks never came back" % m.online["name"]
		if r["online"].get("off", false):
			return "%s's run failed its check: %s" % [m.online["name"], r["online"].get("why", "")]
	print("PASS     %d live meetings, every round checked; %s" % [met, host.live_standings()])
	# A player whose run is over watches the lobby: every round's fights
	# are listed, and one plays as it went.
	var watcher: Main = mains[1]
	watcher.run["status"] = "lost"
	if not watcher.can_watch_live():
		return "a finished live run couldn't watch its lobby"
	watcher.open_live_watch()
	var rounds_seen := func() -> int:
		var v = watcher.live_watch_view
		if not (v is Dictionary):
			return 0
		var top := 0
		for f in v.get("fights", []):
			top = maxi(top, int(f["round"]))
		return top
	if not await _until(func(): return rounds_seen.call() >= ROUNDS, 20.0):
		return "the watched lobby listed fights to round %d, not %d" % [rounds_seen.call(), ROUNDS]
	var pick: Dictionary = watcher.live_watch_view["fights"].back()
	watcher.watch_live_fight(int(pick["round"]), pick)
	if not await _until(func(): return watcher.screen_name == "fight", 20.0):
		return "a watched lobby fight never played"
	var wf: Dictionary = watcher.fight
	if not wf.get("spectate", false) or wf["outcome"] != pick["outcome"]:
		return "the watched fight went %s, listed as %s" % [wf["outcome"], pick["outcome"]]
	watcher.screen.finish()
	watcher.after_fight()
	if watcher.screen_name != "lobby":
		return "watching a lobby fight came back to %s" % watcher.screen_name
	# Pick the winner in a live lobby: a round hidden, called, then shown.
	var lr := int(pick["round"])
	watcher.live_watch_shown.erase(lr)
	var lcalls: Array = watcher.live_watch_view["fights"].filter(func(f): return int(f["round"]) == lr and not watcher.live_watch_seen.has(Main.live_key(f)))
	var before := Calls.of(watcher.stats)
	for f in lcalls:
		watcher.call_live(f, "b")
	watcher.live_reveal(lr)
	var after := Calls.of(watcher.stats)
	var want := lcalls.filter(func(f): return f["outcome"] == "loss").size()
	if after["made"] - before["made"] != lcalls.size() or after["right"] - before["right"] != want:
		return "live calls scored %s → %s, for %d calls (%d right)" % [before, after, lcalls.size(), want]
	print("PASS     watching the lobby: %d fights over %d rounds; %s vs %s played as listed (%s)" % [
		watcher.live_watch_view["fights"].size(), ROUNDS, pick["names"]["a"], pick["names"]["b"], pick["outcome"]])
	# Leaving hands the seat to a bot.
	var last: Main = mains[2]
	last.live_leave()
	if last.is_live_run():
		return "leaving left the run live"
	for m in mains:
		m.queue_free()
	return ""
