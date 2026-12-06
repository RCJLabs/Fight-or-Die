class_name Builds
extends RefCounted
## Port of src/engine/builds.js. A Build is plain JSON, so it can be saved,
## shared, or uploaded later as an opponent snapshot:
##   {warriorId, loadout: {slot: {id, q} or null}, perks: [String], tactics}


## Every gear slot, empty.
static func empty_loadout() -> Dictionary:
	var out := {}
	for s in GameData.const_value("GEAR_SLOTS"):
		out[s] = null
	return out


## {slot: itemId} -> loadout with quality 1.
static func kit_to_loadout(kit: Dictionary) -> Dictionary:
	var loadout := empty_loadout()
	for slot in kit:
		loadout[slot] = {"id": kit[slot], "q": 1}
	return loadout


## The "standard" historical loadout, used by Settle the debate (kit sides).
static func iconic_build(warrior_id: String) -> Dictionary:
	var w := GameData.warrior(warrior_id)
	var tactics: Dictionary = GameData.default_tactics().duplicate()
	tactics.merge(w["iconicTactics"], true)
	return {
		"warriorId": warrior_id,
		"loadout": kit_to_loadout(w["iconicKit"]),
		"perks": w["iconicPerks"].duplicate(),
		"tactics": tactics,
	}
