class_name Formulas
extends RefCounted
## Port of src/engine/formulas.js: combat math shared by the fight resolver
## and the AI. Expressions are ported token for token, in the same order
## (GODOT_PORT.md 6.3). Gate: tests/golden/formulas.json.
##
## `c`, `att`, `def_c` are Combatants; `w` is a weapon Dictionary from
## Fighter.weapons. Bands are ints 0..3 (FAR, REACH, CLOSE, GRAPPLE).
##
## JS default parameters apply only to `undefined`, not to null. Here a
## parameter that defaults to "the combatant's own ready weapon" takes UNSET
## when not given; an explicit null means an empty hand.

const UNSET := &"<unset>"

const EXHAUSTED_BELOW := 25
const BLEED_PER_SEVERITY := 0.5
const MOVE_COST := 6
const RELOAD_COST := 2
const REGEN := {"base": 4, "guard": 3, "recover": 10}

const FAR := 0
const REACH := 1
const CLOSE := 2
const GRAPPLE := 3

const SHIELD := {"guard": 1, "passiveMelee": 0.35, "vsTwoHanded": 0.4}
const PARRY := {"twoHanded": 0.1}
const MIN_EDGE := 0.5
## Getting inside, both ways.
##   slip  A long weapon's blow at polearm range that misses leaves its point
##         out of line: this often, the defender steps past it to sword
##         range, if they'd rather fight there and weren't moving anyway.
##   stop  A blow that lands stops this share of rushes from sword range
##         into the clinch: a ready blade keeps a man at its length.
## So fights reach sword range, where main weapons work, and a fighter
## without one can't slip straight through it into the clinch.
const CLOSING := {"slip": 0.5, "stop": 0.3}
const RIPOSTE := {"accuracy": 0.12, "power": 1.15}
## What the AI counts a tangled, thrown or knocked-down (staggered) opponent as worth, in damage.
const ENTANGLE_VALUE := 12.0
## What the AI counts a bleeding wound (`bleed`) as worth, in turns of its
## extra bleeding (JS BLEED_TURNS: counting more made it chase bleeding cuts).
const BLEED_TURNS := 1.0
const ATTACK_COST_MULT := 1.5
const WOUND_THRESHOLDS := {
	"head": [8, 18, 30],
	"torso": [12, 26, 42],
	"arms": [10, 22, 34],
	"legs": [10, 22, 34],
}

## From data/constants.json, read once.
static var BANDS: Array = GameData.const_value("BANDS")
static var LOCATIONS: Array = GameData.const_value("LOCATIONS")
static var LOCATION_WEIGHTS: Dictionary = GameData.const_value("LOCATION_WEIGHTS")
static var LOCATION_ACCURACY: Dictionary = GameData.const_value("LOCATION_ACCURACY")
static var TARGET_FOCUS: float = GameData.const_value("TARGET_FOCUS")
## LOCATION_ACCURACY as an array in LOCATIONS order, for expected_damage.
static var _LOC_ACC: PackedFloat64Array = _loc_acc_array()


static func _loc_acc_array() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for l in GameData.const_value("LOCATIONS"):
		out.append(float(GameData.const_value("LOCATION_ACCURACY")[l]))
	return out


## Math.max(lo, Math.min(hi, x)).
static func clamp_js(x: float, lo: float, hi: float) -> float:
	return maxf(lo, minf(hi, x))


## Shots left across all of a fighter's missile weapons.
static func shots_left(c: Combatant) -> int:
	var n := 0
	for k in c.ammo:
		n += maxi(0, int(c.ammo[k]))
	return n


static func is_exhausted(c: Combatant) -> bool:
	return c.stamina < EXHAUSTED_BELOW


## Dodge per point of footwork (mods.mobility): "better footwork" at 0.05
## makes you 2% harder to hit.
const FOOTWORK_DODGE := 0.4


## How much carried weight burdens a fighter (stamina and dodge): 1, less for
## those trained to it.
static func weight_burden(f: Fighter) -> float:
	return maxf(0.2, 1 + float(f.mods["weightPenalty"]))


static func weapon_eff(w: Dictionary, band: int) -> float:
	return float(w["bands"].get(BANDS[band], 0.0))


static func is_ranged(w: Dictionary) -> bool:
	return w["slot"] == "ranged"


static func can_use(c: Combatant, w: Dictionary, band: int) -> bool:
	if weapon_eff(w, band) <= 0:
		return false
	if is_ranged(w) and float(c.ammo.get(w["id"], 0.0)) <= 0:
		return false
	return true


## Attacker's hit chance before the defender's defense is subtracted.
## loc: a location name, or null for no location.
static func accuracy(att: Combatant, w: Dictionary, band: int, loc) -> float:
	var mods := att.f.mods
	var acc: float = float(w["accuracy"]) * (0.5 + 0.5 * weapon_eff(w, band)) + float(mods["accuracy"])
	if is_ranged(w):
		acc += float(mods["rangedAccuracy"])
	if band == GRAPPLE:
		acc += float(mods["grapple"])
	acc -= att.wounds["arms"] * 0.08
	if is_exhausted(att):
		acc -= 0.12
	if loc != null and loc != "":
		acc += float(LOCATION_ACCURACY[loc])
	return acc


## Dodge from being light on your feet. Heavy armor erodes it, less for those
## trained to carry it (weight_burden); footwork adds to it; leg wounds cut it.
static func passive_defense(def_c: Combatant) -> float:
	var d := maxf(0, 0.12 - (def_c.f.weight * weight_burden(def_c.f)) / 250) + FOOTWORK_DODGE * float(def_c.f.mods["mobility"])
	d += float(def_c.f.mods["defense"]) - float(def_c.wounds["legs"]) * 0.06
	if is_exhausted(def_c):
		d -= 0.08
	return d


## A weapon's `parry` signature adds to the two-handed guard.
static func _parry(ready) -> float:
	if ready == null or is_ranged(ready):
		return 0.0
	return (PARRY["twoHanded"] if ready.get("hands") == 2 else 0.0) + float(ready.get("parry", 0.0))


## A shield only helps when the weapon in hand (`ready`) is one-handed, and
## while there's one left (`shields`, where they wear out: the holmgang).
## ready: UNSET (use c.ready), null (empty hand) or a weapon.
static func shield_usable(c: Combatant, ready = UNSET) -> bool:
	if ready is StringName:
		ready = c.ready
	return c.f.shield != null and not c.shield_fouled and c.shields != 0 and (ready == null or ready.get("hands") == 1)


## Shields help at every range except the clinch.
static func shield_in_play(c: Combatant, band: int, ready = UNSET) -> bool:
	return shield_usable(c, ready) and band != GRAPPLE


static func _shield_block(def_c: Combatant, w: Dictionary, band: int, ready) -> float:
	if not shield_in_play(def_c, band, ready):
		return 0.0
	if is_ranged(w):
		return float(def_c.f.shield["block"]) * 1.5
	# `hooksShield`: a blade made to reach round a shield (the shotel) gets
	# past that share of its block.
	return float(def_c.f.shield["block"]) * (SHIELD["vsTwoHanded"] if w.get("hands") == 2 else 1.0) * (1.0 - float(w.get("hooksShield", 0.0)))


## Share of the shield's block that applies when not actively guarding.
static func _passive_share(w: Dictionary) -> float:
	return 1.0 if is_ranged(w) else SHIELD["passiveMelee"]


## Defense from what the defender is doing this tick (def.action?.type).
static func action_defense(def_c: Combatant, w: Dictionary, band: int) -> float:
	return action_defense_for(def_c, w, band, null if def_c.action == null else def_c.action.get("type"))


## Defense from a given action type (null = none) and weapon in hand.
static func action_defense_for(def_c: Combatant, w: Dictionary, band: int, type, ready = UNSET) -> float:
	if ready is StringName:
		ready = def_c.ready
	var block := _shield_block(def_c, w, band, ready)
	var passive := block * _passive_share(w)
	var hold := _hold_off(ready, band)
	if type == "guard":
		return 0.18 + block * SHIELD["guard"] + _parry(ready) + hold
	if type == "recover":
		return -0.08 + passive + hold
	if type == "advance":
		return -0.1 + passive + hold # walking onto a weapon
	if type == "stagger":
		return -0.15
	if type == "attack":
		return -0.05 + passive + hold # committing to a blow leaves an opening
	return passive + hold


## A `holdOff` weapon in hand keeps blows off at polearm and sword range: its
## length holds them at the end of it.
static func _hold_off(ready, band: int) -> float:
	if ready == null or (band != REACH and band != CLOSE):
		return 0.0
	return float(ready.get("holdOff", 0.0))


static func power_mult(att: Combatant) -> float:
	return (1 + float(att.f.mods["power"])) * (1 - 0.12 * att.wounds["arms"]) * (1 - 0.1 * float(att.wounds["legs"])) * (0.8 if is_exhausted(att) else 1.0)


## Obsidian and other brittle edges lose sharpness on metal armor (1 = pristine).
static func edge_of(c: Combatant, w: Dictionary) -> float:
	return float(c.edge.get(w["id"], 1.0))


## The clinch, where armored men wrestled and went for the gaps with a dagger.
##   gap    added chance that a thrust in the clinch finds a gap in armor
##   throw  chance that a blow landed in the clinch throws the opponent: they
##          lose their next action, as in a net. Wrestling adds to it
##          (mods.takedown).
const CLINCH := {"gap": 0.2, "throw": 0.15}


static func throw_chance(att: Combatant) -> float:
	return CLINCH["throw"] + float(att.f.mods["takedown"])


## Chance a thrust that would hit armor finds a gap instead (more often in
## the clinch; band -1 = no band given).
static func gap_chance(att: Combatant, w: Dictionary, band := -1) -> float:
	return minf(0.8, 0.15 + float(w.get("gapFinding", 0.0)) + float(att.f.mods["gapFinding"])
		+ (CLINCH["gap"] if band == GRAPPLE else 0.0))


static func reduction(w: Dictionary, type: String, armor: Dictionary) -> float:
	return float(armor["material"][type]) * (1 - float(w.get("penetration", 0.0)))


## JS armorLeft(def, w, loc): share of the armor at `loc` a blow with `w`
## leaves standing: less what `sunder` blows have split (wear), and, if `w` is
## one, what this blow splits.
static func armor_left(def_c: Combatant, w: Dictionary, loc: String) -> float:
	return 1 - minf(1.0, float(def_c.wear[loc]) + float(w.get("sunder", 0.0)))


## Expected fraction of damage that gets past the armor at `loc`.
static func pass_through(att: Combatant, def_c: Combatant, w: Dictionary, type: String, loc: String, band := -1) -> float:
	var armor = def_c.f.armor.get(loc)
	if armor == null:
		return 1.0
	var cov: float = float(armor["coverage"]) * (1 - (gap_chance(att, w, band) if type == "thrust" else 0.0))
	return cov * (1 - reduction(w, type, armor) * armor_left(def_c, w, loc)) + (1 - cov)


## The attack mode that does the most against this location's armor.
## Returns {attack, exp}; ties keep the first attack. Depends only on the two
## Fighters, the weapon, the location and whether it's the clinch (gaps), none
## of which change during a fight, so results are cached on the attacking
## Fighter. Treat as read-only. Once `sunder` blows have worn the defender's
## armor the answer can change, so it isn't cached then.
static func best_attack(att: Combatant, def_c: Combatant, w: Dictionary, loc: String, band := -1) -> Dictionary:
	if def_c.worn:
		return _best_attack_uncached(att, def_c, w, loc, band)
	var by_opp: Dictionary = att.f.best_attack_cache
	var opp_id := def_c.f.get_instance_id()
	var by_weapon = by_opp.get(opp_id)
	if by_weapon == null:
		by_weapon = {}
		by_opp[opp_id] = by_weapon
	# A grip (Fighter.grip_weapon) shares its weapon's id: key it apart.
	var wid: String = w["id"] + ("@" + str(w["gripOf"]) if w.has("gripOf") else "") + ("#clinch" if band == GRAPPLE else "")
	var by_loc = by_weapon.get(wid)
	if by_loc == null:
		by_loc = {}
		by_weapon[wid] = by_loc
	var hit = by_loc.get(loc)
	if hit == null:
		hit = _best_attack_uncached(att, def_c, w, loc, band)
		by_loc[loc] = hit
	return hit


## best_attack(att, def_c, w, loc).exp for every location, in LOCATIONS
## order. Cached on the attacking Fighter like best_attack.
static func best_attack_exps(att: Combatant, def_c: Combatant, w: Dictionary, band := -1) -> PackedFloat64Array:
	if def_c.worn:
		var out := PackedFloat64Array()
		for loc in LOCATIONS:
			out.append(_best_attack_uncached(att, def_c, w, loc, band)["exp"])
		return out
	var opp_id := def_c.f.get_instance_id()
	var by_weapon = att.f.best_attack_exps_cache.get(opp_id)
	if by_weapon == null:
		by_weapon = {}
		att.f.best_attack_exps_cache[opp_id] = by_weapon
	var key: String = w["id"] + ("@" + str(w["gripOf"]) if w.has("gripOf") else "") + ("#clinch" if band == GRAPPLE else "")
	var exps = by_weapon.get(key)
	if exps == null:
		exps = PackedFloat64Array()
		for loc in LOCATIONS:
			exps.append(best_attack(att, def_c, w, loc, band)["exp"])
		by_weapon[key] = exps
	return exps


static func _best_attack_uncached(att: Combatant, def_c: Combatant, w: Dictionary, loc: String, band: int) -> Dictionary:
	var best = null
	var best_exp := -1.0
	for a in w["attacks"]:
		var ex: float = float(a["power"]) * pass_through(att, def_c, w, a["type"], loc, band)
		if ex > best_exp:
			best = a
			best_exp = ex
	return {"attack": best, "exp": best_exp}


## target -> [entries, total]
static var _entries_cache: Dictionary = {}


## [[location, weight], ...] in LOCATIONS order. Cached per target: treat as
## read-only.
static func location_entries(target) -> Array:
	return _entries_for(target)[0]


## [entries, total], total summed in LOCATIONS order as JS's reduce does.
static func _entries_for(target) -> Array:
	var hit = _entries_cache.get(target)
	if hit != null:
		return hit
	var out: Array = []
	for l in LOCATIONS:
		out.append([l, float(LOCATION_WEIGHTS[l]) * (TARGET_FOCUS if target == l else 1.0)])
	var total := 0.0
	var weights := PackedFloat64Array()
	for e in out:
		total += e[1]
		weights.append(e[1])
	hit = [out, total, weights]
	_entries_cache[target] = hit
	return hit


## How bad a single blow is, for the log text only.
static func severity(dmg: float) -> int:
	return 0 if dmg < 6 else (1 if dmg < 14 else (2 if dmg < 24 else 3))


static func wound_level(loc: String, total_damage: float) -> int:
	var level := 0
	for th in WOUND_THRESHOLDS[loc]:
		if total_damage >= th:
			level += 1
	return level


static func mobility(c: Combatant) -> float:
	return c.f.base_mobility - 0.15 * c.wounds["legs"] - (0.15 if is_exhausted(c) else 0.0)


## Opposite moves: chance the one closing in wins the footwork contest.
static func pursuit_chance(adv: Combatant, ret: Combatant) -> float:
	return clamp_js(0.55 + (mobility(adv) - mobility(ret)), 0.15, 0.9)


## Backing out of the clinch against someone who's holding on.
static func escape_chance(mover: Combatant, holder: Combatant) -> float:
	return clamp_js(
		0.45 + (mobility(mover) - mobility(holder)) * 0.5 + float(mover.f.mods["grapple"]) - float(holder.f.mods["grapple"]),
		0.15, 0.85)


## A disabled leg makes even an uncontested step unreliable.
static func step_chance(c: Combatant) -> float:
	return 0.35 if c.wounds["legs"] >= 3 else 1.0


static func attack_cost(c: Combatant, w: Dictionary) -> float:
	return float(w["stamina"]) * ATTACK_COST_MULT * c.f.weight_mult


static func move_cost(c: Combatant) -> float:
	return MOVE_COST * c.f.weight_mult


## Expected damage per tick if `att` attacks `def_c` with `w` at `band`.
## JS expectedDamage(att, def, w, band, {defAction, defReady, riposte}):
## def_action null = not given; def_ready UNSET = not given (use def.ready).
static func expected_damage(att: Combatant, def_c: Combatant, w: Dictionary, band: int,
		def_action = null, def_ready = UNSET, riposte := false) -> float:
	if def_ready is StringName:
		def_ready = def_c.ready
	if not can_use(att, w, band):
		return 0.0
	var eff := weapon_eff(w, band)
	var et := _entries_for(att.tactics["target"])
	var total: float = et[1]
	var weights: PackedFloat64Array = et[2]
	var defense := passive_defense(def_c) + action_defense_for(def_c, w, band, def_action, def_ready) - (RIPOSTE["accuracy"] if riposte else 0.0)
	# accuracy(att, w, band, loc) is the location-free accuracy plus
	# LOCATION_ACCURACY[loc] as its last step, so this is the same double.
	var acc_base := accuracy(att, w, band, null)
	var exps := best_attack_exps(att, def_c, w, band)
	var ex := 0.0
	var hit_avg := 0.0
	for i in weights.size():
		var hit := maxf(0.05, minf(0.95, acc_base + _LOC_ACC[i] - defense))
		ex += (weights[i] / total) * hit * exps[i]
		hit_avg += (weights[i] / total) * hit
	ex *= eff * power_mult(att) * edge_of(att, w) * (RIPOSTE["power"] if riposte else 1.0)
	if float(w.get("entangles", 0.0)) > 0.0:
		ex += hit_avg * eff * float(w["entangles"]) * ENTANGLE_VALUE
	if float(w.get("knockdown", 0.0)) > 0.0:
		ex += hit_avg * eff * float(w["knockdown"]) * ENTANGLE_VALUE
	if float(w.get("bleed", 0.0)) > 0.0:
		ex += hit_avg * eff * float(w["bleed"]) * BLEED_TURNS
	if band == GRAPPLE:
		ex += hit_avg * throw_chance(att) * ENTANGLE_VALUE
	if is_ranged(w):
		ex /= 1 + float(w.get("reload", 0.0))
		ex *= 1 - float(w.get("misfire", 0.0))
	return ex


## Best usable weapon at a band: {w, exp}, or null.
static func best_weapon(att: Combatant, def_c: Combatant, band: int) -> Variant:
	var best = null
	for w in att.f.weapons:
		var ex := expected_damage(att, def_c, w, band)
		if ex > 0 and (best == null or ex > best["exp"]):
			best = {"w": w, "exp": ex}
	return best


## Horses (src/data/mounts.js): where a charge with `w` ends (polearm range
## with a polearm, sword range with a main weapon), whether it can be made
## from `band`, and its blow's bonus on this rider's horse.
static func charge_band(w: Dictionary) -> int:
	return REACH if w["slot"] == "long" else CLOSE


static func can_charge(w: Dictionary, band: int) -> bool:
	return not is_ranged(w) and (w["slot"] == "long" or w["slot"] == "main") and charge_band(w) > band


static func charge_bonus(c: Combatant, w: Dictionary) -> Dictionary:
	var base: Dictionary = GameData.charge()["long" if w["slot"] == "long" else "main"]
	var h: Dictionary = c.mount
	return {
		"power": float(base["power"]) * float(h.get("power", 1.0)),
		"accuracy": float(base["accuracy"]) + float(h.get("accuracy", 0.0)),
		"knockdown": float(base["knockdown"]) + float(h.get("knockdown", 0.0)),
	}


## The chance a foot fighter stops a charge: standing with a polearm ready,
## readier on guard. `rider`: the charging horse (its `brace` adds).
static func brace_chance(c: Combatant, rider = null) -> float:
	var type = c.action.get("type") if c.action != null else null
	if c.mount != null or c.ready == null or type == "advance" or type == "retreat" or type == "stagger" or type == "charge":
		return 0.0
	if c.ready["slot"] != "long" or is_ranged(c.ready):
		return 0.0
	var brace: Dictionary = GameData.charge()["brace"]
	var p := float(brace["guard"]) if type == "guard" else float(brace["stand"])
	return maxf(0.0, p + float(rider.get("brace", 0.0) if rider != null else 0.0)) if p > 0 else 0.0
