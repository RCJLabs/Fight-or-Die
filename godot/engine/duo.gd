class_name Duo
## The Duo run (src/engine/duo.js): you and an AI partner against a pair of
## bots each round (src/data/duo.js). Offline: a solo run with
## `duo: {partner}`, each round's two duels deciding one result, recorded as
## the team's (Run.record_result). The partner drafts round after round from
## a seed of its own; the pair is the round's opponent (a champion in their
## rounds) and a bot of another warrior. You choose whom you face, except a
## champion, who's yours.

## Ways out of a fight alive (data/customs.js), with blood left.
const OUT_ALIVE := ["yielded", "first blood", "missio"]


static func rules() -> Dictionary:
	return GameData.duo_rules()


## The warriors a Duo run offers, in roster order (JS duoOffer).
static func duo_offer(seed_value, unlocked = null) -> Array:
	var ids: Array = GameData.warrior_ids()
	var pool := Lobby._shuffled(Rng.new("%s:duo" % Rng.seed_string(seed_value)), ids)
	var n := int(rules()["offered"])
	var field: Array = pool.slice(0, n)
	var open: Array = unlocked if unlocked is Array else ids
	var need := mini(int(rules()["minOpen"]), open.size())
	var extra: Array = pool.slice(n).filter(func(w): return open.has(w))
	var i := field.size() - 1
	while i >= 0 and field.filter(func(w): return open.has(w)).size() < need and not extra.is_empty():
		if not open.has(field[i]):
			field[i] = extra.pop_front()
		i -= 1
	return ids.filter(func(w): return field.has(w))


## A Duo run: you as warrior_id, with partner (another warrior); relay:
## the relay format (DUO_RULES.relay) instead of two duels a round.
static func create_duo_run(warrior_id: String, partner: String, seed_value, kit = null, relay_format := false) -> Dictionary:
	assert(partner != warrior_id and GameData.warrior_ids().has(partner), "bad partner %s" % partner)
	var run := Run.create_run(warrior_id, seed_value, null, 0, null, kit)
	run["duo"] = {"partner": partner, "relay": true} if relay_format else {"partner": partner}
	return run


## Whether a run is a relay Duo run: offline, or in a relay Duo lobby.
static func is_relay(run: Dictionary) -> bool:
	if not (run.get("duo") is Dictionary):
		return false
	var lobby = run["duo"].get("lobby")
	return run["duo"].get("relay", false) == true or (lobby is Dictionary and lobby.get("relay", false) == true)


## Your partner this round: {warriorId, personality, build}.
static func partner_of(run: Dictionary) -> Dictionary:
	# Your gifts reach the AI partner's draft at its next round's shop.
	return Bot.draft_bot(run["duo"]["partner"], int(run["round"]), "%s:partner" % Rng.seed_string(run["seed"]), rules()["partner"], null, null, null, null, run.get("gifts"))


## This round's pair: [first, second]; a champion first in their rounds.
static func pair_for(run: Dictionary) -> Array:
	var champ = Run.champion_round(run)
	var round := int(run["round"])
	var seed := Rng.seed_string(run["seed"])
	var first: Dictionary = Bot.champion_opponent(run["seed"], round, champ) if champ != null else Bot.opponent_for(run["seed"], round)
	var second := {}
	for i in int(rules()["pairTries"]):
		second = Bot.opponent_for("%s:pair%s" % [seed, str(i) if i > 0 else ""], round)
		if second["warriorId"] != first["warriorId"]:
			break
	return [first, second]


## Whether you choose this round: your foe, though not against a
## champion; in a relay, who of you leads, every round.
static func can_choose(run: Dictionary) -> bool:
	return is_relay(run) or Run.champion_round(run) == null


## The round's two duels, set up: [yours, your partner's], each {who,
## build, opponent, seed}. face: the pair's index of the foe you face.
static func duo_fights(run: Dictionary, face := 0, pair = null, partner = null) -> Array:
	if pair == null:
		pair = pair_for(run)
	if partner == null:
		partner = partner_of(run)
	var f := 1 if Run.champion_round(run) == null and face == 1 else 0
	var seed := "%s:fight:%d" % [Rng.seed_string(run["seed"]), int(run["round"])]
	return team_up([
		{"who": "you", "build": Run.to_build(run), "opponent": pair[f], "seed": seed},
		{"who": "partner", "build": partner["build"], "opponent": pair[1 - f], "seed": seed + ":partner"},
	])


## Whether team synergy id holds for two partners (JS data/teams.js holds),
## each {warriorId, loadout, weight}: either way round.
static func _team_holds(id: String, a: Dictionary, b: Dictionary) -> bool:
	match id:
		"shield-and-bow":
			return (_wall(a) and _bow(b)) or (_wall(b) and _bow(a))
		"hammer-and-anvil":
			var w: Dictionary = GameData.duo_rules()["teamWeights"]
			var heavy := float(w["heavy"])
			var light := float(w["light"])
			return (a["weight"] >= heavy and b["weight"] <= light) or (b["weight"] >= heavy and a["weight"] <= light)
		"old-allies":
			for al in GameData.duo_rules()["allies"]:
				var p: Array = al["pair"]
				if a["warriorId"] != b["warriorId"] and p.has(a["warriorId"]) and p.has(b["warriorId"]):
					return true
			return false
	push_error("Unknown team synergy: %s" % id)
	return false


static func _has_kind(x: Dictionary, kind: String) -> bool:
	for slot in x["loadout"]:
		var e = x["loadout"][slot]
		if e != null and GameData.items().has(e["id"]) and GameData.item(e["id"])["kind"] == kind:
			return true
	return false


static func _wall(x: Dictionary) -> bool:
	return _has_kind(x, "shield") and x["loadout"].get("ranged") == null


static func _bow(x: Dictionary) -> bool:
	return x["loadout"].get("ranged") != null


## The team synergies two partners' builds earn together (JS teamStatus):
## [{id, name, req, effect, active}], active ones first.
static func team_status(a: Dictionary, b: Dictionary) -> Array:
	var ctx := func(x: Dictionary) -> Dictionary:
		return {"warriorId": x["warriorId"], "loadout": x["loadout"], "weight": Fighter.total_weight(x)}
	var ca: Dictionary = ctx.call(a)
	var cb: Dictionary = ctx.call(b)
	var on: Array = []
	var off: Array = []
	for s in GameData.team_synergies():
		var e := {"id": s["id"], "name": s["name"], "req": s["req"], "effect": s["effect"], "active": _team_holds(s["id"], ca, cb)}
		(on if e["active"] else off).append(e)
	return on + off


## The ids of the team synergies two builds earn together.
static func team_synergies(a: Dictionary, b: Dictionary) -> Array:
	return team_status(a, b).filter(func(s): return s["active"]).map(func(s): return s["id"])


## A build with its team synergies alongside partner's (JS withTeam).
static func with_team(build: Dictionary, partner) -> Dictionary:
	var team: Array = team_synergies(build, partner) if partner is Dictionary else []
	if team.is_empty():
		return build
	var b := build.duplicate()
	b["team"] = team
	return b


## A round's two duels with each pair's team synergies on its builds (JS
## teamUp): a champion has no partner.
static func team_up(fights: Array) -> Array:
	var x: Dictionary = fights[0].duplicate()
	var y: Dictionary = fights[1].duplicate()
	var ox: Dictionary = x["opponent"]
	var oy: Dictionary = y["opponent"]
	var paired: bool = not ox.has("champion") and not oy.has("champion")
	var xb: Dictionary = x["build"]
	x["build"] = with_team(xb, y["build"])
	y["build"] = with_team(y["build"], xb)
	if paired:
		var nx := ox.duplicate()
		nx["build"] = with_team(ox["build"], oy["build"])
		var ny := oy.duplicate()
		ny["build"] = with_team(oy["build"], ox["build"])
		x["opponent"] = nx
		y["opponent"] = ny
	return [x, y]


## Blood a fight's side s ends with: none if they were killed.
static func blood_left(result: Dictionary, s: String) -> int:
	for e in result["events"]:
		if e["type"] == "death" and e["who"] == s and not OUT_ALIVE.has(e.get("cause")):
			return 0
	return int(result["final"][s]["blood"])


## The round's result from two fights (your side a in each): {outcome,
## score: [us, them], blood: [us, them]} (JS teamOutcome).
static func team_outcome(results: Array) -> Dictionary:
	var us := 0.0
	var them := 0.0
	for r in results:
		if r["winner"] == "a":
			us += 1
		elif r["winner"] == "b":
			them += 1
		else:
			us += 0.5
			them += 0.5
	var blood := [0, 0]
	for r in results:
		blood[0] += blood_left(r, "a")
		blood[1] += blood_left(r, "b")
	var outcome := "win" if us > them else ("loss" if us < them else ("win" if blood[0] > blood[1] else ("loss" if blood[0] < blood[1] else "draw")))
	return {"outcome": outcome, "score": [us, them], "blood": blood}


## A duel's outcome from your side.
static func outcome_of(result: Dictionary) -> String:
	return "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw")


## Fights the round's two duels and records the team's result. Returns
## {fights: [{...duo_fights entry, result, outcome}], team}.
static func play_duo_round(run: Dictionary, face := 0) -> Dictionary:
	var rules_now := Arena.fight_rules_for_run(run)
	var fights: Array = []
	for f in duo_fights(run, face):
		var result := Combat.simulate_fight(f["build"], f["opponent"]["build"], f["seed"], rules_now)
		f["result"] = result
		f["outcome"] = outcome_of(result)
		fights.append(f)
	var team := team_outcome(fights.map(func(f): return f["result"]))
	Run.record_result(run, team["outcome"], duo_summary(fights, team), fights[0]["opponent"]["build"])
	return {"fights": fights, "team": team}


## What a Duo round adds to the run's history (JS duoSummary).
static func duo_summary(fights: Array, team: Dictionary) -> Dictionary:
	var mine: Dictionary = fights[0]
	var theirs: Dictionary = fights[1]
	var duo := {
		"partner": theirs["build"]["warriorId"],
		"foe": theirs["opponent"]["warriorId"],
		"you": mine["outcome"],
		"them": theirs["outcome"],
		"blood": team["blood"],
	}
	if mine["build"].has("team"):
		duo["team"] = mine["build"]["team"].duplicate()
	return {"opponent": mine["opponent"]["warriorId"], "method": mine["result"]["method"], "ticks": mine["result"]["ticks"], "duo": duo}


# ── The relay (DUO_RULES.relay; JS duo.js) ──────────────────────────────────

## What a relay duel's winner takes into the next (JS carryOn): the blood
## and wounds the duel left side s, healed by DUO_RULES.relay.heal.
static func carry_on(build: Dictionary, result: Dictionary, s: String) -> Dictionary:
	var blood := mini(100, blood_left(result, s) + int(rules()["relay"]["heal"]))
	var wounds := {}
	var fw: Dictionary = result["final"][s]["wounds"]
	for loc in fw:
		if int(fw[loc]) > 0:
			wounds[loc] = int(fw[loc])
	var out := build.duplicate()
	out.erase("blood")
	out.erase("wounds")
	if blood < 100:
		out["blood"] = blood
	if not wounds.is_empty():
		out["wounds"] = wounds
	return out


## The relay's line-ups (JS relayLineups): {ours: [{who, build}] in order,
## theirs: [opponent]}. face 0: you lead; 1: your partner. The pair you
## meet leads with its first (a champion in their rounds).
static func relay_lineups(run: Dictionary, face := 0, pair = null, partner = null) -> Dictionary:
	if pair == null:
		pair = pair_for(run)
	if partner == null:
		partner = partner_of(run)
	var t := team_up([
		{"who": "you", "build": Run.to_build(run), "opponent": pair[0]},
		{"who": "partner", "build": partner["build"], "opponent": pair[1]},
	])
	var ours: Array = [t[1], t[0]] if face == 1 else [t[0], t[1]]
	return {"ours": ours.map(func(x): return {"who": x["who"], "build": x["build"]}), "theirs": [t[0]["opponent"], t[1]["opponent"]]}


## A relay between two line-ups (JS relay): duel after duel, the winner
## staying in, until a side has no one left. {fights: [{who, build,
## opponent, seed, result, outcome}], team: {outcome, score, blood}}.
static func relay(ours: Array, theirs: Array, seed: String, rules_now := {}) -> Dictionary:
	var fights: Array = []
	var i := 0
	var j := 0
	var a = ours[0]["build"] if not ours.is_empty() else null
	var b = theirs[0]["build"] if not theirs.is_empty() else null
	while i < ours.size() and j < theirs.size():
		var fseed := "%s:%d" % [seed, fights.size()]
		var result := Combat.simulate_fight(a, b, fseed, rules_now)
		var outcome := outcome_of(result)
		var opp: Dictionary = theirs[j].duplicate()
		opp["build"] = b
		fights.append({"who": ours[i]["who"], "build": a, "opponent": opp, "seed": fseed, "result": result, "outcome": outcome})
		if outcome != "loss":
			j += 1
			b = theirs[j]["build"] if j < theirs.size() else null
		if outcome != "win":
			i += 1
			a = ours[i]["build"] if i < ours.size() else null
		if outcome == "win":
			a = carry_on(a, result, "a")
		if outcome == "loss":
			b = carry_on(b, result, "b")
	var left_ours: Array = []
	for k in range(i, ours.size()):
		left_ours.append(a if k == i else ours[k]["build"])
	var left_theirs: Array = []
	for k in range(j, theirs.size()):
		left_theirs.append(b if k == j else theirs[k]["build"])
	var blood := [0, 0]
	for x in left_ours:
		blood[0] += int(x.get("blood", 100))
	for x in left_theirs:
		blood[1] += int(x.get("blood", 100))
	var team_result := "win" if i < ours.size() else ("loss" if j < theirs.size() else "draw")
	return {"fights": fights, "team": {"outcome": team_result, "score": [left_ours.size(), left_theirs.size()], "blood": blood}}


## A relay Duo run's round, fought (JS relayFights).
static func relay_fights(run: Dictionary, face := 0, pair = null, partner = null, rules_now = null) -> Dictionary:
	var l := relay_lineups(run, face, pair, partner)
	return relay(l["ours"], l["theirs"], "%s:fight:%d:relay" % [Rng.seed_string(run["seed"]), int(run["round"])],
		Arena.fight_rules_for_run(run) if rules_now == null else rules_now)


## Fights a relay round and records the team's result (JS playRelayRound).
static func play_relay_round(run: Dictionary, face := 0) -> Dictionary:
	var played := relay_fights(run, face)
	Run.record_result(run, played["team"]["outcome"], relay_summary(played["fights"], played["team"], run["duo"]["partner"]),
		played["fights"][0]["opponent"]["build"])
	return played


## What a relay round adds to the run's history (JS relaySummary).
static func relay_summary(fights: Array, team: Dictionary, partner: String) -> Dictionary:
	var first: Dictionary = fights[0]
	var mine = first["build"].get("team")
	if mine == null:
		for f in fights:
			if f["who"] == "you":
				mine = f["build"].get("team")
				break
	var duo := {"partner": partner, "relay": fights.map(func(f): return {"who": f["who"], "foe": f["opponent"]["warriorId"], "outcome": f["outcome"]}),
		"left": team["score"], "blood": team["blood"]}
	if mine != null:
		duo["team"] = mine.duplicate()
	return {"opponent": first["opponent"]["warriorId"], "method": first["result"]["method"], "ticks": first["result"]["ticks"], "duo": duo}


# ── Duo lobbies (server/lobbies.js): four pairs, live ───────────────────────
# JS src/engine/duo.js. A run in a Duo lobby keeps the lobby as dealt in
# run.duo.lobby: {seat, order, teams, picks, names?}. The pairs meet in a
# round robin; the home pair chooses the matchup; a seat's build is the one
# served for it this round or its bot's; run.ghosts[round] is what the
# server served: {face, builds: {seat: {id, name, code}}}.

## A run in a Duo lobby: your seat's warrior, the lobby as dealt.
static func create_lobby_run(warrior_id: String, seed_value, lobby: Dictionary) -> Dictionary:
	var run := Run.create_run(warrior_id, seed_value)
	run["duo"] = {"partner": lobby["picks"][mate_of(lobby, lobby["seat"])], "lobby": lobby.duplicate(true)}
	return run


## The pair a seat is in, by index in lobby.teams, or -1.
static func team_of(lobby: Dictionary, seat: String) -> int:
	var teams: Array = lobby["teams"]
	for i in teams.size():
		if teams[i].has(seat):
			return i
	return -1


## A seat's partner.
static func mate_of(lobby: Dictionary, seat: String) -> Variant:
	var t := team_of(lobby, seat)
	if t < 0:
		return null
	for s in lobby["teams"][t]:
		if s != seat:
			return s
	return null


## Which pairs meet in round: {pairs: {team: other}, home: {team: bool}}, or
## null in a champion's round (JS teamMeetings).
static func team_meetings(lobby: Dictionary, round: int) -> Variant:
	for r in GameData.champion_rules()["lootRounds"]:
		if int(r) == round:
			return null
	var n: int = lobby["teams"].size()
	var k := Lobby.rival_fights(round)
	var ids: Array = []
	for i in n:
		ids.append(str(i))
	var raw := PlayOn.pairings(ids, k % (n - 1))
	var flip := int(floor(float(k) / (n - 1))) % 2 == 1
	var pairs := {}
	var home := {}
	for a in raw:
		pairs[int(a)] = int(raw[a])
	for a in pairs:
		home[a] = (a < pairs[a]) != flip
	return {"pairs": pairs, "home": home}


## A round's two duels for the pair team (JS lobbyDuels): [{seats: [ours,
## theirs], seed, side}].
static func lobby_duels(lobby: Dictionary, seed_value, round: int, team: int, face := 0, champion := false) -> Array:
	var ours: Array = lobby["teams"][team]
	var seed := Rng.seed_string(seed_value)
	var order: Array = lobby["order"]
	var duel := func(u: String, v) -> Dictionary:
		if v == null:
			return {"seats": [u, null], "seed": "%s:fight:%d:%s" % [seed, round, u], "side": "a"}
		var a: String = u if order.find(u) < order.find(v) else v
		return {"seats": [u, v], "seed": "%s:fight:%d:%s" % [seed, round, a], "side": "a" if a == u else "b"}
	var m = team_meetings(lobby, round)
	var out: Array = []
	if m == null or champion:
		for u in ours:
			out.append(duel.call(u, null))
		return out
	var theirs: Array = lobby["teams"][m["pairs"][team]]
	var f := 1 if face == 1 else 0
	var home: Array = ours if m["home"][team] else theirs
	var away: Array = theirs if m["home"][team] else ours
	var foe := {home[0]: away[f], away[f]: home[0], home[1]: away[1 - f], away[1 - f]: home[1]}
	for u in ours:
		out.append(duel.call(u, foe[u]))
	return out


## A seat's bot: its warrior, drafted round after round from the seat's seed.
static func seat_bot(lobby: Dictionary, seed_value, seat: String, round: int) -> Dictionary:
	return Bot.draft_bot(lobby["picks"][seat], round, "%s:seat:%s" % [Rng.seed_string(seed_value), seat], "smart")


## A seat's build in a round: {build, served} (JS seatBuild).
static func seat_build(run: Dictionary, seat: String, round := -1) -> Dictionary:
	if round < 0:
		round = int(run["round"])
	var lobby: Dictionary = run["duo"]["lobby"]
	if seat == lobby["seat"]:
		return {"build": Run.to_build(run), "served": null}
	var ghosts = run.get("ghosts")
	var g = ghosts.get(str(round), {}).get("builds", {}).get(seat) if ghosts is Dictionary else null
	if g is Dictionary and str(g.get("code", "")) != "":
		var d := Replay.decode_build(g["code"])
		if d["ok"] and d["entry"]["build"]["warriorId"] == lobby["picks"][seat]:
			return {"build": d["entry"]["build"], "served": g}
	return {"build": seat_bot(lobby, run["seed"], seat, round)["build"], "served": null}


## The home pair's choice this round, as served (0 if none).
static func lobby_face(run: Dictionary, round := -1) -> int:
	if round < 0:
		round = int(run["round"])
	var ghosts = run.get("ghosts")
	if not ghosts is Dictionary:
		return 0
	var g = ghosts.get(str(round))
	return 1 if g is Dictionary and int(g.get("face", 0)) == 1 else 0


## The run's round in its Duo lobby, set up: [yours, your partner's] (JS
## lobbyFights).
static func lobby_fights(run: Dictionary) -> Array:
	var lobby: Dictionary = run["duo"]["lobby"]
	var round := int(run["round"])
	var team := team_of(lobby, lobby["seat"])
	var champ = Run.champion_round(run)
	var duels := lobby_duels(lobby, run["seed"], round, team, lobby_face(run), champ != null)
	var mine := 0 if duels[0]["seats"][0] == lobby["seat"] else 1
	var out: Array = []
	for i in 2:
		var d: Dictionary = duels[mine if i == 0 else 1 - mine]
		var u: String = d["seats"][0]
		var v = d["seats"][1]
		var opponent: Dictionary
		if v == null:
			# Drawn for the warrior fighting it (JS lobbyFights).
			var as_u := run.duplicate()
			as_u["warriorId"] = lobby["picks"][u]
			opponent = Bot.champion_opponent(run["seed"], round, Run.champion_round(as_u)).duplicate()
			opponent["side"] = "a"
		else:
			var b := seat_build(run, v, round)
			opponent = {"warriorId": lobby["picks"][v], "personality": "ghost" if b["served"] != null else "bot", "build": b["build"], "seat": v, "side": d["side"]}
			if b["served"] != null:
				opponent["ghost"] = {"id": b["served"].get("id"), "name": b["served"].get("name")}
		out.append({"who": "you" if i == 0 else "partner", "seat": u, "build": seat_build(run, u, round)["build"], "opponent": opponent, "seed": d["seed"]})
	return team_up(out)


## Fights the run's round in its Duo lobby and records the pair's result
## (JS playLobbyRound). Returns {fights, team}.
static func play_lobby_round(run: Dictionary) -> Dictionary:
	if is_relay(run):
		var played := lobby_relay(run)
		var r := int(run["round"])
		Run.record_result(run, played["team"]["outcome"], relay_summary(played["fights"], played["team"], run["duo"]["partner"]),
			played["fights"][0]["opponent"]["build"])
		receive_served_gift(run, r)
		return played
	var rules_now := Arena.fight_rules_for_run(run)
	var fights: Array = []
	for f in lobby_fights(run):
		var result := Bot.fight_opponent(f["build"], f["opponent"], f["seed"], rules_now)
		f["result"] = result
		f["outcome"] = outcome_of(result)
		fights.append(f)
	var team := team_outcome(fights.map(func(f): return f["result"]))
	var round := int(run["round"])
	Run.record_result(run, team["outcome"], duo_summary(fights, team), fights[0]["opponent"]["build"])
	receive_served_gift(run, round)
	return {"fights": fights, "team": team}


## A pair's lead in a relay Duo lobby's round, as served (JS lobbyLead).
static func lobby_lead(run: Dictionary, team: int, round := -1) -> int:
	if round < 0:
		round = int(run["round"])
	var gh = run.get("ghosts")
	var g = gh.get(str(round)) if gh is Dictionary else null
	var leads = g.get("leads") if g is Dictionary else null
	if not (leads is Dictionary):
		return 0
	var v = leads.get(str(team), leads.get(team))
	return 1 if v != null and int(v) == 1 else 0


## A pair's line-up in a relay lobby: [{seat, build, served}] in order.
static func _lobby_line(run: Dictionary, team: int, round: int, lead: int) -> Array:
	var seats: Array = run["duo"]["lobby"]["teams"][team]
	var bu := seat_build(run, seats[0], round)
	var bv := seat_build(run, seats[1], round)
	var line := [
		{"seat": seats[0], "served": bu["served"], "build": with_team(bu["build"], bv["build"])},
		{"seat": seats[1], "served": bv["served"], "build": with_team(bv["build"], bu["build"])},
	]
	return [line[1], line[0]] if lead == 1 else line


## In a relay Duo lobby's champion round, the champion and a second foe
## the run's pair relays against (JS lobbyChampionPair).
static func lobby_champion_pair(run: Dictionary) -> Array:
	var lobby: Dictionary = run["duo"]["lobby"]
	var round := int(run["round"])
	var team := team_of(lobby, lobby["seat"])
	var as_first := run.duplicate()
	as_first["warriorId"] = lobby["picks"][lobby["teams"][team][0]]
	var first: Dictionary = Bot.champion_opponent(run["seed"], round, Run.champion_round(as_first)).duplicate()
	first["side"] = "a"
	var second := {}
	for i in int(rules()["pairTries"]):
		second = Bot.opponent_for("%s:pair:%d%s" % [Rng.seed_string(run["seed"]), team, str(i) if i > 0 else ""], round)
		if second["warriorId"] != first["warriorId"]:
			break
	second = second.duplicate()
	second["side"] = "a"
	return [first, second]


## The run's round in a relay Duo lobby, fought, from its pair's side (JS
## lobbyRelay): {fights: [{who, seat, build, opponent, seed, result,
## outcome}], team}.
static func lobby_relay(run: Dictionary) -> Dictionary:
	var lobby: Dictionary = run["duo"]["lobby"]
	var round := int(run["round"])
	var team := team_of(lobby, lobby["seat"])
	var rules_now := Arena.fight_rules_for_run(run)
	var champ = Run.champion_round(run)
	var m = null if champ != null else team_meetings(lobby, round)
	var ours := _lobby_line(run, team, round, lobby_lead(run, team, round))
	var seed := Rng.seed_string(run["seed"])
	if m == null:
		var cr := relay(ours.map(func(x): return {"who": x["seat"], "build": x["build"]}), lobby_champion_pair(run), "%s:fight:%d:relay:c%d" % [seed, round, team], rules_now)
		for f in cr["fights"]:
			f["seat"] = f["who"]
			f["who"] = "you" if f["seat"] == lobby["seat"] else "partner"
		return cr
	var other: int = m["pairs"][team]
	var theirs := _lobby_line(run, other, round, lobby_lead(run, other, round))
	var home_team: int = team if m["home"][team] else other
	var at_home := home_team == team
	var hl: Array = ours if at_home else theirs
	var al: Array = theirs if at_home else ours
	var by_seat := {}
	for x in ours + theirs:
		by_seat[x["seat"]] = x
	var r := relay(hl.map(func(x): return {"who": x["seat"], "build": x["build"]}),
		al.map(func(x): return {"warriorId": lobby["picks"][x["seat"]], "seat": x["seat"], "build": x["build"]}),
		"%s:fight:%d:relay:%d" % [seed, round, home_team], rules_now)
	var fights: Array = []
	for f in r["fights"]:
		var mine: String = f["who"] if at_home else f["opponent"]["seat"]
		var foe: String = f["opponent"]["seat"] if at_home else f["who"]
		var result: Dictionary = f["result"] if at_home else Combat.mirror_result(f["result"])
		var x: Dictionary = by_seat[foe]
		var opp := {"warriorId": lobby["picks"][foe], "personality": "ghost" if x["served"] != null else "bot",
			"build": f["opponent"]["build"] if at_home else f["build"], "seat": foe, "side": "a" if at_home else "b"}
		if x["served"] != null:
			opp["ghost"] = {"id": x["served"].get("id"), "name": x["served"].get("name")}
		fights.append({"who": "you" if mine == lobby["seat"] else "partner", "seat": mine, "build": f["build"] if at_home else f["opponent"]["build"],
			"opponent": opp, "seed": f["seed"], "result": result, "outcome": outcome_of(result)})
	var t: Dictionary = r["team"]
	if at_home:
		return {"fights": fights, "team": t}
	var flip := {"win": "loss", "loss": "win", "draw": "draw"}
	return {"fights": fights, "team": {"outcome": flip[t["outcome"]], "score": [t["score"][1], t["score"][0]], "blood": [t["blood"][1], t["blood"][0]]}}


## Your partner's gift sent in round (served with it in a Duo lobby)
## arrives after its fights (JS receiveServedGift).
static func receive_served_gift(run: Dictionary, round: int) -> void:
	var gh = run.get("ghosts")
	var g = gh.get(str(round), {}).get("gift") if gh is Dictionary and gh.get(str(round)) is Dictionary else null
	if g != null and run["status"] == "shopping":
		Run.receive_gift(run, g, run["duo"]["partner"])
