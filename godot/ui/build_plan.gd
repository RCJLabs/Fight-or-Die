class_name BuildPlan
extends RefCounted
## A target build per warrior, set in the Armory (or from a market offer):
## one item per gear slot and up to Run.RULES.maxPerks trainings. The shop
## marks offers on the plan and says what's still missing and its price.
## UI state only, like the daily records: saved at Main.plans_path, never in
## a run or the profile, so it changes no rules and nothing online.
##
## A plan is an Array of item ids, in the order they were added.


## The plan with the item added: a gear item replaces the plan's item for
## that slot. Returns {plan, error}; error is "" unless the plan's
## trainings are full.
static func added(plan: Array, id: String) -> Dictionary:
	var it := GameData.item(id)
	if plan.has(id):
		return {"plan": plan, "error": ""}
	var out: Array = plan.duplicate()
	if it["kind"] == "perk":
		var perks := out.filter(func(x): return GameData.item(x)["kind"] == "perk").size()
		if perks >= int(Run.RULES["maxPerks"]):
			return {"plan": plan, "error": "Your plan has %d trainings already: take one off first." % int(Run.RULES["maxPerks"])}
	else:
		out = out.filter(func(x): return GameData.item(x)["slot"] != it["slot"])
	out.append(id)
	return {"plan": out, "error": ""}


## Whether the run holds the item, at any quality.
static func holds(run: Dictionary, id: String) -> bool:
	if run["perks"].has(id):
		return true
	for slot in run["loadout"]:
		var e = run["loadout"][slot]
		if e != null and e["id"] == id:
			return true
	return false


## How far the run is along its plan: {have: [ids], missing: [ids], gold,
## later: [ids] (missing and above the market's current tier)}.
static func progress(run: Dictionary, plan: Array) -> Dictionary:
	var have: Array = []
	var missing: Array = []
	var later: Array = []
	var gold := 0
	for id in plan:
		if holds(run, id):
			have.append(id)
			continue
		missing.append(id)
		var it := GameData.item(id)
		gold += int(it["cost"])
		if int(it["tier"]) > int(run.get("market", 1)):
			later.append(id)
	return {"have": have, "missing": missing, "gold": gold, "later": later}


## The plan in GEAR_SLOTS order, trainings last (for listing it).
static func sorted(plan: Array) -> Array:
	var order: Array = GameData.const_value("GEAR_SLOTS")
	var out := plan.duplicate()
	out.sort_custom(func(a, b):
		var ia := order.find(GameData.item(a)["slot"])
		var ib := order.find(GameData.item(b)["slot"])
		return (ia if ia >= 0 else 99) < (ib if ib >= 0 else 99))
	return out
