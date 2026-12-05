class_name SaveSync
extends RefCounted
## Your progress on other devices: the profile (recruited warriors,
## achievements, recruit wins), the warrior records, your stats (PlayerStats)
## and the daily days, as one code ("FODS1-…": deflated JSON, base64) to
## paste on another device, or kept on the server for every device you've
## linked (Main.sync_save).
##
## Loading a save merges it with this device's and never loses anything:
## warriors and achievements are the union, counts and bests the higher of
## the two, and a daily day the finished record if either has one. So
## merging the same save twice, or both ways, changes nothing more.
##
## UI layer only: runs in progress stay on their own device.

const PREFIX := "FODS1-"


static func encode(profile: Dictionary, records: Dictionary, daily: Dictionary, stats := {}) -> String:
	var json := JSON.stringify({"v": 1, "profile": profile, "records": records, "days": daily.get("days", {}), "stats": stats})
	var bytes := json.to_utf8_buffer()
	var packed := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	return PREFIX + Marshalls.raw_to_base64(packed).replace("+", "-").replace("/", "_").replace("=", "")


## A save code read back: {profile, records, days}, or {} when it isn't one.
static func decode(code: String) -> Dictionary:
	var c := code.strip_edges().replace("\n", "").replace(" ", "")
	if not c.begins_with(PREFIX):
		return {}
	var b64 := c.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var packed := Marshalls.base64_to_raw(b64)
	if packed.is_empty():
		return {}
	var bytes := packed.decompress_dynamic(1 << 20, FileAccess.COMPRESSION_DEFLATE)
	if bytes.is_empty():
		return {}
	var d = JSON.parse_string(bytes.get_string_from_utf8())
	if not (d is Dictionary) or d.get("v") != 1 or not (d.get("profile") is Dictionary):
		return {}
	return {"profile": d["profile"], "records": d.get("records") if d.get("records") is Dictionary else {},
		"days": d.get("days") if d.get("days") is Dictionary else {}, "stats": d.get("stats")}


## Two profiles as one: everything either has.
static func merge_profile(mine: Dictionary, theirs) -> Dictionary:
	var t := Unlocks.migrate_profile(Main._whole_numbers_to_int(theirs))
	var m := mine.duplicate(true)
	var unlocked: Array = m["unlocked"]
	for w in t["unlocked"]:
		if not unlocked.has(w):
			unlocked.append(w)
			if t["recruitedIn"].has(w):
				m["recruitedIn"][w] = t["recruitedIn"][w]
	for w in t["wins"]:
		m["wins"][w] = maxi(int(m["wins"].get(w, 0)), int(t["wins"][w]))
	for a in t["achievements"]:
		if not m["achievements"].has(a):
			m["achievements"][a] = t["achievements"][a]
	for w in t["finishedWith"]:
		if not m["finishedWith"].has(w):
			m["finishedWith"].append(w)
	var heroic := maxi(Unlocks.heroic_of(m), Unlocks.heroic_of(t))
	if heroic > 0:
		m["heroic"] = heroic
	# Migration puts the roster back in order and drops wins over recruits.
	return Unlocks.migrate_profile(m)


## Warrior records: the higher count and best of the two, per warrior.
## Runs on different devices can't be told apart, so they aren't added up.
static func merge_records(mine: Dictionary, theirs: Dictionary) -> Dictionary:
	var out := mine.duplicate(true)
	for id in theirs:
		var r = theirs[id]
		if not GameData.warriors().has(id) or not (r is Dictionary):
			continue
		var m := PlayerStats.record(out.get(id))
		for k in PlayerStats.RECORD_KEYS:
			m[k] = maxi(int(m.get(k, 0)), int(r.get(k, 0)))
		out[id] = m
	return out


## Daily days: every finished day either has; a day both have keeps the
## finished record (one try a day, wherever it was taken).
static func merge_days(mine: Dictionary, theirs: Dictionary) -> Dictionary:
	var out := mine.duplicate(true)
	for date in theirs:
		var r = theirs[date]
		# A day still being played stays on its device, with its run.
		if not Daily.finished(r) or not (date is String) or date.length() != 10:
			continue
		var have = out.get(date)
		if have == null or (not Daily.finished(have) and Daily.finished(r)):
			out[date] = r.duplicate(true)
	return out


## What a save would add here, in words ("" when nothing).
static func news(profile: Dictionary, merged: Dictionary, days: Dictionary, merged_days: Dictionary) -> String:
	var parts: Array = []
	var w: int = merged["unlocked"].size() - profile["unlocked"].size()
	if w > 0:
		parts.append("%d warrior%s" % [w, "" if w == 1 else "s"])
	var a: int = merged["achievements"].size() - profile["achievements"].size()
	if a > 0:
		parts.append("%d achievement%s" % [a, "" if a == 1 else "s"])
	var d: int = merged_days.size() - days.size()
	if d > 0:
		parts.append("%d daily challenge%s" % [d, "" if d == 1 else "s"])
	return ", ".join(parts)
