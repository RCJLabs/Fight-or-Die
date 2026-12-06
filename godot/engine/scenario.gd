class_name Scenario
extends RefCounted
## Port of src/engine/scenario.js: historical scenarios (GameData.scenarios).
## Your build and the foe's for each fight of a ladder, the fight, and the
## stars a log earns. A log is fight i's attempts in order:
## [{won, blood, ticks, picks, tactics}].


static func by_id(id: String):
	for s in GameData.scenarios():
		if s["id"] == id:
			return s
	return null


## Each choice's first option.
static func default_picks(scn: Dictionary) -> Dictionary:
	var out := {}
	for slot in scn.get("choices", {}):
		out[slot] = scn["choices"][slot][0]
	return out


## Picks with anything not on offer put back to the default.
static func clean_picks(scn: Dictionary, picks) -> Dictionary:
	var out := default_picks(scn)
	if picks is Dictionary:
		for slot in scn.get("choices", {}):
			if picks.has(slot) and scn["choices"][slot].has(picks[slot]):
				out[slot] = picks[slot]
	return out


static func clean_tactics(tactics) -> Dictionary:
	var out: Dictionary = GameData.default_tactics().duplicate()
	var opts := GameData.tactic_options()
	if tactics is Dictionary:
		for key in opts:
			if opts[key].any(func(o): return o["id"] == tactics.get(key)):
				out[key] = tactics[key]
	return out


static func build(scn: Dictionary, picks, tactics) -> Dictionary:
	var loadout := Builds.empty_loadout()
	for slot in scn["kit"]:
		loadout[slot] = {"id": scn["kit"][slot], "q": 1}
	var p := clean_picks(scn, picks)
	for slot in p:
		loadout[slot] = {"id": p[slot], "q": 1} if p[slot] != null else null
	return {"warriorId": scn["warriorId"], "loadout": loadout, "perks": scn.get("perks", []).duplicate(), "relics": [],
		"tactics": clean_tactics(tactics)}


## The foe's build in fight i: a kit entry is an id, or [id, quality].
static func foe_build(scn: Dictionary, i: int) -> Dictionary:
	var f: Dictionary = scn["fights"][i]
	var loadout := Builds.empty_loadout()
	for slot in f["kit"]:
		var e = f["kit"][slot]
		loadout[slot] = {"id": e[0], "q": int(e[1])} if e is Array else {"id": e, "q": 1}
	var tactics: Dictionary = GameData.default_tactics().duplicate()
	tactics.merge(f.get("tactics", {}), true)
	return {"warriorId": f["warriorId"], "loadout": loadout, "perks": f.get("perks", []).duplicate(),
		"relics": f.get("relics", []).duplicate(), "tactics": tactics}


static func seed_of(scn: Dictionary, i: int, attempt: int) -> String:
	return "scenario:%s:%d:%d" % [scn["id"], i, attempt]


## Fights fight i (attempt counts from 0): {result, entry}.
static func fight(scn: Dictionary, i: int, picks, tactics, attempt: int, names = null) -> Dictionary:
	var you := build(scn, picks, tactics)
	var opts := {"arena": scn["fights"][i].get("arena")}
	if names != null:
		opts["names"] = names
	var result := Combat.simulate_fight(you, foe_build(scn, i), seed_of(scn, i, attempt), opts)
	return {"result": result, "entry": {"won": result["winner"] == "a", "blood": int(result["final"]["a"]["blood"]),
		"ticks": int(result["ticks"]), "picks": clean_picks(scn, picks), "tactics": clean_tactics(tactics)}}


static func _win_of(attempts) -> Variant:
	if attempts is Array:
		for a in attempts:
			if a.get("won", false):
				return a
	return null


## {stars, done, flawless, goal}. The goal counts once the ladder is done.
static func stars(scn: Dictionary, log) -> Dictionary:
	var n: int = scn["fights"].size()
	var wins: Array = []
	for i in n:
		wins.append(_win_of(log[i] if log is Array and i < log.size() else null))
	var done := wins.all(func(w): return w != null)
	var flawless := done
	if done:
		for i in n:
			if log[i].is_empty() or not log[i][0].get("won", false):
				flawless = false
	var goal := false
	if done:
		var g: Dictionary = scn["goal"]
		var last: Dictionary = wins[n - 1]
		match g["kind"]:
			"tactic":
				goal = wins.all(func(w): return w.get("tactics", {}).get(g["key"]) == g["value"])
			"blood":
				goal = wins.all(func(w): return float(w["blood"]) >= float(g["min"]))
			"without":
				goal = last.get("picks", {}).get(g["slot"]) == null
			"ticks":
				goal = float(last["ticks"]) <= float(g["max"])
	return {"stars": (1 if done else 0) + (1 if flawless else 0) + (1 if goal else 0), "done": done, "flawless": flawless, "goal": goal}
