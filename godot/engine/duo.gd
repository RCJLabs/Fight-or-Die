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


## A Duo run: you as warrior_id, with partner (another warrior).
static func create_duo_run(warrior_id: String, partner: String, seed_value, kit = null) -> Dictionary:
	assert(partner != warrior_id and GameData.warrior_ids().has(partner), "bad partner %s" % partner)
	var run := Run.create_run(warrior_id, seed_value, null, 0, null, kit)
	run["duo"] = {"partner": partner}
	return run


## Your partner this round: {warriorId, personality, build}.
static func partner_of(run: Dictionary) -> Dictionary:
	return Bot.draft_bot(run["duo"]["partner"], int(run["round"]), "%s:partner" % Rng.seed_string(run["seed"]), rules()["partner"])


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


## Whether you choose your foe this round: not against a champion.
static func can_choose(run: Dictionary) -> bool:
	return Run.champion_round(run) == null


## The round's two duels, set up: [yours, your partner's], each {who,
## build, opponent, seed}. face: the pair's index of the foe you face.
static func duo_fights(run: Dictionary, face := 0, pair = null, partner = null) -> Array:
	if pair == null:
		pair = pair_for(run)
	if partner == null:
		partner = partner_of(run)
	var f := 1 if can_choose(run) and face == 1 else 0
	var seed := "%s:fight:%d" % [Rng.seed_string(run["seed"]), int(run["round"])]
	return [
		{"who": "you", "build": Run.to_build(run), "opponent": pair[f], "seed": seed},
		{"who": "partner", "build": partner["build"], "opponent": pair[1 - f], "seed": seed + ":partner"},
	]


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
	return {
		"opponent": mine["opponent"]["warriorId"],
		"method": mine["result"]["method"],
		"ticks": mine["result"]["ticks"],
		"duo": {
			"partner": theirs["build"]["warriorId"],
			"foe": theirs["opponent"]["warriorId"],
			"you": mine["outcome"],
			"them": theirs["outcome"],
			"blood": team["blood"],
		},
	}
