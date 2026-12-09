#!/usr/bin/env node
/**
 * Exports everything the Godot port needs from the JS reference engine:
 *
 *   godot/data/*.json           game data the port loads at runtime
 *   godot/tests/golden/*.json   reference results the port must reproduce
 *
 *   npm run export:godot
 *
 * The fixtures go layer by layer (rng → fighters → formulas → AI decisions →
 * fights → run economy → matchups), so a port can be checked one file at a
 * time and the first mismatch points at one layer. docs/GODOT_PORT.md
 * describes each file's format. test/export.test.js fails if the committed
 * files no longer match the engine, i.e. after a rules or data change in JS
 * without re-running this.
 *
 * Output is deterministic: no dates, no git hashes.
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

import { ARENAS, ARENA_IDS } from '../src/data/arenas.js';
import { BOT_RULES } from '../src/data/bots.js';
import { UNLOCK_RULES } from '../src/data/unlocks.js';
import { ACHIEVEMENT_GROUPS, ACHIEVEMENT_IDS, ACHIEVEMENT_RULES, ACHIEVEMENTS } from '../src/data/achievements.js';
import { CHAMPION_IDS, CHAMPION_RULES, CHAMPIONS } from '../src/data/champions.js';
import { EVENTS, EVENT_IDS, EVENT_RULES } from '../src/data/events.js';
import * as CONSTANTS from '../src/data/constants.js';
import { ALL_ITEMS, ITEMS } from '../src/data/items/index.js';
import { MATERIALS } from '../src/data/materials.js';
import { ORDER_IDS, ORDERS } from '../src/data/orders.js';
import { SUPPLIES, SUPPLY_IDS, SUPPLY_RULES } from '../src/data/supplies.js';
import { SKIRMISHER_MAX_WEIGHT, SYNERGIES, synergiesFor } from '../src/data/synergies.js';
import { BATTLE_CRIES, DEFAULT_TACTICS, TACTIC_OPTIONS, TACTIC_SWITCHES } from '../src/data/tactics.js';
import { WARRIORS, WARRIOR_IDS } from '../src/data/warriors.js';
import { decide } from '../src/engine/ai.js';
import { arenaFor } from '../src/engine/arena.js';
import { championOpponent, draftBot, draftRun, fightOpponent, opponentFor, opponentForRun } from '../src/engine/bot.js';
import { fightRulesForRun } from '../src/engine/arena.js';
import * as Arena from '../src/engine/arena.js';
import * as Lobby from '../src/engine/lobby.js';
import { playOn } from '../src/engine/playon.js';
import * as Unlocks from '../src/engine/unlocks.js';
import { HEROIC_LEVELS, MAX_HEROIC } from '../src/data/heroic.js';
import { DAILY_DECK_FROM, DAILY_MUTATORS_FROM, MUTATORS, MUTATOR_IDS } from '../src/data/mutators.js';
import { CUSTOM_IDS, CUSTOMS } from '../src/data/customs.js';
import { CHARGE, MOUNT_IDS, MOUNTS } from '../src/data/mounts.js';
import { DUO_RULES, PINGS } from '../src/data/duo.js';
import { STAND_RULES } from '../src/data/laststand.js';
import { ALLIES, TEAM_SYNERGIES, TEAM_WEIGHTS } from '../src/data/teams.js';
import * as Duo from '../src/engine/duo.js';
import * as Stand from '../src/engine/laststand.js';
import { ERAS } from '../src/data/eras.js';
import { NEMESIS_RULES, RIVAL_NAMES, RIVAL_STYLES, RIVAL_STYLE_IDS } from '../src/data/rivals.js';
import { ALT_KITS, MASTERY } from '../src/data/kits.js';
import { CONTRACTS } from '../src/data/contracts.js';
import { CHRONICLE_RULES, CHRONICLES } from '../src/data/chronicles.js';
import { RIVALRIES, RIVALRY_RULES } from '../src/data/rivalries.js';
import { SCENARIOS } from '../src/data/scenarios.js';
import * as Scenario from '../src/engine/scenario.js';
import { achievementProgress, checkAchievements } from '../src/engine/achievements.js';
import { playRun } from '../src/engine/bot.js';
import { iconicBuild, kitToLoadout } from '../src/engine/builds.js';
import { createFight, fightResult, simulateFight, stepFight } from '../src/engine/combat.js';
import { buildSynergies, deriveFighter, totalWeight } from '../src/engine/fighter.js';
import { gearGain, gearTables, strength } from '../src/engine/gear-value.js';
import * as F from '../src/engine/formulas.js';
import { buildValue, runDebate, runDraftedMatchup, runMatchup, verdict } from '../src/engine/matchup.js';
import { breakdownLines, formatLog } from '../src/engine/report.js';
import { describeItem } from '../src/engine/describe.js';
import { createRng, hashSeed } from '../src/engine/rng.js';
import * as Run from '../src/engine/run.js';
import { BUILD_PREFIX, CODE_PREFIX, CODE_VERSION, DEBATE_PREFIX, decodeBuild, decodeDebate, decodeFight, duelFight, encodeBuild, encodeDebate, encodeFight, rulesStamp } from '../src/engine/replay.js';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const BAND_IDS = [0, 1, 2, 3];
const DEF_ACTIONS = [null, 'guard', 'attack', 'recover', 'advance', 'retreat', 'reload', 'stagger'];

// ── Serialization ─────────────────────────────────────────

/**
 * Floats to 15 significant digits (fixtures are compared with a tolerance);
 * integers untouched. JSON would silently turn Infinity or NaN into null.
 */
function roundFloats(key, v) {
  if (typeof v !== 'number' || Number.isInteger(v)) return v;
  if (!Number.isFinite(v)) throw new Error(`Non-finite number at "${key}"`);
  return Number(v.toPrecision(15));
}

/** One case per line: readable diffs, and a mismatch report can name the line. */
function fixtureFile(meta, cases) {
  const head = JSON.stringify(meta, roundFloats);
  const body = cases.map((c) => JSON.stringify(c, roundFloats)).join(',\n');
  return `{"meta":${head},\n"cases":[\n${body}\n]}\n`;
}

const dataFile = (obj) => `${JSON.stringify(obj, null, 1)}\n`;

// ── Data ──────────────────────────────────────────────────

function exportData() {
  const emptyCtx = { warriorId: '', loadout: {}, perks: [], weight: 0 };
  return {
    'godot/data/arenas.json': dataFile(ARENA_IDS.map((id) => ARENAS[id])),
    'godot/data/events.json': dataFile({ rules: EVENT_RULES, events: EVENT_IDS.map((id) => EVENTS[id]) }),
    'godot/data/champions.json': dataFile({ rules: CHAMPION_RULES, champions: CHAMPION_IDS.map((id) => CHAMPIONS[id]) }),
    'godot/data/orders.json': dataFile({ orders: ORDER_IDS.map((id) => ORDERS[id]) }),
    'godot/data/supplies.json': dataFile({ rules: SUPPLY_RULES, supplies: SUPPLY_IDS.map((id) => SUPPLIES[id]) }),
    'godot/data/bots.json': dataFile({ rules: BOT_RULES, styles: RIVAL_STYLE_IDS.map((id) => RIVAL_STYLES[id]), names: RIVAL_NAMES, nemesis: NEMESIS_RULES }),
    'godot/data/gear-values.json': dataFile(gearTables()),
    'godot/data/unlocks.json': dataFile({ rules: UNLOCK_RULES, heroic: { max: MAX_HEROIC, levels: HEROIC_LEVELS } }),
    'godot/data/kits.json': dataFile({ kits: ALT_KITS, mastery: MASTERY }),
    'godot/data/contracts.json': dataFile({ contracts: CONTRACTS }),
    'godot/data/chronicles.json': dataFile({ rules: CHRONICLE_RULES, chronicles: CHRONICLES }),
    'godot/data/rivalries.json': dataFile({ rules: RIVALRY_RULES, rivalries: RIVALRIES }),
    'godot/data/scenarios.json': dataFile({ scenarios: SCENARIOS }),
    'godot/data/mutators.json': dataFile({ dailyFrom: DAILY_MUTATORS_FROM, deckFrom: DAILY_DECK_FROM, mutators: MUTATOR_IDS.map((id) => MUTATORS[id]) }),
    'godot/data/customs.json': dataFile({ customs: CUSTOMS }),
    'godot/data/mounts.json': dataFile({ charge: CHARGE, mounts: MOUNTS }),
    'godot/data/laststand.json': dataFile(STAND_RULES),
    'godot/data/duo.json': dataFile({ ...DUO_RULES, teams: TEAM_SYNERGIES, teamWeights: TEAM_WEIGHTS, allies: ALLIES, pingList: PINGS }),
    'godot/data/eras.json': dataFile({ eras: ERAS }),
    'godot/data/achievements.json': dataFile({ rules: ACHIEVEMENT_RULES, groups: ACHIEVEMENT_GROUPS, achievements: ACHIEVEMENTS }),
    'godot/data/items.json': dataFile(ALL_ITEMS),
    'godot/data/warriors.json': dataFile(WARRIOR_IDS.map((id) => WARRIORS[id])),
    'godot/data/materials.json': dataFile(MATERIALS),
    'godot/data/tactics.json': dataFile({ options: TACTIC_OPTIONS, defaults: DEFAULT_TACTICS, switches: TACTIC_SWITCHES, cries: BATTLE_CRIES }),
    'godot/data/constants.json': dataFile({ ...CONSTANTS }),
    // Fight codes (replay.js) carry this; the port can't hash the JS data itself.
    'godot/data/replay.json': dataFile({ stamp: rulesStamp(), version: CODE_VERSION, prefix: CODE_PREFIX, buildPrefix: BUILD_PREFIX }),
    'godot/data/synergies.json': dataFile({
      skirmisherMaxWeight: SKIRMISHER_MAX_WEIGHT,
      // `progress` and `possible` are code in JS. Their source is included so
      // the port can reimplement them; fighters.json checks the result.
      synergies: SYNERGIES.map((s) => ({
        id: s.id,
        name: s.name,
        warriors: s.warriors,
        req: s.req,
        effect: s.effect,
        mods: s.mods,
        need: s.progress(emptyCtx).need,
        partial: s.partial ?? null,
        parts: s.parts ?? null,
        progressSource: s.progress.toString(),
        possibleSource: s.possible?.toString() ?? null,
      })),
    }),
  };
}

// ── Build pools ───────────────────────────────────────────

function startingBuild(warriorId) {
  return { warriorId, loadout: kitToLoadout(WARRIORS[warriorId].startingKit), perks: [], tactics: { ...DEFAULT_TACTICS } };
}

/** Iconic kits, starting kits, and bot drafts across the run. */
function buildPool() {
  const pool = [];
  for (const w of WARRIOR_IDS) pool.push(iconicBuild(w), startingBuild(w));
  for (const w of WARRIOR_IDS) {
    for (const round of [1, 3, 6, 9]) {
      for (const k of [0, 1]) pool.push(draftBot(w, round, `golden:pool:${w}:${round}:${k}`, k ? 'random' : 'greedy').build);
    }
  }
  return pool;
}

// ── rng.json ──────────────────────────────────────────────

function rngCases() {
  const seeds = ['', 'a', 'x', 'readme', 'run42:shop:3:0', 'drafted:17:A:brain', '1733000000000', 'golden:fight:0'];
  return seeds.map((seed) => {
    const raw = createRng(seed);
    const u32 = Array.from({ length: 24 }, () => raw.next() * 4294967296);
    const r = createRng(seed);
    const entries = [
      ['w1', 1],
      ['w2', 1.4],
      ['w3', 0.5],
    ];
    return {
      seed,
      hash: hashSeed(seed),
      u32,
      // After the 24 raw draws above, a fresh rng on the same seed runs these helpers in this order.
      helpers: {
        range: Array.from({ length: 6 }, () => r.range(0.8, 1.2)),
        int: Array.from({ length: 6 }, () => r.int(0, 10)),
        chance: Array.from({ length: 6 }, () => r.chance(0.3)),
        pick: Array.from({ length: 6 }, () => r.pick(['p', 'q', 'r', 's'])),
        weighted: Array.from({ length: 6 }, () => r.weighted(entries)),
      },
    };
  });
}

// ── fighters.json ─────────────────────────────────────────

function summarizeFighter(f) {
  const armor = {};
  for (const [slot, a] of Object.entries(f.armor)) armor[slot] = { id: a.item.id, q: a.q, material: a.item.material, coverage: a.coverage };
  return {
    name: f.name,
    weapons: f.weapons.map((w) => ({ id: w.id, q: w.q, accuracy: w.accuracy, attacks: w.attacks, ammo: w.ammo ?? null })),
    armor,
    shield: f.shield ? { id: f.shield.item.id, q: f.shield.q, block: f.shield.block } : null,
    weight: f.weight,
    mods: f.mods,
    synergies: f.synergies,
    tactics: f.tactics,
    staminaMax: f.staminaMax,
    weightMult: f.weightMult,
    baseMobility: f.baseMobility,
  };
}

function fighterCases(pool) {
  const cases = pool.map((build) => ({
    build,
    totalWeight: totalWeight(build),
    buildValue: buildValue(build),
    synergyStatus: buildSynergies(build).map(({ id, have, need, active, tier, tiers, effect, mods }) => ({
      id,
      have,
      need,
      active,
      tier,
      tiers,
      effect,
      mods,
    })),
    fighter: summarizeFighter(deriveFighter(build)),
  }));
  const partial = (c) => c.synergyStatus.some((s) => s.tier > 0 && s.tier < s.tiers.length);
  if (!cases.some(partial)) throw new Error('No fighter case reaches a partial synergy breakpoint');
  return cases;
}

// ── Mid-fight states for formulas.json and decisions.json ─

const EDGES = [0.5, 0.6, 0.7, 0.8, 0.9, 1];
const PREV_ACTIONS = [null, 'attack', 'guard', 'recover', 'advance', 'retreat', 'reload', 'stagger'];

/** Random live state for one combatant. Every value is exact, so the port can apply it verbatim. */
function randomOverrides(rng, c) {
  const f = c.f;
  const ammo = {};
  const loaded = {};
  for (const id of Object.keys(c.ammo)) {
    ammo[id] = rng.int(0, c.ammo[id] + 1);
    loaded[id] = rng.chance(0.7);
  }
  const edge = {};
  for (const id of Object.keys(c.edge)) edge[id] = rng.pick(EDGES);
  const chances = rng.int(0, 12);
  return {
    stamina: rng.int(0, f.staminaMax + 1),
    wounds: { head: rng.int(0, 3), torso: rng.int(0, 3), arms: rng.int(0, 4), legs: rng.int(0, 4) },
    ammo,
    loaded,
    edge,
    shieldFouled: !!f.shield && rng.chance(0.2),
    ready: f.weapons.length && !rng.chance(0.2) ? rng.pick(f.weapons).id : null,
    prevAction: rng.pick(PREV_ACTIONS),
    habits: { chances, attacks: rng.int(0, chances + 1) },
    stunNext: rng.chance(0.1),
  };
}

/** createCombatant + overrides, exactly as the port should do it. */
function applyOverrides(c, o) {
  const { ready, ...rest } = o;
  Object.assign(c, structuredClone(rest));
  c.ready = ready === null ? null : c.f.weapons.find((w) => w.id === ready);
  return c;
}

function randomStates(n, label, pool) {
  const rng = createRng(`golden:${label}`);
  return Array.from({ length: n }, () => {
    const builds = { a: rng.pick(pool), b: rng.pick(pool) };
    const fight = createFight(builds.a, builds.b, 'state');
    return { builds, a: randomOverrides(rng, fight.a), b: randomOverrides(rng, fight.b) };
  });
}

function materialize(state) {
  const fight = createFight(state.builds.a, state.builds.b, 'state');
  return { a: applyOverrides(fight.a, state.a), b: applyOverrides(fight.b, state.b) };
}

function sideFormulas(me, opp) {
  return {
    passiveDefense: F.passiveDefense(me),
    mobility: F.mobility(me),
    stepChance: F.stepChance(me),
    moveCost: F.moveCost(me),
    powerMult: F.powerMult(me),
    exhausted: F.isExhausted(me),
    shieldUsableEmptyHand: F.shieldUsable(me, null),
    shieldUsableReady: F.shieldUsable(me),
    bestWeapon: BAND_IDS.map((band) => {
      const r = F.bestWeapon(me, opp, band);
      return r ? [r.w.id, r.exp] : null;
    }),
    weapons: me.f.weapons.map((w) => ({
      id: w.id,
      attackCost: F.attackCost(me, w),
      gapChance: F.gapChance(me, w),
      bands: BAND_IDS.map((band) => {
        if (F.weaponEff(w, band) <= 0) return null;
        return {
          eff: F.weaponEff(w, band),
          canUse: F.canUse(me, w, band),
          accuracy: [null, ...CONSTANTS.LOCATIONS].map((loc) => F.accuracy(me, w, band, loc)),
          bestAttack: CONSTANTS.LOCATIONS.map((loc) => {
            const r = F.bestAttack(me, opp, w, loc);
            return [r.attack.type, r.exp];
          }),
          oppActionDefense: DEF_ACTIONS.map((act) => F.actionDefenseFor(opp, w, band, act)),
          expected: DEF_ACTIONS.map((act) =>
            [false, true].map((riposte) => F.expectedDamage(me, opp, w, band, { defAction: act ?? undefined, riposte })),
          ),
          expectedVsGuardHolding: [null, ...opp.f.weapons].map((r) =>
            F.expectedDamage(me, opp, w, band, { defAction: 'guard', defReady: r }),
          ),
        };
      }),
    })),
  };
}

function formulaCases(pool) {
  return randomStates(30, 'formulas', pool).map((state) => {
    const { a, b } = materialize(state);
    return {
      state,
      a: sideFormulas(a, b),
      b: sideFormulas(b, a),
      pair: {
        pursuitAB: F.pursuitChance(a, b),
        pursuitBA: F.pursuitChance(b, a),
        escapeAB: F.escapeChance(a, b),
        escapeBA: F.escapeChance(b, a),
      },
    };
  });
}

function decisionCases(pool) {
  return randomStates(80, 'decisions', pool).map((state, i) => {
    const { a, b } = materialize(state);
    const one = (me, opp, band, side) => {
      const seed = `golden:decide:${i}:${band}:${side}`;
      const act = decide(me, opp, band, createRng(seed));
      return { band, side, seed, type: act.type, weapon: act.weapon?.id ?? null, ready: act.ready?.id ?? null, couldAttack: act.couldAttack, closer: act.closer ?? null };
    };
    return { state, decisions: BAND_IDS.flatMap((band) => [one(a, b, band, 'a'), one(b, a, band, 'b')]) };
  });
}

// ── fights.json (full traces) ─────────────────────────────

/** createRng with a draw counter. Same helpers, all routed through the counted next(). */
function countingRng(seed) {
  const inner = createRng(seed);
  const r = { draws: 0 };
  const next = () => {
    r.draws++;
    return inner.next();
  };
  return Object.assign(r, {
    next,
    range: (min, max) => min + next() * (max - min),
    int: (min, max) => min + Math.floor(next() * (max - min)),
    chance: (p) => next() < p,
    pick: (arr) => arr[Math.floor(next() * arr.length)],
    weighted(entries) {
      const total = entries.reduce((s, [, w]) => s + w, 0);
      let x = next() * total;
      for (const [v, w] of entries) {
        x -= w;
        if (x < 0) return v;
      }
      return entries[entries.length - 1][0];
    },
  });
}

const sideState = (c) => ({
  act: c.action.type,
  weapon: c.action.weapon?.id ?? null,
  ready: c.ready?.id ?? null,
  couldAttack: !!c.action.couldAttack,
  blood: c.blood,
  stamina: c.stamina,
  tactics: c.tactics,
  switched: c.switched,
  hurt: c.hurt,
  wounds: c.wounds,
  ammo: c.ammo,
  loaded: c.loaded,
  reloadLeft: c.reloadLeft,
  edge: c.edge,
  shieldFouled: c.shieldFouled,
  firstStrikeUsed: c.firstStrikeUsed,
  mounted: !!c.mount,
  stunNext: c.stunNext,
  wear: c.wear,
  proofLeft: c.proofLeft,
  bleedRate: c.bleedRate,
  habits: c.habits,
  dead: c.dead,
  deathCause: c.deathCause,
  // No giving ground (the holmgang): the farthest range they can stand at.
  ...(c.minBand != null ? { minBand: c.minBand } : {}),
  // Where shields wear out (the holmgang): how many are left, and the wear.
  ...(c.shields != null ? { shields: c.shields, shieldWear: c.shieldWear } : {}),
  // The crowd (the munus): its favor, and whether it was last told to be with them.
  ...(c.favor != null ? { favor: c.favor, crowdWith: c.crowdWith } : {}),
});

function tracedFight(buildA, buildB, seed, opts) {
  const fight = createFight(buildA, buildB, seed, opts);
  fight.rng = countingRng(seed);
  const trace = [];
  while (!fight.over) {
    stepFight(fight);
    trace.push({ t: fight.t, band: fight.band, draws: fight.rng.draws, a: sideState(fight.a), b: sideState(fight.b) });
  }
  const result = fightResult(fight);
  const reference = simulateFight(buildA, buildB, seed, opts);
  if (JSON.stringify(result) !== JSON.stringify(reference)) {
    throw new Error(`countingRng changed the fight for seed ${seed}; keep it in sync with src/engine/rng.js`);
  }
  const { events, builds, ...summary } = result;
  return { seed, opts, builds, result: summary, trace, events };
}

/** Labels for the rules a fight exercised, so the fixture set can be checked for coverage. */
function featuresOf(fx) {
  const out = new Set([`end:${fx.result.method}`]);
  for (const e of fx.events) {
    if (e.type === 'charge') out.add(e.braced ? 'charge:braced' : 'charge');
    else if (e.type === 'attack') {
      out.add(`attack:${e.outcome}`);
      if (e.charge) out.add('charge:blow');
      if (e.grip) out.add('grip');
      for (const k of ['fouled', 'chipped', 'firstStrike', 'riposte', 'stunned', 'lethal', 'lastShot', 'woundUp', 'knockedDown', 'bleeding', 'sundered', 'proof', 'steadied', 'split']) if (e[k]) out.add(k);
      if (e.split && e.shieldsLeft === 0) out.add('split:last');
    } else if (e.type === 'move') out.add(`move:${e.kind}${e.ok === false ? ':failed' : ''}`);
    else if (e.type === 'reload') out.add(`reload:${e.done ? 'done' : 'partial'}`);
    else if (e.type === 'death') out.add(`death:${e.cause}`);
    else if (e.type === 'switch') out.add(`switch:${e.when}`);
    else if (e.type === 'order') out.add(`order:${e.order}`);
    else if (e.type === 'cry') out.add(`cry:${e.kind}`);
    else if (e.type === 'crowd') out.add(`crowd:${e.with ? 'with' : 'from'}`);
    else if (e.type !== 'tick' && e.type !== 'end') out.add(e.type);
  }
  for (const s of fx.trace) for (const side of ['a', 'b']) out.add(`act:${s[side].act}`);
  return out;
}

const REQUIRED_FEATURES = [
  'end:killed', 'end:bled out', 'end:decision', 'end:draw',
  'attack:hit', 'attack:miss', 'attack:blocked', 'attack:deflected', 'attack:through', 'attack:gap', 'attack:misfire',
  'fouled', 'chipped', 'firstStrike', 'riposte', 'stunned', 'lethal', 'lastShot',
  'knockedDown', 'bleeding', 'sundered', 'proof', 'steadied',
  'move:both-close', 'move:both-back', 'move:contest', 'move:advance', 'move:retreat', 'move:escape', 'move:escape:failed',
  'reload:done', 'reload:partial', 'stagger', 'exhausted', 'grip',
  ...TACTIC_SWITCHES.map((c) => `switch:${c.id}`),
  ...ORDER_IDS.map((id) => `order:${id}`),
  ...Object.keys(BATTLE_CRIES).map((id) => `cry:${id}`),
  'act:attack', 'act:guard', 'act:recover', 'act:reload', 'act:advance', 'act:retreat', 'act:stagger',
  'end:yielded', 'end:first blood', 'death:yielded', 'death:first blood',
  'split', 'split:last',
  'end:missio', 'end:iugula', 'death:missio', 'death:iugula', 'crowd:with', 'crowd:from',
  'charge', 'charge:braced', 'charge:blow', 'dismount', 'act:charge',
];

/** Hand-made builds that reach rare rules: misfire and reload, iaijutsu, pilum fouling, obsidian chipping, signature effects. */
function specialBuilds() {
  const gunner = iconicBuild('samurai');
  gunner.loadout.ranged = { id: 'tanegashima', q: 1 };
  gunner.perks = ['iaijutsu'];
  // Signature effects: a two-handed sword that holds men off, a steady
  // helmet, a flanged mace on plate.
  const doppel = iconicBuild('landsknecht');
  doppel.loadout.long = null;
  doppel.loadout.main = { id: 'zweihander', q: 1 };
  const immortal = iconicBuild('persian');
  immortal.loadout.head = { id: 'persian-helm', q: 1 };
  const akali = iconicBuild('akali');
  akali.loadout.main = { id: 'gurj', q: 1 };
  return [
    [gunner, iconicBuild('roman')],
    [iconicBuild('roman'), iconicBuild('viking')],
    [iconicBuild('aztec'), iconicBuild('knight')],
    [gunner, iconicBuild('knight')],
    [doppel, iconicBuild('aztec')],
    [iconicBuild('viking'), immortal],
    [akali, iconicBuild('knight')],
  ];
}

/** What the golden fights' tactics switches change to, in turn. */
const SWITCH_THENS = [{ range: 'hold', tempo: 'patient' }, { range: 'press' }, { tempo: 'relentless', target: 'head' }, { target: 'legs' }, {}];

/** The build with the n-th condition and change for its tactics switch. */
const withSwitch = (build, n) => ({
  ...build,
  tactics: { ...build.tactics, switch: { when: TACTIC_SWITCHES[n % TACTIC_SWITCHES.length].id, then: SWITCH_THENS[n % SWITCH_THENS.length] } },
});

function fightCases(pool) {
  const cases = [];
  // Every iconic pairing, mirrors included.
  for (const a of WARRIOR_IDS) for (const b of WARRIOR_IDS) cases.push(tracedFight(iconicBuild(a), iconicBuild(b), `golden:iconic:${a}:${b}`, {}));
  // Drafted builds, with some fights starting closer in or timing out early.
  const rng = createRng('golden:fights');
  for (let i = 0; i < 70; i++) {
    const opts = i % 10 === 7 ? { startBand: rng.int(1, 4) } : i % 10 === 9 ? { maxTicks: rng.int(4, 9) } : {};
    // Every arena but the open field, in turn (no rng draw, so other cases don't shift).
    if (i % 10 === 5) opts.arena = ARENA_IDS[1 + (Math.floor(i / 10) % (ARENA_IDS.length - 1))];
    const A = rng.pick(pool);
    const B = rng.pick(pool);
    // Some start with a lingering wound from the run (no rng draw either).
    const carried = i % 10 === 3 ? { ...A, wounds: { [['arms', 'legs', 'torso'][Math.floor(i / 10) % 3]]: 1 + (Math.floor(i / 10) % 2) } } : A;
    // Some have a tactics switch, on either side (no rng draw).
    const k = Math.floor(i / 10);
    cases.push(
      tracedFight(i % 10 === 1 ? withSwitch(carried, k) : carried, i % 10 === 6 ? withSwitch(B, k + 2) : B, `golden:fight:${i}`, opts),
    );
  }
  // Every battle order on a battlefield, on alternate sides (no draws from
  // the cases' rng), and an ambush laid by both.
  const orng = createRng('golden:orders');
  const ranged = pool.filter((b) => b.loadout.ranged);
  ORDER_IDS.forEach((id, j) => {
    const A = { ...orng.pick(ORDERS[id].needs === 'ranged' ? ranged : pool), order: id };
    const B = orng.pick(pool);
    const arena = ARENA_IDS[1 + (j % (ARENA_IDS.length - 1))];
    cases.push(tracedFight(j % 2 ? B : A, j % 2 ? A : B, `golden:order:${id}`, { arena }));
  });
  cases.push(tracedFight({ ...orng.pick(pool), order: 'ambush' }, { ...orng.pick(pool), order: 'ambush' }, 'golden:order:both', {}));
  // Every battle supply (Run.supplyFits ignored: the fight applies what it
  // carries), on alternate sides, and two on each side at once.
  // Weather gear on its battlefield, and (the last case) off it, where it
  // does nothing.
  SUPPLY_IDS.forEach((id, j) => {
    const A = { ...orng.pick(SUPPLIES[id].needs === 'ranged' ? ranged : pool), supplies: [id] };
    const B = orng.pick(pool);
    cases.push(tracedFight(j % 2 ? B : A, j % 2 ? A : B, `golden:supply:${id}`, SUPPLIES[id].arena ? { arena: SUPPLIES[id].arena } : {}));
  });
  cases.push(tracedFight({ ...orng.pick(ranged), supplies: ['oilcloth', 'hobnails'] }, orng.pick(pool), 'golden:supply:offfield', { arena: 'mud' }));
  cases.push(tracedFight({ ...orng.pick(pool), supplies: ['whetstone', 'hot-meal'] }, { ...orng.pick(pool), supplies: ['armor-laces', 'rawhide-rim'] }, 'golden:supply:both', {}));
  // A Last stand's fighter: short of blood, wounds carried.
  cases.push(tracedFight({ ...orng.pick(pool), blood: 45, wounds: { arms: 1, legs: 2 } }, orng.pick(pool), 'golden:stand:hurt', {}));
  cases.push(tracedFight(orng.pick(pool), { ...orng.pick(pool), blood: 12 }, 'golden:stand:low', {}));
  // Team synergies (Duo, data/teams.js; their own rng): each on either
  // side, then all of them beside a supply against one on the other side.
  const trng = createRng('golden:teams');
  TEAM_SYNERGIES.forEach((s, j) => {
    const A = { ...trng.pick(pool), team: [s.id] };
    const B = trng.pick(pool);
    cases.push(tracedFight(j % 2 ? B : A, j % 2 ? A : B, `golden:team:${s.id}`, {}));
  });
  cases.push(tracedFight({ ...trng.pick(pool), team: TEAM_SYNERGIES.map((s) => s.id), supplies: ['whetstone'] }, { ...trng.pick(pool), team: ['old-allies'] }, 'golden:team:all', {}));
  // Battle cries (their own rng): each kind on either side, on the first
  // tick, mid-fight, both at once on one tick, one during a tactics switch,
  // and one called after the fight would have ended (it never comes).
  const crng = createRng('golden:cries');
  const kinds = Object.keys(BATTLE_CRIES);
  const cryCases = [
    [{ t: 1, kind: kinds[0] }, null],
    [null, { t: 4, kind: kinds[1] }],
    [{ t: 6, kind: kinds[1] }, null],
    [null, { t: 3, kind: kinds[0] }],
    [{ t: 5, kind: kinds[0] }, { t: 5, kind: kinds[1] }],
    [{ t: 2, kind: kinds[1] }, null, 'switch'],
    [{ t: 59, kind: kinds[0] }, null],
  ];
  cryCases.forEach(([ca, cb, sw], j) => {
    const A0 = crng.pick(pool);
    const B0 = crng.pick(pool);
    const A = sw ? withSwitch(A0, 0) : A0;
    cases.push(tracedFight(ca ? { ...A, cry: ca } : A, cb ? { ...B0, cry: cb } : B0, `golden:cry:${j}`, {}));
  });
  // Drilled builds (DRILL): late drafts of thin pools, which have spare
  // gold, against a pool build or each other (their own rng).
  const drng = createRng('golden:drill');
  const drilled = ['zulu', 'haudenosaunee', 'comanche'].map((w) => draftBot(w, 14, `golden:drill:${w}`, 'greedy').build);
  if (!drilled.every((b) => b.drill)) throw new Error('drill cases: a late thin-pool draft did not drill');
  drilled.forEach((A, j) => cases.push(tracedFight(A, j === 2 ? drilled[0] : drng.pick(pool), `golden:drill:${j}`, {})));
  // Duel customs (data/customs.js), their own rng: each on drafted builds,
  // with a lingering wound, a battle cry and a battlefield among them.
  const xrng = createRng('golden:customs');
  for (const custom of CUSTOM_IDS) {
    for (let j = 0; j < 8; j++) {
      const A0 = xrng.pick(pool);
      const B = xrng.pick(pool);
      const A = j === 3 ? { ...A0, wounds: { arms: 1, torso: 1 } } : j === 4 ? { ...A0, cry: { t: 2, kind: 'press' } } : A0;
      cases.push(tracedFight(A, B, `golden:custom:${custom}:${j}`, j === 5 ? { custom, arena: 'mud' } : j === 6 ? { custom, maxTicks: 5 } : { custom }));
    }
  }
  // Horses (data/mounts.js), their own rng: each rider on drafted builds,
  // learning their horse in place of their third training.
  const hrng = createRng('golden:horses');
  for (const id of MOUNT_IDS) {
    for (let j = 0; j < 4; j++) {
      const A0 = draftBot(MOUNTS[id].warrior, 4 + 2 * j, `golden:horse:${id}:${j}`, 'smart').build;
      const A = { ...A0, perks: [...A0.perks.filter((p) => !ITEMS[p].mount).slice(0, 2), id] };
      cases.push(tracedFight(A, hrng.pick(pool), `golden:horse:${id}:${j}`, j === 3 ? { arena: 'mud' } : {}));
    }
  }
  // Top up until every rule in REQUIRED_FEATURES shows up at least once.
  const seen = new Set();
  for (const c of cases) for (const f of featuresOf(c)) seen.add(f);
  const specials = specialBuilds();
  // Some outcomes are rare under the current AI (both backing off at once: about 1 in 3,000 fights).
  for (let i = 0; i < 20000 && REQUIRED_FEATURES.some((f) => !seen.has(f)); i++) {
    const [A0, B] = i % 4 ? [rng.pick(pool), rng.pick(pool)] : specials[(i / 4) % specials.length];
    const A = i % 4 === 2 ? withSwitch(A0, Math.floor(i / 4)) : A0;
    const opts = i % 3 === 0 ? { startBand: 3 } : i % 3 === 1 ? { maxTicks: 6 } : {};
    const fx = tracedFight(A, B, `golden:extra:${i}`, opts);
    const fresh = [...featuresOf(fx)].filter((f) => REQUIRED_FEATURES.includes(f) && !seen.has(f));
    if (!fresh.length) continue;
    fresh.forEach((f) => seen.add(f));
    cases.push(fx);
  }
  const missing = REQUIRED_FEATURES.filter((f) => !seen.has(f));
  return { cases, coverage: [...seen].sort(), missing };
}

// ── fight-summaries.json ──────────────────────────────────

function summaryCases(pool) {
  const rng = createRng('golden:summaries');
  return Array.from({ length: 300 }, (_, i) => {
    const builds = { a: rng.pick(pool), b: rng.pick(pool) };
    const seed = `golden:summary:${i}`;
    const r = simulateFight(builds.a, builds.b, seed);
    return { seed, builds, winner: r.winner, method: r.method, ticks: r.ticks, ticksAt: r.ticksAt, final: r.final };
  });
}

// ── runs.json ─────────────────────────────────────────────

/**
 * The bots' gear values (gear-value.js) for drafted loadouts: the loadout's
 * strength, and the gain from each change a shop could offer in each slot
 * (an upgrade, every other item of the warrior's for the slot, nothing).
 */
function gearCases() {
  const out = [];
  WARRIOR_IDS.forEach((warriorId, w) => {
    const rounds = [2, 5, 9, 13][w % 4];
    const run = draftRun(warriorId, rounds, `golden:gear:${warriorId}`, 'smart');
    const gains = [];
    for (const slot of CONSTANTS.GEAR_SLOTS) {
      const cur = run.loadout[slot];
      const entries = ALL_ITEMS.filter((it) => it.culture === WARRIORS[warriorId].culture && it.slot === slot && it.id !== cur?.id).map((it) => ({ id: it.id, q: 1 }));
      if (cur && cur.q < CONSTANTS.MAX_QUALITY) entries.push({ id: cur.id, q: cur.q + 1 });
      if (cur) entries.push(null);
      for (const entry of entries) gains.push({ slot, entry, gain: gearGain(run, slot, entry) });
    }
    out.push({ warriorId, gold: run.gold, loadout: run.loadout, strength: strength(run.loadout, warriorId), gains });
  });
  return out;
}

function draftCases() {
  const out = [];
  WARRIOR_IDS.forEach((warriorId, w) => {
    for (const rounds of [1, 2, 3, 5, 6, 9, 11]) {
      for (const personality of ['smart', 'greedy', 'random']) {
        const seed = `golden:bot:${warriorId}:${rounds}:${personality}`;
        // What smart bots know of their foe, for the battle order (styleOf):
        // nothing, the warrior, or the style of the build it last showed.
        const foes = [null, WARRIOR_IDS[(w + rounds) % WARRIOR_IDS.length], { style: 'ranged' }, { style: 'melee' }];
        const foe = personality === 'smart' ? foes[(w + rounds) % foes.length] : null;
        const run = draftRun(warriorId, rounds, seed, personality, foe);
        out.push({ warriorId, rounds, seed, personality, foe, build: Run.toBuild(run), gold: run.gold });
      }
    }
  });
  // Melee builds that meet a ranged foe are rare once bots have shopped a
  // while: find a few that lay an ambush.
  let ambushes = 0;
  for (let k = 0; k < 400 && ambushes < 3; k++) {
    const warriorId = ['landsknecht', 'knight', 'spartan'][k % 3];
    const rounds = 2 + (k % 5);
    const seed = `golden:bot:ambush:${k}`;
    const run = draftRun(warriorId, rounds, seed, 'smart', 'mongol');
    if (run.order !== 'ambush') continue;
    ambushes++;
    out.push({ warriorId, rounds, seed, personality: 'smart', foe: 'mongol', build: Run.toBuild(run), gold: run.gold });
  }
  const smart = out.filter((c) => c.personality === 'smart');
  const need = {
    'a smart bot banks gold': smart.some((c) => c.gold >= 10),
    'a smart bot orders for a ranged foe': smart.some((c) => c.build.order && ORDERS[c.build.order].bot.foe === 'ranged'),
    'a smart bot orders for a melee foe': smart.some((c) => c.build.order && ORDERS[c.build.order].bot.foe === 'melee'),
    'a smart bot issues a general order': smart.some((c) => c.build.order && ORDERS[c.build.order].bot.foe === 'any'),
    'a bot drills': out.some((c) => c.build.drill),
  };
  for (const [what, ok] of Object.entries(need)) if (!ok) throw new Error(`draft cases: no case where ${what}`);
  return out;
}

function opponentCases() {
  const out = [];
  for (let k = 0; k < 5; k++)
    for (const round of [1, 3, 6, 9]) {
      const foe = [null, WARRIOR_IDS[k + round], { style: 'melee' }, { style: 'ranged' }, null][k];
      out.push({ seed: `golden:opp:${k}`, round, foe, ...opponentFor(`golden:opp:${k}`, round, foe) });
    }
  return out;
}

/**
 * Warrior drafts: the draft as created (bots ahead of the player picked),
 * a refused pick of a taken warrior, the player's pick, a refused second
 * pick, the finished draft, the run it starts, and that run's rival in
 * several rounds.
 */
function lobbyCases() {
  const out = [];
  for (let k = 0; k < 8; k++) {
    const seed = `golden:lobby:${k}`;
    const draft = Lobby.createDraft(seed);
    const created = structuredClone(draft);
    const available = Lobby.available(draft);
    const choice = createRng(`golden:lobby-pick:${k}`).pick(available);
    const taken = Object.values(draft.picks)[0] ?? null;
    const ops = [];
    if (taken) ops.push({ pick: taken, result: Lobby.pick(draft, taken) });
    ops.push({ pick: choice, result: Lobby.pick(draft, choice) });
    ops.push({ pick: choice, result: Lobby.pick(draft, choice) });
    const run = Lobby.startRun(draft);
    const startRun = structuredClone(run);
    // Rounds 4 and 8 bring the loot champions; 10 wins, the final one.
    const opponents = [[1], [2], [4], [5], [6], [8], [10], [13, Run.RULES.winsToFinish]].map(([round, wins = 0]) => {
      run.round = round;
      run.wins = wins;
      return { round, wins, ...opponentForRun(run) };
    });
    const arenas = Array.from({ length: 10 }, (_, r) => arenaFor(seed, r + 1));
    out.push({ seed, created, available, ops, draft: structuredClone(draft), lobby: Lobby.lobbyOf(draft), run: startRun, opponents, arenas });
  }
  return out;
}

/**
 * Unlocks: drafts for a part-recruited roster (the field, what you may
 * pick, a refused pick of a warrior you haven't recruited, your pick), and
 * a profile through a series of fights, then migrations of saved profiles.
 */
function unlockCases() {
  const drafts = [];
  const rosters = [UNLOCK_RULES.starting, [...UNLOCK_RULES.starting, 'gladiator', 'maori', 'inca']];
  for (let k = 0; k < 16; k++) {
    const unlocked = rosters[k % 2];
    const seed = `golden:unlock:${k}`;
    const draft = Lobby.createDraft(seed, unlocked);
    const created = structuredClone(draft);
    const pickable = Lobby.pickable(draft);
    const ops = [];
    const lockedFree = Lobby.available(draft).find((w) => draft.locked?.includes(w));
    if (lockedFree) ops.push({ pick: lockedFree, result: Lobby.pick(draft, lockedFree) });
    ops.push({ pick: pickable[0], result: Lobby.pick(draft, pickable[0]) });
    drafts.push({ seed, unlocked, created, pickable, ops, draft: structuredClone(draft) });
  }
  const swapped = drafts.some((c) => c.created.offered.join() !== Lobby.createDraft(c.seed).offered.join());
  const refused = drafts.some((c) => c.ops.length > 1);
  if (!swapped || !refused) throw new Error(`unlock cases: swapped ${swapped}, refused ${refused}`);

  const profile = Unlocks.createProfile();
  const created = structuredClone(profile);
  const fights = [
    ['gladiator', 'loss'], ['gladiator', 'win'], ['samurai', 'win'], ['gladiator', 'draw'], ['gladiator', 'win'],
    ['gladiator', 'win'], ['maori', 'win'], ['bogus', 'win'], ['apache', 'win'], ['maori', 'win'],
  ].map(([opponent, outcome], i) => ({
    opponent,
    outcome,
    result: Unlocks.recordFight(profile, opponent, outcome, i % 3 ? `golden:unlock-run:${i}` : null),
    profile: structuredClone(profile),
    progress: Unlocks.recruitProgress(profile, opponent === 'bogus' ? 'inca' : opponent),
  }));
  const saved = [
    null,
    { version: 2, unlocked: [] },
    { version: 1, unlocked: ['gladiator', 'bogus'], wins: { maori: 1, samurai: 3, inca: 'x', gladiator: 1 }, recruitedIn: { gladiator: 'seed', inca: 'x' } },
    { version: 1, unlocked: [], wins: null },
  ];
  return {
    drafts,
    profile: { created, fights, locked: Unlocks.lockedIds(profile) },
    migrations: saved.map((p) => ({ saved: p, migrated: Unlocks.migrateProfile(structuredClone(p)) })),
  };
}

/**
 * Achievements: checkAchievements on a profile and a run as it stands,
 * after a fight or after shopping, with what it earned and the profile
 * after. From bot careers (playRun, recruiting as they go: every check
 * that earned something, and a sample of those that didn't), then runs
 * set up for what bots never or only sometimes do (a daily, a market
 * rush, a winning streak, a flawless crowned finish), so a balance change
 * can't leave one unearned. Every achievement must be earned in some case.
 */
function achievementCases() {
  const cases = [];
  let n = 0;
  const check = (profile, run, fight) => {
    const before = structuredClone(profile);
    const runBefore = structuredClone(run);
    const earned = checkAchievements(profile, run, fight);
    if (earned.length || n++ % 13 === 0) {
      cases.push({
        profile: before,
        run: runBefore,
        fight,
        earned,
        after: structuredClone(profile),
        progress: Object.fromEntries(['five-banners', 'full-muster', 'first-blood'].map((id) => [id, achievementProgress(profile, id)])),
      });
    }
  };
  const profile = Unlocks.createProfile();
  for (let k = 0; k < 10; k++) {
    playRun(`golden:ach:${k}`, 'smart', profile.unlocked, {
      onShop: (r) => check(profile, r, null),
      onFight: (r, f) => {
        Unlocks.recordFight(profile, f.opponent, f.outcome, r.seed);
        check(profile, r, { outcome: f.outcome, blood: f.blood, ticks: f.ticks });
      },
    });
  }
  // A market rush: the top tier by round 3.
  const rush = Run.createRun('viking', 'golden:ach:rush');
  for (let i = 0; i < 3; i++) {
    Run.upgradeMarket(rush);
    Run.recordResult(rush, 'win');
  }
  check(Unlocks.createProfile(), rush, null);
  // A daily finished without a loss, both loot champions beaten, the
  // final champion beaten untouched in two ticks; a fifth warrior finished
  // and the whole roster recruited.
  const done = Run.createRun('knight', 'golden:ach:done');
  const champs = Run.championsForRun(done);
  done.history = [
    { round: 4, outcome: 'win', champion: champs.loot[0] },
    { round: 8, outcome: 'win', champion: champs.loot[1] },
    { round: 13, outcome: 'win', champion: champs.final },
  ];
  Object.assign(done, { wins: 10, status: 'won', crowned: true, daily: '2026-12-03', gold: 31 });
  const veteran = { ...Unlocks.createProfile(), unlocked: [...WARRIOR_IDS], finishedWith: ['samurai', 'viking', 'roman', 'mongol'] };
  check(veteran, done, { outcome: 'win', blood: 100, ticks: 2 });
  // A winning streak, mid-run.
  const roll = Run.createRun('mongol', 'golden:ach:roll');
  Object.assign(roll, { round: 7, wins: 6, losses: 1, streak: ACHIEVEMENT_RULES.streak });
  check(Unlocks.createProfile(), roll, { outcome: 'win', blood: 41, ticks: 9 });
  // Finished on the last life, after a close call.
  const close = Run.createRun('zulu', 'golden:ach:close');
  Object.assign(close, { wins: 10, losses: 4, lives: 1, status: 'won' });
  check(Unlocks.createProfile(), close, { outcome: 'win', blood: 3, ticks: 14 });
  // A matched set: four synergies at once (full harness, white harness,
  // sword and board, clinch fighter), which bot careers reach only by luck.
  const matched = Run.createRun('knight', 'golden:ach:matched');
  matched.loadout = kitToLoadout({
    main: 'arming-sword', dagger: 'rondel-dagger', shield: 'heater-shield',
    head: 'bascinet', torso: 'plate-cuirass', arms: 'vambraces', legs: 'greaves',
  });
  matched.perks = ['ringen'];
  check(Unlocks.createProfile(), matched, null);
  // Real rivalries: a Mamluk beats a Mongol, as at Ain Jalut; a Mongol beats
  // a Mamluk, the other way; a Mongol loses to one; a Zulu, who has no
  // rival in the roster, beats a Mongol.
  for (const [you, them, outcome] of [['mamluk', 'mongol', 'win'], ['mongol', 'mamluk', 'win'], ['mongol', 'mamluk', 'loss'], ['zulu', 'mongol', 'win']]) {
    const r = Run.createRun(you, `golden:ach:rival:${you}:${outcome}`);
    r.history = [{ round: 1, outcome, opponent: them }];
    const p = Unlocks.createProfile();
    if (outcome === 'loss') p.achievements['first-blood'] = 'x';
    check(p, r, { outcome, blood: 40, ticks: 9 });
  }
  const missing = ACHIEVEMENT_IDS.filter((id) => !cases.some((c) => c.earned.includes(id)));
  if (missing.length) throw new Error(`achievement cases never earn: ${missing.join(', ')}`);
  return cases;
}

/**
 * Scripted runs: a seeded sequence of player operations, with the result and
 * the whole run object after each. The port replays `ops` and compares.
 */
function runScriptCases() {
  return WARRIOR_IDS.map((warriorId, n) => {
    const seed = `golden:run:${warriorId}`;
    const run = Run.createRun(warriorId, seed);
    // Half keep an action log (verify.js), which the port must write the same.
    if (n % 2 === 0) run.log = [];
    const initial = structuredClone(run);
    const rng = createRng(`golden:ops:${warriorId}`);
    const steps = [];
    for (let i = 0; i < 45 && run.status === 'shopping'; i++) {
      const roll = rng.next();
      let op;
      let result;
      if (roll < 0.4) {
        op = ['buy', rng.int(0, Run.RULES.shopSize)];
        result = Run.buy(run, op[1]);
      } else if (roll < 0.52) {
        op = ['reroll'];
        result = Run.reroll(run);
      } else if (roll < 0.6) {
        op = ['sellSlot', rng.pick(CONSTANTS.GEAR_SLOTS)];
        result = Run.sellSlot(run, op[1]);
      } else if (roll < 0.65) {
        op = ['sellPerk', run.perks.length && rng.chance(0.8) ? rng.pick(run.perks) : 'not-a-perk'];
        result = Run.sellPerk(run, op[1]);
      } else if (roll < 0.69) {
        const key = rng.pick(Object.keys(TACTIC_OPTIONS));
        op = ['setTactic', key, rng.chance(0.85) ? rng.pick(TACTIC_OPTIONS[key]).id : 'bogus'];
        result = Run.setTactic(run, op[1], op[2]);
      } else if (roll < 0.72) {
        const key = rng.pick(['when', 'when', ...Object.keys(TACTIC_OPTIONS), 'bogus']);
        const values = key === 'when' ? [...TACTIC_SWITCHES.map((c) => c.id), null] : [...(TACTIC_OPTIONS[key] ?? []).map((o) => o.id), null];
        op = ['setSwitch', key, rng.chance(0.9) ? rng.pick(values) : 'bogus'];
        result = Run.setSwitch(run, op[1], op[2]);
      } else if (roll < 0.78) {
        op = ['takeEvent'];
        result = Run.takeEvent(run);
      } else if (roll < 0.8) {
        op = [rng.pick(['pickDiscovery', 'skipDiscovery', 'sellRelic'])];
        if (op[0] === 'pickDiscovery') op.push(rng.int(0, Run.RULES.discoverChoices));
        if (op[0] === 'sellRelic') op.push(run.relics.length && rng.chance(0.8) ? rng.pick(run.relics) : 'not-a-relic');
        result = op[0] === 'pickDiscovery' ? Run.pickDiscovery(run, op[1]) : op[0] === 'skipDiscovery' ? Run.skipDiscovery(run) : Run.sellRelic(run, op[1]);
      } else if (roll < 0.82) {
        op = ['upgradeMarket'];
        result = Run.upgradeMarket(run);
      } else if (roll < 0.85) {
        op = ['toggleFreeze'];
        result = Run.toggleFreeze(run);
      } else if (roll < 0.89) {
        op = ['setOrder', rng.pick([...ORDER_IDS, null, 'bogus'])];
        result = Run.setOrder(run, op[1]);
      } else if (roll < 0.92) {
        op = ['drill'];
        result = Run.drill(run);
      } else if (roll < 0.94) {
        op = ['council'];
        result = Run.council(run);
      } else {
        op = ['recordResult', rng.pick(['win', 'win', 'loss', 'draw'])];
        // Most wins beat a build, for the spoils of war.
        const beaten = op[1] === 'win' && rng.chance(0.7) ? draftBot(rng.pick(WARRIOR_IDS), run.round, `golden:beaten:${warriorId}:${i}`, 'greedy').build : null;
        if (beaten) op.push(beaten);
        Run.recordResult(run, op[1], {}, beaten);
        result = null;
      }
      steps.push({ op, result, run: structuredClone(run) });
    }
    return { warriorId, seed, initial, steps };
  });
}

/**
 * A run that buys training until all three slots are full, drawing fights to
 * get gold. Note: the 'perks-full' refusal in Run.buy can't happen today,
 * because every warrior has exactly three perks and owned ones leave the shop.
 */
function perkHunterScript() {
  const warriorId = 'samurai';
  const seed = 'golden:run:perks';
  const run = Run.createRun(warriorId, seed);
  const initial = structuredClone(run);
  const steps = [];
  const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
  for (let i = 0; i < 80 && run.status === 'shopping' && run.perks.length < Run.RULES.maxPerks; i++) {
    const slot = run.shop.findIndex((id) => id && ITEMS[id].kind === 'perk' && ITEMS[id].cost <= run.gold);
    if (slot >= 0) {
      step(['buy', slot], Run.buy(run, slot));
    } else if (run.gold >= Run.RULES.rerollCost + 4) step(['reroll'], Run.reroll(run));
    else {
      Run.recordResult(run, 'draw');
      step(['recordResult', 'draw'], null);
    }
  }
  return { warriorId, seed, initial, steps };
}

/**
 * The munus (data/customs.js): a loss the crowd spares (method missio)
 * keeps its life; the others cost one. The op carries the fight's summary.
 */
function munusScript() {
  const warriorId = 'gladiator';
  const seed = 'golden:run:munus';
  const run = Run.createRun(warriorId, seed);
  const initial = structuredClone(run);
  const steps = [];
  for (const method of ['missio', 'iugula', 'missio', 'killed', 'missio']) {
    Run.recordResult(run, 'loss', { method });
    steps.push({ op: ['recordResult', 'loss', null, { method }], result: null, run: structuredClone(run) });
  }
  return { warriorId, seed, initial, steps };
}

/**
 * Undoing purchases (a logged run): two buys, a tactic, two undos, one too
 * many; buys that replace and upgrade, undone; then a reroll settles a buy.
 */
/**
 * Battle cries: one called, a second refused, an unknown one, ticks out of
 * range, spent by the fight, called again the next round; and none once
 * the run is over.
 */
function cryScript() {
  const warriorId = 'viking';
  const seed = 'golden:run:cry';
  const run = Run.createRun(warriorId, seed);
  run.log = [];
  const initial = structuredClone(run);
  const steps = [];
  const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
  const cry = (t, kind) => step(['battleCry', t, kind], Run.battleCry(run, t, kind));
  cry(0, 'press');
  cry(Run.RULES.maxCryTick + 1, 'press');
  cry(3, 'charge');
  cry(5, 'press');
  cry(6, 'fallback');
  Run.recordResult(run, 'loss');
  step(['recordResult', 'loss'], null);
  cry(Run.RULES.maxCryTick, 'fallback');
  for (let i = 0; i < 12 && run.status === 'shopping'; i++) {
    Run.recordResult(run, 'loss');
    step(['recordResult', 'loss'], null);
  }
  cry(2, 'press');
  return { warriorId, seed, initial, steps };
}

function undoScript() {
  const warriorId = 'knight';
  const seed = 'golden:run:undo';
  const run = Run.createRun(warriorId, seed);
  run.log = [];
  const initial = structuredClone(run);
  const steps = [];
  const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
  const affordable = () => run.shop.findIndex((id, k) => id && Run.previewBuy(run, k).cost <= run.gold);
  for (let round = 0; round < 4 && run.status === 'shopping'; round++) {
    for (let n = 0; n < 2; n++) {
      const i = affordable();
      if (i >= 0) step(['buy', i], Run.buy(run, i));
    }
    step(['setTactic', 'tempo', 'patient'], Run.setTactic(run, 'tempo', 'patient'));
    step(['undoBuy'], Run.undoBuy(run));
    if (round % 2 === 0) step(['undoBuy'], Run.undoBuy(run));
    step(['undoBuy'], Run.undoBuy(run));
    const i = affordable();
    if (i >= 0) step(['buy', i], Run.buy(run, i));
    if (run.gold >= Run.rerollCost(run)) step(['reroll'], Run.reroll(run));
    step(['undoBuy'], Run.undoBuy(run));
    Run.recordResult(run, 'win');
    step(['recordResult', 'win'], null);
  }
  return { warriorId, seed, initial, steps };
}

/**
 * Battle supplies: pack one, the same again, one needing a ranged weapon
 * without one, past the most, unpack one, an unknown one, one you can't
 * afford, then the fight spends them.
 */
function supplyScript() {
  const warriorId = 'viking';
  const seed = 'golden:run:supplies';
  const run = Run.createRun(warriorId, seed);
  const initial = structuredClone(run);
  const steps = [];
  const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
  step(['buySupply', 'whetstone'], Run.buySupply(run, 'whetstone'));
  step(['buySupply', 'whetstone'], Run.buySupply(run, 'whetstone'));
  if (run.loadout.ranged) step(['sellSlot', 'ranged'], Run.sellSlot(run, 'ranged'));
  step(['buySupply', 'spare-quiver'], Run.buySupply(run, 'spare-quiver'));
  step(['buySupply', 'hot-meal'], Run.buySupply(run, 'hot-meal'));
  step(['buySupply', 'armor-laces'], Run.buySupply(run, 'armor-laces'));
  step(['dropSupply', 'whetstone'], Run.dropSupply(run, 'whetstone'));
  step(['dropSupply', 'whetstone'], Run.dropSupply(run, 'whetstone'));
  step(['buySupply', 'bogus'], Run.buySupply(run, 'bogus'));
  step(['buySupply', 'hobnails'], Run.buySupply(run, 'hobnails'));
  step(['buySupply', 'rawhide-rim'], Run.buySupply(run, 'rawhide-rim'));
  step(['dropSupply', 'hot-meal'], Run.dropSupply(run, 'hot-meal'));
  for (let i = 0; i < 40 && run.gold > 0; i++) step(['reroll'], Run.reroll(run));
  step(['buySupply', 'whetstone'], Run.buySupply(run, 'whetstone'));
  Run.recordResult(run, 'win');
  step(['recordResult', 'win'], null);
  step(['buySupply', 'whetstone'], Run.buySupply(run, 'whetstone'));
  step(['dropSupply', 'whetstone'], Run.dropSupply(run, 'whetstone'));
  return { warriorId, seed, initial, steps };
}

/**
 * Battle orders: issue one, change it, withdraw it, an unknown one, stakes
 * without a ranged weapon, an order you can't afford, then one spent in a
 * fight.
 */
function orderScript() {
  const warriorId = 'mongol';
  const seed = 'golden:run:orders';
  const run = Run.createRun(warriorId, seed);
  const initial = structuredClone(run);
  const steps = [];
  const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
  for (const id of ['night-raid', 'scouts', null, 'bogus']) step(['setOrder', id], Run.setOrder(run, id));
  step(['sellSlot', 'ranged'], Run.sellSlot(run, 'ranged'));
  step(['setOrder', 'stakes'], Run.setOrder(run, 'stakes'));
  for (let i = 0; i < 40 && run.gold >= ORDERS.ambush.cost; i++) {
    const slot = run.shop.findIndex((id) => id && ITEMS[id].cost <= run.gold);
    const bought = slot >= 0 ? Run.buy(run, slot) : { ok: false };
    if (bought.ok) step(['buy', slot], bought);
    else step(['reroll'], Run.reroll(run));
  }
  step(['setOrder', 'ambush'], Run.setOrder(run, 'ambush'));
  Run.recordResult(run, 'win');
  step(['recordResult', 'win'], null);
  step(['setOrder', 'battle-fury'], Run.setOrder(run, 'battle-fury'));
  Run.recordResult(run, 'loss');
  step(['recordResult', 'loss'], null);
  return { warriorId, seed, initial, steps };
}

/** Saves from before bought market tiers and streaks, and what migrate makes of them. */
function migrationCases() {
  return [1, 3, 4, 7].map((round, i) => {
    const run = Run.createRun(WARRIOR_IDS[i], `golden:migrate:${i}`);
    run.round = round;
    run.history = ['win', 'loss', 'loss', 'draw', 'win', 'win'].slice(0, round - 1).map((outcome, r) => ({ round: r + 1, outcome }));
    for (const k of ['market', 'marketSince', 'frozen', 'streak']) delete run[k];
    return { before: structuredClone(run), after: Run.migrate(run) };
  });
}

/**
 * A run that climbs to the top market tier for relics: buys them, fills the
 * slots and sells one, and tops up tier-2+ gear to ★★★ for masterwork
 * discoveries, picking some and skipping others. Wins pay its way.
 */
/** focus: 'econ' hunts the economy relics and banks gold; 'masterwork' tops up gear to ★★★. */
function relicHunterScript(warriorId, seed, focus) {
  const run = Run.createRun(warriorId, seed);
  const initial = structuredClone(run);
  const steps = [];
  const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
  const ECON = focus === 'econ' ? ['plunder-rights', 'war-chest', 'quartermaster'] : [];
  for (let i = 0; i < 160 && run.status === 'shopping'; i++) {
    if (run.discoveries.length) {
      if (i % 3) step(['pickDiscovery', i % Run.RULES.discoverChoices], Run.pickDiscovery(run, i % Run.RULES.discoverChoices));
      else step(['skipDiscovery'], Run.skipDiscovery(run));
      continue;
    }
    const price = Run.marketPrice(run);
    if (price != null && price <= run.gold) {
      step(['upgradeMarket'], Run.upgradeMarket(run));
      continue;
    }
    // The economy relics first: make room for one if it's on offer.
    const relicAt = run.shop.findIndex((id) => id && ITEMS[id].kind === 'relic');
    const offer = relicAt >= 0 ? run.shop[relicAt] : null;
    if (focus === 'econ' && offer && ITEMS[offer].cost <= run.gold) {
      const spare = run.relics.find((id) => !ECON.includes(id));
      if (run.relics.length >= Run.RULES.maxRelics && ECON.includes(offer) && spare) {
        step(['sellRelic', spare], Run.sellRelic(run, spare));
        continue;
      }
      if (run.relics.length < Run.RULES.maxRelics || i % 5 === 0) {
        step(['buy', relicAt], Run.buy(run, relicAt));
        continue;
      }
    }
    if (focus === 'econ' && run.relics.includes('quartermaster') && run.rerolls === 0) {
      step(['reroll'], Run.reroll(run));
      continue;
    }
    // With the war chest, bank gold for the higher interest.
    const banking = focus === 'econ' && run.relics.includes('war-chest') && run.gold < 30;
    const gear = (action) =>
      run.shop.findIndex((id) => {
        if (!id || ITEMS[id].kind === 'relic' || ITEMS[id].cost > run.gold || ITEMS[id].tier < 2) return false;
        const p = Run.previewItem(run, id);
        return action ? p.action === action : p.action !== 'perks-full';
      });
    // Masterworks come from topping up gear already held.
    const slot = banking ? -1 : focus === 'masterwork' && gear('upgrade') >= 0 ? gear('upgrade') : gear(null);
    if (slot >= 0) step(['buy', slot], Run.buy(run, slot));
    else if (!banking && run.gold >= Run.rerollCost(run) + 6) step(['reroll'], Run.reroll(run));
    else {
      Run.recordResult(run, focus === 'econ' ? (run.round % 4 ? 'win' : 'draw') : run.round % 3 ? 'draw' : 'win');
      step(['recordResult', run.history.at(-1).outcome], null);
    }
  }
  return { warriorId, seed, initial, steps };
}

/** Relic hunts on a few seeds, checked to cover every relic rule the port must match. */
function relicScripts() {
  const scripts = [
    relicHunterScript('viking', 'golden:run:relics', 'econ'),
    relicHunterScript('zulu', 'golden:run:relics:2', 'econ'),
    relicHunterScript('knight', 'golden:run:masterwork', 'masterwork'),
  ];
  const seen = new Set();
  for (const s of scripts) {
    for (const st of s.steps) {
      const { run } = st;
      if (st.result && !st.result.ok && st.result.error.startsWith('Relic slots full')) seen.add('relics-full');
      if (run.lastIncome?.plunder) seen.add('plunder');
      if (run.lastIncome?.interest > Run.RULES.interestMax) seen.add('war-chest');
      if (st.op[0] === 'reroll' && run.relics.includes('quartermaster') && run.rerolls === 1) seen.add('free-reroll');
      if (st.op[0] === 'pickDiscovery' && st.result.ok) seen.add('discover');
    }
  }
  const missing = ['relics-full', 'plunder', 'war-chest', 'free-reroll', 'discover'].filter((k) => !seen.has(k));
  if (missing.length) throw new Error(`Relic scripts miss: ${missing.join(', ')}`);
  return scripts;
}

/** Every champion's build as a loot champion at round 4 and as the final one at round 13. */
function championCases() {
  return CHAMPION_IDS.flatMap((id) =>
    [
      ['loot', 4],
      ['final', 13],
    ].map(([kind, round]) => {
      const seed = `golden:champion:${id}`;
      return { seed, round, champ: { id, kind }, opponent: championOpponent(seed, round, { id, kind }) };
    }),
  );
}

/**
 * Runs to the final champion: loot champions beaten (a relic chosen) or
 * lost to, then the final won (crowned) or lost. Checked to cover every
 * champion rule the port must match.
 */
function championScripts() {
  const scripts = [];
  const seen = new Set();
  for (const [warriorId, seed, loot, final] of [
    ['viking', 'golden:run:crown', ['win', 'loss'], 'win'],
    ['zulu', 'golden:run:crown:2', ['loss', 'win'], 'loss'],
    ['celt', 'golden:run:crown:3', ['draw', 'win'], 'draw'],
  ]) {
    const run = Run.createRun(warriorId, seed);
    const initial = structuredClone(run);
    const steps = [];
    const step = (op, result) => steps.push({ op, result, run: structuredClone(run) });
    let k = 0;
    for (let i = 0; i < 60 && run.status === 'shopping'; i++) {
      if (run.discoveries.length) {
        step(['pickDiscovery', i % Run.RULES.discoverChoices], Run.pickDiscovery(run, i % Run.RULES.discoverChoices));
        continue;
      }
      const slot = run.shop.findIndex((id) => id && ITEMS[id].cost <= run.gold && Run.previewItem(run, id).action !== 'perks-full');
      if (slot >= 0 && i % 2) {
        step(['buy', slot], Run.buy(run, slot));
        continue;
      }
      const champ = Run.championRound(run);
      const outcome = champ?.kind === 'final' ? final : champ ? loot[k++] : i % 5 === 4 ? 'loss' : 'win';
      Run.recordResult(run, outcome);
      step(['recordResult', outcome], null);
      if (champ?.kind === 'loot') seen.add(`loot-${outcome}`);
      if (champ?.kind === 'final') seen.add(`final-${outcome}`);
      if (champ && run.discoveries.at(-1)?.reason === 'champion') seen.add('reward');
    }
    if (run.status !== 'won') throw new Error(`Champion script ${seed} ended ${run.status}`);
    scripts.push({ warriorId, seed, initial, steps });
  }
  const missing = ['loot-win', 'loot-loss', 'loot-draw', 'final-win', 'final-loss', 'final-draw', 'reward'].filter((k) => !seen.has(k));
  if (missing.length) throw new Error(`Champion scripts miss: ${missing.join(', ')}`);
  return scripts;
}

function runCases() {
  return {
    rules: Run.RULES,
    legacyTier: Array.from({ length: 10 }, (_, i) => Run.legacyTier(i + 1)),
    streakBonus: Array.from({ length: 13 }, (_, i) => Run.streakBonus(i - 6)),
    migrations: migrationCases(),
    interest: Array.from({ length: 25 }, (_, g) => Run.interestFor(g)),
    possibleSynergies: Object.fromEntries(WARRIOR_IDS.map((w) => [w, synergiesFor(w, WARRIORS[w].culture).map((s) => s.id)])),
    championPicks: Object.fromEntries(WARRIOR_IDS.map((w) => [w, Run.championsForRun({ seed: `golden:champs:${w}`, warriorId: w })])),
    rivalFights: Array.from({ length: 16 }, (_, r) => Lobby.rivalFights(r + 1)),
    drafts: draftCases(),
    champions: championCases(),
    opponents: opponentCases(),
    lobbies: lobbyCases(),
    unlocks: unlockCases(),
    achievements: achievementCases(),
    scripts: orderCoverage([...runScriptCases(), perkHunterScript(), orderScript(), supplyScript(), undoScript(), cryScript(), munusScript(), ...relicScripts(), ...championScripts()]),
  };
}

/**
 * The run scripts must issue, change and withdraw battle orders, hit each
 * refusal, and spend one in a fight.
 */
function orderCoverage(scripts) {
  const seen = new Set();
  for (const s of scripts) {
    let held = s.initial.order ?? null;
    for (const st of s.steps) {
      if (st.op[0] === 'setOrder') {
        if (!st.result.ok) seen.add(`refused:${st.result.error}`);
        else if (st.op[1] == null) seen.add(held ? 'withdrawn' : 'none');
        else seen.add(held && held !== st.op[1] ? 'changed' : 'issued');
      }
      if (st.op[0] === 'recordResult' && held) seen.add('spent');
      held = st.run.order ?? null;
    }
  }
  const need = ['issued', 'changed', 'withdrawn', 'spent', 'refused:Unknown order.', 'refused:Not enough gold.', 'refused:It needs a ranged weapon.'];
  const missing = need.filter((k) => !seen.has(k));
  if (missing.length) throw new Error(`Run scripts miss battle order cases: ${missing.join(', ')}`);
  return scripts;
}

// ── matchups.json ─────────────────────────────────────────

function matchupCases() {
  const pick = ({ n, wins, draws, methods, avgTicks, killers }) => ({ n, wins, draws, methods, avgTicks, killers });
  return [
    { kind: 'drafted', a: 'roman', b: 'spartan', opts: { n: 40, round: 6, seed: 'golden:m1' } },
    { kind: 'drafted', a: 'samurai', b: 'aztec', opts: { n: 40, round: 3, seed: 'golden:m2' } },
    { kind: 'iconic', a: 'knight', b: 'viking', opts: { n: 60, seed: 'golden:m3' } },
  ].map((m) => ({
    ...m,
    result: pick(
      m.kind === 'drafted'
        ? runDraftedMatchup(m.a, m.b, m.opts)
        : runMatchup(iconicBuild(m.a), iconicBuild(m.b), m.opts),
    ),
  }));
}

/** Debates (runDebate): every field of the result but the sample fight, and its verdict. */
function debateCases() {
  const build = draftBot('celt', 6, 'golden:debate-build', 'smart').build;
  return [
    { a: { from: 'kit', warrior: 'samurai' }, b: { from: 'drafts', warrior: 'knight' }, round: 9, arena: null, n: 40, seed: 'golden:d1' },
    { a: { from: 'drafts', warrior: 'roman' }, b: { from: 'drafts', warrior: 'spartan' }, round: 6, arena: 'mud', n: 30, seed: 'golden:d2' },
    { a: { from: 'build', build, name: 'Brennus' }, b: { from: 'kit', warrior: 'zulu' }, round: 3, arena: 'forest', n: 30, seed: 'golden:d3' },
    { a: { from: 'kit', warrior: 'viking' }, b: { from: 'kit', warrior: 'viking' }, round: 6, arena: 'night', n: 20, seed: 'golden:d4' },
  ].map((spec) => {
    const { sample, ...result } = runDebate(spec);
    return { kind: 'debate', spec, result, verdict: verdict(result) };
  });
}

// ── text.json ─────────────────────────────────────────────

/** Player-facing text: the fight log and breakdown for every golden fight, and every item's stat line. */
function textCases(fights) {
  return [
    ...fights.map((fx) => {
      const result = { ...fx.result, events: fx.events };
      return { kind: 'fight', seed: fx.seed, log: formatLog(result), breakdown: breakdownLines(result) };
    }),
    ...ALL_ITEMS.flatMap((item) => [1, 2, 3].map((q) => ({ kind: 'item', id: item.id, q, text: describeItem(item, q) }))),
  ];
}

// ── Main ──────────────────────────────────────────────────

/** Every output file as { repo-relative path: contents }. */
/**
 * Ghosts (bot.js ghostOpponent): a drafted run with ghosts in some rounds,
 * one a bad code, one on a loot champion's round, one a live opponent the
 * run fights as side b, and the opponent each round meets, with the fight
 * as the run sees it (fightOpponent, mirrored for side b).
 */
function ghostCases() {
  const out = [];
  for (const [i, seed] of ['golden:ghost:1', 'golden:ghost:2'].entries()) {
    const draft = Lobby.createDraft(seed, null);
    Lobby.pick(draft, Lobby.pickable(draft)[i]);
    const run = Lobby.startRun(draft);
    const build = draftBot(WARRIOR_IDS[5 + i], 3, `${seed}:g`, 'smart').build;
    run.ghosts = {
      2: { id: 'g2', name: 'Their Mongol', code: encodeBuild({ build, name: 'Ignored', round: 2 }) },
      3: { id: 'g3', code: encodeBuild({ build, name: 'From the code', round: 3 }) },
      4: { id: 'g4', code: encodeBuild({ build }) },
      5: { id: 'bad', code: 'DUEL-nope' },
      6: { id: 'g6', name: 'Live', code: encodeBuild({ build, round: 6 }), side: 'b' },
    };
    for (let round = 1; round <= 6; round++) {
      run.round = round;
      const opponent = opponentForRun(run);
      const names = { a: 'Mine', b: 'Theirs' };
      const r = fightOpponent(Run.toBuild(run), opponent, `${run.seed}:fight:${round}`, { ...fightRulesForRun(run), names });
      const fight = { winner: r.winner, method: r.method, ticks: r.ticks, names: r.names, final: r.final, builds: r.builds,
        events: r.events.filter((e) => e.type !== 'tick').slice(0, 12) };
      out.push({ run: structuredClone(run), opponent, fight });
    }
  }
  if (out[1].opponent.personality !== 'ghost' || out[3].opponent.personality !== 'champion') throw new Error('ghost cases');
  if (out[5].opponent.side !== 'b' || out[5].fight.names.a !== 'Mine') throw new Error('ghost side b case');
  return out;
}

/**
 * Heroic levels: runs drafted at a level (prices, the next round's income,
 * opponents with and without a lobby, champions), then crowns unlocking
 * levels in a profile.
 */
function heroicCases() {
  const out = [];
  [1, 3, 5, 7, 9, 10].forEach((level, k) => {
    const seed = `golden:heroic:${k}`;
    const draft = Lobby.createDraft(seed, null);
    Lobby.pick(draft, Lobby.pickable(draft)[k % 3]);
    draft.heroic = level;
    const run = Lobby.startRun(draft);
    const created = structuredClone(run);
    const econ = { reroll: Run.rerollCost(run), market: Run.marketPrice(run), interestMax: Run.interestMax(run), interest: Run.interestFor(40, run) };
    const after = structuredClone(run);
    after.gold = 23;
    Run.nextRound(after);
    const opponents = [[1], [4], [6], [13, Run.RULES.winsToFinish]].map(([round, wins = 0]) => {
      run.round = round;
      run.wins = wins;
      return { round, wins, ...opponentForRun(run) };
    });
    const loose = { ...structuredClone(created), round: 3 };
    delete loose.lobby;
    opponents.push({ round: 3, wins: 0, lobby: false, ...opponentForRun(loose) });
    out.push({ kind: 'heroicRun', level, seed, draft: structuredClone(draft), run: created, econ, next: after, opponents });
  });
  const profile = Unlocks.createProfile();
  const crowns = [{ crowned: false }, { crowned: true }, { crowned: true }, { crowned: true, heroic: 1 }, { crowned: true, heroic: 9 }, { crowned: true, heroic: 10 }]
    .map((run) => ({ run, unlocked: Unlocks.recordCrown(profile, run), heroic: Unlocks.heroicOf(profile) }));
  out.push({ kind: 'heroicCrowns', crowns, profile: structuredClone(profile), migrated: Unlocks.migrateProfile({ ...profile, heroic: 42 }) });
  return out;
}

/**
 * Alternate kits (src/data/kits.js): every warrior's run with its alternate
 * kit, plain and under two mutators that touch the kit, through the draft
 * for a few; and a bot draft with one at round 4.
 */
/**
 * The lobby plays on (playon.js), for finished runs of all sorts: plain,
 * under the munus (a spared loss keeps its life) and an era, at Heroic 9
 * (four lives), one crowned, and one that met ghosts in place of rivals.
 * The fights' builds are left out (the bot cases cover them).
 */
function playOnCases() {
  const strip = (t) => ({
    ...t,
    rounds: t.rounds.map((r) => ({
      ...r,
      fights: r.fights.map((f) => {
        const { fight, ...rest } = f;
        return fight ? { ...rest, seed: fight.seed, arena: fight.arena, custom: fight.custom ?? null, aWarrior: fight.a.warriorId, bBuild: fight.b.warriorId } : rest;
      }),
    })),
  });
  const runs = [
    playRun('playon:0', 'smart'),
    playRun('playon:1', 'random', null, { mutator: 'munus' }),
    playRun('playon:2', 'smart', null, { mutator: 'era-ancient' }),
    playRun('playon:3', 'smart', null, { heroic: 9 }),
  ];
  for (let i = 0; i < 200; i++) {
    const run = playRun(`playon:crown:${i}`, 'smart');
    if (run.crowned) {
      runs.push(run);
      break;
    }
  }
  const ghosted = playRun('playon:4', 'smart');
  for (const h of ghosted.history) if (!h.champion && h.round % 3 === 0) h.ghost = 'Ada';
  runs.push(ghosted);
  return runs.map((run) => ({ kind: 'playOn', run, table: strip(playOn(run)) }));
}

/**
 * Duo runs (src/engine/duo.js): offers, with and without warriors locked;
 * then runs played to their end, the foe chosen in turn, each round's pair,
 * partner, two duels (in brief) and the team's result, and the run after.
 */
function duoCases() {
  const offers = [null, WARRIOR_IDS.slice(0, 4), WARRIOR_IDS.slice(10, 12)].flatMap((unlocked, k) =>
    [0, 1, 2].map((i) => ({ seed: `golden:duo:offer:${k}:${i}`, unlocked, offer: Duo.duoOffer(`golden:duo:offer:${k}:${i}`, unlocked) })));
  const runs = [['viking', 'samurai'], ['mongol', 'knight'], ['spartan', 'comanche']].map(([you, partner], k) => {
    const seed = `golden:duo:run:${k}`;
    const run = Duo.createDuoRun(you, partner, seed);
    const start = structuredClone(run);
    const rounds = [];
    for (let i = 0; run.status === 'shopping' && i < 30; i++) {
      const face = (i + k) % 2;
      // Gifts to the AI partner, by turns: gold, gear, none (the next
      // round's partner has them).
      const giftSlot = ['dagger', 'ranged', 'main', 'shield'].find((x) => run.loadout[x]);
      const gift = i % 3 === 0 ? Run.giftGold(run, Math.min(2, run.gold)).ok : i % 3 === 1 ? Run.giftSlot(run, giftSlot).ok : null;
      const pair = Duo.pairFor(run);
      const partnerNow = Duo.partnerOf(run);
      const canChoose = Duo.canChoose(run);
      const { fights, team } = Duo.playDuoRound(run, face);
      rounds.push({
        face, gift, canChoose, pair, partner: partnerNow, team,
        fights: fights.map((f) => ({ who: f.who, seed: f.seed, opponent: f.opponent.warriorId, outcome: f.outcome, winner: f.result.winner,
          method: f.result.method, ticks: f.result.ticks, final: f.result.final,
          blood: [Duo.bloodLeft(f.result, 'a'), Duo.bloodLeft(f.result, 'b')] })),
        after: { round: run.round, lives: run.lives, wins: run.wins, losses: run.losses, gold: run.gold, status: run.status, history: run.history.at(-1) },
      });
    }
    return { you, partner, seed, start, rounds, end: run };
  });
  // Relay runs (DUO_RULES.relay): who leads by turns, every duel as fought.
  const relays = [['viking', 'samurai'], ['knight', 'zulu']].map(([you, partner], k) => {
    const seed = `golden:duo:relay:${k}`;
    const run = Duo.createDuoRun(you, partner, seed, null, true);
    const rounds = [];
    for (let i = 0; run.status === 'shopping' && i < 30; i++) {
      const face = (i + k) % 2;
      const canChoose = Duo.canChoose(run);
      const { fights, team } = Duo.playRelayRound(run, face);
      rounds.push({
        face, canChoose, team,
        fights: fights.map((f) => ({ who: f.who, seed: f.seed, opponent: f.opponent.warriorId, outcome: f.outcome, winner: f.result.winner,
          method: f.result.method, ticks: f.result.ticks, final: f.result.final,
          carried: [{ blood: f.build.blood ?? null, wounds: f.build.wounds ?? null }, { blood: f.opponent.build.blood ?? null, wounds: f.opponent.build.wounds ?? null }] })),
        after: { round: run.round, lives: run.lives, wins: run.wins, gold: run.gold, status: run.status, history: run.history.at(-1) },
      });
    }
    return { kind: 'duoRelay', you, partner, seed, rounds, end: run };
  });
  return [{ kind: 'duoOffers', offers }, ...runs.map((r) => ({ kind: 'duoRun', ...r })), ...relays, ...duoLobbyCases()];
}

/**
 * Last stand (laststand.js): the day's warrior for some days, the foe
 * ramp, and whole stands played out (spoils taken or left by turns, a
 * tactic changed once), every fight's outcome and what it left.
 */
function standCases() {
  const days = Array.from({ length: 8 }, (_, i) => `2027-04-${String(i + 1).padStart(2, '0')}`);
  const warriors = days.map((d) => ({ date: d, warriorId: Stand.standWarrior(d) }));
  const ramp = Array.from({ length: 24 }, (_, i) => Stand.foeRound(i));
  const foes = [0, 3, 9].map((i) => ({ seed: Stand.standSeed('2027-04-02'), i, foe: Stand.standFoe(Stand.standSeed('2027-04-02'), i) }));
  const stands = [['2027-04-01', null], ['2027-04-02', 'knight'], ['2027-04-03', 'maori']].map(([date, w]) => {
    const st = Stand.createStand(date, w ?? undefined);
    const start = structuredClone(st);
    Stand.setTactic(st, 'range', 'press');
    const steps = [];
    while (st.status !== 'over') {
      if (st.status === 'spoils') {
        const offer = st.offer;
        if (st.history.length % 2) Stand.leave(st);
        else Stand.take(st, offer.length - 1);
        steps.push({ offer, loadout: structuredClone(st.loadout) });
      } else {
        const build = Stand.standBuild(st);
        const { result } = Stand.fight(st);
        steps.push({ build, winner: result.winner, method: result.method, ticks: result.ticks, final: result.final.a,
          after: { blood: st.blood, wounds: { ...st.wounds }, beaten: st.beaten, status: st.status } });
      }
    }
    return { date, warriorId: w, start, steps, end: st };
  });
  return [{ kind: 'standDays', warriors, ramp, foes }, ...stands.map((s) => ({ kind: 'stand', ...s }))];
}

/**
 * Duo lobbies (duo.js): the meetings and duels of rounds 1-14 for each
 * pair and choice; then four player runs of one lobby played together,
 * each served the others' builds and the matchup each round as the server
 * would (the ghosts given, then the round played); and a pair at its final.
 */
function duoLobbyCases(relay = false) {
  const seed = relay ? 'golden:duo:lobby:relay' : 'golden:duo:lobby';
  const order = ['s5', 's2', 's8', 's1', 's4', 's7', 's3', 's6'];
  const teams = [['s1', 's2'], ['s3', 's4'], ['s5', 's6'], ['s7', 's8']];
  const seats = order.slice().sort();
  const picks = Object.fromEntries(seats.map((x, i) => [x, WARRIOR_IDS[(i * 5 + 3) % WARRIOR_IDS.length]]));
  // Names for the players' seats: s3 and s4 are partners, and s4 sends s3
  // gifts (gold, then gear, by turns), served with each round.
  const lobby = { order, teams, picks, names: { s1: 'P1', s3: 'P3', s4: 'P4', s6: 'P6' }, ...(relay ? { relay: true } : {}) };
  const meetings = [];
  for (let round = 1; round <= 14; round++) {
    const duels = [];
    for (let t = 0; t < 4; t++) for (const face of [0, 1]) duels.push(Duo.lobbyDuels({ ...lobby, seat: 's1' }, seed, round, t, face));
    meetings.push({ round, meetings: Duo.teamMeetings(lobby, round), duels });
  }
  const players = ['s1', 's3', 's4', 's6'];
  const runs = Object.fromEntries(players.map((x) => [x, Duo.createLobbyRun(picks[x], seed, { ...lobby, seat: x })]));
  const rounds = [];
  for (let round = 1; round <= 7; round++) {
    const live = players.filter((x) => runs[x].status === 'shopping');
    for (const x of live) {
      if (runs[x].discoveries[0]?.reason === 'gift') Run.pickDiscovery(runs[x], 0);
      for (let i = 0; i < Run.RULES.shopSize; i++) Run.buy(runs[x], i);
      if (x === 's4') {
        if (round % 2) Run.giftGold(runs.s4, Math.min(2, runs.s4.gold));
        else Run.giftSlot(runs.s4, ['dagger', 'ranged', 'main', 'shield'].find((y) => runs.s4.loadout[y]));
      }
    }
    const builds = Object.fromEntries(live.map((x) => [x, { id: `${x}:${round}`, name: x, code: encodeBuild({ build: Run.toBuild(runs[x]), name: x, round }) }]));
    const per = {};
    for (const x of live) {
      const ghost = { face: (round + x.charCodeAt(1)) % 2, builds: Object.fromEntries(Object.entries(builds).filter(([y]) => y !== x)) };
      // A relay lobby: every pair's lead, by turns.
      if (relay) ghost.leads = Object.fromEntries(teams.map((_, t) => [t, (round + t) % 2]));
      const gift = x === 's3' && live.includes('s4') ? runs.s4.gifts?.[round] : null;
      if (gift) ghost.gift = gift;
      runs[x].ghosts = { ...(runs[x].ghosts ?? {}), [round]: ghost };
      const bought = Run.toBuild(runs[x]);
      const { fights, team } = Duo.playLobbyRound(runs[x]);
      per[x] = { ghost, bought, team, fights: fights.map((f) => ({ who: f.who, seat: f.seat, against: f.opponent.seat ?? null, side: f.opponent.side, seed: f.seed,
        winner: f.result.winner, ticks: f.result.ticks, final: f.result.final })), after: { lives: runs[x].lives, wins: runs[x].wins, gold: runs[x].gold, status: runs[x].status, discoveries: runs[x].discoveries, gifts: runs[x].gifts ?? null } };
    }
    rounds.push({ round, runs: per });
  }
  const fin = Duo.createLobbyRun(picks.s3, `${seed}:final`, { ...lobby, seat: 's3' });
  fin.round = 12;
  fin.wins = Run.RULES.winsToFinish;
  const finStart = structuredClone(fin);
  const finPlayed = Duo.playLobbyRound(fin);
  return [{ kind: 'duoLobby', seed, lobby, players, meetings, rounds,
    final: { start: finStart, team: finPlayed.team, opponents: finPlayed.fights.map((f) => f.opponent.warriorId), end: fin } },
    ...(relay ? [] : duoLobbyCases(true))];
}

function kitCases() {
  return WARRIOR_IDS.filter((w) => ALT_KITS[w]).map((w, k) => {
    const seed = `golden:kit:${w}`;
    const runs = [null, 'veterans', 'missiles'].map((mutator) => Run.createRun(w, seed, null, 0, mutator, 'alt'));
    let drafted = null;
    if (k % 8 === 0) {
      const draft = Lobby.createDraft(`${seed}:draft`, null);
      Lobby.pick(draft, Lobby.pickable(draft)[0]);
      draft.kit = 'alt';
      drafted = Lobby.startRun(draft);
    }
    const bot = Run.toBuild(draftRun(w, 4, `${seed}:bot`, 'smart', 'viking', null, null, 'alt'));
    return { kind: 'altKit', warriorId: w, seed, runs, drafted, bot };
  });
}

/**
 * Historical scenarios (src/data/scenarios.js): each fight's builds and two
 * attempts, with the default choices and with the last option of each
 * choice and other tactics (with odd picks and tactics cleaned up), and the
 * stars of a few logs.
 */
function scenarioCases() {
  return SCENARIOS.map((scn) => {
    const other = Object.fromEntries(Object.entries(scn.choices).map(([slot, opts]) => [slot, opts[opts.length - 1]]));
    const odd = { ...other, head: 'nope', [Object.keys(scn.choices)[0]]: 'nope' };
    const tactics = { range: 'hold', target: 'legs', tempo: 'patient', bogus: 1 };
    const fights = scn.fights.map((_, i) => {
      const brief = (r) => ({ winner: r.result.winner, method: r.result.method, ticks: r.result.ticks, final: r.result.final, entry: r.entry,
        events: r.result.events.filter((e) => e.type !== 'tick').slice(0, 10) });
      return {
        you: Scenario.scenarioBuild(scn, other, tactics),
        foe: Scenario.foeBuild(scn, i),
        plain: brief(Scenario.scenarioFight(scn, i, Scenario.defaultPicks(scn), {}, 0, { a: 'You', b: 'Foe' })),
        retry: brief(Scenario.scenarioFight(scn, i, odd, tactics, 3)),
      };
    });
    const won = (extra = {}) => ({ won: true, blood: 50, ticks: 5, picks: other, tactics, ...extra });
    const lost = { won: false, blood: 0, ticks: 9, picks: other, tactics };
    const logs = [
      [],
      [[won()], [won()], [won()]],
      [[lost, won()], [won()], [won({ blood: 10, ticks: 30, picks: Scenario.defaultPicks(scn) })]],
      [[won({ tactics: { range: 'press', target: 'any', tempo: 'relentless' } })], [lost], []],
    ];
    return { kind: 'scenario', id: scn.id, fights, stars: logs.map((log) => ({ log, stars: Scenario.scenarioStars(scn, log) })) };
  });
}

/**
 * Rivals (src/data/rivals.js): each style's draft run at rounds 3 and 9;
 * then drafts with and without a nemesis, and the opponents a nemesis run
 * meets over its first rounds, a ghost served for every round (the
 * nemesis's round keeps the nemesis).
 */
function rivalCases() {
  const styles = RIVAL_STYLE_IDS.flatMap((style, k) =>
    [3, 9].map((rounds) => {
      const seed = `golden:style:${style}:${rounds}`;
      const warriorId = WARRIOR_IDS[(k * 5 + rounds) % WARRIOR_IDS.length];
      const run = draftRun(warriorId, rounds, seed, RIVAL_STYLES[style].personality, 'viking', null, style);
      return { kind: 'rivalStyle', style, rounds, seed, warriorId, build: Run.toBuild(run), gold: run.gold };
    }),
  );
  const ghostCode = encodeBuild({ build: draftBot('knight', 3, 'golden:nemesis-ghost', 'smart').build, name: 'Ghost' });
  const nemeses = [null, { name: 'Ulla', style: 'hoarder', warriorId: 'zulu' }, { name: 'Wren', style: 'wildcard', warriorId: 'samurai' }].map((nemesis, k) => {
    const seed = `golden:nemesis:${k}`;
    const draft = Lobby.createDraft(seed, k === 2 ? ['viking', 'knight', 'samurai', 'spartan', 'apache', 'aztec'] : null, nemesis);
    const before = structuredClone(draft);
    Lobby.pick(draft, Lobby.pickable(draft)[0]);
    if (k === 2) draft.heroic = 5;
    const run = Lobby.startRun(draft);
    run.ghosts = Object.fromEntries([1, 2, 3, 4, 5].map((r) => [String(r), { id: `g${r}`, name: 'Ghost', code: ghostCode }]));
    const opponents = [1, 2, 3, 6, 7].map((round) => {
      run.round = round;
      return { round, ...opponentForRun(run) };
    });
    return { kind: 'nemesisDraft', seed, nemesis, before, draft: structuredClone(draft), lobby: run.lobby, ghosts: run.ghosts, opponents };
  });
  return [...styles, ...nemeses];
}

/**
 * Run mutators (src/data/mutators.js): for each, a drafted run under it
 * (its kit, shop and economy), the shop after buying everything at 99
 * gold, a few arenas, the opponents it meets and a fight on its field;
 * then the daily's mutator over a run of dates.
 */
function mutatorCases() {
  const out = MUTATOR_IDS.map((mutator, k) => {
    const seed = `golden:mutator:${k}`;
    // An era draft keeps to its era from the draft on.
    const draft = Lobby.createDraft(seed, null, null, mutator);
    // (An era's draft may leave fewer than three to pick from.)
    const left = Lobby.pickable(draft);
    Lobby.pick(draft, left[(k % 3) % left.length]);
    draft.mutator = mutator;
    const run = Lobby.startRun(draft);
    const created = structuredClone(run);
    const econ = { interestMax: Run.interestMax(run), interest: Run.interestFor(40, run), relic: Run.relicEcon(run) };
    const shopper = structuredClone(run);
    shopper.gold = 99;
    for (let i = 0; i < shopper.shop.length; i++) Run.buy(shopper, i);
    Run.upgradeMarket(shopper);
    Run.upgradeMarket(shopper);
    Run.reroll(shopper);
    const bought = structuredClone(shopper);
    const after = structuredClone(run);
    after.gold = 23;
    Run.nextRound(after, Run.relicEcon(after).winGold);
    const arenas = [1, 2, 3, 7].map((r) => Arena.arenaFor(seed, r, mutator));
    const opponents = [[1], [4], [6], [13, Run.RULES.winsToFinish]].map(([round, wins = 0]) => {
      run.round = round;
      run.wins = wins;
      return { round, wins, ...opponentForRun(run) };
    });
    shopper.round = 6;
    const fseed = `${seed}:fight`;
    const r = simulateFight(Run.toBuild(shopper), opponents[2].build, fseed, fightRulesForRun(shopper));
    const fight = { seed: fseed, ...fightRulesForRun(shopper), winner: r.winner, method: r.method, ticks: r.ticks, final: r.final };
    return { kind: 'mutatorRun', mutator, seed, draft: structuredClone(draft), run: created, econ, bought, next: after, arenas, opponents, fight };
  });
  const dates = ['2026-12-01', '2026-12-06', '2026-12-07', '2026-12-08', '2027-01-01', '2027-02-14', '2027-07-04', '2028-02-29'];
  // And two months of days from the deck's first, through its reshuffles.
  for (let k = 0; k < 60; k++) dates.push(new Date(Date.UTC(2026, 11, 8 + k)).toISOString().slice(0, 10));
  out.push({ kind: 'dailyMutators', days: [...new Set(dates)].map((date) => ({ date, mutator: Run.dailyMutator(date) })) });
  return out;
}

// ── replays.json (fight codes) ────────────────────────────

/**
 * Every 10th golden fight with a round and names (some with awkward text),
 * then codes that don't decode. `fight` is null for those, with the error.
 */
function replayCases(fights) {
  const names = [null, { a: 'Your Māori Toa', b: 'Rival | 100% Mamluk' }, { a: 'Your Samurai', b: 'Miyamoto Musashi' }];
  const out = fights
    .filter((c, i) => i % 10 === 0 || c.seed.startsWith('golden:stand:'))
    .map((c, i) => {
      const fight = {
        a: c.builds.a,
        b: c.builds.b,
        seed: i % 7 === 3 ? `${c.seed}|%:é` : c.seed,
        arena: c.opts.arena ?? null,
        names: names[i % names.length],
        round: i % 4 === 0 ? null : 1 + (i % 15),
      };
      return { code: encodeFight(fight), fight, sameRules: true };
    });
  const zorro = 'zorro;,,,,,,,,;;-;//;;;';
  const other = `${CODE_PREFIX}${Buffer.from(`1|other|3|s||||${zorro}|${zorro}`).toString('base64url')}`;
  for (const code of ['', 'hello', `${CODE_PREFIX}!!!`, `${CODE_PREFIX}A`, `${CODE_PREFIX}QUJD`, `${CODE_PREFIX}Mnx4`, other, `${out[0].code.slice(0, 40)}`])
    out.push({ code, fight: null, error: decodeFight(code).error });
  // Whitespace inside and around a pasted code is ignored.
  const spaced = `  ${out[1].code.slice(0, 30)}
 ${out[1].code.slice(30)} `;
  out.push({ code: spaced, fight: out[1].fight, sameRules: true });
  // A code from other rules still plays.
  const [, , ...rest] = new TextDecoder().decode(Buffer.from(out[2].code.slice(CODE_PREFIX.length), 'base64url')).split('|');
  out.push({ code: CODE_PREFIX + Buffer.from(['1', 'zzz', ...rest].join('|')).toString('base64url'), fight: out[2].fight, sameRules: false });
  // A fight with battle supplies: the build's ninth field.
  const supplied = fights.find((c) => c.builds.a.supplies);
  out.push({ code: encodeFight({ a: supplied.builds.a, b: supplied.builds.b, seed: supplied.seed, arena: null, names: null, round: 4 }), fight: { a: supplied.builds.a, b: supplied.builds.b, seed: supplied.seed, arena: null, names: null, round: 4 }, sameRules: true });
  // Team synergies (Duo): a build's tenth field, with supplies or an empty
  // ninth before it.
  for (const c of [fights.find((x) => x.seed === 'golden:team:old-allies'), fights.find((x) => x.seed === 'golden:team:all')]) {
    const fight = { a: c.builds.a, b: c.builds.b, seed: c.seed, arena: null, names: null, round: 4 };
    out.push({ code: encodeFight(fight), fight, sameRules: true });
  }
  // Fights with battle cries: a tenth field, one side's or both sides'.
  for (const cried of [fights.find((c) => c.builds.a.cry && !c.builds.b.cry), fights.find((c) => c.builds.a.cry && c.builds.b.cry)]) {
    const fight = { a: cried.builds.a, b: cried.builds.b, seed: cried.seed, arena: null, names: null, round: 5 };
    out.push({ code: encodeFight(fight), fight, sameRules: true });
  }
  // Fights by a duel custom: an eleventh field, after the cries' (empty, or
  // a side's), and a code with a custom this version doesn't know.
  const customs = [fights.find((c) => c.opts.custom && !c.builds.a.cry && !c.builds.b.cry), fights.find((c) => c.opts.custom && c.builds.a.cry)];
  for (const c of customs) {
    const fight = { a: c.builds.a, b: c.builds.b, seed: c.seed, arena: c.opts.arena ?? null, names: null, round: 6, custom: c.opts.custom };
    out.push({ code: encodeFight(fight), fight, sameRules: true });
  }
  const unknown = new TextDecoder().decode(Buffer.from(out.at(-1).code.slice(CODE_PREFIX.length), 'base64url')).replace(/\|[a-z-]+$/, '|duel');
  out.push({ code: CODE_PREFIX + Buffer.from(unknown).toString('base64url'), fight: null, error: decodeFight(CODE_PREFIX + Buffer.from(unknown).toString('base64url')).error });
  for (const c of out) {
    const d = decodeFight(c.code);
    if (c.fight ? !d.ok || d.sameRules !== c.sameRules : d.ok) throw new Error(`replay case ${c.code}`);
  }
  return [...out, ...buildCodeCases(fights), ...debateCodeCases(fights)];
}

/** Debate codes: kind "debate" (code ⇄ debate, or an error). */
function debateCodeCases(fights) {
  const specs = [
    { a: { from: 'kit', warrior: 'samurai' }, b: { from: 'kit', warrior: 'knight' }, round: 6, arena: null, n: 1000, seed: 'lab:abc' },
    { a: { from: 'drafts', warrior: 'zulu' }, b: { from: 'kit', warrior: 'maori' }, round: 9, arena: 'rain', n: 100, seed: 'odd | 100%' },
    { a: { from: 'build', build: fights[3].builds.a, name: 'Ragnar; | 100%' }, b: { from: 'drafts', warrior: 'mongol' }, round: 3, arena: 'night', n: 5000, seed: 's' },
    { a: { from: 'build', build: fights[20].builds.b }, b: { from: 'build', build: fights[40].builds.a, name: 'Été' }, round: 6, arena: null, n: 1, seed: '1' },
  ];
  const out = specs.map((debate) => ({ kind: 'debate', code: encodeDebate(debate), debate, sameRules: true }));
  const raw = (text) => DEBATE_PREFIX + Buffer.from(text).toString('base64url');
  for (const code of ['', 'DEBATE-', 'DEBATE-!!', out[0].code.slice(0, 30), raw('2|x|10|6||s|kit;samurai|kit;knight'), raw('1|x|0|6||s|kit;samurai|kit;knight'),
    raw('1|x|10|6||s|kit;zorro|kit;knight'), raw('1|x|10|6|moon|s|kit;samurai|kit;knight'), raw('1|x|10|6||s|fist;samurai|kit;knight')])
    out.push({ kind: 'debate', code, debate: null, error: decodeDebate(code).error });
  return out;
}

/**
 * Build codes and duels: kind "build" (code ⇄ entry, or an error) and kind
 * "duel" (two codes → the fight, or an error).
 */
function buildCodeCases(fights) {
  const names = [null, 'Ragnar | 100%', 'Été'];
  const builds = fights
    .filter((_, i) => i % 15 === 0)
    .map((c, i) => {
      const entry = { build: c.builds[i % 2 ? 'b' : 'a'], name: names[i % names.length], round: i % 4 === 0 ? null : 1 + (i % 15) };
      return { kind: 'build', code: encodeBuild(entry), entry, sameRules: true };
    });
  const supplied = fights.find((c) => c.builds.a.supplies);
  if (supplied) {
    const entry = { build: supplied.builds.a, name: 'Packed', round: 5 };
    builds.push({ kind: 'build', code: encodeBuild(entry), entry, sameRules: true });
  }
  const out = [...builds];
  for (const code of ['', 'DUEL-', 'DUEL-!!', `${BUILD_PREFIX}${Buffer.from('1|x|3|n|zorro;,,,,,,,,;;-;//;;;').toString('base64url')}`, builds[0].code.slice(0, 30)])
    out.push({ kind: 'build', code, entry: null, error: decodeBuild(code).error });
  for (let i = 0; i + 1 < builds.length; i += 2) {
    const [x, y] = [builds[i].code, builds[i + 1].code];
    out.push({ kind: 'duel', codes: i % 4 ? [y, x] : [x, ` ${y}`], ...duelFight(x, y) });
  }
  out.push({ kind: 'duel', codes: [builds[0].code, builds[0].code], ...duelFight(builds[0].code, builds[0].code) });
  out.push({ kind: 'duel', codes: [builds[0].code, 'nope'], ...duelFight(builds[0].code, 'nope') });
  return out;
}

export function exportAll() {
  const pool = buildPool();
  const fights = fightCases(pool);
  if (fights.missing.length) throw new Error(`Golden fights miss rules: ${fights.missing.join(', ')}`);
  const runs = runCases();
  const { drafts, opponents, lobbies, unlocks, achievements, scripts, champions, ...runMeta } = runs;
  const g = (name) => `godot/tests/golden/${name}.json`;
  return {
    ...exportData(),
    [g('rng')]: fixtureFile({ about: 'createRng / hashSeed. u32 = next() * 2^32, exact.' }, rngCases()),
    [g('fighters')]: fixtureFile({ about: 'deriveFighter + synergies for each build.' }, fighterCases(pool)),
    [g('formulas')]: fixtureFile({ about: 'formulas.js at random mid-fight states.', defActions: DEF_ACTIONS }, formulaCases(pool)),
    [g('decisions')]: fixtureFile({ about: 'ai.decide at random mid-fight states, all four bands, both sides.' }, decisionCases(pool)),
    [g('fights')]: fixtureFile({ about: 'Full fights with per-tick state and rng draw counts.', coverage: fights.coverage }, fights.cases),
    [g('fight-summaries')]: fixtureFile({ about: 'More fights, outcome only.' }, summaryCases(pool)),
    [g('runs')]: fixtureFile({ about: 'Run economy, bot drafting and the warrior draft.', ...runMeta }, [
      ...drafts.map((d) => ({ kind: 'draft', ...d })),
      ...opponents.map((o) => ({ kind: 'opponent', ...o })),
      ...champions.map((c) => ({ kind: 'champion', ...c })),
      ...lobbies.map((l) => ({ kind: 'lobby', ...l })),
      ...unlocks.drafts.map((u) => ({ kind: 'unlockDraft', ...u })),
      { kind: 'profile', ...unlocks.profile },
      ...unlocks.migrations.map((m) => ({ kind: 'profileMigration', ...m })),
      ...achievements.map((a) => ({ kind: 'achievements', ...a })),
      ...scripts.map((s) => ({ kind: 'script', ...s })),
      ...gearCases().map((g) => ({ kind: 'gear', ...g })),
      ...ghostCases().map((g) => ({ kind: 'ghost', ...g })),
      ...heroicCases(),
      ...mutatorCases(),
      ...rivalCases(),
      ...kitCases(),
      ...duoCases(),
      ...standCases(),
      ...playOnCases(),
      ...scenarioCases(),
    ]),
    [g('matchups')]: fixtureFile({ about: 'Aggregated matchups and debates (end to end).' }, [...matchupCases(), ...debateCases()]),
    [g('replays')]: fixtureFile({ about: 'replay.js fight codes: encode the fight, decode the code.' }, replayCases(fights.cases)),
    [g('text')]: fixtureFile({ about: 'report.js and describe.js output. Fight cases match fights.json by seed.' }, textCases(fights.cases)),
  };
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const files = exportAll();
  for (const [path, text] of Object.entries(files)) {
    const out = join(ROOT, path);
    mkdirSync(dirname(out), { recursive: true });
    writeFileSync(out, text);
    console.log(`${relative(ROOT, out).padEnd(44)} ${(text.length / 1024).toFixed(0).padStart(5)} KB`);
  }
}
