#!/usr/bin/env node
/**
 * Balance and debug harness. Runs the same engine as the browser.
 *
 *   node tools/sim.js fight    [--a samurai] [--b knight] [--round R] [--seed S] [--arena rain] [--custom first-blood]
 *   node tools/sim.js replay   --code FOD-…    a fight code (Copy fight code in the game), with its full log
 *   node tools/sim.js matchup  [--a samurai] [--b knight] [--round R] [-n 1000] [--seed S]
 *   node tools/sim.js debate   --code DEBATE-…  a debate code (Settle the debate in the game), and its result
 *   node tools/sim.js drafts   [--rounds 2,5,8] [-n 2000] [--seed S] [--min 40] [--arena rain] [--custom trial] [--mutator holmgang]
 *   node tools/sim.js champions [--rounds 4,8,15] [-n 2000] [--seed S] [--tune '{"lootLead":1}']
 *   node tools/sim.js orders   [--rounds 3,6,9] [-n 2000] [--k 4] [--seed S]
 *   node tools/sim.js bots     [--a smart] [--b greedy] [--rounds 3,6,9,12] [-n 2000] [--seed S]
 *   node tools/sim.js achievements [--players 40] [--runs 50] [--seed S] [--tune '{"streak":4}']
 *   node tools/sim.js heroic   [--levels 0-10] [-n 2000] [--seed S]
 *       whole runs by a smart bot at each Heroic level: crowns, finals reached, wins
 *   node tools/sim.js mutators [-n 2000] [--seed S]
 *       whole runs by a smart bot under each run mutator, and without one
 *   node tools/sim.js rivals   [--rounds 3,6,9,12] [-n 2000] [--seed S] [--styles '{"hoarder":{"bank":1}}']
 *       each rival style (src/data/rivals.js) against a steady rival, by round,
 *       and whole runs by a smart bot without and with a nemesis
 *   node tools/sim.js kits     [--rounds 1,3,6] [-n 500] [--seed S] [--warrior zulu]
 *       each warrior's alternate starting kit (src/data/kits.js) against its
 *       usual one: the same drafted fights, only the kit changed
 *   node tools/sim.js scenarios [-n 60] [--scenario thermopylae]
 *       each historical scenario fight (src/data/scenarios.js): your win
 *       rate with the default choices, and with the best picks and tactics
 *       (every pick, range and tempo; then the best of those with each target)
 *   node tools/sim.js relay    [-n 2000] [--rounds 3,6,9,12] [--heal 0]
 *       the Duo relay against two duels a round, champions' rounds too
 *   node tools/sim.js stand    [-n 40]
 *       Last stand (src/data/laststand.js): stands by every warrior over n
 *       days, the dearest spoils taken: foes beaten, overall and by warrior
 *   node tools/sim.js items    [--warrior maori] [--rounds 3,6,9] [-n 1000] [--seed S]
 *       what each item is worth to one warrior: drafted fights replayed
 *       with only one slot changed (see cmdItems)
 *   any command: [--bots '{"bank":0.67}'] overrides BOT_RULES (src/data/bots.js) for the run
 *
 * Without --round, fight/matchup use each warrior's iconic historical kit.
 * With --round, they use bot-drafted builds from that point in a run.
 */
import { ACHIEVEMENT_RULES, ACHIEVEMENTS } from '../src/data/achievements.js';
import { HEROIC_LEVELS } from '../src/data/heroic.js';
import { MUTATOR_IDS, MUTATORS } from '../src/data/mutators.js';
import { RIVAL_STYLE_IDS, RIVAL_STYLES } from '../src/data/rivals.js';
import { ALT_KITS } from '../src/data/kits.js';
import { SCENARIOS } from '../src/data/scenarios.js';
import { defaultPicks, scenarioFight } from '../src/engine/scenario.js';
import { BOT_RULES } from '../src/data/bots.js';
import { CHAMPION_IDS, CHAMPION_RULES, CHAMPIONS } from '../src/data/champions.js';
import { BAND_LABELS, GEAR_SLOTS } from '../src/data/constants.js';
import { ITEMS, itemsForCulture } from '../src/data/items/index.js';
import { ORDER_IDS, ORDERS } from '../src/data/orders.js';
import { MOUNT_OF, MOUNTS } from '../src/data/mounts.js';
import { SYNERGIES } from '../src/data/synergies.js';
import { TACTIC_OPTIONS } from '../src/data/tactics.js';
import { WARRIORS, WARRIOR_IDS } from '../src/data/warriors.js';
import { checkAchievements } from '../src/engine/achievements.js';
import { championOpponent, draftBot, draftRun, opponentFor, orderFor, playRun } from '../src/engine/bot.js';
import { relay, teamOutcome, teamSynergies } from '../src/engine/duo.js';
import { DUO_RULES } from '../src/data/duo.js';
import * as Stand from '../src/engine/laststand.js';
import { ALLIES, TEAM_SYNERGIES } from '../src/data/teams.js';
import { arenaFor } from '../src/engine/arena.js';
import { iconicBuild } from '../src/engine/builds.js';
import { simulateFight } from '../src/engine/combat.js';
import { buildSynergies } from '../src/engine/fighter.js';
import { buildValue, runDebate, runMatchup, sideWarrior, verdict } from '../src/engine/matchup.js';
import { breakdownLines, formatLog } from '../src/engine/report.js';
import { decodeDebate, decodeFight } from '../src/engine/replay.js';
import { rivalFor } from '../src/engine/lobby.js';
import { createRng } from '../src/engine/rng.js';
import { RULES, eraWarriors, toBuild } from '../src/engine/run.js';
import { createProfile, recordFight } from '../src/engine/unlocks.js';

/**
 * simulateFight's opts from --arena, --custom (a duel custom,
 * data/customs.js) and --mutator (a run twist, data/mutators.js: its
 * battlefield and custom, unless --arena or --custom say otherwise).
 */
const fightOpts = (o) => {
  const m = o.mutator ? MUTATORS[o.mutator].effect : {};
  const arena = o.arena ?? m.arena;
  const custom = o.custom ?? m.custom;
  return { ...(arena ? { arena } : {}), ...(custom ? { custom } : {}) };
};

function parseArgs(argv) {
  const [cmd = 'help', ...rest] = argv;
  const opts = {};
  for (let i = 0; i < rest.length; i++) {
    const k = rest[i].replace(/^-+/, '');
    const v = rest[i + 1] && !rest[i + 1].startsWith('-') ? rest[++i] : true;
    opts[k] = v;
  }
  return { cmd, opts };
}

const pct = (x, n) => (n ? ((100 * x) / n).toFixed(1) : '0.0') + '%';
const pad = (s, n) => String(s).padEnd(n);
const lpad = (s, n) => String(s).padStart(n);

/** What a drafted build shows its foe (bot.js styleOf). */
const shown = (build) => ({ style: build.loadout.ranged ? 'ranged' : 'melee' });

/**
 * Two bot drafts that meet. Each smart bot orders for the other's build as
 * drafted, standing in for the build a rival showed in its last fight.
 * Returns the two runs.
 */
function draftPair([wa, keyA, pa], [wb, keyB, pb], round, mutator = null) {
  const ra = draftRun(wa, round, keyA, pa, wb, mutator);
  const rb = draftRun(wb, round, keyB, pb, wa, mutator);
  if (pa === 'smart') orderFor(ra, keyA, shown(rb));
  if (pb === 'smart') orderFor(rb, keyB, shown(ra));
  return [ra, rb];
}

function buildFor(warriorId, round, seed) {
  if (!WARRIORS[warriorId]) throw new Error(`Unknown warrior "${warriorId}". Options: ${WARRIOR_IDS.join(', ')}`);
  return round ? draftBot(warriorId, Number(round), seed).build : iconicBuild(warriorId);
}

function describeBuild(build) {
  const gear = Object.entries(build.loadout)
    .filter(([, e]) => e)
    .map(([, e]) => ITEMS[e.id].name + (e.q > 1 ? ` ★${e.q}` : ''));
  const perks = [...build.perks, ...(build.relics ?? [])].map((p) => ITEMS[p].name);
  const t = build.tactics;
  return `${WARRIORS[build.warriorId].name}: ${gear.join(', ')}${perks.length ? ` | ${perks.join(', ')}` : ''} | tactics ${t.range}/${t.target}/${t.tempo}`;
}

function cmdFight(o) {
  const seed = o.seed ?? 'demo';
  const A = buildFor(o.a ?? 'samurai', o.round, `${seed}:A`);
  const B = buildFor(o.b ?? 'knight', o.round, `${seed}:B`);
  console.log(describeBuild(A));
  console.log(describeBuild(B));
  console.log('');
  const r = simulateFight(A, B, seed, fightOpts(o));
  for (const line of formatLog(r)) console.log(line);
  console.log('');
  for (const line of breakdownLines(r)) console.log(line);
}

function cmdReplay(o) {
  const d = decodeFight(o.code);
  if (!d.ok) {
    console.log(d.error);
    process.exit(1);
  }
  const f = d.fight;
  if (!d.sameRules) console.log('(This code is from other rules: the fight may not play out as it did.)');
  console.log(`seed ${f.seed}${f.round != null ? ` · round ${f.round}` : ''}${f.arena ? ` · ${f.arena}` : ''}`);
  console.log(describeBuild(f.a) + (f.a.order ? ` | order ${f.a.order}` : '') + (f.a.wounds ? ` | wounds ${JSON.stringify(f.a.wounds)}` : ''));
  console.log(describeBuild(f.b) + (f.b.order ? ` | order ${f.b.order}` : ''));
  if (f.a.tactics.switch) console.log(`A switch: ${JSON.stringify(f.a.tactics.switch)}`);
  if (f.b.tactics.switch) console.log(`B switch: ${JSON.stringify(f.b.tactics.switch)}`);
  console.log('');
  const r = simulateFight(f.a, f.b, f.seed, { arena: f.arena, ...(f.names ? { names: f.names } : {}) });
  for (const line of formatLog(r)) console.log(line);
  console.log('');
  for (const line of breakdownLines(r)) console.log(line);
}

function cmdMatchup(o) {
  const seed = o.seed ?? 'matchup';
  const n = Number(o.n ?? 1000);
  const A = buildFor(o.a ?? 'samurai', o.round, `${seed}:A`);
  const B = buildFor(o.b ?? 'knight', o.round, `${seed}:B`);
  console.log(`A  ${describeBuild(A)}`);
  console.log(`B  ${describeBuild(B)}`);
  const r = runMatchup(A, B, { n, seed });
  console.log('');
  console.log(`${n} fights · A ${pct(r.wins.a, n)} · B ${pct(r.wins.b, n)} · draw ${pct(r.draws, n)} · avg ${r.avgTicks.toFixed(1)} ticks`);
  console.log(`Endings: ${Object.entries(r.methods).map(([m, c]) => `${m} ${pct(c, n)}`).join(' · ')}`);
  for (const side of ['a', 'b']) {
    const k = Object.entries(r.killers[side]).sort((x, y) => y[1] - x[1]);
    if (k.length) console.log(`${side.toUpperCase()} kills by: ${k.map(([id, c]) => `${ITEMS[id].name} ${c}`).join(' · ')}`);
  }
  console.log(`Replay one: node tools/sim.js fight --seed ${r.sampleSeed}${o.round ? ' (note: drafted builds use a different seed in fight mode)' : ''}`);
}

function cmdDebate(o) {
  const d = decodeDebate(o.code);
  if (!d.ok) {
    console.log(d.error);
    process.exit(1);
  }
  const spec = d.debate;
  if (!d.sameRules) console.log('(This code is from other rules: the fights may not play out as they did.)');
  const label = (s) => (s.from === 'build' ? `${s.name ?? WARRIORS[s.build.warriorId].name} (build: ${describeBuild(s.build)})` : `${WARRIORS[s.warrior].name} (${s.from === 'kit' ? 'historical kit' : `round-${spec.round} drafts`})`);
  console.log(`A  ${label(spec.a)}`);
  console.log(`B  ${label(spec.b)}`);
  console.log(`${spec.n} fights · ${spec.arena ?? 'open field'} · seed ${spec.seed}`);
  const r = runDebate(spec);
  const n = r.n;
  const v = verdict(r);
  const name = (side) => WARRIORS[sideWarrior(spec[side])].name;
  console.log('');
  console.log(`A ${pct(r.wins.a, n)} · B ${pct(r.wins.b, n)} · draw ${pct(r.draws, n)} · avg ${r.avgTicks.toFixed(1)} ticks`);
  console.log(v.leader ? `Verdict: ${name(v.leader)} (${(v.leader === 'a' ? v.pct : 100 - v.pct).toFixed(1)}% of decided fights, ±${v.margin.toFixed(1)})` : `Verdict: too close to call (±${v.margin.toFixed(1)})`);
  const allTicks = r.bands.reduce((x, y) => x + y, 0) || 1;
  console.log(`Time at range: ${r.bands.map((t, k) => `${BAND_LABELS[k]} ${pct(t, allTicks)}`).join(' · ')}`);
  console.log(`Endings: ${Object.entries(r.methods).map(([m, c]) => `${m} ${pct(c, n)}`).join(' · ')}`);
  for (const side of ['a', 'b']) {
    const dmg = Object.entries(r.damage[side]).sort((x, y) => y[1] - x[1]);
    console.log(`${side.toUpperCase()} damage: ${dmg.map(([id, c]) => `${ITEMS[id].name} ${c}`).join(' · ') || 'none'} · comebacks ${r.comebacks[side]}`);
  }
  console.log(`Examples (fight seeds ${spec.seed}:<i>): A wins ${r.examples.a ?? '-'} · B wins ${r.examples.b ?? '-'} · closest ${r.examples.close ?? '-'}`);
}

function cmdDrafts(o) {
  const seed = o.seed ?? 'drafts';
  const n = Number(o.n ?? 2000);
  const minSeen = Number(o.min ?? 40);
  const rounds = String(o.rounds ?? '2,5,8')
    .split(',')
    .map(Number);
  // --mutator: both sides draft under the twist's rules, and fight by them.
  const mutator = o.mutator ?? null;
  if (mutator && !MUTATORS[mutator]) throw new Error(`Unknown mutator "${mutator}". Options: ${MUTATOR_IDS.join(', ')}`);
  // An era draft's twist: only its warriors meet.
  const roster = eraWarriors(mutator) ?? WARRIOR_IDS;

  for (const round of rounds) {
    const rng = createRng(`${seed}:${round}`);
    // matrix[x][y] = { score, n }: x's results against y (draws count half)
    const matrix = Object.fromEntries(roster.map((x) => [x, Object.fromEntries(roster.map((y) => [y, { score: 0, n: 0 }]))]));
    const synergyStats = {};
    const methods = {};
    let ticks = 0;
    const itemStats = {}; // id → { seen, score }
    const relicStats = {}; // "relicId@warriorId" → { seen, score }
    const orderStats = {}; // "orderId@warriorId" → { seen, score }; "none" for no order
    const tacticStats = {}; // "range:hold" → { seen, score }
    const warriorStats = {}; // warriorId → { seen, score }, baseline for item deltas
    const note = (key, store, score) => {
      const s = (store[key] ??= { seen: 0, score: 0 });
      s.seen++;
      s.score += score;
    };

    for (let i = 0; i < n; i++) {
      const wa = rng.pick(roster);
      const wb = rng.pick(roster);
      const pa = rng.chance(BOT_RULES.smartShare) ? 'smart' : 'random';
      const pb = rng.chance(BOT_RULES.smartShare) ? 'smart' : 'random';
      const [A, B] = draftPair([wa, `${seed}:${round}:${i}:A`, pa], [wb, `${seed}:${round}:${i}:B`, pb], round, mutator).map(toBuild);
      const r = simulateFight(A, B, `${seed}:${round}:${i}`, fightOpts(o));
      ticks += r.ticks;
      methods[r.method] = (methods[r.method] ?? 0) + 1;

      const scoreA = r.winner === 'a' ? 1 : r.winner === 'b' ? 0 : 0.5;
      for (const [build, score] of [
        [A, scoreA],
        [B, 1 - scoreA],
      ]) {
        note(build.warriorId, warriorStats, score);
        for (const e of Object.values(build.loadout)) if (e) note(e.id, itemStats, score);
        for (const p of build.perks) note(p, itemStats, score);
        for (const id of build.relics ?? []) note(`${id}@${build.warriorId}`, relicStats, score);
        note(`${build.order ?? 'none'}@${build.warriorId}`, orderStats, score);
        for (const [k, v] of Object.entries(build.tactics)) note(`${k}:${v}`, tacticStats, score);
      }
      // Tiered synergies count each breakpoint apart: "id@need".
      for (const [build, score] of [
        [A, scoreA],
        [B, 1 - scoreA],
      ]) {
        for (const s of buildSynergies(build).filter((x) => x.active)) {
          note(s.tiers.length > 1 ? `${s.id}@${s.tiers[s.tier - 1].need}` : s.id, synergyStats, score);
        }
      }

      matrix[wa][wb].score += scoreA;
      matrix[wa][wb].n++;
      matrix[wb][wa].score += 1 - scoreA;
      matrix[wb][wa].n++;
    }

    console.log(`\n══ Round ${round} · ${n} drafted fights · seed ${seed} ══`);
    const short = (id) => WARRIORS[id].name.slice(0, 8);
    console.log('\nWarrior score vs other warriors (mirrors excluded), then row-vs-column matrix');
    for (const x of roster) {
      let sc = 0;
      let cnt = 0;
      for (const y of roster) if (y !== x) (sc += matrix[x][y].score), (cnt += matrix[x][y].n);
      console.log(`  ${pad(WARRIORS[x].name, 16)}${lpad(pct(sc, cnt), 7)}  (${cnt} fights)`);
    }
    const scores = roster.map((x) => {
      let sc = 0;
      let cnt = 0;
      for (const y of roster) if (y !== x) (sc += matrix[x][y].score), (cnt += matrix[x][y].n);
      return (100 * sc) / cnt;
    });
    console.log(`  spread ${(Math.max(...scores) - Math.min(...scores)).toFixed(1)} points`);
    console.log(`  ${pad('', 10)}${roster.map((y) => lpad(short(y), 9)).join('')}`);
    for (const x of roster) {
      const cells = roster.map((y) => (x === y ? lpad('·', 9) : lpad(pct(matrix[x][y].score, matrix[x][y].n), 9)));
      console.log(`  ${pad(short(x), 10)}${cells.join('')}`);
    }
    console.log(`\nAvg length ${(ticks / n).toFixed(1)} ticks · ${Object.entries(methods).map(([m, c]) => `${m} ${pct(c, n)}`).join(' · ')}`);

    const base = (w) => warriorStats[w].score / warriorStats[w].seen;
    console.log(`\nItems: score when equipped, and Δ vs that warrior's average (min ${minSeen} appearances)`);
    console.log(`  ${pad('item', 24)}${pad('warrior', 9)}${lpad('seen', 6)}${lpad('score', 8)}${lpad('Δ', 8)}`);
    Object.entries(itemStats)
      .filter(([, s]) => s.seen >= minSeen)
      .map(([id, s]) => ({ id, s, delta: s.score / s.seen - base(ITEMS[id].culture) }))
      .sort((x, y) => y.delta - x.delta)
      .forEach(({ id, s, delta }) => {
        const d = `${delta >= 0 ? '+' : ''}${(delta * 100).toFixed(1)}`;
        console.log(`  ${pad(ITEMS[id].name, 24)}${pad(ITEMS[id].culture, 9)}${lpad(s.seen, 6)}${lpad(pct(s.score, s.seen), 8)}${lpad(d, 8)}`);
      });

    // Relics belong to no culture: each holder's score is set against that warrior's average.
    const byHolder = (stats) => {
      const out = {};
      for (const [key, s] of Object.entries(stats)) {
        const [id, w] = key.split('@');
        const r = (out[id] ??= { seen: 0, score: 0, delta: 0 });
        r.seen += s.seen;
        r.score += s.score;
        r.delta += s.score - base(w) * s.seen;
      }
      return Object.entries(out).sort((x, y) => y[1].delta / y[1].seen - x[1].delta / x[1].seen);
    };
    const holderRow = (name, r) => {
      const d = r.delta / r.seen;
      return `  ${pad(name, 24)}${lpad(r.seen, 15)}${lpad(pct(r.score, r.seen), 8)}${lpad(`${d >= 0 ? '+' : ''}${(d * 100).toFixed(1)}`, 8)}`;
    };
    const relics = byHolder(relicStats);
    if (relics.length) {
      console.log("\nRelics: score when held, and Δ vs the holder's average");
      for (const [id, r] of relics) console.log(holderRow(ITEMS[id].name, r));
    }
    // Orders too: each issuer against that warrior's average.
    console.log("\nBattle orders: score when issued, and Δ vs the issuer's average");
    for (const [id, r] of byHolder(orderStats)) console.log(holderRow(ORDERS[id]?.name ?? 'No order', r));

    console.log('\nSynergies (score while active)');
    for (const [key, st] of Object.entries(synergyStats).sort((x, y) => y[1].seen - x[1].seen)) {
      const [id, at] = key.split('@');
      const syn = SYNERGIES.find((s) => s.id === id);
      const owners = syn.warriors ?? ['any'];
      console.log(`  ${pad(syn.name + (at ? ` (${at})` : ''), 24)}${pad(owners.join(','), 9)}${lpad(st.seen, 6)}${lpad(pct(st.score, st.seen), 8)}`);
    }

    console.log('\nTactics');
    for (const key of Object.keys(TACTIC_OPTIONS)) {
      const parts = TACTIC_OPTIONS[key].map((opt) => {
        const s = tacticStats[`${key}:${opt.id}`];
        return `${opt.id} ${s ? pct(s.score, s.seen) : '-'}`;
      });
      console.log(`  ${pad(key, 8)}${parts.join(' · ')}`);
    }
  }
}

/**
 * How a drafted build does against the champion of a round: the loot
 * rounds' champions, or the final one at any other round.
 */
function cmdChampions(o) {
  const seed = o.seed ?? 'champions';
  const n = Number(o.n ?? 2000);
  // --tune overrides CHAMPION_RULES for this run, to try values before setting them.
  if (o.tune) Object.assign(CHAMPION_RULES, JSON.parse(o.tune));
  const rounds = String(o.rounds ?? '4,8,15')
    .split(',')
    .map(Number);
  for (const round of rounds) {
    const kind = CHAMPION_RULES.lootRounds.includes(round) ? 'loot' : 'final';
    const rng = createRng(`${seed}:${round}`);
    const byChampion = {};
    const byWarrior = {};
    let score = 0;
    for (let i = 0; i < n; i++) {
      const w = rng.pick(WARRIOR_IDS);
      const id = rng.pick(CHAMPION_IDS.filter((c) => CHAMPIONS[c].warriorId !== w));
      const key = `${seed}:${round}:${i}`;
      const personality = rng.chance(BOT_RULES.smartShare) ? 'smart' : 'random';
      const B = championOpponent(key, round, { id, kind }).build;
      const ra = draftRun(w, round, key, personality, CHAMPIONS[id].warriorId);
      if (personality === 'smart') orderFor(ra, key, shown(B));
      const A = toBuild(ra);
      const r = simulateFight(A, B, `${key}:fight`);
      const s = r.winner === 'a' ? 1 : r.winner === 'b' ? 0 : 0.5;
      score += s;
      for (const [k, store] of [
        [id, byChampion],
        [w, byWarrior],
      ]) {
        const e = (store[k] ??= { seen: 0, score: 0 });
        e.seen++;
        e.score += s;
      }
    }
    console.log(`
══ Round ${round} · ${kind} champion · ${n} fights · drafted build's score ${pct(score, n)} ══`);
    console.log('By champion (your score against them)');
    for (const [id, e] of Object.entries(byChampion).sort((x, y) => x[1].score / x[1].seen - y[1].score / y[1].seen)) {
      console.log(`  ${pad(CHAMPIONS[id].name, 22)}${pad(WARRIORS[CHAMPIONS[id].warriorId].name, 18)}${lpad(e.seen, 6)}${lpad(pct(e.score, e.seen), 8)}`);
    }
    console.log('By your warrior');
    for (const [w, e] of Object.entries(byWarrior).sort((x, y) => x[1].score / x[1].seen - y[1].score / y[1].seen)) {
      console.log(`  ${pad(WARRIORS[w].name, 22)}${lpad(e.seen, 24)}${lpad(pct(e.score, e.seen), 8)}`);
    }
  }
}

/**
 * What each battle order is worth: drafted pairs fight on a battlefield
 * drawn as in a run, without orders and then with one side's order, on the
 * same seeds. Split by whether the opponent carries a ranged weapon, since
 * that's what the shop shows you about them (their warrior).
 *   npm run sim -- orders --rounds 3,6,9 -n 3000 [--k 4]
 */
function cmdOrders(o) {
  const seed = o.seed ?? 'orders';
  const n = Number(o.n ?? 2000);
  const k = Number(o.k ?? 4);
  const rounds = String(o.rounds ?? '3,6,9')
    .split(',')
    .map(Number);
  const strip = ({ order, ...b }) => b;
  for (const round of rounds) {
    const rng = createRng(`${seed}:${round}`);
    const stats = {}; // "orderId:vs-ranged|vs-melee" → { seen, delta }
    for (let i = 0; i < n; i++) {
      const key = `${seed}:${round}:${i}`;
      const A = strip(draftBot(rng.pick(WARRIOR_IDS), round, `${key}:A`, 'greedy').build);
      const B = strip(draftBot(rng.pick(WARRIOR_IDS), round, `${key}:B`, 'greedy').build);
      const arena = arenaFor(key, round);
      const score = (a) => {
        let s = 0;
        for (let j = 0; j < k; j++) {
          const r = simulateFight(a, B, `${key}:${j}`, { arena });
          s += r.winner === 'a' ? 1 : r.winner === 'b' ? 0 : 0.5;
        }
        return s / k;
      };
      const base = score(A);
      const vs = `${A.loadout.ranged ? 'R' : 'M'}-vs-${B.loadout.ranged ? 'R' : 'M'}`;
      for (const id of ORDER_IDS) {
        if (ORDERS[id].needs === 'ranged' && !A.loadout.ranged) continue;
        const e = (stats[`${id}:${vs}`] ??= { seen: 0, delta: 0 });
        e.seen++;
        e.delta += score({ ...A, order: id }) - base;
      }
    }
    console.log(`\n══ Round ${round} · ${n} pairs × ${k} fights: Δ score from issuing the order ══`);
    const cells = ['R-vs-R', 'R-vs-M', 'M-vs-R', 'M-vs-M'];
    console.log(`  ${pad('(R ranged, M melee)', 22)}${cells.map((c) => lpad(c, 15)).join('')}`);
    for (const id of ORDER_IDS) {
      const cell = (vs) => {
        const e = stats[`${id}:${vs}`];
        if (!e) return lpad('—', 15);
        const d = (100 * e.delta) / e.seen;
        return lpad(`${d >= 0 ? '+' : ''}${d.toFixed(1)} (${e.seen})`, 15);
      };
      console.log(`  ${pad(`${ORDERS[id].name} ${ORDERS[id].cost}g`, 22)}${cells.map(cell).join('')}`);
    }
  }
}

/**
 * Bot personalities head to head: one warrior drafted by each (own seeds,
 * each knowing it fights that warrior), fighting in both seatings. Prints
 * --a's score, both sides' kit value and how often each had an order.
 * --bots overrides BOT_RULES, as for any command.
 */
function cmdBots(o) {
  const [pa, pb] = [o.a ?? 'smart', o.b ?? 'greedy'];
  const seed = o.seed ?? 'bots';
  const n = Number(o.n ?? 1000);
  const rounds = String(o.rounds ?? '3,6,9,12')
    .split(',')
    .map(Number);
  console.log(`${pa} vs ${pb}${o.bots ? ` (bots ${o.bots})` : ''}`);
  for (const round of rounds) {
    const rng = createRng(`${seed}:${round}`);
    let score = 0;
    const kit = { a: 0, b: 0 };
    const orders = { a: 0, b: 0 };
    const gold = { a: 0, b: 0 };
    for (let i = 0; i < n; i++) {
      const w = rng.pick(WARRIOR_IDS);
      const key = `${seed}:${round}:${i}`;
      const [ra, rb] = draftPair([w, `${key}:A`, pa], [w, `${key}:B`, pb], round);
      const [A, B] = [toBuild(ra), toBuild(rb)];
      gold.a += ra.gold;
      gold.b += rb.gold;
      const s = (r, side) => (r.winner === side ? 1 : r.winner ? 0 : 0.5);
      score += s(simulateFight(A, B, `${key}:1`), 'a') + s(simulateFight(B, A, `${key}:2`), 'b');
      kit.a += buildValue(A);
      kit.b += buildValue(B);
      orders.a += A.order ? 1 : 0;
      orders.b += B.order ? 1 : 0;
    }
    console.log(
      `  round ${String(round).padStart(2)}: ${pa} scores ${pct(score, 2 * n)} · kit ${(kit.a / n).toFixed(1)}g vs ${(kit.b / n).toFixed(1)}g · banked ${(gold.a / n).toFixed(1)}g vs ${(gold.b / n).toFixed(1)}g · orders ${pct(orders.a, n)} vs ${pct(orders.b, n)}`,
    );
  }
}

/**
 * How hard each achievement is: bot players (smart, in your seat) each
 * play a career of runs from a fresh profile, recruiting as they go.
 * "runs" is the share of single runs that meet it; "careers" the share of
 * players who earned it, and at which run (median).
 */
function cmdAchievements(o) {
  if (o.tune) Object.assign(ACHIEVEMENT_RULES, JSON.parse(o.tune));
  const players = Number(o.players ?? 40);
  const runs = Number(o.runs ?? 50);
  const seed = o.seed ?? 'achievements';
  const inRuns = Object.fromEntries(ACHIEVEMENTS.map((a) => [a.id, 0]));
  const firstAt = Object.fromEntries(ACHIEVEMENTS.map((a) => [a.id, []]));
  const ends = { won: 0, crowned: 0 };
  for (let p = 0; p < players; p++) {
    const profile = createProfile();
    for (let k = 1; k <= runs; k++) {
      // This run alone, against a profile with nothing earned.
      const alone = { ...createProfile(), unlocked: profile.unlocked, finishedWith: [...profile.finishedWith] };
      const seen = new Set();
      const note = (run, fight) => {
        for (const id of checkAchievements(alone, run, fight)) seen.add(id);
        for (const id of checkAchievements(profile, run, fight)) firstAt[id].push(k);
      };
      const run = playRun(`${seed}:${p}:${k}`, 'smart', profile.unlocked, {
        onShop: (r) => note(r, null),
        onFight: (r, f) => {
          recordFight(profile, f.opponent, f.outcome, r.seed);
          note(r, f);
        },
      });
      for (const id of seen) inRuns[id]++;
      if (run.status === 'won') ends.won++;
      if (run.crowned) ends.crowned++;
    }
  }
  const total = players * runs;
  console.log(`${players} players x ${runs} runs: ${pct(ends.won, total)} of runs finished, ${pct(ends.crowned, total)} crowned`);
  console.log(`${'achievement'.padEnd(18)} ${'runs'.padStart(6)} ${'careers'.padStart(8)}  median run`);
  for (const a of ACHIEVEMENTS) {
    const at = firstAt[a.id].sort((x, y) => x - y);
    const med = at.length ? at[Math.floor((at.length - 1) / 2)] : '-';
    console.log(`${a.name.padEnd(18)} ${pct(inRuns[a.id], total).padStart(6)} ${pct(at.length, players).padStart(8)}  ${med}`);
  }
}

/**
 * What each item is worth to one warrior. Drafts n fights for the warrior
 * against random drafted rivals, as `drafts` does, then replays each fight
 * with only one slot changed: every item of the warrior's for that slot (at
 * the quality the build had there, whatever the build's market tier), or
 * nothing. Training is scored by its margin: the build with it against the
 * build without it, the rest kept. Each variant meets the same rival with the same seed, so
 * the differences don't depend on which builds happen to hold an item, as
 * the drafts report's Δ does. ± is one standard error of the paired
 * difference.
 */
function cmdItems(o) {
  const w = o.warrior ?? o.a ?? 'maori';
  if (!WARRIORS[w]) throw new Error(`Unknown warrior "${w}". Options: ${WARRIOR_IDS.join(', ')}`);
  const seed = o.seed ?? 'items';
  const n = Number(o.n ?? 1000);
  const rounds = String(o.rounds ?? o.round ?? '3,6,9')
    .split(',')
    .map(Number);
  const pool = itemsForCulture(WARRIORS[w].culture);
  // key -> { n, score, d, dd }: d sums the paired difference from the slot's
  // "nothing" variant (or, for training, from the build without it).
  const add = (store, key, score, d) => {
    const s = (store[key] ??= { n: 0, score: 0, d: 0, dd: 0 });
    s.n++;
    s.score += score;
    s.d += d;
    s.dd += d * d;
  };
  const se = (s) => Math.sqrt(Math.max(0, s.dd / s.n - (s.d / s.n) ** 2) / s.n);
  const pts = (x) => `${x >= 0 ? '+' : ''}${(100 * x).toFixed(1)}`;

  for (const round of rounds) {
    const rng = createRng(`${seed}:${w}:${round}`);
    const gear = {}; // "slot|id" ('' for nothing)
    const held = {}; // "slot|id" -> builds that had it
    const training = {};
    const trained = {};
    let base = 0;
    for (let i = 0; i < n; i++) {
      const foe = rng.pick(WARRIOR_IDS);
      const pa = rng.chance(BOT_RULES.smartShare) ? 'smart' : 'random';
      const pb = rng.chance(BOT_RULES.smartShare) ? 'smart' : 'random';
      const [ra, rb] = draftPair([w, `${seed}:${round}:${i}:A`, pa], [foe, `${seed}:${round}:${i}:B`, pb], round);
      const A = toBuild(ra);
      const B = toBuild(rb);
      const play = (build) => {
        const r = simulateFight(build, B, `${seed}:${round}:${i}`);
        return r.winner === 'a' ? 1 : r.winner === 'b' ? 0 : 0.5;
      };
      base += play(A);
      for (const slot of GEAR_SLOTS) {
        const cands = pool.filter((it) => it.kind !== 'perk' && it.slot === slot);
        if (!cands.length) continue;
        const cur = A.loadout[slot];
        const had = `${slot}|${cur?.id ?? ''}`;
        held[had] = (held[had] ?? 0) + 1;
        const variant = (id) => {
          const b = structuredClone(A);
          b.loadout[slot] = id ? { id, q: cur?.q ?? 1 } : null;
          return play(b);
        };
        const none = variant(null);
        add(gear, `${slot}|`, none, 0);
        for (const c of cands) {
          const s = variant(c.id);
          add(gear, `${slot}|${c.id}`, s, s - none);
        }
      }
      for (const p of pool.filter((it) => it.kind === 'perk')) {
        if (A.perks.includes(p.id)) trained[p.id] = (trained[p.id] ?? 0) + 1;
        const rest = A.perks.filter((x) => x !== p.id).slice(0, RULES.maxPerks - 1);
        const without = play({ ...A, perks: rest });
        const withIt = play({ ...A, perks: [...rest, p.id] });
        add(training, p.id, withIt, withIt - without);
      }
    }

    console.log(`\n══ ${WARRIORS[w].name} · round ${round} · ${n} drafted fights per variant · seed ${seed} ══`);
    console.log(`As drafted: ${pct(base, n)}. Each slot: the same fights with only that slot changed (★ as the build had it).`);
    for (const slot of GEAR_SLOTS) {
      const rows = Object.entries(gear).filter(([k]) => k.startsWith(`${slot}|`));
      if (rows.length < 2) continue;
      console.log(`\n  ${slot}`);
      console.log(`    ${pad('item', 24)}${lpad('tier', 5)}${lpad('cost', 5)}${lpad('held', 7)}${lpad('score', 8)}${lpad('vs none', 14)}`);
      rows
        .sort(([, x], [, y]) => y.score - x.score)
        .forEach(([k, s]) => {
          const id = k.split('|')[1];
          const it = id ? ITEMS[id] : null;
          const name = it ? it.name : '(nothing)';
          const vs = it ? `${pts(s.d / s.n)} ±${(100 * se(s)).toFixed(1)}` : '';
          console.log(
            `    ${pad(name, 24)}${lpad(it ? it.tier : '', 5)}${lpad(it ? `${it.cost}g` : '', 5)}${lpad(pct(held[k] ?? 0, s.n), 7)}${lpad(pct(s.score, s.n), 8)}${lpad(vs, 14)}`,
          );
        });
    }
    const perks = Object.entries(training);
    if (perks.length) {
      console.log(`\n  training: the build with it vs without it`);
      console.log(`    ${pad('item', 24)}${lpad('tier', 5)}${lpad('cost', 5)}${lpad('held', 7)}${lpad('margin', 14)}`);
      perks
        .sort(([, x], [, y]) => y.d / y.n - x.d / x.n)
        .forEach(([id, s]) => {
          const it = ITEMS[id];
          console.log(`    ${pad(it.name, 24)}${lpad(it.tier, 5)}${lpad(`${it.cost}g`, 5)}${lpad(pct(trained[id] ?? 0, s.n), 7)}${lpad(`${pts(s.d / s.n)} ±${(100 * se(s)).toFixed(1)}`, 14)}`);
        });
    }
  }
}

function cmdHeroic(o) {
  const n = Number(o.n ?? 2000);
  const seed = o.seed ?? 'heroic';
  const [lo, hi] = String(o.levels ?? '0-10').split('-').map(Number);
  console.log(`Heroic levels: ${n} runs each by a smart bot
`);
  console.log(`  ${pad('level', 7)}${lpad('crowned', 9)}${lpad('final', 8)}${lpad('wins', 7)}${lpad('rounds', 8)}  handicap added`);
  for (let level = lo; level <= (hi ?? lo); level++) {
    let crowned = 0;
    let finals = 0;
    let wins = 0;
    let rounds = 0;
    for (let i = 0; i < n; i++) {
      const run = playRun(`${seed}:${i}`, 'smart', null, { heroic: level });
      if (run.crowned) crowned++;
      if (run.status === 'won') finals++;
      wins += run.wins;
      rounds += run.history.length;
    }
    const text = HEROIC_LEVELS.find((l) => l.level === level)?.text ?? '';
    console.log(`  ${pad(level, 7)}${lpad(pct(crowned, n), 9)}${lpad(pct(finals, n), 8)}${lpad((wins / n).toFixed(1), 7)}${lpad((rounds / n).toFixed(1), 8)}  ${text}`);
  }
}

function cmdMutators(o) {
  const n = Number(o.n ?? 2000);
  const seed = o.seed ?? 'mutators';
  console.log(`Run mutators: ${n} runs each by a smart bot (same seeds)
`);
  console.log(`  ${pad('mutator', 14)}${lpad('crowned', 9)}${lpad('final', 8)}${lpad('wins', 7)}${lpad('rounds', 8)}${lpad('ticks', 7)}${lpad('ranged', 8)}${lpad('gold', 6)}`);
  for (const id of [null, ...MUTATOR_IDS]) {
    let crowned = 0;
    let finals = 0;
    let wins = 0;
    let rounds = 0;
    let ticks = 0;
    let fights = 0;
    let ranged = 0;
    let gold = 0;
    for (let i = 0; i < n; i++) {
      const run = playRun(`${seed}:${i}`, 'smart', null, {
        mutator: id,
        onFight: (_, f) => {
          ticks += f.ticks;
          fights++;
        },
      });
      if (run.crowned) crowned++;
      if (run.status === 'won') finals++;
      if (run.loadout.ranged) ranged++;
      wins += run.wins;
      gold += run.gold;
      rounds += run.history.length;
    }
    const name = id ? MUTATORS[id].name : '(none)';
    console.log(`  ${pad(name, 14)}${lpad(pct(crowned, n), 9)}${lpad(pct(finals, n), 8)}${lpad((wins / n).toFixed(1), 7)}${lpad((rounds / n).toFixed(1), 8)}${lpad((ticks / fights).toFixed(0), 7)}${lpad(pct(ranged, n), 8)}${lpad((gold / n).toFixed(1), 6)}`);
  }
}

/**
 * Each rival style against a steady rival: the same warriors and seeds for
 * every style, both drafted as rivals are (bot.js draftRun with a style),
 * each ordering for the other. Then whole runs by a smart bot, as `heroic`
 * plays them, with no nemesis and with one (a steady Persian Immortal).
 */
function cmdRivals(o) {
  const n = Number(o.n ?? 2000);
  const seed = o.seed ?? 'rivals';
  const rounds = String(o.rounds ?? '3,6,9,12').split(',').map(Number);
  if (o.styles) for (const [id, t] of Object.entries(JSON.parse(o.styles))) Object.assign(RIVAL_STYLES[id], t);
  console.log(`Rival styles: ${n} fights a round against a steady rival (same warriors and seeds)
`);
  console.log(`  ${pad('style', 10)}${rounds.map((r) => lpad(`r${r}`, 8)).join('')}`);
  for (const id of RIVAL_STYLE_IDS) {
    const cells = rounds.map((round) => {
      let score = 0;
      for (let i = 0; i < n; i++) {
        const rng = createRng(`${seed}:${round}:${i}`);
        const wa = rng.pick(WARRIOR_IDS);
        const wb = rng.pick(WARRIOR_IDS);
        const keyA = `${seed}:${round}:${i}:A`;
        const keyB = `${seed}:${round}:${i}:B`;
        const pa = RIVAL_STYLES[id].personality;
        const ra = draftRun(wa, round, keyA, pa, wb, null, id);
        const rb = draftRun(wb, round, keyB, 'smart', wa, null, 'steady');
        if (pa === 'smart') orderFor(ra, keyA, shown(rb));
        orderFor(rb, keyB, shown(ra));
        const f = simulateFight(toBuild(ra), toBuild(rb), `${seed}:${round}:${i}:fight`);
        score += f.winner === 'a' ? 1 : f.winner ? 0 : 0.5;
      }
      return lpad(pct(score, n), 8);
    });
    console.log(`  ${pad(RIVAL_STYLES[id].name, 10)}${cells.join('')}`);
  }
  console.log(`
Whole runs by a smart bot, ${n} each (same seeds)
`);
  console.log(`  ${pad('', 14)}${lpad('crowned', 9)}${lpad('final', 8)}${lpad('wins', 7)}${lpad('rounds', 8)}${lpad('nemesis', 9)}`);
  const nemesis = { name: 'Test', style: 'steady', warriorId: 'persian' };
  for (const [label, hooks] of [['no nemesis', {}], ['a nemesis', { nemesis }]]) {
    let crowned = 0;
    let finals = 0;
    let wins = 0;
    let rounds = 0;
    let met = 0;
    let beat = 0;
    for (let i = 0; i < n; i++) {
      const run = playRun(`${seed}:run:${i}`, 'smart', null, {
        ...hooks,
        onFight: (r, f) => {
          const h = r.history.at(-1);
          if (h.champion || !r.lobby) return;
          if (!rivalFor(r.lobby, h.round).nemesis) return;
          met++;
          if (f.outcome === 'win') beat++;
        },
      });
      if (run.crowned) crowned++;
      if (run.status === 'won') finals++;
      wins += run.wins;
      rounds += run.history.length;
    }
    const nem = met ? `${pct(beat, met)} won` : '';
    console.log(`  ${pad(label, 14)}${lpad(pct(crowned, n), 9)}${lpad(pct(finals, n), 8)}${lpad((wins / n).toFixed(1), 7)}${lpad((rounds / n).toFixed(1), 8)}  ${nem}`);
  }
}

/**
 * Alternate kits: for each warrior, smart drafts with its usual kit and with
 * its alternate one meet the same field (random warriors, smart drafts, the
 * same seeds), each ordering for the other. Scores the two kits get, and the
 * difference.
 */
function cmdKits(o) {
  const n = Number(o.n ?? 500);
  const seed = o.seed ?? 'kits';
  const rounds = String(o.rounds ?? '1,3,6').split(',').map(Number);
  const ids = o.warrior ? [o.warrior] : WARRIOR_IDS.filter((w) => ALT_KITS[w]);
  console.log(`Alternate kits: ${n} fights a round, usual kit → alternate (same field and seeds)
`);
  console.log(`  ${pad('warrior', 15)}${pad('kit', 22)}${rounds.map((r) => lpad(`r${r}`, 22)).join('')}`);
  for (const w of ids) {
    const cells = rounds.map((round) => {
      const score = [0, 0];
      for (let i = 0; i < n; i++) {
        const rng = createRng(`${seed}:${round}:${i}`);
        const wb = rng.pick(WARRIOR_IDS);
        const keyA = `${seed}:${w}:${round}:${i}:A`;
        const keyB = `${seed}:${w}:${round}:${i}:B`;
        const rb = draftRun(wb, round, keyB, 'smart', w);
        [null, 'alt'].forEach((kit, k) => {
          const ra = draftRun(w, round, keyA, 'smart', wb, null, null, kit);
          orderFor(ra, keyA, shown(toBuild(rb)));
          const f = simulateFight(toBuild(ra), toBuild(rb), `${seed}:${w}:${round}:${i}:fight`);
          score[k] += f.winner === 'a' ? 1 : f.winner ? 0 : 0.5;
        });
      }
      const d = (100 * (score[1] - score[0])) / n;
      return lpad(`${pct(score[0], n)} → ${pct(score[1], n)} ${d >= 0 ? '+' : ''}${d.toFixed(1)}`, 22);
    });
    console.log(`  ${pad(WARRIORS[w].name, 15)}${pad(ALT_KITS[w].name, 22)}${cells.join('')}`);
  }
}

const { cmd, opts } = parseArgs(process.argv.slice(2));
if (opts.bots) Object.assign(BOT_RULES, JSON.parse(opts.bots));
/**
 * Historical scenarios: each fight's win rate with the defaults, and with
 * the best choices, over attempts 0..n-1 (the seeds a player's retries get).
 */
/**
 * Horses, charge only (data/mounts.js, a lab): each mounted warrior's
 * drafted builds with and without their horse, against drafted foes, the
 * same fights. Δ is the points of win rate the horse adds; split by whether
 * the build has a polearm to charge with and whether the foe has one to
 * brace. Then what the charges did.
 */
function cmdHorses(o) {
  const seed = o.seed ?? 'horses';
  const n = Number(o.n ?? 600);
  const k = Number(o.k ?? 4);
  const rounds = String(o.rounds ?? '3,6,9').split(',').map(Number);
  const riders = o.warrior ? [o.warrior] : Object.keys(MOUNT_OF);
  const pts = (r) => (r.winner === 'a' ? 1 : r.winner === 'b' ? 0 : 0.5);
  const sign = (d) => `${d >= 0 ? '+' : ''}${d.toFixed(1)}`;
  for (const round of rounds) {
    console.log(`
══ Round ${round} · ${n} drafted builds per rider × ${k} fights, with and without the horse ══`);
    console.log(`  ${pad('', 14)}${['base', 'Δ all', 'Δ lance', 'Δ no lance', 'Δ v brace', 'Δ v none'].map((h) => lpad(h, 11)).join('')}   charges: braced, hit, knocked down, killed · ticks`);
    for (const id of riders) {
      const rng = createRng(`${seed}:${round}:${id}`);
      const cell = () => ({ n: 0, d: 0 });
      const c = { all: cell(), lance: cell(), none: cell(), vBrace: cell(), vNone: cell() };
      let base = 0;
      const ch = { n: 0, braced: 0, hit: 0, down: 0, kill: 0 };
      let ticks = 0;
      let ticks0 = 0;
      for (let i = 0; i < n; i++) {
        const key = `${seed}:${round}:${id}:${i}`;
        // Without a horse bought as training: the lab adds one itself.
        const drafted = draftBot(id, round, `${key}:A`, 'smart').build;
        const A = { ...drafted, perks: drafted.perks.filter((p) => !ITEMS[p].mount) };
        const B = draftBot(rng.pick(WARRIOR_IDS), round, `${key}:B`, 'smart').build;
        const arena = arenaFor(key, round);
        const lance = !!A.loadout.long;
        const brace = !!B.loadout.long;
        let s0 = 0;
        let s1 = 0;
        for (let j = 0; j < k; j++) {
          const r0 = simulateFight(A, B, `${key}:${j}`, { arena });
          const r1 = simulateFight({ ...A, mount: MOUNT_OF[id] }, B, `${key}:${j}`, { arena });
          s0 += pts(r0);
          s1 += pts(r1);
          ticks0 += r0.ticks;
          ticks += r1.ticks;
          for (const e of r1.events) {
            if (e.type === 'charge') {
              ch.n++;
              if (e.braced) ch.braced++;
            }
            if (e.type === 'attack' && e.charge) {
              if (e.dmg != null) ch.hit++;
              if (e.knockedDown) ch.down++;
              if (r1.events.some((d) => d.type === 'death' && d.t === e.t && d.who === 'b')) ch.kill++;
            }
          }
        }
        const d = (s1 - s0) / k;
        base += s0 / k;
        for (const name of ['all', lance ? 'lance' : 'none', brace ? 'vBrace' : 'vNone']) {
          c[name].n++;
          c[name].d += d;
        }
      }
      const show = (e) => (e.n ? `${sign((100 * e.d) / e.n)} (${e.n})` : '—');
      const row = [pct(base, n), show(c.all), show(c.lance), show(c.none), show(c.vBrace), show(c.vNone)];
      console.log(
        `  ${pad(MOUNTS[MOUNT_OF[id]].name, 14)}${row.map((x) => lpad(x, 11)).join('')}   ${pct(ch.braced, ch.n)}, ${pct(ch.hit, ch.n)}, ${pct(ch.down, ch.n)}, ${pct(ch.kill, ch.n)} · ${(ticks0 / n / k).toFixed(1)} → ${(ticks / n / k).toFixed(1)}`,
      );
    }
  }
}

/**
 * The Duo run (src/engine/duo.js): you and a partner, both smart drafts,
 * against a pair of round opponents. How often a pair wins with each choice
 * of foe and with the better one (what a choice can be worth at most), how
 * often a round splits 1-1 and goes to blood left.
 *   npm run sim -- duo [-n 2000] [--rounds 3,6,9]
 */
function cmdDuo(o) {
  const seed = o.seed ?? 'duo';
  const n = Number(o.n ?? 2000);
  const rounds = String(o.rounds ?? '3,6,9').split(',').map(Number);
  const pct = (x) => `${((100 * x) / n).toFixed(1)}%`.padStart(7);
  console.log(`Duo rounds: ${n} pairs against pairs per round (smart drafts against round opponents)`);
  console.log(`  round   first   second   better   split   split on blood   2-0 either way`);
  for (const round of rounds) {
    const rng = createRng(`${seed}:${round}`);
    const c = { first: 0, second: 0, better: 0, split: 0, blood: 0, sweep: 0 };
    for (let i = 0; i < n; i++) {
      const key = `${seed}:${round}:${i}`;
      const [you, partner] = [rng.pick(WARRIOR_IDS), rng.pick(WARRIOR_IDS)];
      const us = [draftBot(you, round, `${key}:you`, 'smart').build, draftBot(partner, round, `${key}:partner`, 'smart').build];
      const pair = [opponentFor(`${key}:p`, round).build, opponentFor(`${key}:q`, round).build];
      const pts = [];
      for (const face of [0, 1]) {
        const results = [simulateFight(us[0], pair[face], `${key}:f:${face}:0`), simulateFight(us[1], pair[1 - face], `${key}:f:${face}:1`)];
        const t = teamOutcome(results);
        pts.push(t.outcome === 'win' ? 1 : t.outcome === 'draw' ? 0.5 : 0);
        if (face === 0) {
          if (t.score[0] === t.score[1]) {
            c.split++;
            if (t.outcome !== 'draw') c.blood++;
          } else if (t.score[0] !== 1 && t.score[1] !== 1) c.sweep++;
        }
      }
      c.first += pts[0];
      c.second += pts[1];
      c.better += Math.max(...pts);
    }
    console.log(`  ${String(round).padStart(5)} ${pct(c.first)}  ${pct(c.second)}  ${pct(c.better)} ${pct(c.split)}  ${pct(c.blood)}          ${pct(c.sweep)}`);
  }
}

/**
 * The relay (DUO_RULES.relay) against two duels a round, for the same
 * pairs, builds and foes: the pair's win rate either way, with you leading
 * or your partner (the relay's choice) and with the better of those, how
 * many duels a relay takes, and a champion's round (the champion alone
 * against both of you in turn, against you facing it while your partner
 * faces a second foe).
 *   npm run sim -- relay [-n 2000] [--rounds 3,6,9,12] [--heal 0]
 */
function cmdRelay(o) {
  const seed = o.seed ?? 'relay';
  const n = Number(o.n ?? 2000);
  const rounds = String(o.rounds ?? '3,6,9,12').split(',').map(Number);
  if (o.heal != null) DUO_RULES.relay.heal = Number(o.heal);
  const pct = (x) => `${((100 * x) / n).toFixed(1)}%`.padStart(7);
  const pts = (t) => (t.outcome === 'win' ? 1 : t.outcome === 'draw' ? 0.5 : 0);
  console.log(`Relay against two duels: ${n} pairs a round (smart drafts against round opponents), heal ${DUO_RULES.relay.heal}`);
  console.log(`  round   2 duels   relay: you lead  partner  better   duels   | champion: 2 duels  relay`);
  for (const round of rounds) {
    const rng = createRng(`${seed}:${round}`);
    const c = { duels: 0, lead: 0, second: 0, better: 0, len: 0, champDuels: 0, champRelay: 0 };
    for (let i = 0; i < n; i++) {
      const key = `${seed}:${round}:${i}`;
      const [you, partner] = [rng.pick(WARRIOR_IDS), rng.pick(WARRIOR_IDS)];
      const us = [draftBot(you, round, `${key}:you`, 'smart').build, draftBot(partner, round, `${key}:partner`, 'smart').build];
      const pair = [opponentFor(`${key}:p`, round), opponentFor(`${key}:q`, round)];
      c.duels += pts(teamOutcome([simulateFight(us[0], pair[0].build, `${key}:f:0`), simulateFight(us[1], pair[1].build, `${key}:f:1`)]));
      const ours = [{ who: 'you', build: us[0] }, { who: 'partner', build: us[1] }];
      const lead = relay(ours, pair, `${key}:r0`);
      const second = relay([ours[1], ours[0]], pair, `${key}:r1`);
      c.lead += pts(lead.team);
      c.second += pts(second.team);
      c.better += Math.max(pts(lead.team), pts(second.team));
      c.len += lead.fights.length;
      const champ = championOpponent(key, round, { id: CHAMPION_IDS[i % CHAMPION_IDS.length], kind: 'loot' });
      c.champDuels += pts(teamOutcome([simulateFight(us[0], champ.build, `${key}:c:0`), simulateFight(us[1], pair[1].build, `${key}:c:1`)]));
      c.champRelay += pts(relay(ours, [champ, pair[1]], `${key}:cr`).team);
    }
    console.log(`  ${String(round).padStart(5)} ${pct(c.duels)}    ${pct(c.lead)}       ${pct(c.second)} ${pct(c.better)}   ${(c.len / n).toFixed(2)}   |        ${pct(c.champDuels)} ${pct(c.champRelay)}`);
  }
}

/**
 * Team synergies (data/teams.js): for pairs of smart drafts that earn one,
 * the pair's round win rate against a round pair with it and without it
 * (same builds, same seeds, the foe faced picked blind), and how often
 * pairs earn it. Only our pair gets the bonus here.
 */
function cmdTeams(o) {
  const seed = o.seed ?? 'teams';
  const n = Number(o.n ?? 2000);
  const rounds = String(o.rounds ?? '3,6,9').split(',').map(Number);
  const pts = (t) => (t.outcome === 'win' ? 1 : t.outcome === 'draw' ? 0.5 : 0);
  console.log(`Team synergies: ${n} pairs of smart drafts per round against round pairs; win rate without → with, and how often earned`);
  for (const round of rounds) {
    const rng = createRng(`${seed}:${round}`);
    const c = Object.fromEntries(TEAM_SYNERGIES.map((s) => [s.id, { n: 0, off: 0, on: 0 }]));
    // Shield and bow pursued: one partner with a shield drops their ranged
    // weapon (the gold it frees not spent) to earn it.
    const drop = { n: 0, off: 0, on: 0 };
    for (let i = 0; i < n; i++) {
      const key = `${seed}:${round}:${i}`;
      let [you, partner] = [rng.pick(WARRIOR_IDS), rng.pick(WARRIOR_IDS)];
      // One pair in ten is old allies, so they show up at all.
      if (i % 10 === 0) [you, partner] = rng.pick(ALLIES).pair;
      if (you === partner) continue;
      const us = [draftBot(you, round, `${key}:you`, 'smart').build, draftBot(partner, round, `${key}:partner`, 'smart').build];
      const pair = [opponentFor(`${key}:p`, round).build, opponentFor(`${key}:q`, round).build];
      const play = (bonus, b0 = us) => {
        const b = bonus ? b0.map((x) => ({ ...x, team: bonus })) : b0;
        return pts(teamOutcome([simulateFight(b[0], pair[0], `${key}:f:0`), simulateFight(b[1], pair[1], `${key}:f:1`)]));
      };
      const base = teamSynergies(us[0], us[1]);
      if (!base.includes('shield-and-bow') && us.every((x) => x.loadout.ranged) && us[0].loadout.shield) {
        const dropped = [{ ...us[0], loadout: { ...us[0].loadout, ranged: null } }, us[1]];
        if (teamSynergies(dropped[0], dropped[1]).includes('shield-and-bow')) {
          const [off, on] = [play(base.length ? base : null), play([...base, 'shield-and-bow'], dropped)];
          Object.assign(drop, { n: drop.n + 1, off: drop.off + off, on: drop.on + on });
        }
      }
      const team = base;
      if (!team.length) continue;
      const off = play(null);
      for (const id of team) {
        const on = play([id]);
        Object.assign(c[id], { n: c[id].n + 1, off: c[id].off + off, on: c[id].on + on });
      }
    }
    console.log(`  round ${round}`);
    for (const s of TEAM_SYNERGIES) {
      const x = c[s.id];
      if (!x.n) continue;
      const share = s.id === 'old-allies' ? '' : `   earned by ${((100 * x.n) / n).toFixed(0)}% of pairs`;
      console.log(`    ${s.name.padEnd(18)} ${((100 * x.off) / x.n).toFixed(1).padStart(5)}% → ${((100 * x.on) / x.n).toFixed(1).padStart(5)}%  (${(((x.on - x.off) * 100) / x.n).toFixed(1).padStart(4)} pts, ${x.n} pairs)${share}`);
    }
    if (drop.n)
      console.log(`    a bow dropped for Shield and bow: ${((100 * drop.off) / drop.n).toFixed(1)}% → ${((100 * drop.on) / drop.n).toFixed(1)}%  (${(((drop.on - drop.off) * 100) / drop.n).toFixed(1)} pts, ${drop.n} pairs)`);
  }
}

/**
 * Last stand (data/laststand.js): stands by every warrior over -n days,
 * taking the dearest piece on offer each time (cost by stars), default
 * tactics. How many foes they beat: median, mean, the best tenth, the
 * share past 5 and 10, and the warriors' spread (each one's mean).
 */
function cmdStand(o) {
  const n = Number(o.n ?? 40);
  const all = [];
  const byWarrior = {};
  for (const w of WARRIOR_IDS) {
    byWarrior[w] = [];
    for (let d = 0; d < n; d++) {
      // Day d's foes, with warrior w (createStand deals the day's own).
      const st = Stand.createStand('2027-01-01', w);
      st.seed = `stand:sim:${d}`;
      while (st.status !== 'over') {
        if (st.status === 'spoils') {
          const value = (e) => ITEMS[e.id].cost * e.q - (st.loadout[ITEMS[e.id].slot] ? ITEMS[st.loadout[ITEMS[e.id].slot].id].cost * st.loadout[ITEMS[e.id].slot].q : 0);
          const best = st.offer.map((e, i) => [value(e), i]).sort((x, y) => y[0] - x[0])[0];
          if (best[0] > 0) Stand.take(st, best[1]);
          else Stand.leave(st);
        } else Stand.fight(st);
      }
      all.push(st.beaten);
      byWarrior[w].push(st.beaten);
    }
  }
  const sorted = [...all].sort((x, y) => x - y);
  const mean = (xs) => xs.reduce((a, b) => a + b, 0) / xs.length;
  const share = (k) => `${((100 * all.filter((x) => x > k).length) / all.length).toFixed(0)}%`;
  console.log(`Last stand: ${all.length} stands (${WARRIOR_IDS.length} warriors × ${n} days), dearest spoils taken`);
  console.log(`  foes beaten: median ${sorted[Math.floor(sorted.length / 2)]}, mean ${mean(all).toFixed(1)}, best tenth ${sorted[Math.floor(sorted.length * 0.9)]}+, past 5 ${share(5)}, past 10 ${share(10)}`);
  const ws = Object.entries(byWarrior).map(([w, xs]) => [w, mean(xs)]).sort((x, y) => y[1] - x[1]);
  console.log(`  by warrior (mean): ${ws.map(([w, m]) => `${w} ${m.toFixed(1)}`).join(', ')}`);
  const hist = {};
  for (const x of all) hist[x] = (hist[x] ?? 0) + 1;
  console.log(`  spread: ${Object.entries(hist).map(([k, v]) => `${k}:${v}`).join(' ')}`);
}

function cmdScenarios(o) {
  const n = Number(o.n ?? 60);
  const rate = (scn, i, picks, tactics) => {
    let won = 0;
    for (let k = 0; k < n; k++) if (scenarioFight(scn, i, picks, tactics, k).entry.won) won++;
    return won / n;
  };
  const pct = (x) => `${(x * 100).toFixed(0)}%`.padStart(4);
  const combos = (choices) => {
    let out = [{}];
    for (const [slot, opts] of Object.entries(choices ?? {})) out = out.flatMap((p) => opts.map((id) => ({ ...p, [slot]: id })));
    return out;
  };
  console.log(`Historical scenarios: ${n} attempts a fight
`);
  console.log('  fight                              default   best   goal   good  best choices');
  for (const scn of SCENARIOS) {
    if (o.scenario && o.scenario !== scn.id) continue;
    console.log(scn.name);
    scn.fights.forEach((f, i) => {
      const def = rate(scn, i, defaultPicks(scn), {});
      let best = { r: -1 };
      let good = 0;
      let total = 0;
      // The goal's constraint on this fight, if it has one.
      const g = scn.goal;
      const last = i === scn.fights.length - 1;
      const fits = (picks, tactics) =>
        g.kind === 'tactic' ? tactics[g.key] === g.value : g.kind === 'without' && last ? picks[g.slot] === null : true;
      let goalBest = -1;
      for (const picks of combos(scn.choices))
        for (const range of TACTIC_OPTIONS.range)
          for (const tempo of TACTIC_OPTIONS.tempo) {
            const tactics = { range: range.id, target: g.kind === 'tactic' && g.key === 'target' ? g.value : 'any', tempo: tempo.id };
            const r = rate(scn, i, picks, tactics);
            total++;
            if (r >= 0.6) good++;
            if (r > best.r) best = { r, picks, tactics };
            if (fits(picks, tactics)) goalBest = Math.max(goalBest, r);
          }
      for (const target of TACTIC_OPTIONS.target) {
        const tactics = { ...best.tactics, target: target.id };
        const r = rate(scn, i, best.picks, tactics);
        if (r > best.r) best = { r, picks: best.picks, tactics };
      }
      const picks = Object.values(best.picks).map((id) => id ?? '—').join(' ');
      const t = best.tactics;
      console.log(`  ${(i + 1 + '. ' + f.name).padEnd(34)} ${pct(def)}    ${pct(best.r)}   ${pct(goalBest)}  ${String(good).padStart(2)}/${total}  ${picks} · ${t.range} ${t.target} ${t.tempo}`);
    });
  }
}

const commands = {
  fight: cmdFight,
  replay: cmdReplay,
  matchup: cmdMatchup,
  debate: cmdDebate,
  drafts: cmdDrafts,
  champions: cmdChampions,
  orders: cmdOrders,
  horses: cmdHorses,
  duo: cmdDuo,
  teams: cmdTeams,
  relay: cmdRelay,
  stand: cmdStand,
  bots: cmdBots,
  achievements: cmdAchievements,
  items: cmdItems,
  heroic: cmdHeroic,
  mutators: cmdMutators,
  rivals: cmdRivals,
  kits: cmdKits,
  scenarios: cmdScenarios,
};
if (!commands[cmd]) {
  console.log('Usage: node tools/sim.js <fight|replay|matchup|debate|drafts|champions|orders|bots|achievements|items> [options]  (see header of tools/sim.js)');
  process.exit(cmd === 'help' ? 0 : 1);
}
commands[cmd](opts);
