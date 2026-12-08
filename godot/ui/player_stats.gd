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
##    top: [{seed, warriorId, wins, losses, round, crowned, heroic, date}],
##    nemesis: {name, style, warriorId, beats, since},  # or absent
##    settled: [{name, warriorId, since, date}],        # nemeses you beat, latest first
##    kits: {warriorId: "alt"},                         # alternate kits chosen (Mastery)
##    codex: {itemId: 1|2|3}}                           # fought, won, crowned with (Codex)
##
## Your nemesis is the last rival bot who beat you NEMESIS_RULES.beats
## times in one run (src/data/rivals.js). They take a seat in your next
## drafts (Main._make_draft, Lobby.create_draft) until you beat them.
## `since` ("seed:round") tells one nemesis from another of the same name.
##
## UI layer only, like the records: nothing here touches a run.

const TOP := 5
## Settled scores kept.
const SETTLED := 10
## A warrior record's counts: runs, the best wins in one run, crowns, fights
## fought and won, and the rounds reached added up (for the average) over
## the runs `tracked` (records from before these stats have runs but no
## fights).
const RECORD_KEYS := ["runs", "best", "crowns", "fights", "won", "rounds", "tracked", "contractXp", "codexXp"]


static func empty() -> Dictionary:
	return {"items": {}, "foes": {}, "champions": {}, "top": [], "settled": [], "kits": {}, "scenarios": {}, "codex": {}}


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
	if d.get("kits") is Dictionary:
		for id in d["kits"]:
			if d["kits"][id] == "alt" and GameData.alt_kits().has(id):
				out["kits"][id] = "alt"
	# Historical battles' stars: {id: {done, flawless, goal}}.
	if d.get("scenarios") is Dictionary:
		for id in d["scenarios"]:
			var s = d["scenarios"][id]
			if s is Dictionary and Scenario.by_id(str(id)) != null:
				out["scenarios"][id] = {"done": s.get("done", false) == true, "flawless": s.get("flawless", false) == true,
					"goal": s.get("goal", false) == true}
	if d.get("codex") is Dictionary:
		for id in d["codex"]:
			var l = d["codex"][id]
			if GameData.items().has(id) and (l is float or l is int):
				out["codex"][id] = clampi(int(l), 0, Codex.CROWNED)
	var n = _nemesis(d.get("nemesis"))
	if n != null:
		out["nemesis"] = n
	# Pick the winner (Calls).
	if d.get("calls") is Dictionary:
		out["calls"] = Calls.of(d)
	if d.get("settled") is Array:
		for s in d["settled"]:
			if s is Dictionary and s.get("name") is String and GameData.warriors().has(s.get("warriorId")):
				out["settled"].append({"name": s["name"], "warriorId": s["warriorId"], "since": str(s.get("since", "")), "date": str(s.get("date", ""))})
		out["settled"] = out["settled"].slice(0, SETTLED)
	return out


## A nemesis read back, or null if it isn't one.
static func _nemesis(n) -> Variant:
	if not (n is Dictionary) or not (n.get("name") is String) or n["name"] == "":
		return null
	if str(n["name"]).length() > int(GameData.nemesis_rules()["maxName"]):
		return null
	if not GameData.rival_styles().has(n.get("style")) or not GameData.warriors().has(n.get("warriorId")):
		return null
	return {"name": n["name"], "style": n["style"], "warriorId": n["warriorId"], "beats": int(n.get("beats", 0)), "since": str(n.get("since", ""))}


## Your nemesis as a draft takes them (Lobby.create_draft), or null.
static func nemesis_for_draft(stats: Dictionary) -> Variant:
	var n = stats.get("nemesis")
	if not (n is Dictionary):
		return null
	return {"name": n["name"], "style": n["style"], "warriorId": n["warriorId"]}


## After a run's fight against its lobby rival (not a champion, a ghost or
## a live lobby's player): what it changed about your nemesis.
##   "new"      the rival just beat you for the NEMESIS_RULES.beats-th time
##              this run, and is your nemesis now
##   "again"    your nemesis beat you again
##   "settled"  you beat your nemesis: they're gone, the score settled
##   ""         nothing
## date: "YYYY-MM-DD".
static func rival_fight(stats: Dictionary, r: Dictionary, date: String) -> String:
	if not (r.get("lobby") is Dictionary) or r["history"].is_empty():
		return ""
	var h: Dictionary = r["history"].back()
	if h.has("champion") or h.has("ghost"):
		return ""
	var rival: Dictionary = Lobby.rival_for(r["lobby"], int(h["round"]))
	if not (rival.get("name") is String):
		return ""
	var n = stats.get("nemesis")
	var theirs: bool = rival.get("nemesis", false) and n is Dictionary and n["name"] == rival["name"]
	if theirs and h["outcome"] == "win":
		stats["settled"].push_front({"name": n["name"], "warriorId": n["warriorId"], "since": n["since"], "date": date})
		stats["settled"] = stats["settled"].slice(0, SETTLED)
		stats.erase("nemesis")
		return "settled"
	if h["outcome"] != "loss":
		return ""
	if theirs:
		n["beats"] = int(n["beats"]) + 1
		return "again"
	if rival.get("nemesis", false):
		return ""
	var beats := 0
	for e in r["history"]:
		if e["outcome"] == "loss" and not e.has("champion") and not e.has("ghost") 				and Lobby.rival_for(r["lobby"], int(e["round"]))["seat"] == rival["seat"]:
			beats += 1
	if beats != int(GameData.nemesis_rules()["beats"]):
		return ""
	stats["nemesis"] = {"name": rival["name"], "style": rival.get("style", "steady"), "warriorId": rival["warriorId"],
		"beats": beats, "since": "%s:%d" % [Rng.seed_string(r["seed"]), int(h["round"])]}
	return "new"


## A style's name ("Hoarder"), or "" for none.
static func style_name(style) -> String:
	var st = GameData.rival_styles().get(style)
	return str(st["name"]) if st is Dictionary else ""


## A warrior record with every count, zero for those it lacks.
static func record(r) -> Dictionary:
	var out := {}
	for k in RECORD_KEYS:
		out[k] = int(r.get(k, 0)) if r is Dictionary else 0
	return out


## An item bought in the shop.
static func bought(stats: Dictionary, item_id: String) -> void:
	stats["items"][item_id] = int(stats["items"].get(item_id, 0)) + 1


## A purchase taken back (Run.undo_buy).
static func unbought(stats: Dictionary, item_id: String) -> void:
	var n := int(stats["items"].get(item_id, 0)) - 1
	if n > 0:
		stats["items"][item_id] = n
	else:
		stats["items"].erase(item_id)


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
	for id in t["codex"]:
		out["codex"][id] = maxi(int(out["codex"].get(id, 0)), int(t["codex"][id]))
	# Battles' stars: each star either device earned.
	for id in t["scenarios"]:
		var m: Dictionary = out["scenarios"].get(id, {})
		var o: Dictionary = t["scenarios"][id]
		out["scenarios"][id] = {"done": m.get("done", false) or o["done"], "flawless": m.get("flawless", false) or o["flawless"],
			"goal": m.get("goal", false) or o["goal"]}
	# Kit choices: this device's, and the other's for warriors it hasn't set.
	for id in t["kits"]:
		if not out["kits"].has(id):
			out["kits"][id] = t["kits"][id]
	# Settled scores: both lists, once each, latest first.
	var seen := {}
	var settled: Array = []
	for s in out["settled"] + t["settled"]:
		var key := "%s|%s" % [s["name"], s["since"]]
		if not seen.has(key):
			seen[key] = true
			settled.append(s)
	settled.sort_custom(func(a, b): return a["date"] > b["date"])
	out["settled"] = settled.slice(0, SETTLED)
	if out.has("calls") or t.has("calls"):
		out["calls"] = Calls.merge(out, t)
	# A nemesis either has, unless it's one this device already beat.
	if not out.has("nemesis") and t.has("nemesis") and not seen.has("%s|%s" % [t["nemesis"]["name"], t["nemesis"]["since"]]):
		out["nemesis"] = t["nemesis"]
	elif out.has("nemesis") and seen.has("%s|%s" % [out["nemesis"]["name"], out["nemesis"]["since"]]):
		out.erase("nemesis")
	elif out.has("nemesis") and t.has("nemesis") and t["nemesis"]["since"] == out["nemesis"]["since"]:
		out["nemesis"]["beats"] = maxi(int(out["nemesis"]["beats"]), int(t["nemesis"]["beats"]))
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
