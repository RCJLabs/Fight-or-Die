class_name Contracts
extends RefCounted
## Run contracts (GameData.contracts(), src/data/contracts.js): one optional
## goal a run, drawn from its seed, paid in mastery XP when the run ends
## (Main._record_run adds it to the warrior's record as contractXp, which
## Mastery.xp counts). Checked from the run's history and log, so nothing
## about them is in the run or the rules.


## The run's contract, or {} for none (a run without a log can't draw the
## no-reroll one; the rest suit every run).
static func for_run(run: Dictionary) -> Dictionary:
	if run == null or run.is_empty():
		return {}
	var pool: Array = GameData.contracts().filter(func(c): return c["check"] != "noReroll" or run.get("log") is Array)
	if pool.is_empty():
		return {}
	return Rng.new("%s:contract" % Rng.seed_string(run["seed"])).pick(pool)


## How the contract stands: {done, broken, progress}. done: met (paid when
## the run ends); broken: it can't be met any more. progress: a short line,
## like "3/5 wins" or "broken: a fight with a missile weapon".
static func status(c: Dictionary, run: Dictionary) -> Dictionary:
	var over: bool = run["status"] != "shopping"
	var need := int(c.get("wins", 0))
	match c["check"]:
		"streak":
			var best := 0
			var now := 0
			for h in run["history"]:
				now = now + 1 if h["outcome"] == "win" else 0
				best = maxi(best, now)
			var n := int(c["streak"])
			if best >= n:
				return _st(true, false, "done")
			return _st(false, over, "best streak %d/%d" % [best, n] if not over else "missed")
		"iconic":
			var kit: Dictionary = GameData.warrior(run["warriorId"])["iconicKit"]
			var held := 0
			for slot in kit:
				var e = run["loadout"].get(slot)
				if e != null and e["id"] == kit[slot]:
					held += 1
			var wins := int(run["wins"])
			var text := "%d/%d pieces held · %d/%d wins" % [held, kit.size(), mini(wins, need), need]
			if over:
				var ok: bool = held == kit.size() and wins >= need
				return _st(ok, not ok, "done" if ok else "missed")
			return _st(false, false, text)
		"noReroll":
			var wins := 0
			for op in run.get("log", []):
				if wins >= need:
					break
				if op[0] == "reroll":
					return _st(false, true, "broken: a reroll")
				if op[0] == "fight" and op.size() > 1 and op[1] == "win":
					wins += 1
			if wins >= need:
				return _st(true, false, "done")
			return _st(false, over, "%d/%d wins" % [wins, need] if not over else "missed")
	# melee, plain, losses: through the history, until the wins.
	var wins := 0
	var lost := 0
	for h in run["history"]:
		if wins >= need:
			break
		var why := ""
		if c["check"] == "melee" and h.get("style") == "ranged":
			why = "a fight with a missile weapon"
		elif c["check"] == "plain" and (h.get("order") != null or h.get("supplies") != null):
			why = "a fight with an order or supplies"
		if h["outcome"] == "loss":
			lost += 1
			if c["check"] == "losses" and lost > int(c["maxLosses"]):
				why = "%d lives lost" % lost
		if why != "":
			return _st(false, true, "broken: " + why)
		if h["outcome"] == "win":
			wins += 1
	if wins >= need:
		return _st(true, false, "done")
	return _st(false, over, "%d/%d wins" % [wins, need] if not over else "missed")


static func _st(done: bool, broken: bool, progress: String) -> Dictionary:
	return {"done": done, "broken": broken, "progress": progress}
