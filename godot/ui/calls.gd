class_name Calls
extends RefCounted
## Pick the winner: while you watch a lobby (the solo lobby playing on, or
## a live lobby after your run), a fight whose result is still hidden can
## be called: who wins, and if you like how. A call is scored when its
## result shows (watched, or the round's results shown), and kept in your
## stats (stats.calls: made, right, hows, streak, best), which save sync
## carries. UI layer only: a call changes no run.

## How a fight can end, as a call offers it: the usual three, and the
## run twist's duel custom's own (data/customs.js) when it has one.
const HOW_LABELS := {"killed": "A kill", "bled out": "Bleeds out", "decision": "On points",
	"yielded": "Yields", "first blood": "First blood", "missio": "Spared", "iugula": "Iugula!"}
const CUSTOM_HOWS := {"trial": ["yielded"], "first-blood": ["first blood"], "munus": ["missio", "iugula"]}


## The ways a fight can end that a call offers, for a run's twist.
static func hows(mutator) -> Array:
	var out: Array = ["killed", "bled out", "decision"]
	var custom = Arena.custom_for(Run.mutator_id(mutator))
	if custom != null:
		out.append_array(CUSTOM_HOWS.get(custom, []))
	return out


static func empty() -> Dictionary:
	return {"made": 0, "right": 0, "hows": 0, "streak": 0, "best": 0}


## Your calls so far (stats.calls), cleaned up.
static func of(stats: Dictionary) -> Dictionary:
	var c = stats.get("calls")
	var out := empty()
	if c is Dictionary:
		for k in out:
			out[k] = maxi(0, int(c.get(k, 0)))
	return out


## Scores a call against the fight's result: {right, how} (how: the method
## too, when one was called and the winner was right).
static func judge(call: Dictionary, outcome: String, method) -> Dictionary:
	var right: bool = (call["w"] == "a" and outcome == "win") or (call["w"] == "b" and outcome == "loss")
	var how: bool = right and str(call.get("how", "")) != "" and call["how"] == str(method)
	return {"right": right, "how": how}


## Counts a scored call in your stats.
static func count(stats: Dictionary, verdict: Dictionary) -> void:
	var c := of(stats)
	c["made"] += 1
	if verdict["right"]:
		c["right"] += 1
		c["streak"] += 1
		c["best"] = maxi(c["best"], c["streak"])
	else:
		c["streak"] = 0
	if verdict["how"]:
		c["hows"] += 1
	stats["calls"] = c


## Two devices' calls together (PlayerStats.merge): the higher of each.
static func merge(mine: Dictionary, theirs: Dictionary) -> Dictionary:
	var a := of(mine)
	var b := of(theirs)
	var out := empty()
	for k in out:
		out[k] = maxi(a[k], b[k])
	return out


## "7 of 10 called right · 2 hows · a streak of 3 (best 5)", or "" before any.
static func summary(stats: Dictionary) -> String:
	var c := of(stats)
	if c["made"] == 0:
		return ""
	var bits: Array = ["%d of %d called right" % [c["right"], c["made"]]]
	if c["hows"] > 0:
		bits.append("%d how%s too" % [c["hows"], "" if c["hows"] == 1 else "s"])
	if c["streak"] > 1:
		bits.append("a streak of %d" % c["streak"])
	if c["best"] > 1:
		bits.append("best streak %d" % c["best"])
	return " · ".join(bits)
