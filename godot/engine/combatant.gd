class_name Combatant
extends RefCounted
## Port of createCombatant in src/engine/combat.js: a derived Fighter plus the
## live state of one side of a fight. The Fighter (and the item Dictionaries
## behind weapons, armor and `ready`) are shared and never mutated; everything
## else changes during a fight and is deep-copied by clone().
##
## JS camelCase -> snake_case: reloadLeft -> reload_left, prevAction ->
## prev_action, shieldFouled -> shield_fouled, firstStrikeUsed ->
## first_strike_used, slipPast -> slip_past, stunNext -> stun_next, deathCause -> death_cause,
## wasExhausted -> was_exhausted, proofLeft -> proof_left, bleedRate ->
## bleed_rate. Nested Dictionaries keep JS's keys.

var side: String
var f: Fighter
var blood: float = 100.0
var stamina: float
## The tactics in force: the build's, until its switch (if any) fires.
var tactics := {}
var switched := false
## A battle cry in force (GameData.battle_cries()): {kind, left, before}, or null.
var cry = null
var wounds := {"head": 0, "torso": 0, "arms": 0, "legs": 0} ## level 0-3, derived from `hurt`
var hurt := {"head": 0, "torso": 0, "arms": 0, "legs": 0} ## cumulative damage per location
var ammo := {} ## ranged weapon id -> rounds left
var loaded := {} ## ranged weapon id -> bool
var reload_left := {} ## ranged weapon id -> ticks
var edge := {} ## brittle weapon id -> sharpness, 1 = pristine
var ready = null ## weapon Dictionary from f.weapons, or null
var action = null ## Dictionary {type, ...} or null
var prev_action = null ## String or null
var shield_fouled := false
var first_strike_used := false
## This tick: a blow landed on this fighter (stops a rush into the clinch).
var struck := false
## This tick: the opponent's long weapon missed this fighter (its id), a chance to slip inside.
var slip_past = null
var stun_next := false
## A horse (GameData.mounts()) while mounted, else null; ticks spent on it;
## the charge's bonus while its blow resolves (Combat._resolve_charges).
var mount = null
var mounted_ticks := 0
var charging = null
## Share of each piece of armor's stopping power that `sunder` blows have
## split (JS wear).
var wear := {"head": 0.0, "torso": 0.0, "arms": 0.0, "legs": 0.0}
## Any wear yet: Formulas.best_attack stops caching for this defender.
var worn := false
## Missiles `proof` armor will still stop, by location (JS proofLeft).
var proof_left := {}
## Extra bleeding a turn from `bleed` wounds (JS bleedRate).
var bleed_rate := 0.0
## No giving ground (the holmgang): the farthest range this fighter can
## stand at, the closest the fight has come to short of the clinch, or -1
## where they can give ground (JS minBand, undefined there). The AI reads it.
var min_band := -1
## Shields left where they wear out (the holmgang), or -1 where they don't
## (JS shields, undefined there).
var shields := -1
## The blows the shield in use has stopped (JS shieldWear).
var shield_wear := 0.0
## The crowd's favor (the munus), 0 to its max, or -1 where no crowd watches
## (JS favor, undefined there).
var favor := -1
## Whether the crowd was last told to be with them, at missio or more (JS
## crowdWith).
var crowd_with := false
## What the opponent's AI has seen: how often this fighter attacked when it could.
var habits := {"chances": 0, "attacks": 0}
var dead := false
var death_cause = null ## String or null
var was_exhausted := false
## AI tuning override (tools/ai-lab.js); null = AI.AI_TUNING.
var tuning = null
## Decision policy override, a Callable(me, opp, band, rng) -> act; null = AI.decide.
var decide_fn = null
var stats := {"attacks": 0, "hits": 0, "damage": 0, "turned": 0, "gaps": 0, "blocks": 0, "misfires": 0, "byWeapon": {}}


## JS createCombatant(fighter, side).
static func create(fighter: Fighter, side_id: String) -> Combatant:
	var c := Combatant.new()
	c.side = side_id
	c.f = fighter
	c.stamina = fighter.stamina_max
	c.tactics = {"range": fighter.tactics["range"], "target": fighter.tactics["target"], "tempo": fighter.tactics["tempo"]}
	for w in fighter.weapons:
		if Formulas.is_ranged(w):
			c.ammo[w["id"]] = int(w.get("ammo", 0))
			c.loaded[w["id"]] = true
			c.reload_left[w["id"]] = 0
	for w in fighter.weapons:
		if w.get("brittle", false):
			c.edge[w["id"]] = 1.0
	for loc in fighter.armor:
		if fighter.armor[loc]["item"].get("proof", false):
			c.proof_left[loc] = 1
	return c


## The weapon in f.weapons with this id, or null.
func weapon_by_id(id) -> Variant:
	if id == null:
		return null
	for w in f.weapons:
		if w["id"] == id:
			return w
	return null


## For cloneFight: copies everything that changes during a fight. The fighter,
## the current action, the weapon in hand, the policy and the tuning are
## shared, as in JS.
func clone() -> Combatant:
	var c := Combatant.new()
	c.side = side
	c.f = f
	c.blood = blood
	c.stamina = stamina
	c.tactics = tactics.duplicate()
	c.switched = switched
	c.cry = cry.duplicate(true) if cry != null else null
	c.wounds = wounds.duplicate(true)
	c.hurt = hurt.duplicate(true)
	c.ammo = ammo.duplicate(true)
	c.loaded = loaded.duplicate(true)
	c.reload_left = reload_left.duplicate(true)
	c.edge = edge.duplicate(true)
	c.ready = ready
	c.action = action
	c.prev_action = prev_action
	c.shield_fouled = shield_fouled
	c.first_strike_used = first_strike_used
	c.struck = struck
	c.slip_past = slip_past
	c.stun_next = stun_next
	c.mount = mount
	c.mounted_ticks = mounted_ticks
	c.charging = charging
	c.wear = wear.duplicate()
	c.worn = worn
	c.proof_left = proof_left.duplicate()
	c.bleed_rate = bleed_rate
	c.min_band = min_band
	c.shields = shields
	c.shield_wear = shield_wear
	c.favor = favor
	c.crowd_with = crowd_with
	c.habits = habits.duplicate(true)
	c.dead = dead
	c.death_cause = death_cause
	c.was_exhausted = was_exhausted
	c.stats = stats.duplicate(true)
	c.tuning = tuning
	c.decide_fn = decide_fn
	return c
