class_name Run
extends RefCounted
## Port of src/engine/run.js: the auto-battler run, shop -> fight -> repeat
## until enough wins or out of lives. Gate: tests/golden/runs.json.
##
## The run is a plain Dictionary with JS's keys, so it saves as JSON as is.
## Functions mutate it in place and return {ok: true} or {ok: false, error}.
## Shop rolls are seeded from (run seed, round, reroll count), and a round's
## event from (run seed, round), so there is no RNG state to save.
##
## A run loaded back from JSON has float numbers; every count used in a seed
## string or an index goes through int().

const RULES := {
	## A battle cry's tick (battle_cry): 1 to this (the fight's tick limit).
	"maxCryTick": 60,
	"startGold": 10,
	"goldPerRound": 8,
	"rerollCost": 1,
	## Spoils of war: every this many regular wins, the beaten warrior's gear is on offer...
	"spoilsEvery": 2,
	## ...this many pieces of it...
	"spoilsChoices": 2,
	## ...at this share of the price, rounded up. Draft bots never fight, so spoils can't be free.
	"spoilsPrice": 0.5,
	## War council: a quick run of fights against the scouted opponent (the client plays them), paid once a round.
	"councilCost": 1,
	## +1 gold per this much banked at the end of a round...
	"interestPer": 5,
	## ...up to this much. Creates a spend-now vs. save-for-later choice.
	"interestMax": 3,
	"shopSize": 5,
	"winsToFinish": 10,
	"lives": 5,
	"maxPerks": 3,
	"sellRefund": 0.5,
	## The market's tier is bought, as in Battlegrounds: the next tier costs
	## this much when you reach the one before, and 1 less each round you
	## wait, down to marketMinCost. Keys are strings, as in the JSON.
	"marketCosts": {"2": 5, "3": 8, "4": 9},
	"marketMinCost": 1,
	## Tier 4 is rare goods: from it, every shop also offers a relic.
	"maxMarket": 4,
	"relicMarket": 4,
	"maxRelics": 2,
	## A ★★★ masterwork of this tier or above discovers one of discoverChoices relics.
	"masterworkMinTier": 2,
	"discoverChoices": 3,
	## Shop weight for items of the market's own tier, so upgrades actually show up.
	"newestTierWeight": 1.4,
	## [streak length, bonus gold], as in TFT: a run of wins, or of losses, pays.
	"streakGold": [[2, 1], [4, 2]],
}

## The tier a round's market had before tiers were bought: saves from then
## migrate to it.
const LEGACY_UNLOCKS := [[1, 1], [3, 2], [5, 3]]


static func _ok() -> Dictionary:
	return {"ok": true}


static func _err(msg: String) -> Dictionary:
	return {"ok": false, "error": msg}


static func legacy_tier(round: int) -> int:
	var tier := 1
	for u in LEGACY_UNLOCKS:
		if round >= u[0]:
			tier = u[1]
	return tier


## Brings a saved run up to date: fields added since it was saved get their
## defaults. Returns the run.
static func migrate(run: Dictionary) -> Dictionary:
	if run.get("market") == null:
		run["market"] = legacy_tier(int(run["round"]))
		run["marketSince"] = int(run["round"])
	if run.get("frozen") == null:
		run["frozen"] = false
	if run.get("crowned") == null:
		run["crowned"] = false
	if run.get("relics") == null:
		run["relics"] = []
	if run.get("drill") == null:
		run["drill"] = 0
	if run.get("discoveries") == null:
		run["discoveries"] = []
	if run.get("discovered") == null:
		run["discovered"] = 0
	if run.get("order") == null:
		run["order"] = null
	if run.get("streak") == null:
		var streak := 0
		for h in run["history"]:
			if not h.has("champion"):
				streak = _next_streak(streak, h["outcome"])
		run["streak"] = streak
	return run


## Price of the next market tier now, or null at the top.
## Records a successful player action in the run's log, if it keeps one
## (run.js note): what a server replays to check the run (verify.js).
## Actions that leave a purchase undoable (undo_buy): more buys, and tactics.
const KEEPS_UNDO := ["buy", "undoBuy", "setTactic", "setSwitch"]
const UNDO_KEYS := ["gold", "loadout", "perks", "relics", "shop", "discovered", "discoveries"]


static func _note(run: Dictionary, op: Array) -> void:
	if run.get("log") is Array:
		run["log"].append(op)
	# Anything else settles the purchases made so far.
	if not KEEPS_UNDO.has(op[0]):
		run.erase("undo")


## What a purchase can change, to put back on undo_buy.
static func _buy_snapshot(run: Dictionary) -> Dictionary:
	var s := {}
	for k in UNDO_KEYS:
		if run.has(k):
			s[k] = run[k].duplicate(true) if (run[k] is Dictionary or run[k] is Array) else run[k]
	return s


static func market_price(run: Dictionary) -> Variant:
	var tier := int(run["market"])
	if tier >= RULES["maxMarket"]:
		return null
	var base: int = int(RULES["marketCosts"][str(tier + 1)]) + int(heroic_rules(run)["marketCost"])
	return maxi(RULES["marketMinCost"], base - (int(run["round"]) - int(run["marketSince"])))


static func upgrade_market(run: Dictionary) -> Dictionary:
	var price = market_price(run)
	if price == null:
		return _err("The market is at its top tier.")
	if run["gold"] < price:
		return _err("Not enough gold.")
	run["gold"] -= price
	run["market"] = int(run["market"]) + 1
	run["marketSince"] = int(run["round"])
	# The market restocks from its new tier; a frozen shop keeps its offers.
	roll_shop(run, _frozen_offers(run) if run.get("frozen", false) else [])
	_note(run, ["upgradeMarket"])
	return _ok()


static func _frozen_offers(run: Dictionary) -> Array:
	var keep: Array = []
	for id in run["shop"]:
		if id != null and _still_useful(run, GameData.item(id)):
			keep.append(id)
	return keep


## Freeze: the offers left in the shop stay for next round. Rerolling unfreezes.
static func toggle_freeze(run: Dictionary) -> Dictionary:
	run["frozen"] = not run.get("frozen", false)
	_note(run, ["toggleFreeze"])
	return _ok()


## Signed: +n after n wins in a row, -n after n losses; a draw resets it.
static func _next_streak(streak: int, outcome: String) -> int:
	if outcome == "win":
		return streak + 1 if streak > 0 else 1
	if outcome == "loss":
		return streak - 1 if streak < 0 else -1
	return 0


static func streak_bonus(streak: int) -> int:
	var gold := 0
	for s in RULES["streakGold"]:
		if absi(streak) >= s[0]:
			gold = s[1]
	return gold


const NO_HEROIC := {
	"smartRivals": 0, "startGold": 0, "championLead": 0, "marketCost": 0, "rerollCost": 0,
	"interestMax": 0, "finalRelics": 0, "lives": 0, "rivalLead": 0, "goldPerRound": 0,
}


## A Heroic level as a whole number from 0 to the most (JS heroicLevel).
static func heroic_level(level) -> int:
	if not (level is int or level is float):
		return 0
	return clampi(floori(float(level)), 0, GameData.max_heroic())


## The handicaps a run's Heroic level adds up to, or a level's (JS
## heroicRules, data in unlocks.json "heroic"): each 0 when not in play.
static func heroic_rules(run_or_level) -> Dictionary:
	var level := heroic_level(run_or_level.get("heroic", 0) if run_or_level is Dictionary else run_or_level)
	if level == 0:
		return NO_HEROIC
	var out := NO_HEROIC.duplicate()
	for l in GameData.heroic_levels():
		if int(l["level"]) <= level:
			for k in l["effect"]:
				out[k] = int(out[k]) + int(l["effect"][k])
	return out


## No mutator: the usual rules.
const NO_MUTATOR := {"arena": null, "quality": 1, "noSlots": [], "startRanged": false, "slotWeight": {}, "winGold": 0, "noInterest": false, "custom": null, "era": null}


## A mutator id, or null for none or one that doesn't exist (JS mutatorId).
static func mutator_id(id) -> Variant:
	return id if id is String and GameData.mutators().has(id) else null


## The rule changes of a run's mutator, or of a mutator id (JS
## mutatorRules): the usual rules when none.
static func mutator_rules(run_or_id) -> Dictionary:
	var id = mutator_id(run_or_id.get("mutator") if run_or_id is Dictionary else run_or_id)
	if id == null:
		return NO_MUTATOR
	var out := NO_MUTATOR.duplicate(true)
	var e: Dictionary = GameData.mutators()[id]["effect"]
	for k in e:
		var v = e[k]
		out[k] = int(v) if (v is float and k in ["quality", "winGold"]) else v
	return out


## The warriors an era draft (a run's mutator, or a mutator id) keeps to,
## in roster order (src/data/eras.js), or null when it's no era draft (JS
## eraWarriors).
static func era_warriors(run_or_id) -> Variant:
	var era = mutator_rules(run_or_id)["era"]
	if era == null or not GameData.eras().has(era):
		return null
	var ws: Array = GameData.eras()[era]["warriors"]
	return GameData.warrior_ids().filter(func(w): return ws.has(w))


## The daily's mutator for a date ("YYYY-MM-DD"), drawn from the date; null
## before mutators began (JS dailyMutator).
static func daily_mutator(date) -> Variant:
	if not (date is String) or date < GameData.daily_mutators_from():
		return null
	# A mutator joins on its dailyFrom: the days before keep theirs.
	var pool: Array = GameData.mutator_ids().filter(func(id): return _joined_on(id) <= date)
	if date < GameData.daily_deck_from():
		return Rng.new("daily:%s:mutator" % date).pick(pool)
	return _deck_card(pool, day_number(date) - day_number(_deck_from(pool)))


static func _joined_on(id) -> String:
	return str(GameData.mutators()[id].get("dailyFrom", GameData.daily_mutators_from()))


## JS deckFrom: the day a pool's deals start: daily_deck_from, or the day its
## newest mutator joined.
static func _deck_from(pool: Array) -> String:
	var from: String = GameData.daily_deck_from()
	for id in pool:
		if _joined_on(id) > from:
			from = _joined_on(id)
	return from


## JS deckCard: the mutator a pool's deals give on its `day`th day: every one
## once in each run of pool.size() days, and never the same two days running,
## where one deal meets the next or a mutator joins: there the first two swap.
static func _deck_card(pool: Array, day: int) -> Variant:
	var n := pool.size()
	var k := floori(float(day) / n)
	var deck := _shuffled(Rng.new("daily:deck:%d" % k), pool)
	var before = _shuffled(Rng.new("daily:deck:%d" % (k - 1)), pool)[n - 1] if k > 0 else _last_before(pool)
	if n > 2 and deck[0] == before:
		var first = deck[0]
		deck[0] = deck[1]
		deck[1] = first
	return deck[day % n]


## JS lastBefore: the last day's mutator before a pool's deals start: null
## where the deck itself started.
static func _last_before(pool: Array) -> Variant:
	var from := _deck_from(pool)
	if from == GameData.daily_deck_from():
		return null
	var old: Array = pool.filter(func(id): return _joined_on(id) < from)
	return _deck_card(old, day_number(from) - 1 - day_number(_deck_from(old)))


## Fisher–Yates with an rng (JS shuffleWith, as Lobby deals seats).
static func _shuffled(rng: Rng, arr: Array) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.int_range(0, i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


## A "YYYY-MM-DD" date as a count of days from 1970-01-01, by arithmetic
## (JS dayNumber).
static func day_number(date: String) -> int:
	var p := date.split("-")
	var m := int(p[1])
	var d := int(p[2])
	var y := int(p[0]) - (1 if m <= 2 else 0)
	var era := floori(y / 400.0)
	var yoe := y - era * 400
	var doy := floori((153 * (m - 3 if m > 2 else m + 9) + 2) / 5.0) + d - 1
	return era * 146097 + yoe * 365 + floori(yoe / 4.0) - floori(yoe / 100.0) + doy - 719468


## The starting loadout under a mutator: its stars, empty slots and ranged weapon.
## A run's starting kit (JS kitId): "alt" for the warrior's alternate kit
## (src/data/kits.js, unlocked by mastery), or null for its usual one.
static func kit_id(kit, warrior_id: String) -> Variant:
	return "alt" if kit == "alt" and GameData.alt_kits().has(warrior_id) else null


static func _starting_loadout(w: Dictionary, m: Dictionary, kit = null) -> Dictionary:
	var loadout := Builds.kit_to_loadout(GameData.alt_kits()[w["id"]]["kit"] if kit == "alt" else w["startingKit"])
	if m["startRanged"] and loadout.get("ranged") == null:
		# The culture's first ranged weapon: the lowest tier, then the cheapest.
		var ranged: Array = GameData.items_for_culture(w["culture"]).filter(func(it): return it["slot"] == "ranged" and it["kind"] == "weapon")
		ranged.sort_custom(func(a, b):
			if a["tier"] != b["tier"]:
				return a["tier"] < b["tier"]
			if a["cost"] != b["cost"]:
				return a["cost"] < b["cost"]
			return a["id"] < b["id"])
		if not ranged.is_empty():
			loadout["ranged"] = {"id": ranged[0]["id"], "q": 1}
	for slot in m["noSlots"]:
		loadout[slot] = null
	for slot in loadout:
		if loadout[slot] != null:
			loadout[slot]["q"] = int(m["quality"])
	return loadout


## JS createRun(warriorId, seed = Date.now()). Pass a seed: the wall-clock
## default is only for convenience and makes the run unreproducible.
## lobby: from Lobby.lobby_of(draft), the run's rivals. Runs without one
## (bots, tests, saves from before the draft) meet a random bot each round.
## heroic: the Heroic level; 0 leaves the run without the field.
## mutator: a run mutator's id; null leaves the run without the field.
## kit: "alt" for the warrior's alternate starting kit; null for its usual one.
static func create_run(warrior_id: String, seed_value = null, lobby = null, heroic = 0, mutator = null, kit = null) -> Dictionary:
	if not GameData.warriors().has(warrior_id):
		push_error("Unknown warrior: %s" % warrior_id)
		return {}
	var level := heroic_level(heroic)
	var h := heroic_rules(level)
	var mut = mutator_id(mutator)
	var m := mutator_rules(mut)
	var k = kit_id(kit, warrior_id)
	if seed_value == null:
		seed_value = int(Time.get_unix_time_from_system() * 1000)
	var w := GameData.warrior(warrior_id)
	var run := {
		"version": 1,
		"warriorId": warrior_id,
		"seed": Rng.seed_string(seed_value),
		"round": 1,
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"lives": int(RULES["lives"]) + int(h["lives"]),
		"gold": int(RULES["startGold"]) + int(h["startGold"]),
		"rerolls": 0,
		"loadout": _starting_loadout(w, m, k),
		"perks": [],
		"tactics": GameData.default_tactics().duplicate(),
		"market": 1,
		"marketSince": 1,
		"frozen": false,
		"streak": 0,
		## Beat the final champion (src/data/champions.js).
		"crowned": false,
		"relics": [],
		## Levels of drill bought (DRILL in src/data/constants.js).
		"drill": 0,
		## The battle order issued for the next fight (GameData.orders()), or null.
		"order": null,
		## Pending choices, oldest first: {reason, from?, options: [itemId]}.
		"discoveries": [],
		"discovered": 0,
		"shop": [],
		"history": [],
		"status": "shopping", # "shopping" | "won" | "lost"
	}
	if lobby != null:
		run["lobby"] = lobby.duplicate(true)
	if level != 0:
		run["heroic"] = level
	if mut != null:
		run["mutator"] = mut
	if k != null:
		run["kit"] = k
	roll_shop(run)
	return run


## Run effects of the relics held, and the mutator's win gold: interestMax,
## winGold, freeRerolls.
static func relic_econ(run: Dictionary) -> Dictionary:
	var econ := {"interestMax": 0, "winGold": int(mutator_rules(run)["winGold"]), "freeRerolls": 0}
	for id in run.get("relics", []):
		var e: Dictionary = GameData.item(id).get("econ", {})
		for k in e:
			econ[k] += int(e[k])
	return econ


## Can this item still do anything for the run? (Not a maxed duplicate, an owned perk or relic.)
static func _still_useful(run: Dictionary, item: Dictionary) -> bool:
	if item["kind"] == "perk":
		return not run["perks"].has(item["id"])
	if item["kind"] == "relic":
		return not run["relics"].has(item["id"])
	var cur = run["loadout"].get(item["slot"])
	return not (cur != null and cur["id"] == item["id"] and cur["q"] >= GameData.const_value("MAX_QUALITY"))


## keep: offers that stay (a frozen shop); the rest are drawn.
static func roll_shop(run: Dictionary, keep: Array = []) -> void:
	var rng := Rng.new("%s:shop:%d:%d" % [run["seed"], int(run["round"]), int(run["rerolls"])])
	var tier := int(run["market"])
	var culture: String = GameData.warrior(run["warriorId"])["culture"]
	var m := mutator_rules(run)
	var entries: Array = []
	for it in GameData.items_for_culture(culture):
		if it["tier"] <= tier and _still_useful(run, it) and not keep.has(it["id"]) and not m["noSlots"].has(it["slot"]):
			entries.append([it["id"], (RULES["newestTierWeight"] if it["tier"] == tier else 1) * m["slotWeight"].get(it["slot"], 1)])
	var shop: Array = keep.filter(func(id): return GameData.item(id)["kind"] != "relic")
	while shop.size() < RULES["shopSize"] and not entries.is_empty():
		var id = rng.weighted(entries)
		shop.append(id)
		for k in entries.size():
			if entries[k][0] == id:
				entries.remove_at(k)
				break
	# Rare goods: one relic offer after the gear.
	if int(run["market"]) >= RULES["relicMarket"]:
		var relic_id = null
		for id in keep:
			if GameData.item(id)["kind"] == "relic":
				relic_id = id
				break
		if relic_id == null:
			var open: Array = GameData.relic_ids().filter(func(id): return _still_useful(run, GameData.item(id)))
			if not open.is_empty():
				relic_id = rng.pick(open)
		if relic_id != null:
			shop.append(relic_id)
	run["shop"] = shop


static func refund_for(entry: Dictionary) -> int:
	return floori(float(GameData.item(entry["id"])["cost"]) * entry["q"] * RULES["sellRefund"])


## What buying shop slot `i` would do, for UI labels and bots, or null.
## {item, action, cost} plus toQ (upgrade) or replaces and refund (replace).
static func preview_buy(run: Dictionary, i: int) -> Variant:
	var shop: Array = run["shop"]
	if i < 0 or i >= shop.size() or shop[i] == null:
		return null
	return preview_item(run, shop[i])


## What getting item `id` would do: learn, equip, upgrade or replace.
static func preview_item(run: Dictionary, id: String) -> Dictionary:
	var item := GameData.item(id)
	if item["kind"] == "perk":
		return {"item": item, "action": "perks-full" if run["perks"].size() >= RULES["maxPerks"] else "learn", "cost": item["cost"]}
	if item["kind"] == "relic":
		return {"item": item, "action": "relics-full" if run["relics"].size() >= RULES["maxRelics"] else "take", "cost": item["cost"]}
	var cur = run["loadout"].get(item["slot"])
	if cur != null and cur["id"] == id:
		return {"item": item, "action": "upgrade", "toQ": int(cur["q"]) + 1, "cost": item["cost"]}
	if cur != null:
		return {"item": item, "action": "replace", "replaces": cur, "refund": refund_for(cur), "cost": item["cost"]}
	return {"item": item, "action": "equip", "cost": item["cost"]}


static func buy(run: Dictionary, i: int) -> Dictionary:
	var p = preview_buy(run, i)
	if p == null:
		return _err("Nothing there.")
	if run["gold"] < p["cost"]:
		return _err("Not enough gold.")
	var refusal = _refuse(p)
	if refusal != null:
		return refusal
	# A logged run (the player's) can take the purchase back: undo_buy.
	var snap = _buy_snapshot(run) if run.get("log") is Array else null
	_acquire(run, p)
	run["gold"] -= int(p["cost"])
	run["shop"][i] = null
	_note(run, ["buy", i])
	if snap != null:
		snap["id"] = p["item"]["id"]
		if not run.has("undo"):
			run["undo"] = []
		run["undo"].append(snap)
	return _ok()


## The purchase undo_buy would take back, {id, gold, ...}, or null.
static func last_buy(run: Dictionary) -> Variant:
	var u = run.get("undo")
	return u[u.size() - 1] if u is Array and not u.is_empty() else null


## Takes the last purchase back, for its full price: the run as it was
## before it. Only purchases since the last other action (bar tactics).
static func undo_buy(run: Dictionary) -> Dictionary:
	var u = last_buy(run)
	if u == null:
		return _err("Nothing to undo.")
	run["undo"].pop_back()
	if run["undo"].is_empty():
		run.erase("undo")
	for k in UNDO_KEYS:
		if u.has(k):
			run[k] = u[k].duplicate(true) if (u[k] is Dictionary or u[k] is Array) else u[k]
	_note(run, ["undoBuy"])
	return {"ok": true, "id": u["id"]}


## Why a previewed item can't be had, or null.
static func _refuse(p: Dictionary) -> Variant:
	if p["action"] == "perks-full":
		return _err("Training slots full (%d). Sell one first." % RULES["maxPerks"])
	if p["action"] == "relics-full":
		return _err("Relic slots full (%d). Sell one first." % RULES["maxRelics"])
	return null


## Puts a previewed item in the run (refunding what it replaces); the caller
## charges for it.
static func _acquire(run: Dictionary, p: Dictionary) -> void:
	var item: Dictionary = p["item"]
	match p["action"]:
		"learn":
			run["perks"].append(item["id"])
		"take":
			run["relics"].append(item["id"])
		"upgrade":
			var max_q := int(GameData.const_value("MAX_QUALITY"))
			run["loadout"][item["slot"]]["q"] = mini(max_q, p["toQ"])
			if int(run["loadout"][item["slot"]]["q"]) == max_q:
				_masterwork(run, item["id"])
		"replace":
			run["gold"] += p["refund"]
			run["loadout"][item["slot"]] = {"id": item["id"], "q": int(mutator_rules(run)["quality"])}
		"equip":
			run["loadout"][item["slot"]] = {"id": item["id"], "q": int(mutator_rules(run)["quality"])}


static func sell_slot(run: Dictionary, slot: String) -> Dictionary:
	var cur = run["loadout"].get(slot)
	if cur == null:
		return _err("Empty slot.")
	run["gold"] += refund_for(cur)
	run["loadout"][slot] = null
	_note(run, ["sellSlot", slot])
	return _ok()


## A ★★★ masterwork, after Battlegrounds' triples: discover one of a few
## relics, free. Only gear of masterworkMinTier or above earns one.
static func _masterwork(run: Dictionary, from_id: String) -> void:
	if int(GameData.item(from_id)["tier"]) < RULES["masterworkMinTier"]:
		return
	_discover(run, "masterwork", from_id)


## A loot champion beaten: discover one of a few relics. from: the
## champion's id, or null (a rival bot).
static func champion_reward(run: Dictionary, from) -> void:
	_discover(run, "champion", from)


## Queues a choice of discoverChoices relics the run doesn't hold.
static func _discover(run: Dictionary, reason: String, from) -> void:
	var rng := Rng.new("%s:discover:%d" % [run["seed"], int(run["discovered"])])
	run["discovered"] = int(run["discovered"]) + 1
	var pool: Array = GameData.relic_ids().filter(func(id): return _still_useful(run, GameData.item(id)))
	var options: Array = []
	while options.size() < RULES["discoverChoices"] and not pool.is_empty():
		var id = rng.pick(pool)
		options.append(id)
		pool = pool.filter(func(x): return x != id)
	if not options.is_empty():
		run["discoveries"].append({"reason": reason, "from": from, "options": options})


## Spoils of war: spoilsChoices pieces of the beaten opponent's gear (any
## culture's) on offer at spoilsPrice, as a discovery with prices. Pieces
## you already carry are left out.
static func _spoils(run: Dictionary, beaten: Dictionary) -> void:
	var rng := Rng.new("%s:spoils:%d" % [run["seed"], int(run["round"])])
	var pool: Array = []
	for slot in GameData.const_value("GEAR_SLOTS"):
		var e = beaten.get("loadout", {}).get(slot)
		if e == null or not GameData.items().has(e["id"]):
			continue
		var mine = run["loadout"].get(GameData.item(e["id"])["slot"])
		if mine == null or mine["id"] != e["id"]:
			pool.append(e["id"])
	var options: Array = []
	while options.size() < RULES["spoilsChoices"] and not pool.is_empty():
		var id = rng.pick(pool)
		options.append(id)
		pool = pool.filter(func(x): return x != id)
	if not options.is_empty():
		run["discoveries"].append({"reason": "spoils", "from": beaten["warriorId"], "options": options,
			"costs": options.map(func(id): return spoils_cost(id))})


## What a piece of spoils costs.
static func spoils_cost(id: String) -> int:
	return ceili(float(GameData.item(id)["cost"]) * float(RULES["spoilsPrice"]))


## What option i of a discovery costs: 0, or its price (spoils).
static func discovery_cost(d: Dictionary, i: int) -> int:
	var costs = d.get("costs")
	return int(costs[i]) if costs is Array and i < costs.size() else 0


## The run's champions, drawn from its seed: one for each loot round, then
## the final one. Never a champion of your own warrior; in an era draft,
## only champions of its warriors.
static func champions_for_run(run: Dictionary) -> Dictionary:
	var rng := Rng.new("%s:champions" % run["seed"])
	var era = era_warriors(run)
	var pool: Array = GameData.champion_ids().filter(func(id):
		var w: String = GameData.champions()[id]["warriorId"]
		return w != run["warriorId"] and (era == null or era.has(w)))
	var picks: Array = []
	for i in GameData.champion_rules()["lootRounds"].size() + 1:
		var id = rng.pick(pool)
		picks.append(id)
		pool = pool.filter(func(x): return x != id)
	return {"loot": picks.slice(0, picks.size() - 1), "final": picks.back()}


## This round's champion, or null: {id, kind: "loot" | "final"}. The final
## comes once you have winsToFinish wins.
static func champion_round(run: Dictionary) -> Variant:
	if run["status"] != "shopping":
		return null
	var c := champions_for_run(run)
	if int(run["wins"]) >= RULES["winsToFinish"]:
		return {"id": c["final"], "kind": "final"}
	var loot: Array = GameData.champion_rules()["lootRounds"]
	for i in loot.size():
		if int(loot[i]) == int(run["round"]):
			return {"id": c["loot"][i], "kind": "loot"}
	return null


## Takes option i of the oldest pending discovery, for free.
static func pick_discovery(run: Dictionary, i: int) -> Dictionary:
	if run["discoveries"].is_empty():
		return _err("Nothing to choose.")
	var options: Array = run["discoveries"][0]["options"]
	if i < 0 or i >= options.size():
		return _err("Nothing there.")
	var cost := discovery_cost(run["discoveries"][0], i)
	if run["gold"] < cost:
		return _err("Not enough gold.")
	var p := preview_item(run, options[i])
	var refusal = _refuse(p)
	if refusal != null:
		return refusal
	if p["action"] == "upgrade" and int(run["loadout"][p["item"]["slot"]]["q"]) >= int(GameData.const_value("MAX_QUALITY")):
		return _err("It can’t be improved further.")
	var d: Dictionary = run["discoveries"].pop_front()
	run["gold"] -= cost
	_acquire(run, p)
	# A partner's gift keeps its stars (an upgrade still adds one).
	if d.has("qs") and p["action"] in ["equip", "replace"]:
		run["loadout"][p["item"]["slot"]]["q"] = int(d["qs"][i])
	_note(run, ["pickDiscovery", i])
	return _ok()


# ── Gifts between Duo partners (data/duo.js gift; JS run.js) ──

## Whether the run may send its partner a gift now: null, or why not.
static func gift_refusal(run: Dictionary) -> Variant:
	if not run.get("duo") is Dictionary:
		return "Only partners send gifts."
	if run["status"] != "shopping":
		return "The run is over."
	var lobby = run["duo"].get("lobby")
	if lobby is Dictionary:
		var mate = null
		for t in lobby["teams"]:
			if t.has(lobby["seat"]):
				for x in t:
					if x != lobby["seat"]:
						mate = x
		if mate == null or not (lobby.get("names", {}) is Dictionary) or lobby.get("names", {}).get(mate) == null:
			return "Your partner is a bot: gifts go to players."
	if run.get("gifts", {}).has(str(int(run["round"]))):
		return "One gift a round: you’ve sent this round’s."
	return null


static func _gift_max() -> int:
	return int(GameData.duo_rules()["gift"]["maxGold"])


## Sends your partner gold: it reaches them at their next shop.
static func gift_gold(run: Dictionary, n: int) -> Dictionary:
	var why = gift_refusal(run)
	if why != null:
		return _err(why)
	if n < 1 or n > _gift_max():
		return _err("From 1 to %d gold." % _gift_max())
	if n > int(run["gold"]):
		return _err("Not enough gold.")
	run["gold"] -= n
	var g: Dictionary = run.get("gifts", {}).duplicate()
	g[str(int(run["round"]))] = {"gold": n}
	run["gifts"] = g
	_note(run, ["giftGold", n])
	return _ok()


## Sends your partner the gear in a slot, stars and all: it leaves your loadout now.
static func gift_slot(run: Dictionary, slot: String) -> Dictionary:
	var why = gift_refusal(run)
	if why != null:
		return _err(why)
	var cur = run["loadout"].get(slot) if GameData.const_value("GEAR_SLOTS").has(slot) else null
	if cur == null:
		return _err("Empty slot.")
	run["loadout"][slot] = null
	var g: Dictionary = run.get("gifts", {}).duplicate()
	g[str(int(run["round"]))] = {"item": {"id": cur["id"], "q": int(cur.get("q", 1))}}
	run["gifts"] = g
	_note(run, ["giftSlot", slot])
	return _ok()


## Whether g is a gift as gift_gold or gift_slot leave it.
static func valid_gift(g) -> bool:
	if not g is Dictionary:
		return false
	if g.has("gold"):
		var n = g["gold"]
		return (n is int or n is float) and float(n) == floor(float(n)) and int(n) >= 1 and int(n) <= _gift_max()
	var it = g.get("item")
	if not it is Dictionary or not it.get("id") is String or not GameData.items().has(it["id"]):
		return false
	if not GameData.const_value("GEAR_SLOTS").has(GameData.item(it["id"]).get("slot")):
		return false
	var q = it.get("q")
	return (q is int or q is float) and float(q) == floor(float(q)) and int(q) >= 1 and int(q) <= int(GameData.const_value("MAX_QUALITY"))


## A partner's gift arrives (JS receiveGift): gold at once; gear as a free
## choice keeping its stars, or for a bot's draft (take) equipped at once.
static func receive_gift(run: Dictionary, g, from = null, take := false) -> void:
	if not valid_gift(g):
		return
	if g.has("gold"):
		run["gold"] += int(g["gold"])
		return
	var id: String = g["item"]["id"]
	var slot: String = GameData.item(id)["slot"]
	if take:
		var cur = run["loadout"].get(slot)
		if cur != null:
			run["gold"] += refund_for(cur)
		run["loadout"][slot] = {"id": id, "q": int(g["item"]["q"])}
		return
	run["discoveries"].append({"reason": "gift", "from": from, "options": [id], "qs": [int(g["item"]["q"])]})


## Lets the oldest pending discovery go.
static func skip_discovery(run: Dictionary) -> Dictionary:
	if run["discoveries"].is_empty():
		return _err("Nothing to choose.")
	run["discoveries"].pop_front()
	_note(run, ["skipDiscovery"])
	return _ok()


static func sell_relic(run: Dictionary, relic_id: String) -> Dictionary:
	var idx: int = run["relics"].find(relic_id)
	if idx < 0:
		return _err("Not held.")
	run["relics"].remove_at(idx)
	run["gold"] += floori(float(GameData.item(relic_id)["cost"]) * RULES["sellRefund"])
	_note(run, ["sellRelic", relic_id])
	return _ok()


static func sell_perk(run: Dictionary, perk_id: String) -> Dictionary:
	var idx: int = run["perks"].find(perk_id)
	if idx < 0:
		return _err("Not learned.")
	run["perks"].remove_at(idx)
	run["gold"] += floori(float(GameData.item(perk_id)["cost"]) * RULES["sellRefund"])
	_note(run, ["sellPerk", perk_id])
	return _ok()


## What the next reroll costs: free while the quartermaster's rerolls last.
static func reroll_cost(run: Dictionary) -> int:
	return 0 if int(run["rerolls"]) < relic_econ(run)["freeRerolls"] else int(RULES["rerollCost"]) + int(heroic_rules(run)["rerollCost"])


static func reroll(run: Dictionary) -> Dictionary:
	var cost := reroll_cost(run)
	if run["gold"] < cost:
		return _err("Not enough gold.")
	run["gold"] -= cost
	run["rerolls"] = int(run["rerolls"]) + 1
	run["frozen"] = false
	roll_shop(run)
	_note(run, ["reroll"])
	return _ok()


## Holds a war council this round: pays councilCost once. The fights it
## shows are the client's (they change nothing), so only the gold is the
## run's; run["council"] keeps the round it was paid for.
static func council(run: Dictionary) -> Dictionary:
	if run.get("council") != null and int(run["council"]) == int(run["round"]):
		return _err("Already held this round.")
	if run["gold"] < int(RULES["councilCost"]):
		return _err("Not enough gold.")
	run["gold"] -= int(RULES["councilCost"])
	run["council"] = run["round"]
	_note(run, ["council"])
	return _ok()


## Buys a level of drill (DRILL): it stays with the warrior for the rest of the run.
static func drill(run: Dictionary) -> Dictionary:
	var d: Dictionary = GameData.const_value("DRILL")
	if int(run.get("drill", 0)) >= int(d["maxLevel"]):
		return _err("Fully drilled.")
	if run["gold"] < int(d["cost"]):
		return _err("Not enough gold.")
	run["gold"] -= int(d["cost"])
	run["drill"] = int(run.get("drill", 0)) + 1
	_note(run, ["drill"])
	return _ok()


static func set_tactic(run: Dictionary, key: String, value: String) -> Dictionary:
	var options = GameData.tactic_options().get(key)
	if options == null or not options.any(func(o): return o["id"] == value):
		return _err("Unknown tactic.")
	run["tactics"][key] = value
	_note(run, ["setTactic", key, value])
	return _ok()


## The tactics switch (TACTIC_SWITCHES). key "when" picks its condition, or
## null to remove it; a tactic key ("range", "target", "tempo") sets what it
## switches to, or null to leave that tactic as it is.
static func set_switch(run: Dictionary, key: String, value) -> Dictionary:
	var res := _change_switch(run, key, value)
	if res["ok"]:
		_note(run, ["setSwitch", key, value])
	return res


static func _change_switch(run: Dictionary, key: String, value) -> Dictionary:
	var tactics: Dictionary = run["tactics"]
	if key == "when":
		if value == null:
			tactics.erase("switch")
			return _ok()
		if not GameData.tactic_switches().any(func(c): return c["id"] == value):
			return _err("Unknown condition.")
		var then = tactics["switch"]["then"] if tactics.get("switch") is Dictionary else {}
		tactics["switch"] = {"when": value, "then": then}
		return _ok()
	var options = GameData.tactic_options().get(key)
	if options == null:
		return _err("Unknown tactic.")
	if not (tactics.get("switch") is Dictionary):
		return _err("Choose when to switch first.")
	if value == null:
		tactics["switch"]["then"].erase(key)
	elif not options.any(func(o): return o["id"] == value):
		return _err("Unknown tactic.")
	else:
		tactics["switch"]["then"][key] = value
	return _ok()


## JS battleCry: a battle cry (GameData.battle_cries()) in the next fight,
## called on its tick t. The fight screen calls it during playback and
## plays the fight on with it; the fight spends it. Once a fight.
static func battle_cry(run: Dictionary, t: int, kind: String) -> Dictionary:
	if run["status"] != "shopping":
		return _err("The run is over.")
	if not GameData.battle_cries().has(kind):
		return _err("Unknown battle cry.")
	if t < 1 or t > int(RULES["maxCryTick"]):
		return _err("Not a tick of the fight.")
	if run.get("cry") is Dictionary:
		return _err("One battle cry a fight.")
	run["cry"] = {"t": t, "kind": kind}
	_note(run, ["battleCry", t, kind])
	return _ok()


## JS setOrder: issues a battle order for the next fight (null withdraws
## it). It's paid now; changing or withdrawing it refunds the old one, as it
## isn't spent until the fight.
static func set_order(run: Dictionary, id) -> Dictionary:
	if run["status"] != "shopping":
		return _err("The run is over.")
	var next = null if id == null else GameData.order(id)
	if id != null and next == null:
		return _err("Unknown order.")
	if id == run.get("order"):
		return _ok()
	var refund: int = int(GameData.order(run["order"])["cost"]) if run.get("order") != null else 0
	if next != null and next.get("needs") == "ranged" and run["loadout"].get("ranged") == null:
		return _err("It needs a ranged weapon.")
	if next != null and int(run["gold"]) + refund < int(next["cost"]):
		return _err("Not enough gold.")
	run["gold"] = int(run["gold"]) + refund - (int(next["cost"]) if next != null else 0)
	run["order"] = next["id"] if next != null else null
	_note(run, ["setOrder", run["order"]])
	return _ok()


## JS supplyFits: whether the run carries what a supply needs (`needs`).
static func supply_fits(run: Dictionary, supply: Dictionary) -> bool:
	match supply.get("needs"):
		"ranged":
			return run["loadout"].get("ranged") != null
		"shield":
			return run["loadout"].get("shield") != null
		"armor":
			for slot in GameData.const_value("GEAR_SLOTS"):
				var e = run["loadout"].get(slot)
				if e != null and GameData.item(e["id"])["kind"] == "armor":
					return true
			return false
	return true


## JS buySupply: packs a battle supply (GameData.supplies()) for the next fight.
static func buy_supply(run: Dictionary, id: String) -> Dictionary:
	if run["status"] != "shopping":
		return _err("The run is over.")
	var s = GameData.supply(id)
	if s == null:
		return _err("Unknown supply.")
	var held: Array = run.get("supplies", [])
	if held.has(id):
		return _err("Already packed.")
	var most := int(GameData.supply_rules()["max"])
	if held.size() >= most:
		return _err("You can carry %d supplies into a fight." % most)
	if not supply_fits(run, s):
		return _err({"ranged": "It needs a ranged weapon.", "shield": "It needs a shield.", "armor": "It needs armor."}[s["needs"]])
	if s.get("arena") != null and Arena.arena_for_run(run) != s["arena"]:
		return _err("Only for a fight in %s." % String(GameData.arenas()[s["arena"]]["name"]).to_lower())
	if int(run["gold"]) < int(s["cost"]):
		return _err("Not enough gold.")
	run["gold"] = int(run["gold"]) - int(s["cost"])
	run["supplies"] = held + [id]
	_note(run, ["buySupply", id])
	return _ok()


## JS dropSupply: unpacks a supply before the fight, for its full price back.
static func drop_supply(run: Dictionary, id: String) -> Dictionary:
	var held: Array = run.get("supplies", [])
	if not held.has(id):
		return _err("Not packed.")
	run["gold"] = int(run["gold"]) + int(GameData.supply(id)["cost"])
	run["supplies"] = held.filter(func(x): return x != id)
	if (run["supplies"] as Array).is_empty():
		run.erase("supplies")
	_note(run, ["dropSupply", id])
	return _ok()


static func to_build(run: Dictionary) -> Dictionary:
	var build := {
		"warriorId": run["warriorId"],
		"loadout": run["loadout"].duplicate(true),
		"perks": run["perks"].duplicate(),
		"relics": run["relics"].duplicate(),
		"tactics": run["tactics"].duplicate(true),
	}
	if run.get("order") != null:
		build["order"] = run["order"]
	if run.get("supplies", []).size() > 0:
		build["supplies"] = run["supplies"].duplicate()
	if int(run.get("drill", 0)) > 0:
		build["drill"] = int(run["drill"])
	if run.get("cry") is Dictionary:
		build["cry"] = run["cry"].duplicate()
	var loc = carried_wound(run)
	if loc != null:
		build["wounds"] = {loc: int(GameData.events()["wound"]["level"])}
	return build


## Where the run's warrior carries an untreated lingering wound into the next
## fight, or null.
static func carried_wound(run: Dictionary) -> Variant:
	var ev = run.get("event")
	if ev is Dictionary and ev["id"] == "wound" and not ev.get("taken", false):
		return ev["location"]
	return null


## What each event could offer the run now; empty = it can't come up.
static func _event_options(run: Dictionary) -> Dictionary:
	# Champion rounds leave no spoils and no wound.
	var history: Array = run["history"]
	var last = history.back()["outcome"] if not history.is_empty() and not history.back().has("champion") else null
	var tier := int(run["market"])
	var culture: Array = GameData.items_for_culture(GameData.warrior(run["warriorId"])["culture"])
	var max_q := int(GameData.const_value("MAX_QUALITY"))
	var smith: Array = []
	for s in GameData.const_value("GEAR_SLOTS"):
		var cur = run["loadout"].get(s)
		if cur != null and int(cur["q"]) < max_q:
			smith.append(s)
	var veteran: Array = []
	if run["perks"].size() < RULES["maxPerks"]:
		for it in culture:
			if it["kind"] == "perk" and it["tier"] <= tier and not run["perks"].has(it["id"]):
				veteran.append(it["id"])
	var caravan: Array = []
	for it in culture:
		if it["kind"] != "perk" and int(it["tier"]) == tier + 1 and _still_useful(run, it) and not mutator_rules(run)["noSlots"].has(it["slot"]):
			caravan.append(it["id"])
	var opts := {"smith": smith, "veteran": veteran, "caravan": caravan, "spoils": ["purse"], "wound": ["arms", "legs"]}
	for id in GameData.event_ids():
		var after = GameData.events()[id].get("after")
		if after != null and after != last:
			opts[id] = []
	return opts


## Shop price of an event's item, after its discount.
static func _offer_cost(event: Dictionary, item_id: String) -> int:
	return maxi(1, ceili(float(GameData.item(item_id)["cost"]) * float(event.get("discount", 1))))


## Draws the round's event, if any, from (run seed, round). Gifts apply at
## once; offers wait in run["event"] until taken or the round ends.
static func roll_event(run: Dictionary) -> void:
	run.erase("event")
	var rng := Rng.new("%s:event:%d" % [run["seed"], int(run["round"])])
	if not rng.chance(float(GameData.event_rules()["chance"])):
		return
	var opts := _event_options(run)
	var open: Array = []
	for id in GameData.event_ids():
		if not opts[id].is_empty():
			open.append([id, GameData.events()[id]["weight"]])
	if open.is_empty():
		return
	var id: String = rng.weighted(open)
	var pick = rng.pick(opts[id])
	var ev: Dictionary = GameData.events()[id]
	match id:
		"smith":
			var cur: Dictionary = run["loadout"][pick]
			run["event"] = {"id": id, "slot": pick, "item": cur["id"], "cost": _offer_cost(ev, cur["id"])}
		"veteran", "caravan":
			run["event"] = {"id": id, "item": pick, "cost": _offer_cost(ev, pick)}
		"spoils":
			run["gold"] += int(ev["gold"])
			run["event"] = {"id": id, "gold": int(ev["gold"]), "taken": true}
		"wound":
			run["event"] = {"id": id, "location": pick, "cost": int(ev["cost"])}


## Takes the round's offer: pays for it and gets it (an upgrade, a
## technique, gear, a surgeon).
static func take_event(run: Dictionary) -> Dictionary:
	var ev = run.get("event")
	if not (ev is Dictionary) or ev.get("taken", false) or GameData.events()[ev["id"]]["kind"] != "offer":
		return _err("Nothing on offer.")
	if run["gold"] < ev["cost"]:
		return _err("Not enough gold.")
	var max_q := int(GameData.const_value("MAX_QUALITY"))
	match ev["id"]:
		"smith":
			var cur = run["loadout"].get(ev["slot"])
			if cur == null or cur["id"] != ev["item"]:
				return _err("The smith came for your %s." % GameData.item(ev["item"])["name"])
			if int(cur["q"]) >= max_q:
				return _err("It can’t be improved further.")
			cur["q"] = int(cur["q"]) + 1
			if int(cur["q"]) == max_q:
				_masterwork(run, cur["id"])
		"veteran", "caravan":
			var p := preview_item(run, ev["item"])
			if p["action"] == "perks-full":
				return _err("Training slots full (%d). Sell one first." % RULES["maxPerks"])
			if p["action"] == "upgrade" and int(run["loadout"][p["item"]["slot"]]["q"]) >= max_q:
				return _err("It can’t be improved further.")
			if p["item"]["kind"] == "perk" and run["perks"].has(ev["item"]):
				return _err("Already learned.")
			_acquire(run, p)
		# wound: the surgeon treats it, so it stays out of the next fight.
	run["gold"] -= int(ev["cost"])
	ev["taken"] = true
	_note(run, ["takeEvent"])
	return _ok()


## run (optional): its relics can raise the cap.
static func interest_for(gold: int, run = null) -> int:
	return mini(interest_max(run), floori(gold / float(RULES["interestPer"])))


static func interest_max(run = null) -> int:
	if run != null and mutator_rules(run)["noInterest"]:
		return 0
	return maxi(0, int(RULES["interestMax"]) + (int(relic_econ(run)["interestMax"]) + int(heroic_rules(run)["interestMax"]) if run != null else 0))


## plunder: gold the last fight's win paid (plunder rights).
static func next_round(run: Dictionary, plunder := 0) -> void:
	var interest := interest_for(int(run["gold"]), run)
	var streak := streak_bonus(int(run["streak"]))
	var base := int(RULES["goldPerRound"]) + int(heroic_rules(run)["goldPerRound"])
	run["lastIncome"] = {"base": base, "interest": interest, "streak": streak, "plunder": plunder}
	run["round"] = int(run["round"]) + 1
	run["gold"] += base + interest + streak + plunder
	run["rerolls"] = 0
	run["order"] = null
	run.erase("supplies")
	var keep: Array = _frozen_offers(run) if run.get("frozen", false) else []
	run["frozen"] = false
	roll_shop(run, keep)
	roll_event(run)


## outcome: "win" | "loss" | "draw". summary's keys are added to the history entry.
## A champion round adds the champion's id to the entry: see champion_round.
## Records a round's fight. beaten: the opponent's build, for the spoils of
## war (without it there are none).
static func record_result(run: Dictionary, outcome: String, summary := {}, beaten = null) -> void:
	_note(run, ["fight", outcome])
	var champ = champion_round(run)
	# style: what the lobby saw you fight with; rival bots read it (Bot.style_of).
	var entry := {"round": run["round"], "outcome": outcome,
		"style": "ranged" if run["loadout"].get("ranged") != null else "melee"}
	if champ != null:
		entry["champion"] = champ["id"]
	if run.get("order") != null:
		entry["order"] = run["order"]
	if run.get("supplies", []).size() > 0:
		entry["supplies"] = run["supplies"].duplicate()
	entry.merge(summary, true)
	run["history"].append(entry)
	# The fight spent the battle order, the supplies and the battle cry.
	run["order"] = null
	run.erase("supplies")
	run.erase("cry")
	if champ != null and champ["kind"] == "final":
		# The run is complete either way; the final decides the crown.
		run["crowned"] = outcome == "win"
		run["status"] = "won"
		return
	if champ != null:
		# A loot round: a win earns a relic, and nothing else changes.
		if outcome == "win":
			champion_reward(run, champ["id"])
	else:
		run["streak"] = _next_streak(int(run["streak"]), outcome)
		if outcome == "win":
			run["wins"] += 1
			if beaten is Dictionary and int(run["wins"]) % int(RULES["spoilsEvery"]) == 0:
				_spoils(run, beaten)
		elif outcome == "loss":
			run["losses"] += 1
			# Spared by the crowd (the munus, src/data/customs.js): the life is kept.
			if summary.get("method") != "missio":
				run["lives"] -= 1
		else:
			run["draws"] += 1

	if run["lives"] <= 0:
		run["status"] = "lost"
	else:
		run["status"] = "shopping"
		next_round(run, relic_econ(run)["winGold"] if outcome == "win" else 0)
