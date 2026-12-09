extends SceneTree
## Golden fixture runner: the regression test for the port (GODOT_PORT.md 5, 7).
##
##   godot --headless --path godot -s res://tests/run_golden.gd
##   godot --headless --path godot -s res://tests/run_golden.gd -- --only=rng,fighters
##   godot --headless --path godot -s res://tests/run_golden.gd -- --only=ui
##
## Prints one line per fixture file (the first mismatch for a failing one) and
## exits 1 if anything fails, 0 otherwise. Fixtures for steps not ported yet
## are reported as PENDING and don't fail the run.

const GOLDEN_DIR := "res://tests/golden/"

## fights.json quirk: tools/export-godot.js (sideState) puts each side's
## nested objects into the trace by reference, so in the committed fixture
## every tick's hurt, wounds, ammo, loaded, reloadLeft, edge, wear, proofLeft and habits hold
## the end-of-fight values (true for all 111 fights). Only the last tick's
## nested values are real; the scalars and draw counts are per tick. While
## this is true, nested fields are checked on the last tick only. Set it to
## false once the exporter clones that state and the fixtures are regenerated.
const TRACE_NESTED_IS_FINAL := true
const TRACE_NESTED_KEYS := ["hurt", "wounds", "ammo", "loaded", "reloadLeft", "edge", "wear", "proofLeft", "habits"]

## [fixture file, suite method or "" while the step isn't ported], in port order.
const SUITES := [
	["rng.json", "_suite_rng"],
	["fighters.json", "_suite_fighters"],
	["formulas.json", "_suite_formulas"],
	["decisions.json", "_suite_decisions"],
	["fights.json", "_suite_fights"],
	["fight-summaries.json", "_suite_fight_summaries"],
	["runs.json", "_suite_runs"],
	["matchups.json", "_suite_matchups"],
	["replays.json", "_suite_replays"],
	["text.json", "_suite_text"],
]


func _initialize() -> void:
	var only := _only_filter()
	var failed := 0
	var passed := 0
	var pending := 0

	print("Fight or Die golden fixtures (Godot %s)" % Engine.get_version_info()["string"])

	var data_err := _check_data()
	if data_err != "":
		print("FAIL     data/*.json: " + data_err)
		failed += 1
	else:
		print("PASS     data/*.json: " + _data_summary())
		passed += 1

	for suite in SUITES:
		var file: String = suite[0]
		var method: String = suite[1]
		var stem := file.get_basename()
		if not only.is_empty() and not only.has(stem):
			continue
		if method == "":
			print("PENDING  %s" % file)
			pending += 1
			continue
		var fixture = GameData.load_json_at(GOLDEN_DIR + file)
		if not (fixture is Dictionary and fixture.get("cases") is Array):
			print("FAIL     %s: cannot load fixture" % file)
			failed += 1
			continue
		var cases: Array = fixture["cases"]
		var t0 := Time.get_ticks_usec()
		var err: String = call(method, cases, fixture.get("meta", {}), stem)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if err == "":
			print("PASS     %s: %d cases in %.0f ms" % [file, cases.size(), ms])
			passed += 1
		else:
			print("FAIL     %s: %s" % [file, err])
			failed += 1

	if only.is_empty() or only.has("ui"):
		# During _initialize the root isn't in the tree yet, so nodes added
		# to it wouldn't get _ready. Wait for the first frame.
		await process_frame
		var t0 := Time.get_ticks_usec()
		var notes: Array = []
		var ui_err := UiSmoke.run(self, notes)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if ui_err == "":
			print("PASS     ui smoke: %s in %.0f ms" % ["; ".join(notes), ms])
			passed += 1
		else:
			print("FAIL     ui smoke: " + ui_err)
			failed += 1

	if only.is_empty() or only.has("layout"):
		await process_frame
		var t1 := Time.get_ticks_usec()
		var lnotes: Array = []
		var lay_err: String = await LayoutCheck.run(self, lnotes)
		var lms := (Time.get_ticks_usec() - t1) / 1000.0
		if lay_err == "":
			print("PASS     layout: %s in %.0f ms" % ["; ".join(lnotes), lms])
			passed += 1
		else:
			print("FAIL     layout: " + lay_err)
			failed += 1

	print("%d passed, %d failed, %d pending" % [passed, failed, pending])
	quit(1 if failed > 0 else 0)


func _only_filter() -> PackedStringArray:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			return arg.trim_prefix("--only=").split(",", false)
	return PackedStringArray()


# ── Step 1: data loading ───────────────────────────────────────────────────

func _check_data() -> String:
	GameData.reload()
	if GameData.constants().is_empty():
		return "constants.json did not load"
	for key in ["BANDS", "LOCATIONS", "LOCATION_WEIGHTS", "GEAR_SLOTS", "ARMOR_SLOTS", "QUALITY_BONUS"]:
		if not GameData.constants().has(key):
			return "constants.json has no %s" % key
	if GameData.all_items().is_empty():
		return "items.json did not load"
	if GameData.items().size() != GameData.all_items().size():
		return "items.json has duplicate ids"
	if GameData.warrior_ids().is_empty():
		return "warriors.json did not load"
	if GameData.materials().is_empty():
		return "materials.json did not load"
	if GameData.tactic_options().is_empty() or GameData.default_tactics().is_empty():
		return "tactics.json did not load"
	if GameData.synergy_defs().is_empty():
		return "synergies.json did not load"
	var cultures := {}
	for id in GameData.warrior_ids():
		cultures[GameData.warrior(id)["culture"]] = true
	cultures["relic"] = true # relics belong to every warrior
	for it in GameData.all_items():
		if not cultures.has(it["culture"]):
			return "item %s has unknown culture %s" % [it["id"], it["culture"]]
		if it["kind"] == "armor" and not GameData.materials().has(it.get("material", "")):
			return "armor %s has unknown material %s" % [it["id"], it.get("material")]
	return ""


func _data_summary() -> String:
	return "%d items, %d warriors (%s), %d materials, %d synergies" % [
		GameData.all_items().size(),
		GameData.warrior_ids().size(),
		", ".join(GameData.warrior_ids()),
		GameData.materials().size(),
		GameData.synergy_defs().size(),
	]


# ── Step 1: Rng ─────────────────────────────────────────────────────────────

## {seed, hash, u32[24], helpers}. helpers come from a fresh rng on the seed.
func _suite_rng(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		var seed_value = c["seed"]

		var rng := Rng.new(seed_value)
		var u32: Array = []
		for _n in c["u32"].size():
			u32.append(int(rng.next() * 4294967296.0))

		var h := Rng.new(seed_value)
		var helpers := {"range": [], "int": [], "chance": [], "pick": [], "weighted": []}
		for _n in 6:
			helpers["range"].append(h.range_f(0.8, 1.2))
		for _n in 6:
			helpers["int"].append(h.int_range(0, 10))
		for _n in 6:
			helpers["chance"].append(h.chance(0.3))
		for _n in 6:
			helpers["pick"].append(h.pick(["p", "q", "r", "s"]))
		for _n in 6:
			helpers["weighted"].append(h.weighted([["w1", 1], ["w2", 1.4], ["w3", 0.5]]))

		var actual := {
			"seed": seed_value,
			"hash": Rng.hash_seed(Rng.seed_string(seed_value)),
			"u32": u32,
			"helpers": helpers,
		}
		var err := GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
		if rng.draws != u32.size() or h.draws != 30:
			return "%s[%d]: draw count %d/%d, expected %d/30" % [stem, i, rng.draws, h.draws, u32.size()]
	return ""


# ── Step 2: fighters ────────────────────────────────────────────────────────

## {build, totalWeight, buildValue, synergyStatus[{id, have, need, active, tier, tiers, effect, mods}], fighter}
func _suite_fighters(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		var build: Dictionary = c["build"]
		var status: Array = []
		for s in Fighter.build_synergies(build):
			status.append({"id": s["id"], "have": s["have"], "need": s["need"], "active": s["active"], "tier": s["tier"],
				"tiers": s["tiers"], "effect": s["effect"], "mods": s["mods"]})
		var f := Fighter.derive(build)
		if f == null:
			return "%s[%d]: derive returned null" % [stem, i]
		var actual := {
			"build": build,
			"totalWeight": Fighter.total_weight(build),
			"buildValue": Matchup.build_value(build),
			"synergyStatus": status,
			"fighter": _summarize_fighter(f),
		}
		var err := GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
	return ""


## Same shape as summarizeFighter in tools/export-godot.js.
func _summarize_fighter(f: Fighter) -> Dictionary:
	var weapons: Array = []
	for w in f.weapons:
		weapons.append({"id": w["id"], "q": w["q"], "accuracy": w["accuracy"], "attacks": w["attacks"], "ammo": w.get("ammo")})
	var armor := {}
	for slot in f.armor:
		var a: Dictionary = f.armor[slot]
		armor[slot] = {"id": a["item"]["id"], "q": a["q"], "material": a["item"]["material"], "coverage": a["coverage"]}
	var shield = null
	if f.shield != null:
		shield = {"id": f.shield["item"]["id"], "q": f.shield["q"], "block": f.shield["block"]}
	return {
		"name": f.name,
		"weapons": weapons,
		"armor": armor,
		"shield": shield,
		"weight": f.weight,
		"mods": f.mods,
		"synergies": Array(f.synergies),
		"tactics": f.tactics,
		"staminaMax": f.stamina_max,
		"weightMult": f.weight_mult,
		"baseMobility": f.base_mobility,
	}


# ── Mid-fight states (formulas.json, decisions.json) ────────────────────────

## GODOT_PORT.md 7, "Combatant state": the fighters as createFight makes them
## (each with what the other's battle order does to it), then the case's live
## state applied verbatim. Returns {a, b}.
func _materialize(state: Dictionary) -> Dictionary:
	var out := {}
	# As JS materialize: a fight's combatants (orders' foe mods, a horse).
	var fight := Combat.create_fight(state["builds"]["a"], state["builds"]["b"], "state")
	for side in ["a", "b"]:
		var c: Combatant = fight.a if side == "a" else fight.b
		var o: Dictionary = state[side]
		c.stamina = o["stamina"]
		c.wounds = o["wounds"].duplicate(true)
		c.ammo = o["ammo"].duplicate(true)
		c.loaded = o["loaded"].duplicate(true)
		c.edge = o["edge"].duplicate(true)
		c.shield_fouled = o["shieldFouled"]
		c.prev_action = o["prevAction"]
		c.habits = o["habits"].duplicate(true)
		c.stun_next = o["stunNext"]
		c.ready = c.weapon_by_id(o["ready"])
		if o["ready"] != null and c.ready == null:
			push_error("state ready weapon %s not found" % o["ready"])
		out[side] = c
	return out


# ── Step 3: formulas ────────────────────────────────────────────────────────

## {state, a, b, pair}; a = side a's formulas against b, b the reverse.
func _suite_formulas(cases: Array, meta: Dictionary, stem: String) -> String:
	var def_actions: Array = meta["defActions"]
	for i in cases.size():
		var c: Dictionary = cases[i]
		var s := _materialize(c["state"])
		var a: Combatant = s["a"]
		var b: Combatant = s["b"]
		var actual := {
			"state": c["state"],
			"a": _side_formulas(a, b, def_actions),
			"b": _side_formulas(b, a, def_actions),
			"pair": {
				"pursuitAB": Formulas.pursuit_chance(a, b),
				"pursuitBA": Formulas.pursuit_chance(b, a),
				"escapeAB": Formulas.escape_chance(a, b),
				"escapeBA": Formulas.escape_chance(b, a),
			},
		}
		var err := GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
	return ""


## Same shape as sideFormulas in tools/export-godot.js.
func _side_formulas(me: Combatant, opp: Combatant, def_actions: Array) -> Dictionary:
	var best_weapon: Array = []
	for band in 4:
		var r = Formulas.best_weapon(me, opp, band)
		best_weapon.append(null if r == null else [r["w"]["id"], r["exp"]])
	var weapons: Array = []
	for w in me.f.weapons:
		var bands: Array = []
		for band in 4:
			if Formulas.weapon_eff(w, band) <= 0:
				bands.append(null)
				continue
			var acc: Array = [Formulas.accuracy(me, w, band, null)]
			var best_attack: Array = []
			for loc in Formulas.LOCATIONS:
				acc.append(Formulas.accuracy(me, w, band, loc))
				var ba := Formulas.best_attack(me, opp, w, loc)
				best_attack.append([ba["attack"]["type"], ba["exp"]])
			var opp_def: Array = []
			var expected: Array = []
			for act in def_actions:
				opp_def.append(Formulas.action_defense_for(opp, w, band, act))
				expected.append([
					Formulas.expected_damage(me, opp, w, band, act, Formulas.UNSET, false),
					Formulas.expected_damage(me, opp, w, band, act, Formulas.UNSET, true),
				])
			var vs_guard: Array = [Formulas.expected_damage(me, opp, w, band, "guard", null)]
			for r in opp.f.weapons:
				vs_guard.append(Formulas.expected_damage(me, opp, w, band, "guard", r))
			bands.append({
				"eff": Formulas.weapon_eff(w, band),
				"canUse": Formulas.can_use(me, w, band),
				"accuracy": acc,
				"bestAttack": best_attack,
				"oppActionDefense": opp_def,
				"expected": expected,
				"expectedVsGuardHolding": vs_guard,
			})
		weapons.append({
			"id": w["id"],
			"attackCost": Formulas.attack_cost(me, w),
			"gapChance": Formulas.gap_chance(me, w),
			"bands": bands,
		})
	return {
		"passiveDefense": Formulas.passive_defense(me),
		"mobility": Formulas.mobility(me),
		"stepChance": Formulas.step_chance(me),
		"moveCost": Formulas.move_cost(me),
		"powerMult": Formulas.power_mult(me),
		"exhausted": Formulas.is_exhausted(me),
		"shieldUsableEmptyHand": Formulas.shield_usable(me, null),
		"shieldUsableReady": Formulas.shield_usable(me),
		"bestWeapon": best_weapon,
		"weapons": weapons,
	}


# ── Step 4: AI ──────────────────────────────────────────────────────────────

## {state, decisions[{band, side, seed, type, weapon, ready, couldAttack}]}
## Each decision is decide(me, opp, band, Rng.new(seed)) on the same state.
func _suite_decisions(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		var s := _materialize(c["state"])
		var decisions: Array = []
		for d in c["decisions"]:
			var side: String = d["side"]
			var me: Combatant = s[side]
			var opp: Combatant = s["b" if side == "a" else "a"]
			var band := int(d["band"])
			var act := AI.decide(me, opp, band, Rng.new(d["seed"]))
			var weapon = act.get("weapon")
			var ready = act.get("ready")
			var got := {
				"band": band, "side": side, "seed": d["seed"], "type": act["type"],
				"weapon": null if weapon == null else weapon["id"],
				"ready": null if ready == null else ready["id"],
			}
			# A polearm braced against a charge (AI._brace_for) has none, as in JS.
			if act.has("couldAttack"):
				got["couldAttack"] = act["couldAttack"]
			got["closer"] = act.get("closer")
			decisions.append(got)
		var err := GoldenCompare.compare(c, {"state": c["state"], "decisions": decisions}, "%s[%d]" % [stem, i])
		if err != "":
			return err
	return ""


# ── Step 5: combat ──────────────────────────────────────────────────────────

## {seed, opts, builds, result, trace[{t, band, draws, a, b}], events}
func _suite_fights(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		var builds: Dictionary = c["builds"]
		var fight := Combat.create_fight(builds["a"], builds["b"], c["seed"], c["opts"])
		var trace: Array = []
		while not fight.over:
			Combat.step_fight(fight)
			trace.append({"t": fight.t, "band": fight.band, "draws": fight.rng.draws,
				"a": _side_state(fight.a), "b": _side_state(fight.b)})
		var path := "%s[%d]" % [stem, i]
		# Trace first, so a divergence is reported at the first tick it shows
		# (draws and per-tick state), not at the outcome it causes.
		if TRACE_NESTED_IS_FINAL:
			var e := GoldenCompare.compare(_strip_nested(c["trace"]), _strip_nested(trace), path + ".trace")
			if e != "":
				return e
			if not trace.is_empty():
				var last: Dictionary = trace[trace.size() - 1]
				for entry in trace:
					for side in ["a", "b"]:
						for k in TRACE_NESTED_KEYS:
							entry[side][k] = last[side][k]
		var result := Combat.fight_result(fight)
		var events: Array = result["events"]
		result.erase("events")
		result.erase("builds")
		var actual := {"seed": c["seed"], "opts": c["opts"], "builds": builds, "result": result, "trace": trace, "events": events}
		for key in ["trace", "events"]:
			var e := GoldenCompare.compare(c[key], actual[key], "%s.%s" % [path, key])
			if e != "":
				return e
		var err := GoldenCompare.compare(c, actual, path)
		if err != "":
			return err
	return ""


## Trace entries without the nested fields (see TRACE_NESTED_IS_FINAL).
func _strip_nested(trace: Array) -> Array:
	var out: Array = []
	for entry in trace:
		var e: Dictionary = entry.duplicate()
		for side in ["a", "b"]:
			var sd: Dictionary = entry[side].duplicate()
			for k in TRACE_NESTED_KEYS:
				sd.erase(k)
			e[side] = sd
		out.append(e)
	return out


## Same shape as sideState in tools/export-godot.js, copied per tick.
func _side_state(c: Combatant) -> Dictionary:
	var weapon = c.action.get("weapon")
	var out := {
		"act": c.action["type"],
		"weapon": null if weapon == null else weapon["id"],
		"ready": null if c.ready == null else c.ready["id"],
		"couldAttack": bool(c.action.get("couldAttack", false)),
		"blood": c.blood,
		"stamina": c.stamina,
		"tactics": c.tactics.duplicate(),
		"switched": c.switched,
		"hurt": c.hurt.duplicate(true),
		"wounds": c.wounds.duplicate(true),
		"ammo": c.ammo.duplicate(true),
		"loaded": c.loaded.duplicate(true),
		"reloadLeft": c.reload_left.duplicate(true),
		"edge": c.edge.duplicate(true),
		"shieldFouled": c.shield_fouled,
		"firstStrikeUsed": c.first_strike_used,
		"mounted": c.mount != null,
		"stunNext": c.stun_next,
		"wear": c.wear.duplicate(),
		"proofLeft": c.proof_left.duplicate(),
		"bleedRate": c.bleed_rate,
		"habits": c.habits.duplicate(true),
		"dead": c.dead,
		"deathCause": c.death_cause,
	}
	# No giving ground (the holmgang): the farthest range they can stand at.
	if c.min_band >= 0:
		out["minBand"] = c.min_band
	# Where shields wear out (the holmgang): how many are left, and the wear.
	if c.shields >= 0:
		out["shields"] = c.shields
		out["shieldWear"] = c.shield_wear
	# The crowd (the munus): its favor, and whether it was last told to be with them.
	if c.favor >= 0:
		out["favor"] = c.favor
		out["crowdWith"] = c.crowd_with
	return out


## {seed, builds, winner, method, ticks, ticksAt, final}
func _suite_fight_summaries(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		var builds: Dictionary = c["builds"]
		var r := Combat.simulate_fight(builds["a"], builds["b"], c["seed"])
		var actual := {"seed": c["seed"], "builds": builds, "winner": r["winner"], "method": r["method"],
			"ticks": r["ticks"], "ticksAt": r["ticksAt"], "final": r["final"]}
		var err := GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
	return ""


# ── Step 6: run economy and bots ────────────────────────────────────────────

## meta {rules, legacyTier, streakBonus, migrations, interest, possibleSynergies}; cases by kind:
## draft, opponent, script {warriorId, seed, initial, steps[{op, result, run}]}.
func _suite_runs(cases: Array, meta: Dictionary, stem: String) -> String:
	var legacy_tier: Array = []
	for r in 10:
		legacy_tier.append(Run.legacy_tier(r + 1))
	var streak: Array = []
	for s in 13:
		streak.append(Run.streak_bonus(s - 6))
	var migrations: Array = []
	for m in meta["migrations"]:
		migrations.append({"before": m["before"], "after": Run.migrate(m["before"].duplicate(true))})
	var interest: Array = []
	for g in 25:
		interest.append(Run.interest_for(g))
	var possible := {}
	for w in GameData.warrior_ids():
		possible[w] = Synergies.synergies_for(w, GameData.warrior(w)["culture"]).map(func(s): return s["id"])
	var picks := {}
	for w in GameData.warrior_ids():
		picks[w] = Run.champions_for_run({"seed": "golden:champs:%s" % w, "warriorId": w})
	var fights: Array = []
	for r in 16:
		fights.append(Lobby.rival_fights(r + 1))
	var meta_actual := {"about": meta["about"], "rules": Run.RULES, "legacyTier": legacy_tier, "streakBonus": streak,
		"migrations": migrations, "interest": interest, "possibleSynergies": possible, "championPicks": picks,
		"rivalFights": fights}
	var err := GoldenCompare.compare(meta, meta_actual, stem + ".meta")
	if err != "":
		return err

	for i in cases.size():
		var c: Dictionary = cases[i]
		var actual: Dictionary
		match c["kind"]:
			"draft":
				var foe = c["foe"]
				var d := Bot.draft_run(c["warriorId"], int(c["rounds"]), c["seed"], c["personality"], foe)
				actual = {"kind": "draft", "warriorId": c["warriorId"], "rounds": c["rounds"], "seed": c["seed"],
					"personality": c["personality"], "foe": foe, "build": Run.to_build(d), "gold": d["gold"]}
			"opponent":
				actual = {"kind": "opponent", "seed": c["seed"], "round": c["round"], "foe": c["foe"]}
				actual.merge(Bot.opponent_for(c["seed"], int(c["round"]), c["foe"]))
			"champion":
				actual = {"kind": "champion", "seed": c["seed"], "round": c["round"], "champ": c["champ"],
					"opponent": Bot.champion_opponent(c["seed"], int(c["round"]), c["champ"])}
			"script":
				actual = _replay_script(c)
			"lobby":
				actual = _replay_lobby(c)
			"unlockDraft":
				actual = _replay_unlock_draft(c)
			"profile":
				actual = _replay_profile(c)
			"profileMigration":
				actual = {"kind": "profileMigration", "saved": c["saved"], "migrated": Unlocks.migrate_profile(c["saved"])}
			"achievements":
				actual = _replay_achievements(c)
			"heroicRun":
				actual = _replay_heroic(c)
			"mutatorRun":
				actual = _replay_mutator(c)
			"rivalStyle":
				var srun := Bot.draft_run(c["warriorId"], int(c["rounds"]), c["seed"], GameData.rival_styles()[c["style"]]["personality"], "viking", null, c["style"])
				actual = {"kind": "rivalStyle", "style": c["style"], "rounds": c["rounds"], "seed": c["seed"], "warriorId": c["warriorId"],
					"build": Run.to_build(srun), "gold": srun["gold"]}
			"nemesisDraft":
				actual = _replay_nemesis(c)
			"scenario":
				var scn = Scenario.by_id(c["id"])
				var other := {}
				for slot in scn["choices"]:
					other[slot] = scn["choices"][slot][-1]
				var odd := other.duplicate()
				odd["head"] = "nope"
				odd[scn["choices"].keys()[0]] = "nope"
				var tac := {"range": "hold", "target": "legs", "tempo": "patient", "bogus": 1}
				var sfights: Array = []
				for fi in scn["fights"].size():
					var brief := func(r: Dictionary) -> Dictionary:
						return {"winner": r["result"]["winner"], "method": r["result"]["method"], "ticks": r["result"]["ticks"],
							"final": r["result"]["final"], "entry": r["entry"],
							"events": r["result"]["events"].filter(func(e): return e["type"] != "tick").slice(0, 10)}
					sfights.append({"you": Scenario.build(scn, other, tac), "foe": Scenario.foe_build(scn, fi),
						"plain": brief.call(Scenario.fight(scn, fi, Scenario.default_picks(scn), {}, 0, {"a": "You", "b": "Foe"})),
						"retry": brief.call(Scenario.fight(scn, fi, odd, tac, 3))})
				var sstars: Array = []
				for s in c["stars"]:
					sstars.append({"log": s["log"], "stars": Scenario.stars(scn, s["log"])})
				actual = {"kind": "scenario", "id": c["id"], "fights": sfights, "stars": sstars}
			"altKit":
				var kruns: Array = []
				for mut in [null, "veterans", "missiles"]:
					kruns.append(Run.create_run(c["warriorId"], c["seed"], null, 0, mut, "alt"))
				var drafted = null
				if c["drafted"] != null:
					var kd := Lobby.create_draft("%s:draft" % c["seed"], null)
					Lobby.pick(kd, Lobby.pickable(kd)[0])
					kd["kit"] = "alt"
					drafted = Lobby.start_run(kd)
				var kbot := Run.to_build(Bot.draft_run(c["warriorId"], 4, "%s:bot" % c["seed"], "smart", "viking", null, null, "alt"))
				actual = {"kind": "altKit", "warriorId": c["warriorId"], "seed": c["seed"], "runs": kruns, "drafted": drafted, "bot": kbot}
			"standDays":
				var swarriors: Array = []
				for d in c["warriors"]:
					swarriors.append({"date": d["date"], "warriorId": LastStand.stand_warrior(d["date"])})
				var sramp: Array = []
				for si in range(24):
					sramp.append(LastStand.foe_round(si))
				var sfoes: Array = []
				for f in c["foes"]:
					sfoes.append({"seed": f["seed"], "i": f["i"], "foe": LastStand.stand_foe(f["seed"], int(f["i"]))})
				actual = {"kind": "standDays", "warriors": swarriors, "ramp": sramp, "foes": sfoes}
			"stand":
				var st := LastStand.create_stand(c["date"], "" if c["warriorId"] == null else c["warriorId"])
				var sstart: Dictionary = st.duplicate(true)
				LastStand.set_tactic(st, "range", "press")
				var ssteps: Array = []
				while st["status"] != "over":
					if st["status"] == "spoils":
						var soffer: Array = st["offer"]
						if st["history"].size() % 2:
							LastStand.leave(st)
						else:
							LastStand.take(st, soffer.size() - 1)
						ssteps.append({"offer": soffer, "loadout": st["loadout"].duplicate(true)})
					else:
						var sbuild := LastStand.stand_build(st)
						var sres: Dictionary = LastStand.fight(st)["result"]
						ssteps.append({"build": sbuild, "winner": sres["winner"], "method": sres["method"], "ticks": sres["ticks"], "final": sres["final"]["a"],
							"after": {"blood": st["blood"], "wounds": st["wounds"].duplicate(), "beaten": st["beaten"], "status": st["status"]}})
				actual = {"kind": "stand", "date": c["date"], "warriorId": c["warriorId"], "start": sstart, "steps": ssteps, "end": st}
			"duoOffers":
				var offers: Array = []
				for o in c["offers"]:
					offers.append({"seed": o["seed"], "unlocked": o["unlocked"], "offer": Duo.duo_offer(o["seed"], o["unlocked"])})
				actual = {"kind": "duoOffers", "offers": offers}
			"duoRun":
				var drun := Duo.create_duo_run(c["you"], c["partner"], c["seed"])
				var dstart: Dictionary = drun.duplicate(true)
				var drounds: Array = []
				var di := 0
				while drun["status"] == "shopping" and di < 30:
					var face := (di + int(c["seed"].substr(c["seed"].length() - 1))) % 2
					var gslot := ""
					for y in ["dagger", "ranged", "main", "shield"]:
						if gslot == "" and drun["loadout"].get(y) != null:
							gslot = y
					var gift = null
					if di % 3 == 0:
						gift = Run.gift_gold(drun, mini(2, int(drun["gold"])))["ok"]
					elif di % 3 == 1:
						gift = Run.gift_slot(drun, gslot)["ok"]
					var dpair := Duo.pair_for(drun)
					var dpartner := Duo.partner_of(drun)
					var choose := Duo.can_choose(drun)
					var played := Duo.play_duo_round(drun, face)
					var dfights: Array = []
					for f in played["fights"]:
						var fr: Dictionary = f["result"]
						dfights.append({"who": f["who"], "seed": f["seed"], "opponent": f["opponent"]["warriorId"], "outcome": f["outcome"],
							"winner": fr["winner"], "method": fr["method"], "ticks": fr["ticks"], "final": fr["final"],
							"blood": [Duo.blood_left(fr, "a"), Duo.blood_left(fr, "b")]})
					drounds.append({"face": face, "gift": gift, "canChoose": choose, "pair": dpair, "partner": dpartner, "team": played["team"], "fights": dfights,
						"after": {"round": drun["round"], "lives": drun["lives"], "wins": drun["wins"], "losses": drun["losses"], "gold": drun["gold"],
							"status": drun["status"], "history": drun["history"][drun["history"].size() - 1]}})
					di += 1
				actual = {"kind": "duoRun", "you": c["you"], "partner": c["partner"], "seed": c["seed"], "start": dstart, "rounds": drounds, "end": drun}
			"duoRelay":
				var rrun := Duo.create_duo_run(c["you"], c["partner"], c["seed"], null, true)
				var rrounds: Array = []
				var ri := 0
				var rk := int(c["seed"].substr(c["seed"].length() - 1))
				while rrun["status"] == "shopping" and ri < 30:
					var rface := (ri + rk) % 2
					var rchoose := Duo.can_choose(rrun)
					var rplayed := Duo.play_relay_round(rrun, rface)
					var rfights: Array = []
					for f in rplayed["fights"]:
						var fr: Dictionary = f["result"]
						rfights.append({"who": f["who"], "seed": f["seed"], "opponent": f["opponent"]["warriorId"], "outcome": f["outcome"],
							"winner": fr["winner"], "method": fr["method"], "ticks": fr["ticks"], "final": fr["final"],
							"carried": [{"blood": f["build"].get("blood"), "wounds": f["build"].get("wounds")},
								{"blood": f["opponent"]["build"].get("blood"), "wounds": f["opponent"]["build"].get("wounds")}]})
					rrounds.append({"face": rface, "canChoose": rchoose, "team": rplayed["team"], "fights": rfights,
						"after": {"round": rrun["round"], "lives": rrun["lives"], "wins": rrun["wins"], "gold": rrun["gold"],
							"status": rrun["status"], "history": rrun["history"][rrun["history"].size() - 1]}})
					ri += 1
				actual = {"kind": "duoRelay", "you": c["you"], "partner": c["partner"], "seed": c["seed"], "rounds": rrounds, "end": rrun}
			"duoLobby":
				var lb: Dictionary = c["lobby"]
				var lmeet: Array = []
				for round in range(1, 15):
					var lduels: Array = []
					for tm in 4:
						for face in [0, 1]:
							var l1 := lb.duplicate(true)
							l1["seat"] = "s1"
							lduels.append(Duo.lobby_duels(l1, c["seed"], round, tm, face))
					var mt = Duo.team_meetings(lb, round)
					if mt != null:
						# JSON keys are strings, as in the fixture.
						var sp := {}
						var sh := {}
						for k in mt["pairs"]:
							sp[str(k)] = mt["pairs"][k]
							sh[str(k)] = mt["home"][k]
						mt = {"pairs": sp, "home": sh}
					lmeet.append({"round": round, "meetings": mt, "duels": lduels})
				var lruns := {}
				for x in c["players"]:
					var lx := lb.duplicate(true)
					lx["seat"] = x
					lruns[x] = Duo.create_lobby_run(lb["picks"][x], c["seed"], lx)
				var lrounds: Array = []
				for rc in c["rounds"]:
					var round := int(rc["round"])
					var per := {}
					for x in rc["runs"]:
						if not lruns[x]["discoveries"].is_empty() and lruns[x]["discoveries"][0].get("reason") == "gift":
							Run.pick_discovery(lruns[x], 0)
						for bi in int(Run.RULES["shopSize"]):
							Run.buy(lruns[x], bi)
						if x == "s4":
							if round % 2 == 1:
								Run.gift_gold(lruns["s4"], mini(2, int(lruns["s4"]["gold"])))
							else:
								var gs4 := ""
								for y in ["dagger", "ranged", "main", "shield"]:
									if gs4 == "" and lruns["s4"]["loadout"].get(y) != null:
										gs4 = y
								Run.gift_slot(lruns["s4"], gs4)
					for x in rc["runs"]:
						var lr: Dictionary = lruns[x]
						var ghost: Dictionary = rc["runs"][x]["ghost"]
						var gs: Dictionary = lr.get("ghosts", {})
						gs[str(round)] = ghost
						lr["ghosts"] = gs
						var bought := Run.to_build(lr)
						var lp := Duo.play_lobby_round(lr)
						var lf: Array = []
						for f in lp["fights"]:
							lf.append({"who": f["who"], "seat": f["seat"], "against": f["opponent"].get("seat"), "side": f["opponent"]["side"], "seed": f["seed"],
								"winner": f["result"]["winner"], "ticks": f["result"]["ticks"], "final": f["result"]["final"]})
						per[x] = {"ghost": ghost, "bought": bought, "team": lp["team"], "fights": lf,
							"after": {"lives": lr["lives"], "wins": lr["wins"], "gold": lr["gold"], "status": lr["status"], "discoveries": lr["discoveries"], "gifts": lr.get("gifts")}}
					lrounds.append({"round": round, "runs": per})
				var l3 := lb.duplicate(true)
				l3["seat"] = "s3"
				var fin := Duo.create_lobby_run(lb["picks"]["s3"], "%s:final" % c["seed"], l3)
				fin["round"] = 12
				fin["wins"] = int(Run.RULES["winsToFinish"])
				var fstart: Dictionary = fin.duplicate(true)
				var fp := Duo.play_lobby_round(fin)
				actual = {"kind": "duoLobby", "seed": c["seed"], "lobby": lb, "players": c["players"], "meetings": lmeet, "rounds": lrounds,
					"final": {"start": fstart, "team": fp["team"], "opponents": fp["fights"].map(func(f): return f["opponent"]["warriorId"]), "end": fin}}
			"playOn":
				var t := PlayOn.play_on(c["run"])
				for rr in t["rounds"]:
					for f in rr["fights"]:
						if f.has("fight"):
							var fi: Dictionary = f["fight"]
							f.erase("fight")
							f.merge({"seed": fi["seed"], "arena": fi["arena"], "custom": fi.get("custom"), "aWarrior": fi["a"]["warriorId"], "bBuild": fi["b"]["warriorId"]})
				actual = {"kind": "playOn", "run": c["run"], "table": t}
			"dailyMutators":
				var days: Array = []
				for d in c["days"]:
					days.append({"date": d["date"], "mutator": Run.daily_mutator(d["date"])})
				actual = {"kind": "dailyMutators", "days": days}
			"heroicCrowns":
				var prof := Unlocks.create_profile()
				var crowns: Array = []
				for cr in c["crowns"]:
					crowns.append({"run": cr["run"], "unlocked": Unlocks.record_crown(prof, cr["run"]), "heroic": Unlocks.heroic_of(prof)})
				var m: Dictionary = prof.duplicate(true)
				m["heroic"] = 42
				actual = {"kind": "heroicCrowns", "crowns": crowns, "profile": prof, "migrated": Unlocks.migrate_profile(m)}
			"ghost":
				var opp := Bot.opponent_for_run(c["run"])
				var gr: Dictionary = c["run"]
				var r := Bot.fight_opponent(Run.to_build(gr), opp, "%s:fight:%d" % [gr["seed"], int(gr["round"])],
					Arena.fight_rules_for_run(gr).merged({"names": {"a": "Mine", "b": "Theirs"}}))
				var evs: Array = r["events"].filter(func(e): return e["type"] != "tick").slice(0, 12)
				actual = {"kind": "ghost", "run": c["run"], "opponent": opp, "fight": {"winner": r["winner"], "method": r["method"],
					"ticks": r["ticks"], "names": r["names"], "final": r["final"], "builds": r["builds"], "events": evs}}
			"gear":
				var run := {"warriorId": c["warriorId"], "loadout": c["loadout"]}
				var s := GearValue.strength(c["loadout"], c["warriorId"])
				var gains: Array = []
				for g in c["gains"]:
					gains.append({"slot": g["slot"], "entry": g["entry"], "gain": GearValue.gear_gain(run, g["slot"], g["entry"])})
				actual = {"kind": "gear", "warriorId": c["warriorId"], "gold": c["gold"], "loadout": c["loadout"],
					"strength": {"dealt": s[0], "taken": s[1]}, "gains": gains}
			_:
				return "%s[%d]: unknown kind %s" % [stem, i, c["kind"]]
		err = GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
	return ""


## A draft for a part-recruited roster (export-godot.js unlockCases).
func _replay_unlock_draft(c: Dictionary) -> Dictionary:
	var draft := Lobby.create_draft(c["seed"], c["unlocked"])
	var created := draft.duplicate(true)
	var pickable := Lobby.pickable(draft)
	var ops: Array = []
	for op in c["ops"]:
		ops.append({"pick": op["pick"], "result": Lobby.pick(draft, op["pick"])})
	return {"kind": "unlockDraft", "seed": c["seed"], "unlocked": c["unlocked"], "created": created,
		"pickable": pickable, "ops": ops, "draft": draft}


## A profile through a series of fights (export-godot.js unlockCases).
func _replay_profile(c: Dictionary) -> Dictionary:
	var profile := Unlocks.create_profile()
	var created := profile.duplicate(true)
	var out: Array = []
	for i in c["fights"].size():
		var f: Dictionary = c["fights"][i]
		var res = Unlocks.record_fight(profile, f["opponent"], f["outcome"], null if i % 3 == 0 else "golden:unlock-run:%d" % i)
		out.append({"opponent": f["opponent"], "outcome": f["outcome"], "result": res, "profile": profile.duplicate(true),
			"progress": Unlocks.recruit_progress(profile, "inca" if f["opponent"] == "bogus" else f["opponent"])})
	return {"kind": "profile", "created": created, "fights": out, "locked": Unlocks.locked_ids(profile)}


## One achievement check (export-godot.js achievementCases).
func _replay_achievements(c: Dictionary) -> Dictionary:
	var profile: Dictionary = c["profile"].duplicate(true)
	var run: Dictionary = c["run"].duplicate(true)
	var earned := Achievements.check(profile, run, c["fight"])
	var progress := {}
	for id in c["progress"]:
		progress[id] = Achievements.progress(profile, id)
	return {"kind": "achievements", "profile": c["profile"], "run": c["run"], "fight": c["fight"], "earned": earned,
		"after": profile, "progress": progress}


## The warrior draft, replayed the way export-godot.js lobbyCases records it.
func _replay_lobby(c: Dictionary) -> Dictionary:
	var draft := Lobby.create_draft(c["seed"])
	var created := draft.duplicate(true)
	var available := Lobby.available(draft)
	var ops: Array = []
	for op in c["ops"]:
		ops.append({"pick": op["pick"], "result": Lobby.pick(draft, op["pick"])})
	var run := Lobby.start_run(draft)
	var start := run.duplicate(true)
	var opponents: Array = []
	for o in c["opponents"]:
		run["round"] = int(o["round"])
		run["wins"] = int(o["wins"])
		var opp := {"round": o["round"], "wins": o["wins"]}
		opp.merge(Bot.opponent_for_run(run))
		opponents.append(opp)
	var arenas: Array = []
	for r in 10:
		arenas.append(Arena.arena_for(c["seed"], r + 1))
	return {"kind": "lobby", "seed": c["seed"], "created": created, "available": available, "ops": ops,
		"draft": draft.duplicate(true), "lobby": Lobby.lobby_of(draft), "run": start, "opponents": opponents,
		"arenas": arenas}


func _replay_heroic(c: Dictionary) -> Dictionary:
	var draft := Lobby.create_draft(c["seed"], null)
	var k := ["golden:heroic:0", "golden:heroic:1", "golden:heroic:2", "golden:heroic:3", "golden:heroic:4", "golden:heroic:5"].find(c["seed"])
	Lobby.pick(draft, Lobby.pickable(draft)[k % 3])
	draft["heroic"] = c["level"]
	var run := Lobby.start_run(draft)
	var created := run.duplicate(true)
	var econ := {"reroll": Run.reroll_cost(run), "market": Run.market_price(run), "interestMax": Run.interest_max(run), "interest": Run.interest_for(40, run)}
	var after := run.duplicate(true)
	after["gold"] = 23
	Run.next_round(after)
	var opponents: Array = []
	for rw in [[1, 0], [4, 0], [6, 0], [13, int(Run.RULES["winsToFinish"])]]:
		run["round"] = rw[0]
		run["wins"] = rw[1]
		var o := {"round": rw[0], "wins": rw[1]}
		o.merge(Bot.opponent_for_run(run))
		opponents.append(o)
	var loose := created.duplicate(true)
	loose["round"] = 3
	loose.erase("lobby")
	var lo := {"round": 3, "wins": 0, "lobby": false}
	lo.merge(Bot.opponent_for_run(loose))
	opponents.append(lo)
	return {"kind": "heroicRun", "level": c["level"], "seed": c["seed"], "draft": draft.duplicate(true), "run": created,
		"econ": econ, "next": after, "opponents": opponents}


## export-godot.js rivalCases' nemesis drafts, step for step.
func _replay_nemesis(c: Dictionary) -> Dictionary:
	var seed: String = c["seed"]
	var k := int(seed.get_slice(":", 2))
	var draft := Lobby.create_draft(seed, ["viking", "knight", "samurai", "spartan", "apache", "aztec"] if k == 2 else null, c["nemesis"])
	var before := draft.duplicate(true)
	Lobby.pick(draft, Lobby.pickable(draft)[0])
	if k == 2:
		draft["heroic"] = 5
	var run := Lobby.start_run(draft)
	run["ghosts"] = c["ghosts"]
	var opponents: Array = []
	for round in [1, 2, 3, 6, 7]:
		run["round"] = round
		var o := {"round": round}
		o.merge(Bot.opponent_for_run(run))
		opponents.append(o)
	return {"kind": "nemesisDraft", "seed": seed, "nemesis": c["nemesis"], "before": before, "draft": draft.duplicate(true),
		"lobby": run["lobby"], "ghosts": run["ghosts"], "opponents": opponents}


## export-godot.js mutatorCases, step for step.
func _replay_mutator(c: Dictionary) -> Dictionary:
	var seed: String = c["seed"]
	var k := int(seed.get_slice(":", 2))
	var draft := Lobby.create_draft(seed, null, null, c["mutator"])
	var left := Lobby.pickable(draft)
	Lobby.pick(draft, left[(k % 3) % left.size()])
	draft["mutator"] = c["mutator"]
	var run := Lobby.start_run(draft)
	var created := run.duplicate(true)
	var econ := {"interestMax": Run.interest_max(run), "interest": Run.interest_for(40, run), "relic": Run.relic_econ(run)}
	var shopper := run.duplicate(true)
	shopper["gold"] = 99
	for i in shopper["shop"].size():
		Run.buy(shopper, i)
	Run.upgrade_market(shopper)
	Run.upgrade_market(shopper)
	Run.reroll(shopper)
	var bought := shopper.duplicate(true)
	var after := run.duplicate(true)
	after["gold"] = 23
	Run.next_round(after, int(Run.relic_econ(after)["winGold"]))
	var arenas: Array = []
	for r in [1, 2, 3, 7]:
		arenas.append(Arena.arena_for(seed, r, c["mutator"]))
	var opponents: Array = []
	for rw in [[1, 0], [4, 0], [6, 0], [13, int(Run.RULES["winsToFinish"])]]:
		run["round"] = rw[0]
		run["wins"] = rw[1]
		var o := {"round": rw[0], "wins": rw[1]}
		o.merge(Bot.opponent_for_run(run))
		opponents.append(o)
	shopper["round"] = 6
	var fseed := "%s:fight" % seed
	var rules := Arena.fight_rules_for_run(shopper)
	var res := Combat.simulate_fight(Run.to_build(shopper), opponents[2]["build"], fseed, rules)
	var fight := {"seed": fseed}
	fight.merge(rules)
	fight.merge({"winner": res["winner"], "method": res["method"], "ticks": res["ticks"], "final": res["final"]})
	return {"kind": "mutatorRun", "mutator": c["mutator"], "seed": seed, "draft": draft.duplicate(true), "run": created, "econ": econ,
		"bought": bought, "next": after, "arenas": arenas, "opponents": opponents, "fight": fight}


func _replay_script(c: Dictionary) -> Dictionary:
	var run := Run.create_run(c["warriorId"], c["seed"])
	if c["initial"].has("log"):
		run["log"] = []
	var initial := run.duplicate(true)
	var steps: Array = []
	for s in c["steps"]:
		var op: Array = s["op"]
		var result = null
		match op[0]:
			"buy":
				result = Run.buy(run, int(op[1]))
			"undoBuy":
				result = Run.undo_buy(run)
			"reroll":
				result = Run.reroll(run)
			"sellSlot":
				result = Run.sell_slot(run, op[1])
			"sellPerk":
				result = Run.sell_perk(run, op[1])
			"setTactic":
				result = Run.set_tactic(run, op[1], op[2])
			"takeEvent":
				result = Run.take_event(run)
			"setSwitch":
				result = Run.set_switch(run, op[1], op[2])
			"upgradeMarket":
				result = Run.upgrade_market(run)
			"toggleFreeze":
				result = Run.toggle_freeze(run)
			"pickDiscovery":
				result = Run.pick_discovery(run, int(op[1]))
			"skipDiscovery":
				result = Run.skip_discovery(run)
			"sellRelic":
				result = Run.sell_relic(run, op[1])
			"setOrder":
				result = Run.set_order(run, op[1])
			"battleCry":
				result = Run.battle_cry(run, int(op[1]), op[2])
			"drill":
				result = Run.drill(run)
			"council":
				result = Run.council(run)
			"buySupply":
				result = Run.buy_supply(run, op[1])
			"dropSupply":
				result = Run.drop_supply(run, op[1])
			"recordResult":
				# [outcome, the build beaten or null, the fight's summary].
				Run.record_result(run, op[1], op[3] if op.size() > 3 else {}, op[2] if op.size() > 2 else null)
			_:
				push_error("unknown op %s" % op[0])
		steps.append({"op": op, "result": result, "run": run.duplicate(true)})
	return {"kind": "script", "warriorId": c["warriorId"], "seed": c["seed"], "initial": initial, "steps": steps}


# ── Step 7: matchups ────────────────────────────────────────────────────────

## {kind: drafted | iconic, a, b, opts, result {n, wins, draws, methods, avgTicks, killers}}
## Fight codes: the same code for each fight, the same fight from each code,
## and the same errors.
func _suite_replays(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		var at := "%s[%d]" % [stem, i]
		if c.get("kind") == "build":
			var err := _build_code_case(c, at)
			if err != "":
				return err
			continue
		if c.get("kind") == "debate":
			var err := _debate_code_case(c, at)
			if err != "":
				return err
			continue
		if c.get("kind") == "duel":
			var dd := Replay.duel_fight(c["codes"][0], c["codes"][1])
			var want := {"ok": c["ok"]}
			var got := {"ok": dd["ok"]}
			for k in ["fight", "sameRules", "error"]:
				if c.has(k):
					want[k] = c[k]
					got[k] = dd.get(k)
			var derr := GoldenCompare.compare(want, got, at)
			if derr != "":
				return derr
			continue
		var d := Replay.decode_fight(c["code"])
		if c["fight"] == null:
			if d["ok"] or d["error"] != c["error"]:
				return "%s: %s should fail with %s, got %s" % [at, GoldenCompare.fmt(c["code"]), c["error"], GoldenCompare.fmt(d)]
			continue
		if not d["ok"]:
			return "%s: %s" % [at, d["error"]]
		var err := GoldenCompare.compare({"fight": c["fight"], "sameRules": c["sameRules"]},
			{"fight": d["fight"], "sameRules": d["sameRules"]}, at)
		if err != "":
			return err
		if c["sameRules"] and not str(c["code"]).contains(" "):
			var code := Replay.encode_fight(c["fight"])
			if code != c["code"]:
				return "%s: encoded %s, expected %s" % [at, code, c["code"]]
	return ""


## A debate code (Replay.decode_debate / encode_debate), or one that fails.
func _debate_code_case(c: Dictionary, at: String) -> String:
	var d := Replay.decode_debate(c["code"])
	if c["debate"] == null:
		if d["ok"] or d["error"] != c["error"]:
			return "%s: %s should fail with %s, got %s" % [at, GoldenCompare.fmt(c["code"]), c["error"], GoldenCompare.fmt(d)]
		return ""
	if not d["ok"]:
		return "%s: %s" % [at, d["error"]]
	var err := GoldenCompare.compare({"debate": c["debate"], "sameRules": c["sameRules"]}, {"debate": d["debate"], "sameRules": d["sameRules"]}, at)
	if err != "":
		return err
	var code := Replay.encode_debate(c["debate"])
	if code != c["code"]:
		return "%s: encoded %s, expected %s" % [at, code, c["code"]]
	return ""


## A build code (Replay.decode_build / encode_build), or one that fails.
func _build_code_case(c: Dictionary, at: String) -> String:
	var d := Replay.decode_build(c["code"])
	if c["entry"] == null:
		if d["ok"] or d["error"] != c["error"]:
			return "%s: %s should fail with %s, got %s" % [at, GoldenCompare.fmt(c["code"]), c["error"], GoldenCompare.fmt(d)]
		return ""
	if not d["ok"]:
		return "%s: %s" % [at, d["error"]]
	var err := GoldenCompare.compare({"entry": c["entry"], "sameRules": c["sameRules"]}, {"entry": d["entry"], "sameRules": d["sameRules"]}, at)
	if err != "":
		return err
	var code := Replay.encode_build(c["entry"])
	if code != c["code"]:
		return "%s: encoded %s, expected %s" % [at, code, c["code"]]
	return ""


func _suite_matchups(cases: Array, _meta: Dictionary, stem: String) -> String:
	for i in cases.size():
		var c: Dictionary = cases[i]
		if c["kind"] == "debate":
			var derr := _debate_case(c, "%s[%d]" % [stem, i])
			if derr != "":
				return derr
			continue
		var r: Dictionary
		if c["kind"] == "drafted":
			r = Matchup.run_drafted_matchup(c["a"], c["b"], c["opts"])
		else:
			r = Matchup.run_matchup(Builds.iconic_build(c["a"]), Builds.iconic_build(c["b"]), c["opts"])
		var result := {}
		for k in ["n", "wins", "draws", "methods", "avgTicks", "killers"]:
			result[k] = r[k]
		var actual := {"kind": c["kind"], "a": c["a"], "b": c["b"], "opts": c["opts"], "result": result}
		var err := GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
		# The Lab runs the same job in per-frame slices: slicing must not matter.
		var job: MatchupJob
		if c["kind"] == "drafted":
			job = Matchup.drafted_job(c["a"], c["b"], c["opts"])
		else:
			job = Matchup.matchup_job(Builds.iconic_build(c["a"]), Builds.iconic_build(c["b"]), c["opts"])
		while not job.step(7):
			pass
		var sliced := job.result()
		for k in ["n", "wins", "draws", "methods", "avgTicks", "killers"]:
			err = GoldenCompare.compare(c["result"][k], sliced[k], "%s[%d](sliced).result.%s" % [stem, i, k])
			if err != "":
				return err
	return ""


## {kind: debate, spec, result (all but the sample), verdict}: run whole, and in slices.
func _debate_case(c: Dictionary, at: String) -> String:
	var r := Matchup.run_debate(c["spec"])
	if r.is_empty():
		return "%s: the debate did not run" % at
	r.erase("sample")
	var err := GoldenCompare.compare(c["result"], r, at + ".result")
	if err != "":
		return err
	err = GoldenCompare.compare(c["verdict"], Matchup.verdict(r), at + ".verdict")
	if err != "":
		return err
	var job := Matchup.debate_job(c["spec"])
	while not job.step(7):
		pass
	var sliced := job.result()
	sliced.erase("sample")
	return GoldenCompare.compare(c["result"], sliced, at + "(sliced).result")


# ── Step 8: player-facing text ──────────────────────────────────────────────

## kind "fight": {seed, log, breakdown} from fights.json's result + events for
## that seed (as tools/export-godot.js builds them). kind "item": {id, q, text}.
func _suite_text(cases: Array, _meta: Dictionary, stem: String) -> String:
	var fights := {}
	var fx = GameData.load_json_at(GOLDEN_DIR + "fights.json")
	for f in fx["cases"]:
		fights[f["seed"]] = f
	for i in cases.size():
		var c: Dictionary = cases[i]
		var actual: Dictionary
		if c["kind"] == "fight":
			var f = fights.get(c["seed"])
			if f == null:
				return "%s[%d]: no fights.json case with seed %s" % [stem, i, c["seed"]]
			var result: Dictionary = f["result"].duplicate()
			result["events"] = f["events"]
			actual = {"kind": "fight", "seed": c["seed"], "log": Report.format_log(result), "breakdown": Report.breakdown_lines(result)}
			# The game feeds Report the engine's own result (ints, typed
			# arrays), not parsed JSON: check that path end to end too.
			var live := Combat.simulate_fight(f["builds"]["a"], f["builds"]["b"], f["seed"], f["opts"])
			var live_text := {"kind": "fight", "seed": c["seed"], "log": Report.format_log(live), "breakdown": Report.breakdown_lines(live)}
			var live_err := GoldenCompare.compare(c, live_text, "%s[%d](live fight)" % [stem, i])
			if live_err != "":
				return live_err
		else:
			actual = {"kind": "item", "id": c["id"], "q": c["q"],
				"text": Describe.describe_item(GameData.item(c["id"]), int(c["q"]))}
		var err := GoldenCompare.compare(c, actual, "%s[%d]" % [stem, i])
		if err != "":
			return err
	return ""
