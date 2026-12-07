class_name Daily
extends RefCounted
## The daily challenge: one draft seed per calendar day ("daily:2026-12-03",
## the player's local date), so everyone playing that day gets the same
## draft order, rivals, shops and battlefields. One attempt per day.
##
## Records live in Main.daily_path: {"days": {date: record}}, where a record
## is {status, warriorId, wins, losses, draws, round, history}. status is
## "drafting", "playing", "won", "lost" or "abandoned".
##
## The wall clock is read only here, in the UI; the engine just sees a seed.

const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September",
	"October", "November", "December"]
const DAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const SQUARES := {"win": "🟩", "loss": "🟥", "draw": "⬜"}
## With the colorblind-safe palette (Settings.colors): blue and orange,
## told apart without red-green, as the game shows them.
const SAFE_SQUARES := {"win": "🟦", "loss": "🟧", "draw": "⬜"}


static func today() -> String:
	return Time.get_date_string_from_system()


static func seed_for(date: String) -> String:
	return "daily:" + date


## "Thursday, December 3".
static func pretty(date: String) -> String:
	var d := Time.get_datetime_dict_from_datetime_string(date, true)
	return "%s, %s %d" % [DAYS[int(d["weekday"])], MONTHS[int(d["month"]) - 1], int(d["day"])]


static func load_from(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and d.get("days") is Dictionary:
			return d
	return {"days": {}}


static func save_to(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


static func finished(rec) -> bool:
	return rec is Dictionary and rec.get("status") in ["won", "lost", "abandoned"]


static func _day_before(date: String) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(date) - 86400)


## Days in a row with a finished challenge, up to today (or yesterday, if
## today's isn't done yet).
static func streak(days: Dictionary, date: String) -> int:
	var d := date if finished(days.get(date)) else _day_before(date)
	var n := 0
	while finished(days.get(d)):
		n += 1
		d = _day_before(d)
	return n


## The record of a daily run, as stored.
static func record_of(run: Dictionary) -> Dictionary:
	var status: String = run["status"]
	return {"status": "playing" if status == "shopping" else status, "warriorId": run["warriorId"],
		"wins": run["wins"], "losses": run["losses"], "draws": run["draws"], "round": run["round"],
		"crowned": run.get("crowned", false), "history": run["history"].map(func(h): return h["outcome"])}


## Text to paste anywhere: the date, the warrior, the record, one square
## per round.
static func share_text(date: String, rec: Dictionary) -> String:
	var set: Dictionary = SAFE_SQUARES if Settings.colors == "safe" else SQUARES
	var squares: Array = rec.get("history", []).map(func(o): return set.get(o, "⬜"))
	var head := "Fight or Die · Daily %s" % date
	var w: String = GameData.warrior(rec["warriorId"])["name"] if GameData.warriors().has(rec.get("warriorId", "")) else "?"
	var result := "%s · %d wins, %d losses%s%s" % [w, int(rec.get("wins", 0)), int(rec.get("losses", 0)),
		"" if rec["status"] != "abandoned" else " (abandoned)", " · 👑 Champion" if rec.get("crowned", false) else ""]
	return "%s\n%s\n%s" % [head, result, "".join(squares)]
