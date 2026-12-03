/**
 * "Settle the debate": run the same matchup many times and aggregate.
 * Seeds are `${seed}:${i}`, so any single fight can be replayed exactly.
 */
import { simulateFight } from './combat.js';

export function runMatchup(buildA, buildB, { n = 1000, seed = 'matchup', maxTicks, startBand } = {}) {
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
    const r = simulateFight(buildA, buildB, `${seed}:${i}`, { maxTicks, startBand });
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
