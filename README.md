# Fight or Die

A loadout auto-battler with historical warriors. Pick a warrior, buy weapons, armor and training between rounds, and set tactics. Your fighter then duels a rival build on their own.

**Status: phase 1 prototype.** Text only, Samurai and Knight, bot opponents. The question this phase answers: *does drafting produce interesting choices?* If it doesn't in plain text, art won't fix it.

## Run it

No build step and no dependencies. Needs Node 20+ for the tools.

```sh
npm run serve          # http://localhost:8080 (PORT=xxxx to change)
npm test               # engine, economy and determinism tests
npm run sim -- fight                      # one fight, iconic kits, full log + breakdown
npm run sim -- matchup -n 5000            # samurai vs knight, iconic kits
npm run sim -- matchup --round 6          # bot-drafted builds from round 6
npm run sim -- drafts --rounds 2,5,8      # balance report from random bot drafts
```

The game is plain ES modules, so GitHub Pages can serve it straight from the repo root.

## Layout

```
index.html              entry point
src/data/               everything you tune: items, warriors, materials, tactics, constants
src/engine/             pure logic, no DOM. Runs identically in Node and the browser
  rng.js                seeded PRNG: same seed, same fight
  fighter.js            build JSON → derived stats
  formulas.js           combat math shared by resolver and AI
  ai.js                 per-tick decisions (both sides use it)
  combat.js             simulateFight(buildA, buildB, seed)
  run.js                auto-battler run: shop, gold, upgrades, rounds, lives
  bot.js                bot drafters (opponents now, seed pool for async PvP later)
  matchup.js            N-fight aggregate ("settle the debate")
  report.js             fight log text + breakdown
  describe.js           item stat strings
src/ui/                 text UI (app.js renders, engine decides)
tools/sim.js            balance / debug CLI
tools/serve.js          zero-dependency static server
test/                   node --test
```

## How a fight works

- **Range bands:** long range → polearm range → sword range → the clinch. Fights start at long range. Each weapon has an effectiveness (0–100%) per band.
- **Simultaneous ticks:** both fighters pick an action (attack, reload, advance, retreat, guard, recover) without seeing the other's choice. Attacks resolve at the current range, faster weapon first, then movement. Opposite moves become a footwork contest decided by mobility, which carried weight and leg wounds reduce.
- **Damage vs. armor:** every attack is a cut, thrust or blunt blow, and each armor material stops a different share of each. Thrusts can find gaps in armor coverage. Some weapons pierce part of the armor's reduction.
- **Wounds:** damage accumulates per location (head/torso/arms/legs) into wound levels 0–3. Level 3 on the head or torso kills. On arms or legs it disables the limb (weaker, less accurate attacks; can't move or escape a clinch). Wounds bleed every tick. Heavy head hits can stagger.
- **Stamina:** attacks and movement cost stamina, scaled up by carried weight. Exhaustion hurts accuracy, power, defense and footwork.
- **Tactics:** the player's only in-fight input. Range preference (hold/balanced/press), target location, and tempo (patient/balanced/relentless) steer the AI.
- **Determinism:** `(buildA, buildB, seed)` fully determines a fight. That's what will make replays, share links and server-side validation of async PvP possible.

## Run rules

From `RULES` in `src/engine/run.js`: start with 10 gold, +8 per round, shop of 5, reroll 1g. Buying an item you own upgrades it (★ to ★★★). Buying into an occupied slot sells the old item for half. 3 training slots. Tier 2 items unlock at round 3, tier 3 at round 5. 10 wins completes a run; 5 losses ends it. Opponents are bots drafted with the same rules for the same round.

## Balancing workflow

1. Edit numbers in `src/data/`.
2. `npm run sim -- drafts -n 3000`
3. Read the **Δ** column: an item's score minus its own warrior's average. That separates "this item is strong" from "this warrior is winning." Roughly ±3 is noise at a few thousand fights. Past ±6 needs a look.
4. `npm run sim -- fight --seed <seed>` to read a specific fight that looks wrong.

Snapshot at the time of writing (2,000 fights per round, bot drafts, seed `check2`):

| | Round 5 | Round 8 |
|---|---|---|
| Samurai vs Knight | 44% / 56% | 48% / 52% |
| Avg fight length | 12.9 ticks | 12.3 ticks |

The iconic-kit matchup (`sim matchup`) favors the knight about 64/36. Arrows and cuts do little to full plate, and the iconic samurai kit has no anti-armor weapon. That's a defensible historical result, not a bug, but it's a design decision to make on purpose.

## Known gaps (phase 1)

- **Balance numbers reflect bot drafting**, which is naive (greedy heuristics + random). Real players will find stronger builds. Treat the report as a smoke test, not a verdict.
- **Patient tempo underperforms** (~47% vs ~51–53% for the others). The AI's guard/attack thresholds probably need work rather than the tactic itself.
- **Late-run depth is thin.** By round ~7 most slots are filled, and upgrades (★) are the only gold sink.
- **Historical liberties:** knight crossbow (not knightly), heater shield alongside plate (anachronistic), both warriors span several centuries of gear. Each is flagged in the item's `note`.
- No PWA shell, art, sound, async opponents or backend yet. All intentionally out of scope for phase 1.
