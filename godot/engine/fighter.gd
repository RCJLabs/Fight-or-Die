class_name Fighter
extends RefCounted
## Port of src/engine/fighter.js: a Build (plain JSON) turned into the derived
## stats combat works with. Pure: no fight state lives here, so fights and
## their clones share one Fighter. Gate: tests/golden/fighters.json.
##
## Fields mirror JS's deriveFighter result:
##   warrior, name, weapons, armor, shield, weight, mods, synergies, tactics,
##   staminaMax -> stamina_max, weightMult -> weight_mult,
##   baseMobility -> base_mobility
## Weapons are item Dictionaries copied with quality applied (q, accuracy,
## attacks, and ammo for ranged); armor[slot] = {item, q, material, coverage};
## shield = {item, q, block} or null. Never mutate them.

## Same keys and order as JS ZERO_MODS.
const ZERO_MODS := {
	"accuracy": 0.0, # all attacks
	"rangedAccuracy": 0.0,
	"power": 0.0, # damage multiplier, additive (+0.1 = +10%)
	"firstStrike": 0.0,
	"grapple": 0.0,
	"takedown": 0.0,
	"gapFinding": 0.0,
	"staminaMax": 0.0,
	"weightPenalty": 0.0,
	"defense": 0.0,
	"mobility": 0.0,
	"coverage": 0.0, # added to every armor piece
	"block": 0.0, # added to the shield
	"ammo": 0.0, # added to every ranged weapon
}

var warrior: Dictionary
var name: String
var weapons: Array[Dictionary] = []
var armor: Dictionary = {}
var shield = null ## Dictionary or null
var weight: float = 0.0
var mods: Dictionary
var synergies: Array[String] = []
var tactics: Dictionary
var stamina_max: float
var weight_mult: float
var base_mobility: float
## How much faster wounds bleed on this battlefield (arenas.json `bleed`).
var bleed_mult: float = 1.0

## Formulas.best_attack results against each opponent fighter. Valid for the
## Fighter's lifetime because nothing it depends on changes during a fight:
## opponent instance id -> weapon id -> location -> {attack, exp}.
var best_attack_cache: Dictionary = {}
## Formulas.best_attack_exps: opponent instance id -> weapon id -> exps.
var best_attack_exps_cache: Dictionary = {}


static func _add_mods(target: Dictionary, add) -> void:
	if add == null:
		return
	for k in add:
		target[k] = float(target.get(k, 0.0)) + float(add[k])


## JS scaleWeapon(item, q).
## JS gripWeapon: an item's alternate grip (`grip`) as a second profile,
## with its own bands and attacks; drops holdOff and firstBlow. gripOf names
## it for the log.
static func grip_weapon(w: Dictionary) -> Dictionary:
	var g: Dictionary = w["grip"]
	var qb: Dictionary = GameData.const_value("QUALITY_BONUS")
	var k := int(w["q"]) - 1
	var out := w.duplicate()
	out.erase("grip")
	out.erase("holdOff")
	out.erase("firstBlow")
	out["gripOf"] = g["name"]
	out["bands"] = g["bands"]
	var attacks: Array = []
	for a in g["attacks"]:
		var scaled: Dictionary = a.duplicate()
		scaled["power"] = float(a["power"]) * (1 + float(qb["power"]) * k)
		attacks.append(scaled)
	out["attacks"] = attacks
	out["accuracy"] = float(w["accuracy"]) + float(g.get("accuracy", 0.0))
	out["gapFinding"] = float(w.get("gapFinding", 0.0)) + float(g.get("gapFinding", 0.0))
	return out


static func _scale_weapon(item: Dictionary, q: int) -> Dictionary:
	var k := q - 1
	var qb: Dictionary = GameData.const_value("QUALITY_BONUS")
	var w := item.duplicate()
	w["q"] = q
	w["accuracy"] = float(item["accuracy"]) + float(qb["accuracy"]) * k
	var attacks: Array = []
	for a in item["attacks"]:
		var scaled: Dictionary = a.duplicate()
		scaled["power"] = float(a["power"]) * (1 + float(qb["power"]) * k)
		attacks.append(scaled)
	w["attacks"] = attacks
	return w


## entry.q ?? 1, as an int.
static func _quality(entry: Dictionary) -> int:
	var q = entry.get("q")
	return 1 if q == null else int(q)


## JS itemWeight(item): the weight an item counts for, less the share a
## `fitted` signature takes off.
static func item_weight(item: Dictionary) -> float:
	return float(item["weight"]) * (1 - float(item.get("fitted", 0.0)))


## JS totalWeight(build): carried weight, summed in GEAR_SLOTS order.
static func total_weight(build: Dictionary) -> float:
	var w := 0.0
	var loadout: Dictionary = build["loadout"]
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = loadout.get(slot)
		if e != null:
			w += item_weight(GameData.item(e["id"]))
	return w


## JS buildSynergies(build): synergy progress for a build.
static func build_synergies(build: Dictionary) -> Array:
	var warrior_data := GameData.warrior(build["warriorId"])
	var perks = build.get("perks")
	return Synergies.synergy_status(
		{
			"warriorId": build["warriorId"],
			"loadout": build["loadout"],
			"perks": [] if perks == null else perks,
			"weight": total_weight(build),
		},
		warrior_data["culture"],
	)


## JS deriveFighter(build, arenaId, foeMods).
## arena_id: the battlefield (GameData.arenas()), whose effects apply on top
## of the build. foe_mods: what the opponent's battle order does to this
## fighter (GameData.orders() `foe`).
static func derive(build: Dictionary, arena_id = null, foe_mods = null) -> Fighter:
	var warrior_id: String = build["warriorId"]
	if not GameData.warriors().has(warrior_id):
		push_error("Unknown warrior: %s" % warrior_id)
		return null
	var f := Fighter.new()
	f.warrior = GameData.warrior(warrior_id)
	f.name = f.warrior["name"]

	var active: Array = build_synergies(build).filter(func(s): return s["active"])
	f.mods = ZERO_MODS.duplicate()
	_add_mods(f.mods, f.warrior["passive"].get("mods"))
	var perks = build.get("perks")
	if perks != null:
		for perk_id in perks:
			if GameData.items().has(perk_id):
				_add_mods(f.mods, GameData.item(perk_id).get("mods"))
	var relics = build.get("relics")
	if relics != null:
		for relic_id in relics:
			if GameData.items().has(relic_id):
				_add_mods(f.mods, GameData.item(relic_id).get("mods"))
	for _i in int(build.get("drill", 0)):
		_add_mods(f.mods, GameData.const_value("DRILL")["mods"])
	for s in active:
		_add_mods(f.mods, s["mods"])
	# Team synergies (Duo: data/teams.js), worked out from both partners'
	# builds before the fight (Duo.with_team).
	for tid in build.get("team", []):
		var ts = GameData.team_synergy(tid)
		if ts == null:
			push_error("Unknown team synergy: %s" % tid)
			return null
		_add_mods(f.mods, ts["mods"])
	var order_id = build.get("order")
	if order_id != null:
		if GameData.order(order_id) == null:
			push_error("Unknown order: %s" % order_id)
			return null
		_add_mods(f.mods, GameData.order(order_id).get("mods"))
	# Weather gear (a supply's `arena`) works only on its battlefield.
	var supply_misfire := 0.0
	for sid in build.get("supplies", []):
		var sup = GameData.supply(sid)
		if sup == null:
			push_error("Unknown supply: %s" % sid)
			return null
		if sup.get("arena") != null and sup["arena"] != arena_id:
			continue
		_add_mods(f.mods, sup.get("mods"))
		supply_misfire += float(sup.get("misfire", 0.0))
	var arena = null
	if arena_id != null:
		if not GameData.arenas().has(arena_id):
			push_error("Unknown arena: %s" % arena_id)
			return null
		arena = GameData.arenas()[arena_id]
		_add_mods(f.mods, arena.get("mods"))
		if arena.get("bleed") != null:
			f.bleed_mult = float(arena["bleed"])
	if foe_mods != null:
		_add_mods(f.mods, foe_mods)

	var qb: Dictionary = GameData.const_value("QUALITY_BONUS")
	var loadout: Dictionary = build["loadout"]
	for slot in GameData.const_value("GEAR_SLOTS"):
		var entry = loadout.get(slot)
		if entry == null:
			continue
		if not GameData.items().has(entry["id"]):
			push_error("Unknown item: %s" % entry["id"])
			return null
		var item := GameData.item(entry["id"])
		var q := _quality(entry)
		f.weight += item_weight(item)
		# `rank`: blows at the wearer land less.
		if item.has("rank"):
			f.mods["defense"] = float(f.mods["defense"]) + float(item["rank"])
		match item["kind"]:
			"weapon":
				var w := _scale_weapon(item, q)
				if w["slot"] == "ranged":
					w["ammo"] = float(w.get("ammo", 0.0)) + float(f.mods["ammo"])
				if arena != null:
					if arena.get("misfire") and w.get("misfire"):
						w["misfire"] = minf(0.9, float(w["misfire"]) + float(arena["misfire"]))
					var slot_acc: Dictionary = arena.get("slotAccuracy", {})
					if slot_acc.has(w["slot"]):
						w["accuracy"] = float(w["accuracy"]) + float(slot_acc[w["slot"]])
				if supply_misfire != 0.0 and w.get("misfire"):
					w["misfire"] = maxf(0.0, float(w["misfire"]) + supply_misfire)
				f.weapons.append(w)
				if w.get("grip") != null:
					f.weapons.append(grip_weapon(w))
			"armor":
				f.armor[item["slot"]] = {
					"item": item,
					"q": q,
					"material": GameData.materials()[item["material"]],
					"coverage": minf(0.98, float(item["coverage"]) + float(qb["coverage"]) * (q - 1) + float(f.mods["coverage"])),
				}
			"shield":
				f.shield = {"item": item, "q": q, "block": float(item["block"]) + float(qb["block"]) * (q - 1) + float(f.mods["block"])}
	# A `shieldHook` shield hooks the opponent's aside, so blows with a
	# one-handed weapon (the shield still in hand) get past more of it.
	if f.shield != null and f.shield["item"].has("shieldHook"):
		var hook := float(f.shield["item"]["shieldHook"])
		for w in f.weapons:
			if w.get("hands") == 1 and w["slot"] != "ranged":
				w["hooksShield"] = 1 - (1 - float(w.get("hooksShield", 0.0))) * (1 - hook)

	for s in active:
		f.synergies.append(s["id"])
	f.tactics = GameData.default_tactics().duplicate()
	var build_tactics = build.get("tactics")
	if build_tactics != null:
		f.tactics.merge(build_tactics, true)
	f.stamina_max = 100 + float(f.mods["staminaMax"])
	# Stamina cost multiplier from carried weight. 25 kg ~ 1.5x before perks.
	f.weight_mult = 1 + (f.weight / 50) * Formulas.weight_burden(f)
	# Footwork: used for range contests and escaping a clinch.
	f.base_mobility = 1 - f.weight / 50 + float(f.mods["mobility"])
	return f
