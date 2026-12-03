# Fight or Die

A loadout auto-battler with historical warriors. Pick a warrior, buy weapons, armor and training between rounds, and set tactics. Your fighter then duels a rival build on their own.

**Status: phase 2 prototype.** Six warriors, synergies, interest, a placeholder fight HUD, and bot opponents. Still no art, sound, PWA shell or real opponents.

## Run it

No build step and no dependencies. The tools need Node 20+.

```sh
npm run serve          # http://localhost:8080 (PORT=xxxx to change)
npm test               # engine, economy, synergy and determinism tests
npm run sim -- fight --a viking --b aztec          # one fight, iconic kits, full log + breakdown
npm run sim -- matchup --a roman --b spartan       # 1000 fights, iconic kits
npm run sim -- matchup --a roman --b spartan --round 6   # bot-drafted builds from round 6
npm run sim -- drafts --rounds 3,6,9 -n 4000       # balance report from random bot drafts
```

The game is plain ES modules, so GitHub Pages can serve it straight from the repo root.

## Warriors

| Warrior | Passive | Starting kit | Signature synergy |
|---|---|---|---|
| Samurai | +5% ranged accuracy, +10 stamina | katana, tantō, dō-maru | Bow, spear and sword |
| Knight | carried weight costs 15% less stamina | arming sword, bollock dagger, mail hauberk | White harness (plate on all four locations) |
| Viking | Seafarer: +10 stamina, better footwork | spear, bearded axe, round shield | Shield and spear |
| Legionary | +2% accuracy | gladius, pugio, scutum | Legionary kit |
| Spartan | Agoge: +10 stamina | dory, xiphos, aspis | Hoplite panoply |
| Jaguar Warrior | +8% grappling | macuahuitl, chimalli, ichcahuipilli | Jaguar regalia |

Each warrior has 13–19 items across three tiers. Every item has a historical `note`, and the notes flag the liberties taken.

## Layout

```
index.html              entry point
src/data/               everything you tune
  items/<culture>.js    item pools, one file per warrior
  synergies.js          set bonuses (data-driven: progress + effect)
  warriors.js           passives, starting/iconic kits
  materials.js, tactics.js, constants.js
src/engine/             pure logic, no DOM. Runs identically in Node and the browser
  rng.js                seeded PRNG: same seed, same fight
  fighter.js            build JSON → derived stats (items, passive, perks, synergies)
  formulas.js           combat math shared by resolver and AI
  ai.js                 per-tick decisions (pure: no state mutation)
  combat.js             simulateFight(buildA, buildB, seed)
  run.js                auto-battler run: shop, gold, interest, upgrades, rounds, lives
  bot.js                bot drafters (opponents now, seed pool for async PvP later)
  matchup.js            N-fight aggregate: iconic kits or equal-budget drafts
  report.js             fight log text + breakdown
  describe.js           item stat strings
src/ui/                 app.js renders, engine decides; style.css
tools/sim.js            balance / debug CLI
tools/serve.js          zero-dependency static server
test/                   node --test
```

## How a fight works

- **Range bands:** long range → polearm range → sword range → the clinch. Fights start at long range. Each weapon has an effectiveness (0–100%) per band.
- **Simultaneous ticks:** both fighters choose an action (attack, reload, advance, retreat, guard, recover) from the same state, without seeing the other's choice. Attacks resolve at the current range, faster weapon first, then movement. When both move in opposite directions, it becomes a footwork contest decided by mobility. Carried weight and leg wounds reduce mobility.
- **Damage vs. armor:** every attack is a cut, thrust or blunt blow, and each armor material stops a different share of each. Thrusts can find gaps in armor coverage. Some weapons pierce part of the armor's reduction.
- **Wounds:** damage accumulates per location (head/torso/arms/legs) into wound levels 0–3.
  - Level 3 on the head or torso kills.
  - Level 3 on arms or legs disables the limb: weaker, less accurate attacks, and you can't move or escape a clinch.
  - Wounds bleed every tick. Heavy head hits can stagger.
- **Stamina:** attacks cost 1.5× their listed stamina (`ATTACK_COST_MULT`). Attacks and movement both scale up with carried weight. Below 25 stamina you're exhausted, which hurts accuracy, power, defense and footwork. About a third of fights now push someone into exhaustion.
- **Defense:**
  - Guarding raises defense and stamina regen.
  - Attacking straight out of a guard is a **riposte**: +12% accuracy, ×1.15 power.
  - Attacking leaves you slightly more open.
  - Shields block fully against missiles and partially in melee. They're **useless in the clinch**.
- **Weapon specials:**
  - The **pilum** fouls a shield it hits, disabling it for the rest of the fight.
  - **Obsidian** edges (macuahuitl) chip on metal armor and lose power, down to a floor of 50%. They don't chip on cloth.
  - **Iaijutsu** gives a first-strike draw-cut.
- **Tactics:** the player's only in-fight input. They steer the AI:
  - range preference: hold / balanced / press
  - target location
  - tempo: patient / balanced / relentless
- **Determinism:** `(buildA, buildB, seed)` fully determines a fight. That's what will make replays, share links and server-side validation of async PvP possible.

## Run rules

From `RULES` in `src/engine/run.js`:

- **Gold:** start with 10. Each round pays +8, plus interest of +1 per 5 banked (max +3).
- **Shop:** 5 items, reroll 1g. Tier 2 items unlock at round 3, tier 3 at round 5.
- **Buying:**
  - Buying an item you own upgrades it (★ to ★★★).
  - Buying into an occupied slot sells the old item for half.
  - 3 training slots.
- **Synergies:** set bonuses. Each warrior has four generic ones and one signature. Shop cards show which synergies a purchase would switch on (+) or off (−).
- **Winning and losing:** 10 wins completes a run; 5 losses ends it.
- **Opponents:** bots drafted with the same rules for the same round.

The result is recorded when the fight starts, so closing the tab mid-playback doesn't undo a loss. The header keeps the pre-fight numbers until the result is revealed.

## Lab

The Lab runs N fights between two warriors in one of two modes:

- **Iconic kits:** each warrior's historical loadout. This answers "who wins as history equipped them." It's lopsided on purpose (see below).
- **Equal budget:** fresh round-6 bot drafts for every fight. This answers "is the warrior balanced in the game."

## Balancing workflow

1. Edit numbers in `src/data/`.
2. `npm run sim -- drafts -n 4000`
3. Read the **Δ** column: an item's score minus its own warrior's average. That separates "this item is strong" from "this warrior is winning." Roughly ±3 is noise at a few thousand fights. Past ±6 needs a look.
4. `npm run sim -- fight --seed <seed>` to read a specific fight that looks wrong.

### Snapshot

`npm run sim -- drafts --rounds 3,6,9 -n 4000 --seed readme`, warrior score vs. other warriors (mirrors excluded):

| | Round 3 | Round 6 | Round 9 |
|---|---|---|---|
| Samurai | 49.4% | 48.9% | 50.6% |
| Knight | 52.0% | 52.8% | 55.1% |
| Viking | 54.7% | 49.7% | 45.2% |
| Legionary | 46.5% | 52.3% | 52.9% |
| Spartan | 47.4% | 47.6% | 48.1% |
| Jaguar Warrior | 50.1% | 48.9% | 48.5% |
| Avg fight length | 15.1 ticks | 14.4 ticks | 14.2 ticks |

Each warrior's score is based on about 1,100 fights, so ±3 points is noise. Individual cells of the 6×6 matrix are based on about 110 fights each and swing ±10 between seeds. Don't tune off a single cell.

All mirror matches sit at 49–51%. A side-bias bug (the AI mutated state before the opponent decided) once made one mirror 65/35.

### Iconic kits are lopsided by design

Iconic kit value: Knight 35g, Legionary 30g, Spartan 28g, Jaguar Warrior 28g, Samurai 27g, Viking 26g. With those kits the knight beats everyone 75–98%. Plate plus a poleaxe is simply better equipment than a bronze-age or obsidian kit. That's a defensible historical answer, which is why the Lab shows both modes and the kit value instead of nerfing plate.

## Known gaps

- **Balance numbers reflect bot drafting**, which is naive (greedy heuristics + random). Real players will find stronger builds. Treat the report as a smoke test, not a verdict.
- **The knight drifts up late** (55% at round 9). Tier-3 plate and the White harness synergy are the likely cause, but it's not confirmed.
- **The Viking falls off late** (55% → 45% from round 3 to 9). The pool has fewer strong tier-3 items.
- **Early grapple perks are outliers.** At round 3, Palē is +13.5, Armored wrestling +10.6 and Glíma +6.2. They were already cut once.
- **Patient tempo underperforms** (46% vs. 54% for relentless). The riposte, guard regen and caution changes narrowed the gap but didn't close it. The AI's guard decisions are the likely cause, not the tactic's numbers.
- **Arms targeting is consistently best** (~55%). Crippling the weapon arm compounds over the fight.
- **Skirmisher is a trap** (43% when active). Light builds with missiles lose once the fight closes.
- **Historical liberties**, flagged in each item's `note`:
  - knight crossbow (not knightly)
  - heater shield alongside plate (anachronistic)
  - every warrior spans several centuries of gear
  - Aztec gear is the least certain, since the sources are mostly post-conquest Spanish accounts and codices. Worth a review by someone who knows the material.
- No PWA shell, art, sound, async opponents or backend yet.
