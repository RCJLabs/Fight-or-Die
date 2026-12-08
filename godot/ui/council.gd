class_name Council
extends RefCounted
## War council (Run.council): FIGHTS quick fights between a build and the
## scouted opponent on this round's battlefield, a few a frame. A rough read
## (25 fights put a 95% margin of about ±20 points on an even share), on the
## same seeds every time this round, so "with this item" is compared on the
## same fights as "now". The round's real fight uses other seeds.
##
## UI layer only: the fights change nothing; Run.council pays for them.

const FIGHTS := 25
const PER_FRAME := 5


## Plays the fights; returns {wins, draws, n}. Awaitable.
## rules: what the round is fought by (Arena.fight_rules_for_run): its
## battlefield and any duel custom.
static func play(main: Main, build: Dictionary, opponent: Dictionary, rules: Dictionary, seed_s: String) -> Dictionary:
	var out := {"wins": 0, "draws": 0, "n": FIGHTS}
	for i in FIGHTS:
		var r := Bot.fight_opponent(build, opponent, "%s:%d" % [seed_s, i], rules)
		if r["winner"] == "a":
			out["wins"] += 1
		elif r["winner"] == null:
			out["draws"] += 1
		if i % PER_FRAME == PER_FRAME - 1 and main.is_inside_tree():
			await main.get_tree().process_frame
	return out


## The 95% margin on a share of n fights, in points: about ±20 at 25.
static func margin(r: Dictionary) -> int:
	var p := clampf(float(r["wins"]) / float(r["n"]), 0.1, 0.9)
	return roundi(196.0 * sqrt(p * (1.0 - p) / float(r["n"])))


## "14 of 25 (56%)".
static func words(r: Dictionary) -> String:
	return "%d of %d (%d%%)" % [int(r["wins"]), int(r["n"]), roundi(100.0 * r["wins"] / r["n"])]
