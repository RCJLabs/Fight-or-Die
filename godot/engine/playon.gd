class_name PlayOn
## The lobby plays on (src/engine/playon.js): a solo run's six seats as a
## tournament, round by round, so that when your run is over you can watch
## the rivals fight on until it's decided. Rules in playon.js; this follows
## it step for step (the golden fixtures check it).

const MAX_ROUNDS := 40


## The seats in the order the round robin takes them, so that in rival
## fight k it pairs you with lobby.rivals[k % 5] (Lobby.rival_for).
static func round_robin_order(lobby: Dictionary) -> Array:
	var rivals: Array = lobby["rivals"]
	var n := rivals.size()
	var out: Array = [Lobby.PLAYER]
	for j in n:
		out.append(rivals[(j + 1) % n]["seat"])
	return out


## The round robin over `order` for rival fight k: {seat: partner}.
static func pairings(order: Array, k: int) -> Dictionary:
	var n := order.size()
	var rest := order.slice(1)
	var turn := k % (n - 1)
	var ring: Array = [order[0]] + rest.slice(turn) + rest.slice(0, turn)
	var out := {}
	for i in n / 2:
		out[ring[i]] = ring[n - 1 - i]
		out[ring[n - 1 - i]] = ring[i]
	return out


## The tournament before its first round (JS playOnStart).
static func start(run: Dictionary) -> Dictionary:
	var seats := {}
	seats[Lobby.PLAYER] = {"seat": Lobby.PLAYER, "warriorId": run["warriorId"], "wins": 0, "losses": 0, "draws": 0,
		"lives": int(Run.RULES["lives"]) + int(Run.heroic_rules(int(run.get("heroic", 0)))["lives"]), "status": "playing", "crowned": false, "until": 0}
	for r in run["lobby"]["rivals"]:
		var s := {"seat": r["seat"], "warriorId": r["warriorId"]}
		if r.get("name") != null and str(r["name"]) != "":
			s["name"] = r["name"]
		if r.get("style") != null and str(r["style"]) != "":
			s["style"] = r["style"]
		if r.get("nemesis", false):
			s["nemesis"] = true
		s.merge({"wins": 0, "losses": 0, "draws": 0, "lives": int(Run.RULES["lives"]), "status": "playing", "crowned": false, "until": 0})
		seats[r["seat"]] = s
	return {"seed": Rng.seed_string(run["seed"]), "round": 0, "order": round_robin_order(run["lobby"]), "seats": seats, "rounds": []}


## True when no seat is still playing, or the rounds ran out.
static func is_done(state: Dictionary) -> bool:
	if int(state["round"]) >= MAX_ROUNDS:
		return true
	for s in state["seats"].values():
		if s["status"] == "playing":
			return false
	return true


static func _count(seat: Dictionary, outcome: String, method, round: int, final: bool) -> void:
	seat["until"] = round
	if final:
		seat["crowned"] = outcome == "win"
		seat["status"] = "done"
		return
	if outcome == "win":
		seat["wins"] = int(seat["wins"]) + 1
	elif outcome == "loss":
		seat["losses"] = int(seat["losses"]) + 1
		if method != "missio":
			seat["lives"] = int(seat["lives"]) - 1
	else:
		seat["draws"] = int(seat["draws"]) + 1
	if int(seat["lives"]) <= 0:
		seat["status"] = "out"


static func _flip(o: String) -> String:
	return "loss" if o == "win" else ("win" if o == "loss" else "draw")


static func _rival(run: Dictionary, seat: String) -> Dictionary:
	for r in run["lobby"]["rivals"]:
		if r["seat"] == seat:
			return r
	return {}


## Plays the next round and returns its record (JS playOnRound).
static func play_round(state: Dictionary, run: Dictionary) -> Dictionary:
	state["round"] = int(state["round"]) + 1
	var round: int = state["round"]
	var mut = run.get("mutator")
	var heroic := int(run.get("heroic", 0))
	var custom = Arena.custom_for(mut)
	var arena := Arena.arena_for(run["seed"], round, mut)
	var seats: Dictionary = state["seats"]
	var rec := {"round": round, "loot": GameData.champion_rules()["lootRounds"].map(func(x): return int(x)).has(round), "fights": []}
	state["rounds"].append(rec)

	var you: Dictionary = seats[Lobby.PLAYER]
	var h = null
	for x in run["history"]:
		if int(x["round"]) == round:
			h = x
			break
	var met = null
	var final_id = Run.champions_for_run(run)["final"]
	if h != null and you["status"] == "playing":
		var champ = h.get("champion")
		var final: bool = champ != null and champ == final_id
		if champ != null and not final:
			you["until"] = round
		else:
			_count(you, h["outcome"], h.get("method"), round, final)
		if champ == null and h.get("ghost") == null and run.get("lobby") != null:
			var rivals: Array = run["lobby"]["rivals"]
			met = rivals[Lobby.rival_fights(round) % rivals.size()]["seat"]
		var b = "champion" if champ != null else ("ghost" if h.get("ghost") != null else met)
		rec["fights"].append({"a": Lobby.PLAYER, "b": b, "outcome": h["outcome"], "method": h.get("method"), "ticks": h.get("ticks", 0)})
		if met != null and seats[met]["status"] == "playing":
			_count(seats[met], _flip(h["outcome"]), h.get("method"), round, false)
	elif you["status"] == "playing":
		you["status"] = "done" if run["status"] == "won" else "out"
		you["crowned"] = run.get("crowned", false) == true
	if rec["loot"]:
		return rec

	var pairs := pairings(state["order"], Lobby.rival_fights(round))
	var seen := {Lobby.PLAYER: true}
	if met != null:
		seen[met] = true
	var wins_to_finish := int(Run.RULES["winsToFinish"])
	for seat in state["order"]:
		if seen.has(seat) or seats[seat]["status"] != "playing":
			continue
		seen[seat] = true
		var s: Dictionary = seats[seat]
		var partner: String = pairs[seat]
		var at_final := int(s["wins"]) >= wins_to_finish
		var b: String
		var other: Dictionary
		if at_final:
			b = "champion"
			other = Bot.champion_opponent(run["seed"], round, {"id": final_id, "kind": "final"}, heroic, mut)
		elif partner != Lobby.PLAYER and not seen.has(partner) and seats[partner]["status"] == "playing" and int(seats[partner]["wins"]) < wins_to_finish:
			b = partner
			seen[partner] = true
			other = Bot.rival_opponent(run["seed"], _rival(run, partner), round, null, heroic, mut)
		else:
			b = "field"
			other = Bot.opponent_for("%s:field:%s" % [Rng.seed_string(run["seed"]), seat], round, null, heroic, mut)
		var mine := Bot.rival_opponent(run["seed"], _rival(run, seat), round, null, heroic, mut)
		var seed := "%s:lobby:%d:%s" % [Rng.seed_string(run["seed"]), round, seat]
		var opts := {"arena": arena}
		if custom != null:
			opts["custom"] = custom
		var r := Combat.simulate_fight(mine["build"], other["build"], seed, opts)
		var outcome := "win" if r["winner"] == "a" else ("loss" if r["winner"] == "b" else "draw")
		_count(s, outcome, r["method"], round, at_final)
		if b != "champion" and b != "field":
			_count(seats[b], _flip(outcome), r["method"], round, false)
		var f := {"a": seat, "b": b, "outcome": outcome, "method": r["method"], "ticks": r["ticks"]}
		if b == "field":
			f["bWarrior"] = other["warriorId"]
		var fight := {"a": mine["build"], "b": other["build"], "seed": seed, "arena": arena}
		if custom != null:
			fight["custom"] = custom
		f["fight"] = fight
		rec["fights"].append(f)
	return rec


## Where each seat finished (JS places): [seat, …].
static func places(state: Dictionary) -> Array:
	var rows: Array = []
	var order: Array = state["order"]
	for i in order.size():
		rows.append({"s": state["seats"][order[i]], "i": i})
	rows.sort_custom(func(x, y):
		var cx := 1 if x["s"]["crowned"] else 0
		var cy := 1 if y["s"]["crowned"] else 0
		if cx != cy:
			return cx > cy
		if int(x["s"]["wins"]) != int(y["s"]["wins"]):
			return int(x["s"]["wins"]) > int(y["s"]["wins"])
		if int(x["s"]["until"]) != int(y["s"]["until"]):
			return int(x["s"]["until"]) > int(y["s"]["until"])
		if int(x["s"]["losses"]) != int(y["s"]["losses"]):
			return int(x["s"]["losses"]) < int(y["s"]["losses"])
		return x["i"] < y["i"])
	return rows.map(func(x): return x["s"]["seat"])


## The whole tournament (JS playOn).
static func play_on(run: Dictionary) -> Dictionary:
	var state := start(run)
	while not is_done(state):
		play_round(state, run)
	state["places"] = places(state)
	return state
