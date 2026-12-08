class_name Lobby
extends RefCounted
## Port of src/engine/lobby.js: the warrior draft at the start of a run.
##
## Six seats, you and five bot rivals, pick in a seeded random order, and
## each warrior goes to one seat. The rivals are the opponents you meet over
## the run, in pick order, cycling (Bot.opponent_for_run). The draft is a
## plain Dictionary like the run. Rivals may take any offered warrior; you
## may take only ones you've recruited (Unlocks), and the draft offers
## enough of those that one is always left for you. Each rival has a name
## and a style (src/data/rivals.js); a nemesis can take a seat with their
## warrior.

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


## A new draft, with the bots ahead of you already picked. unlocked: the
## warriors you may pick (your profile's roster), or null for all of them,
## as in the daily challenge. Warriors you may not pick are listed in the
## draft's "locked". nemesis: {name, style, warriorId}, your nemesis, who
## takes a rival seat (NEMESIS_RULES.seat) with their warrior, or null.
## mutator: an era draft keeps to its era (all of it yours to pick; a
## nemesis of another age stays away) and sets the draft's mutator; any
## other changes nothing here (JS createDraft).
static func create_draft(seed_value, unlocked = null, nemesis = null, mutator = null) -> Dictionary:
	var seed_s := Rng.seed_string(seed_value)
	var rng := Rng.new("%s:draft" % seed_s)
	var order := _shuffled(rng, [PLAYER] + RIVAL_SEATS)
	var era = Run.era_warriors(mutator)
	if era != null and nemesis is Dictionary and not era.has(nemesis["warriorId"]):
		nemesis = null
	var pool: Array = _shuffled(rng, GameData.warrior_ids() if era == null else era)
	var field: Array = pool.slice(0, OFFERED)
	var open: Array = era if era != null else (GameData.warrior_ids() if unlocked == null else unlocked)
	# Too few you may pick: swap warriors you can't, last drawn first, for
	# ones you can from further down the shuffle. No extra draws.
	var need := mini(int(GameData.unlock_rules()["draftMinOpen"]), open.size())
	var extra: Array = pool.slice(OFFERED).filter(func(w): return open.has(w))
	var i := field.size() - 1
	while i >= 0 and field.filter(func(w): return open.has(w)).size() < need and not extra.is_empty():
		if not open.has(field[i]):
			field[i] = extra.pop_front()
		i -= 1
	# This draft's field, kept in roster order.
	var offered: Array = GameData.warrior_ids().filter(func(w): return field.has(w))
	var prefs := {}
	for seat in RIVAL_SEATS:
		prefs[seat] = _shuffled(rng, offered)
	var rivals := rivals_of(seed_s, nemesis.get("name") if nemesis is Dictionary else null)
	var picks := {}
	if nemesis is Dictionary:
		# The nemesis brings their warrior: it's theirs from the start, and
		# they're the third rival you meet.
		var seat: String = order.filter(func(s): return s != PLAYER)[int(GameData.nemesis_rules()["seat"])]
		rivals[seat] = {"name": nemesis["name"], "style": nemesis["style"], "nemesis": true}
		picks[seat] = nemesis["warriorId"]
		if not field.has(nemesis["warriorId"]):
			field.append(nemesis["warriorId"])
			offered = GameData.warrior_ids().filter(func(w): return field.has(w))
	var draft := {"version": 1, "seed": seed_s, "order": order, "offered": offered, "prefs": prefs, "picks": picks, "turn": 0, "rivals": rivals}
	if era != null:
		draft["mutator"] = mutator
	var locked: Array = offered.filter(func(w): return not open.has(w))
	if not locked.is_empty():
		draft["locked"] = locked
	_bots_pick(draft)
	return draft


## Each rival seat's name and style (JS rivalsOf), from rngs of their own.
static func rivals_of(seed_s: String, taken = null) -> Dictionary:
	var names: Array = _shuffled(Rng.new("%s:names" % seed_s), GameData.rival_names()).filter(func(n): return n != taken)
	var styles := GameData.rival_styles()
	var smart: Array = GameData.rival_style_ids().filter(func(id): return float(styles[id]["weight"]) > 0)
	var total := 0.0
	for id in smart:
		total += float(styles[id]["weight"])
	var out := {}
	for i in RIVAL_SEATS.size():
		var seat: String = RIVAL_SEATS[i]
		var rng := Rng.new("%s:rival:%s" % [seed_s, seat])
		var style := "wildcard"
		if rng.chance(float(GameData.bot_rules()["smartShare"])):
			var x := rng.next() * total
			style = smart[0]
			for id in smart:
				x -= float(styles[id]["weight"])
				if x < 0:
					style = id
					break
		out[seat] = {"name": names[i], "style": style}
	return out


## Offered warriors nobody has taken yet, in roster order.
static func available(draft: Dictionary) -> Array:
	var taken: Array = draft["picks"].values()
	return draft["offered"].filter(func(w): return not taken.has(w))


## The available warriors you may pick: not taken, and recruited.
static func pickable(draft: Dictionary) -> Array:
	var locked: Array = draft.get("locked", [])
	return available(draft).filter(func(w): return not locked.has(w))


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
		# A nemesis came with their warrior.
		if draft["picks"].has(seat):
			draft["turn"] = int(draft["turn"]) + 1
			continue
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
	if draft.get("locked", []).has(warrior_id):
		return {"ok": false, "error": "You have not recruited this warrior yet."}
	draft["picks"][PLAYER] = warrior_id
	draft["turn"] = int(draft["turn"]) + 1
	_bots_pick(draft)
	return {"ok": true}


## What a run keeps of the draft: the seats in pick order and the rivals.
static func lobby_of(draft: Dictionary) -> Dictionary:
	var rivals: Array = []
	for seat in draft["order"]:
		if seat != PLAYER:
			var r := {"seat": seat, "warriorId": draft["picks"][seat]}
			r.merge(draft.get("rivals", {}).get(seat, {}))
			rivals.append(r)
	return {"order": draft["order"].duplicate(), "rivals": rivals}


## The run that starts from a finished draft.
static func start_run(draft: Dictionary) -> Dictionary:
	assert(is_done(draft), "The draft is not finished.")
	return Run.create_run(draft["picks"][PLAYER], draft["seed"], lobby_of(draft), draft.get("heroic", 0), draft.get("mutator"), draft.get("kit"))


## The rival a run meets in a round: the rivals in pick order, cycling.
## Loot rounds, where a champion takes the rival's place, don't count, so
## every rival is met before any is met again.
static func rival_for(lobby: Dictionary, round: int) -> Dictionary:
	var rivals: Array = lobby["rivals"]
	return rivals[rival_fights(round) % rivals.size()]


## How many rival fights come before `round`.
static func rival_fights(round: int) -> int:
	return round - 1 - GameData.champion_rules()["lootRounds"].filter(func(r): return int(r) < round).size()
