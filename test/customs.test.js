import assert from 'node:assert/strict';
import { test } from 'node:test';
import { CUSTOMS } from '../src/data/customs.js';
import { CLOSE, GRAPPLE } from '../src/data/constants.js';
import { ITEMS } from '../src/data/items/index.js';
import { DAILY_DECK_FROM, MUTATOR_IDS, MUTATORS } from '../src/data/mutators.js';
import { WARRIOR_IDS } from '../src/data/warriors.js';
import { playRound, playRun } from '../src/engine/bot.js';
import { simulateFight } from '../src/engine/combat.js';
import { decodeFight, encodeFight } from '../src/engine/replay.js';
import { logLines } from '../src/engine/report.js';
import { createRun, dailyMutator, dayNumber, recordResult, toBuild } from '../src/engine/run.js';
import { createRng } from '../src/engine/rng.js';
import { replayRun } from '../src/engine/verify.js';

const kit = (w) => toBuild(createRun(w, 'customs'));
const pairs = Array.from({ length: 120 }, (_, i) => [WARRIOR_IDS[i % WARRIOR_IDS.length], WARRIOR_IDS[(i * 7 + 3) % WARRIOR_IDS.length], `c:${i}`]);

test('trial by combat: the badly hurt yield, alive, and lose', () => {
  const { yieldAt } = CUSTOMS.trial;
  let yields = 0;
  for (const [a, b, seed] of pairs) {
    const r = simulateFight(kit(a), kit(b), seed, { custom: 'trial' });
    assert.equal(r.custom, 'trial');
    assert.notEqual(r.method, 'bled out', `${a} v ${b}: bled out past the yield`);
    if (r.method !== 'yielded') continue;
    yields++;
    const loser = r.winner === 'a' ? 'b' : 'a';
    assert.ok(r.final[loser].blood > 0 && r.final[loser].blood <= yieldAt, `${a} v ${b}: yielded at ${r.final[loser].blood}`);
    const last = r.events.filter((e) => e.type === 'tick').at(-1);
    assert.deepEqual([last[loser].dead, last[loser].out], [false, 'yielded']);
    assert.ok(logLines(r).some((l) => l.text?.endsWith('yields.')), 'the log says so');
  }
  assert.ok(yields > pairs.length / 2, `${yields} yields`);
});

test('first blood: the first disabling wound ends it, and the wounded lose', () => {
  let ended = 0;
  for (const [a, b, seed] of pairs) {
    const r = simulateFight(kit(a), kit(b), seed, { custom: 'first-blood' });
    if (r.method !== 'first blood') continue;
    ended++;
    const loser = r.winner === 'a' ? 'b' : 'a';
    const worst = (side) => Math.max(...Object.values(r.final[side].wounds));
    assert.ok(worst(loser) >= CUSTOMS['first-blood'].wound, `${a} v ${b}: the loser's worst wound is ${worst(loser)}`);
    assert.ok(worst(r.winner) < CUSTOMS['first-blood'].wound, `${a} v ${b}: the winner was badly wounded first`);
  }
  // About half of drafted fights end by it (tools/sim.js drafts), starting kits a few less.
  assert.ok(ended > pairs.length / 4, `${ended} ended by first blood`);
});

test('holmgang: no one gives ground, short of breaking a clinch', () => {
  let closed = 0;
  for (const [a, b, seed] of pairs) {
    const r = simulateFight(kit(a), kit(b), seed, { custom: 'holmgang' });
    assert.equal(r.custom, 'holmgang');
    let closest = 0;
    for (const e of r.events.filter((e) => e.type === 'tick')) {
      assert.ok(e.band >= Math.min(closest, CLOSE), `${a} v ${b}: back to ${e.band} at ${e.t}, after ${closest}`);
      closest = Math.max(closest, e.band);
    }
    if (closest >= CLOSE) closed++;
    // The AI doesn't try: no step back from sword range or farther in.
    let band = r.events.find((e) => e.type === 'tick')?.band;
    for (const e of r.events.filter((e) => e.type === 'tick').slice(1)) {
      for (const s of ['a', 'b']) if (e[s].act === 'retreat') assert.equal(band, GRAPPLE, `${a} v ${b}: a step back at ${e.t}`);
      band = e.band;
    }
  }
  assert.ok(closed > pairs.length / 2, `${closed} fights closed in`);
});

test('holmgang: three shields each, split in turn by the blows they stop', () => {
  const { shields, shieldToughness } = CUSTOMS.holmgang;
  let split = 0;
  let allGone = 0;
  for (const [a, b, seed] of pairs) {
    const builds = [kit(a), kit(b)];
    const r = simulateFight(builds[0], builds[1], seed, { custom: 'holmgang' });
    const ticks = r.events.filter((e) => e.type === 'tick');
    for (const [i, side] of ['a', 'b'].entries()) {
      const shield = builds[i].loadout.shield;
      // Only those who carry one have any.
      assert.equal(ticks[0][side].shields != null, !!shield, `${side} of ${a} v ${b}`);
      if (!shield) continue;
      const foe = side === 'a' ? 'b' : 'a';
      const splits = r.events.filter((e) => e.type === 'attack' && e.who === foe && e.split);
      assert.deepEqual(splits.map((e) => e.shieldsLeft), Array.from({ length: splits.length }, (_, k) => shields - 1 - k));
      assert.equal(ticks.at(-1)[side].shields, shields - splits.length);
      split += splits.length;
      if (splits.length === shields) {
        allGone++;
        // The last gone, nothing more lands on it.
        const after = r.events.filter((e) => e.type === 'attack' && e.who === foe && e.t > splits.at(-1).t);
        assert.ok(after.every((e) => e.outcome !== 'blocked'), `${a} v ${b}: blocked with no shield left`);
      }
    }
    assert.ok(logLines(r).filter((l) => l.text?.includes('splits')).length >= r.events.filter((e) => e.split).length);
  }
  assert.ok(split > 20 && allGone > 0, `${split} split, ${allGone} fought on without (toughness ${shieldToughness}/kg)`);
  // Shields last where they don't wear out.
  for (const [a, b, seed] of pairs.slice(0, 30)) {
    const r = simulateFight(kit(a), kit(b), seed);
    assert.ok(!r.events.some((e) => e.split || e.type === 'tick' && e.a.shields != null));
  }
});

test('munus: the crowd’s favor, won by blood and bold blows, lost by stepping back and guarding', () => {
  const { crowd, missio } = CUSTOMS.munus;
  let turned = 0;
  for (const [a, b, seed] of pairs) {
    const r = simulateFight(kit(a), kit(b), seed, { custom: 'munus' });
    assert.equal(r.custom, 'munus');
    // The favor again, from the fight's own events, by the rules.
    const favor = { a: 0, b: 0 };
    const cheer = (side, n) => (favor[side] = Math.max(0, Math.min(crowd.max, favor[side] + n)));
    const withIt = { a: false, b: false };
    const ticks = r.events.filter((e) => e.type === 'tick');
    for (const tick of ticks) {
      const at = r.events.filter((e) => e.t === tick.t);
      for (const side of ['a', 'b']) {
        if (tick[side].act === 'retreat') cheer(side, -crowd.back);
        else if (tick[side].act === 'guard') cheer(side, -crowd.guard);
      }
      for (const e of at.filter((e) => e.type === 'attack')) {
        if (e.band >= CLOSE && ITEMS[e.weapon].slot !== 'ranged') cheer(e.who, crowd.bold);
        if (e.dmg > 0) cheer(e.who, e.dmg * crowd.blood);
      }
      for (const e of at.filter((e) => e.type === 'crowd')) {
        assert.notEqual(e.with, withIt[e.who], `${a} v ${b}: told twice at ${e.t}`);
        withIt[e.who] = e.with;
        turned++;
      }
      for (const side of ['a', 'b']) {
        assert.equal(tick[side].favor, favor[side], `${side} of ${a} v ${b} at ${tick.t}`);
        // Told as it crosses the line: at every tick but the one the fight ended on.
        if (tick !== ticks.at(-1)) assert.equal(favor[side] >= missio, withIt[side], `${side} of ${a} v ${b} at ${tick.t}`);
      }
    }
  }
  assert.ok(turned > pairs.length / 2, `the crowd turned ${turned} times`);
  // No crowd without the custom.
  for (const [a, b, seed] of pairs.slice(0, 30)) {
    const r = simulateFight(kit(a), kit(b), seed, { custom: 'trial' });
    assert.ok(!r.events.some((e) => e.type === 'crowd' || (e.type === 'tick' && e.a.favor != null)));
  }
});

test('munus: the beaten appeal, and the crowd spares the ones it favors; the fights go as trials do', () => {
  const { appealAt, missio } = CUSTOMS.munus;
  const seen = { missio: 0, iugula: 0 };
  for (const [a, b, seed] of pairs) {
    const r = simulateFight(kit(a), kit(b), seed, { custom: 'munus' });
    // The crowd decides only whether the beaten live: the trial's yield line, the same fight.
    const trial = simulateFight(kit(a), kit(b), seed, { custom: 'trial' });
    assert.deepEqual([r.winner, r.ticks], [trial.winner, trial.ticks], `${a} v ${b}`);
    assert.equal(r.method === 'missio' || r.method === 'iugula', trial.method === 'yielded', `${a} v ${b}: ${r.method}, ${trial.method}`);
    if (r.method !== 'missio' && r.method !== 'iugula') continue;
    seen[r.method]++;
    const loser = r.winner === 'a' ? 'b' : 'a';
    assert.ok(r.final[loser].blood > 0 && r.final[loser].blood <= appealAt, `${a} v ${b}: appealed at ${r.final[loser].blood}`);
    const last = r.events.filter((e) => e.type === 'tick').at(-1);
    if (r.method === 'missio') {
      assert.ok(last[loser].favor >= missio);
      assert.deepEqual([last[loser].dead, last[loser].out], [false, 'missio']);
    } else {
      assert.ok(last[loser].favor < missio);
      assert.deepEqual([last[loser].dead, last[loser].out], [true, undefined]);
    }
    const word = r.method === 'missio' ? 'is spared.' : 'is killed.';
    assert.ok(logLines(r).some((l) => l.text?.endsWith(word)), `${a} v ${b}: the log says so`);
  }
  assert.ok(seen.missio > 10 && seen.iugula > 10, JSON.stringify(seen));
});

test('munus: a loss the crowd spares keeps its life', () => {
  const run = createRun('gladiator', 'missio', null, 0, 'munus');
  const lives = run.lives;
  recordResult(run, 'loss', { method: 'missio' });
  assert.deepEqual([run.lives, run.losses], [lives, 1]);
  recordResult(run, 'loss', { method: 'iugula' });
  assert.deepEqual([run.lives, run.losses], [lives - 1, 2]);
  // Whole runs: a life gone for every loss but the spared, champions' rounds
  // aside. And logged, each replays to the same run, as the server checks it.
  let spared = 0;
  for (let i = 0; i < 12; i++) {
    const r = playRun(`munus-run:${i}`, 'smart', null, { mutator: 'munus', log: true });
    const counted = r.history.filter((h) => !h.champion && h.outcome === 'loss');
    const kept = counted.filter((h) => h.method === 'missio').length;
    assert.equal(r.lives, lives - (counted.length - kept), `run ${i}`);
    spared += kept;
    const check = replayRun({ seed: r.seed, unlocked: null, warriorId: r.warriorId, log: r.log, mutator: 'munus' });
    assert.ok(check.ok, check.error);
    assert.deepEqual([check.run.lives, check.run.wins, check.run.losses], [r.lives, r.wins, r.losses], `run ${i}`);
  }
  assert.ok(spared > 0, 'someone was spared');
});

test('customs: the same fight twice, and none changes a fight without one', () => {
  const [a, b] = [kit('knight'), kit('mongol')];
  assert.deepEqual(simulateFight(a, b, 's', { custom: 'trial' }), simulateFight(a, b, 's', { custom: 'trial' }));
  assert.deepEqual(simulateFight(a, b, 's', { custom: 'nonsense' }), simulateFight(a, b, 's'));
  assert.equal(simulateFight(a, b, 's').custom, undefined);
});

test('customs: fight codes carry them, with battle cries or without', () => {
  const [a, b] = [kit('samurai'), kit('joseon')];
  for (const fight of [
    { a, b, seed: 'x', arena: 'mud', names: null, round: 4, custom: 'first-blood' },
    { a: { ...a, cry: { t: 3, kind: 'press' } }, b, seed: 'y', arena: null, names: { a: 'A', b: 'B' }, round: null, custom: 'trial' },
    { a, b, seed: 'z', arena: null, names: null, round: 2 },
    { a, b, seed: 'w', arena: 'rain', names: null, round: 7, custom: 'holmgang' },
    { a, b, seed: 'v', arena: null, names: null, round: 5, custom: 'munus' },
  ]) {
    const d = decodeFight(encodeFight(fight));
    assert.ok(d.ok && d.sameRules);
    assert.equal(d.fight.custom, fight.custom);
    assert.equal(d.fight.a.cry?.kind, fight.a.cry?.kind);
  }
  const good = Buffer.from(encodeFight({ a, b, seed: 'x', arena: null, names: null, round: 1, custom: 'trial' }).slice(4), 'base64url').toString();
  assert.equal(decodeFight(`FOD-${Buffer.from(good.replace(/\|trial$/, '|duel')).toString('base64url')}`).ok, false);
});

test('customs: a run under one fights every round by it, its opponents too', () => {
  for (const mutator of ['trial', 'first-blood', 'holmgang', 'munus']) {
    const run = createRun('viking', `custom-run:${mutator}`, null, 0, mutator);
    const { result } = playRound(run);
    assert.equal(result.custom, MUTATORS[mutator].effect.custom);
  }
  const plain = createRun('viking', 'custom-run:none');
  assert.equal(playRound(plain).result.custom, undefined);
});

test('the daily: days before the deck keep their draw; then every mutator once a deal, never twice running', () => {
  const old = MUTATOR_IDS.filter((id) => !MUTATORS[id].dailyFrom);
  assert.equal(dailyMutator('2026-12-07'), createRng('daily:2026-12-07:mutator').pick(old));
  assert.equal(dailyMutator('2026-12-06'), null);
  // Back to "YYYY-MM-DD": the test may use Date.
  const date = (n) => new Date(n * 86400000).toISOString().slice(0, 10);
  assert.equal(date(dayNumber(DAILY_DECK_FROM)), DAILY_DECK_FROM);
  // The deck's first week, as it was dealt before the holmgang joined.
  assert.deepEqual(
    Array.from({ length: 7 }, (_, k) => dailyMutator(date(dayNumber('2026-12-08') + k))),
    ['unarmored', 'blood-moon', 'trial', 'missiles', 'first-blood', 'veterans', 'plunder'],
  );
  // And the week after, as dealt once the holmgang joined, before the munus did.
  assert.deepEqual(
    Array.from({ length: 7 }, (_, k) => dailyMutator(date(dayNumber('2026-12-15') + k))),
    ['blood-moon', 'missiles', 'veterans', 'first-blood', 'plunder', 'holmgang', 'unarmored'],
  );
  // From each day a mutator joins, the deals start over with it in.
  const joins = [...new Set([DAILY_DECK_FROM, ...MUTATOR_IDS.map((id) => MUTATORS[id].dailyFrom).filter((d) => d > DAILY_DECK_FROM)])].sort();
  const end = dayNumber(joins.at(-1)) + MUTATOR_IDS.length * 30;
  for (const [i, from] of joins.entries()) {
    const to = i + 1 < joins.length ? dayNumber(joins[i + 1]) : end;
    const pool = MUTATOR_IDS.filter((id) => (MUTATORS[id].dailyFrom ?? '') <= from);
    for (let k = dayNumber(from); k + pool.length <= to; k += pool.length) {
      const deal = Array.from({ length: pool.length }, (_, j) => dailyMutator(date(k + j)));
      assert.deepEqual([...deal].sort(), [...pool].sort(), `the deal from ${date(k)}`);
    }
  }
  for (let k = dayNumber(DAILY_DECK_FROM) + 1; k < end; k++) assert.notEqual(dailyMutator(date(k)), dailyMutator(date(k - 1)), `${date(k)} repeats`);
});
