class_name AI
extends RefCounted
## Port of src/engine/ai.js. Both sides use it; the player influences it only
## through tactics. Gate: tests/golden/decisions.json.
##
## RNG draws, in order (GODOT_PORT.md 6.2): if stamina allows a move, one
## range(-1, 1) per on-board direction; if it doesn't move, one range(-1, 1)
## per option in options() order. Comparisons stay strict so the first
## candidate wins ties.
##
## An act is a Dictionary: {type, weapon?, ready, couldAttack}.

const RANGE_BIAS := 1.5
## Penalty for standing where you can't hurt them at all.
const NO_OFFENSE_PENALTY := 2.5

## Tuning knobs. tools/ai-lab.js sweeps them through combatant.tuning; the
## game itself never changes them.
const AI_TUNING := {
	"caution": {"patient": 0.7, "balanced": 0.6, "relentless": 0.5},
	"horizon": 2,
	## How much each range's score allows for the opponent's likely next step
	## from there. Without it, sword range looked safe against a fighter with
	## only a dagger, who steps from it straight into the clinch.
	"lookahead": 0.3,
	"moveThreshold": 1.5,
	## How much of a loaded missile's full shot counts when it's ready to fire
	## now (0: only its per-tick share over the reload, as when picking a range).
	"loadedShot": 1,
	## How much a step is discounted for the opponent stepping the same way
	## anyway: if they're closing, the range closes whether or not you move.
	"meetHalfway": 1,
	"moveNoise": 0.5,
	"risk": {"patient": 1.2, "balanced": 1.0, "relentless": 0.8},
	## Risk is multiplied by this while you've less blood left than the
	## opponent: behind in a race decided on blood, guarding only loses later.
	"behindRisk": 0.5,
	"reserve": {"patient": 45, "balanced": 30, "relentless": 15},
	"staminaValue": 0.25,
	"exhaustCost": 4,
	"riposteFollow": 1,
	"habitPrior": [0.8, 3],
	"actionNoise": 0.6,
}

const NUM_BANDS := 4


static func _tuning_of(c: Combatant) -> Dictionary:
	return AI_TUNING if c.tuning == null else c.tuning


## table[band][i] = Formulas.expected_damage(att, def_c, att.f.weapons[i], band).
static func _neutral_table(att: Combatant, def_c: Combatant) -> Array:
	var table: Array = []
	for b in NUM_BANDS:
		var row := PackedFloat64Array()
		for w in att.f.weapons:
			row.append(Formulas.expected_damage(att, def_c, w, b))
		table.append(row)
	return table


static func _cached_table(att: Combatant, def_c: Combatant, tick_cache) -> Array:
	if tick_cache == null:
		return _neutral_table(att, def_c)
	var key := att.get_instance_id()
	var table = tick_cache.get(key)
	if table == null:
		table = _neutral_table(att, def_c)
		tick_cache[key] = table
	return table


## Formulas.best_weapon from a precomputed row: same loop, same strict test.
static func _best_from(att: Combatant, row: PackedFloat64Array) -> Variant:
	var best = null
	var weapons := att.f.weapons
	for i in weapons.size():
		var ex: float = row[i]
		if ex > 0 and (best == null or ex > best["exp"]):
			best = {"w": weapons[i], "exp": ex}
	return best


## best?.exp ?? 0
static func _exp_or_zero(best) -> float:
	return 0.0 if best == null else best["exp"]


static func _range_bias(pref, band: int, my_exp: float) -> float:
	if my_exp <= 0.3:
		return 0.0 # no point preferring a range where you can't hurt them
	var last := NUM_BANDS - 1
	if pref == "hold":
		return (RANGE_BIAS * (last - band)) / last
	if pref == "press":
		return (RANGE_BIAS * band) / last
	return 0.0


## Per-band value: my expected damage, minus theirs weighted by caution,
## plus my range preference.
static func _band_scores(mine: Array, theirs: Array, tactics: Dictionary, T: Dictionary) -> Array:
	var caution_table: Dictionary = T["caution"]
	var caution: float = caution_table.get(tactics["tempo"], caution_table["balanced"])
	var out: Array = []
	for b in mine.size():
		var m: float = mine[b]
		out.append(m - theirs[b] * caution + _range_bias(tactics["range"], b, m) - (NO_OFFENSE_PENALTY if m <= 0.3 else 0.0))
	return out


## Best gain from moving in direction `dir`. floor_band: the farthest range
## anyone can stand at (Combatant.min_band: in the holmgang no one gives
## ground).
static func _move_gain(score: Array, band: int, dir: int, attack_now: float, T: Dictionary, floor_band := 0) -> float:
	var gain := -INF
	var b := band + dir
	while b >= floor_band and b < score.size():
		var steps := absi(b - band)
		gain = maxf(gain, (score[b] - score[band]) * T["horizon"] - steps * attack_now)
		b += dir
	return gain


## Each range's score, allowing that from there the opponent may take the
## fight a band their way: a range looks safe only if they'd stay in it.
static func _lookahead(score: Array, opp_score: Array, theirs: Array, T: Dictionary, floor_band := 0) -> Array:
	var k: float = T.get("lookahead", 0.0)
	if k == 0.0:
		return score
	var out: Array = []
	for b in score.size():
		var d := _opponent_direction(opp_score, b, theirs[b], T, floor_band)
		out.append(score[b] + k * (score[b + d] - score[b]) if d != 0 else score[b])
	return out


## Which way the opponent probably wants to move (-1, 0, +1).
static func _opponent_direction(opp_score: Array, band: int, opp_attack_now: float, T: Dictionary, floor_band := 0) -> int:
	var dir := 0
	var best: float = T["moveThreshold"]
	for d in [-1, 1]:
		var g := _move_gain(opp_score, band, d, opp_attack_now, T, floor_band)
		if g > best:
			best = g
			dir = d
	return dir


## Chance that stepping in `dir` actually changes the range this tick, over
## standing still. An opponent stepping the same way changes it anyway
## (meetHalfway; _predict_opponent has them move 75% of the time).
static func _move_success(me: Combatant, opp: Combatant, band: int, dir: int, opp_dir: int, T: Dictionary) -> float:
	var p := Formulas.step_chance(me)
	if dir > 0 and opp_dir < 0:
		p = Formulas.pursuit_chance(me, opp)
	elif dir < 0 and opp_dir > 0:
		p = 1 - Formulas.pursuit_chance(opp, me)
	elif dir < 0 and band == Formulas.GRAPPLE and opp_dir == 0:
		p *= Formulas.escape_chance(me, opp)
	elif dir == opp_dir:
		p -= float(T.get("meetHalfway", 0.0)) * 0.75 * Formulas.step_chance(opp) * p
	return p


## Expected damage of attacking now, or 0 if the best weapon isn't ready or affordable.
static func _attack_value(c: Combatant, best, T: Dictionary) -> float:
	if best == null or best["exp"] < 0.3:
		return 0.0
	if Formulas.is_ranged(best["w"]) and not c.loaded.get(best["w"]["id"], false):
		return 0.0
	if c.stamina < Formulas.attack_cost(c, best["w"]):
		return 0.0
	return best["exp"] * _shot_now(best["w"], T)


## A loaded missile's shot is worth this many times its per-tick share
## (expected_damage spreads it over the reload): fired now, it's a whole shot.
static func _shot_now(w: Dictionary, T: Dictionary) -> float:
	if not Formulas.is_ranged(w):
		return 1.0
	return 1.0 + float(w.get("reload", 0)) * float(T.get("loadedShot", 0.0))


## Likely opponent actions this tick as {type: probability}, in insertion
## order: move, then reload or attack, then guard or recover.
## best: Formulas.best_weapon(opp, me, band).
static func _predict_opponent(opp: Combatant, best, opp_dir: int, T: Dictionary) -> Dictionary:
	if opp.stun_next:
		return {"stagger": 1.0}
	var p := {}
	var moving := 0.75 if opp_dir != 0 else 0.0
	if moving != 0:
		p["advance" if opp_dir > 0 else "retreat"] = moving
	var stay := 1 - moving
	if best != null and Formulas.is_ranged(best["w"]) and not opp.loaded.get(best["w"]["id"], false):
		p["reload"] = stay
		return p
	var rate: float = T["habitPrior"][0]
	var weight: float = T["habitPrior"][1]
	var habit: float = (opp.habits["attacks"] + rate * weight) / (opp.habits["chances"] + weight)
	var attack := stay * habit if _attack_value(opp, best, _tuning_of(opp)) > 0 else 0.0
	if attack != 0:
		p["attack"] = attack
	var rest := stay - attack
	if rest > 0:
		p["recover" if opp.stamina < 40 else "guard"] = rest
	return p


## Weapon to hold when not attacking: a one-handed one if that frees a
## carried shield, otherwise the best weapon here. May return null.
## neutral: c's default expected damage per weapon at this band (see _neutral_table).
static func _guard_ready(c: Combatant, neutral: PackedFloat64Array, here) -> Variant:
	var here_w = null if here == null else here["w"]
	if not Formulas.shield_usable(c, null) or (here != null and here_w.get("hands") == 1):
		return here_w if here_w != null else c.ready
	var best = null
	var weapons := c.f.weapons
	for i in weapons.size():
		var w: Dictionary = weapons[i]
		if w.get("hands") != 1 or Formulas.is_ranged(w):
			continue
		var ex: float = neutral[i]
		if best == null or ex > best["exp"]:
			best = {"w": w, "exp": ex}
	if best != null and best["w"] != null:
		return best["w"]
	return here_w if here_w != null else c.ready


## Every option this tick with its value in damage: [{act, value}, ...] in
## order: per weapon (attack or reload), then guard, then recover.
## me_neutral / opp_neutral: default expected damage per weapon at this band;
## opp_best: Formulas.best_weapon(opp, me, band).
static func _options(me: Combatant, opp: Combatant, band: int, here, p_opp: Dictionary, T: Dictionary,
		me_neutral: PackedFloat64Array, opp_neutral: PackedFloat64Array, opp_best) -> Array:
	var tempo = me.tactics["tempo"]
	var risk: float = T["risk"].get(tempo, 1.0) * (float(T.get("behindRisk", 1.0)) if me.blood < opp.blood else 1.0)
	var reserve: float = T["reserve"].get(tempo, 30.0)
	var riposting_now: bool = me.prev_action == "guard"
	var rest_ready = _guard_ready(me, me_neutral, here)

	var opp_rest = _guard_ready(opp, opp_neutral, opp_best)
	var opp_riposte: bool = opp.prev_action == "guard"
	var p_attack: float = p_opp.get("attack", 0.0)

	# incoming(myAction, myReady)
	var incoming := func(my_action: String, my_ready) -> float:
		if opp_best != null and p_attack != 0:
			return p_attack * Formulas.expected_damage(opp, me, opp_best["w"], band, my_action, my_ready, opp_riposte)
		return 0.0
	var stamina_cost := func(spent: float, regen: float) -> float:
		var after := minf(me.f.stamina_max, me.stamina - spent + Formulas.REGEN["base"] + regen)
		return T["staminaValue"] * maxf(0, reserve - after) + (T["exhaustCost"] if after < Formulas.EXHAUSTED_BELOW else 0.0)

	var out: Array = []
	var my_weapons := me.f.weapons
	for wi in my_weapons.size():
		var w: Dictionary = my_weapons[wi]
		var neutral: float = me_neutral[wi]
		if neutral < 0.3:
			continue
		if Formulas.is_ranged(w) and not me.loaded.get(w["id"], false):
			# Reloading is worth the shot it sets up, a tick later.
			var reload_value: float = T["riposteFollow"] * neutral - risk * incoming.call("reload", w) \
				- stamina_cost.call(Formulas.RELOAD_COST * me.f.weight_mult, 0.0)
			out.append({"act": {"type": "reload", "weapon": w}, "value": reload_value})
			continue
		var cost := Formulas.attack_cost(me, w)
		if me.stamina < cost:
			continue
		var dealt := 0.0
		for type in p_opp:
			var pr: float = p_opp[type]
			# oppReady(type): attack/reload hold oppBest?.w (undefined when
			# there is no best, i.e. "not given"), anything else holds oppRest.
			var opp_ready = opp_rest
			if type == "attack" or type == "reload":
				opp_ready = Formulas.UNSET if opp_best == null else opp_best["w"]
			dealt += pr * Formulas.expected_damage(me, opp, w, band, type, opp_ready, riposting_now)
		dealt *= _shot_now(w, T)
		out.append({"act": {"type": "attack", "weapon": w}, "value": dealt - risk * incoming.call("attack", w) - stamina_cost.call(cost, 0.0)})

	# Guarding sets up a riposte next tick (already set up if the last action was a guard too).
	var gw = here["w"] if here != null and here["exp"] >= 0.3 else null
	var riposte_gain := 0.0
	if gw != null and not riposting_now:
		riposte_gain = T["riposteFollow"] * (Formulas.expected_damage(me, opp, gw, band, null, Formulas.UNSET, true) - here["exp"])
	out.append({
		"act": {"type": "guard", "ready": rest_ready},
		"value": riposte_gain - risk * incoming.call("guard", rest_ready) - stamina_cost.call(0.0, Formulas.REGEN["guard"]),
	})
	out.append({
		"act": {"type": "recover", "ready": rest_ready},
		"value": -risk * incoming.call("recover", rest_ready) - stamina_cost.call(0.0, Formulas.REGEN["recover"]),
	})
	return out


## JS decide(me, opp, band, rng). Reads me and opp, mutates nothing. The
## returned `ready` is the weapon in hand this tick; `couldAttack` feeds the
## opponent's read of this fighter's habits.
##
## tick_cache (optional, not in JS): a Dictionary shared by both sides'
## decisions within one tick, while the state is unchanged. It lets the
## second decision reuse the first one's expected-damage tables. Pass a fresh
## one per tick, or none.
static func decide(me: Combatant, opp: Combatant, band: int, rng: Rng, tick_cache = null) -> Dictionary:
	# Horses (src/data/mounts.js): a polearm set against a charge to come.
	if opp.mount != null:
		var brace = _brace_for(me, opp, band)
		if brace != null:
			return brace
	var T := _tuning_of(me)
	# Default expected damage for every band and weapon, both ways. decide
	# reads a fixed state, so each value is computed once and reused wherever
	# JS calls expectedDamage / bestWeapon with default options.
	var me_table := _cached_table(me, opp, tick_cache)
	var opp_table := _cached_table(opp, me, tick_cache)
	var me_best: Array = []
	var opp_best: Array = []
	var mine: Array = []
	var theirs: Array = []
	for b in NUM_BANDS:
		me_best.append(_best_from(me, me_table[b]))
		opp_best.append(_best_from(opp, opp_table[b]))
		mine.append(_exp_or_zero(me_best[b]))
		theirs.append(_exp_or_zero(opp_best[b]))
	var here = me_best[band]
	var attack_now := _attack_value(me, here, T)
	var opp_score := _band_scores(theirs, mine, opp.tactics, T)
	# No giving ground (Combatant.min_band, the holmgang): the same for both.
	var floor_band := maxi(0, me.min_band)
	var opp_dir := _opponent_direction(opp_score, band, _attack_value(opp, opp_best[band], T), T, floor_band)

	var act := _choose(me, opp, band, rng, T, mine, theirs, here, attack_now, opp_dir, opp_score,
		me_table[band], opp_table[band], opp_best[band], floor_band)
	# act.weapon ?? act.ready ?? here?.w ?? me.ready
	var ready = act.get("weapon")
	if ready == null:
		ready = act.get("ready")
	if ready == null and here != null:
		ready = here["w"]
	if ready == null:
		ready = me.ready
	act["ready"] = ready
	# Would I rather fight one band closer? If their long weapon misses, I slip inside (Combat).
	if band + 1 < NUM_BANDS:
		var score := _band_scores(mine, theirs, me.tactics, T)
		act["closer"] = score[band + 1] > score[band]
	act["couldAttack"] = attack_now > 0
	return act


static func _choose(me: Combatant, opp: Combatant, band: int, rng: Rng, T: Dictionary,
		mine: Array, theirs: Array, here, attack_now: float, opp_dir: int, opp_score: Array,
		me_neutral: PackedFloat64Array, opp_neutral: PackedFloat64Array, opp_best_here, floor_band := 0) -> Dictionary:
	# 1. Movement, shield up if there is one.
	if me.stamina >= Formulas.move_cost(me) + 5:
		var score := _lookahead(_band_scores(mine, theirs, me.tactics, T), opp_score, theirs, T, floor_band)
		var dir := 0
		var best: float = T["moveThreshold"]
		for d in [-1, 1]:
			if band + d < floor_band or band + d >= NUM_BANDS:
				continue
			var g: float = _move_gain(score, band, d, attack_now, T, floor_band) * _move_success(me, opp, band, d, opp_dir, T) \
				+ rng.range_f(-1, 1) * T["moveNoise"]
			if g > best:
				best = g
				dir = d
		if dir != 0:
			return {"type": "advance" if dir > 0 else "retreat", "ready": _guard_ready(me, me_neutral, here)}

	# 2. Act here: the option worth most, with a little noise.
	var pick = null
	var best_value := -INF
	var p_opp := _predict_opponent(opp, opp_best_here, opp_dir, T)
	for o in _options(me, opp, band, here, p_opp, T, me_neutral, opp_neutral, opp_best_here):
		var noisy: float = o["value"] + rng.range_f(-1, 1) * T["actionNoise"]
		if noisy > best_value:
			best_value = noisy
			pick = o["act"]
	return pick


## JS decideMounted: a rider's choice (src/data/mounts.js). Shoot while the
## horse will stand, then charge with the weapon whose charge is worth most,
## or get down if none is worth what it gives up: the blow (less the chance
## a polearm braced against it throws them) against the range it leaves
## them at, as `decide` scores ranges, for the horizon's ticks.
static func decide_mounted(me: Combatant, opp: Combatant, band: int, rng: Rng, tick_cache = null) -> Dictionary:
	var T := _tuning_of(me)
	var charge_rules := GameData.charge()
	var mine: Array = []
	var theirs: Array = []
	for b in NUM_BANDS:
		mine.append(_exp_or_zero(Formulas.best_weapon(me, opp, b)))
		theirs.append(_exp_or_zero(Formulas.best_weapon(opp, me, b)))
	var score := _band_scores(mine, theirs, me.tactics, T)
	var best: float = score[band]
	for b in range(band, NUM_BANDS):
		best = maxf(best, score[b])
	# A foe with a polearm braces it, on guard (_brace_for).
	var pole = null
	for w in opp.f.weapons:
		if w["slot"] == "long" and not Formulas.is_ranged(w):
			pole = w
			break
	var p_brace := maxf(0.0, float(charge_rules["brace"]["guard"]) + float(me.mount.get("brace", 0.0))) if pole != null else 0.0
	var charge = null
	for w in me.f.weapons:
		if not Formulas.can_charge(w, band):
			continue
		var tb := Formulas.charge_band(w)
		var ex := Formulas.expected_damage(me, opp, w, tb, "guard", pole) if pole != null else Formulas.expected_damage(me, opp, w, tb)
		var blow := ex * float(Formulas.charge_bonus(me, w)["power"])
		var gain := (1 - p_brace) * blow - p_brace * float(charge_rules["fall"]) - float(T["horizon"]) * maxf(0.0, best - float(score[tb]))
		if charge == null or gain > charge["gain"]:
			charge = {"w": w, "gain": gain}
	var must_charge: bool = me.mounted_ticks + 1 >= int(me.mount.get("ticks", charge_rules["ticks"]))
	# What they'd do on foot: still in the saddle while the horse will stand,
	# shooting or keeping their range; else from this tick (getting down
	# costs nothing).
	var foot := me.clone()
	foot.mount = null
	var on_foot := decide(foot, opp, band, rng, tick_cache)
	if not must_charge:
		return on_foot
	if charge != null and charge["gain"] > 0:
		return {"type": "charge", "weapon": charge["w"], "ready": charge["w"]}
	var off := on_foot.duplicate()
	off["dismount"] = true
	return off


## JS braceFor: on foot against a rider whose charge comes this tick (it
## comes when their horse says, src/data/mounts.js): brace a polearm for it.
static func _brace_for(me: Combatant, opp: Combatant, band: int) -> Variant:
	if me.mount != null or opp.mounted_ticks + 1 < int(opp.mount.get("ticks", GameData.charge()["ticks"])):
		return null
	var can := false
	for w in opp.f.weapons:
		if Formulas.can_charge(w, band):
			can = true
			break
	if not can:
		return null
	for w in me.f.weapons:
		if w["slot"] == "long" and not Formulas.is_ranged(w):
			return {"type": "guard", "ready": w}
	return null
