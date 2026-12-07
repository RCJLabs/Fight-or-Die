class_name Codex
extends RefCounted
## The collection codex: for every item, the furthest you've taken it:
## fought with it (1), won a fight with it (2), been crowned with it (3).
## Kept in the stats (PlayerStats, stats["codex"] = {itemId: level}), so it
## syncs like them: two devices' codex merge to the higher level of each.
##
## A warrior's codex is the items of their culture. Win with every one of
## them and it's complete: the warrior's record gets XP mastery XP
## (codexXp, which Mastery.xp counts). settle() sets it, so it's paid once
## however the codex filled (here, or merged in from another device).
##
## UI layer only, like the records: a run never sees it.

const FOUGHT := 1
const WON := 2
const CROWNED := 3
const XP := 5
const NAMES := {1: "fought with", 2: "won with", 3: "crowned with"}


static func level(stats: Dictionary, id: String) -> int:
	return int(stats.get("codex", {}).get(id, 0))


## The run's items: the loadout's gear and its trainings.
static func run_items(run: Dictionary) -> Array:
	var out: Array = []
	for slot in run["loadout"]:
		var e = run["loadout"][slot]
		if e != null and not out.has(e["id"]):
			out.append(e["id"])
	for id in run["perks"]:
		if not out.has(id):
			out.append(id)
	return out.filter(func(id): return GameData.items().has(id))


## Marks the run's items to at least `to`. Returns the ids that went up.
static func mark(stats: Dictionary, run: Dictionary, to: int) -> Array:
	if not (stats.get("codex") is Dictionary):
		stats["codex"] = {}
	var up: Array = []
	for id in run_items(run):
		if level(stats, id) < to:
			stats["codex"][id] = to
			up.append(id)
	return up


## A fight just ended, with the run as it fought it: its items are fought
## with, or won with on a win.
static func mark_fight(stats: Dictionary, run: Dictionary, outcome: String) -> Array:
	return mark(stats, run, WON if outcome == "win" else FOUGHT)


## {total, fought, won, crowned} over a culture's items (each counts at
## every level it has reached).
static func progress(stats: Dictionary, culture: String) -> Dictionary:
	var p := {"total": 0, "fought": 0, "won": 0, "crowned": 0}
	for it in GameData.items_for_culture(culture):
		p["total"] += 1
		var l := level(stats, it["id"])
		if l >= FOUGHT:
			p["fought"] += 1
		if l >= WON:
			p["won"] += 1
		if l >= CROWNED:
			p["crowned"] += 1
	return p


static func complete(stats: Dictionary, culture: String) -> bool:
	var p := progress(stats, culture)
	return p["total"] > 0 and p["won"] >= p["total"]


## Pays every complete codex into its warrior's record. Returns the
## warriors newly paid.
static func settle(records: Dictionary, stats: Dictionary) -> Array:
	var paid: Array = []
	for wid in GameData.warrior_ids():
		if not complete(stats, wid):
			continue
		var rec := PlayerStats.record(records.get(wid))
		if int(rec["codexXp"]) >= XP:
			continue
		rec["codexXp"] = XP
		records[wid] = rec
		paid.append(wid)
	return paid


## "Codex: 14/26 won with · 3 crowned"
static func summary(stats: Dictionary, culture: String) -> String:
	var p := progress(stats, culture)
	if complete(stats, culture):
		return "Codex complete: won with all %d items · %d crowned with" % [p["total"], p["crowned"]]
	return "Codex: %d/%d won with · %d fought with · %d crowned with" % [p["won"], p["total"], p["fought"], p["crowned"]]
