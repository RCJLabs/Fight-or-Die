class_name LastStand
## Last stand (JS src/engine/laststand.js, data/laststand.js): one life
## against foe after foe, the same warrior and foes for everyone on a day,
## no market. Tactics change between fights; after a foe beaten you may
## take one piece of their gear. Blood and wounds carry over, a little
## healed. A stand is its day, its warrior and its log (replay_stand).

const LOCS := ["head", "torso", "arms", "legs"]


static func rules() -> Dictionary:
	return GameData.stand_rules()


## The day's seed: everyone's stand on a date meets the same foes.
static func stand_seed(date: String) -> String:
	return "stand:%s" % date


## The day's warrior: everyone's stand on a date has it.
static func stand_warrior(date: String) -> String:
	return Rng.new("%s:warrior" % stand_seed(date)).pick(GameData.warrior_ids())


## A new stand: the day's warrior (or another, to practice) as drafted for the day, whole.
static func create_stand(date: String, warrior_id := "") -> Dictionary:
	if warrior_id == "":
		warrior_id = stand_warrior(date)
	var seed := stand_seed(date)
	var build: Dictionary = Bot.draft_bot(warrior_id, int(rules()["startRound"]), "%s:you:%s" % [seed, warrior_id], "smart")["build"]
	return {
		"version": 1,
		"date": date,
		"seed": seed,
		"warriorId": warrior_id,
		"loadout": build["loadout"].duplicate(true),
		"perks": build.get("perks", []).duplicate(),
		"relics": build.get("relics", []).duplicate(),
		"tactics": build["tactics"].duplicate(true),
		"blood": 100,
		"wounds": {"head": 0, "torso": 0, "arms": 0, "legs": 0},
		"beaten": 0,
		"status": "ready",
		"offer": null,
		"history": [],
		"log": [],
	}


## How many rounds foe i is drafted to.
static func foe_round(i: int) -> int:
	var r := rules()
	return mini(int(r["lastFoe"]), int(floor(float(r["firstFoe"]) + i * float(r["foeStep"]))))


## The day's foe i (from 0): {warriorId, personality, build}.
static func stand_foe(seed: String, i: int) -> Dictionary:
	return Bot.opponent_for("%s:foe:%d" % [seed, i], foe_round(i))


static func next_foe(stand: Dictionary) -> Dictionary:
	return stand_foe(stand["seed"], stand["history"].size())


## Your build as it goes into the next fight: wounds and blood carried.
static func stand_build(stand: Dictionary) -> Dictionary:
	var build := {"warriorId": stand["warriorId"], "loadout": stand["loadout"].duplicate(true), "perks": stand["perks"].duplicate(),
		"relics": stand["relics"].duplicate(), "tactics": stand["tactics"].duplicate(true)}
	var wounds := {}
	for l in LOCS:
		if int(stand["wounds"][l]) > 0:
			wounds[l] = int(stand["wounds"][l])
	if not wounds.is_empty():
		build["wounds"] = wounds
	if int(stand["blood"]) < 100:
		build["blood"] = int(stand["blood"])
	return build


static func fight_seed(stand: Dictionary, i: int) -> String:
	return "%s:fight:%d" % [stand["seed"], i]


static func _ok() -> Dictionary:
	return {"ok": true}


static func _err(e: String) -> Dictionary:
	return {"ok": false, "error": e}


## Fights the next foe (JS fight): {ok, result, foe}.
static func fight(stand: Dictionary) -> Dictionary:
	if stand["status"] != "ready":
		return _err("Take a piece or leave it first." if stand["status"] == "spoils" else "The stand is over.")
	var i: int = stand["history"].size()
	var foe := stand_foe(stand["seed"], i)
	var result := Combat.simulate_fight(stand_build(stand), foe["build"], fight_seed(stand, i))
	var outcome := "win" if result["winner"] == "a" else ("loss" if result["winner"] == "b" else "draw")
	var fa: Dictionary = result["final"]["a"]
	stand["history"].append({"foe": foe["warriorId"], "outcome": outcome, "method": result["method"], "ticks": result["ticks"],
		"blood": fa["blood"], "wounds": fa["wounds"].duplicate()})
	stand["log"].append(["fight"])
	if outcome == "loss" or (outcome == "draw" and not rules()["drawHolds"]):
		stand["status"] = "over"
		return {"ok": true, "result": result, "foe": foe}
	stand["beaten"] = int(stand["beaten"]) + 1
	var heal: Dictionary = rules()["heal"]
	stand["blood"] = mini(100, int(fa["blood"]) + int(heal["blood"]))
	for l in LOCS:
		stand["wounds"][l] = maxi(0, int(fa["wounds"].get(l, 0)) - int(heal["wounds"]))
	if int(stand["beaten"]) >= int(rules()["maxFoes"]):
		stand["status"] = "over"
		return {"ok": true, "result": result, "foe": foe}
	stand["offer"] = _spoils_of(stand, foe["build"], i) if outcome == "win" else null
	stand["status"] = "spoils" if stand["offer"] != null else "ready"
	return {"ok": true, "result": result, "foe": foe}


static func _spoils_of(stand: Dictionary, build: Dictionary, i: int) -> Variant:
	var rng := Rng.new("%s:spoils:%d" % [stand["seed"], i])
	var pool: Array = []
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = build.get("loadout", {}).get(slot)
		if e == null or not GameData.items().has(e["id"]):
			continue
		var mine = stand["loadout"].get(GameData.item(e["id"])["slot"])
		if mine != null and mine["id"] == e["id"]:
			continue
		pool.append(e)
	var options: Array = []
	while options.size() < int(rules()["spoils"]) and not pool.is_empty():
		var e: Dictionary = rng.pick(pool)
		options.append({"id": e["id"], "q": int(e.get("q", 1))})
		pool.erase(e)
	return options if not options.is_empty() else null


## Takes piece i of the offer: it takes its slot, stars and all.
static func take(stand: Dictionary, i: int) -> Dictionary:
	if stand["status"] != "spoils":
		return _err("Nothing to take.")
	if i < 0 or i >= stand["offer"].size():
		return _err("Nothing there.")
	var e: Dictionary = stand["offer"][i]
	stand["loadout"][GameData.item(e["id"])["slot"]] = {"id": e["id"], "q": int(e["q"])}
	stand["offer"] = null
	stand["status"] = "ready"
	stand["log"].append(["take", i])
	return _ok()


static func leave(stand: Dictionary) -> Dictionary:
	if stand["status"] != "spoils":
		return _err("Nothing to leave.")
	stand["offer"] = null
	stand["status"] = "ready"
	stand["log"].append(["leave"])
	return _ok()


static func set_tactic(stand: Dictionary, key: String, value: String) -> Dictionary:
	if stand["status"] == "over":
		return _err("The stand is over.")
	var res := Run.set_tactic({"tactics": stand["tactics"]}, key, value)
	if res["ok"]:
		stand["log"].append(["setTactic", key, value])
	return res


static func set_switch(stand: Dictionary, key: String, value) -> Dictionary:
	if stand["status"] == "over":
		return _err("The stand is over.")
	var res := Run.set_switch({"tactics": stand["tactics"]}, key, value)
	if res["ok"]:
		stand["log"].append(["setSwitch", key, value])
	return res


## Plays a stand back from its day, warrior and log (JS replayStand):
## {ok, stand} or {ok: false, error, at}.
static func replay_stand(date: String, warrior_id: String, log: Array) -> Dictionary:
	if not RegEx.create_from_string("^[0-9]{4}-[0-9]{2}-[0-9]{2}$").search(date):
		return {"ok": false, "error": "Bad date.", "at": null}
	if warrior_id == "":
		warrior_id = stand_warrior(date)
	if not GameData.warriors().has(warrior_id):
		return {"ok": false, "error": "Unknown warrior.", "at": null}
	var stand := create_stand(date, warrior_id)
	for i in log.size():
		var op = log[i]
		var res := {}
		if not (op is Array) or op.is_empty():
			return {"ok": false, "error": "Bad action.", "at": i}
		match [str(op[0]), op.size()]:
			["fight", 1]:
				res = fight(stand)
			["take", 2]:
				res = take(stand, int(op[1]))
			["leave", 1]:
				res = leave(stand)
			["setTactic", 3]:
				res = set_tactic(stand, str(op[1]), str(op[2]))
			["setSwitch", 3]:
				res = set_switch(stand, str(op[1]), op[2])
			_:
				return {"ok": false, "error": "Unknown action %s." % str(op[0]), "at": i}
		if not res.get("ok", false):
			return {"ok": false, "error": "%s failed: %s" % [op[0], res.get("error", "")], "at": i}
	return {"ok": true, "stand": stand}
