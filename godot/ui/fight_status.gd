class_name FightStatus
extends RefCounted
## What ails each fighter at a tick of a fight, read from its events (so
## nothing about it is in the rules): for the status icons on the fight
## screen's bars (StatusIcons).
##
##   reel     loses the next action (staggered, knocked down, netted, thrown),
##            shown on the tick it happened
##   bleed    blood lost to bleeding this tick (n)
##   arm      an arm disabled (arms wound level 3)
##   leg      a leg crippled (legs wound level 3)
##   shots    out of shots: the ranged weapon is spent
##   winded   exhausted: stamina under Formulas.EXHAUSTED_BELOW
##   shields  shields left where they wear out (the holmgang): n, 0 once
##            the last is split
##   crowd    the crowd's favor (the munus): n, and with: at the line that
##            spares the beaten (missio) or over
##
## Each is {kind, n, text}.

const REEL := {"stunned": "Staggered", "knockedDown": "Knocked down", "entangled": "Caught in the net", "thrown": "Thrown"}


## {t: {"a": [...], "b": [...]}} for every tick of the result.
static func all(result: Dictionary) -> Dictionary:
	var ticks: Array = result["events"].filter(func(e): return e["type"] == "tick")
	var out := {}
	var wounds := {"a": {}, "b": {}}
	var spent := {"a": false, "b": false}
	var by_t := {}
	for e in result["events"]:
		if e["type"] == "attack":
			if not by_t.has(int(e["t"])):
				by_t[int(e["t"])] = []
			by_t[int(e["t"])].append(e)
	var prev := {"a": 100.0, "b": 100.0}
	# The favor that spares the beaten, where a crowd watches (the munus).
	var custom = result.get("custom")
	var missio := int(GameData.customs()[custom].get("missio", 0)) if custom != null and GameData.customs().has(custom) else 0
	for tick in ticks:
		var t := int(tick["t"])
		var hit := {"a": 0.0, "b": 0.0}
		var reel := {"a": "", "b": ""}
		for e in by_t.get(t, []):
			var def: String = "b" if e["who"] == "a" else "a"
			hit[def] += float(e.get("dmg", 0))
			if e.get("woundLevel") != null and e.get("loc") != null:
				wounds[def][e["loc"]] = maxi(int(wounds[def].get(e["loc"], 0)), int(e["woundLevel"]))
			if e.get("lastShot", false):
				spent[e["who"]] = true
			for k in REEL:
				if e.get(k, false):
					reel[def] = REEL[k]
		var at := {}
		for side in ["a", "b"]:
			var s: Dictionary = tick[side]
			var list: Array = []
			if s.get("dead", false):
				at[side] = list
				prev[side] = float(s["blood"])
				continue
			if s.get("favor") != null:
				var fv := int(s["favor"])
				list.append({"kind": "crowd", "n": fv, "with": fv >= missio, "text":
					("The crowd is with them: favor %d. Beaten, they would be spared (missio)." % fv) if fv >= missio
					else ("The crowd’s favor: %d of the %d that spares the beaten (missio). Blood drawn and blows swung up close win it;"
						+ " stepping back and guarding lose it.") % [fv, missio]})
			if s.get("shields") != null:
				var n := int(s["shields"])
				list.append({"kind": "shields", "n": n, "text": ("Shields: %d left. Each splits under the blows it stops." % n) if n > 0
					else "No shield left: the last one is split."})
			if reel[side] != "":
				list.append({"kind": "reel", "n": 0, "text": "%s: loses the next action." % reel[side]})
			var bled := roundi(prev[side] - float(s["blood"]) - hit[side])
			if bled > 0:
				list.append({"kind": "bleed", "n": bled, "text": "Bleeding: %d blood this tick." % bled})
			if int(wounds[side].get("arms", 0)) >= 3:
				list.append({"kind": "arm", "n": 0, "text": "Arm disabled: weaker, less accurate blows."})
			if int(wounds[side].get("legs", 0)) >= 3:
				list.append({"kind": "leg", "n": 0, "text": "Leg crippled: slower on their feet, easier to hit."})
			if spent[side]:
				list.append({"kind": "shots", "n": 0, "text": "Out of shots: the missile weapon is spent."})
			if float(s["stamina"]) < Formulas.EXHAUSTED_BELOW:
				list.append({"kind": "winded", "n": 0, "text": "Exhausted: weaker, less accurate blows and slower feet until their stamina recovers."})
			at[side] = list
			prev[side] = float(s["blood"])
		out[t] = at
	return out
