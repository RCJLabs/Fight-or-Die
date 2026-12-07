class_name FightInsight
extends RefCounted
## What decided a fight, in a sentence, with the rule behind it: the biggest
## thing that went against the loser, read from the fight's events and the
## two builds (result["builds"]). The result card shows it after a fight, so
## a loss says what to change: "Their mail hauberk stopped about 23 damage of
## your blows. Mail stops 75% of a cut, 40% of a thrust, 30% of a blunt blow."
##
## UI layer only: nothing here touches a run or a fight.

## The minimum each finding must reach to be worth saying.
const MIN_ARMOR := 12.0
const MIN_MISSILE := 15
const MIN_BARE := 15

## For the player (side "a"): what beat you, with what would help, or after
## a win what won it. Returns {"label", "text"}, or {} when nothing stands out.
static func for_player(result: Dictionary) -> Dictionary:
	var won: bool = result["winner"] == "a"
	# A win is told from the beaten side, with you and them swapped.
	var list := findings(result, "b" if won else "a")
	if list.is_empty():
		return {}
	var f: Dictionary = list[0]
	return {"label": "What won it:" if won else ("What beat you:" if result["winner"] == "b" else "What held you back:"),
		"text": f["fact"] if won or f["tip"] == "" else "%s %s" % [f["fact"], f["tip"]],
		"wants": {} if won else f.get("wants", {})}


## Whether a shop item answers what a finding wants (its "wants"), for a
## build as it is now: {"type": "slot", "slot", "kind"?}, {"type":
## "two_handed"}, {"type": "band", "band", "min"} or {"type": "beats",
## "material"} (a weapon that gets through it better than any you carry).
static func answers(wants: Dictionary, it: Dictionary, build: Dictionary) -> bool:
	match wants.get("type", ""):
		"slot":
			return it["slot"] == wants["slot"] and (not wants.has("kind") or it["kind"] == wants["kind"])
		"two_handed":
			return it["kind"] == "weapon" and it["slot"] == "main" and int(it.get("hands", 1)) == 2
		"band":
			return it["kind"] == "weapon" and Formulas.weapon_eff(it, int(wants["band"])) >= float(wants["min"])
		"beats":
			if it["kind"] != "weapon":
				return false
			var m: Dictionary = GameData.materials()[wants["material"]]
			var best := 0.0
			for w in Fighter.derive(build).weapons:
				best = maxf(best, _through(w, m))
			return _through(it, m) >= best * 1.15 + 1.0
	return false


## A weapon's hardest blow after a material takes its share.
static func _through(w: Dictionary, m: Dictionary) -> float:
	var out := 0.0
	for a in w.get("attacks", []):
		var red := float(m[a["type"]]) * (1.0 - float(w.get("penetration", 0.0)))
		out = maxf(out, float(a["power"]) * (1.0 - red))
	return out


## Every finding against `side`, strongest first: [{"weight", "fact", "tip"}]:
## what happened, and what would help the side it went against.
static func findings(result: Dictionary, side: String) -> Array:
	var other := "b" if side == "a" else "a"
	var you := side == "a"
	# Words for side's point of view, as the player reads it.
	var W := {
		"Their": "Their" if you else "Your", "their": "their" if you else "your",
		"your": "your" if you else "their", "you": "you" if you else "them",
		"They": "They" if you else "You", "You": "You" if you else "They",
	}
	var mine := Fighter.derive(result["builds"][side])
	var theirs := Fighter.derive(result["builds"][other])
	var events: Array = result["events"]

	# Side's own attacks: blocked, and hits armor took damage off.
	var attacks := 0
	var blocked := 0
	var blocked_ranged := 0
	var hit_dmg := 0
	var hits := 0
	var lost_by_armor := {}
	var lost_hits := {}
	# The other side's attacks: damage by location, by missile weapon, by range.
	var took := 0
	var took_at := {}
	var took_by_band := {}
	var missiles := {}
	var thrown := 0
	var tired_at := -1
	for e in events:
		match e["type"]:
			"attack":
				var w := GameData.item(e["weapon"])
				var d := int(e.get("dmg", 0))
				if e["who"] == side:
					attacks += 1
					var outcome = e.get("outcome")
					if outcome == "blocked":
						blocked += 1
						if Formulas.is_ranged(w):
							blocked_ranged += 1
					if d > 0:
						hits += 1
						hit_dmg += d
					if outcome in ["deflected", "through"] and e.get("armor") != null:
						var armor = theirs.armor.get(e["loc"])
						if armor != null:
							var red := float(armor["material"][e["attackType"]]) * (1.0 - float(w.get("penetration", 0.0)))
							if red < 0.99:
								var id: String = e["armor"]
								lost_by_armor[id] = lost_by_armor.get(id, 0.0) + d / (1.0 - red) - d
								lost_hits[id] = lost_hits.get(id, 0) + 1
				else:
					took += d
					if d > 0:
						took_at[e["loc"]] = took_at.get(e["loc"], 0) + d
						took_by_band[int(e["band"])] = took_by_band.get(int(e["band"]), 0) + d
						if Formulas.is_ranged(w):
							missiles[e["weapon"]] = missiles.get(e["weapon"], 0) + d
					if e.get("thrown", false):
						thrown += 1
			"exhausted":
				if e["who"] == side and tired_at < 0:
					tired_at = int(e["t"])

	var out: Array = []
	var avg_hit: float = float(hit_dmg) / hits if hits > 0 else 10.0

	# Armor that turned side's blows.
	var best_armor := ""
	for id in lost_by_armor:
		if best_armor == "" or lost_by_armor[id] > lost_by_armor[best_armor]:
			best_armor = id
	if best_armor != "" and lost_by_armor[best_armor] >= MIN_ARMOR and lost_hits[best_armor] >= 2:
		var it := GameData.item(best_armor)
		var m: Dictionary = GameData.materials()[it["material"]]
		var softest := "cut"
		for t in ["thrust", "blunt"]:
			if float(m[t]) < float(m[softest]):
				softest = t
		out.append({"weight": lost_by_armor[best_armor],
			"tip": "A weapon that %s gets through it best." % {"thrust": "thrusts", "cut": "cuts", "blunt": "crushes"}[softest],
			"wants": {"type": "beats", "material": it["material"]},
			"fact": "%s %s stopped about %d damage of %s blows. %s stops %d%% of a cut, %d%% of a thrust, %d%% of a blunt blow." % [
				W["Their"], _name(it), roundi(lost_by_armor[best_armor]), W["your"],
				m["name"], roundi(m["cut"] * 100), roundi(m["thrust"] * 100), roundi(m["blunt"] * 100)]})

	# A shield that blocked them.
	if theirs.shield != null and (blocked >= 3 or (blocked >= 2 and blocked * 3 >= attacks)):
		var sh: Dictionary = theirs.shield["item"]
		var shots := blocked_ranged * 2 > blocked
		out.append({"weight": blocked * avg_hit,
			"fact": "%s %s blocked %d of %s %d %s." % [W["Their"], _name(sh), blocked, W["your"], attacks, "shots" if shots else "blows"],
			"wants": {} if shots else {"type": "two_handed"},
			"tip": "Shields are at their best against missiles." if shots
				else "Against a two-handed weapon only %d%% of a shield's block counts, and in the clinch none of it." % roundi(Formulas.SHIELD["vsTwoHanded"] * 100)})

	# Missiles that hurt side before it closed.
	var best_missile := ""
	for id in missiles:
		if best_missile == "" or missiles[id] > missiles[best_missile]:
			best_missile = id
	if best_missile != "" and missiles[best_missile] >= MIN_MISSILE and missiles[best_missile] * 10 >= took * 3:
		out.append({"weight": float(missiles[best_missile]),
			"fact": "%s %s hit %s for %d of %s %d damage." % [
				W["Their"], _name(GameData.item(best_missile)), W["you"], missiles[best_missile], W["their"], took],
			"wants": {"type": "slot", "slot": "shield"} if mine.shield == null and _sells(result, side, "shield") else {},
			"tip": ("A shield blocks missiles, and pressing in leaves fewer shots." if _sells(result, side, "shield")
				else "Pressing in leaves fewer shots.")})

	# Blows that landed where side wore no armor.
	var bare := ""
	for loc in took_at:
		if mine.armor.get(loc) == null and took_at[loc] >= MIN_BARE and took_at[loc] * 10 >= took * 4:
			if bare == "" or took_at[loc] > took_at[bare]:
				bare = loc
	if bare != "":
		var sold: Array = _pool(result, side).filter(func(i): return i["slot"] == bare and i["kind"] == "armor")
		out.append({"weight": took_at[bare] * 0.6, "wants": {"type": "slot", "slot": bare, "kind": "armor"},
			"fact": "%d of %s %d damage landed on %s %s, which had no armor." % [took_at[bare], W["their"], took,
				W["your"], {"head": "head", "torso": "body", "arms": "arms", "legs": "legs"}[bare]],
			"tip": ("The market sells %s." % " and ".join(sold.map(func(i): return _name(i)))) if not sold.is_empty() and sold.size() <= 2
				else ("The market sells armor for it." if not sold.is_empty() else "")})

	# A range where side's weapons were weak and theirs strong.
	var ticks_at: Array = result["ticksAt"]
	var top := 0
	for i in ticks_at.size():
		if int(ticks_at[i]) > int(ticks_at[top]):
			top = i
	var total_ticks := maxi(1, int(result["ticks"]))
	if int(ticks_at[top]) >= 3 and int(ticks_at[top]) * 10 >= total_ticks * 4:
		var m_best := _best_at(mine, top)
		var t_best := _best_at(theirs, top)
		if t_best[1] >= 0.8 and m_best[1] <= 0.5:
			var label: String = GameData.const_value("BAND_LABELS")[top]
			var at := ("in " if label.begins_with("the ") else "at ") + label
			var line := "%s spent %d of %d ticks %s, where %s %s" % [W["You"], int(ticks_at[top]), total_ticks, at, W["your"],
				("best weapon works at %d%%" % roundi(m_best[1] * 100)) if m_best[0] != null else "weapons don't reach"]
			out.append({"weight": took_by_band.get(top, 0) * 0.8, "wants": {"type": "band", "band": top, "min": 0.8},
				"fact": "%s and %s %s at %d%%." % [line, W["their"], _name(t_best[0]), roundi(t_best[1] * 100)],
				"tip": "A weapon that works there, or a different Range in tactics, would change that."})

	# Throws in the clinch.
	if thrown >= 1:
		out.append({"weight": thrown * 12.0,
			"fact": "%s threw %s %s in the clinch, and %s cost %s an action." % [W["They"], W["you"],
				"once" if thrown == 1 else "%d times" % thrown, "the throw" if thrown == 1 else "each throw", W["you"]],
			"tip": "Footwork and wrestling help a fighter break out of the clinch."})

	# Tiring before the end.
	if tired_at >= 0 and tired_at < int(result["ticks"]):
		out.append({"weight": 8.0, "tip": "",
			"fact": "%s tired out at tick %d: %s kg of kit makes every action cost more stamina (×%s)." % [W["You"], tired_at,
				Ui.to_fixed(mine.weight, 1), Ui.to_fixed(mine.weight_mult, 2)]})

	out.sort_custom(func(x, y): return x["weight"] > y["weight"])
	return out


## The best weapon a fighter has at a range: [item or null, effectiveness].
static func _best_at(f: Fighter, band: int) -> Array:
	var best = null
	var eff := 0.0
	for w in f.weapons:
		var e := Formulas.weapon_eff(w, band)
		if e > eff:
			best = w
			eff = e
	return [best, eff]


## What side's warrior can buy.
static func _pool(result: Dictionary, side: String) -> Array:
	return GameData.items_for_culture(GameData.warrior(result["builds"][side]["warriorId"])["culture"])


static func _sells(result: Dictionary, side: String, slot: String) -> bool:
	return _pool(result, side).any(func(i): return i["slot"] == slot)


## Item names as the fight log writes them ("Rival Zulu's Iklwa thrust").
static func _name(it: Dictionary) -> String:
	return str(it["name"])
