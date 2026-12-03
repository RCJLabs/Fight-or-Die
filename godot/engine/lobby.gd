class_name Lobby
extends RefCounted
## Port of src/engine/lobby.js: the warrior draft at the start of a run.
##
## Six seats, you and five bot rivals, pick in a seeded random order, and
## each warrior goes to one seat. The rivals are the opponents you meet over
## the run, in pick order, cycling (Bot.opponent_for_run). The draft is a
## plain Dictionary like the run.

const PLAYER := "you"
const RIVAL_SEATS := ["r1", "r2", "r3", "r4", "r5"]
## How many warriors a draft offers, drawn from the whole roster.
const OFFERED := 10


## Fisher-Yates with the run's rng (JS shuffled).
static func _shuffled(rng: Rng, arr: Array) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.int_range(0, i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


## A new draft, with the bots ahead of you already picked.
static func create_draft(seed_value) -> Dictionary:
	var seed_s := Rng.seed_string(seed_value)
	var rng := Rng.new("%s:draft" % seed_s)
	var order := _shuffled(rng, [PLAYER] + RIVAL_SEATS)
	# This draft's field, kept in roster order.
	var drawn: Array = _shuffled(rng, GameData.warrior_ids()).slice(0, OFFERED)
	var offered: Array = GameData.warrior_ids().filter(func(w): return drawn.has(w))
	var prefs := {}
	for seat in RIVAL_SEATS:
		prefs[seat] = _shuffled(rng, offered)
	var draft := {"version": 1, "seed": seed_s, "order": order, "offered": offered, "prefs": prefs, "picks": {}, "turn": 0}
	_bots_pick(draft)
	return draft


## Offered warriors nobody has taken yet, in roster order.
static func available(draft: Dictionary) -> Array:
	var taken: Array = draft["picks"].values()
	return draft["offered"].filter(func(w): return not taken.has(w))


## The seat whose turn it is, or null once everyone has picked.
static func on_the_clock(draft: Dictionary) -> Variant:
	var turn := int(draft["turn"])
	return draft["order"][turn] if turn < draft["order"].size() else null


static func is_done(draft: Dictionary) -> bool:
	return int(draft["turn"]) >= draft["order"].size()


static func _bots_pick(draft: Dictionary) -> void:
	while not is_done(draft) and on_the_clock(draft) != PLAYER:
		var seat: String = on_the_clock(draft)
		var free := available(draft)
		for w in draft["prefs"][seat]:
			if free.has(w):
				draft["picks"][seat] = w
				break
		draft["turn"] = int(draft["turn"]) + 1


## The player's pick; the bots after them pick straight away.
static func pick(draft: Dictionary, warrior_id: String) -> Dictionary:
	if on_the_clock(draft) != PLAYER:
		return {"ok": false, "error": "Not your pick."}
	if not available(draft).has(warrior_id):
		return {"ok": false, "error": "Already taken."}
	draft["picks"][PLAYER] = warrior_id
	draft["turn"] = int(draft["turn"]) + 1
	_bots_pick(draft)
	return {"ok": true}


## What a run keeps of the draft: the seats in pick order and the rivals.
static func lobby_of(draft: Dictionary) -> Dictionary:
	var rivals: Array = []
	for seat in draft["order"]:
		if seat != PLAYER:
			rivals.append({"seat": seat, "warriorId": draft["picks"][seat]})
	return {"order": draft["order"].duplicate(), "rivals": rivals}


## The run that starts from a finished draft.
static func start_run(draft: Dictionary) -> Dictionary:
	assert(is_done(draft), "The draft is not finished.")
	return Run.create_run(draft["picks"][PLAYER], draft["seed"], lobby_of(draft))


## The rival a run meets in a round: the rivals in pick order, cycling.
## Loot rounds, where a champion takes the rival's place, don't count, so
## every rival is met before any is met again.
static func rival_for(lobby: Dictionary, round: int) -> Dictionary:
	var rivals: Array = lobby["rivals"]
	return rivals[rival_fights(round) % rivals.size()]


## How many rival fights come before `round`.
static func rival_fights(round: int) -> int:
	return round - 1 - GameData.champion_rules()["lootRounds"].filter(func(r): return int(r) < round).size()
