class_name MatchupJob
extends RefCounted
## A matchup that runs in slices: step(k) plays the next k fights. The Lab
## uses it to spread 1,000+ fights over frames (web exports are
## single-threaded); Matchup.run_* run one job to the end, so matchups.json
## checks this code. Results depend only on the inputs, never on how the work
## is sliced. Fight i uses seed "<seed>:<i>".

var n: int
var seed_s: String
var _builds_for: Callable ## (i) -> [buildA, buildB]
var _opts: Dictionary
var _i := 0
var _out: Dictionary


func _init(count: int, seed_string: String, builds_for: Callable, fight_opts := {}) -> void:
	n = count
	seed_s = seed_string
	_builds_for = builds_for
	_opts = fight_opts
	_out = {
		"n": n,
		"wins": {"a": 0, "b": 0},
		"draws": 0,
		"methods": {},
		"totalTicks": 0,
		"killers": {"a": {}, "b": {}},
		"sampleSeed": "%s:0" % seed_s,
	}


func fights_done() -> int:
	return _i


func is_done() -> bool:
	return _i >= n


## Plays up to `count` more fights. Returns true when the job is finished.
func step(count: int) -> bool:
	var stop := mini(n, _i + count)
	while _i < stop:
		_play(_i)
		_i += 1
	return is_done()


## JS aggregate()'s object: {n, wins, draws, methods, totalTicks, killers,
## sampleSeed, sample, avgTicks}. Call when is_done().
func result() -> Dictionary:
	_out["avgTicks"] = float(_out["totalTicks"]) / n
	return _out


func _play(i: int) -> void:
	var builds: Array = _builds_for.call(i)
	var r := Combat.simulate_fight(builds[0], builds[1], "%s:%d" % [seed_s, i], _opts)
	if i == 0:
		_out["sample"] = r
	_out["totalTicks"] += r["ticks"]
	_out["methods"][r["method"]] = _out["methods"].get(r["method"], 0) + 1
	if r["winner"] != null:
		_out["wins"][r["winner"]] += 1
	else:
		_out["draws"] += 1
	for e in r["events"]:
		if e["type"] == "death" and e.get("by") != null:
			var killer := "b" if e["who"] == "a" else "a"
			_out["killers"][killer][e["by"]] = _out["killers"][killer].get(e["by"], 0) + 1
			break
