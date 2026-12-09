extends SceneTree
## End to end against a running server (npm run server): two players connect,
## each plays an online run through Main's actions, the second meets the
## first's ghosts, every round is checked, and the first hears how their
## ghosts did; then a daily result goes on the leaderboard, and a link code
## carries that player to another device. Not part of run_golden.gd, as it needs the server:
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
		# The first player hears how their ghosts did, and can watch each fight.
		var ada: Main = runs[0]["main"]
		await ada.fetch_ghost_news(true)
		var met: int = runs[1]["ghosts"]
		if ada.ghost_fights.size() != met or ada.ghost_news.size() != met:
			err = "%s heard of %d ghost fights (%d new), not %d" % [runs[0]["name"], ada.ghost_fights.size(), ada.ghost_news.size(), met]
		elif ada.watch_code(ada.ghost_fights[0]["code"]) != "":
			err = "a ghost fight's code didn't play"
		else:
			ada.mark_ghosts_seen()
			await ada.fetch_ghost_news(true)
			if not ada.ghost_news.is_empty():
				err = "seen ghost fights came back as news"
			else:
				print("PASS     %s's ghosts: %s; first: %s" % [runs[0]["name"], ada.ghost_record, Main.ghost_line(ada.ghost_fights[0])])
		if err == "":
			err = await _challenge(ada, runs[1]["main"])
		ada.queue_free()
	if err == "":
		err = await _daily(server, "Cy%s" % tag)
	if err == "":
		err = await _picks(server, "Di%s" % tag)
	if err == "":
		err = await _stand(server, "Ed%s" % tag)
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("online_e2e_"):
			DirAccess.remove_absolute("user://" + f)
	if err != "":
		print("FAIL     " + err)
	quit(0 if err == "" else 1)


func _new_main(who: String) -> Main:
	var main: Main = load("res://ui/main.tscn").instantiate()
	for k in ["save", "draft", "profile", "tips", "records", "online", "daily", "settings", "scenario", "stand"]:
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


## A player stands today's Last stand to its end: sent, ranked, on the board.
func _stand(server: String, who: String) -> String:
	var main := _new_main(who)
	var e: String = await main.connect_online(server, who, true)
	if e != "":
		return e
	main.open_stand()
	var guard := 0
	while main.stand["status"] != "over" and guard < 80:
		guard += 1
		if main.stand["status"] == "spoils":
			main.stand_take(0)
		else:
			main.stand_fight()
			main.screen.finish()
			main.after_fight()
	var date := Daily.today()
	if not await _until(func(): return main.stand_ranks.has(date)):
		return "the stand was never ranked"
	if not await _until(func(): return main.stand_board.get("data") is Dictionary):
		return "the stand board never loaded: %s" % main.stand_board
	var you = main.stand_board["data"].get("you")
	if not (you is Dictionary) or int(you["beaten"]) != int(main.stand["beaten"]) or you["name"] != who:
		return "%s's stand isn't on the board as stood: %s" % [who, main.stand_board["data"]]
	if main.screen_name != "stand" or main.screen.get_child_count() == 0:
		return "the stand screen didn't show the board"
	print("PASS     last stand: %s held %d, #%d of %d" % [who, int(main.stand["beaten"]), int(you["rank"]), int(main.stand_board["data"]["players"])])
	return ""


## A player connects and plays an online run to its end. Returns
## {name, checked, ghosts} or what went wrong.
func _play(server: String, who: String) -> Variant:
	var main := _new_main(who)
	var e: String = await main.connect_online(server, who, true)
	if e != "":
		return "%s couldn't connect: %s" % [who, e]
	# The second player plays at Heroic 3: the server replays it at that level.
	if who.begins_with("Bo"):
		main.profile["heroic"] = 3
		# ...with an alternate kit (mastery 3 with every warrior): the server
		# replays it with that kit.
		for w in GameData.warrior_ids():
			main.records[w] = {"runs": 1, "best": 5, "crowns": 0, "fights": 30, "won": 30, "rounds": 10, "tracked": 1}
			main.stats["kits"][w] = "alt"
	# Both play under a twist (Veterans): the server checks them under it,
	# and they meet each other's ghosts from its own pool.
	main.mutator_pick = "veterans"
	# The first has a nemesis: the server replays the draft with them in it,
	# and their round has no ghost.
	if who.begins_with("Ada"):
		main.stats["nemesis"] = {"name": "Ulla", "style": "hoarder", "warriorId": "zulu", "beats": 2, "since": "e2e"}
	main.start_draft()
	if not await _until(func(): return main.draft != null):
		return "%s's online draft never came" % who
	if main.draft.get("online") == null:
		return "%s's draft is offline" % who
	main.draft_pick(Lobby.pickable(main.draft)[0])
	main.start_drafted_run()
	if who.begins_with("Bo") and int(main.run.get("heroic", 0)) != 3:
		return "%s's run isn't at Heroic 3" % who
	if who.begins_with("Bo") and main.run.get("kit") != "alt":
		return "%s's run didn't start with the alternate kit" % who
	if main.run.get("mutator") != "veterans":
		return "%s's run isn't under its twist" % who
	if who.begins_with("Ada") and Main.nemesis_of_run(main.run) == null:
		return "%s's run has no nemesis" % who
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
	var nem_round := int(GameData.nemesis_rules()["seat"]) + 1
	if who.begins_with("Ada") and main.run["history"].size() >= nem_round and main.run["history"][nem_round - 1].has("ghost"):
		return "%s met a ghost in the nemesis's round" % who
	var out := {"name": who, "checked": int(main.run["online"]["checked"]), "ghosts": main.run["ghosts"].size(), "main": main}
	return out


## The first player sends their build as a challenge; the second answers
## it, sees the fight, can't answer twice, and the first hears of it.
func _challenge(ada: Main, bo: Main) -> String:
	# Fought as a holmgang: the sender names the duel custom.
	var sent: Dictionary = await ada.send_challenge("holmgang")
	if not sent["ok"]:
		return "sending a challenge failed: %s" % sent["error"]
	var id: String = sent["id"]
	if sent["custom"] != "holmgang" or not ada.challenge_message(id, sent["custom"]).contains("Holmgang"):
		return "the challenge didn't keep its rules: %s" % sent
	if Main.challenge_id(DisplayServer.clipboard_get()) != id and DisplayServer.get_name() != "headless":
		return "the challenge message copied doesn't carry its code"
	if Main.challenge_id(ada.challenge_message(id)) != id or Main.challenge_id(id.to_lower()) != id:
		return "a challenge code didn't parse back"
	var look: Dictionary = await bo.look_challenge(id)
	if not look["ok"] or look["from"] != ada.online["name"] or look["warriorId"] != ada.run["warriorId"] or look.has("code") \
			or look.get("custom") != "holmgang":
		return "the challenge looked wrong to a friend: %s" % look
	if await ada.answer_challenge(id, ada.build_code()) == "":
		return "answering your own challenge was allowed"
	var e: String = await bo.answer_challenge(id, bo.build_code())
	if e != "" or bo.screen_name != "fight" or not bo.fight.get("replay", false):
		return "answering a challenge failed: %s" % e
	if bo.fight["result"].get("custom") != "holmgang":
		return "the challenge's fight wasn't fought by its rules: %s" % bo.fight["result"].get("custom")
	var first: String = bo.fight["code"]
	e = await bo.answer_challenge(id, bo.build_code())
	if e != "" or bo.fight["code"] != first:
		return "a second answer wasn't the first one again: %s" % e
	await ada.fetch_challenge_news()
	if ada.challenge_news.size() != 1 or ada.challenge_answers[0]["opponent"] != bo.online["name"] or int(ada.challenges[0]["answers"]) != 1:
		return "the challenge's answer didn't reach its sender: %s" % [ada.challenge_answers]
	var mine: String = {"win": "loss", "loss": "win"}.get(bo.fight["outcome"], "draw")
	if ada.challenge_answers[0]["outcome"] != mine:
		return "the sender heard %s, the friend saw %s" % [ada.challenge_answers[0]["outcome"], bo.fight["outcome"]]
	ada.mark_challenges_seen()
	await ada.fetch_challenge_news()
	if not ada.challenge_news.is_empty():
		return "seen answers came back as news"
	if ada.challenges[0].get("custom") != "holmgang":
		return "the sender's list lost the challenge's rules"
	print("PASS     challenge %s (holmgang): %s" % [id, Main.challenge_line(ada.challenge_answers[0], ada.challenges)])
	return ""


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
	# A link code plays as the same player on another device.
	var code := main.link_code()
	var other := _new_main(who + "b")
	if await other.link_device(server, "FODP-wrong-token") == "":
		return "a wrong link code worked"
	# The first device's progress goes up to the server before the link.
	main.profile["achievements"]["first-blood"] = "e2e"
	await main.sync_save()
	var le: String = await other.link_device(server, code)
	if le != "" or other.online.get("name") != who or not other.is_registered():
		return "the link code didn't carry %s over: %s" % [who, le]
	var w: Dictionary = await other.week_board()
	if not w["ok"]:
		return "the week's board failed: %s" % w["error"]
	print("PASS     link code: %s on a second device; week's board lists %d run(s)" % [who, w["data"]["entries"].size()])
	# Save sync: the second device gets the first's progress, and sends its own back.
	if not await _until(func(): return other.profile["achievements"].has("first-blood") and not other._sync_busy):
		return "the second device didn't get the first's achievements"
	if other.profile["unlocked"].size() < main.profile["unlocked"].size():
		return "the second device didn't get the first's warriors"
	other.daily["days"]["2000-01-01"] = {"status": "won", "warriorId": "viking", "wins": 9, "losses": 0}
	await other.sync_save()
	await main.sync_save()
	if not main.daily["days"].has("2000-01-01"):
		return "the first device didn't get the second's daily day"
	print("PASS     save sync: progress went both ways between the linked devices")
	main.queue_free()
	other.queue_free()
	return ""


## Pick the winner: the day's five fights load, every call is sent, the
## server's verdicts are counted in your stats once, and a fight plays.
func _picks(server: String, who: String) -> String:
	var main := _new_main(who)
	var e: String = await main.connect_online(server, who, true)
	if e != "":
		return e
	main.open_picks()
	if not await _until(func(): return main.picks.get("view") is Dictionary or str(main.picks.get("error", "")) != ""):
		return "the day's picks never loaded"
	if not (main.picks["view"] is Dictionary):
		return "the picks didn't load: %s" % main.picks["error"]
	var n: int = main.picks["calls"].size()
	for i in n:
		main.call_pick(i, "a" if i % 2 == 0 else "b", "killed" if i == 0 else "")
	if not main.picks_ready():
		return "five calls made, but not ready to send"
	main.send_picks()
	if not await _until(func(): return main.picks["view"] is Dictionary and main.picks["view"].get("you") is Dictionary):
		return "the calls were never scored"
	var you: Dictionary = main.picks["view"]["you"]
	var c := Calls.of(main.stats)
	if c["made"] != n or c["right"] != int(you["right"]):
		return "the calls counted %s in your stats, for %d right of %d" % [c, int(you["right"]), n]
	if main.screen_name != "picks":
		return "not on the picks screen"
	main.watch_pick(0)
	if main.screen_name != "fight":
		return "a called fight didn't play"
	print("PASS     pick the winner: %s called %d of %d, #%d of %d today" % [who, int(you["right"]), n, int(you["board"]["you"]["rank"]), int(you["board"]["players"])])
	main.queue_free()
	return ""
