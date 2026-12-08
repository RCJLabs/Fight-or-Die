class_name Rivalry
extends RefCounted
## Real rivalries (src/data/rivalries.js) in the UI: when two warriors whose
## peoples met in battle fight, the versus card and the top of the log tell
## the story of that battle, and the after-fight card says whether history
## repeated. Each warrior's chronicle (Chronicle) lists theirs. Winning one
## earns History repeats or Rewrite history (Achievements). UI only.


## The rivalry a fight's two builds make, or {}.
static func of_result(result: Dictionary) -> Dictionary:
	var b: Dictionary = result["builds"]
	return GameData.rivalry(str(b["a"].get("warriorId", "")), str(b["b"].get("warriorId", "")))


## The warrior's rivalries, in list order: [{rival, won, battle, text}],
## won true if the warrior's side won that day.
static func of_warrior(id: String) -> Array:
	var out: Array = []
	for r in GameData.rivalries():
		if r["a"] == id or r["b"] == id:
			out.append({"rival": r["b"] if r["a"] == id else r["a"], "won": r["won"] == id,
				"battle": r["battle"], "text": r["text"]})
	return out


## What a win would make of it, for the warrior you fight as.
static func stake(r: Dictionary, you: String) -> String:
	return "Win, and history repeats." if r["won"] == you else "Win, and rewrite history."


## After the fight, by the warrior who won it ("" for a draw, which says
## nothing): "History repeats (Ain Jalut, 1260): the Mamluk wins again."
static func verdict(r: Dictionary, winner: String) -> String:
	if winner == "":
		return ""
	var name: String = GameData.warrior(winner)["name"]
	if r["won"] == winner:
		return "History repeats (%s): the %s wins again." % [r["battle"], name]
	return "History rewritten (%s): the %s wins this time." % [r["battle"], name]
