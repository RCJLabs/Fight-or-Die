class_name Report
extends RefCounted
## Port of src/engine/report.js: a fight result as text, the play-by-play
## log and the breakdown of why it went the way it did. In an auto-battler
## the breakdown is the player's only feedback on their build.
## Gate: tests/golden/text.json (kind "fight").
##
## `result` is Combat.fight_result's Dictionary (or one loaded from JSON).

const SEV_WORDS := ["a glancing blow", "a wound", "a serious wound", "a grievous wound"]
const METHOD_WORDS := {"killed": "killed", "bled out": "bled out", "yielded": "yielded", "first blood": "first blood",
	"missio": "the loser spared", "iugula": "killed at the crowd’s call", "decision": "on condition", "draw": "draw", "mutual": "both fell"}


static func _other(side) -> String:
	return "b" if side == "a" else "a"


## ITEMS[id]?.name ?? id
static func _item_name(id) -> String:
	var it = GameData.items().get(id)
	return str(id) if it == null else it["name"]


static func _band_label(i) -> String:
	return GameData.const_value("BAND_LABELS")[int(i)]


## One event as a log line, or null for events that aren't shown (ticks).
static func format_event(e: Dictionary, names: Dictionary) -> Variant:
	var who = e.get("who")
	var A: String = str(names.get(who, "")) if who != null else ""
	var B: String = str(names[_other(who)]) if who != null and who != "" else ""
	match e["type"]:
		"attack":
			return _format_attack(e, A, B)
		"move":
			return _format_move(e, names)
		"reload":
			if e["done"]:
				return "%s finishes reloading the %s." % [A, _item_name(e["weapon"])]
			return "%s reloads the %s…" % [A, _item_name(e["weapon"])]
		"stagger":
			return "%s is staggered and can’t act." % A
		"exhausted":
			return "%s is exhausted." % A
		"order":
			return "%s %s." % [A, GameData.order(e["order"])["log"]]
		"switch":
			var how := "changes plan"
			for c in GameData.tactic_switches():
				if c["id"] == e["when"]:
					how = c["log"]
			return "%s %s and switches tactics: %s." % [A, how, tactics_words(e["tactics"])]
		"cry":
			return "%s %s." % [A, GameData.battle_cries()[e["kind"]]["log"]]
		"crowd":
			return ("The crowd is with %s." if e["with"] else "The crowd turns from %s.") % A
		# Horses (src/data/mounts.js): the horse is the item a rider learned.
		"mounted":
			return "%s rides out on the %s." % [A, _item_name(e["horse"])]
		"charge":
			if e.get("braced", false):
				return "%s charges with the %s, but %s braces the %s: the horse shies, and %s is thrown (%d dmg)." 					% [A, _item_name(e["weapon"]), B, _item_name(e["by"]), A, int(e["dmg"])]
			return "%s spurs the %s into a charge, %s leveled!" % [A, _item_name(e["horse"]), _item_name(e["weapon"])]
		"dismount":
			return "%s gets down from the %s." % [A, _item_name(e["horse"])]
		"death":
			if e["cause"] == "yielded":
				return "%s yields." % A
			if e["cause"] == "first blood":
				return "%s is badly wounded: first blood." % A
			# The munus: the beaten appeal, and the crowd decides.
			if e["cause"] == "missio":
				return "%s is beaten and appeals for mercy. The crowd cries “Mitte!”, and %s is spared." % [A, A]
			if e["cause"] == "iugula":
				return "%s is beaten and appeals for mercy, but the crowd cries “Iugula!”, and %s is killed." % [A, A]
			return ("%s bleeds out." if e["cause"] == "bled out" else "%s falls.") % A
		"end":
			if e["method"] == "decision":
				return "Time is called. %s wins on condition." % names.get(e["winner"])
			if e["method"] == "draw":
				return "Time is called. Neither has the edge: draw."
			if e["method"] == "mutual":
				return "Both fighters fall: draw."
			return "%s wins." % names.get(e["winner"])
	return null


static func _format_attack(e: Dictionary, A: String, B: String) -> String:
	var item := GameData.item(e["weapon"])
	var wn: String = item["name"] if e.get("grip") == null else "%s (%s)" % [item["name"], e["grip"]]
	var ranged: bool = item["slot"] == "ranged"
	var lead := ("%s shoots the %s" if ranged else "%s attacks with the %s") % [A, wn]
	var ammo := " (last shot)" if e.get("lastShot", false) else ""
	var outcome = e.get("outcome")
	if outcome == "misfire":
		return "%s’s %s misfires!%s" % [A, wn, ammo]
	if outcome == "miss":
		return "%s: misses.%s" % [lead, ammo]
	if outcome == "blocked":
		if e.get("fouled", false):
			return "%s: it sticks in %s’s shield, and %s has to drop it.%s" % [lead, B, B, ammo]
		# A shield split (the holmgang): the next is taken up, if there's one left.
		if e.get("split", false):
			if int(e["shieldsLeft"]) > 0:
				return "%s: it splits %s’s shield, and %s takes up another (%d left).%s" % [lead, B, B, int(e["shieldsLeft"]), ammo]
			return "%s: it splits %s’s last shield.%s" % [lead, B, ammo]
		return "%s: blocked by %s’s shield.%s" % [lead, B, ammo]

	var how: String = "shot" if ranged else e["attackType"]
	var draw := ("First blow!" if item.get("firstBlow", false) else "Draw-cut!") if e.get("firstStrike", false) 		else ("Riposte!" if e.get("riposte", false) else "")
	var head := "%s’s %s %s hits %s’s %s%s" % [A, wn, how, B, e["loc"], ammo]
	var armor = null if e.get("armor") == null else _item_name(e["armor"])
	var dmg := JsText.js_num(e["dmg"])
	var sev: String = SEV_WORDS[int(e["sev"])]
	var line: String
	match outcome:
		"deflected":
			if e.get("proof", false):
				line = "%s: the %s is proof, and turns it." % [head, armor]
			else:
				line = "%s: turned by the %s (%s)." % [head, armor, dmg]
		"through":
			line = "%s: drives through the %s, %s dmg, %s." % [head, armor, dmg, sev]
		"gap":
			line = "%s: finds a gap in the %s, %s dmg, %s." % [head, armor, dmg, sev]
		_:
			line = "%s: %s dmg, %s." % [head, dmg, sev]
	if e["woundLevel"] >= 3 and e["woundUp"]:
		if e["loc"] == "arms":
			line += " Arm disabled."
		if e["loc"] == "legs":
			line += " Leg crippled."
	if e.get("chipped", false):
		line += " The obsidian edge chips."
	if e.get("sundered", false):
		line += " The %s splits." % armor
	if e.get("bleeding", false):
		line += " It bleeds hard."
	if e.get("steadied", false):
		line += " The %s takes the blow." % armor
	if e.get("stunned", false):
		line += " Staggered!"
	if e.get("knockedDown", false):
		line += " Knocked down!"
	if e.get("entangled", false):
		line += " Caught in the net!"
	if e.get("thrown", false):
		line += " Thrown to the ground!"
	return "%s %s" % [draw, line] if draw != "" else line


static func _format_move(e: Dictionary, names: Dictionary) -> Variant:
	var to := _band_label(e["to"])
	var who = e.get("who")
	var A: String = str(names.get(who, "")) if who != null else ""
	var B: String = str(names[_other(who)]) if who != null and who != "" else ""
	match e["kind"]:
		"both-close":
			return "Both close in, now at %s." % to
		"both-back":
			return "Both step back, now at %s." % to
		"contest":
			if e["winner"] == who:
				return "%s presses in and %s can’t keep away. Now at %s." % [A, B, to]
			if e["to"] == e["from"]:
				return "%s keeps the distance." % B
			return "%s gives ground faster than %s can follow. Now at %s." % [B, A, to]
		"slip":
			return "%s slips past the point of %s’s %s. Now at %s." % [A, B, _item_name(e["weapon"]), to]
		"stopped":
			return "%s rushes for the clinch, but %s’s blow stops the rush." % [A, B]
		"advance":
			if not e["ok"]:
				return "%s tries to close but can’t." % A
			return ("%s closes into the clinch." % A) if e["to"] == 3 else ("%s closes to %s." % [A, to])
		"retreat":
			return ("%s falls back to %s." % [A, to]) if e["ok"] else ("%s tries to back off but can’t." % A)
		"escape":
			return ("%s breaks free of the clinch." % A) if e["ok"] else ("%s can’t break %s’s hold." % [A, B])
	return null


## [{t, text, type}, ...] for the events that have a line.
## "Hold distance, aim anywhere, patient": a set of tactics in words.
static func tactics_words(tactics: Dictionary) -> String:
	var name := func(key: String) -> String:
		for o in GameData.tactic_options()[key]:
			if o["id"] == tactics[key]:
				return o["name"]
		return str(tactics[key])
	var aim: String = "anywhere" if tactics["target"] == "any" else "at the %s" % name.call("target").to_lower()
	return "%s, aim %s, %s" % [name.call("range"), aim, name.call("tempo").to_lower()]


static func log_lines(result: Dictionary) -> Array:
	var lines: Array = []
	for e in result["events"]:
		var text = format_event(e, result["names"])
		if text != null and text != "":
			lines.append({"t": e["t"], "text": text, "type": e["type"]})
	return lines


static func format_log(result: Dictionary) -> Array:
	var out: Array = []
	for l in log_lines(result):
		out.append("[%02d] %s" % [int(l["t"]), l["text"]])
	return out


static func breakdown(result: Dictionary) -> Dictionary:
	var names: Dictionary = result["names"]
	var final: Dictionary = result["final"]
	var fighters: Array = []
	for side in ["a", "b"]:
		var f: Dictionary = final[side]
		var s: Dictionary = f["stats"]
		# Sorted by damage, highest first. JS's sort is stable, so ties keep
		# insertion order: compare the original index too.
		var entries: Array = []
		var idx := 0
		for id in s["byWeapon"]:
			entries.append([id, s["byWeapon"][id], idx])
			idx += 1
		entries.sort_custom(func(x, y):
			if x[1]["damage"] != y[1]["damage"]:
				return x[1]["damage"] > y[1]["damage"]
			return x[2] < y[2])
		var weapons: Array = []
		for en in entries:
			var w: Dictionary = en[1]
			weapons.append("%s %s/%s hits, %s dmg%s" % [_item_name(en[0]), JsText.js_num(w["hits"]),
				JsText.js_num(w["attacks"]), JsText.js_num(w["damage"]), ", the kill" if w["kills"] else ""])
		var wounds: Array = []
		for loc in f["wounds"]:
			if f["wounds"][loc] > 0:
				wounds.append("%s %s" % [loc, JsText.js_num(f["wounds"][loc])])
		fighters.append({
			"side": side,
			"name": names[side],
			"blood": f["blood"],
			"wounds": ", ".join(wounds) if not wounds.is_empty() else "none",
			"attacks": s["attacks"],
			"hits": s["hits"],
			"hitPct": JsText.js_round((float(s["hits"]) / s["attacks"]) * 100) if s["attacks"] else 0,
			"damage": s["damage"],
			"turned": s["turned"],
			"gaps": s["gaps"],
			"blocks": s["blocks"],
			"misfires": s["misfires"],
			"weapons": weapons,
		})

	var labels: Array = GameData.const_value("BAND_LABELS")
	var parts: Array = []
	for i in GameData.const_value("BANDS").size():
		parts.append("%s %s" % [labels[i], JsText.js_num(result["ticksAt"][i])])
	var range_text := " · ".join(parts)

	var kill = null
	for e in result["events"]:
		if e["type"] == "death":
			kill = e
			break
	var decisive = null
	if kill != null:
		var events: Array = result["events"]
		for j in range(events.size() - 1, -1, -1):
			var e: Dictionary = events[j]
			if e["type"] == "attack" and e.get("dmg", 0) > 0 and e.get("who") != kill.get("who"):
				decisive = format_event(e, names)
				break

	var ticks := JsText.js_num(result["ticks"])
	var headline: String
	if result["winner"] != null:
		headline = "%s wins (%s, %s ticks)" % [names[result["winner"]], METHOD_WORDS[result["method"]], ticks]
	else:
		headline = "Draw (%s, %s ticks)" % [METHOD_WORDS[result["method"]], ticks]
	return {"swing": swing(result), "headline": headline, "range": range_text, "fighters": fighters, "decisive": decisive}


static func breakdown_lines(result: Dictionary) -> Array:
	var b := breakdown(result)
	var n := JsText.js_num
	var out: Array = [b["headline"], "Time at range: %s" % b["range"]]
	for f in b["fighters"]:
		out.append("")
		out.append("%s: %s blood left · wounds: %s" % [f["name"], n.call(f["blood"]), f["wounds"]])
		out.append("  %s attacks, %s hits (%s%%), %s dmg dealt" % [n.call(f["attacks"]), n.call(f["hits"]), n.call(f["hitPct"]), n.call(f["damage"])])
		out.append("  blows turned by armor %s · gaps found %s · shield blocks %s%s" % [n.call(f["turned"]), n.call(f["gaps"]),
			n.call(f["blocks"]), (" · misfires %s" % n.call(f["misfires"])) if f["misfires"] else ""])
		for w in f["weapons"]:
			out.append("  - %s" % w)
	if b["decisive"] != null:
		out.append("")
		out.append("Decisive blow: %s" % b["decisive"])
	var sw = b["swing"]
	if sw != null and (sw["blow"] != b["decisive"] or sw["comeback"] != null):
		out.append("")
		out.append("%s took the lead for good at tick %s: %s" % [result["names"][result["winner"]], n.call(sw["t"]), sw["blow"]])
		if sw["comeback"] != null:
			out.append(sw["comeback"])
	return out


## A deficit in blood this big, overturned, is called a comeback.
const COMEBACK := 15


## How the fight swung (report.js swing): the tick its winner went ahead in
## blood for good, what did it, and a comeback if they were well behind
## first. Null for a draw, or when the winner was never ahead in blood.
## Returns {t, blow, comeback}.
static func swing(result: Dictionary) -> Variant:
	var w = result["winner"]
	if w == null:
		return null
	var l := _other(w)
	var names: Dictionary = result["names"]
	var snaps: Array = result["events"].filter(func(e): return e["type"] == "tick")
	var last := -1
	var worst := 0.0
	var worst_t := 0.0
	for i in snaps.size():
		var sn: Dictionary = snaps[i]
		var lead := float(sn[w]["blood"]) - float(sn[l]["blood"])
		if lead <= 0:
			last = i
		if lead < worst:
			worst = lead
			worst_t = float(sn["t"])
	if last + 1 >= snaps.size():
		return null
	var t = snaps[last + 1]["t"]
	var from: float = float(snaps[last]["t"]) if last >= 0 else -1.0
	var blow = null
	for e in result["events"]:
		if e["type"] == "attack" and e.get("who") == w and float(e.get("dmg", 0)) > 0 and float(e["t"]) > from and float(e["t"]) <= float(t) 				and (blow == null or float(e["dmg"]) > float(blow["dmg"])):
			blow = e
	var text: String = format_event(blow, names) if blow != null else "%s lost more blood to wounds than %s." % [names[l], names[w]]
	var comeback = null
	if -worst >= COMEBACK:
		comeback = "%s came back from %s blood behind (tick %s)." % [names[w], JsText.js_num(-worst), JsText.js_num(worst_t)]
	return {"t": t, "blow": text, "comeback": comeback}
