class_name Synergies
extends RefCounted
## Port of the logic in src/data/synergies.js. The synergy data (ids, names,
## mods, need) comes from data/synergies.json; the `progress` and `possible`
## functions, which are code in JS, are ported by hand below.
## Gate: tests/golden/fighters.json (synergyStatus).
##
## ctx = {warriorId, loadout, perks, weight}, as in JS.

## warriorId -> Array of synergy defs the warrior could ever activate.
static var _possible_cache: Dictionary = {}


## JS item(ctx, slot): the item in a slot, or null.
static func _item(ctx: Dictionary, slot: String) -> Variant:
	var e = ctx["loadout"].get(slot)
	return null if e == null else GameData.item(e["id"])


## JS isOneOf(ctx, slot, ids).
static func _is_one_of(ctx: Dictionary, slot: String, ids: Array) -> bool:
	var e = ctx["loadout"].get(slot)
	return e != null and ids.has(e["id"])


## JS n(...conds): how many conditions are truthy.
static func _n(conds: Array) -> int:
	var count := 0
	for c in conds:
		if c:
			count += 1
	return count


static func _pool_has(pool: Array, pred: Callable) -> bool:
	return pool.any(pred)


static func _grapple_perk(it: Dictionary) -> bool:
	if it["kind"] != "perk":
		return false
	var mods = it.get("mods")
	return (0.0 if mods == null else float(mods.get("grapple", 0.0))) > 0


## Declarative signatures (JS `parts`): how many slots hold one of their
## items; `perks` counts a training from its list.
static func _parts_have(parts: Dictionary, ctx: Dictionary) -> int:
	var have := 0
	for slot in parts:
		var ids: Array = parts[slot]
		if (ctx["perks"].any(func(p): return ids.has(p)) if slot == "perks" else _is_one_of(ctx, slot, ids)):
			have += 1
	return have


## Number of satisfied requirements: `have` in JS's progress(ctx).
static func progress_have(id: String, ctx: Dictionary) -> int:
	match id:
		"full-harness":
			var have := 0
			for s in GameData.const_value("ARMOR_SLOTS"):
				if ctx["loadout"].get(s) != null:
					have += 1
			return have
		"sword-and-board":
			var main = _item(ctx, "main")
			return _n([main != null and main["hands"] == 1, _item(ctx, "shield") != null])
		"skirmisher":
			return _n([_item(ctx, "ranged") != null, ctx["weight"] <= GameData.skirmisher_max_weight()])
		"clinch-fighter":
			var has_grapple := false
			for p in ctx["perks"]:
				if _grapple_perk(GameData.item(p)):
					has_grapple = true
					break
			return _n([_item(ctx, "dagger") != null, has_grapple])
		"bushi-arsenal":
			return _n([_item(ctx, "ranged") != null, _item(ctx, "long") != null, _item(ctx, "main") != null])
		"white-harness":
			var have := 0
			for s in GameData.const_value("ARMOR_SLOTS"):
				var it = _item(ctx, s)
				if it != null and it.get("material") == "plate":
					have += 1
			return have
		"shield-and-spear":
			return _n([_is_one_of(ctx, "long", ["viking-spear"]), _is_one_of(ctx, "shield", ["round-shield"])])
		"legionary-kit":
			return _n([
				_is_one_of(ctx, "ranged", ["pilum"]),
				_is_one_of(ctx, "main", ["gladius", "spatha"]),
				_is_one_of(ctx, "shield", ["scutum"]),
			])
		"hoplite-panoply":
			return _n([
				_is_one_of(ctx, "long", ["dory"]),
				_is_one_of(ctx, "shield", ["aspis"]),
				_is_one_of(ctx, "torso", ["linothorax", "bronze-cuirass"]),
				_is_one_of(ctx, "head", ["corinthian-helm"]),
			])
		"jaguar-regalia":
			return _n([
				_is_one_of(ctx, "main", ["macuahuitl", "great-macuahuitl"]),
				_is_one_of(ctx, "shield", ["chimalli"]),
				_is_one_of(ctx, "head", ["jaguar-helm"]),
			])
	push_error("Synergies: no progress function for %s" % id)
	return 0


## JS possible(pool), for synergies open to any warrior (warriors == null).
static func possible(id: String, pool: Array) -> bool:
	match id:
		"full-harness":
			for s in GameData.const_value("ARMOR_SLOTS"):
				if not _pool_has(pool, func(it): return it["kind"] == "armor" and it.get("slot") == s):
					return false
			return true
		"sword-and-board":
			return _pool_has(pool, func(it): return it.get("slot") == "main" and it.get("hands") == 1) \
				and _pool_has(pool, func(it): return it["kind"] == "shield")
		"skirmisher":
			return _pool_has(pool, func(it): return it.get("slot") == "ranged")
		"clinch-fighter":
			return _pool_has(pool, func(it): return it.get("slot") == "dagger") and _pool_has(pool, _grapple_perk)
	push_error("Synergies: no possible function for %s" % id)
	return false


## JS synergiesFor(warriorId, culture): the synergies a warrior could ever activate.
static func synergies_for(warrior_id: String, culture: String) -> Array:
	if not _possible_cache.has(warrior_id):
		var pool := GameData.items_for_culture(culture)
		var list: Array = []
		for s in GameData.synergy_defs():
			var warriors = s["warriors"]
			if warriors != null:
				if warriors.has(warrior_id):
					list.append(s)
			elif possible(s["id"], pool):
				list.append(s)
		_possible_cache[warrior_id] = list
	return _possible_cache[warrior_id]


## JS synergyTiers: a synergy's breakpoints, lowest first: its partial
## sets, then the full set.
static func synergy_tiers(s: Dictionary) -> Array:
	var tiers: Array = []
	if s.get("partial") != null:
		tiers.append_array(s["partial"])
	tiers.append({"need": s["need"], "mods": s["mods"], "effect": s["effect"]})
	return tiers


## JS synergyStatus(ctx, culture): every relevant synergy with progress.
## Returns [{id, name, req, effect, mods, have, need, active, tier, tiers}, ...]:
## tier counts the breakpoints reached; effect and mods are that
## breakpoint's (the full set's while none is); need is the full set's.
static func synergy_status(ctx: Dictionary, culture: String) -> Array:
	var out: Array = []
	for s in synergies_for(ctx["warriorId"], culture):
		var have := _parts_have(s["parts"], ctx) if s.get("parts") != null else progress_have(s["id"], ctx)
		var tiers := synergy_tiers(s)
		var tier := tiers.filter(func(t): return have >= int(t["need"])).size()
		var at: Dictionary = tiers[maxi(0, tier - 1)]
		out.append({
			"id": s["id"], "name": s["name"], "req": s["req"],
			"effect": at["effect"] if tier > 0 else s["effect"], "mods": at["mods"] if tier > 0 else s["mods"],
			"have": have, "need": int(s["need"]), "active": tier > 0, "tier": tier,
			"tiers": tiers.map(func(t): return {"need": t["need"], "effect": t["effect"]}),
		})
	return out


## For tests and tools after the data is reloaded.
static func clear_cache() -> void:
	_possible_cache.clear()
