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
