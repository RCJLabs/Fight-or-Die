class_name GearValue
extends RefCounted
## JS src/engine/gear-value.js: what a piece of gear adds in a fight, for the
## bots' shopping. A build's fight strength is the damage it deals per tick
## over the damage it takes, against every warrior's iconic build, weighted
## by how much of a fight happens at each range (BOT_RULES.valueBands). A swap
## or upgrade is worth the relative change in strength (gear_gain).
##
## The per-item values come worked out from JS (GameData.gear_values(),
## godot/data/gear-values.json); this sums them for a loadout, with the same
## arithmetic in the same order as the JS, so bot drafts match it exactly
## (golden fixtures).

const _BANDS := 4
const _LOCATIONS := ["head", "torso", "arms", "legs"]

## warriorId -> mods
static var _passives := {}
## Data read on every call, kept here.
static var _ready := false
static var _bands_w := []
static var _weapon_slots := []
static var _gear_slots := []
static var _qb_block := 0.0
static var _offense := {}
static var _armor := {}
static var _none := {}
## BOT_RULES.signatureValue: effect key -> share of strength per unit.
static var _sig_value := {}


static func _init_data() -> void:
	if _ready:
		return
	_ready = true
	_bands_w = GameData.bot_rules()["valueBands"]
	_weapon_slots = GameData.const_value("WEAPON_SLOTS")
	_gear_slots = GameData.const_value("GEAR_SLOTS")
	_qb_block = float(GameData.const_value("QUALITY_BONUS")["block"])
	var gv := GameData.gear_values()
	_offense = gv["offense"]
	_armor = gv["armor"]
	_none = gv["none"]
	_sig_value = GameData.bot_rules()["signatureValue"]


## The warrior's passive mods over zero (JS passiveMods).
static func _passive_mods(warrior_id: String) -> Dictionary:
	var m = _passives.get(warrior_id)
	if m != null:
		return m
	m = Fighter.ZERO_MODS.duplicate()
	var pm: Dictionary = GameData.warrior(warrior_id)["passive"].get("mods", {})
	for k in pm:
		m[k] = float(m.get(k, 0.0)) + float(pm[k])
	_passives[warrior_id] = m
	return m


## A one-handed melee weapon to hold a shield with (JS shieldHand).
static func _shield_hand(loadout: Dictionary) -> bool:
	for slot in _weapon_slots:
		var e = loadout.get(slot)
		if e != null and slot != "ranged" and GameData.item(e["id"]).get("hands") == 1:
			return true
	return false


## [dealt, taken]: damage per tick the loadout deals and takes against the
## field (JS strength). extra: {power, defense} on top, as drill gives.
static func strength(loadout: Dictionary, warrior_id: String, extra = null) -> PackedFloat64Array:
	_init_data()
	var offs: Array = []
	for slot in _weapon_slots:
		var e = loadout.get(slot)
		if e != null:
			offs.append(_offense[e["id"]][int(e["q"]) - 1])
	var dealt := 0.0
	for b in _BANDS:
		var best := 0.0
		for o in offs:
			if float(o[b]) > best:
				best = float(o[b])
		dealt += float(_bands_w[b]) * best
	var pm := _passive_mods(warrior_id)
	var se = loadout.get("shield")
	var shield_on: bool = se != null and _shield_hand(loadout)
	var weight := 0.0
	var rank := 0.0
	# Signature effects the rest doesn't count, at their measured worth.
	var sig := 1.0
	for slot in _gear_slots:
		var e = loadout.get(slot)
		if e == null:
			continue
		var item := GameData.item(e["id"])
		weight += Fighter.item_weight(item)
		rank += float(item.get("rank", 0.0))
		if slot == "shield" and not shield_on:
			continue
		for key in _sig_value:
			if item.has(key):
				sig *= 1 + float(_sig_value[key]) * float(item[key])
	var burden := maxf(0.2, 1 + float(pm["weightPenalty"]))
	var dodge := maxf(0, 0.12 - (weight * burden) / 250) + Formulas.FOOTWORK_DODGE * float(pm["mobility"]) + float(pm["defense"]) + rank
	if extra != null:
		dodge += float(extra["defense"])
		sig *= 1 + float(extra["power"])
	var sh := 0.0
	if shield_on:
		sh = float(GameData.item(se["id"])["block"]) + _qb_block * (int(se["q"]) - 1) + float(pm["block"])
	var taken := 0.0
	for loc in _LOCATIONS:
		var e = loadout.get(loc)
		var a: Array = _armor[e["id"]][int(e["q"]) - 1] if e != null else _none[loc]
		taken += float(a[0]) - dodge * float(a[1]) - sh * float(a[2])
	return PackedFloat64Array([dealt * sig, taken])


## The relative change in the run's fight strength from putting `entry`
## ({id, q}, or null) in `slot` (JS gearGain). now: the run's strength, if
## the caller has it.
static func gear_gain(run: Dictionary, slot: String, entry, now = null) -> float:
	if now == null:
		now = strength(run["loadout"], run["warriorId"])
	var loadout: Dictionary = run["loadout"].duplicate()
	loadout[slot] = entry
	var next := strength(loadout, run["warriorId"])
	if now[0] <= 0 or next[1] <= 0:
		return 1.0 if next[0] > 0 else 0.0
	return (next[0] * now[1]) / (now[0] * next[1]) - 1
