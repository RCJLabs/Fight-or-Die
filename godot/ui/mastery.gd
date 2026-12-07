class_name Mastery
extends RefCounted
## Warrior mastery (src/data/kits.js MASTERY): XP from playing a warrior,
## read from its record (Main.records): one for each fight won, crownXp
## for each crown, what run contracts paid (contractXp, Contracts) and a complete codex
## (codexXp, Codex). So runs from before mastery count, and devices
## that share records (SaveSync) share mastery.
##
## Level 3 unlocks the warrior's alternate starting kit (GameData.alt_kits,
## Run.create_run kit); the others are cosmetic: badges, and a trim on the
## tunic at levels 2 (silver) and 5 (gold).
##
## UI layer only: a run knows its kit, not how it was unlocked.

const SILVER := Color("#c9ccd1")
const GOLD := Color("#e0b34a")


static func xp(records: Dictionary, warrior_id: String) -> int:
	var r := PlayerStats.record(records.get(warrior_id))
	return int(r["won"]) + int(GameData.mastery()["crownXp"]) * int(r["crowns"]) + int(r["contractXp"]) + int(r["codexXp"])


## The level XP reaches: 0–5.
static func level_for(points: int) -> int:
	var level := 0
	for l in GameData.mastery()["levels"]:
		if points >= int(l["xp"]):
			level = int(l["level"])
	return level


static func level(records: Dictionary, warrior_id: String) -> int:
	return level_for(xp(records, warrior_id))


static func top_level() -> int:
	return GameData.mastery()["levels"].size()


## The next level's {level, xp, unlock}, or {} at the top.
static func next_level(points: int) -> Dictionary:
	for l in GameData.mastery()["levels"]:
		if points < int(l["xp"]):
			return l
	return {}


## Whether the warrior's alternate kit is unlocked.
static func alt_kit_open(records: Dictionary, warrior_id: String) -> bool:
	return GameData.alt_kits().has(warrior_id) and level(records, warrior_id) >= int(GameData.mastery()["kitLevel"])


## The tunic trim the level earns, or transparent for none.
static func trim(records: Dictionary, warrior_id: String) -> Color:
	var l := level(records, warrior_id)
	if l >= 5:
		return GOLD
	if l >= 2:
		return SILVER
	return Color.TRANSPARENT


## The badge's color for a level: bronze, silver (4), gold (5).
static func badge_color(l: int) -> Color:
	if l >= 5:
		return GOLD
	if l >= 4:
		return SILVER
	return Color("#b07a4a")


## "Mastery 3 · 34 XP, 16 to level 4" and what it unlocks.
static func progress_text(records: Dictionary, warrior_id: String) -> String:
	var points := xp(records, warrior_id)
	var l := level_for(points)
	var nxt := next_level(points)
	if nxt.is_empty():
		return "Mastery %d (mastered) · %d XP" % [l, points]
	return "Mastery %d · %d XP, %d to level %d: %s" % [l, points, int(nxt["xp"]) - points, int(nxt["level"]), str(nxt["unlock"]).to_lower()]
