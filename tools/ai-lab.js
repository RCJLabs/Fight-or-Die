#!/usr/bin/env node
/**
 * AI diagnostics. Measures decisions, not builds.
 *
 *   node tools/ai-lab.js tempo  [-n 3000] [--round 6] [--seed S]
 *       Tempo vs tempo with identical builds on both sides, plus each tempo's action mix.
 *   node tools/ai-lab.js oracle [-n 600] [-k 40] [--round 6] [--seed S] [--warrior samurai]
 *       Counterfactual check: at sampled mid-fight states, force each candidate
 *       action for one tick, let the normal AI play out the rest k times, and
 *       compare win rates. Rollouts share seeds across actions (common random
 *       numbers), so the differences are much less noisy than the raw rates.
 *   node tools/ai-lab.js duel [--vs path/to/other-ai.js] [--tune '{"horizon":3}'] [--tempo patient] [-n 2000] [--round 6] [--seed S]
 *       "Us" (current AI, plus --tune overrides) vs "them" (the other module, or
 *       current defaults). Same builds, both seatings. --tempo forces our tempo;
 *       theirs stays as drafted. Compare a --tune run against the same command
 *       without it to see whether a change helps.
 */
import { BANDS } from '../src/data/constants.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import { TACTIC_OPTIONS } from '../src/data/tactics.js';
import { decide } from '../src/engine/ai.js';
import { draftBot } from '../src/engine/bot.js';
import { cloneFight, createFight, fightOutcome, simulateFight, stepFight } from '../src/engine/combat.js';
import * as F from '../src/engine/formulas.js';
import { createRng } from '../src/engine/rng.js';

const args = process.argv.slice(2);
const cmd = args[0] ?? 'tempo';
const opt = (name, def) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : def;
};
const pct = (x) => `${(x * 100).toFixed(1)}%`;
const TEMPOS = TACTIC_OPTIONS.tempo.map((o) => o.id ?? o);

const withTempo = (build, tempo) => ({ ...build, tactics: { ...build.tactics, tempo } });
const score = (winner, side) => (winner === side ? 1 : winner ? 0 : 0.5);

function tempoReport() {
  const n = Number(opt('-n', 3000));
  const round = Number(opt('--round', 6));
  const seed = opt('--seed', 'tempo');
  const rng = createRng(seed);
  const res = {}; // res[x][y] = score of x vs y
  const mix = {};
  for (const x of TEMPOS) {
    res[x] = {};
    mix[x] = {};
    for (const y of TEMPOS) res[x][y] = { s: 0, n: 0 };
  }
  for (let i = 0; i < n; i++) {
    const w = rng.pick(WARRIOR_IDS);
    const ow = rng.pick(WARRIOR_IDS);
    const A = draftBot(w, round, `${seed}:${i}:A`).build;
    const B = draftBot(ow, round, `${seed}:${i}:B`).build;
    const x = TEMPOS[i % 3];
    const y = TEMPOS[Math.floor(i / 3) % 3];
    // Each side keeps its build, only tempo differs; play both seatings so builds cancel out.
    for (const [ta, tb, flip] of [
      [x, y, false],
      [y, x, true],
    ]) {
      const r = simulateFight(withTempo(A, ta), withTempo(B, tb), `${seed}:${i}:${flip}`);
      const [px, py] = flip ? ['b', 'a'] : ['a', 'b'];
      res[x][y].s += score(r.winner, px);
      res[x][y].n++;
      if (x !== y) {
        res[y][x].s += score(r.winner, py);
        res[y][x].n++;
      }
      for (const ev of r.events) {
        if (ev.type !== 'tick') continue;
        for (const [side, tempo] of [
          ['a', ta],
          ['b', tb],
        ]) {
          const act = ev[side].act;
          mix[tempo][act] = (mix[tempo][act] ?? 0) + 1;
        }
      }
    }
  }
  console.log(`\nTempo vs tempo, same builds both seatings · round ${round} · ${n} pairs · seed ${seed}`);
  console.log(`  row vs col    ${TEMPOS.map((t) => t.padStart(11)).join('')}    overall`);
  for (const x of TEMPOS) {
    let tot = 0;
    let cnt = 0;
    const cells = TEMPOS.map((y) => {
      const c = res[x][y];
      if (x !== y) {
        tot += c.s;
        cnt += c.n;
      }
      return (x === y ? '·' : pct(c.s / c.n)).padStart(11);
    });
    console.log(`  ${x.padEnd(12)}${cells.join('')}    ${pct(tot / cnt)}`);
  }
  console.log('\nAction mix per tempo');
  for (const t of TEMPOS) {
    const total = Object.values(mix[t]).reduce((s, v) => s + v, 0);
    const parts = Object.entries(mix[t])
      .sort((p, q) => q[1] - p[1])
      .map(([k, v]) => `${k} ${pct(v / total)}`);
    console.log(`  ${t.padEnd(11)} ${parts.join(' · ')}`);
  }
}

/** Candidate actions for the side to move, in the same shape decide() returns. */
function candidates(me, opp, band) {
  const out = [];
  const best = F.bestWeapon(me, opp, band);
  if (best) {
    const w = best.w;
    if (F.isRanged(w) && !me.loaded[w.id]) out.push({ label: 'reload', act: { type: 'reload', weapon: w } });
    else if (me.stamina >= F.attackCost(me, w)) out.push({ label: 'attack', act: { type: 'attack', weapon: w } });
  }
  out.push({ label: 'guard', act: { type: 'guard' } });
  out.push({ label: 'recover', act: { type: 'recover' } });
  const mc = F.moveCost(me);
  if (band < BANDS.length - 1 && me.stamina >= mc) out.push({ label: 'advance', act: { type: 'advance' } });
  if (band > 0 && me.stamina >= mc) out.push({ label: 'retreat', act: { type: 'retreat' } });
  return out;
}

function rollout(fight, side, act, seed) {
  const f = cloneFight(fight, seed);
  stepFight(f, { [side]: act });
  while (!f.over) stepFight(f);
  return score(fightOutcome(f).winner, side);
}

const bucket = (x, edges) => {
  for (const e of edges) if (x < e) return `<${e}`;
  return `${edges.at(-1)}+`;
};

function oracleReport() {
  const n = Number(opt('-n', 600));
  const k = Number(opt('-k', 40));
  const round = Number(opt('--round', 6));
  const seed = opt('--seed', 'oracle');
  const only = opt('--warrior');
  const rng = createRng(seed);
  const rows = [];
  let tries = 0;
  while (rows.length < n && tries < n * 5) {
    tries++;
    const i = tries;
    const A = draftBot(only ?? rng.pick(WARRIOR_IDS), round, `${seed}:${i}:A`).build;
    const B = draftBot(rng.pick(WARRIOR_IDS), round, `${seed}:${i}:B`).build;
    const fight = createFight(A, B, `${seed}:${i}`);
    const stopAt = 1 + rng.int(0, 14);
    while (!fight.over && fight.t < stopAt) stepFight(fight);
    if (fight.over) continue;
    const me = fight.a;
    const opp = fight.b;
    if (me.stunNext) continue;
    const cands = candidates(me, opp, fight.band);
    const aiAct = decide(me, opp, fight.band, createRng(`${seed}:${i}:ai`));
    const wp = {};
    for (const c of cands) {
      let s = 0;
      for (let j = 0; j < k; j++) s += rollout(fight, 'a', c.act, `${seed}:${i}:r${j}`);
      wp[c.label] = s / k;
    }
    const best = Object.entries(wp).sort((p, q) => q[1] - p[1])[0][0];
    const ai = aiAct.type === 'attack' ? 'attack' : aiAct.type;
    rows.push({
      tempo: me.f.tactics.tempo,
      band: fight.band,
      ai,
      best,
      wp,
      regret: wp[best] - (wp[ai] ?? wp[best]),
      myStam: me.stamina,
      oppStam: opp.stamina,
      oppPrev: opp.prevAction ?? 'none',
      myPrev: me.prevAction ?? 'none',
      shield: F.shieldInPlay(me, fight.band),
      oppShield: F.shieldInPlay(opp, fight.band),
      canAttack: 'attack' in wp,
      oppCanAttack: (F.bestWeapon(opp, me, fight.band)?.exp ?? 0) > 0.3,
    });
  }
  console.log(`\nOracle · round ${round} · ${rows.length} decision points · ${k} rollouts per action · seed ${seed}`);
  console.log('(win prob for the side to move, one-tick deviation, then the normal AI plays on)\n');

  const groupBy = (keyFn, filter = () => true) => {
    const g = {};
    for (const r of rows.filter(filter)) (g[keyFn(r)] ??= []).push(r);
    return g;
  };
  const mean = (arr, f) => arr.reduce((s, r) => s + f(r), 0) / arr.length;

  console.log('Regret by tempo (win prob lost vs the best action), and how often the AI picked the best');
  for (const [t, rs] of Object.entries(groupBy((r) => r.tempo))) {
    console.log(`  ${t.padEnd(11)} n=${String(rs.length).padStart(4)}  regret ${pct(mean(rs, (r) => r.regret))}  picked best ${pct(mean(rs, (r) => (r.ai === r.best ? 1 : 0)))}`);
  }

  console.log('\nAI choice → best action (counts) · regret when the AI picked it');
  const conf = {};
  for (const r of rows) (conf[r.ai] ??= {})[r.best] = (conf[r.ai]?.[r.best] ?? 0) + 1;
  for (const [ai, m] of Object.entries(conf)) {
    const rs = rows.filter((r) => r.ai === ai);
    console.log(`  ${ai.padEnd(9)} n=${String(rs.length).padStart(4)} regret ${pct(mean(rs, (r) => r.regret)).padStart(6)} → ${Object.entries(m).sort((p, q) => q[1] - p[1]).map(([b, c]) => `${b} ${c}`).join(' · ')}`);
  }
  console.log('\nRegret by tempo and AI choice');
  for (const [t, rs] of Object.entries(groupBy((r) => `${r.tempo} ${r.ai}`)).sort()) {
    if (rs.length < 10) continue;
    console.log(`  ${t.padEnd(22)} n=${String(rs.length).padStart(4)} regret ${pct(mean(rs, (r) => r.regret))} total ${(rs.reduce((s, r) => s + r.regret, 0)).toFixed(1)}`);
  }

  const actionGap = (label, keyFn, filter) => {
    console.log(`\n${label}: mean win prob of guard / recover minus attack (where both are possible)`);
    const g = groupBy(keyFn, (r) => r.canAttack && filter(r));
    for (const [key, rs] of Object.entries(g).sort()) {
      if (rs.length < 15) continue;
      const gd = mean(rs, (r) => r.wp.guard - r.wp.attack);
      const rc = mean(rs, (r) => r.wp.recover - r.wp.attack);
      const gBest = mean(rs, (r) => (r.wp.guard > r.wp.attack ? 1 : 0));
      console.log(`  ${String(key).padEnd(28)} n=${String(rs.length).padStart(4)}  guard ${(gd * 100).toFixed(1).padStart(5)}  recover ${(rc * 100).toFixed(1).padStart(5)}  guard>attack ${pct(gBest)}`);
    }
  };
  actionGap('By opponent previous action', (r) => r.oppPrev, (r) => r.oppCanAttack);
  actionGap('By my stamina', (r) => `stamina ${bucket(r.myStam, [25, 40, 60, 80])}`, () => true);
  actionGap('By opponent stamina', (r) => `opp stamina ${bucket(r.oppStam, [25, 40, 60, 80])}`, () => true);
  actionGap('By my shield in play', (r) => `my shield ${r.shield}`, (r) => r.oppCanAttack);
  actionGap('By my previous action', (r) => `my prev ${r.myPrev}`, () => true);
  actionGap('Opponent can hurt me here?', (r) => `opp can attack ${r.oppCanAttack}`, () => true);
}

async function duelReport() {
  const n = Number(opt('-n', 2000));
  const round = Number(opt('--round', 6));
  const seed = opt('--seed', 'duel');
  const vs = opt('--vs');
  const tune = opt('--tune');
  const tempo = opt('--tempo');
  const other = vs ? await import(new URL(vs, `file://${process.cwd()}/`).href) : null;
  const { AI_TUNING } = await import('../src/engine/ai.js');
  const tuned = tune ? merge(structuredClone(AI_TUNING), JSON.parse(tune)) : null;
  const rng = createRng(seed);
  let mine = 0;
  let games = 0;
  const byTempo = {};
  for (let i = 0; i < n; i++) {
    const A = draftBot(rng.pick(WARRIOR_IDS), round, `${seed}:${i}:A`).build;
    const B = draftBot(rng.pick(WARRIOR_IDS), round, `${seed}:${i}:B`).build;
    for (const seat of ['a', 'b']) {
      const [ba, bb] = !tempo ? [A, B] : seat === 'a' ? [withTempo(A, tempo), B] : [A, withTempo(B, tempo)];
      const fight = createFight(ba, bb, `${seed}:${i}`);
      const them = fight[seat === 'a' ? 'b' : 'a'];
      const us = fight[seat];
      // "us" runs the current AI (with --tune overrides, if any); "them" runs the other module or the defaults.
      if (other) them.decide = other.decide;
      if (tuned) us.tuning = tuned;
      while (!fight.over) stepFight(fight);
      const s = score(fightOutcome(fight).winner, seat);
      mine += s;
      games++;
      const t = us.f.tactics.tempo;
      (byTempo[t] ??= [0, 0])[0] += s;
      byTempo[t][1]++;
    }
  }
  console.log(`\nDuel · current${tune ? ` + ${tune}` : ''}${tempo ? ` playing ${tempo}` : ''} vs ${vs ?? 'current defaults'} · round ${round} · ${games} games · seed ${seed}`);
  console.log(`  current scores ${pct(mine / games)}  (±${(100 / Math.sqrt(games)).toFixed(1)} pts at 95%)`);
  console.log(`  by its tempo: ${Object.entries(byTempo).map(([t, [s, c]]) => `${t} ${pct(s / c)}`).join(' · ')}`);
}

function merge(base, over) {
  for (const [k, v] of Object.entries(over)) {
    if (v && typeof v === 'object' && !Array.isArray(v)) merge(base[k], v);
    else base[k] = v;
  }
  return base;
}

if (cmd === 'tempo') tempoReport();
else if (cmd === 'duel') await duelReport();
else if (cmd === 'oracle') oracleReport();
else console.log('Usage: node tools/ai-lab.js tempo|oracle [options]');
