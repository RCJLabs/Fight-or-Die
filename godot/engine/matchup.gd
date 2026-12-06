class_name Matchup
extends RefCounted
## Port of src/engine/matchup.js: "settle the debate" by running the same
## matchup many times and aggregating. Seeds are "<seed>:<i>", so any single
## fight can be replayed exactly. Gate: tests/golden/matchups.json.


## JS buildValue(build): what the build would cost to buy, counting upgrades.
static func build_value(build: Dictionary) -> int:
	var gold := 0
	var loadout: Dictionary = build["loadout"]
	for slot in loadout:
		var e = loadout[slot]
		if e != null:
			gold += int(GameData.item(e["id"])["cost"]) * int(e["q"])
	for p in build["perks"]:
		gold += int(GameData.item(p)["cost"])
	for r in build.get("relics", []):
		gold += int(GameData.item(r)["cost"])
	return gold


## Equal-budget matchup: every fight uses a fresh pair of bot drafts from the
## same round, so the result reflects the warrior, not one particular kit.
## opts: {n = 1000, round = 6, seed = "drafted"}.
static func run_drafted_matchup(warrior_a: String, warrior_b: String, opts := {}) -> Dictionary:
	var job := drafted_job(warrior_a, warrior_b, opts)
	if job == null:
		return {}
	job.step(job.n)
	return job.result()


## Same two builds every fight. opts: {n = 1000, seed = "matchup", maxTicks?, startBand?}.
static func run_matchup(build_a: Dictionary, build_b: Dictionary, opts := {}) -> Dictionary:
	var job := matchup_job(build_a, build_b, opts)
	job.step(job.n)
	return job.result()


## run_drafted_matchup as a MatchupJob, to run in slices. Null for an unknown warrior.
static func drafted_job(warrior_a: String, warrior_b: String, opts := {}) -> MatchupJob:
	if not GameData.warriors().has(warrior_a) or not GameData.warriors().has(warrior_b):
		push_error("Unknown warrior")
		return null
	var round := int(opts.get("round", 6))
	var seed_s := Rng.seed_string(opts.get("seed", "drafted"))
	var builds_for := func(i: int) -> Array:
		return [
			Bot.draft_bot(warrior_a, round, "%s:%d:A" % [seed_s, i])["build"],
			Bot.draft_bot(warrior_b, round, "%s:%d:B" % [seed_s, i])["build"],
		]
	return MatchupJob.new(int(opts.get("n", 1000)), seed_s, builds_for)


## run_matchup as a MatchupJob, to run in slices.
static func matchup_job(build_a: Dictionary, build_b: Dictionary, opts := {}) -> MatchupJob:
	var fight_opts := {}
	for k in ["maxTicks", "startBand"]:
		if opts.get(k) != null:
			fight_opts[k] = opts[k]
	var builds_for := func(_i: int) -> Array:
		return [build_a, build_b]
	return MatchupJob.new(int(opts.get("n", 1000)), Rng.seed_string(opts.get("seed", "matchup")), builds_for, fight_opts)


## A debate (matchup.js runDebate) as a MatchupJob. Each side is
## {from: "kit", warrior} | {from: "drafts", warrior} | {from: "build", build, name?};
## spec: {a, b, round = 6, arena = null, n = 1000, seed = "debate"}.
## Null for an unknown warrior, side or arena.
static func debate_job(spec: Dictionary) -> MatchupJob:
	var round := int(spec.get("round", 6))
	var seed_s := Rng.seed_string(spec.get("seed", "debate"))
	var arena = spec.get("arena")
	if arena != null and not GameData.arenas().has(arena):
		push_error("Unknown arena %s" % arena)
		return null
	var fa = _side_fn(spec["a"], "A", round, seed_s)
	var fb = _side_fn(spec["b"], "B", round, seed_s)
	if fa == null or fb == null:
		return null
	var builds_for := func(i: int) -> Array:
		return [fa.call(i), fb.call(i)]
	return MatchupJob.new(int(spec.get("n", 1000)), seed_s, builds_for, {"arena": arena} if arena != null else {})


## run_debate: debate_job run to the end.
static func run_debate(spec: Dictionary) -> Dictionary:
	var job := debate_job(spec)
	if job == null:
		return {}
	job.step(job.n)
	return job.result()


static func _side_fn(side: Dictionary, tag: String, round: int, seed_s: String) -> Variant:
	var from: String = side.get("from", "")
	if from == "build":
		var build: Dictionary = side["build"]
		return func(_i: int) -> Dictionary: return build
	var w: String = side.get("warrior", "")
	if not GameData.warriors().has(w):
		push_error("Unknown warrior")
		return null
	if from == "kit":
		var kit := Builds.iconic_build(w)
		return func(_i: int) -> Dictionary: return kit
	if from == "drafts":
		return func(i: int) -> Dictionary: return Bot.draft_bot(w, round, "%s:%d:%s" % [seed_s, i, tag])["build"]
	push_error("Unknown side %s" % from)
	return null


## The warrior a debate side fights as.
static func side_warrior(side: Dictionary) -> String:
	return side["build"]["warriorId"] if side["from"] == "build" else side["warrior"]


## matchup.js verdict(result): {leader: "a" | "b" | null, pct (side a's
## share of decided fights, 0–100), margin (the 95% interval, in points)}.
static func verdict(result: Dictionary) -> Dictionary:
	var decided: int = int(result["wins"]["a"]) + int(result["wins"]["b"])
	if decided == 0:
		return {"leader": null, "pct": 50.0, "margin": 0.0}
	var p := float(result["wins"]["a"]) / decided
	var margin := 196.0 * sqrt(p * (1.0 - p) / decided)
	var lead := absf(p * 100.0 - 50.0)
	var leader = null
	if lead > margin and lead > 0:
		leader = "a" if p > 0.5 else "b"
	return {"leader": leader, "pct": p * 100.0, "margin": margin}
