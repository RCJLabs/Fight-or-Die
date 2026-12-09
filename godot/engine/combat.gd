class_name Combat
extends RefCounted
## Port of src/engine/combat.js: the deterministic fight resolver.
## (builds, seed) fully determines a fight. Each tick:
##   1. Both fighters choose an action on the same state (AI.decide).
##   2. Attacks resolve at the current range, faster weapon first.
##   3. Movement resolves. Opposite moves become a footwork contest.
##   4. Bleeding, stamina regeneration, exhaustion.
## RNG draw order: GODOT_PORT.md 6.2. Gates: tests/golden/fights.json, then
## tests/golden/fight-summaries.json.
##
## Events are Dictionaries with the same keys as in JS.

const DEFAULT_MAX_TICKS := 60
## At time-out, closer than this on condition = draw.
const DECISION_MARGIN := 6


static func _default_names(fa: Fighter, fb: Fighter) -> Dictionary:
	if fa.name != fb.name:
		return {"a": fa.name, "b": fb.name}
	return {"a": "%s A" % fa.name, "b": "%s B" % fb.name}


static func _condition(c: Combatant) -> float:
	return c.blood - 8 * (c.wounds["head"] + c.wounds["torso"] + c.wounds["arms"] + c.wounds["legs"])


## A first strike: from training (mods.firstStrike) or the weapon's own `firstBlow`.
static func _first_strike_ready(c: Combatant, w: Dictionary, band: int) -> bool:
	return (float(c.f.mods["firstStrike"]) > 0 or w.get("firstBlow", false)) and not c.first_strike_used 		and band == Formulas.CLOSE and w["slot"] == "main"


## JS simulateFight(buildA, buildB, seed, opts) -> fightResult.
static func simulate_fight(build_a: Dictionary, build_b: Dictionary, seed_value, opts := {}) -> Dictionary:
	var fight := create_fight(build_a, build_b, seed_value, opts)
	while not fight.over:
		step_fight(fight)
	return fight_result(fight)


## JS createFight(buildA, buildB, seed, opts). opts: {maxTicks?, startBand?, names?}.
static func create_fight(build_a: Dictionary, build_b: Dictionary, seed_value, opts := {}) -> Fight:
	# Battle orders (GameData.orders()): either side's field replaces a drawn
	# battlefield, and either side's band opens the fight (the closer, if both).
	var oa = GameData.order(build_a["order"]) if build_a.get("order") != null else null
	var ob = GameData.order(build_b["order"]) if build_b.get("order") != null else null
	var field = null
	for o in [oa, ob]:
		if field == null and o != null and o.get("field") != null:
			field = o["field"]
	var arena = opts.get("arena")
	if arena != null and field != null:
		arena = field
	var bands: Array = []
	for o in [oa, ob]:
		if o != null and o.get("band") != null:
			bands.append(int(o["band"]))
	var fa := Fighter.derive(build_a, arena, ob.get("foe") if ob != null else null)
	var fb := Fighter.derive(build_b, arena, oa.get("foe") if oa != null else null)
	var fight := Fight.new()
	fight.arena = arena
	# A duel custom (src/data/customs.js): one this version knows, or none.
	var custom = opts.get("custom")
	fight.custom = custom if custom is String and GameData.customs().has(custom) else null
	var rules: Dictionary = GameData.customs()[fight.custom] if fight.custom != null else {}
	fight.seed = Rng.seed_string(seed_value)
	fight.rng = Rng.new(seed_value)
	var max_ticks = opts.get("maxTicks")
	fight.max_ticks = DEFAULT_MAX_TICKS if max_ticks == null else int(max_ticks)
	fight.builds = {"a": build_a, "b": build_b}
	fight.cries = {"a": _cry_of(build_a), "b": _cry_of(build_b)}
	var names = opts.get("names")
	fight.names = _default_names(fa, fb) if names == null else names
	fight.a = Combatant.create(fa, "a")
	fight.b = Combatant.create(fb, "b")
	_carry_wounds(fight.a, build_a.get("wounds"), build_a.get("blood"))
	_carry_wounds(fight.b, build_b.get("wounds"), build_b.get("blood"))
	for pair in [["a", oa], ["b", ob]]:
		if pair[1] != null:
			fight.events.append({"t": 0, "type": "order", "who": pair[0], "order": pair[1]["id"]})
	var start_band = opts.get("startBand")
	if start_band == null and not bands.is_empty():
		start_band = bands.max()
	if start_band == null and arena != null:
		start_band = GameData.arenas()[arena].get("startBand")
	fight.band = 0 if start_band == null else int(start_band)
	# Horses (src/data/mounts.js), learned as training (an item's `mount`):
	# a rider opens mounted, with room to charge and a weapon to charge with.
	# Not in a duel custom: those are fought on foot.
	for pair in [[fight.a, build_a], [fight.b, build_b]]:
		var c: Combatant = pair[0]
		var horse_id = _mount_of(pair[1])
		var horse = GameData.mounts().get(horse_id) if horse_id != null and fight.custom == null else null
		if horse != null:
			for w in c.f.weapons:
				if Formulas.can_charge(w, fight.band):
					c.mount = horse
					c.mounted_ticks = 0
					break
	for c: Combatant in [fight.a, fight.b]:
		if c.mount != null:
			fight.events.append({"t": 0, "type": "mounted", "who": c.side, "horse": c.mount["id"]})
	for c: Combatant in [fight.a, fight.b]:
		# No giving ground (the holmgang): the farthest range they can stand
		# at, the closest the fight has come to short of the clinch (the AI
		# reads it too).
		if rules.get("holdGround", false):
			c.min_band = mini(fight.band, Formulas.CLOSE)
		# Shields used up in turn (the holmgang): how many are left, and the
		# blows the one in use has stopped.
		if rules.get("shields") and c.f.shield != null:
			c.shields = int(rules["shields"])
			c.shield_wear = 0.0
		# The crowd (the munus): its favor, and whether it's with them (at
		# missio or more) as last told.
		if rules.get("crowd") != null:
			c.favor = 0
			c.crowd_with = false
	return fight


## JS switchHolds: has a switch's condition (TACTIC_SWITCHES) come about?
static func _switch_holds(cond: Dictionary, me: Combatant, opp: Combatant) -> bool:
	match cond["id"]:
		"hurt":
			return me.blood < float(cond["blood"])
		"ahead":
			return me.blood - opp.blood >= float(cond["margin"])
		"their-ammo":
			return Formulas.shots_left(opp) == 0
		"tired":
			return Formulas.is_exhausted(me)
	return false


## JS trySwitch: fires the build's tactics switch, once, when its condition
## first holds.
static func _try_switch(me: Combatant, opp: Combatant, t: int, events: Array) -> void:
	var sw = me.f.tactics.get("switch")
	if not (sw is Dictionary) or me.switched:
		return
	var cond = null
	for c in GameData.tactic_switches():
		if c["id"] == sw["when"]:
			cond = c
	if cond == null or not _switch_holds(cond, me, opp):
		return
	me.switched = true
	var then: Dictionary = sw.get("then", {})
	for k in ["range", "target", "tempo"]:
		if then.has(k):
			me.tactics[k] = then[k]
	# During a battle cry the cry's tactics hold; the switch's come after.
	if me.cry != null:
		for k in ["range", "tempo"]:
			if then.has(k):
				me.cry["before"][k] = then[k]
		var ct: Dictionary = GameData.battle_cries()[me.cry["kind"]]["tactics"]
		for k in ct:
			me.tactics[k] = ct[k]
	events.append({"t": t, "type": "switch", "who": me.side, "when": sw["when"], "tactics": me.tactics.duplicate()})


## JS cryOf: a build's battle cry ({t, kind}), if it's a real one.
static func _cry_of(build: Dictionary) -> Variant:
	var c = build.get("cry")
	if not (c is Dictionary) or not GameData.battle_cries().has(c.get("kind")):
		return null
	var t = c.get("t")
	if not ((t is int) or (t is float and t == floorf(t))) or int(t) < 1:
		return null
	return {"t": int(t), "kind": c["kind"]}


## JS startCry: a battle cry called on this tick: its tactics, and stamina back.
static func _start_cry(fight: Fight, c: Combatant, t: int, events: Array) -> void:
	var cry = fight.cries[c.side]
	if cry == null or int(cry["t"]) != t or c.dead:
		return
	var k: Dictionary = GameData.battle_cries()[cry["kind"]]
	c.cry = {"kind": cry["kind"], "left": int(k["ticks"]), "before": {"range": c.tactics["range"], "tempo": c.tactics["tempo"]}}
	for key in k["tactics"]:
		c.tactics[key] = k["tactics"][key]
	c.stamina = minf(c.f.stamina_max, c.stamina + float(k["stamina"]))
	events.append({"t": t, "type": "cry", "who": c.side, "kind": cry["kind"]})


## JS endCry: a tick of the cry gone; at its end, the tactics from before it.
static func _end_cry(c: Combatant) -> void:
	if c.cry == null:
		return
	c.cry["left"] = int(c.cry["left"]) - 1
	if int(c.cry["left"]) > 0:
		return
	for key in c.cry["before"]:
		c.tactics[key] = c.cry["before"][key]
	c.cry = null


## JS carryWounds: wounds a build carries into the fight (a lingering wound
## from the run), as levels by location. The damage taken there starts at
## that level's threshold. Blood starts full, and like any wound it bleeds
## once the fighting starts.
## Wounds a build carries in (by location), and blood short of full (a
## Last stand's: JS carryWounds).
static func _carry_wounds(c: Combatant, wounds, blood = null) -> void:
	if blood != null:
		c.blood = clampi(roundi(float(blood)), 1, 100)
	if not (wounds is Dictionary):
		return
	for loc in c.wounds:
		var level := mini(3, int(wounds.get(loc, 0)))
		if level > 0:
			c.hurt[loc] = Formulas.WOUND_THRESHOLDS[loc][level - 1]
			c.wounds[loc] = level


## The horse a build rides: its `mount`, else one learned as training.
static func _mount_of(build: Dictionary) -> Variant:
	if build.get("mount") != null:
		return build["mount"]
	for p in build.get("perks", []):
		var item = GameData.items().get(p)
		if item != null and item.get("mount") != null:
			return item["mount"]
	return null


## JS cloneFight(fight, seed): a copy that continues with its own rng, for
## rollouts. Fighters and items are shared; everything that changes is copied.
## Events start empty.
static func clone_fight(fight: Fight, seed_value) -> Fight:
	var copy := Fight.new()
	copy.seed = fight.seed
	copy.rng = Rng.new(seed_value)
	copy.max_ticks = fight.max_ticks
	copy.builds = fight.builds
	copy.cries = {"a": null, "b": null}
	copy.names = fight.names
	copy.arena = fight.arena
	copy.custom = fight.custom
	copy.a = fight.a.clone()
	copy.b = fight.b.clone()
	copy.band = fight.band
	copy.t = fight.t
	copy.ticks_at = fight.ticks_at.duplicate()
	copy.events = []
	copy.over = fight.over
	return copy


## JS stepFight(fight, force). `force` replaces the AI's choice for a side,
## e.g. {"a": {"type": "guard"}} (used by the decision oracle in tools/).
static func step_fight(fight: Fight, force := {}) -> Fight:
	if fight.over:
		return fight
	var rng := fight.rng
	var a := fight.a
	var b := fight.b
	var events := fight.events
	var custom: Dictionary = GameData.customs()[fight.custom] if fight.custom != null else {}
	fight.t += 1
	var t := fight.t

	# 0. A battle cry called on this tick; tactics switches whose condition has come about.
	_start_cry(fight, a, t, events)
	_start_cry(fight, b, t, events)
	_try_switch(a, b, t, events)
	_try_switch(b, a, t, events)

	# 1. Choose actions simultaneously: both decide on the same state, then commit.
	var choices: Array = []
	# Both decisions read the same state, so they can share work (AI.decide).
	var tick_cache := {}
	for pair in [[a, b], [b, a]]:
		var me: Combatant = pair[0]
		var opp: Combatant = pair[1]
		if me.stun_next:
			choices.append({"type": "stagger", "ready": me.ready})
			continue
		var forced = force.get(me.side)
		if forced != null:
			var act: Dictionary = forced.duplicate()
			var r = forced.get("weapon")
			if r == null:
				r = forced.get("ready")
			if r == null:
				r = me.ready
			act["ready"] = r
			choices.append(act)
			continue
		if me.mount != null:
			choices.append(AI.decide_mounted(me, opp, fight.band, rng, tick_cache))
		elif me.decide_fn != null:
			choices.append(me.decide_fn.call(me, opp, fight.band, rng))
		else:
			choices.append(AI.decide(me, opp, fight.band, rng, tick_cache))
	var sides: Array[Combatant] = [a, b]
	for i in 2:
		var me := sides[i]
		me.action = choices[i]
		me.ready = choices[i]["ready"]
		var type: String = me.action["type"]
		if me.action.get("couldAttack", false) and type != "advance" and type != "retreat":
			me.habits["chances"] += 1
			if type == "attack":
				me.habits["attacks"] += 1
		if type == "stagger":
			me.stun_next = false
			events.append({"t": t, "type": "stagger", "who": me.side})
		_pay_cost(me)
		# The crowd (the munus) jeers a step back and a turn behind the guard.
		if me.favor >= 0:
			if type == "retreat":
				_cheer(me, -int(custom["crowd"]["back"]), custom)
			elif type == "guard":
				_cheer(me, -int(custom["crowd"]["guard"]), custom)

	# 2. Attacks at the current range. Initiative: weapon speed, fit for this
	# range, luck. One draw per attacker, a before b, before ordering.
	var band := fight.band
	for c in sides:
		c.struck = false
		c.slip_past = null
	var attackers: Array = []
	var inits: Array = []
	for c in sides:
		if c.action["type"] == "attack":
			var w: Dictionary = c.action["weapon"]
			var init: float = float(w["speed"]) + 3 * Formulas.weapon_eff(w, band) + rng.range_f(0, 4) \
				+ (4.0 if _first_strike_ready(c, w, band) else 0.0)
			attackers.append(c)
			inits.append(init)
	# Stable descending sort: on a tie, a goes first.
	if attackers.size() == 2 and inits[1] > inits[0]:
		attackers.reverse()
	for c in attackers:
		if c.dead:
			continue
		var opp := b if c == a else a
		_resolve_attack(c, opp, c.action["weapon"], band, rng, t, events, custom)
	for c in sides:
		if not c.dead and c.action["type"] == "reload":
			_do_reload(c, t, events)
	if a.dead or b.dead:
		events.append(_snapshot_tick(t, band, a, b))
		fight.over = true
		return fight

	# 3. Movement: a charge (src/data/mounts.js) covers the ground whatever the foe does.
	var chargers: Array = []
	for c in sides:
		if c.mount != null and c.action["type"] == "charge":
			chargers.append(c)
	for c in sides:
		if c.mount != null and c.action.get("dismount", false):
			events.append({"t": t, "type": "dismount", "who": c.side, "horse": c.mount["id"]})
			c.mount = null
	if chargers.is_empty():
		fight.band = _resolve_movement(a, b, band, rng, t, events)
	else:
		fight.band = _resolve_charges(fight, chargers, band, rng, t, events, custom)
	for c in sides:
		if c.mount == null:
			continue
		# Brought too close for a charge, a rider gets down without one.
		var can := false
		for w in c.f.weapons:
			if Formulas.can_charge(w, fight.band):
				can = true
				break
		if can:
			c.mounted_ticks += 1
		else:
			events.append({"t": t, "type": "dismount", "who": c.side, "horse": c.mount["id"]})
			c.mount = null
	if a.dead or b.dead:
		events.append(_snapshot_tick(t, fight.band, a, b))
		fight.over = true
		return fight
	fight.ticks_at[fight.band] += 1
	# No giving ground (the holmgang): the range closed to is the farthest they can stand at now.
	if a.min_band >= 0:
		for c: Combatant in [a, b]:
			c.min_band = maxi(c.min_band, mini(fight.band, Formulas.CLOSE))

	# 4. Bleeding, regen.
	_end_of_tick(a, t, events, custom)
	_end_of_tick(b, t, events, custom)
	_end_cry(a)
	_end_cry(b)
	# The crowd (the munus): who it's with now.
	if a.favor >= 0:
		for c: Combatant in [a, b]:
			_crowd_turns(c, t, events, custom)
	events.append(_snapshot_tick(t, fight.band, a, b))
	a.prev_action = a.action["type"]
	b.prev_action = b.action["type"]
	if a.dead or b.dead or t >= fight.max_ticks:
		fight.over = true
	return fight


## JS fightOutcome(fight): {winner, method}.
static func fight_outcome(fight: Fight) -> Dictionary:
	var a := fight.a
	var b := fight.b
	if a.dead and b.dead:
		return {"winner": null, "method": "mutual"}
	if a.dead or b.dead:
		return {"winner": "b" if a.dead else "a", "method": (a if a.dead else b).death_cause}
	var diff := _condition(a) - _condition(b)
	if absf(diff) < DECISION_MARGIN:
		return {"winner": null, "method": "draw"}
	return {"winner": "a" if diff > 0 else "b", "method": "decision"}


static func _final_snapshot(c: Combatant) -> Dictionary:
	return {
		"blood": maxi(0, roundi(c.blood)),
		"stamina": roundi(c.stamina),
		"wounds": c.wounds.duplicate(),
		"stats": c.stats,
	}


## JS fightResult(fight). Appends the "end" event, as JS does.
## The same fight seen from the other side (combat.js mirrorResult): sides
## a and b swapped in keys, and in the side named by who, winner and side.
static func mirror_result(value, key := "") -> Variant:
	if value is Array:
		var out: Array = []
		for v in value:
			out.append(mirror_result(v))
		return out
	if value is Dictionary:
		var out := {}
		for k in value:
			var to = k
			if k is String and k == "a":
				to = "b"
			elif k is String and k == "b":
				to = "a"
			out[to] = mirror_result(value[k], str(k))
		return out
	if key in ["who", "winner", "side"] and value is String and (value == "a" or value == "b"):
		return "b" if value == "a" else "a"
	return value


static func fight_result(fight: Fight) -> Dictionary:
	var outcome := fight_outcome(fight)
	fight.events.append({"t": fight.t, "type": "end", "winner": outcome["winner"], "method": outcome["method"]})
	var result := {
		"seed": fight.seed,
		"winner": outcome["winner"],
		"method": outcome["method"],
		"ticks": fight.t,
		"names": fight.names,
		"builds": fight.builds,
		"staminaMax": {"a": fight.a.f.stamina_max, "b": fight.b.f.stamina_max},
		"synergies": {"a": fight.a.f.synergies, "b": fight.b.f.synergies},
		"final": {"a": _final_snapshot(fight.a), "b": _final_snapshot(fight.b)},
		"ticksAt": fight.ticks_at,
		"events": fight.events,
	}
	if fight.arena != null:
		result["arena"] = fight.arena
	if fight.custom != null:
		result["custom"] = fight.custom
	return result


static func _snapshot_tick(t: int, band: int, a: Combatant, b: Combatant) -> Dictionary:
	return {"t": t, "type": "tick", "band": band, "a": _tick_side(a), "b": _tick_side(b)}


## Ways out of a fight alive (src/data/customs.js): dead, but not dead.
const OUT_ALIVE := ["yielded", "first blood", "missio"]


static func _tick_side(c: Combatant) -> Dictionary:
	var out: bool = c.dead and c.death_cause in OUT_ALIVE
	var s := {
		"blood": maxi(0, roundi(c.blood)),
		"stamina": roundi(c.stamina),
		"dead": c.dead and not out,
	}
	# Out of the fight alive: the cause.
	if out:
		s["out"] = c.death_cause
	# Shields left, where they wear out (the holmgang).
	if c.shields >= 0:
		s["shields"] = c.shields
	# The crowd's favor (the munus).
	if c.favor >= 0:
		s["favor"] = c.favor
	s["act"] = c.action["type"]
	return s


static func _pay_cost(c: Combatant) -> void:
	var type: String = c.action["type"]
	var cost := 0.0
	if type == "attack":
		cost = Formulas.attack_cost(c, c.action["weapon"])
	elif type == "advance" or type == "retreat":
		cost = Formulas.move_cost(c)
	elif type == "reload":
		cost = Formulas.RELOAD_COST * c.f.weight_mult
	c.stamina = maxf(0, c.stamina - cost)


static func _resolve_attack(att: Combatant, def_c: Combatant, w: Dictionary, band: int, rng: Rng, t: int, events: Array, custom := {}) -> void:
	var s := att.stats
	var wid: String = w["id"]
	if not s["byWeapon"].has(wid):
		s["byWeapon"][wid] = {"attacks": 0, "hits": 0, "damage": 0, "kills": 0}
	var ws: Dictionary = s["byWeapon"][wid]
	s["attacks"] += 1
	ws["attacks"] += 1
	att.ready = w

	var ev := {"t": t, "type": "attack", "who": att.side, "weapon": wid, "band": band}
	if w.get("gripOf") != null:
		ev["grip"] = w["gripOf"]
	events.append(ev)
	# The crowd (the munus) cheers a blow swung up close.
	if att.favor >= 0 and band >= Formulas.CLOSE and not Formulas.is_ranged(w):
		_cheer(att, int(custom["crowd"]["bold"]), custom)

	if Formulas.is_ranged(w):
		att.ammo[wid] -= 1
		var reload = w.get("reload", 0)
		if reload:
			att.loaded[wid] = false
			att.reload_left[wid] = int(reload)
		if att.ammo[wid] <= 0:
			ev["lastShot"] = true
		var misfire = w.get("misfire", 0)
		if misfire and rng.chance(misfire):
			ev["outcome"] = "misfire"
			s["misfires"] += 1
			return

	var first_strike := _first_strike_ready(att, w, band)
	if band == Formulas.CLOSE and w["slot"] == "main":
		att.first_strike_used = true
	var riposte: bool = att.prev_action == "guard"

	var loc: String = rng.weighted(Formulas.location_entries(att.tactics["target"]))
	ev["loc"] = loc
	var acc := Formulas.accuracy(att, w, band, loc) + (0.2 if first_strike else 0.0) + (Formulas.RIPOSTE["accuracy"] if riposte else 0.0) \
		+ (float(GameData.battle_cries()[att.cry["kind"]]["accuracy"]) if att.cry != null else 0.0) \
		+ (float(att.charging["accuracy"]) if att.charging != null else 0.0)
	# A rider (src/data/mounts.js) is a moving target for missiles.
	var moving := 0.0
	if def_c.mount != null and Formulas.is_ranged(w):
		moving = float(def_c.mount.get("moving", GameData.charge()["moving"]))
	var defense := Formulas.passive_defense(def_c) + Formulas.action_defense(def_c, w, band) \
		+ (float(GameData.battle_cries()[def_c.cry["kind"]]["defense"]) if def_c.cry != null else 0.0) \
		+ moving
	var p_hit := Formulas.clamp_js(acc - defense, 0.05, 0.95)
	# A trained first strike lands harder too; a weapon's `firstBlow` only first and surer.
	var first_power: bool = first_strike and float(att.f.mods["firstStrike"]) > 0
	var mult := Formulas.power_mult(att) * Formulas.edge_of(att, w) * (1.3 if first_power else 1.0) \
		* (Formulas.RIPOSTE["power"] if riposte else 1.0) * (float(att.charging["power"]) if att.charging != null else 1.0)
	if att.charging != null:
		ev["charge"] = true

	if not rng.chance(p_hit):
		if band == Formulas.REACH and w["slot"] == "long":
			def_c.slip_past = w["id"]
		# Attribute some misses to the shield (always in play against missiles).
		# Where shields wear out (the holmgang), every miss it's in play for
		# lands on it.
		var wears := def_c.shields >= 0
		var blocked: bool = Formulas.shield_in_play(def_c, band) \
			and (wears or ((def_c.action["type"] == "guard" or Formulas.is_ranged(w)) and rng.chance(0.6)))
		ev["outcome"] = "blocked" if blocked else "miss"
		if blocked:
			def_c.stats["blocks"] += 1
			if w.get("foulsShield", false):
				def_c.shield_fouled = true
				ev["fouled"] = true
			if wears:
				_wear_shield(def_c, w, band, mult, ev, custom)
		return

	var attack: Dictionary = Formulas.best_attack(att, def_c, w, loc, band)["attack"]
	var attack_type: String = attack["type"]
	var armor = def_c.f.armor.get(loc)
	var covered: bool = armor != null and rng.chance(armor["coverage"])
	var gap := false
	if covered and attack_type == "thrust" and rng.chance(Formulas.gap_chance(att, w, band)):
		covered = false
		gap = true
	# A `sunder` blow dents or splits the armor it lands on: it stops less of
	# this blow and of every later one there.
	var sunder := float(w.get("sunder", 0.0))
	var sundered := covered and sunder > 0.0
	var red := Formulas.reduction(w, attack_type, armor) * Formulas.armor_left(def_c, w, loc) if covered else 0.0
	if sundered:
		def_c.wear[loc] = minf(1.0, float(def_c.wear[loc]) + sunder)
		def_c.worn = true
	var dmg := roundi(float(attack["power"]) * Formulas.weapon_eff(w, band) * mult * rng.range_f(0.8, 1.2) * (1 - red))
	# `proof` armor stops the first shot or arrow that would get through it.
	var proof: bool = covered and dmg >= 6 and Formulas.is_ranged(w) and int(def_c.proof_left.get(loc, 0)) > 0
	if proof:
		def_c.proof_left[loc] = int(def_c.proof_left[loc]) - 1
		dmg = 0

	s["hits"] += 1
	ws["hits"] += 1
	s["damage"] += dmg
	ws["damage"] += dmg
	# The crowd (the munus) cheers the blood.
	if att.favor >= 0:
		_cheer(att, dmg * int(custom["crowd"]["blood"]), custom)
	if gap:
		s["gaps"] += 1
	if covered and dmg < 6:
		s["turned"] += 1

	# Brittle edges (obsidian) chip when they hit metal.
	var brittle = w.get("brittle", 0)
	if covered and brittle and armor["material"]["metal"]:
		att.edge[wid] = maxf(Formulas.MIN_EDGE, att.edge[wid] - brittle)
		ev["chipped"] = true

	ev["attackType"] = attack_type
	ev["armor"] = null if armor == null else armor["item"]["id"]
	ev["firstStrike"] = first_strike
	ev["riposte"] = riposte
	ev["dmg"] = dmg
	ev["outcome"] = ("deflected" if dmg < 6 else "through") if covered else ("gap" if gap else "hit")
	if proof:
		ev["proof"] = true
	if sundered:
		ev["sundered"] = true

	if dmg > 0:
		def_c.struck = true
	var res := _apply_damage(def_c, loc, dmg, rng, custom)
	ev.merge(res, true)
	if not def_c.dead and dmg > 0:
		# A `bleed` wound that got through keeps bleeding.
		var bleed := float(w.get("bleed", 0.0))
		if bleed > 0.0 and (not covered or dmg >= 6):
			def_c.bleed_rate += bleed
			ev["bleeding"] = true
		# A `knockdown` blow can knock them down: they lose their next action.
		var knock := float(w.get("knockdown", 0.0))
		if knock > 0.0 and not def_c.stun_next and rng.chance(knock):
			def_c.stun_next = true
			ev["knockedDown"] = true
	# A charge (src/data/mounts.js) that lands can ride them down, armor or not.
	if att.charging != null and not def_c.dead and not def_c.stun_next and rng.chance(float(att.charging["knockdown"])):
		def_c.stun_next = true
		ev["knockedDown"] = true
	# A net (`entangles`) can tangle the target: they lose their next action.
	if float(w.get("entangles", 0.0)) > 0.0 and not def_c.dead and rng.chance(float(w["entangles"])):
		def_c.stun_next = true
		ev["entangled"] = true
	# A blow landed in the clinch can throw them (Formulas.CLINCH): they lose their next action too.
	if band == Formulas.GRAPPLE and not def_c.dead and not def_c.stun_next and rng.chance(Formulas.throw_chance(att)):
		def_c.stun_next = true
		ev["thrown"] = true
	if def_c.dead:
		# Killed, or out of the fight alive by a duel custom (_apply_damage).
		if def_c.death_cause == null:
			def_c.death_cause = "killed"
		if def_c.death_cause == "killed":
			ws["kills"] += 1
		events.append({"t": t, "type": "death", "who": def_c.side, "cause": def_c.death_cause, "by": wid})


## JS wearShield: a blow a shield stopped, where shields wear out (the
## holmgang, src/data/customs.js): it counts the weapon's heaviest blow, as
## hard as it would have landed, and a shield that has stopped enough splits.
## The next is taken up; the last gone, they fight on without
## (Formulas.shield_usable).
static func _wear_shield(def_c: Combatant, w: Dictionary, band: int, mult: float, ev: Dictionary, custom: Dictionary) -> void:
	var heaviest := 0.0
	for a in w["attacks"]:
		heaviest = maxf(heaviest, float(a["power"]))
	def_c.shield_wear += heaviest * Formulas.weapon_eff(w, band) * mult
	if def_c.shield_wear < float(custom["shieldToughness"]) * float(def_c.f.shield["item"]["weight"]):
		return
	def_c.shields -= 1
	def_c.shield_wear = 0.0
	ev["split"] = true
	ev["shieldsLeft"] = def_c.shields


## JS beaten: a duel custom's way out for the badly hurt (src/data/customs.js):
## blood at its line or below, they yield ("yielded"), or appeal to the crowd
## and are spared ("missio") or killed ("iugula"). Null above it, and with no
## line.
static func _beaten(c: Combatant, custom: Dictionary) -> Variant:
	if custom.get("yieldAt") != null and c.blood <= float(custom["yieldAt"]):
		return "yielded"
	if custom.get("appealAt") != null and c.blood <= float(custom["appealAt"]):
		return "missio" if c.favor >= int(custom["missio"]) else "iugula"
	return null


## JS cheer: the crowd's favor (the munus), up or down by n, kept from 0 to
## its max.
static func _cheer(c: Combatant, n: int, custom: Dictionary) -> void:
	c.favor = clampi(c.favor + n, 0, int(custom["crowd"]["max"]))


## JS crowdTurns: a fighter still in it whom the crowd has come round to, or
## turned from (the munus).
static func _crowd_turns(c: Combatant, t: int, events: Array, custom: Dictionary) -> void:
	var now: bool = c.favor >= int(custom["missio"])
	if c.dead or now == c.crowd_with:
		return
	c.crowd_with = now
	events.append({"t": t, "type": "crowd", "who": c.side, "with": now})


static func _apply_damage(def_c: Combatant, loc: String, dmg: int, rng: Rng, custom := {}) -> Dictionary:
	var sev := Formulas.severity(dmg)
	def_c.blood -= dmg
	def_c.hurt[loc] += dmg
	var before: int = def_c.wounds[loc]
	def_c.wounds[loc] = Formulas.wound_level(loc, def_c.hurt[loc])
	var stunned := false
	# A `steady` helmet keeps a heavy head blow from stunning.
	var head = def_c.f.armor.get("head")
	var steadied: bool = loc == "head" and dmg >= 12 and head != null and head["item"].get("steady", false)
	if loc == "head" and dmg >= 12 and not steadied and rng.chance(0.6):
		def_c.stun_next = true
		stunned = true
	var lethal: bool = (loc == "head" or loc == "torso") and def_c.wounds[loc] >= 3
	if lethal or def_c.blood <= 0:
		def_c.dead = true
	elif not custom.is_empty():
		# A duel custom puts them out alive: a new wound bad enough for first
		# blood, or blood low enough to yield. Or to appeal (the munus): out,
		# alive or not as the crowd decides.
		var cause = null
		var bad := int(custom.get("wound", 0))
		if bad > 0 and def_c.wounds[loc] > before and def_c.wounds[loc] >= bad:
			cause = "first blood"
		else:
			cause = _beaten(def_c, custom)
		if cause != null:
			def_c.dead = true
			def_c.death_cause = cause
	var res := {"sev": sev, "woundLevel": def_c.wounds[loc], "woundUp": def_c.wounds[loc] > before, "stunned": stunned, "lethal": lethal}
	if steadied:
		res["steadied"] = true
	return res


static func _do_reload(c: Combatant, t: int, events: Array) -> void:
	var wid: String = c.action["weapon"]["id"]
	c.reload_left[wid] = maxi(0, c.reload_left[wid] - 1)
	if c.reload_left[wid] == 0:
		c.loaded[wid] = true
	events.append({"t": t, "type": "reload", "who": c.side, "weapon": wid, "done": c.loaded[wid]})


## JS resolveCharges (src/data/mounts.js): the range closes to the farthest
## a charger rides to, and each lands its blow, unless the foe stands braced
## with a polearm: then the horse shies and the rider is thrown. Either way
## they're on foot.
static func _resolve_charges(fight: Fight, chargers: Array, band: int, rng: Rng, t: int, events: Array, custom: Dictionary) -> int:
	var to := band
	for c: Combatant in chargers:
		to = maxi(to, Formulas.charge_band(c.action["weapon"]))
	for c: Combatant in chargers:
		var foe: Combatant = fight.b if c == fight.a else fight.a
		var w: Dictionary = c.action["weapon"]
		var ev := {"t": t, "type": "charge", "who": c.side, "weapon": w["id"], "horse": c.mount["id"], "from": band, "to": to}
		events.append(ev)
		var bonus := Formulas.charge_bonus(c, w)
		var horse = c.mount
		c.mount = null
		if c.dead or foe.dead:
			continue
		var brace := Formulas.brace_chance(foe, horse)
		if brace > 0 and rng.chance(brace):
			ev["braced"] = true
			ev["by"] = foe.ready["id"]
			c.stun_next = true
			var fall := int(GameData.charge()["fall"])
			var res := _apply_damage(c, "torso", fall, rng, custom)
			ev["dmg"] = fall
			if c.dead:
				if c.death_cause == null:
					c.death_cause = "killed"
				events.append({"t": t, "type": "death", "who": c.side, "cause": c.death_cause, "by": foe.ready["id"]})
			ev["woundUp"] = res["woundUp"]
			continue
		c.charging = bonus
		_resolve_attack(c, foe, w, to, rng, t, events, custom)
		c.charging = null
	return to


static func _dir_of(act: Dictionary) -> int:
	var type: String = act["type"]
	return 1 if type == "advance" else (-1 if type == "retreat" else 0)


static func _clamp_band(x: int, floor_band: int) -> int:
	return maxi(floor_band, mini(Formulas.GRAPPLE, x))


static func _resolve_movement(a: Combatant, b: Combatant, band: int, rng: Rng, t: int, events: Array) -> int:
	# No giving ground (the holmgang): no stepping back past min_band.
	var floor_band := maxi(0, a.min_band)
	var da := _dir_of(a.action)
	var db := _dir_of(b.action)
	if da == 0 and db == 0:
		# Past the point: a missed long-weapon blow lets the defender slip inside.
		var slipper: Combatant = null
		for c in [a, b]:
			if c.slip_past != null and c.action.get("closer", false):
				slipper = c
				break
		if slipper == null or not rng.chance(Formulas.CLOSING["slip"]):
			return band
		events.append({"t": t, "type": "move", "kind": "slip", "who": slipper.side, "weapon": slipper.slip_past,
			"from": band, "to": band + 1})
		return band + 1

	# Same direction: both close in, or both back off.
	if da == db:
		var to := _clamp_band(band + da, floor_band)
		if to != band:
			events.append({"t": t, "type": "move", "kind": "both-close" if da > 0 else "both-back", "from": band, "to": to})
		return to

	# Opposite directions: footwork contest. The pursuer has a slight edge.
	if da != 0 and db != 0:
		var adv := a if da > 0 else b
		var ret := b if da > 0 else a
		var adv_wins := rng.chance(Formulas.pursuit_chance(adv, ret))
		var to := _clamp_band(band + (1 if adv_wins else -1), floor_band)
		events.append({"t": t, "type": "move", "kind": "contest", "who": adv.side,
			"winner": adv.side if adv_wins else ret.side, "from": band, "to": to})
		return to

	# One moves, the other stands.
	var mover := a if da != 0 else b
	var other := b if mover == a else a
	var dir := da if da != 0 else db
	var to := _clamp_band(band + dir, floor_band)
	if to == band:
		return band

	# A blow that lands can stop a rush into the clinch.
	if to == Formulas.GRAPPLE and mover.struck and rng.chance(Formulas.CLOSING["stop"]):
		events.append({"t": t, "type": "move", "kind": "stopped", "who": mover.side, "ok": false, "from": band, "to": band})
		return band
	var kind := "advance" if dir > 0 else "retreat"
	var p := Formulas.step_chance(mover)
	var other_type: String = other.action["type"]
	if band == Formulas.GRAPPLE and dir < 0 and other_type != "recover" and other_type != "stagger":
		# Breaking a clinch against someone who's holding on.
		kind = "escape"
		p *= Formulas.escape_chance(mover, other)
	var ok := rng.chance(p)
	events.append({"t": t, "type": "move", "kind": kind, "who": mover.side, "ok": ok, "from": band, "to": to if ok else band})
	return to if ok else band


static func _end_of_tick(c: Combatant, t: int, events: Array, custom := {}) -> void:
	if c.dead:
		return
	var sev: int = c.wounds["head"] + c.wounds["torso"] + c.wounds["arms"] + c.wounds["legs"]
	if sev > 0 or c.bleed_rate > 0:
		c.blood -= (sev * Formulas.BLEED_PER_SEVERITY + c.bleed_rate) * c.f.bleed_mult
		if c.blood <= 0:
			c.blood = 0
			c.dead = true
			c.death_cause = "bled out"
			events.append({"t": t, "type": "death", "who": c.side, "cause": "bled out"})
			return
		# Bled low enough, they yield (trial by combat), or appeal (the munus).
		var cause = null if custom.is_empty() else _beaten(c, custom)
		if cause != null:
			c.dead = true
			c.death_cause = cause
			events.append({"t": t, "type": "death", "who": c.side, "cause": cause})
			return
	var type: String = c.action["type"]
	var regen: float = Formulas.REGEN["base"] + (Formulas.REGEN["guard"] if type == "guard" else (Formulas.REGEN["recover"] if type == "recover" else 0))
	c.stamina = minf(c.f.stamina_max, c.stamina + regen)

	var ex := Formulas.is_exhausted(c)
	if ex and not c.was_exhausted:
		events.append({"t": t, "type": "exhausted", "who": c.side})
	c.was_exhausted = ex
