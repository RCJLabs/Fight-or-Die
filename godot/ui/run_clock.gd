class_name RunClock
extends RefCounted
## Real-time turns, as in other auto-battlers. Each phase of a run or draft
## has a deadline in wall-clock time (unix seconds, saved with it as
## "deadline"), and when it passes the game moves on, whether or not anyone
## is watching: the shop closes and the round is fought, your draft pick
## goes to the highlighted (or first free) warrior, a finished draft starts
## the run. Main ticks the clock while the game runs, and on launch plays
## the phases missed while it was closed (Main.catch_up).
##
## UI layer only: the engine never sees the clock. A fight fought while you
## were away is the same deterministic fight, with the build you left.

## The rivals' draft picks are shown one by one, this far apart.
const DRAFT_REVEAL_SEC := 0.5
## Seconds to make your draft pick, once the rivals ahead of you are shown.
const DRAFT_PICK_SEC := 25
## A finished draft starts the run after this long.
const DRAFT_START_SEC := 10
## After a fight's result shows, back to the shop after this long.
const RESULT_SEC := 12
## A fight nobody watched counts this long before the next shop opens.
const AWAY_FIGHT_SEC := 30
## The clock turns urgent (colour, a warning sound) this close to the end.
const URGENT_SEC := 10.0

## Test hook: seconds added to the wall clock.
static var skew := 0.0


## How long the shop stays open in a round: longer as builds grow.
static func shop_sec(round: int) -> int:
	return mini(90, 55 + 5 * round)


static func now() -> float:
	return Time.get_unix_time_from_system() + skew


## A deadline sec seconds from now, in whole seconds.
static func deadline_in(sec: float) -> int:
	return ceili(now() + sec)


## Seconds left before a run's or draft's deadline (negative once it has
## passed); INF when it has none.
static func left(holder) -> float:
	if not (holder is Dictionary) or holder.get("deadline") == null:
		return INF
	return float(holder["deadline"]) - now()


static func expired(holder) -> bool:
	return left(holder) <= 0.0


## "1:05", rounding up, so 0:00 shows only once time is up.
static func fmt(sec: float) -> String:
	var s := maxi(0, ceili(sec))
	return "%d:%02d" % [s / 60, s % 60]
