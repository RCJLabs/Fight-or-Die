/**
 * "Settle the debate": run the same matchup many times and aggregate.
 * Seeds are `${seed}:${i}`, so any single fight can be replayed exactly.
 */
import { WARRIORS } from '../data/warriors.js';
import { ITEMS } from '../data/items/index.js';
import { ARENAS } from '../data/arenas.js';
import { draftBot } from './bot.js';
import { iconicBuild } from './builds.js';
import { simulateFight } from './combat.js';
import { COMEBACK } from './report.js';

/** Shop value of a build: what it would cost to buy, counting upgrades. */
export function buildValue(build) {
  let gold = 0;
  for (const e of Object.values(build.loadout)) if (e) gold += ITEMS[e.id].cost * e.q;
  for (const p of build.perks) gold += ITEMS[p].cost;
  for (const r of build.relics ?? []) gold += ITEMS[r].cost;
  return gold;
}

/**
 * Equal-budget matchup: every fight uses a fresh pair of bot drafts from the
 * same round, so the result reflects the warrior, not one particular kit.
 */
export function runDraftedMatchup(warriorA, warriorB, { n = 1000, round = 6, seed = 'drafted' } = {}) {
  if (!WARRIORS[warriorA] || !WARRIORS[warriorB]) throw new Error('Unknown warrior');
  return aggregate(n, seed, (i) => [
    draftBot(warriorA, round, `${seed}:${i}:A`).build,
    draftBot(warriorB, round, `${seed}:${i}:B`).build,
  ]);
}

export function runMatchup(buildA, buildB, { n = 1000, seed = 'matchup', maxTicks, startBand } = {}) {
  return aggregate(n, seed, () => [buildA, buildB], { maxTicks, startBand });
}

/**
 * A debate: each side is one of
 *   { from: 'kit', warrior }      the warrior's historical kit, every fight
 *   { from: 'drafts', warrior }   a fresh round-`round` bot draft per fight
 *   { from: 'build', build, name? }  one build (from a build code), every fight
 * spec: { a, b, round = 6, arena = null, n = 1000, seed = 'debate' }.
 * Drafts use the seeds runDraftedMatchup does, so two drafted sides give the
 * same fights it would on the open field.
 */
export function runDebate(spec) {
  const { n, seed, buildsFor, opts } = debatePlan(spec);
  return aggregate(n, seed, buildsFor, opts);
}

/** What runDebate runs: { n, seed, buildsFor(i) → [buildA, buildB], opts }. */
export function debatePlan({ a, b, round = 6, arena = null, n = 1000, seed = 'debate' }) {
  if (arena != null && !ARENAS[arena]) throw new Error(`Unknown arena ${arena}`);
  const side = (s, tag) => {
    if (s.from === 'build') return () => s.build;
    if (!WARRIORS[s.warrior]) throw new Error('Unknown warrior');
    if (s.from === 'kit') {
      const build = iconicBuild(s.warrior);
      return () => build;
    }
    if (s.from === 'drafts') return (i) => draftBot(s.warrior, round, `${seed}:${i}:${tag}`).build;
    throw new Error(`Unknown side ${s.from}`);
  };
  const fa = side(a, 'A');
  const fb = side(b, 'B');
  return { n, seed: String(seed), buildsFor: (i) => [fa(i), fb(i)], opts: arena ? { arena } : {} };
}

/** The warrior a debate side fights as. */
export const sideWarrior = (s) => (s.from === 'build' ? s.build.warriorId : s.warrior);

/**
 * Who the numbers favor, out of the fights someone won. margin is the 95%
 * interval on that share, in points: a lead inside it is too close to call.
 * Returns { leader: 'a' | 'b' | null, pct (side a's share, 0–100), margin }.
 */
export function verdict(result) {
  const decided = result.wins.a + result.wins.b;
  if (decided === 0) return { leader: null, pct: 50, margin: 0 };
  const p = result.wins.a / decided;
  const margin = 196 * Math.sqrt((p * (1 - p)) / decided);
  const lead = Math.abs(p * 100 - 50);
  return { leader: lead > margin && lead > 0 ? (p > 0.5 ? 'a' : 'b') : null, pct: p * 100, margin };
}

/** A fresh aggregate, for aggregate() and the Godot port's sliced job. */
function emptyResult(n, seed) {
  return {
    n,
    wins: { a: 0, b: 0 },
    draws: 0,
    methods: {},
    totalTicks: 0,
    killers: { a: {}, b: {} },
    sampleSeed: `${seed}:0`,
    // Damage by weapon, summed over every fight.
    damage: { a: {}, b: {} },
    // Ticks spent at each range band (BANDS), summed.
    bands: [0, 0, 0, 0],
    // Wins from COMEBACK or more blood behind.
    comebacks: { a: 0, b: 0 },
    // Fight numbers to watch: each side's first win, and the win its winner
    // came out of with the least blood (the first, on a tie).
    examples: { a: null, b: null, close: null },
  };
}

function aggregate(n, seed, buildsFor, opts = {}) {
  const out = emptyResult(n, seed);
  let closest = Infinity;
  for (let i = 0; i < n; i++) {
    const [buildA, buildB] = buildsFor(i);
    const r = simulateFight(buildA, buildB, `${seed}:${i}`, opts);
    if (i === 0) out.sample = r;
    out.totalTicks += r.ticks;
    out.methods[r.method] = (out.methods[r.method] ?? 0) + 1;
    if (r.winner) out.wins[r.winner]++;
    else out.draws++;
    const death = r.events.find((e) => e.type === 'death' && e.by);
    if (death) {
      const killer = death.who === 'a' ? 'b' : 'a';
      out.killers[killer][death.by] = (out.killers[killer][death.by] ?? 0) + 1;
    }
    for (const side of ['a', 'b'])
      for (const [id, w] of Object.entries(r.final[side].stats.byWeapon))
        if (w.damage > 0) out.damage[side][id] = (out.damage[side][id] ?? 0) + w.damage;
    r.ticksAt.forEach((t, k) => (out.bands[k] += t));
    const w = r.winner;
    if (w) {
      const l = w === 'a' ? 'b' : 'a';
      let worst = 0;
      for (const e of r.events) if (e.type === 'tick') worst = Math.min(worst, e[w].blood - e[l].blood);
      if (-worst >= COMEBACK) out.comebacks[w]++;
      out.examples[w] ??= i;
      if (r.final[w].blood < closest) {
        closest = r.final[w].blood;
        out.examples.close = i;
      }
    }
  }
  out.avgTicks = out.totalTicks / n;
  return out;
}
