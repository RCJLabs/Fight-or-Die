class_name Commentary
extends RefCounted
## Fight commentary: a line of play-by-play over the stage at the fight's
## big moments (first blood, a knockdown, a shield split, a comeback, the
## end), picked from the fight's events before it plays. A few lines a
## fight, never two on top of each other; the end always gets one.
## Settings: commentary on or off. UI layer: the fight isn't changed.

## Ticks between two lines, unless the later one ends the fight.
const GAP := 4
## Lines a fight, the end's included.
const MOST := 9
## A blow this heavy is worth a line.
const BIG := 16

const LOCS := {"head": "head", "torso": "body", "arms": "arm", "legs": "leg"}

## The lines by moment. {x}: who did it; {y}: to whom; {weapon}, {armor},
## {loc}. A list gives variants.
const SAY := {
	"open": ["{x} against {y}. Here we go.", "{x} and {y} square up.", "{x} faces {y}. Let's see what the gear can do."],
	"first_blood": ["First blood to {x}!", "{x} draws first blood.", "{x} strikes first, and it tells."],
	"knockdown": ["{y} goes down!", "{x} knocks {y} off their feet!"],
	"thrown": ["{x} throws {y} in the clinch!", "Into the clinch, and {y} hits the ground!"],
	# Horses (src/data/mounts.js).
	"charge": ["{x} charges!", "Here comes {x}, at the gallop!", "{x} spurs the horse in!"],
	"braced": ["{y} braces the {weapon}, and the horse shies! {x} is thrown.", "The horse balks at {y}'s {weapon}: {x} hits the dirt!"],
	"ridden_down": ["{x} rides {y} down!", "The charge bowls {y} over!"],
	"entangled": ["{y} is caught in the net!", "{x} has {y} tangled up!"],
	"stunned": ["A ringing blow to the head! {y} is reeling.", "{y} took that one on the helmet, and felt it."],
	"split": ["{y}'s shield splits!", "There goes {y}'s shield!"],
	"big": ["A huge blow from {x}'s {weapon}!", "{x} lands a heavy one to the {loc}!", "What a hit from {x}!"],
	"gap": ["{x} finds a gap in the {armor}!", "Through the {armor}! {x} found the gap."],
	"proof": ["The {armor} stops it cold!", "{y}'s {armor} turns the shot!"],
	"riposte": ["{x} parries and answers!", "A riposte from {x}!"],
	"misfire": ["{x}'s {weapon} misfires!", "Click. Nothing. {x}'s {weapon} won't fire."],
	"switch": ["{x} changes the plan.", "Plan B for {x}."],
	"exhausted": ["{x} is running out of breath.", "{x} is spent. Heavy arms now."],
	"trouble": ["{x} is in real trouble now.", "{x} can't take much more of this."],
	"turnaround": ["What a turnaround! {x} is on top now.", "{x} has turned this around!"],
	"killed": ["{y} falls! {x} wins it.", "That's it! {y} is down for good."],
	"bled out": ["{y} bleeds out. It's {x}'s fight.", "{y} can't stand any more. {x} wins."],
	"yielded": ["{y} yields! {x} takes it.", "{y} lowers their weapon. It's over."],
	"first blood_end": ["The first real wound decides it: {x} wins.", "Blood drawn, and the fight goes to {x}."],
	"missio": ["{y} appeals, and the crowd spares them.", "The crowd lets {y} live. {x} takes it."],
	"iugula": ["{y} appeals, and the crowd calls for the end.", "No mercy from the crowd for {y}."],
	"mutual": ["Both of them fall!", "They fall together! Nobody wins this one."],
	"decision": ["Time! {x} takes it on points.", "Neither falls. The fight goes to {x} on points."],
	"draw": ["Time, and nothing to choose between them. A draw.", "Neither gives an inch. It's a draw."],
}

## How much a moment matters when two want the same moment.
const WEIGHT := {"end": 5, "knockdown": 4, "thrown": 4, "braced": 4, "ridden_down": 4, "charge": 3, "entangled": 4, "split": 4, "first_blood": 4, "turnaround": 4,
	"stunned": 3, "trouble": 3, "gap": 3, "proof": 3, "misfire": 3, "big": 2, "riposte": 2, "exhausted": 2, "switch": 2, "open": 1}


## The fight's lines: [{t, text, kind}], in order. result: a fight's result
## (Combat.simulate_fight), its names and events.
static func lines(result: Dictionary) -> Array:
	var names: Dictionary = {}
	var given = result.get("names")
	for s in ["a", "b"]:
		var n: String = str(given[s]) if given is Dictionary and given.get(s) != null else "the " + GameData.warrior(result["builds"][s]["warriorId"])["name"]
		# "Your Viking" reads "your Viking" in a sentence (capitals come after).
		names[s] = "your " + n.substr(5) if n.begins_with("Your ") else n
	var other := {"a": "b", "b": "a"}
	var seed := str(result.get("seed", ""))
	var events: Array = result.get("events", [])
	var cands: Array = []
	var last_t := 0
	for e in events:
		if e["type"] == "tick":
			last_t = int(e["t"])
	var first_tick := -1
	var drawn := false
	var low := {"a": false, "b": false}
	var spent := {"a": false, "b": false}
	var lead := ""
	var deaths := []
	for e in events:
		var t := int(e["t"])
		var who := str(e.get("who", ""))
		var ctx := {"x": names.get(who, ""), "y": names.get(other.get(who, ""), "")}
		match str(e["type"]):
			"tick":
				if first_tick < 0:
					first_tick = t
					cands.append(_cand(t, "open", {"x": names["a"], "y": names["b"]}, seed))
				# Who's ahead on blood, by a lot: a turnaround when that flips.
				var ba := int(e["a"]["blood"])
				var bb := int(e["b"]["blood"])
				var now := "a" if ba - bb >= 25 else ("b" if bb - ba >= 25 else "")
				if now != "" and lead != "" and now != lead:
					cands.append(_cand(t, "turnaround", {"x": names[now]}, seed))
				if now != "":
					lead = now
				for s in ["a", "b"]:
					if not low[s] and int(e[s]["blood"]) > 0 and int(e[s]["blood"]) < 25 and not e[s].get("dead", false):
						low[s] = true
						cands.append(_cand(t, "trouble", {"x": names[s]}, seed))
			"attack":
				var w = GameData.items().get(str(e.get("weapon", "")))
				ctx["weapon"] = w["name"] if w != null else "weapon"
				var armor = GameData.items().get(str(e.get("armor", "")))
				ctx["armor"] = armor["name"] if armor != null else "armor"
				ctx["loc"] = LOCS.get(str(e.get("loc", "")), "body")
				var dmg := int(e.get("dmg", 0))
				if e.get("outcome") == "misfire":
					cands.append(_cand(t, "misfire", ctx, seed))
				elif e.get("split", false):
					cands.append(_cand(t, "split", ctx, seed))
				elif e.get("proof", false):
					cands.append(_cand(t, "proof", ctx, seed))
				if dmg >= 6 and not drawn:
					drawn = true
					cands.append(_cand(t, "first_blood", ctx, seed))
				if e.get("knockedDown", false):
					cands.append(_cand(t, "ridden_down" if e.get("charge", false) else "knockdown", ctx, seed))
				elif e.get("thrown", false):
					cands.append(_cand(t, "thrown", ctx, seed))
				elif e.get("entangled", false):
					cands.append(_cand(t, "entangled", ctx, seed))
				elif e.get("stunned", false):
					cands.append(_cand(t, "stunned", ctx, seed))
				if e.get("outcome") == "gap" and dmg >= 10:
					cands.append(_cand(t, "gap", ctx, seed))
				elif e.get("riposte", false) and dmg >= 8:
					cands.append(_cand(t, "riposte", ctx, seed))
				elif dmg >= BIG:
					cands.append(_cand(t, "big", ctx, seed))
			"charge":
				if e.get("braced", false):
					var pole = GameData.items().get(str(e.get("by", "")))
					ctx["weapon"] = pole["name"] if pole != null else "spear"
					cands.append(_cand(t, "braced", ctx, seed))
				else:
					cands.append(_cand(t, "charge", ctx, seed))
			"exhausted":
				if not spent[who]:
					spent[who] = true
					cands.append(_cand(t, "exhausted", ctx, seed))
			"switch":
				cands.append(_cand(t, "switch", ctx, seed))
			"death":
				deaths.append(e)
			"end":
				var winner = e.get("winner")
				var method := str(e.get("method", ""))
				var key := method
				var wctx := {}
				if winner == "a" or winner == "b":
					wctx = {"x": names[winner], "y": names[other[winner]]}
				if method == "decision":
					key = "decision" if not wctx.is_empty() else "draw"
				elif method == "first blood":
					key = "first blood_end"
				elif method == "mutual" or (deaths.size() >= 2 and wctx.is_empty()):
					key = "mutual"
				elif wctx.is_empty():
					key = "draw"
				if not SAY.has(key):
					key = "killed"
				var c := _cand(mini(t, last_t), key, wctx, seed)
				c["kind"] = "end"
				cands.append(c)
	return _pick(cands)


## A candidate line: {t, kind, text}.
static func _cand(t: int, kind: String, ctx: Dictionary, seed: String) -> Dictionary:
	var say = SAY[kind]
	var text: String = say[absi(hash("%s|%d|%s" % [seed, t, kind])) % say.size()] if say is Array else str(say)
	for k in ctx:
		text = text.replace("{%s}" % k, str(ctx[k]))
	return {"t": t, "kind": kind, "text": sentences(text)}


## Each sentence starts with a capital.
static func sentences(text: String) -> String:
	var out := ""
	var cap := true
	for i in text.length():
		var ch := text[i]
		out += ch.to_upper() if cap and ch != " " else ch
		if ch != " ":
			cap = ch in [".", "!", "?"]
	return out


## The lines to say: the weightiest first, none within GAP ticks of another
## (the end excepted), at most MOST; then in order.
static func _pick(cands: Array) -> Array:
	var order := cands.duplicate()
	order.sort_custom(func(x, y):
		var wx: int = WEIGHT.get(x["kind"], 2)
		var wy: int = WEIGHT.get(y["kind"], 2)
		return wx > wy if wx != wy else int(x["t"]) < int(y["t"]))
	var kept: Array = []
	for c in order:
		if kept.size() >= MOST:
			break
		var clash := false
		if c["kind"] != "end":
			for k in kept:
				var d := int(c["t"]) - int(k["t"])
				# Not on the end's heels, nor near another line.
				if (k["kind"] == "end" and d > -2) or (k["kind"] != "end" and absi(d) < GAP):
					clash = true
		if not clash:
			kept.append(c)
	kept.sort_custom(func(x, y): return int(x["t"]) < int(y["t"]))
	return kept
