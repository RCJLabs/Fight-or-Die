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
var _closest := INF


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
		# Damage by weapon, summed over every fight.
		"damage": {"a": {}, "b": {}},
		# Ticks spent at each range band (BANDS), summed.
		"bands": [0, 0, 0, 0],
		# Wins from Report.COMEBACK or more blood behind.
		"comebacks": {"a": 0, "b": 0},
		# Fight numbers to watch: each side's first win, and the win its
		# winner came out of with the least blood (the first, on a tie).
		"examples": {"a": null, "b": null, "close": null},
	}


## The two builds fight i uses ([buildA, buildB]), to watch it again.
func builds_at(i: int) -> Array:
	return _builds_for.call(i)


func fight_opts() -> Dictionary:
	return _opts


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
## sampleSeed, damage, bands, comebacks, examples, sample, avgTicks}. Call
## when is_done().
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
	for side in ["a", "b"]:
		var by: Dictionary = r["final"][side]["stats"]["byWeapon"]
		for id in by:
			if by[id]["damage"] > 0:
				_out["damage"][side][id] = _out["damage"][side].get(id, 0) + by[id]["damage"]
	var ticks_at: Array = r["ticksAt"]
	for k in ticks_at.size():
		_out["bands"][k] += ticks_at[k]
	var w = r["winner"]
	if w != null:
		var l := "b" if w == "a" else "a"
		var worst := 0
		for e in r["events"]:
			if e["type"] == "tick":
				worst = mini(worst, int(e[w]["blood"]) - int(e[l]["blood"]))
		if -worst >= Report.COMEBACK:
			_out["comebacks"][w] += 1
		if _out["examples"][w] == null:
			_out["examples"][w] = i
		if r["final"][w]["blood"] < _closest:
			_closest = r["final"][w]["blood"]
			_out["examples"]["close"] = i
