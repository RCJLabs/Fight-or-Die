extends SceneTree
## Duo lobby end to end against a running server (npm run server): three
## players in one Duo lobby, two of them sat as partners, draft eight seats
## and play rounds on one clock. Partners must see the same two duels; a
## pair met must see them mirrored, one side b; the home pair's choice of
## matchup must reach both pairs; and every round must pass the server's
## check. Not part of run_golden.gd, as it needs the server:
##
##   npm run server  (another terminal; DB_PATH=:memory: for a clean one)
##   FOD_SERVER=http://localhost:8787 godot --headless --path godot -s res://tests/duo_e2e.gd

const PREFIX := "user://duo_e2e_"
const ROUNDS := 5


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var server := OS.get_environment("FOD_SERVER")
	if server == "":
		print("Set FOD_SERVER to the server's address (npm run server).")
		quit(2)
		return
	var err: String = await _play(server)
	if err == "":
		err = await _play_relay(server)
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("duo_e2e_"):
			DirAccess.remove_absolute("user://" + f)
	print("PASS     duo lobby, two duels and relay" if err == "" else "FAIL     " + err)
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


static func _seat(m: Main) -> String:
	return str(m.run["duo"]["lobby"]["seat"])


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
	var e: String = await host.live_create(false, true)
	if e != "":
		return "no lobby: %s" % e
	var code := host.live_code
	if not host.live.get("duo", false) or host.live["seats"].size() != 8:
		return "not a Duo lobby: %s" % host.live
	for m in mains.slice(1):
		e = await m.live_join(code)
		if e != "":
			return "couldn't join %s: %s" % [code, e]
	# Bo sits beside Ada; Cy stays where the lobby put them.
	if await mains[1].live_sit("s1") == "":
		return "sat in a taken seat"
	e = await mains[1].live_sit("s2")
	if e != "":
		return "couldn't sit beside a friend: %s" % e
	await _until(func(): return int(host.live["players"]) == 3, 10.0)
	e = await host.live_start()
	if e != "":
		return "couldn't start: %s" % e
	print("PASS     Duo lobby %s: 3 players, Bo beside Ada; draft started" % code)
	var drafted := func():
		for m in mains:
			if m.draft != null and m.draft.has("live") and Lobby.on_the_clock(m.draft) == Lobby.PLAYER and m.screen_name == "draft":
				var free := Lobby.pickable(m.draft)
				if not free.is_empty() and not m.get_meta("picking", false):
					m.set_meta("picking", true)
					m.draft_pick(free[0])
					m.set_meta("picking", false)
		return mains.all(func(m): return m.run != null and m.is_live_run())
	if not await _until(drafted, 90.0):
		return "the draft never finished: %s" % [mains.map(func(m): return m.draft)]
	if not mains.all(func(m): return m.is_duo_lobby()):
		return "a drafted run isn't a Duo lobby run"
	var ada: Main = mains[0]
	var bo: Main = mains[1]
	if _seat(ada) != "s1" or _seat(bo) != "s2" or ada.run["duo"]["partner"] != bo.run["warriorId"]:
		return "Ada and Bo aren't partners: %s / %s" % [ada.run["duo"], bo.run["duo"]]
	print("PASS     drafted: %s" % ", ".join(mains.map(func(m): return "%s %s" % [_seat(m), GameData.warrior(m.run["warriorId"])["name"]])))
	# Quick pings: Ada says she'll go heavy, Bo answers; each sees the other's.
	await ada.live_ping("heavy")
	await _until(func(): return bo.live.get("pings", []).any(func(p): return p["ping"] == "heavy" and not p["you"]), 10.0)
	if not bo.live.get("pings", []).any(func(p): return p["ping"] == "heavy" and not p["you"]):
		return "Bo never saw Ada's ping: %s" % bo.live.get("pings")
	await bo.live_ping("bow")
	await _until(func(): return ada.live.get("pings", []).any(func(p): return p["ping"] == "bow" and p["name"] == bo.online["name"]), 10.0)
	if not ada.live.get("pings", []).any(func(p): return p["ping"] == "bow" and p["name"] == bo.online["name"]):
		return "Ada never saw Bo's ping: %s" % ada.live.get("pings")
	if not mains[2].live.get("pings", []).is_empty():
		return "Cy saw another pair's pings"
	print("PASS     pings: Ada \"%s\", Bo \"%s\"; Cy's pair sees neither" % [GameData.ping_text("heavy"), GameData.ping_text("bow")])
	var met := 0
	var chose := 0
	# Gifts: what Ada sent by round, Bo's gold at Fight, gifts that arrived.
	var sent := {}
	var bo_gold := {}
	var gear := 0
	var gold_in := 0
	for round in range(1, ROUNDS + 1):
		var playing: Array = mains.filter(func(m): return m.run["status"] == "shopping" and m.is_live_run())
		if playing.is_empty():
			break
		# Everyone's view of the round, then the home pair's first player
		# picks the other matchup.
		await _until(func(): return playing.all(func(m): return m.live is Dictionary and int(m.live.get("round", 0)) == round), 10.0)
		var wanted := {}
		for m in playing:
			var d: Dictionary = m.duo_round()
			if d["choose"] and not wanted.has(Duo.team_of(m.run["duo"]["lobby"], _seat(m))):
				var lobby: Dictionary = m.run["duo"]["lobby"]
				wanted[Duo.team_of(lobby, _seat(m))] = 1 - int(d["face"])
				await m.set_duo_face(1 - int(d["face"]))
				chose += 1
		for m in playing:
			# A partner's gear waits as a free pick: Bo takes it.
			# (other picks ahead of it, spoils or a champion's relic, let go)
			while m.run["discoveries"].any(func(x): return x.get("reason") == "gift") and m.run["discoveries"][0].get("reason") != "gift":
				m.skip_discovery()
			if not m.run["discoveries"].is_empty() and m.run["discoveries"][0].get("reason") == "gift":
				var gid: String = m.run["discoveries"][0]["options"][0]
				m.pick_discovery(0)
				if m.run["loadout"][GameData.item(gid)["slot"]] == null or m.run["loadout"][GameData.item(gid)["slot"]]["id"] != gid:
					return "round %d: %s couldn't take their partner's gift" % [round, m.online["name"]]
				gear += 1
			for i in Run.RULES["shopSize"]:
				var p = Run.preview_buy(m.run, i)
				if p != null and p["cost"] <= m.run["gold"] and p["action"] in ["equip", "upgrade"]:
					m.buy(i)
			# Ada sends Bo a gift each round: gold, then gear, by turns.
			if m == ada and m.run["status"] == "shopping":
				if round % 2 == 1 and int(m.run["gold"]) >= 1:
					m.gift_gold(1)
				elif round % 2 == 0:
					for slot in ["dagger", "ranged", "shield", "main"]:
						if m.run["loadout"].get(slot) != null and not m.run.get("gifts", {}).has(str(round)):
							m.gift_slot(slot)
				if m.run.get("gifts", {}).has(str(round)):
					sent[round] = m.run["gifts"][str(round)]
			if m == mains[2] and Run.gift_refusal(m.run) == null:
				return "Cy, with a bot partner, could send a gift"
			bo_gold[m] = int(m.run["gold"])
			m.start_fight()
		if not await _until(func(): return playing.all(func(m): return m.screen_name == "fight"), 30.0):
			return "round %d's fights never started: %s" % [round, playing.map(func(m): return [m.screen_name, m.live_standings()])]
		# Each player's two duels by their seats: {"s1|s5": {seat: outcome}}.
		var duels := {}
		var teams := {}
		for m in playing:
			var f: Dictionary = m.fight
			if not f.has("duo_next") or not f.has("team"):
				return "round %d: %s's fight has no partner duel" % [round, m.online["name"]]
			var me := _seat(m)
			var mate = Duo.mate_of(m.run["duo"]["lobby"], me)
			teams[me] = f["team"]["outcome"]
			for x in [[me, f], [mate, f["duo_next"]]]:
				var opp: Dictionary = x[1]["opponent"]
				var foe: String = str(opp.get("seat", "champion"))
				var key := "%s|%s" % [x[0], foe]
				var seen := {"outcome": x[1]["outcome"], "ticks": int(x[1]["result"]["ticks"])}
				if duels.has(key) and duels[key] != seen:
					return "round %d: %s's duel %s differs between runs: %s / %s" % [round, m.online["name"], key, duels[key], seen]
				duels[key] = seen
			m.screen.on_key(KEY_SPACE)
			m.screen.finish()
			m.after_fight()
			if not m.fight.get("partner_duel", false):
				return "round %d: %s got no partner's duel" % [round, m.online["name"]]
			m.screen.finish()
			m.after_fight()
			# Bo's run was served Ada's gift with the round; gold is his now.
			if m == bo:
				var gift = m.run["ghosts"].get(str(round), {}).get("gift")
				# Through JSON both ways: numbers served come back as floats.
				if JSON.stringify(JSON.parse_string(JSON.stringify(gift))) != JSON.stringify(JSON.parse_string(JSON.stringify(sent.get(round)))):
					return "round %d: Bo was served %s, Ada sent %s" % [round, gift, sent.get(round)]
				if gift is Dictionary and gift.has("gold") and m.run["status"] == "shopping":
					# The round's income, events included, plus the gift.
					var inc: Dictionary = m.run["lastIncome"]
					var least: int = bo_gold[m] + int(inc["base"]) + int(inc["interest"]) + int(inc["streak"]) + int(inc["plunder"]) + int(gift["gold"])
					if int(m.run["gold"]) < least:
						return "round %d: Bo has %dg, under the %d his income and Ada's gift make" % [round, int(m.run["gold"]), least]
					gold_in += 1
		if teams.has("s1") and teams.has("s2") and teams["s1"] != teams["s2"]:
			return "round %d: partners got different results: %s" % [round, teams]
		var flip := {"win": "loss", "loss": "win", "draw": "draw"}
		for key in duels:
			var p: PackedStringArray = key.split("|")
			var back := "%s|%s" % [p[1], p[0]]
			if duels.has(back):
				met += 1
				if duels[back]["ticks"] != duels[key]["ticks"] or duels[back]["outcome"] != flip[duels[key]["outcome"]]:
					return "round %d: %s and %s saw their duel differently: %s / %s" % [round, key, back, duels[key], duels[back]]
		# The choice made reached the runs: the matchup served is the one wanted.
		for m in playing:
			var lobby: Dictionary = m.run["duo"]["lobby"]
			var t := Duo.team_of(lobby, _seat(m))
			var mt = Duo.team_meetings(lobby, round)
			if mt == null:
				continue
			var home: int = t if mt["home"][t] else int(mt["pairs"][t])
			if wanted.has(home) and Duo.lobby_face(m.run, round) != wanted[home]:
				return "round %d: %s's run was served matchup %d, not the %d chosen" % [round, m.online["name"], Duo.lobby_face(m.run, round), wanted[home]]
		print("PASS     round %d: %s" % [round, teams])
	if met == 0:
		return "no pair met another"
	if chose == 0:
		return "no matchup was ever chosen"
	if gold_in == 0 or gear == 0:
		return "gifts didn't arrive: %d of gold, %d of gear" % [gold_in, gear]
	for m in mains:
		var r: Dictionary = m.run
		if not await _until(func(): return int(r["online"].get("checked", 0)) == r["history"].size() or r["online"].get("off", false), 20.0):
			return "%s's checks never came back" % m.online["name"]
		if r["online"].get("off", false):
			return "%s's run failed its check: %s" % [m.online["name"], r["online"].get("why", "")]
	print("PASS     %d duels seen from both sides, %d matchups chosen, gifts arrived (%d gold, %d gear), every round checked" % [met, chose, gold_in, gear])
	for m in mains:
		m.live_leave()
		m.queue_free()
	return ""


## A relay Duo lobby (Duo.lobby_relay): Ada and Bo partners, Cy with a bot.
## Bo chooses their pair's lead each round; every run sees the same relays.
func _play_relay(server: String) -> String:
	var tag := str(Time.get_unix_time_from_system()).right(5).replace(".", "")
	var names := ["Ari%s" % tag, "Ben%s" % tag, "Cal%s" % tag]
	var mains: Array = []
	for n in names:
		var m := _new_main(n)
		var e: String = await m.connect_online(server, n, true)
		if e != "":
			return "%s couldn't connect: %s" % [n, e]
		mains.append(m)
	var host: Main = mains[0]
	var e: String = await host.live_create(false, true, true)
	if e != "":
		return "no relay lobby: %s" % e
	if not host.live.get("relay", false):
		return "not a relay lobby: %s" % host.live
	for m in mains.slice(1):
		e = await m.live_join(host.live_code)
		if e != "":
			return "couldn't join: %s" % e
	e = await mains[1].live_sit("s2")
	if e != "":
		return "couldn't sit beside a friend: %s" % e
	await _until(func(): return int(host.live["players"]) == 3, 10.0)
	e = await host.live_start()
	if e != "":
		return "couldn't start: %s" % e
	var drafted := func():
		for m in mains:
			if m.draft != null and m.draft.has("live") and Lobby.on_the_clock(m.draft) == Lobby.PLAYER and m.screen_name == "draft":
				var free := Lobby.pickable(m.draft)
				if not free.is_empty() and not m.get_meta("picking", false):
					m.set_meta("picking", true)
					m.draft_pick(free[0])
					m.set_meta("picking", false)
		return mains.all(func(m): return m.run != null and m.is_live_run())
	if not await _until(drafted, 90.0):
		return "the relay draft never finished"
	if not mains.all(func(m): return Duo.is_relay(m.run)):
		return "a relay lobby's run isn't a relay"
	var ada: Main = mains[0]
	var bo: Main = mains[1]
	var met := 0
	for round in range(1, 6):
		var playing: Array = mains.filter(func(m): return m.run["status"] == "shopping" and m.is_live_run())
		if playing.is_empty():
			break
		await _until(func(): return playing.all(func(m): return m.live is Dictionary and int(m.live.get("round", 0)) == round), 10.0)
		# Bo sends Ada first on odd rounds, himself on even ones.
		var want_ada_first := round % 2 == 1
		if bo in playing:
			var d: Dictionary = bo.duo_round()
			if not d["choose"]:
				return "round %d: Bo can't choose their lead" % round
			await bo.set_duo_face(1 if want_ada_first else 0)
		for m in playing:
			for i in Run.RULES["shopSize"]:
				var p = Run.preview_buy(m.run, i)
				if p != null and p["cost"] <= m.run["gold"] and p["action"] in ["equip", "upgrade"]:
					m.buy(i)
			m.start_fight()
		if not await _until(func(): return playing.all(func(m): return m.screen_name == "fight"), 30.0):
			return "round %d's relays never started" % round
		var seen := {}
		var teams := {}
		for m in playing:
			var f: Dictionary = m.fight
			if not f.has("relay"):
				return "round %d: %s's fight isn't a relay" % [round, m.online["name"]]
			var me := _seat(m)
			teams[me] = f["team"]["outcome"]
			# The relay's duels: [seat, foe, ticks, outcome] as this run saw them.
			var line: Array = []
			var k := 0
			while m.screen_name == "fight" and k < 6:
				var x: Dictionary = m.fight
				var who: String = me if x["relay"]["who"] == "you" else str(Duo.mate_of(m.run["duo"]["lobby"], me))
				line.append([who, str(x["opponent"].get("seat", "champion")), int(x["result"]["ticks"]), x["outcome"]])
				m.screen.finish()
				m.after_fight()
				k += 1
			seen[me] = line
			if (m == ada or m == bo) and Duo.lobby_lead(m.run, 0, round) != (0 if want_ada_first else 1):
				return "round %d: %s's run was served lead %d" % [round, m.online["name"], Duo.lobby_lead(m.run, 0, round)]
			if m == ada and line[0][0] != ("s1" if want_ada_first else "s2"):
				return "round %d: the wrong partner led: %s" % [round, line]
		if seen.has("s1") and seen.has("s2") and seen["s1"] != seen["s2"]:
			return "round %d: partners saw different relays: %s / %s" % [round, seen["s1"], seen["s2"]]
		var flip := {"win": "loss", "loss": "win", "draw": "draw"}
		for s in seen:
			var foe: String = seen[s][0][1]
			if seen.has(foe):
				met += 1
				var mirror: Array = seen[foe].map(func(x): return [x[1], x[0], x[2], flip[x[3]]])
				if mirror != seen[s]:
					return "round %d: %s and %s saw their relay differently: %s / %s" % [round, s, foe, seen[s], seen[foe]]
		print("PASS     relay round %d: %s" % [round, teams])
	if met == 0:
		return "no relay between players"
	for m in mains:
		var r: Dictionary = m.run
		if not await _until(func(): return int(r["online"].get("checked", 0)) == r["history"].size() or r["online"].get("off", false), 20.0):
			return "%s's relay checks never came back" % m.online["name"]
		if r["online"].get("off", false):
			return "%s's relay run failed its check: %s" % [m.online["name"], r["online"].get("why", "")]
	print("PASS     relay lobby: leads chosen, %d relays seen from both sides, every round checked" % met)
	for m in mains:
		m.live_leave()
		m.queue_free()
	return ""
