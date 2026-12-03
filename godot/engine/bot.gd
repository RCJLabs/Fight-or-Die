class_name Bot
extends RefCounted
## Port of src/engine/bot.js: bot drafters that shop through the same run
## rules as the player. Gate: tests/golden/runs.json (draft, opponent).
##
## RNG (GODOT_PORT.md 6.2): rng "<seed>:brain" picks range, target, tempo,
## then valueOf draws once per shop slot holding an affordable item that
## isn't perks-full. The bot's run uses seed "<seed>:bot".


static func random_tactics(rng: Rng) -> Dictionary:
	var opts := GameData.tactic_options()
	return {
		"range": rng.pick(opts["range"])["id"],
		"target": rng.pick(opts["target"])["id"],
		"tempo": rng.pick(opts["tempo"])["id"],
	}


## How much a bot wants shop slot `i`. Above 1 = worth buying.
static func _value_of(run: Dictionary, i: int, rng: Rng, personality: String) -> float:
	var p = Run.preview_buy(run, i)
	if p == null or p["cost"] > run["gold"] or p["action"] == "perks-full" or p["action"] == "relics-full":
		return 0.0
	if personality == "random":
		return rng.next() * 3
	return _worth(run, p, rng)


## A greedy bot's value for getting a previewed item (see _value_of).
static func _worth(run: Dictionary, p: Dictionary, rng: Rng) -> float:
	var item: Dictionary = p["item"]
	match p["action"]:
		"learn":
			return 2 + rng.next()
		"take":
			return _relic_worth(run, item) + rng.next()
		"equip":
			# Shields are dead weight if every weapon is two-handed.
			if item["kind"] == "shield" and not _has_one_handed_non_dagger(run):
				return 0.5 * rng.next()
			return 3 + item["tier"] * 0.3 + rng.next()
		"upgrade":
			return 1.4 + rng.next() * 0.6
		"replace":
			var cur := GameData.item(p["replaces"]["id"])
			var delta: float = item["cost"] - cur["cost"] * p["replaces"]["q"] * 0.8
			return 1 + delta * 0.4 + rng.next() * 0.5 if delta > 0 else 0.3 * rng.next()
	return 0.0


static func _has_one_handed_non_dagger(run: Dictionary) -> bool:
	var loadout: Dictionary = run["loadout"]
	for slot in loadout:
		var e = loadout[slot]
		if e != null:
			var it := GameData.item(e["id"])
			if it.get("hands") == 1 and it["slot"] != "dagger":
				return true
	return false


## Should the bot take the round's event offer? Greedy bots take the good
## deals; random ones flip a coin.
static func _wants_event(run: Dictionary, rng: Rng, personality: String) -> bool:
	var ev = run.get("event")
	if not (ev is Dictionary) or ev.get("taken", false) or ev["cost"] > run["gold"]:
		return false
	if personality == "random":
		return rng.chance(0.5)
	if ev["id"] != "caravan":
		return true
	var p := Run.preview_item(run, ev["item"])
	if p["action"] != "replace":
		return true
	return p["item"]["cost"] > GameData.item(p["replaces"]["id"])["cost"] * p["replaces"]["q"] * 0.8


## Bots shop one round at a time, so a relic that pays over many fights
## (econ) is worth little to them, and missiles only to a build with a
## missile weapon.
static func _relic_worth(run: Dictionary, item: Dictionary) -> float:
	if item.has("econ"):
		return 1.2
	if item.get("mods", {}).has("ammo") and run["loadout"].get("ranged") == null:
		return 0.5
	return 2.5


## The price at which greedy bots buy the next market tier: the old unlock
## pace for tiers 2 and 3 (rounds 3 and 5). They also buy it when nothing in
## the shop is worth their gold, since a new tier restocks the market.
const MARKET_MARK := {2: 3, 3: 6, 4: 5}


## Takes the best of each pending discovery (a masterwork's free offers).
## Greedy bots score the options like shop items; random ones pick any.
static func _resolve_discoveries(run: Dictionary, rng: Rng, personality: String) -> void:
	for _guard in 10:
		if run["discoveries"].is_empty():
			return
		var ok: Array = []
		var options: Array = run["discoveries"][0]["options"]
		for i in options.size():
			var p := Run.preview_item(run, options[i])
			if p["action"] != "perks-full" and p["action"] != "relics-full":
				ok.append([i, p])
		if ok.is_empty():
			Run.skip_discovery(run)
			continue
		var best: int = ok[0][0]
		if personality == "random":
			best = rng.pick(ok)[0]
		else:
			var best_v := -1.0
			for e in ok:
				var v := _worth(run, e[1], rng)
				if v > best_v:
					best = e[0]
					best_v = v
		if not Run.pick_discovery(run, best)["ok"]:
			Run.skip_discovery(run)


static func _wants_market(run: Dictionary, rng: Rng, personality: String) -> bool:
	var price = Run.market_price(run)
	if price == null or price > run["gold"]:
		return false
	if personality == "random":
		return rng.chance(0.3)
	return price <= MARKET_MARK[int(run["market"]) + 1]


static func _shop_round(run: Dictionary, rng: Rng, personality: String) -> void:
	if _wants_market(run, rng, personality):
		Run.upgrade_market(run)
	if _wants_event(run, rng, personality):
		Run.take_event(run)
	_resolve_discoveries(run, rng, personality)
	var rerolls_left := 2
	for _guard in 30:
		var best := -1
		var best_v := 1.0
		for i in run["shop"].size():
			var v := _value_of(run, i, rng, personality)
			if v > best_v:
				best = i
				best_v = v
		if best >= 0:
			Run.buy(run, best)
			_resolve_discoveries(run, rng, personality)
			continue
		# Nothing worth buying: a new market tier restocks the shop.
		var price = Run.market_price(run)
		if personality != "random" and price != null and price <= run["gold"]:
			Run.upgrade_market(run)
			continue
		if rerolls_left > 0 and run["gold"] >= Run.reroll_cost(run) + 3:
			Run.reroll(run)
			rerolls_left -= 1
			continue
		break


## Draft a build by shopping for `rounds` rounds. personality: "greedy" | "random".
## Returns {warriorId, personality, build}.
static func draft_bot(warrior_id: String, rounds: int, seed_value, personality := "greedy") -> Dictionary:
	var seed_s := Rng.seed_string(seed_value)
	var rng := Rng.new("%s:brain" % seed_s)
	var run := Run.create_run(warrior_id, "%s:bot" % seed_s)
	run["tactics"] = random_tactics(rng)
	var rules := GameData.champion_rules()
	for r in range(1, rounds + 1):
		if r > 1:
			# Rival bots meet the loot champions too, and sometimes win a relic.
			if rules["lootRounds"].any(func(x): return int(x) == r - 1) and rng.chance(rules["botWinChance"]):
				Run.champion_reward(run, null)
			Run.next_round(run)
		_shop_round(run, rng, personality)
		_issue_order(run, Rng.new("%s:order:%d" % [seed_s, r]))
	return {"warriorId": warrior_id, "personality": personality, "build": Run.to_build(run)}


## JS issueOrder: a battle order for the coming fight, if the bot has gold
## left and the dice say so (ORDER_RULES.botChance): one that suits its
## build, by the order's `bot` rule. Its own rng, so orders leave the rest of
## a draft's draws alone.
static func _issue_order(run: Dictionary, rng: Rng) -> void:
	if not rng.chance(GameData.order_rules()["botChance"]):
		return
	var kind := "ranged" if run["loadout"].get("ranged") != null else "melee"
	var fits: Array = []
	for id in GameData.order_ids():
		var o: Dictionary = GameData.order(id)
		if int(o["cost"]) > int(run["gold"]) or o.get("bot") == null:
			continue
		if o["bot"] == "any" or o["bot"] == kind:
			fits.append(id)
	if not fits.is_empty():
		Run.set_order(run, rng.pick(fits))


## A champion met in `round`: a greedy draft lootLead or finalLead rounds
## ahead, carrying the champion's relic instead of whatever the draft held;
## the final champion also carries war prizes, fight relics drawn from the
## seed, up to finalRelics.
static func champion_opponent(seed_value, round: int, champ: Dictionary) -> Dictionary:
	var rules := GameData.champion_rules()
	var c: Dictionary = GameData.champions()[champ["id"]]
	var final: bool = champ["kind"] == "final"
	var key := "%s:champion:%s" % [Rng.seed_string(seed_value), champ["id"]]
	var build: Dictionary = draft_bot(c["warriorId"], round + int(rules["finalLead"] if final else rules["lootLead"]), key, "greedy")["build"]
	var relics: Array = c["relics"].duplicate()
	if final:
		var rng := Rng.new("%s:prize" % key)
		var prizes: Array = GameData.relic_ids().filter(func(id): return not GameData.item(id).has("econ") and not relics.has(id))
		while relics.size() < int(rules["finalRelics"]) and not prizes.is_empty():
			var id = rng.pick(prizes)
			relics.append(id)
			prizes = prizes.filter(func(x): return x != id)
	build["relics"] = relics
	var who := champ.duplicate()
	who["name"] = c["name"]
	return {"warriorId": c["warriorId"], "personality": "champion", "champion": who, "build": build}


## The opponent a run faces in a given round. Deterministic per (seed, round).
static func opponent_for(seed_value, round: int) -> Dictionary:
	var key := "%s:opp:%d" % [Rng.seed_string(seed_value), round]
	var rng := Rng.new(key)
	var warrior_id: String = rng.pick(GameData.warrior_ids())
	var personality := "greedy" if rng.chance(0.75) else "random"
	return draft_bot(warrior_id, round, key, personality)


## A lobby rival's build in a given round. The same bot shops round after
## round (one seed per rival), so a rival met again has grown.
static func rival_opponent(seed_value, rival: Dictionary, round: int) -> Dictionary:
	var key := "%s:rival:%s" % [Rng.seed_string(seed_value), rival["seat"]]
	var personality := "greedy" if Rng.new(key).chance(0.75) else "random"
	var out := {"seat": rival["seat"]}
	out.merge(draft_bot(rival["warriorId"], round, key, personality))
	return out


## The opponent for a run's current round: its lobby rival, or a random bot
## for runs without a lobby.
## A champion, the lobby rival, or a random bot for runs without a lobby.
static func opponent_for_run(run: Dictionary) -> Dictionary:
	var champ = Run.champion_round(run)
	if champ != null:
		return champion_opponent(run["seed"], int(run["round"]), champ)
	if not run.has("lobby"):
		return opponent_for(run["seed"], int(run["round"]))
	return rival_opponent(run["seed"], Lobby.rival_for(run["lobby"], int(run["round"])), int(run["round"]))
