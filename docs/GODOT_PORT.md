# Porting Fight or Die to Godot

A briefing for whoever ports the game, human or Claude. It covers what the game is, how it got here, what to port in what order, the rules that keep the port exact, and how to prove it is exact.

The JS version in `src/` is the **reference implementation**. The port is correct when it reproduces the golden fixtures in `godot/tests/golden/`, which were generated from the JS engine. Read `README.md` for the game rules and `CLAUDE.md` for repo conventions.

---

## 1. Setup on the PC

1. Get the repo:
   ```sh
   git clone -b ccr-20137081-0xvzqn https://github.com/RCJLabs/Fight-or-Die.git
   cd Fight-or-Die
   git switch -c godot-port
   ```
   The repo is private, so git needs GitHub credentials. Git for Windows' credential manager or `gh auth login` both work. If cloning isn't possible, the handoff zip has the same files but no git history.
2. **Godot 4.3 or newer.** Check with `godot --version`. On Windows the executable is usually not on PATH. Use the `..._console.exe` build when running from a terminal, because the plain `.exe` doesn't print to the console.
3. **Node 20+, optional but recommended.** It runs the JS reference: `npm test`, `npm run sim`, `node tools/ai-lab.js`, and `npm run export:godot` to regenerate fixtures. With Node you can log JS internals next to Godot internals when a fixture disagrees. Without it, the committed fixtures are all you have.

## 2. What the game is

- **Concept:** a historical-warrior 1v1 **loadout auto-battler**.
  - Pick a warrior (Samurai, Knight, Viking, Legionary, Spartan, Jaguar Warrior).
  - Each round, buy weapons, armor and training from a shop and set tactics.
  - The fighter then duels a rival build on its own.
  - About 10 rounds, 5 lives.
  - The appeal is the "who would actually win" argument, settled by simulation.
- **Name:** "Fight or Die". Never use the *Deadliest Warrior* name, branding or look. The genre and the historical warriors are fair game.
- **Pillars:**
  - **Deterministic fights.** `(buildA, buildB, seed)` fully determines a fight. That makes replays, share links, and server-side validation of async PvP possible. The port must keep this.
  - **The player's only in-fight input is tactics** (range preference, target, tempo). Since they can't act during the fight, the **fight readout** (log plus breakdown) is how they learn why they lost. It's a core feature, not polish.
  - **Data-driven content.** Items live in data files. Every item has a historical `note`, and the notes flag the liberties taken.
  - **Cheap art.** About 5–8 poses per warrior, gear layered on like a paper doll, impact effects. Art is not started.
- **Targets:**
  - web (GitHub Pages)
  - Android via Google Play (previously planned as a TWA; Godot gives a native AAB)
- **Platform choice:** GDScript, not C#. When this was written C# could not export to the web.

## 3. History, and what was learned

| Commit | What |
|---|---|
| `84fefb6` | Phase 1: engine, Samurai vs Knight, text log, Node sim |
| `0062dd0` | Phase 2: six warriors, synergies, interest, fight HUD, balance pass |
| `6903d7a` | AI rework: opponent reading, value-based actions, tempo balance |
| `9663105` | Single-file build for playing from disk |
| (this) | Godot handoff: data export, golden fixtures, this doc |

Lessons that cost real time. Don't relearn them:

- **Measure the AI with duels, not intuition.** `tools/ai-lab.js duel` puts two AI versions on the same builds, in both seatings.
  - The phase-2 "patient tempo is a trap" bug looked like guard timing. It was actually movement: the AI spent about 60% of ticks walking.
  - The oracle (counterfactual rollouts) found it. Its regret numbers run high because picking the best of five noisy estimates inflates them, so use it to locate problems and duels to confirm fixes.
- **Noise levels:**
  - A warrior's win rate over about 1,100 fights is ±3 points.
  - A single cell of the 6×6 matrix (about 110 fights) swings ±10 between seeds. Never tune off one cell.
  - Item Δ past ±6 needs a look.
- **Late-game balance follows slot coverage, not stats.** Warriors whose pools can fill all 9 slots win late. The Viking and Jaguar have no arm or leg armor, and the Spartan has no arm armor. The fix is more pool content, which is a design decision still open. Stat tweaks didn't move it.
- **The smarter AI changed the meta.** Shields became dominant, which led to these rules:
  - two-handed blows bypass 60% of shield block
  - two-handed guards parry
  - synergies don't add block
- **Known gaps:**
  - The Knight scales steeply.
  - Targeting legs is a trap.
  - The AI is one tick deep.
  - Iconic kits are lopsided on purpose; see README.

Roadmap from the original plan. Godot changes how, not what:

1. **Phase 3:** art pass, daily seeded matchup or run with a share card, "settle the debate" share links (just warrior ids plus seed), store builds.
2. **Phase 4:**
   - Campaign.
   - Async PvP: opponents are snapshots of other players' builds, Super Auto Pets style, stored in Supabase or Firebase.
   - Bot drafts pre-fill the opponent pool.
   - The server replays fights to catch cheating, which is why determinism matters.

## 4. Scope: what maps to what

| JS | Godot | Notes |
|---|---|---|
| `src/data/*` | `godot/data/*.json` (exported) | Loaded at runtime. See section 8 for who owns the data after the port. |
| `src/engine/rng.js` | `Rng` class | Exact port given in section 6. |
| `src/engine/fighter.js`, `synergies.js` logic | fighter / synergy scripts | `synergies.json` includes each JS `progress`/`possible` function's source to port by hand. |
| `src/engine/formulas.js` | static functions | Port expression for expression. |
| `src/engine/ai.js` | AI script | Includes `AI_TUNING`, `RANGE_BIAS = 1.5`, `NO_OFFENSE_PENALTY = 2.5`. |
| `src/engine/combat.js` | fight script | `createFight` / `stepFight(force)` / `cloneFight` / `fightOutcome` / `fightResult`. `DECISION_MARGIN = 6`, `DEFAULT_MAX_TICKS = 60`. |
| `run.js`, `bot.js`, `builds.js`, `matchup.js` | same | `RULES` lives in `run.js`. |
| `report.js`, `describe.js` | same | Player-facing text; `text.json` checks it. |
| `src/ui/app.js`, `style.css` | Godot scenes (Control nodes) | **Rebuild, don't transliterate.** The screens are title, shop, fight playback, end of run, and Lab. Saves go to `user://` instead of localStorage, and the run object is already plain JSON. |
| `tools/sim.js`, `tools/ai-lab.js` | keep using the JS ones | Port later as headless scripts if the JS engine is retired. |
| `tools/build-single.js`, `tools/serve.js`, `index.html` | not ported | Web-only. |

Engine code must stay independent of the scene tree, so it runs headless for tests and sims:
- Write it as `RefCounted` classes and static functions.
- Don't depend on autoloads. Use static vars with lazy loading for the data instead.

Use typed GDScript in the hot path (formulas, AI, combat). It is faster and catches int/float mistakes. Builds, items and run state can stay Dictionaries, since they are JSON anyway. Combatants and fights can be classes, as long as `cloneFight` deep-copies everything that changes and shares what doesn't (derived fighters and items).

## 5. Port order and gates

Do these in order. Each step's fixture must pass before starting the next, so a mismatch always points at one layer.

| Step | Port | Gate (fixture in `godot/tests/golden/`) |
|---|---|---|
| 1 | Data loading, `Rng` | `rng.json` |
| 2 | `deriveFighter`, synergies, `totalWeight`, `buildValue` | `fighters.json` |
| 3 | `formulas.js` | `formulas.json` |
| 4 | `ai.js` (`decide`) | `decisions.json` |
| 5 | `combat.js` | `fights.json` (traces), then `fight-summaries.json` |
| 6 | `run.js`, `bot.js`, `builds.js` | `runs.json` |
| 7 | `matchup.js` | `matchups.json` |
| 8 | `report.js`, `describe.js` | `text.json` |
| 8b | `replay.js` (fight codes) | `replays.json` |
| 9 | UI scenes, saves, fight playback | manual: play a full run, use the Lab |
| 10 | Web and Android exports | manual, on devices |

Run the gates headless from a script that `extends SceneTree`:

```sh
godot --headless --path godot -s res://tests/run_golden.gd
```

The script runs each suite in `_initialize()`, prints the first mismatch per file, and ends with `quit(1)` on any failure or `quit(0)` otherwise. Keep it runnable with one command, because it's the regression test for every later change.

**Performance check (speculation until measured).** GDScript is interpreted and will be slower than V8's JIT on this code, possibly by a large factor.
- The Lab runs 1,000 fights, which takes about 0.8 s in JS for drafted builds.
- Time `fight-summaries.json` (300 fights) as soon as step 5 passes.
- If the Lab is too slow, there are two options:
  - run it on `WorkerThreadPool` (native)
  - spread it over frames (web exports are single-threaded)

## 6. Determinism rules

The port must produce **bit-identical** fights. Most of these rules are about GDScript differing from JS in ways that only show up as a fight diverging at tick 7.

### 6.1 The RNG (exact port)

GDScript ints are 64-bit signed. JS does this math in 32 bits. Keep every value masked to `[0, 2^32)`. Never multiply two full 32-bit values: the product can overflow int64, so split it.

The arithmetic below was checked against the JS RNG for 160,000 draws by emulating it with 64-bit integers. It has not been run in Godot.

```gdscript
class_name Rng
extends RefCounted
## Port of src/engine/rng.js: FNV-1a seed hash + mulberry32.

const MASK := 0xFFFFFFFF

var draws := 0 ## Total next() calls. fights.json records it per tick.
var _a: int

func _init(seed_value) -> void:
	_a = hash_seed(str(seed_value))

## Low 32 bits of a*b, like Math.imul, for a and b in [0, 2^32).
## Split so no intermediate exceeds 2^49.
static func imul32(a: int, b: int) -> int:
	var lo := (a * (b & 0xFFFF)) & MASK
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & MASK

static func hash_seed(s: String) -> int:
	var h := 2166136261
	for i in s.length():
		h = (h ^ s.unicode_at(i)) & MASK
		h = imul32(h, 16777619)
	return h

func next_u32() -> int:
	draws += 1
	_a = (_a + 0x6D2B79F5) & MASK
	var t := imul32(_a ^ (_a >> 15), 1 | _a)
	t = ((t + imul32(t ^ (t >> 7), 61 | t)) & MASK) ^ t
	return (t ^ (t >> 14)) & MASK

func next() -> float:
	return float(next_u32()) / 4294967296.0

func range_f(min_v: float, max_v: float) -> float:
	return min_v + next() * (max_v - min_v)

func int_range(min_v: int, max_v: int) -> int:
	return min_v + floori(next() * (max_v - min_v))

func chance(p: float) -> bool:
	return next() < p

func pick(arr: Array):
	return arr[floori(next() * arr.size())]

## entries: [[value, weight], ...] in order.
func weighted(entries: Array):
	var total := 0.0
	for e in entries:
		total += e[1]
	var r := next() * total
	for e in entries:
		r -= e[1]
		if r < 0:
			return e[0]
	return entries[entries.size() - 1][0]
```

Notes on seeds:
- Seeds are always ASCII strings built exactly like the JS template strings, e.g. `"%s:shop:%d:%d" % [run_seed, round, rerolls]`.
- JS hashes UTF-16 code units and Godot hashes code points. They agree on everything except characters outside the Basic Multilingual Plane, so keep seeds ASCII.
- Write `min + next() * (max - min)` literally. Precomputing `1.2 - 0.8` as `0.4` changes the result, because in floating point `1.2 - 0.8` is not 0.4.

### 6.2 Where the RNG is consumed, in order

Every draw has to happen in the same order and under the same conditions. **Per tick** (`stepFight`):

1. **Decisions:** side a, then side b. A staggered side (`stunNext`) or a forced side draws nothing. For a deciding side:
   1. If `stamina >= moveCost + 5`: one `range(-1, 1)` for each direction in `[-1, +1]` whose target band is on the board.
   2. If it doesn't move: one `range(-1, 1)` per option, in `options()` order:
      - for each weapon in `f.weapons` order, an attack or reload option, except weapons that are skipped (neutral expected damage below 0.3, or an attack it can't afford)
      - then guard
      - then recover
2. **Initiative:** one `range(0, 4)` per attacker, a before b, computed **before** sorting. On a tie, a goes first (JS's sort is stable). With two attackers, write the comparison out instead of calling `sort_custom`.
3. **Attacks** in initiative order. A dead attacker is skipped and draws nothing. Each attack draws:
   1. ranged weapon with `misfire`: `chance(misfire)`, after the ammo is spent
   2. `weighted(locationEntries)`
   3. `chance(pHit)`
   4. **On a miss:** `chance(0.6)`, but only if the shield is in play **and** (the defender is guarding **or** the weapon is ranged).
   5. **On a hit:**
      1. `chance(coverage)`, only if there is armor at that location
      2. `chance(gapChance)`, only if covered and the attack type is thrust
      3. `range(0.8, 1.2)` for damage
      4. `chance(0.6)` for a stagger, only if the location is the head and damage ≥ 12
4. **Reloads:** no draws. If anyone died, the tick ends here, with no movement and no bleeding.
5. **Movement:** opposite directions draw one `chance(pursuit)`. A single mover whose target band is on the board draws one `chance(p)`. Otherwise nothing.
6. **Bleed and regen:** no draws.

**Shop roll:** a fresh rng `"<run seed>:shop:<round>:<rerolls>"` draws up to `shopSize` times with `weighted`.
- Entries are in `items.json` order, filtered by culture, `tier <= maxTier`, and still useful.
- Weight is `newestTierWeight` for the newest tier, otherwise 1.
- Each picked entry is removed before the next draw.

**Bots:** `draftBot` uses rng `"<seed>:brain"`.
1. Three picks for random tactics: range, target, tempo.
2. Then, per shop pass, `valueOf` draws once per slot that holds an item the bot can afford and that isn't `perks-full`. A smart bot draws for every such slot, even one it then can't spend on (its bank).
3. The bot's run uses seed `"<seed>:bot"`.
4. Battle orders use their own rng, `"<seed>:order:<round>"`. Greedy and random bots draw `chance(orderChance)` every round, then pick. Smart bots order only in the last round, and draw only the pick.

**Opponents:** `opponentFor` uses rng `"<seed>:opp:<round>"`: `pick(WARRIOR_IDS)`, then `chance(smartShare)` for a smart bot, else random.

Short-circuit evaluation decides which draws happen. GDScript's `and` and `or` short-circuit like JS's `&&` and `||`, so keep each condition in the same order.

### 6.3 GDScript vs JS traps

**Integer division.**
- `15 / 100` is `0` in GDScript.
- Location weights, `Math.floor(gold / 5)` and the like need care.
- Make at least one operand a float wherever JS divides (`float(wt) / total`). Use `floori()` where JS floors.

**JSON numbers.**
- Godot's JSON parser returns every number as a float. That's fine for math.
- Cast with `int()` where a value is used as an array index, compared as a Dictionary key, or printed.

**Rounding.**
- `Math.round` rounds .5 up, and `round()` rounds .5 away from zero. They agree for non-negative values, which is all the engine rounds once clamped. Still, use `roundi()` and clamp first, as JS does.
- `floor()` returns a float. Use `floori()` for ints.

**Arithmetic order.**
- Port expressions token for token. `exp *= eff * powerMult * edge * r` is not the same double as `exp * eff * powerMult * edge * r`. Floating-point addition isn't associative either.
- Sums must run in the same order:
  - locations in `LOCATIONS` order
  - `dealt` over the predicted actions in insertion order (move, then reload or attack, then guard or recover)
  - mods added as warrior passive, then perks in build order, then synergies in `SYNERGIES` order
  - weight over `GEAR_SLOTS` order

**Iteration order.**
- Godot Dictionaries keep insertion order, like JS objects with string keys.
- These orders feed RNG draws or tie-breaks, so keep them:
  - items in `items.json` order
  - warriors in `warriors.json` order (that's `WARRIOR_IDS`)
  - weapons in `f.weapons` order (`GEAR_SLOTS` order)

**Ties.**
- Comparisons like `exp > best.exp` are strict, so the first candidate wins a tie. Keep them strict.
- `sort_custom` is not stable. Where JS sorts with possible ties, such as `breakdown()` sorting weapons by damage, add the original index as a tie-breaker.

**Missing vs null.**
- JS default parameters apply only to `undefined`. `expectedDamage(..., {defReady: null})` means "empty hand" (the shield is usable), while leaving `defReady` out means "use `def.ready`". `shieldUsable(c, null)` works the same way.
- Use a sentinel in GDScript for "not given". `formulas.json` tests both cases.

**Optional fields.**
- `x ?? d` on a missing key becomes `dict.get("x", d)`. These weapon fields are optional:
  - `gapFinding`
  - `penetration`
  - `reload`
  - `misfire`
  - `brittle`
  - `foulsShield`
  - `ammo`
- A missing band in `bands` means 0.
- `build.perks` and `build.tactics` may be missing.

**Truthiness.**
- An empty Dictionary or Array is falsy in GDScript and truthy in JS. Compare with `null` explicitly instead of relying on `if dict:`.

**Number formatting in text.**
- `str(2.0)` gives "2.0", where JS prints "2". Format numbers in player-facing text with a helper that matches JS (no trailing `.0`).
- `text.json` catches mismatches.

**Float parsing (unverified).** It's not known whether Godot's float parsing is correctly rounded for every input. If it isn't, data values could be off in the last bit. That can only matter at exact ties.
- Formula fixtures are compared with a tolerance.
- Fights are compared exactly.
- If exactly one fight diverges and everything upstream passes, look for a near-tie before assuming a logic bug.

### 6.4 Dead or rare paths (so nobody wastes time on them)

- `perks-full` in `buy()` can't happen today. Every warrior has exactly three perks, the cap is three, and owned perks leave the shop.
- `mutual` (both die) can only come from both bleeding out in the same tick. The fixtures don't contain it.
- Under the current AI, a footwork contest happens about 22 times per 3,000 fights, and both fighters backing off about once. `fights.json` includes cases found by searching for both.

## 7. Golden fixtures

Regenerate with `npm run export:godot`. `npm test` fails if the committed files are stale. Each file is `{"meta": …, "cases": [ … ]}` with one case per line.

**Comparison rules:**
- Integers, strings, booleans and null are compared exactly. Compare numbers by value, not type, because Godot parses `3` as `3.0`.
- Floats in the fixtures are rounded to 15 significant digits. Compare them with `abs(a - b) <= 1e-9 * max(1, abs(b))`.
- Dictionaries are compared by key set and per-key value. Arrays are compared by order.
- Report the first mismatch per file as a path plus expected and actual, e.g. `fights[12].trace[4].a.stamina: expected 61.5, got 59.5`.

**Combatant state.** `formulas.json` and `decisions.json` describe mid-fight states. To rebuild one:
1. `createCombatant(deriveFighter(build, null, foe), side)`, where `foe` is what the other build's battle order does to this one (its order's `foe` mods), as `createFight` does.
2. Set `stamina`, `wounds`, `ammo`, `loaded`, `edge`, `shieldFouled`, `prevAction`, `habits` and `stunNext` from the case.
3. Set `ready` to the fighter's weapon with that id, or null.
4. Leave `action` null.

### File formats

**`rng.json`**
- `{seed, hash, u32[24], helpers}`
- `u32` is `next() * 2^32`; compare exactly.
- `helpers` comes from a **fresh** rng on the same seed: `range(0.8, 1.2)` ×6, then `int(0, 10)` ×6, `chance(0.3)` ×6, `pick(["p","q","r","s"])` ×6, and `weighted([["w1",1],["w2",1.4],["w3",0.5]])` ×6.

**`fighters.json`**
- `{build, totalWeight, buildValue, synergyStatus[{id, have, need, active}], fighter}`
- `fighter` is a summary of `deriveFighter`:
  - weapons with quality-scaled `accuracy` and `attacks`, and `ammo`
  - armor by slot with `coverage`
  - shield `block`
  - `weight`, `mods`, `synergies`, `tactics`, `staminaMax`, `weightMult`, `baseMobility`

**`formulas.json`**
- `{state, a, b, pair}`
- `a` holds side a's formulas against b, and `b` the reverse. Each has:
  - `passiveDefense`, `mobility`, `stepChance`, `moveCost`, `powerMult`, `exhausted`
  - `shieldUsableEmptyHand` (`shieldUsable(c, null)`) and `shieldUsableReady` (`shieldUsable(c)`)
  - `bestWeapon[band]` = `[id, exp]` or null
  - `weapons[]`, each with `attackCost`, `gapChance`, and `bands[band]` (null where the weapon can't reach). Each band has:
    - `eff`, `canUse`
    - `accuracy` for loc `[null, head, torso, arms, legs]`
    - `bestAttack[loc]` = `[type, exp]`
    - `oppActionDefense[i]`: `actionDefenseFor(opp, w, band, meta.defActions[i])`
    - `expected[i][riposte]`: `expectedDamage` with `defAction = meta.defActions[i]` (null means not given), riposte 0 or 1
    - `expectedVsGuardHolding[j]`: defender guarding with `defReady` = explicit null for j = 0, otherwise the defender's j−1th weapon
- `pair`: `pursuitAB` = `pursuitChance(a, b)` and so on.

**`decisions.json`**
- `{state, decisions[]}`, with each decision `{band, side, seed, type, weapon, ready, couldAttack}`.
- Call `decide(me, opp, band, Rng.new(seed))` with the default tuning.

**`fights.json`**
- `{seed, opts, builds, result, trace[], events[]}`
- `opts` may set `startBand` or `maxTicks`.
- `trace[i]` is the state **after** tick `t`: `{t, band, draws, a, b}`.
  - `draws` is the cumulative rng draw count.
  - Each side has `act`, `weapon`, `ready`, `couldAttack`, `blood`, `stamina`, `hurt`, `wounds`, `ammo`, `loaded`, `reloadLeft`, `edge`, `shieldFouled`, `firstStrikeUsed`, `stunNext`, `habits`, `dead`, `deathCause`.
- `result` is `fightResult` without `events` and `builds`.
- `meta.coverage` lists the rules these fights exercise.
- **Debugging:** if `draws` first differs at tick t, a conditional draw differs within that tick. If `act` differs, it's the AI; check `decisions.json` first.

**`fight-summaries.json`**
- 300 more fights: `{seed, builds, winner, method, ticks, ticksAt, final}`.

**`runs.json`**
- `meta` holds `rules`, `maxTier[round-1]`, `interest[gold]` and `possibleSynergies` per warrior.
- Cases by `kind`:
  - `draft`: `draftRun(warriorId, rounds, seed, personality, foe)`: its `build` (`toBuild`) and `gold`. `foe` is null, a warrior id or `{style}` (bot.js `styleOf`).
  - `opponent`: `opponentFor(seed, round, foe)`
  - `script`: `{warriorId, seed, initial, steps[{op, result, run}]}`
    - Start from `createRun(warriorId, seed)`, which should equal `initial`.
    - Then replay each `op`:
      - `["buy", i]`
      - `["reroll"]`
      - `["sellSlot", slot]`
      - `["sellPerk", id]`
      - `["setTactic", key, value]`
      - `["recordResult", outcome]` (result null)
    - Compare the whole run object after each step.
  - `unlockDraft`: `createDraft(seed, unlocked)` for a part-recruited roster: the draft as created, `pickable`, then each `pick` (some refused as not recruited) and the draft after.
  - `profile`: a fresh `createProfile()` through a series of `recordFight(profile, opponent, outcome, seed)`: each result, the profile after it and `recruitProgress`. Unknown warriors and draws count for nothing.
  - `profileMigration`: `migrateProfile` of saved profiles, broken ones included.
  - `achievements`: one `checkAchievements(profile, run, fight)`: the profile and run before, `fight` (`{outcome, blood, ticks}`, or null after shopping), what it earned, the profile after and `achievementProgress` for a few ids. From bot careers (`playRun`) and set-up runs; together they earn every achievement.

**`matchups.json`**
- `runDraftedMatchup` and `runMatchup` aggregates: `{n, wins, draws, methods, avgTicks, killers}`.

**`replays.json`**
- Fight codes (`replay.js`, `godot/engine/replay.gd`): `{code, fight, sameRules}` with `fight` = `{a, b, seed, arena, names, round}`; the port must decode `code` to `fight` and encode `fight` back to `code` (when `sameRules` and the code has no spaces). Cases with `fight: null` must fail with exactly `error`. `godot/data/replay.json` carries the JS `rulesStamp()`.

**`text.json`**
- `kind: "fight"`: `{seed, log, breakdown}`, the output of `formatLog` and `breakdownLines` for the `fights.json` case with that seed.
- `kind: "item"`: `describeItem(item, q)` for every item at qualities 1–3.

## 8. Godot platform notes

**Established:**
- Web export runs on WebGL 2 with the Compatibility renderer only.
- iOS export needs a Mac with Xcode.
- Android export needs the Android SDK, a JDK and a keystore, and produces an AAB for Google Play.

**Fairly confident:**
- Since Godot 4.3, web export can be single-threaded. That avoids the cross-origin-isolation headers GitHub Pages can't send.
- Godot's web export has a PWA option.
- The download is several MB compressed, against about 150 KB for the JS game.
- Exclude `tests/*` from export presets so the 3 MB of fixtures don't ship.
- Check that `data/*.json` is included in exports (add `*.json` to the non-resource export filter if not).

**Phone layouts (December 2026):**
- `Main.compact` is on below 980 × 560 layout units. A 20:9 phone in landscape is about 978 × 440; a 16:9 one about 782 × 440. Fake either on desktop with `-- --phone=1200x540` or `-- --phone=960x540`.
- On a 20:9 phone no small box scrolls. Lists still do (the roster, the armory's items, achievements); boxes inside a screen are cut to fit: the fight's latest-exchange box and summary, the shop's item card with its button pinned, the warrior cards (`Ui.warrior_summary`). 16:9 phones still scroll a few of them by up to about 60 units.
- What doesn't fit opens full screen instead: the fight's log and breakdown ("Log & stats") and the warrior picker (`Ui.warrior_picker`, lab and armory). Back and Esc close these first (`Screen.close_overlay`).

**Unverified:**
- mobile-browser performance of the web export
- whether C# web export has been added since this was written (irrelevant with GDScript)

## 9. Decisions for the owner (not for the porting session to make)

1. **One engine or two.** After the port reaches parity, is the JS version retired, kept as the web build, or kept only as the reference for tools? Two live engines mean every rule change happens twice.
2. **Rules freeze.** Recommended: no balance or rule changes during the port. If one is needed, make it in JS, run `npm run export:godot`, then port it, so the fixtures stay the source of truth.
3. **Data ownership after the port.** Either keep JSON as the source (editable, diff-friendly) or move to Godot Resources (`.tres`, edited in the inspector).
4. **Art direction** (silhouette or ink style was the original suggestion), sound, gore level (it affects the Play Store age rating).
5. **Pool content for the thin warriors** (Viking and Jaguar arm and leg armor, Spartan arm armor). This is the open balance question.

## 10. Prompt to start the porting session

> Read `CLAUDE.md` and `docs/GODOT_PORT.md` in full before doing anything. We're porting this game to Godot 4 in GDScript, in the `godot/` folder, following the port order and determinism rules in that doc. Don't change anything under `src/`, `tools/` or `godot/tests/golden/`. First check `godot --version` and `node --version` and tell me what you find. Then create the Godot project in `godot/` and do step 1: data loading, the `Rng` class, and a headless golden runner that passes `rng.json`. Stop and show me the runner output before starting step 2.
