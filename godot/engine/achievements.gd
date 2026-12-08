class_name Achievements
extends RefCounted
## Port of src/engine/achievements.js: the achievements (GameData
## .achievements(), achievements.json), checked against a run and kept in
## the profile (Unlocks):
##   achievements  for each one earned, the seed of the run where it was;
##                 null if not known
##   finishedWith  warriors you've finished a run as, in roster order
## Gate: tests/golden/runs.json (achievements).
##
## The UI checks after each fight, with what the fight did, and after
## shopping, for the build. Each check also looks at the roster, so a
## recruit is noticed at the fight that recruits it.


static func is_earned(profile: Dictionary, id: String) -> bool:
	return profile["achievements"].has(id)


## How far along a counted achievement is: {have, need}, or null for the rest.
static func progress(profile: Dictionary, id: String) -> Variant:
	var rules := GameData.achievement_rules()
	match id:
		"five-banners":
			var need := int(rules["warriors"])
			return {"have": mini(profile["finishedWith"].size(), need), "need": need}
		"full-muster":
			return {"have": profile["unlocked"].size(), "need": GameData.warrior_ids().size()}
	return null


static func _last_fight(run: Dictionary) -> Variant:
	var h: Array = run["history"]
	return h[h.size() - 1] if not h.is_empty() else null


static func _last_was_champion(run: Dictionary) -> bool:
	var last = _last_fight(run)
	return last is Dictionary and last.get("champion") != null


## Whether id's goal is met now. fight: null, or the fight just recorded.
static func _met(id: String, profile: Dictionary, run: Dictionary, fight) -> bool:
	var rules := GameData.achievement_rules()
	var won: bool = fight is Dictionary and fight["outcome"] == "win"
	var done: bool = run["status"] == "won"
	match id:
		"first-blood":
			return won
		"by-a-hair":
			return won and float(fight["blood"]) <= float(rules["closeCall"])
		"unscathed":
			return won and float(fight["blood"]) >= 100.0 and _last_was_champion(run)
		"swift":
			return won and float(fight["ticks"]) <= float(rules["swiftTicks"])
		"on-a-roll":
			return int(run["streak"]) >= int(rules["streak"])
		"champions-bane":
			return won and _last_was_champion(run)
		"both-champions":
			var loot: Array = Run.champions_for_run(run)["loot"]
			var beaten := 0
			for h in run["history"]:
				if h["outcome"] == "win" and loot.has(h.get("champion")):
					beaten += 1
			return beaten >= GameData.champion_rules()["lootRounds"].size()
		"history-repeats", "rewrite-history":
			# A win over a warrior yours met in history: as the side that won
			# the battle, or the side that lost it.
			var last = _last_fight(run)
			if not won or not (last is Dictionary):
				return false
			var r := GameData.rivalry(str(run["warriorId"]), str(last.get("opponent", "")))
			return not r.is_empty() and (r["won"] == run["warriorId"]) == (id == "history-repeats")
		"ten-wins":
			return done
		"crowned":
			return run.get("crowned", false) == true
		"flawless":
			return done and int(run["losses"]) == 0
		"last-life":
			return done and int(run["lives"]) == 1
		"days-work":
			return done and run.get("daily") != null
		"five-banners":
			return profile["finishedWith"].size() >= int(rules["warriors"])
		"masterwork":
			for e in run["loadout"].values():
				if e != null and int(e["q"]) >= 3:
					return true
			return false
		"matched-set":
			var active := 0
			for s in Fighter.build_synergies(Run.to_build(run)):
				if s["active"]:
					active += 1
			return active >= int(rules["synergies"])
		"relic-hunter":
			return run["relics"].size() >= int(Run.RULES["maxRelics"])
		"rare-goods":
			# marketSince: the round the tier was bought.
			return int(run["market"]) >= int(Run.RULES["maxMarket"]) and int(run.get("marketSince", 1 << 30)) <= int(rules["rareGoodsBy"])
		"treasury":
			return int(run["gold"]) >= int(rules["treasury"])
		"new-blood":
			var starting: Array = GameData.unlock_rules()["starting"]
			for w in profile["unlocked"]:
				if not starting.has(w):
					return true
			return false
		"full-muster":
			return profile["unlocked"].size() >= GameData.warrior_ids().size()
	return false


## Checks every achievement not yet earned and records the ones now met.
## Returns their ids, in list order. fight: after a fight, {outcome, blood,
## ticks} (your blood left and the fight's length); null after shopping.
static func check(profile: Dictionary, run: Dictionary, fight = null) -> Array:
	var wid: String = run["warriorId"]
	if run["status"] == "won" and not profile["finishedWith"].has(wid):
		var had: Array = profile["finishedWith"]
		profile["finishedWith"] = GameData.warrior_ids().filter(func(w): return w == wid or had.has(w))
	var earned: Array = []
	for a in GameData.achievements():
		var id: String = a["id"]
		if is_earned(profile, id) or not _met(id, profile, run, fight):
			continue
		profile["achievements"][id] = Unlocks._js_str(run["seed"])
		earned.append(id)
	return earned
