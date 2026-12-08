class_name WhatIf
extends RefCounted
## "What would have won": after a loss, the fight's opponent on its
## battlefield against your build as it fought, and against that build with
## one change: each other tactic choice, and the few gear swaps from your
## market's tiers that GearValue rates best. Every version plays the same
## FIGHTS seeds, so they're compared on the same fights; the ones that win
## clearly more often than the build as it was are the answer.
##
## UI layer only, like the war council: nothing here touches the run.

const FIGHTS := 32
const PER_FRAME := 4
const GEAR := 4
## A change has to win this many more of the FIGHTS than the build as it
## was to count: about 12 points, past most of the noise in paired fights.
const MIN_GAIN := 4
const SHOW := 3


## The versions to try: [{label, kind ("tactic" | "gear"), build, id?}].
static func variants(build: Dictionary, run: Dictionary) -> Array:
	var out: Array = []
	var options := GameData.tactic_options()
	for key in ["range", "target", "tempo"]:
		var now = build["tactics"].get(key)
		for o in options[key]:
			if o["id"] == now:
				continue
			var b: Dictionary = build.duplicate(true)
			b["tactics"][key] = o["id"]
			out.append({"label": "%s: %s" % [key.capitalize(), o["name"]], "kind": "tactic", "build": b})
	# Gear: the best swap for each slot, the GEAR best of those.
	var w := GameData.warrior(build["warriorId"])
	var market := int(run.get("market", 1))
	var no_slots: Array = Run.mutator_rules(run)["noSlots"]
	var base := GearValue.strength(build["loadout"], build["warriorId"])
	var best_by_slot := {}
	for it in GameData.items_for_culture(w["culture"]):
		if not (it["kind"] in ["weapon", "armor", "shield"]) or int(it["tier"]) > market or no_slots.has(it["slot"]):
			continue
		var cur = build["loadout"].get(it["slot"])
		if cur != null and cur["id"] == it["id"]:
			continue
		var lo: Dictionary = build["loadout"].duplicate(true)
		lo[it["slot"]] = {"id": it["id"], "q": 1}
		var s := GearValue.strength(lo, build["warriorId"])
		var score := (s[0] / maxf(base[0], 0.001)) * (base[1] / maxf(s[1], 0.001))
		if score > 1.0 and score > float(best_by_slot.get(it["slot"], {}).get("score", 0.0)):
			best_by_slot[it["slot"]] = {"score": score, "id": it["id"], "loadout": lo}
	var gear: Array = best_by_slot.values()
	gear.sort_custom(func(a, b): return a["score"] > b["score"])
	for g in gear.slice(0, GEAR):
		var b: Dictionary = build.duplicate(true)
		b["loadout"] = g["loadout"]
		var it := GameData.item(g["id"])
		out.append({"label": "%s (%dg, tier %d)" % [it["name"], int(it["cost"]), int(it["tier"])], "kind": "gear", "build": b, "id": g["id"]})
	return out


## Plays it all; returns {base: {wins, draws, n}, tried, better: [{label,
## kind, wins, n}] best first (at most SHOW)}. progress(done, total) as it
## goes. Awaitable.
## rules: what the fight was fought by, as Combat.simulate_fight's opts
## (Arena.fight_rules_for_run): its battlefield and any duel custom.
static func play(main: Main, build: Dictionary, opponent: Dictionary, rules: Dictionary, seed_s: String, run: Dictionary, progress: Callable) -> Dictionary:
	var vs := variants(build, run)
	var total := FIGHTS * (vs.size() + 1)
	var done := [0]
	var tally := func(b: Dictionary) -> Dictionary:
		var r := {"wins": 0, "draws": 0, "n": FIGHTS}
		for i in FIGHTS:
			var res := Bot.fight_opponent(b, opponent, "%s:whatif:%d" % [seed_s, i], rules)
			if res["winner"] == "a":
				r["wins"] += 1
			elif res["winner"] == null:
				r["draws"] += 1
			done[0] += 1
			if done[0] % PER_FRAME == 0 and is_instance_valid(main) and main.is_inside_tree():
				if progress.is_valid():
					progress.call(done[0], total)
				await main.get_tree().process_frame
		return r
	var base: Dictionary = await tally.call(build)
	var better: Array = []
	for v in vs:
		if not is_instance_valid(main) or not main.is_inside_tree():
			break
		var r: Dictionary = await tally.call(v["build"])
		if int(r["wins"]) - int(base["wins"]) >= MIN_GAIN:
			better.append({"label": v["label"], "kind": v["kind"], "wins": r["wins"], "n": r["n"], "id": v.get("id", "")})
	better.sort_custom(func(a, b): return a["wins"] > b["wins"])
	return {"base": base, "tried": vs.size(), "better": better.slice(0, SHOW)}


## The answer as rich text lines.
static func lines(r: Dictionary) -> Array:
	var base: Dictionary = r["base"]
	var out: Array = ["As you fought it, you win %s of %d rematches." % [_pct(base), int(base["n"])]]
	if r["better"].is_empty():
		if float(base["wins"]) >= 0.5 * float(base["n"]):
			out.append("No single change does clearly better, and you win most rematches as you were: this one went their way.")
		else:
			out.append("None of %d single changes wins clearly more often: a hard matchup for this build." % int(r["tried"]))
		return out
	for b in r["better"]:
		var how := "Buy " if b["kind"] == "gear" else ""
		out.append("[b]%s%s[/b]: %s %s" % [how, Ui.esc(b["label"]), _pct(b), Ui.muted("(was %s)" % _pct(base))])
	return out


static func _pct(r: Dictionary) -> String:
	return "%d%%" % roundi(100.0 * float(r["wins"]) / float(r["n"]))
