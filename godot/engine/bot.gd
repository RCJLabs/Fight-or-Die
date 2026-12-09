class_name Bot
extends RefCounted
## Port of src/engine/bot.js: bot drafters that shop through the same run
## rules as the player, tuned by BOT_RULES (src/data/bots.js, bots.json).
## Gate: tests/golden/runs.json (draft, opponent).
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


## The rival style a bot's run shops by (src/data/rivals.js), or {} for
## plain BOT_RULES.
static func _style_rules(run: Dictionary) -> Dictionary:
	return GameData.rival_styles().get(run.get("botStyle", ""), {})


const ARMOR_SLOTS := ["head", "torso", "arms", "legs", "shield"]


## A style's gearBias for a gain in `slot`: armor or weapon, else 1.
static func _slot_bias(run: Dictionary, slot: String) -> float:
	var b = _style_rules(run).get("gearBias")
	if not (b is Dictionary):
		return 1.0
	return float(b.get("armor" if ARMOR_SLOTS.has(slot) else "weapon", 1.0))


## How much a bot wants shop slot `i`. Above 1 = worth buying.
static func _value_of(run: Dictionary, i: int, rng: Rng, personality: String, now = null) -> float:
	var p = Run.preview_buy(run, i)
	if p == null or p["cost"] > run["gold"] or p["action"] == "perks-full" or p["action"] == "relics-full":
		return 0.0
	# A copy of an item it has just made ★★★ can't be bought.
	if p["action"] == "upgrade" and int(p["toQ"]) > int(GameData.const_value("MAX_QUALITY")):
		return 0.0
	if personality == "random":
		return rng.next() * 3
	return _worth(run, p, rng, personality, now)


## Gold a smart bot keeps banked for interest (BOT_RULES): none in the
## opening or the spend-down, else its share of the interest cap.
static func bank_target(run: Dictionary) -> int:
	var rules := GameData.bot_rules()
	var st := _style_rules(run)
	var round := int(run["round"])
	if round <= int(st.get("openRounds", rules["openRounds"])):
		return 0
	var spend_from := int(st.get("spendFrom", rules["spendFrom"]))
	if spend_from > 0 and round >= spend_from:
		return 0
	return floori(float(st.get("bank", rules["bank"])) * Run.interest_max(run) * int(Run.RULES["interestPer"]))


## May a bot spend `cost` on something worth `v`? Smart bots keep their
## bank, unless it's a strong buy.
static func _can_spend(run: Dictionary, personality: String, cost: int, v: float) -> bool:
	if personality != "smart":
		return true
	return int(run["gold"]) - cost >= bank_target(run) or v >= float(GameData.bot_rules()["strongBuy"])


## How a bot reads its opponent: "ranged" or "melee", or "" if unknown
## (JS null). foe: what it knows of them, either
##   {style}     the build they last fought with, which the whole lobby saw
##               (a run's history records it)
##   warrior id  only who they are: read from the warrior's starting kit,
##               as before their first fight
static func style_of(foe) -> String:
	if foe is Dictionary:
		return str(foe.get("style", "")) if foe.get("style") != null else ""
	if foe == null or foe == "":
		return ""
	var kit := Builds.kit_to_loadout(GameData.warrior(foe)["startingKit"])
	return "ranged" if kit.get("ranged") != null else "melee"


## What a run shows its rivals: the style of the build it last fought
## with, else just its warrior.
static func shown_by(run: Dictionary) -> Variant:
	var history: Array = run["history"]
	for i in range(history.size() - 1, -1, -1):
		if history[i].get("style") != null:
			return {"style": history[i]["style"]}
	return run["warriorId"]


## A bot's value for getting a previewed item (see _value_of). Gear is valued
## by what it adds in a fight (GearValue), not by its price.
static func _worth(run: Dictionary, p: Dictionary, rng: Rng, personality := "greedy", now = null) -> float:
	var item: Dictionary = p["item"]
	match p["action"]:
		"learn":
			return 2 + rng.next()
		"take":
			return _relic_worth(run, item, personality) + rng.next()
		"equip":
			# Shields are dead weight if every weapon is two-handed.
			if item["kind"] == "shield" and not _shield_hand(run, item):
				return 0.5 * rng.next()
			return 3 + minf(1.0, maxf(0.0, _slot_bias(run, item["slot"]) * GearValue.gear_gain(run, item["slot"], {"id": item["id"], "q": 1}, now))) + rng.next()
		"upgrade":
			return _gain_worth(_slot_bias(run, item["slot"]) * GearValue.gear_gain(run, item["slot"], {"id": item["id"], "q": int(p["toQ"])}, now), rng, 0.6)
		"replace":
			if _bad_swap(run, item):
				return 0.3 * rng.next()
			var gain := GearValue.gear_gain(run, item["slot"], {"id": item["id"], "q": 1}, now)
			var share := float(GameData.bot_rules().get("pathShare", 0.0))
			if share != 0:
				var maxed := maxed_out(run)
				var early := float(GameData.bot_rules().get("pathEarly", 0.0))
				if maxed or early != 0:
					gain = maxf(gain, share * _path_gain(run, item, p, now, 1.0 if maxed else early))
			return _gain_worth(_slot_bias(run, item["slot"]) * gain, rng, 0.5)
	return 0.0


## A bot looks a step further (JS pathGain): what `item` would add once it's
## ★★★, less the drill that the gold for three copies (less the refund for
## what it replaces) would otherwise buy. dear: for a bot still buying gear,
## the drill counts this many times over, uncapped (BOT_RULES.pathEarly).
static func _path_gain(run: Dictionary, item: Dictionary, p: Dictionary, now, dear := 1.0) -> float:
	if now == null:
		now = GearValue.strength(run["loadout"], run["warriorId"])
	var top := int(GameData.const_value("MAX_QUALITY"))
	var g3 := GearValue.gear_gain(run, item["slot"], {"id": item["id"], "q": top}, now)
	var drill: Dictionary = GameData.const_value("DRILL")
	var gold := float(top * int(item["cost"]) - int(p["refund"])) / float(drill["cost"])
	var levels := minf(float(int(drill["maxLevel"]) - int(run["drill"])), gold) if dear == 1 else dear * gold
	if levels <= 0:
		return g3
	var drilled := GearValue.strength(run["loadout"], run["warriorId"], drill["mods"])
	return g3 - levels * ((drilled[0] * now[1]) / (now[0] * drilled[1]) - 1)


## Worth of a change that makes the build `gain` stronger: none if it doesn't.
static func _gain_worth(gain: float, rng: Rng, noise: float) -> float:
	return 1 + float(GameData.bot_rules()["valueScale"]) * gain + rng.next() * noise if gain > 0 else 0.3 * rng.next()


## Whether the loadout, with `item` in its slot, has a one-handed melee
## weapon to hold a shield with. A dagger will do: fighters guard with one
## in hand to free the shield (ai.gd _guard_ready).
static func _shield_hand(run: Dictionary, item: Dictionary) -> bool:
	var loadout: Dictionary = run["loadout"]
	for slot in loadout:
		var it = item if slot == item["slot"] else null
		if it == null:
			var e = loadout[slot]
			if e == null:
				continue
			it = GameData.item(e["id"])
		if it.get("hands") == 1 and it["slot"] != "ranged":
			return true
	return false


## Synergy breakpoints the build reaches, summed over its synergies.
static func _synergy_tiers(run: Dictionary, loadout: Dictionary) -> int:
	var build := Run.to_build(run)
	build["loadout"] = loadout
	var n := 0
	for st in Fighter.build_synergies(build):
		n += int(st["tier"])
	return n


## Whether swapping `item` in would cost the build more than its price says:
## it leaves a held shield with no one-handed weapon to pair with, or it
## steps down a synergy the build has.
static func _bad_swap(run: Dictionary, item: Dictionary) -> bool:
	if run["loadout"].get("shield") != null and not _shield_hand(run, item):
		return true
	var swapped: Dictionary = run["loadout"].duplicate()
	swapped[item["slot"]] = {"id": item["id"], "q": 1}
	return _synergy_tiers(run, swapped) < _synergy_tiers(run, run["loadout"])


## Should the bot take the round's event offer? Greedy and smart bots take
## the good deals; random ones flip a coin.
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
	return not _bad_swap(run, p["item"]) and GearValue.gear_gain(run, p["item"]["slot"], {"id": p["item"]["id"], "q": 1}) > 0


## Greedy bots shop one round at a time, so a relic that pays over many
## fights (econ) is worth little to them, and missiles only to a build with
## a missile weapon. Smart bots bank, so a war chest pays them while they
## do, and they reroll, so a quartermaster does too. Bots never earn
## plunder: their fights aren't played out.
static func _relic_worth(run: Dictionary, item: Dictionary, personality: String) -> float:
	if item.has("econ") and personality == "smart":
		var econ: Dictionary = item["econ"]
		if econ.get("interestMax", 0):
			return 2.6 if bank_target(run) > 0 else 1.2
		if econ.get("freeRerolls", 0):
			return 1.6
		return 0.3
	if item.has("econ"):
		return 1.2
	if item.get("mods", {}).has("ammo") and run["loadout"].get("ranged") == null:
		return 0.5
	return 2.5


## Takes the best of each pending discovery (a masterwork's free offers).
## Greedy and smart bots score the options like shop items; random ones
## pick any.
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
		# Spoils of war cost gold and replace what they land on: only an affordable gain.
		var d: Dictionary = run["discoveries"][0]
		if d.get("reason") == "spoils":
			ok = ok.filter(func(e): return Run.discovery_cost(d, e[0]) <= int(run["gold"]) and (e[1]["action"] != "replace"
				or (not _bad_swap(run, e[1]["item"]) and GearValue.gear_gain(run, e[1]["item"]["slot"], {"id": e[1]["item"]["id"], "q": 1}) > 0)))
		if ok.is_empty():
			Run.skip_discovery(run)
			continue
		var best: int = ok[0][0]
		if personality == "random":
			best = rng.pick(ok)[0]
		else:
			var best_v := -1.0
			for e in ok:
				var v := _worth(run, e[1], rng, personality)
				if v > best_v:
					best = e[0]
					best_v = v
		if not Run.pick_discovery(run, best)["ok"]:
			Run.skip_discovery(run)


## Bots buy the next market tier at BOT_RULES.marketMark: the old unlock
## pace for tiers 2 and 3 (rounds 3 and 5).
static func _wants_market(run: Dictionary, rng: Rng, personality: String) -> bool:
	var price = Run.market_price(run)
	if price == null or price > run["gold"]:
		return false
	if personality == "random":
		return rng.chance(0.3)
	return price <= int(GameData.bot_rules()["marketMark"][str(int(run["market"]) + 1)])


static func _shop_round(run: Dictionary, rng: Rng, personality: String) -> void:
	if _wants_market(run, rng, personality):
		Run.upgrade_market(run)
	if _wants_event(run, rng, personality):
		Run.take_event(run)
	_resolve_discoveries(run, rng, personality)
	var smart := personality == "smart"
	var rerolls_left: int = int(_style_rules(run).get("rerolls", GameData.bot_rules()["rerolls"])) if smart else 2
	for _guard in 30:
		var best := -1
		var best_v := 1.0
		var now = null if personality == "random" else GearValue.strength(run["loadout"], run["warriorId"])
		for i in run["shop"].size():
			var v := _value_of(run, i, rng, personality, now)
			if v <= 1:
				continue
			# What it really costs: a swap refunds what it replaces.
			var p: Dictionary = Run.preview_buy(run, i)
			var cost := int(p["cost"]) - int(p.get("refund", 0))
			if not _can_spend(run, personality, cost, v):
				continue
			# Smart bots buy the most value for their gold, not the most value.
			var score := 1 + (v - 1) / maxf(1.0, cost) if smart else v
			if score > best_v:
				best = i
				best_v = score
		if best >= 0:
			Run.buy(run, best)
			_resolve_discoveries(run, rng, personality)
			continue
		# Nothing worth buying: a new market tier restocks the shop.
		var price = Run.market_price(run)
		if personality != "random" and price != null and price <= run["gold"] and _can_spend(run, personality, int(price), 0.0):
			Run.upgrade_market(run)
			continue
		# Rerolls, keeping 3g to buy with: smart bots pay from above their
		# bank, and a free one (quartermaster) doesn't count.
		var rcost := Run.reroll_cost(run)
		if (smart and rcost == 0) or (rerolls_left > 0 and int(run["gold"]) - rcost >= (bank_target(run) if smart else 0) + 3):
			Run.reroll(run)
			if rcost > 0 or not smart:
				rerolls_left -= 1
			continue
		break
	# Nothing left to buy: spare gold goes into drill. Smart bots keep their bank.
	if maxed_out(run):
		var dcost := int(GameData.const_value("DRILL")["cost"])
		while int(run["gold"]) - dcost >= (bank_target(run) if smart else 0) and Run.drill(run)["ok"]:
			pass


## Nothing left to buy: the top market, every training slot full and every
## item held ★★★. Warriors with thin pools get here by about round 10.
static func maxed_out(run: Dictionary) -> bool:
	if int(run["market"]) < int(Run.RULES["maxMarket"]) or run["perks"].size() < int(Run.RULES["maxPerks"]):
		return false
	var top := int(GameData.const_value("MAX_QUALITY"))
	for e in run["loadout"].values():
		if e != null and int(e["q"]) < top:
			return false
	return true


## A battle order for the coming fight (JS issueOrder). Its own rng, so
## orders leave the rest of a draft's draws alone.
##   greedy, random  BOT_RULES.orderChance of the time, any affordable order
##           their build suits (the order's bot.mine)
##   smart   the order that suits the matchup best: one whose `bot` rule
##           names both sides beats one naming one, beats a general one. A
##           general order only comes from gold above its bank. foe: the
##           opponent's style (style_of), or "" if unknown.
static func _issue_order(run: Dictionary, rng: Rng, personality: String, foe: String) -> void:
	var mine := "ranged" if run["loadout"].get("ranged") != null else "melee"
	var usable: Array = []
	for id in GameData.order_ids():
		var o: Dictionary = GameData.order(id)
		var b = o.get("bot")
		if b is Dictionary and int(o["cost"]) <= int(run["gold"]) and (b["mine"] == "any" or b["mine"] == mine):
			usable.append(id)
	if personality != "smart":
		if not rng.chance(float(GameData.bot_rules()["orderChance"])):
			return
		if not usable.is_empty():
			Run.set_order(run, rng.pick(usable))
		return
	var best: Array = []
	var best_fit := -1
	for id in usable:
		var b: Dictionary = GameData.order(id)["bot"]
		if b["foe"] != "any" and b["foe"] != foe:
			continue
		var fit := int(b["mine"] != "any") + int(b["foe"] != "any")
		if fit > best_fit:
			best = [id]
			best_fit = fit
		elif fit == best_fit:
			best.append(id)
	if best.is_empty():
		return
	var pick: String = rng.pick(best)
	if best_fit == 0 and int(run["gold"]) - int(GameData.order(pick)["cost"]) < bank_target(run):
		return
	Run.set_order(run, pick)


## Draft a build by shopping for `rounds` rounds.
## personality: "smart" | "greedy" | "random". foe: the warrior it fights in
## the last round, or null. Smart bots issue a battle order only for that
## fight, the one played out, and pick it for the matchup (style_of); see
## draftBot in bot.js. Returns {warriorId, personality, build}.
static func draft_bot(warrior_id: String, rounds: int, seed_value, personality := "greedy", foe = null, mutator = null, style = null, kit = null, gifts = null) -> Dictionary:
	return {"warriorId": warrior_id, "personality": personality,
		"build": Run.to_build(draft_run(warrior_id, rounds, seed_value, personality, foe, mutator, style, kit, gifts))}


## The run behind draft_bot, as it stands after its last round's shopping.
## mutator: the rules of the run it's met in. style: a rival's style
## (src/data/rivals.js), or null for BOT_RULES as they are.
## gifts: a Duo partner's gifts by the round they were sent, each arriving
## at the next round's shop, equipped (JS draftRun).
static func draft_run(warrior_id: String, rounds: int, seed_value, personality := "greedy", foe = null, mutator = null, style = null, kit = null, gifts = null) -> Dictionary:
	var seed_s := Rng.seed_string(seed_value)
	var rng := Rng.new("%s:brain" % seed_s)
	var run := Run.create_run(warrior_id, "%s:bot" % seed_s, null, 0, mutator, kit)
	run["tactics"] = random_tactics(rng)
	if style != null:
		run["botStyle"] = style
		run["tactics"].merge(GameData.rival_styles()[style].get("tactics", {}), true)
	var rules := GameData.champion_rules()
	for r in range(1, rounds + 1):
		if r > 1:
			# Rival bots meet the loot champions too, and sometimes win a relic.
			if rules["lootRounds"].any(func(x): return int(x) == r - 1) and rng.chance(rules["botWinChance"]):
				Run.champion_reward(run, null)
			Run.next_round(run)
			var g = gifts.get(str(r - 1)) if gifts is Dictionary else null
			if g != null:
				Run.receive_gift(run, g, null, true)
		_shop_round(run, rng, personality)
		if personality != "smart":
			_issue_order(run, Rng.new("%s:order:%d" % [seed_s, r]), personality, "")
	if personality == "smart":
		order_for(run, seed_s, foe)
	return run


## A smart bot's battle order for the fight a draft_run ends on, read from
## foe (style_of). It replaces any order the bot held, so a sim can draft
## both sides first and then order each for the other's build.
static func order_for(run: Dictionary, seed_value, foe) -> void:
	Run.set_order(run, null)
	_issue_order(run, Rng.new("%s:order:%d" % [Rng.seed_string(seed_value), int(run["round"])]), "smart", style_of(foe))


## A champion met in `round`: a greedy draft lootLead or finalLead rounds
## ahead, carrying the champion's relic instead of whatever the draft held;
## the final champion also carries war prizes, fight relics drawn from the
## seed, up to the champion's finalRelics (or the rule's).
static func champion_opponent(seed_value, round: int, champ: Dictionary, heroic = 0, mutator = null) -> Dictionary:
	var rules := GameData.champion_rules()
	var h := Run.heroic_rules(heroic)
	var c: Dictionary = GameData.champions()[champ["id"]]
	var final: bool = champ["kind"] == "final"
	var key := "%s:champion:%s" % [Rng.seed_string(seed_value), champ["id"]]
	var lead := int(rules["finalLead"] if final else rules["lootLead"]) + int(h["championLead"])
	var build: Dictionary = draft_bot(c["warriorId"], round + lead, key, "greedy", null, mutator)["build"]
	var relics: Array = c["relics"].duplicate()
	if final:
		var rng := Rng.new("%s:prize" % key)
		var prizes: Array = GameData.relic_ids().filter(func(id): return not GameData.item(id).has("econ") and not relics.has(id))
		while relics.size() < int(c.get("finalRelics", rules["finalRelics"])) + int(h["finalRelics"]) and not prizes.is_empty():
			var id = rng.pick(prizes)
			relics.append(id)
			prizes = prizes.filter(func(x): return x != id)
	build["relics"] = relics
	var who := champ.duplicate()
	who["name"] = c["name"]
	return {"warriorId": c["warriorId"], "personality": "champion", "champion": who, "build": build}


## The opponent a run faces in a given round, deterministic per (seed,
## round): a smart bot (BOT_RULES.smartShare) or a random one. foe: what
## it knows of the run (shown_by), for the smart bot's battle order.
static func opponent_for(seed_value, round: int, foe = null, heroic = 0, mutator = null) -> Dictionary:
	var h := Run.heroic_rules(heroic)
	var key := "%s:opp:%d" % [Rng.seed_string(seed_value), round]
	var rng := Rng.new(key)
	var era = Run.era_warriors(mutator)
	var warrior_id: String = rng.pick(GameData.warrior_ids() if era == null else era)
	var personality := "smart" if rng.chance(float(GameData.bot_rules()["smartShare"])) or int(h["smartRivals"]) else "random"
	return draft_bot(warrior_id, round + int(h["rivalLead"]), key, personality, foe, mutator)


## A lobby rival's build in a given round. The same bot shops round after
## round (one seed per rival), so a rival met again has grown. It shops by
## its style (src/data/rivals.js); a rival from before styles (an old save)
## is smart or random as it was. A nemesis shops NEMESIS_RULES.lead ahead.
static func rival_opponent(seed_value, rival: Dictionary, round: int, foe = null, heroic = 0, mutator = null) -> Dictionary:
	var h := Run.heroic_rules(heroic)
	var key := "%s:rival:%s" % [Rng.seed_string(seed_value), rival["seat"]]
	var style = rival.get("style")
	if not GameData.rival_styles().has(style):
		style = null
	if style == "wildcard" and int(h["smartRivals"]):
		style = "steady"
	var personality: String
	if style != null:
		personality = GameData.rival_styles()[style]["personality"]
	else:
		personality = "smart" if Rng.new(key).chance(float(GameData.bot_rules()["smartShare"])) or int(h["smartRivals"]) else "random"
	var lead := int(h["rivalLead"]) + (int(GameData.nemesis_rules()["lead"]) if rival.get("nemesis", false) else 0)
	var out := {"seat": rival["seat"]}
	if style != null:
		out["style"] = style
	out.merge(draft_bot(rival["warriorId"], round + lead, key, personality, foe, mutator, style))
	return out


## The opponent for a run's current round: a champion, its lobby rival, or
## a random bot for runs without a lobby.
static func opponent_for_run(run: Dictionary) -> Dictionary:
	var champ = Run.champion_round(run)
	if champ != null:
		return champion_opponent(run["seed"], int(run["round"]), champ, run.get("heroic", 0), run.get("mutator"))
	var ghosts = run.get("ghosts")
	# A nemesis comes in person: no ghost takes their place.
	var rival = Lobby.rival_for(run["lobby"], int(run["round"])) if run.has("lobby") else null
	var ghost = null
	if not (rival is Dictionary and rival.get("nemesis", false)):
		ghost = ghost_opponent(ghosts.get(str(int(run["round"]))) if ghosts is Dictionary else null)
	if ghost != null:
		if rival is Dictionary:
			ghost["seat"] = rival["seat"]
		return ghost
	if not run.has("lobby"):
		return opponent_for(run["seed"], int(run["round"]), shown_by(run), run.get("heroic", 0), run.get("mutator"))
	return rival_opponent(run["seed"], Lobby.rival_for(run["lobby"], int(run["round"])), int(run["round"]), shown_by(run), run.get("heroic", 0), run.get("mutator"))


## A ghost (bot.js ghostOpponent): the build another player took into their
## fight in the same round, served by the online server and kept in the
## run's "ghosts" by round ({id, name, code}). Null if there's none or its
## code doesn't decode, and the rival bot fights instead.
static func ghost_opponent(ghost) -> Variant:
	if not (ghost is Dictionary) or str(ghost.get("code", "")) == "":
		return null
	var d := Replay.decode_build(ghost["code"])
	if not d["ok"]:
		return null
	var name = ghost.get("name")
	if name == null:
		name = d["entry"]["name"]
	var out := {"warriorId": d["entry"]["build"]["warriorId"], "personality": "ghost",
		"ghost": {"id": ghost.get("id"), "name": name}, "build": d["entry"]["build"]}
	# A live opponent (a lobby): the run fights as side b.
	if ghost.get("side") == "b":
		out["side"] = "b"
	return out


## A round's fight from the run's side (bot.js fightOpponent): mirrored when
## the run fights as side b. opts.names are from the run's side.
static func fight_opponent(build: Dictionary, opponent: Dictionary, seed_value, opts := {}) -> Dictionary:
	if opponent.get("side") != "b":
		return Combat.simulate_fight(build, opponent["build"], seed_value, opts)
	var o := opts.duplicate()
	if opts.has("names"):
		o["names"] = {"a": opts["names"]["b"], "b": opts["names"]["a"]}
	return mirror(Combat.simulate_fight(opponent["build"], build, seed_value, o))


static func mirror(result: Dictionary) -> Dictionary:
	return Combat.mirror_result(result)
