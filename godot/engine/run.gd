class_name Run
extends RefCounted
## Port of src/engine/run.js: the auto-battler run, shop -> fight -> repeat
## until enough wins or out of lives. Gate: tests/golden/runs.json.
##
## The run is a plain Dictionary with JS's keys, so it saves as JSON as is.
## Functions mutate it in place and return {ok: true} or {ok: false, error}.
## Shop rolls are seeded from (run seed, round, reroll count), so there is no
## RNG state to save.
##
## A run loaded back from JSON has float numbers; every count used in a seed
## string or an index goes through int().

const RULES := {
	"startGold": 10,
	"goldPerRound": 8,
	"rerollCost": 1,
	## +1 gold per this much banked at the end of a round...
	"interestPer": 5,
	## ...up to this much. Creates a spend-now vs. save-for-later choice.
	"interestMax": 3,
	"shopSize": 5,
	"winsToFinish": 10,
	"lives": 5,
	"maxPerks": 3,
	"sellRefund": 0.5,
	## [fromRound, highest tier offered]
	"tierUnlocks": [[1, 1], [3, 2], [5, 3]],
	## Shop weight for items of the newest unlocked tier, so upgrades actually show up.
	"newestTierWeight": 1.4,
}


static func _ok() -> Dictionary:
	return {"ok": true}


static func _err(msg: String) -> Dictionary:
	return {"ok": false, "error": msg}


static func max_tier(round: int) -> int:
	var tier := 1
	for u in RULES["tierUnlocks"]:
		if round >= u[0]:
			tier = u[1]
	return tier


## JS createRun(warriorId, seed = Date.now()). Pass a seed: the wall-clock
## default is only for convenience and makes the run unreproducible.
## lobby: from Lobby.lobby_of(draft), the run's rivals. Runs without one
## (bots, tests, saves from before the draft) meet a random bot each round.
static func create_run(warrior_id: String, seed_value = null, lobby = null) -> Dictionary:
	if not GameData.warriors().has(warrior_id):
		push_error("Unknown warrior: %s" % warrior_id)
		return {}
	if seed_value == null:
		seed_value = int(Time.get_unix_time_from_system() * 1000)
	var w := GameData.warrior(warrior_id)
	var run := {
		"version": 1,
		"warriorId": warrior_id,
		"seed": Rng.seed_string(seed_value),
		"round": 1,
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"lives": RULES["lives"],
		"gold": RULES["startGold"],
		"rerolls": 0,
		"loadout": Builds.kit_to_loadout(w["startingKit"]),
		"perks": [],
		"tactics": GameData.default_tactics().duplicate(),
		"shop": [],
		"history": [],
		"status": "shopping", # "shopping" | "won" | "lost"
	}
	if lobby != null:
		run["lobby"] = lobby.duplicate(true)
	roll_shop(run)
	return run


## Can this item still do anything for the run? (Not a maxed duplicate or an owned perk.)
static func _still_useful(run: Dictionary, item: Dictionary) -> bool:
	if item["kind"] == "perk":
		return not run["perks"].has(item["id"])
	var cur = run["loadout"].get(item["slot"])
	return not (cur != null and cur["id"] == item["id"] and cur["q"] >= GameData.const_value("MAX_QUALITY"))


static func roll_shop(run: Dictionary) -> void:
	var rng := Rng.new("%s:shop:%d:%d" % [run["seed"], int(run["round"]), int(run["rerolls"])])
	var tier := max_tier(int(run["round"]))
	var culture: String = GameData.warrior(run["warriorId"])["culture"]
	var entries: Array = []
	for it in GameData.items_for_culture(culture):
		if it["tier"] <= tier and _still_useful(run, it):
			entries.append([it["id"], RULES["newestTierWeight"] if it["tier"] == tier else 1])
	var shop: Array = []
	while shop.size() < RULES["shopSize"] and not entries.is_empty():
		var id = rng.weighted(entries)
		shop.append(id)
		for k in entries.size():
			if entries[k][0] == id:
				entries.remove_at(k)
				break
	run["shop"] = shop


static func refund_for(entry: Dictionary) -> int:
	return floori(float(GameData.item(entry["id"])["cost"]) * entry["q"] * RULES["sellRefund"])


## What buying shop slot `i` would do, for UI labels and bots, or null.
## {item, action, cost} plus toQ (upgrade) or replaces and refund (replace).
static func preview_buy(run: Dictionary, i: int) -> Variant:
	var shop: Array = run["shop"]
	if i < 0 or i >= shop.size() or shop[i] == null:
		return null
	var id: String = shop[i]
	var item := GameData.item(id)
	if item["kind"] == "perk":
		return {"item": item, "action": "perks-full" if run["perks"].size() >= RULES["maxPerks"] else "learn", "cost": item["cost"]}
	var cur = run["loadout"].get(item["slot"])
	if cur != null and cur["id"] == id:
		return {"item": item, "action": "upgrade", "toQ": int(cur["q"]) + 1, "cost": item["cost"]}
	if cur != null:
		return {"item": item, "action": "replace", "replaces": cur, "refund": refund_for(cur), "cost": item["cost"]}
	return {"item": item, "action": "equip", "cost": item["cost"]}


static func buy(run: Dictionary, i: int) -> Dictionary:
	var p = preview_buy(run, i)
	if p == null:
		return _err("Nothing there.")
	if run["gold"] < p["cost"]:
		return _err("Not enough gold.")
	var item: Dictionary = p["item"]
	match p["action"]:
		"perks-full":
			return _err("Training slots full (%d). Sell one first." % RULES["maxPerks"])
		"learn":
			run["perks"].append(item["id"])
		"upgrade":
			run["loadout"][item["slot"]]["q"] = mini(int(GameData.const_value("MAX_QUALITY")), p["toQ"])
		"replace":
			run["gold"] += p["refund"]
			run["loadout"][item["slot"]] = {"id": item["id"], "q": 1}
		"equip":
			run["loadout"][item["slot"]] = {"id": item["id"], "q": 1}
	run["gold"] -= int(p["cost"])
	run["shop"][i] = null
	return _ok()


static func sell_slot(run: Dictionary, slot: String) -> Dictionary:
	var cur = run["loadout"].get(slot)
	if cur == null:
		return _err("Empty slot.")
	run["gold"] += refund_for(cur)
	run["loadout"][slot] = null
	return _ok()


static func sell_perk(run: Dictionary, perk_id: String) -> Dictionary:
	var idx: int = run["perks"].find(perk_id)
	if idx < 0:
		return _err("Not learned.")
	run["perks"].remove_at(idx)
	run["gold"] += floori(float(GameData.item(perk_id)["cost"]) * RULES["sellRefund"])
	return _ok()


static func reroll(run: Dictionary) -> Dictionary:
	if run["gold"] < RULES["rerollCost"]:
		return _err("Not enough gold.")
	run["gold"] -= RULES["rerollCost"]
	run["rerolls"] = int(run["rerolls"]) + 1
	roll_shop(run)
	return _ok()


static func set_tactic(run: Dictionary, key: String, value: String) -> Dictionary:
	var options = GameData.tactic_options().get(key)
	if options == null or not options.any(func(o): return o["id"] == value):
		return _err("Unknown tactic.")
	run["tactics"][key] = value
	return _ok()


static func to_build(run: Dictionary) -> Dictionary:
	return {
		"warriorId": run["warriorId"],
		"loadout": run["loadout"].duplicate(true),
		"perks": run["perks"].duplicate(),
		"tactics": run["tactics"].duplicate(),
	}


static func interest_for(gold: int) -> int:
	return mini(RULES["interestMax"], floori(gold / float(RULES["interestPer"])))


static func next_round(run: Dictionary) -> void:
	var interest := interest_for(int(run["gold"]))
	run["lastIncome"] = {"base": RULES["goldPerRound"], "interest": interest}
	run["round"] = int(run["round"]) + 1
	run["gold"] += RULES["goldPerRound"] + interest
	run["rerolls"] = 0
	roll_shop(run)


## outcome: "win" | "loss" | "draw". summary's keys are added to the history entry.
static func record_result(run: Dictionary, outcome: String, summary := {}) -> void:
	var entry := {"round": run["round"], "outcome": outcome}
	entry.merge(summary, true)
	run["history"].append(entry)
	if outcome == "win":
		run["wins"] += 1
	elif outcome == "loss":
		run["losses"] += 1
		run["lives"] -= 1
	else:
		run["draws"] += 1

	if run["wins"] >= RULES["winsToFinish"]:
		run["status"] = "won"
	elif run["lives"] <= 0:
		run["status"] = "lost"
	else:
		run["status"] = "shopping"
		next_round(run)
