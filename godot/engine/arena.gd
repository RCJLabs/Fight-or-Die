class_name Arena
extends RefCounted
## Port of src/engine/arena.js: which battlefield a round is fought on.
## Drawn from its own rng stream (the run seed and the round), so arenas
## never shift any other random draw. Round 1 is always the open field. A
## run mutator with an arena fights every round there.


static func arena_for(seed_value, round: int, mutator = null) -> String:
	if mutator != null and GameData.mutators().has(mutator):
		var forced = GameData.mutators()[mutator]["effect"].get("arena")
		if forced != null:
			return forced
	if round <= 1:
		return "open-field"
	var rng := Rng.new("%s:arena:%d" % [Rng.seed_string(seed_value), round])
	var entries: Array = []
	for id in GameData.arena_ids():
		entries.append([id, float(GameData.arenas()[id]["weight"])])
	return rng.weighted(entries)


## The arena of a run's current round.
static func arena_for_run(run: Dictionary) -> String:
	return arena_for(run["seed"], int(run["round"]), run.get("mutator"))


## The duel custom (src/data/customs.js) a mutator's fights are fought by,
## or null (JS customFor).
static func custom_for(mutator) -> Variant:
	if not (mutator is String) or not GameData.mutators().has(mutator):
		return null
	return GameData.mutators()[mutator]["effect"].get("custom")


## What a run's current round is fought by, as simulate_fight's opts: its
## battlefield, and its mutator's duel custom if it has one (JS
## fightRulesForRun).
static func fight_rules_for_run(run: Dictionary) -> Dictionary:
	var out := {"arena": arena_for_run(run)}
	var custom = custom_for(run.get("mutator"))
	if custom != null:
		out["custom"] = custom
	return out
