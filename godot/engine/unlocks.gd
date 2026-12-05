class_name Unlocks
extends RefCounted
## Port of src/engine/unlocks.js: your roster across runs, the warriors you
## can draft (UNLOCK_RULES, unlocks.json). You start with a few and recruit
## the rest by beating them in fights. Gate: tests/golden/runs.json
## (unlockDraft, profile, profileMigration).
##
## The profile is a plain Dictionary like the run, saved by the UI:
##   unlocked     warriors you can draft, in roster order
##   wins         wins over each warrior not yet recruited
##   recruitedIn  for each warrior you recruited, the seed of the run where
##                you did
##   achievements, finishedWith  see Achievements


static func create_profile() -> Dictionary:
	var starting: Array = GameData.unlock_rules()["starting"]
	return {
		"version": 1,
		"unlocked": GameData.warrior_ids().filter(func(w): return starting.has(w)),
		"wins": {},
		"recruitedIn": {},
		"achievements": {},
		"finishedWith": [],
	}


## JS String(v) for a value read from a save.
static func _js_str(v) -> String:
	return JsText.js_num(v) if (v is int or v is float) else str(v)


## JS Number(v), for counts read from a save: NaN (here 0) when it isn't one.
static func _num(v) -> float:
	if v is int or v is float:
		return float(v)
	if v is bool:
		return 1.0 if v else 0.0
	if v is String and v.is_valid_float():
		return float(v)
	return 0.0


## A saved profile made safe to use: unknown warriors dropped, the starting
## roster always in. Anything unreadable starts over.
static func migrate_profile(p) -> Dictionary:
	if not (p is Dictionary) or p.get("version") != 1 or not (p.get("unlocked") is Array):
		return create_profile()
	var had: Array = p["unlocked"]
	var starting: Array = GameData.unlock_rules()["starting"]
	var wins_in = p.get("wins")
	var rec_in = p.get("recruitedIn")
	var wins := {}
	var recruited_in := {}
	for w in GameData.warrior_ids():
		if not had.has(w) and wins_in is Dictionary and _num(wins_in.get(w)) > 0:
			wins[w] = floori(_num(wins_in[w]))
		if had.has(w) and rec_in is Dictionary and rec_in.get(w) != null:
			recruited_in[w] = _js_str(rec_in[w])
	# Older profiles have neither: nothing earned yet.
	var ach_in = p.get("achievements")
	var achievements := {}
	if ach_in is Dictionary:
		for a in GameData.achievements():
			if ach_in.has(a["id"]):
				achievements[a["id"]] = null if ach_in[a["id"]] == null else _js_str(ach_in[a["id"]])
	var fin_in = p.get("finishedWith")
	var finished: Array = fin_in if fin_in is Array else []
	return {
		"version": 1,
		"unlocked": GameData.warrior_ids().filter(func(w): return had.has(w) or starting.has(w)),
		"wins": wins,
		"recruitedIn": recruited_in,
		"achievements": achievements,
		"finishedWith": GameData.warrior_ids().filter(func(w): return finished.has(w)),
	}.merged({"heroic": heroic_of(p)} if heroic_of(p) > 0 else {})


## A profile's highest unlocked Heroic level: 0 until a final is won.
static func heroic_of(profile) -> int:
	if not (profile is Dictionary):
		return 0
	var n := _num(profile.get("heroic"))
	return clampi(floori(n), 0, GameData.max_heroic())


## A finished run: a crowned one unlocks the Heroic level above the one it
## was played at. Returns the newly unlocked level, or null.
static func record_crown(profile: Dictionary, run: Dictionary) -> Variant:
	if not run.get("crowned", false):
		return null
	var next := mini(GameData.max_heroic(), int(run.get("heroic", 0)) + 1)
	if next <= heroic_of(profile):
		return null
	profile["heroic"] = next
	return next


static func is_unlocked(profile: Dictionary, warrior_id: String) -> bool:
	return profile["unlocked"].has(warrior_id)


## Warriors still to recruit, in roster order.
static func locked_ids(profile: Dictionary) -> Array:
	return GameData.warrior_ids().filter(func(w): return not profile["unlocked"].has(w))


## How close a warrior is to joining: {wins, need, recruited}.
static func recruit_progress(profile: Dictionary, warrior_id: String) -> Dictionary:
	var need := int(GameData.unlock_rules()["winsToRecruit"])
	var recruited := is_unlocked(profile, warrior_id)
	return {"wins": need if recruited else int(profile["wins"].get(warrior_id, 0)), "need": need, "recruited": recruited}


## Records a fight against opponent_id (a rival's or a champion's warrior).
## A win over a warrior you haven't recruited counts towards it. Returns
## the warrior this fight recruited, or null. seed: the run's, kept in
## recruitedIn.
static func record_fight(profile: Dictionary, opponent_id: String, outcome: String, seed_value = null) -> Variant:
	if outcome != "win" or not GameData.warrior_ids().has(opponent_id) or is_unlocked(profile, opponent_id):
		return null
	var wins := int(profile["wins"].get(opponent_id, 0)) + 1
	if wins < int(GameData.unlock_rules()["winsToRecruit"]):
		profile["wins"][opponent_id] = wins
		return null
	profile["wins"].erase(opponent_id)
	var had: Array = profile["unlocked"]
	profile["unlocked"] = GameData.warrior_ids().filter(func(w): return w == opponent_id or had.has(w))
	if seed_value != null:
		profile["recruitedIn"][opponent_id] = str(seed_value)
	return opponent_id
