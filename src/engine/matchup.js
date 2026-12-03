/**
 * "Settle the debate": run the same matchup many times and aggregate.
 * Seeds are `${seed}:${i}`, so any single fight can be replayed exactly.
 */
import { WARRIORS } from '../data/warriors.js';
import { ITEMS } from '../data/items/index.js';
import { draftBot } from './bot.js';
import { simulateFight } from './combat.js';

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

function aggregate(n, seed, buildsFor, opts = {}) {
  const out = {
    n,
    wins: { a: 0, b: 0 },
    draws: 0,
    methods: {},
    totalTicks: 0,
    killers: { a: {}, b: {} },
    sampleSeed: `${seed}:0`,
  };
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
  }
  out.avgTicks = out.totalTicks / n;
  return out;
}
