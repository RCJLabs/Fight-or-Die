class_name PlayerStats
extends RefCounted
## Your stats across runs, for the stats view (achievements.gd): the
## warriors you beat and lost to, the champions, the gear you buy most and
## your best runs. Kept beside the warrior records (Main.records, which
## holds runs, wins, rounds reached and crowns per warrior) in records.json,
## and carried by save codes (SaveSync).
##
##   {items: {itemId: times bought},
##    foes: {warriorId: {won, lost}},       # ordinary rounds
##    champions: {championId: {won, lost}},
##    top: [{seed, warriorId, wins, losses, round, crowned, heroic, date}]}
##
## UI layer only, like the records: nothing here touches a run.

const TOP := 5
## A warrior record's counts: runs, the best wins in one run, crowns, fights
## fought and won, and the rounds reached added up (for the average) over
## the runs `tracked` (records from before these stats have runs but no
## fights).
const RECORD_KEYS := ["runs", "best", "crowns", "fights", "won", "rounds", "tracked"]


static func empty() -> Dictionary:
	return {"items": {}, "foes": {}, "champions": {}, "top": []}


## A stats dictionary read back from a file or a save code, cleaned up.
static func from(d) -> Dictionary:
	var out := empty()
	if not (d is Dictionary):
		return out
	if d.get("items") is Dictionary:
		for id in d["items"]:
			if GameData.items().has(id):
				out["items"][id] = int(d["items"][id])
	for k in ["foes", "champions"]:
		if not (d.get(k) is Dictionary):
			continue
		var known: Dictionary = GameData.warriors() if k == "foes" else GameData.champions()
		for id in d[k]:
			var r = d[k][id]
			if known.has(id) and r is Dictionary:
				out[k][id] = {"won": int(r.get("won", 0)), "lost": int(r.get("lost", 0))}
	if d.get("top") is Array:
		for t in d["top"]:
			if t is Dictionary and GameData.warriors().has(t.get("warriorId")) and t.get("seed") != null:
				out["top"].append({"seed": str(t["seed"]), "warriorId": t["warriorId"], "wins": int(t.get("wins", 0)),
					"losses": int(t.get("losses", 0)), "round": int(t.get("round", 0)), "crowned": t.get("crowned", false) == true,
					"heroic": int(t.get("heroic", 0)), "date": str(t.get("date", ""))})
		out["top"] = _best(out["top"])
	return out


## A warrior record with every count, zero for those it lacks.
static func record(r) -> Dictionary:
	var out := {}
	for k in RECORD_KEYS:
		out[k] = int(r.get(k, 0)) if r is Dictionary else 0
	return out


## An item bought in the shop.
static func bought(stats: Dictionary, item_id: String) -> void:
	stats["items"][item_id] = int(stats["items"].get(item_id, 0)) + 1


## A run just ended: its fights, and the run itself if it's among your best.
## date: "YYYY-MM-DD".
static func record_run(stats: Dictionary, rec: Dictionary, r: Dictionary, date: String) -> void:
	for h in r["history"]:
		var won: bool = h["outcome"] == "win"
		var lost: bool = h["outcome"] == "loss"
		rec["fights"] += 1
		if won:
			rec["won"] += 1
		var key: String = "champions" if h.has("champion") else "foes"
		var id = h.get("champion") if h.has("champion") else h.get("opponent")
		if id == null or not (won or lost):
			continue
		var f: Dictionary = stats[key].get(id, {"won": 0, "lost": 0})
		f["won" if won else "lost"] += 1
		stats[key][id] = f
	rec["rounds"] += int(r["round"])
	rec["tracked"] += 1
	var top: Array = stats["top"]
	top.append({"seed": Rng.seed_string(r["seed"]), "warriorId": r["warriorId"], "wins": int(r["wins"]),
		"losses": int(r["losses"]), "round": int(r["round"]), "crowned": r.get("crowned", false) == true,
		"heroic": int(r.get("heroic", 0)), "date": date})
	stats["top"] = _best(top)


## Best first: crowned, then wins, then the higher Heroic level, then fewer
## losses. One entry a run (by seed), TOP of them.
static func _best(runs: Array) -> Array:
	var seen := {}
	var out: Array = []
	for t in runs:
		if not seen.has(t["seed"]):
			seen[t["seed"]] = true
			out.append(t)
	out.sort_custom(func(a, b):
		if a["crowned"] != b["crowned"]:
			return a["crowned"]
		if a["wins"] != b["wins"]:
			return a["wins"] > b["wins"]
		if a["heroic"] != b["heroic"]:
			return a["heroic"] > b["heroic"]
		if a["losses"] != b["losses"]:
			return a["losses"] < b["losses"]
		return a["seed"] < b["seed"])
	return out.slice(0, TOP)


## Two devices' stats as one: the higher count of each (runs on different
## devices can't be told apart), and the best runs of both.
static func merge(mine: Dictionary, theirs) -> Dictionary:
	var t := from(theirs)
	var out := from(mine)
	for id in t["items"]:
		out["items"][id] = maxi(int(out["items"].get(id, 0)), int(t["items"][id]))
	for k in ["foes", "champions"]:
		for id in t[k]:
			var m: Dictionary = out[k].get(id, {"won": 0, "lost": 0})
			out[k][id] = {"won": maxi(m["won"], t[k][id]["won"]), "lost": maxi(m["lost"], t[k][id]["lost"])}
	out["top"] = _best(out["top"] + t["top"])
	return out


## The n entries of a {id: count} (or {id: {won, lost}} by `field`) with the
## highest counts, as [[id, count]]; ties by id. Zeros left out.
static func most(d: Dictionary, n: int, field := "") -> Array:
	var rows: Array = []
	for id in d:
		var v := int(d[id][field]) if field != "" else int(d[id])
		if v > 0:
			rows.append([id, v])
	rows.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else a[0] < b[0])
	return rows.slice(0, n)


## Totals over the warrior records: {runs, crowns, fights, won, rounds,
## tracked, best}.
static func totals(records: Dictionary) -> Dictionary:
	var out := {"runs": 0, "crowns": 0, "fights": 0, "won": 0, "rounds": 0, "tracked": 0, "best": 0}
	for id in records:
		var r := record(records[id])
		for k in ["runs", "crowns", "fights", "won", "rounds", "tracked"]:
			out[k] += r[k]
		out["best"] = maxi(out["best"], r["best"])
	return out
