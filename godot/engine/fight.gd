class_name Fight
extends RefCounted
## The fight state createFight returns in src/engine/combat.js. Advanced by
## Combat.step_fight; copied for rollouts by Combat.clone_fight.

var seed: String
var rng: Rng
var max_ticks: int
var builds: Dictionary ## {a, b}: the Build Dictionaries, shared
## Battle cries to come, {a, b}: {t, kind} or null. A clone (the AI looking
## ahead) knows none (JS cries).
var cries := {"a": null, "b": null}
var names: Dictionary ## {a, b}
var arena = null ## the battlefield id, or null
var custom = null ## the duel custom's id (GameData.customs()), or null
var a: Combatant
var b: Combatant
var band: int = 0
var t: int = 0
var ticks_at: Array[int] = [0, 0, 0, 0]
var events: Array = []
var over := false
